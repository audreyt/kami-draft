# kami-draft: a reply and its AI attribution, written only by local models.
# Every passage has a source.
#
# This file reads, calls and writes. What counts, what may start and what the
# output says is decided in kernel/. Build: bend main.bend -o kami-draft

import Base
import ./lib/json.bend as J
import ./kernel/types.bend as T
import ./kernel/labels.bend as L
import ./kernel/document.bend as D
import ./kernel/thread.bend as M
import ./kernel/gate.bend as K
import ./kernel/job.bend as B
import ./kernel/prompts.bend as P
import ./kernel/requests.bend as Q
import ./kernel/answers.bend as A
import ./kernel/http.bend as H
import ./kernel/receipt.bend as R
import ./kernel/lines.bend as N
import ./io/files.bend as F
import ./io/web.bend as W
import ./io/server.bend as S

# ---------------------------------------------------------------------------
# Terminal. Progress can include model names and paths but not message bodies.
# ---------------------------------------------------------------------------
def tty_done(got: File & Result<&1, &1, U32 & String, Unit>) -> IO(Unit):
  match got:
    case (file, _):
      File.close(file)

def tty_write(r: Result<&1, &1, U32 & String, File>, text: String) -> IO(Unit):
  match r:
    case Fail{_}:
      IO.pure(Unit, Unit{})
    case Done{file}:
      do IO<Unit>:
        got : File & Result<&1, &1, U32 & String, Unit> <- File.write(file, text ++ "\n")
        tty_done(got)

# Progress from inside a sandboxed step, straight to the terminal if there is one.
def note(text: String) -> IO(Unit):
  do IO<Unit>:
    r : Result<&1, &1, U32 & String, File> <- File.open("/dev/tty", "w")
    tty_write(r, text)

def stop(-A: Type, text: String) -> IO(A):
  IO.die(A, 1, "kami-draft: " ++ text)

def require(ok: Bool, text: String) -> IO(Unit):
  match ok:
    case True{}:
      IO.pure(Unit, Unit{})
    case False{}:
      stop(Unit, text)

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
def join(dir: String, +file: String) -> String:
  Bool.pick(String, String.starts_with(file, "/"), file, dir ++ "/" ++ file)

def self_path_found(m: Maybe<&2, String>) -> IO(String):
  match m:
    case Some{path}:
      IO.pure(String, path)
    case None{}:
      stop(String, "cannot determine this program's own path")

# This program's own path, for the sandboxed steps. Never searches PATH.
def self_path(program: String) -> IO(String):
  do IO<String>:
    r : F.Ran() <- F.run("/bin/sh", ["-c", "if [ -e \"/proc/$PPID/exe\" ]; then p=$(/bin/realpath \"/proc/$PPID/exe\") && printf 'ftxt\\nn%s\\n' \"$p\"; elif [ -x /usr/sbin/lsof ]; then /usr/sbin/lsof -a -p \"$PPID\" -d txt -Fn; else case \"$0\" in */*) p=$(/bin/realpath \"$0\") && printf 'ftxt\\nn%s\\n' \"$p\" ;; *) exit 1 ;; esac; fi", program])
    raw : String <- self_path_found(K.lsof_txt_path(String.lines(F.stdout(r))))
    +resolved : String <- F.absolute(raw)
    require(K.self_path_ok(resolved), "cannot determine this program's own path")
    return resolved

# ---------------------------------------------------------------------------
# Inputs
# ---------------------------------------------------------------------------
def job_from(r: Result<&2, &2, String, B.Job>) -> IO(B.Job):
  match r:
    case Done{job}:
      IO.pure(B.Job, job)
    case Fail{message}:
      stop(B.Job, message)

def job_value(m: Maybe<&2, J.Json>) -> IO(B.Job):
  match m:
    case Some{x}:
      job_from(B.decode(x))
    case None{}:
      stop(B.Job, "the job file is not JSON")

def load_job(path: String) -> IO(B.Job):
  do IO<B.Job>:
    text : String <- F.read(path)
    job_value(J.parse(text))

def messages_or(m: Maybe<&2, List<&2, M.Message>>) -> IO(List<&2, M.Message>):
  match m:
    case Some{messages}:
      IO.pure(List<&2, M.Message>, messages)
    case None{}:
      stop(List<&2, M.Message>, "the thread file is not {\"messages\": [...]} with a from and a body in each")

def messages_of(m: Maybe<&2, J.Json>) -> IO(List<&2, M.Message>):
  match m:
    case Some{x}:
      messages_or(M.decode(x))
    case None{}:
      stop(List<&2, M.Message>, "the thread file is not JSON")

def load_thread(path: String) -> IO(List<&2, M.Message>):
  do IO<List<&2, M.Message>>:
    text : String <- F.read(path)
    messages_of(J.parse(text))

def section_of(m: Maybe<&2, String>, file: String) -> IO(String):
  match m:
    case Some{text}:
      IO.pure(String, text)
    case None{}:
      stop(String, "a heading is missing, or appears twice, in " ++ file)

def load_source(dir: String, thread_path: String, s: B.SourceRef) -> IO(T.Source):
  match s:
    case B.SourceRef{+file, cite, section, standard, explain}:
      do IO<T.Source>:
        +path : String = join(dir, file)
        separate : Bool <- F.distinct_source(thread_path, path)
        require(separate, "a source is the thread itself or the comparison failed: " ++ file)
        text : String <- F.read(path)
        body : String <- section_of(B.section(text, section), file)
        return T.Source{cite, body, standard, explain}

def load_sources(+dir: String, +thread_path: String, list: List<&2, B.SourceRef>) -> IO(List<&2, T.Source>):
  match list:
    case Nil{}:
      IO.pure(List<&2, T.Source>, Nil{})
    case s <> rest:
      do IO<List<&2, T.Source>>:
        one : T.Source <- load_source(dir, thread_path, s)
        others : List<&2, T.Source> <- load_sources(dir, thread_path, rest)
        return one <> others

# ---------------------------------------------------------------------------
# Who is calling
# ---------------------------------------------------------------------------
def keep_name(r: Result<&1, &1, U32 & String, String>, name: String, rest: List<&2, String>) -> List<&2, String>:
  match r:
    case Done{_}:
      name <> rest
    case Fail{_}:
      rest

# The agent variables that are set, by name only.
def marked_variables(names: List<&2, String>) -> IO(List<&2, String>):
  match names:
    case Nil{}:
      IO.pure(List<&2, String>, Nil{})
    case +name <> rest:
      do IO<List<&2, String>>:
        r : Result<&1, &1, U32 & String, String> <- IO.get_env(name)
        others : List<&2, String> <- marked_variables(rest)
        return keep_name(r, name, others)

def chain_from(pid: Maybe<&2, Nat>, list: List<&2, K.Proc>) -> Maybe<&2, List<&2, String>>:
  match pid:
    case Some{p}:
      K.ancestry(list, 32n, p)
    case None{}:
      None{}

def chain_of(lines: List<&2, String>) -> Maybe<&2, List<&2, String>>:
  match lines:
    case first <> rest:
      chain_from(Nat.read(String.trim(first)), K.processes(rest))
    case Nil{}:
      None{}

def who_calls() -> IO(K.Caller):
  do IO<K.Caller>:
    names : List<&2, String> <- marked_variables(K.agent_variables())
    out : String <- F.output("/bin/sh", ["-c", "echo $PPID; exec /bin/ps -axo pid=,ppid=,command="])
    return K.caller(names, chain_of(String.lines(out)))

def allow(v: K.Verdict) -> IO(Unit):
  match v:
    case K.Allow{}:
      IO.pure(Unit, Unit{})
    case K.AgentSession{}:
      IO.die(Unit, 2, "kami-draft: refused: a real run does not start inside an agent session, where a cloud model would read the output. Run it in a plain terminal.")
    case K.UnknownCaller{}:
      IO.die(Unit, 2, "kami-draft: refused: cannot tell who is calling, the process chain above this program is incomplete. Run it in a plain terminal.")
    case K.NotInvented{}:
      stop(Unit, "rehearse runs only a job that says \"invented\": true")

# ---------------------------------------------------------------------------
# Model weights and engines: hashed here, compared with what the job declares
# ---------------------------------------------------------------------------
def first_word(text: String) -> String:
  Maybe.default(&2, String, List.head(&2, String, K.words(String.trim(text))), "")

def digest_args(m: Maybe<&1, List<String>>, path: String) -> IO(List<String>):
  match m:
    case Some{args}:
      IO.pure(List<String>, args)
    case None{}:
      stop(List<String>, "cannot hash unsafe path: " ++ path)

def digest(+path: String) -> IO(String):
  do IO<String>:
    args : List<String> <- digest_args(K.openssl_digest_argv(path), path)
    reg : Bool <- F.is_regular_file(path)
    require(reg, "cannot hash non-regular file: " ++ path)
    out : String <- F.output("/usr/bin/openssl", args)
    +sum : String = first_word(out)
    require(K.is_sha256(sum), "unexpected sha256 output for " ++ path)
    return sum
def listing(+dir: String, files: List<&2, String>) -> IO(String):
  match files:
    case Nil{}:
      IO.pure(String, "")
    case +file <> rest:
      do IO<String>:
        sum : String <- digest(join(dir, file))
        others : String <- listing(dir, rest)
        return sum ++ "  " ++ file ++ "\n" ++ others

def listed_digest(lines: String, +listing_path: String) -> IO(String):
  do IO<String>:
    F.write(listing_path, lines)
    digest(listing_path)

# One file: its sha256. Several: the sha256 of their "<sha256>  <name>" lines.
def weights_digest(dir: String, files: List<&2, String>, listing_path: String) -> IO(String):
  match files:
    case file <> Nil{}:
      digest(join(dir, file))
    case _:
      do IO<String>:
        lines : String <- listing(dir, files)
        listed_digest(lines, listing_path)

def checked_card(m: B.Model, +listing_path: String) -> IO(T.Card):
  match m:
    case B.Model{+name, repo, revision, file, quantisation, engine, commit, machine, api_model, _, binary, binary_sha256, weights_dir, weights_files, +weights_sha256, _, _}:
      do IO<T.Card>:
        note("kami-draft: hashing the engine and weights of " ++ name)
        engine_sum : String <- digest(binary)
        require(String.eq(engine_sum, binary_sha256), "the engine binary differs from its declared sha256: " ++ name)
        +weights_sum : String <- weights_digest(weights_dir, weights_files, listing_path)
        require(String.eq(weights_sum, weights_sha256), "the weights differ from their declared sha256: " ++ name)
        return T.Card{name, repo, revision, file, quantisation, weights_sum, engine, commit, machine, api_model}

# ---------------------------------------------------------------------------
# Memory, ports, sandbox
# ---------------------------------------------------------------------------
def shown_free(m: Maybe<&2, Nat>) -> String:
  match m:
    case Some{n}:
      Nat.show(n) ++ "%"
    case None{}:
      "unknown"

def free_memory() -> IO(Maybe<&2, Nat>):
  do IO<Maybe<&2, Nat>>:
    out : String <- F.output("/usr/bin/memory_pressure", ["-Q"])
    return K.free_percent(String.lines(out))

def memory_for(+needed: Nat, who: String) -> IO(Unit):
  do IO<Unit>:
    +free : Maybe<&2, Nat> <- free_memory()
    require(K.enough_free(free, needed), "not enough free memory for the " ++ who ++ ": " ++ shown_free(free) ++ " free, " ++ Nat.show(needed) ++ "% needed")

def busy_code(code: Nat) -> Bool:
  Nat.is_eq(code, 0n)

def free_port(+port: Nat) -> IO(Unit):
  do IO<Unit>:
    code : Nat <- W.reach("127.0.0.1", U32.from_nat(port))
    require(K.may_start(busy_code(code)), "port " ++ Nat.show(port) ++ " already answers; no model is started there")

def write_profile(m: Maybe<&2, String>, +path: String) -> IO(String):
  match m:
    case Some{text}:
      do IO<String>:
        F.write(path, text)
        return path
    case None{}:
      stop(String, "a path with a quote or a backslash cannot go into the sandbox profile")

def profile_file(+self: String, +out: String, name: String, ports: List<&2, Nat>) -> IO(String):
  write_profile(K.profile(self, out, ports), out ++ "/" ++ name)

def contained(profile: String, self: String, args: List<String>) -> IO(F.Ran()):
  F.run("/usr/bin/sandbox-exec", "-f" <> profile <> self <> args)

def relay_done(ok: Bool, what: String) -> IO(Unit):
  require(ok, what ++ " failed inside the sandbox")

# A sandboxed step prints only counts and its own error messages.
def relay(r: F.Ran(), what: String) -> IO(Unit):
  match r:
    case (+code, (out, err)):
      do IO<Unit>:
        IO.write(out)
        IO.print_err(err)
        relay_done(U32.is_eq(code, 0), what)

def pick_value(parts: List<&2, String>, name: String, later: Nat) -> Nat:
  match parts:
    case key <> value <> _:
      Bool.pick(Nat, String.eq(key, name), Maybe.default(&2, Nat, Nat.read(value), 999n), later)
    case _:
      later

def value_in(lines: List<&2, String>, +name: String) -> Nat:
  match lines:
    case Nil{}:
      999n
    case line <> rest:
      pick_value(K.words(line), name, value_in(rest, name))

def facts_of(+lines: List<&2, String>) -> T.Sandbox:
  K.facts(value_in(lines, "outside"), value_in(lines, "loopback"), value_in(lines, "other"))

def checked_probe(r: F.Ran()) -> IO(T.Sandbox):
  match r:
    case (_, (out, _)):
      do IO<T.Sandbox>:
        +seen : T.Sandbox = facts_of(String.lines(out))
        require(K.sandboxed(seen), "the sandbox did not hold: an outside or an unlisted loopback connection was not refused")
        return seen

# Inside the sandbox: an outside address and an unlisted loopback port must be refused.
def probe(+self: String, +out: String, +port: Nat) -> IO(T.Sandbox):
  do IO<T.Sandbox>:
    profile : String <- profile_file(self, out, "probe.sb", [port])
    r : F.Ran() <- contained(profile, self, ["inner", "probe", Nat.show(port), Nat.show(K.probe_other_port(port))])
    checked_probe(r)

# The model server's own sandbox, seen to hold before the server starts.
def fenced(r: F.Ran(), path: String) -> IO(String):
  match r:
    case (_, (out, _)):
      do IO<String>:
        require(K.server_sandboxed(facts_of(String.lines(out))), "the model server sandbox did not hold: an outside or a local connection was not refused")
        return path

def server_fence(+self: String, +out: String, name: String, +port: Nat) -> IO(String):
  do IO<String>:
    +path : String = out ++ "/server-" ++ name ++ ".sb"
    F.write(path, K.server_profile(port))
    r : F.Ran() <- contained(path, self, ["inner", "probe", Nat.show(port), Nat.show(K.probe_other_port(port))])
    fenced(r, path)

# ---------------------------------------------------------------------------
# Model servers
# ---------------------------------------------------------------------------
def fill(+arg: String, port: String, weights_dir: String, weights: String) -> String:
  Bool.pick(String, String.eq(arg, "{port}"), port,
    Bool.pick(String, String.eq(arg, "{weights_dir}"), weights_dir,
      Bool.pick(String, String.eq(arg, "{weights}"), weights, arg)))

def argv(list: List<&2, String>, +port: String, +weights_dir: String, +weights: String) -> List<String>:
  match list:
    case Nil{}:
      Nil{}
    case arg <> rest:
      fill(arg, port, weights_dir, weights) <> argv(rest, port, weights_dir, weights)

def first_file(files: List<&2, String>) -> String:
  Maybe.default(&2, String, List.head(&2, String, files), "")

def up_and_ours(ok: Bool, +pid: String) -> IO(Unit):
  match ok:
    case True{}:
      IO.pure(Unit, Unit{})
    case False{}:
      do IO<Unit>:
        S.stop(pid)
        stop(Unit, "the port is answered by another server or model than the one we started")

def served_up(m: Maybe<&2, String>, +port: Nat, +pid: String, api: String, log: String) -> IO(String):
  match m:
    case Some{body}:
      do IO<String>:
        all : List<&2, K.Proc> <- S.processes()
        ears : List<&2, Nat> <- S.listeners(port)
        up : Unit <- up_and_ours(Bool.and(String.contains(body, api), K.owned(all, ears, Maybe.default(&2, Nat, Nat.read(pid), 0n))), pid)
        return pid
    case None{}:
      do IO<String>:
        S.stop(pid)
        stop(String, "the model server did not come up; its log is " ++ log)

def started_pid(m: Maybe<&2, String>) -> IO(String):
  match m:
    case Some{pid}:
      IO.pure(String, pid)
    case None{}:
      stop(String, "the launcher printed no process number, so nothing is stopped")

def launch(m: B.Model, fence: String, +log: String) -> IO(String):
  match m:
    case B.Model{name, _, _, _, _, _, _, _, api_model, engine_dir, binary, _, +weights_dir, weights_files, _, +port, server}:
      do IO<String>:
        note("kami-draft: starting " ++ name)
        started : Maybe<&2, String> <- S.start(engine_dir, log, K.launch_argv(fence, binary, argv(server, Nat.show(port), weights_dir, join(weights_dir, first_file(weights_files)))))
        +pid : String <- started_pid(started)
        models : Maybe<&2, String> <- S.wait_ready(U32.from_nat(port), pid)
        served_up(models, port, pid, api_model, log)

# ---------------------------------------------------------------------------
# The receipt on disk
# ---------------------------------------------------------------------------
def save(out: String, store: T.Store) -> IO(Unit):
  F.write(out ++ "/receipt.json", R.encode(store))

def receipt_of(m: Maybe<&2, T.Store>) -> IO(T.Store):
  match m:
    case Some{store}:
      IO.pure(T.Store, store)
    case None{}:
      stop(T.Store, "not a kami-draft receipt of this version")

def load_receipt(path: String) -> IO(T.Store):
  do IO<T.Store>:
    text : String <- F.read(path)
    receipt_of(R.decode(text))

def rendered(m: Maybe<&2, String>) -> IO(String):
  match m:
    case Some{text}:
      IO.pure(String, text)
    case None{}:
      stop(String, "a reference did not resolve; nothing is written")

def add_call(+store: T.Store, call: T.Call) -> T.Store:
  D.with_calls(store, List.append(&2, T.Call, D.calls(store), [call]))

# ---------------------------------------------------------------------------
# Writer calls
# ---------------------------------------------------------------------------
def elapsed(before: Nat, after: Nat) -> Nat:
  Nat.sub(after, before)

type Tried is Data:
  Tried{store: T.Store, ok: Bool}

def tried_store(t: Tried) -> T.Store:
  match t:
    case Tried{s, _}:
      s

def tried_ok(t: Tried) -> Bool:
  match t:
    case Tried{_, ok}:
      ok

# A call goes into the receipt whether or not its text is usable.
def record(chat: A.Chat, +store: T.Store, out: String, purpose: T.Purpose, +list: Bool, request: String, millis: Nat, +api: String) -> IO(Tried):
  match chat:
    case A.Chat{+content, +served, input_tokens, output_tokens, finish}:
      do IO<Tried>:
        +ok : Bool = A.usable(list, content, finish, api, served)
        +next : T.Store = add_call(store, T.Call{purpose, ok, content, Nil{}, input_tokens, output_tokens, millis, request, served})
        save(out, next)
        require(String.eq(served, api), "the server answered as another model than the job names")
        return Tried{next, ok}

# A call with no usable answer is in the receipt too, before the run stops.
def unheard(why: String, +store: T.Store, out: String, purpose: T.Purpose, request: String, millis: Nat) -> IO(Tried):
  do IO<Tried>:
    save(out, add_call(store, T.Call{purpose, False{}, "", Nil{}, 0n, 0n, millis, request, ""}))
    stop(Tried, why)

def answered(ok: Bool, status: Nat, chat: Maybe<&2, A.Chat>, +store: T.Store, out: String, purpose: T.Purpose, list: Bool, request: String, millis: Nat, api: String) -> IO(Tried):
  match ok chat:
    case True{} Some{c}:
      record(c, store, out, purpose, list, request, millis, api)
    case True{} None{}:
      unheard("the writer's answer is not a chat reply", store, out, purpose, request, millis)
    case False{} _:
      unheard("the writer answered with status " ++ Nat.show(status), store, out, purpose, request, millis)

def heard(reply: Maybe<&2, H.Response>, +store: T.Store, out: String, purpose: T.Purpose, list: Bool, request: String, millis: Nat, api: String) -> IO(Tried):
  match reply:
    case Some{H.Response{+status, body}}:
      answered(Nat.is_eq(status, 200n), status, A.chat_of(body), store, out, purpose, list, request, millis, api)
    case None{}:
      unheard("the writer did not answer", store, out, purpose, request, millis)

def try_once(temperature: String, +store: T.Store, out: String, +port: Nat, +api: String, purpose: T.Purpose, prompt: P.Prompt, list: Bool) -> IO(Tried):
  do IO<Tried>:
    +request : String = Q.chat(api, prompt, temperature)
    before : Nat <- IO.now()
    reply : Maybe<&2, H.Response> <- W.exchange(U32.from_nat(port), H.post(port, "/v1/chat/completions", request), 3600000)
    after : Nat <- IO.now()
    heard(reply, store, out, purpose, list, request, elapsed(before, after), api)

# Try until a text is usable.
def attempts(temps: List<&2, String>, done: Bool, +store: T.Store, +out: String, +port: Nat, +api: String, +purpose: T.Purpose, +prompt: P.Prompt, +list: Bool) -> IO(T.Store):
  match temps done:
    case _ True{}:
      IO.pure(T.Store, store)
    case Nil{} False{}:
      stop(T.Store, "the writer gave no usable text for one step (see the receipt)")
    case t <> rest False{}:
      do IO<T.Store>:
        +tried : Tried <- try_once(t, store, out, port, api, purpose, prompt, list)
        attempts(rest, tried_ok(tried), tried_store(tried), out, port, api, purpose, prompt, list)

# ---------------------------------------------------------------------------
# Writer phase, inside the sandbox
# ---------------------------------------------------------------------------
def present_env() -> IO(Bool):
  do IO<Bool>:
    names : List<&2, String> <- marked_variables(K.agent_variables())
    return Bool.not(List.is_empty(&2, String, names))

# A model step runs only inside the sandbox, and a real one never where an
# agent variable is set.
def step_gate(+made_up: Bool) -> IO(Unit):
  do IO<Unit>:
    marked : Bool <- present_env()
    outside : Nat <- W.reach("1.1.1.1", 443)
    require(K.step_allowed(made_up, marked, outside), "a model step runs only inside the sandbox that kami-draft sets up, and a real one never inside an agent session")

def writer_step(store: T.Store, out: String, port: Nat, api: String, purpose: T.Purpose, prompt: P.Prompt, list: Bool) -> IO(T.Store):
  attempts(Q.temperatures(), False{}, store, out, port, api, purpose, prompt, list)

def ask_questions(readers: List<&2, String>, +i: Nat, +store: T.Store, +out: String, +port: Nat, +api: String, +count: Nat, +letter: String) -> IO(T.Store):
  match readers:
    case Nil{}:
      IO.pure(T.Store, store)
    case reader <> rest:
      do IO<T.Store>:
        note("kami-draft: questions of reader " ++ Nat.show(Nat.add(i, 1n)))
        next : T.Store <- writer_step(store, out, port, api, T.Questions{i}, P.questions_prompt(count, reader, letter), True{})
        ask_questions(rest, Nat.add(i, 1n), next, out, port, api, count, letter)

def explain_one(explain: Bool, standard: Bool, +i: Nat, text: String, store: T.Store, out: String, port: Nat, api: String, language: String) -> IO(T.Store):
  match explain standard:
    case True{} False{}:
      do IO<T.Store>:
        note("kami-draft: explaining source " ++ Nat.show(Nat.add(i, 1n)))
        writer_step(store, out, port, api, T.Explain{i}, P.explain_prompt(language, text), False{})
    case _ _:
      IO.pure(T.Store, store)

def explain_sources(list: List<&2, T.Source>, +i: Nat, +store: T.Store, +out: String, +port: Nat, +api: String, +language: String) -> IO(T.Store):
  match list:
    case Nil{}:
      IO.pure(T.Store, store)
    case T.Source{_, text, standard, explain} <> rest:
      do IO<T.Store>:
        next : T.Store <- explain_one(explain, standard, i, text, store, out, port, api, language)
        explain_sources(rest, Nat.add(i, 1n), next, out, port, api, language)

def said(+store: T.Store, purpose: T.Purpose) -> String:
  D.said_of(D.calls(store), purpose)

def readers_of(store: T.Store, count: Nat) -> List<&2, String>:
  List.take(&2, String, N.items(said(store, T.Readers{})), count)

def letter_of(+store: T.Store) -> IO(String):
  rendered(D.render(store, D.letter(store)))

def write_after_reply(+store: T.Store, +out: String, +port: Nat, +api: String, +block: String, +readers: Nat, +questions: Nat) -> IO(T.Store):
  do IO<T.Store>:
    +letter : String <- letter_of(store)
    note("kami-draft: readers")
    +listed_store : T.Store <- writer_step(store, out, port, api, T.Readers{}, P.readers_prompt(readers, block, letter), True{})
    +asked : T.Store <- ask_questions(readers_of(listed_store, readers), 0n, listed_store, out, port, api, questions, letter)
    explain_sources(D.sources(asked), 0n, asked, out, port, api, D.language(asked))

def write_phase(job: B.Job, +out: String) -> IO(Unit):
  match job:
    case B.Job{_, +language, +author, +choices, _, _, +writer, _, +readers, +questions, _, _}:
      do IO<Unit>:
        messages : List<&2, M.Message> <- load_thread(out ++ "/thread.snapshot.json")
        +block : String = M.blocks(M.conversation(messages))
        +port : Nat = B.port(writer)
        +api : String = B.api_model(writer)
        store : T.Store <- load_receipt(out ++ "/receipt.json")
        note("kami-draft: reply")
        replied : T.Store <- writer_step(store, out, port, api, T.Reply{}, P.reply_prompt(language, author, choices, block), False{})
        done : T.Store <- write_after_reply(replied, out, port, api, block, readers, questions)
        IO.print("kami-draft: writer calls " ++ Nat.show(List.length(&2, T.Call, D.calls(done))))

# ---------------------------------------------------------------------------
# Judge phase, inside the sandbox
# ---------------------------------------------------------------------------
def judge_unheard(why: String, +store: T.Store, out: String, i: Nat, request: String, millis: Nat) -> IO(T.Store):
  do IO<T.Store>:
    save(out, add_call(store, T.Call{T.Judging{i}, False{}, "", Nil{}, 0n, 0n, millis, request, ""}))
    stop(T.Store, why)

def judged_values(m: Maybe<&2, List<&2, Nat>>, +x: J.Json, +store: T.Store, out: String, i: Nat, request: String, millis: Nat) -> IO(T.Store):
  match m:
    case Some{values}:
      do IO<T.Store>:
        +next : T.Store = add_call(store, T.Call{T.Judging{i}, True{}, "", values, A.input_tokens(x), 0n, millis, request, A.served(x)})
        save(out, next)
        return next
    case None{}:
      judge_unheard("the judge did not answer every question, or another model answered", store, out, i, request, millis)

def judge_parsed(ok: Bool, status: Nat, parsed: Maybe<&2, J.Json>, count: Nat, api: String, +store: T.Store, out: String, i: Nat, request: String, millis: Nat) -> IO(T.Store):
  match ok parsed:
    case True{} Some{+x}:
      judged_values(A.judged(x, count, api), x, store, out, i, request, millis)
    case True{} None{}:
      judge_unheard("the judge's answer is not JSON", store, out, i, request, millis)
    case False{} _:
      judge_unheard("the judge answered with status " ++ Nat.show(status), store, out, i, request, millis)

def judge_heard(reply: Maybe<&2, H.Response>, count: Nat, api: String, +store: T.Store, out: String, i: Nat, request: String, millis: Nat) -> IO(T.Store):
  match reply:
    case Some{H.Response{+status, body}}:
      judge_parsed(Nat.is_eq(status, 200n), status, J.parse(body), count, api, store, out, i, request, millis)
    case None{}:
      judge_unheard("the judge did not answer", store, out, i, request, millis)

def judge_one(reader: String, +questions: List<&2, String>, +i: Nat, store: T.Store, out: String, +port: Nat, api: String, letter: String, disclosure: String) -> IO(T.Store):
  do IO<T.Store>:
    +count : Nat = List.length(&2, String, questions)
    +request : String = Q.judge(P.judge_state(reader, letter, disclosure, questions), questions)
    before : Nat <- IO.now()
    reply : Maybe<&2, H.Response> <- W.exchange(U32.from_nat(port), H.post(port, "/v1/systemone", request), 3600000)
    after : Nat <- IO.now()
    judge_heard(reply, count, api, store, out, i, request, elapsed(before, after))

def judge_readers(readers: List<&2, String>, +i: Nat, +store: T.Store, +out: String, +port: Nat, +api: String, +count: Nat, +letter: String, +disclosure: String) -> IO(T.Store):
  match readers:
    case Nil{}:
      IO.pure(T.Store, store)
    case reader <> rest:
      do IO<T.Store>:
        note("kami-draft: judging reader " ++ Nat.show(Nat.add(i, 1n)))
        +questions : List<&2, String> = List.take(&2, String, N.items(said(store, T.Questions{i})), count)
        next : T.Store <- judge_one(reader, questions, i, store, out, port, api, letter, disclosure)
        judge_readers(rest, Nat.add(i, 1n), next, out, port, api, count, letter, disclosure)

def judge_phase(job: B.Job, +out: String) -> IO(Unit):
  match job:
    case B.Job{_, _, _, _, _, _, _, +judge, readers, questions, _, _}:
      do IO<Unit>:
        +store : T.Store <- load_receipt(out ++ "/receipt.json")
        +letter : String <- letter_of(store)
        +disclosure : String <- rendered(D.render(store, D.disclosure(store, False{})))
        done : T.Store <- judge_readers(readers_of(store, readers), 0n, store, out, B.port(judge), B.api_model(judge), questions, letter, disclosure)
        IO.print("kami-draft: judge calls done; calls in the receipt " ++ Nat.show(List.length(&2, T.Call, D.calls(done))))

# ---------------------------------------------------------------------------
# Rendering and checking outputs
# ---------------------------------------------------------------------------
def write_outputs(+store: T.Store, +out: String) -> IO(Unit):
  do IO<Unit>:
    letter : String <- rendered(D.render(store, D.letter(store)))
    disclosure : String <- rendered(D.render(store, D.disclosure(store, True{})))
    F.write(out ++ "/letter.md", letter)
    F.write(out ++ "/disclosure.md", disclosure)

def render_phase(+out: String) -> IO(Unit):
  do IO<Unit>:
    store : T.Store <- load_receipt(out ++ "/receipt.json")
    write_outputs(store, out)
    IO.print("kami-draft: rendered letter.md and disclosure.md")

def rejected(calls: List<&2, T.Call>) -> Nat:
  match calls:
    case Nil{}:
      0n
    case c <> rest:
      Nat.add(Bool.pick(Nat, D.accepted(c), 0n, 1n), rejected(rest))

def outputs_match(letter: String, letter_file: String, disclosure: String, disclosure_file: String) -> Bool:
  Bool.and(String.eq(letter, letter_file), String.eq(disclosure, disclosure_file))

# Re-renders from the receipt and compares byte for byte.
def verify_outputs(+out: String) -> IO(Unit):
  do IO<Unit>:
    +store : T.Store <- load_receipt(out ++ "/receipt.json")
    letter_file : String <- F.read(out ++ "/letter.md")
    disclosure_file : String <- F.read(out ++ "/disclosure.md")
    letter : String <- rendered(D.render(store, D.letter(store)))
    +disclosure : String <- rendered(D.render(store, D.disclosure(store, True{})))
    +calls : List<&2, T.Call> = D.calls(store)
    require(outputs_match(letter, letter_file, disclosure, disclosure_file), "verify: the files differ from what the receipt renders")
    require(D.all_named(store, calls, disclosure), "verify: a model in the receipt is not named in the disclosure")
    require(K.sandboxed(D.sandbox(store)), "verify: the receipt has no working sandbox")
    IO.print("kami-draft: verify OK: " ++ Nat.show(List.length(&2, T.Call, calls)) ++ " model calls (" ++ Nat.show(rejected(calls)) ++ " refused), " ++ Nat.show(D.drafts(store)) ++ " drafts excluded, every model named, files match the receipt")

# ---------------------------------------------------------------------------
# The whole run, outside the sandbox
# ---------------------------------------------------------------------------
def sandboxed_step(+self: String, +out: String, name: String, ports: List<&2, Nat>, args: List<String>) -> IO(F.Ran()):
  do IO<F.Ran()>:
    profile : String <- profile_file(self, out, name ++ ".sb", ports)
    contained(profile, self, args)

def model_phase(+m: B.Model, +needed: Nat, +name: String, +self: String, +out: String, args: List<String>) -> IO(Unit):
  do IO<Unit>:
    +port : Nat = B.port(m)
    memory_for(needed, name)
    free_port(port)
    fence : String <- server_fence(self, out, name, port)
    +pid : String <- launch(m, fence, out ++ "/server-" ++ name ++ ".log")
    r : F.Ran() <- sandboxed_step(self, out, name, [port], args)
    S.stop(pid)
    note("kami-draft: " ++ name ++ " stopped")
    relay(r, "the " ++ name ++ " phase")

def start_store(job: B.Job, rehearsal: Bool, messages: Nat, drafts: Nat, probe: T.Sandbox, sources: List<&2, T.Source>, writer: T.Card, judge: T.Card) -> T.Store:
  match job:
    case B.Job{_, language, author, choices, _, _, _, _, _, _, _, _}:
      T.Store{rehearsal, False{}, language, author, choices, messages, drafts, probe, sources, writer, judge, Nil{}}

def run_phases(+job: B.Job, +self: String, +job_path: String, +out: String) -> IO(Unit):
  do IO<Unit>:
    model_phase(B.writer(job), B.free_writer(job), "writer", self, out, ["inner", "write", job_path, out])
    model_phase(B.judge(job), B.free_judge(job), "judge", self, out, ["inner", "judge", job_path, out])
    r : F.Ran() <- sandboxed_step(self, out, "render", Nil{}, ["inner", "render", out])
    relay(r, "rendering")
    verify_outputs(out)
    IO.print("kami-draft: done; the letter, the disclosure and the receipt are in " ++ out)

def prepared(+job: B.Job, +real: Bool, +self: String, +job_path: String, +out: String, +messages: List<&2, M.Message>, +sources: List<&2, T.Source>) -> IO(Unit):
  do IO<Unit>:
    +drafts : Nat = M.count_drafts(messages)
    +used : Nat = List.length(&2, M.Message, M.conversation(messages))
    IO.print("kami-draft: " ++ Nat.show(used) ++ " messages used, " ++ Nat.show(drafts) ++ " drafts excluded, " ++ Nat.show(List.length(&2, T.Source, sources)) ++ " sources")
    writer_card : T.Card <- checked_card(B.writer(job), out ++ "/weights-writer.sha256")
    judge_card : T.Card <- checked_card(B.judge(job), out ++ "/weights-judge.sha256")
    IO.print("kami-draft: engines and weights match their declared sha256")
    seen : T.Sandbox <- probe(self, out, B.port(B.writer(job)))
    IO.print("kami-draft: sandbox holds: outside refused, unlisted loopback refused")
    save(out, start_store(job, Bool.not(real), used, drafts, seen, sources, writer_card, judge_card))
    run_phases(job, self, job_path, out)

# Snapshot the full thread, drafts included. write_phase filters the snapshot
# through conversation before constructing either prompt that uses the mail.
def compose(+real: Bool, program: String, job_arg: String, +out_arg: String) -> IO(Unit):
  do IO<Unit>:
    self : String <- self_path(program)
    +job_path : String <- F.absolute(job_arg)
    +job_text : String <- F.read(job_path)
    +job : B.Job <- job_value(J.parse(job_text))
    who : K.Caller <- who_calls()
    allow(K.gate(real, B.invented(job), who))
    +job_dir : String = B.directory(job_path)
    +thread_file : String = join(job_dir, B.thread(job))
    +thread_text : String <- F.read(thread_file)
    +messages : List<&2, M.Message> <- messages_of(J.parse(thread_text))
    +sources : List<&2, T.Source> <- load_sources(job_dir, thread_file, B.sources(job))
    F.make_directory(out_arg)
    +out : String <- F.absolute(out_arg)
    F.write(out ++ "/job.snapshot.json", job_text)
    F.write(out ++ "/thread.snapshot.json", thread_text)
    prepared(job, real, self, out ++ "/job.snapshot.json", out, messages, sources)

# ---------------------------------------------------------------------------
# check, seal, replay and the tables
# ---------------------------------------------------------------------------
def readable(+path: String) -> IO(Bool):
  do IO<Bool>:
    reg : Bool <- F.is_regular_file(path)
    r : F.Ran() <- F.run("/bin/test", ["-r", path])
    return Bool.and(reg, U32.is_eq(F.status(r), 0))

def presence(ok: Bool) -> String:
  match ok:
    case True{}:
      "present"
    case False{}:
      "MISSING"

def listening(code: Nat) -> String:
  Bool.pick(String, busy_code(code), "busy", "free")

def check_model(m: B.Model, +role: String) -> IO(Unit):
  match m:
    case B.Model{+name, _, _, _, _, _, _, _, _, _, binary, _, weights_dir, weights_files, _, +port, _}:
      do IO<Unit>:
        engine : Bool <- readable(binary)
        weights : Bool <- readable(join(weights_dir, first_file(weights_files)))
        code : Nat <- W.reach("127.0.0.1", U32.from_nat(port))
        IO.print("kami-draft: " ++ role ++ " " ++ name ++ ": engine " ++ presence(engine) ++ ", weights " ++ presence(weights) ++ ", port " ++ Nat.show(port) ++ " " ++ listening(code))

def yes(ok: Bool) -> String:
  match ok:
    case True{}:
      "yes"
    case False{}:
      "no"

def shown_caller(who: K.Caller) -> String:
  match who:
    case K.Agent{}:
      "yes"
    case K.Plain{}:
      "no"
    case K.Unclear{}:
      "unknown"

# Prints input counts, model names and machine state. Missing model files
# are diagnostic here, not a failing exit status.
def check(job_arg: String) -> IO(Unit):
  do IO<Unit>:
    +job_path : String <- F.absolute(job_arg)
    +job : B.Job <- load_job(job_path)
    +job_dir : String = B.directory(job_path)
    +thread_file : String = join(job_dir, B.thread(job))
    +messages : List<&2, M.Message> <- load_thread(thread_file)
    sources : List<&2, T.Source> <- load_sources(job_dir, thread_file, B.sources(job))
    IO.print("kami-draft: job ok (invented: " ++ yes(B.invented(job)) ++ "), " ++ Nat.show(List.length(&2, M.Message, M.conversation(messages))) ++ " messages, " ++ Nat.show(M.count_drafts(messages)) ++ " drafts excluded, " ++ Nat.show(List.length(&2, T.Source, sources)) ++ " sources")
    check_model(B.writer(job), "writer")
    check_model(B.judge(job), "judge")
    free : Maybe<&2, Nat> <- free_memory()
    who : K.Caller <- who_calls()
    IO.print("kami-draft: free memory " ++ shown_free(free) ++ " (writer needs " ++ Nat.show(B.free_writer(job)) ++ "%, judge " ++ Nat.show(B.free_judge(job)) ++ "%); inside an agent session: " ++ shown_caller(who))

def seal_receipt(+out: String, +store: T.Store) -> IO(Unit):
  do IO<Unit>:
    +rehearsal : Bool = D.rehearsal(store)
    who : K.Caller <- who_calls()
    allow(K.gate(Bool.not(rehearsal), rehearsal, who))
    +done : T.Store = D.sealed(store)
    write_outputs(done, out)
    F.replace(out ++ "/receipt.json", R.encode(done))
    IO.print("kami-draft: sealed as reviewed by the author; letter.md and disclosure.md rewritten")

# The author's confirmation of review and approval updates the statement,
# the selected standard quotation and the review field.
def seal(out_arg: String) -> IO(Unit):
  do IO<Unit>:
    +out : String <- F.absolute(out_arg)
    store : T.Store <- load_receipt(out ++ "/receipt.json")
    seal_receipt(out, store)

# Renders a receipt again, without any model.
def replay(receipt: String, +out_arg: String) -> IO(Unit):
  do IO<Unit>:
    +store : T.Store <- load_receipt(receipt)
    F.make_directory(out_arg)
    write_outputs(store, out_arg)
    F.replace(out_arg ++ "/receipt.json", R.encode(store))
    IO.print("kami-draft: replayed into " ++ out_arg)

def print_labels(list: List<&2, L.Label>) -> IO(Unit):
  match list:
    case Nil{}:
      IO.pure(Unit, Unit{})
    case l <> rest:
      do IO<Unit>:
        IO.print(J.quote(L.text(l), ""))
        print_labels(rest)

def print_prompts() -> IO(Unit):
  do IO<Unit>:
    IO.print("reply: " ++ P.reply_system("{language}", "{author}"))
    IO.print("readers: " ++ P.readers_system(3n))
    IO.print("questions: " ++ P.questions_system(3n))
    IO.print("explain: " ++ P.explain_system("{language}"))
    IO.print("judge: " ++ P.judge_instruction(0n))
    IO.print("blocks: " ++ J.quote(P.block("NAME", "{quoted material}"), ""))
    IO.print("mail: From: / Date: / Subject: lines before each | -prefixed body, --- between messages")

# ---------------------------------------------------------------------------
# Steps that run inside the sandbox
# ---------------------------------------------------------------------------
def probe_child(port: String, other: String) -> IO(Unit):
  do IO<Unit>:
    outside : Nat <- W.reach("1.1.1.1", 443)
    loopback : Nat <- W.reach("127.0.0.1", U32.from_nat(Maybe.default(&2, Nat, Nat.read(port), 0n)))
    unlisted : Nat <- W.reach("127.0.0.1", U32.from_nat(Maybe.default(&2, Nat, Nat.read(other), 0n)))
    IO.print("outside " ++ Nat.show(outside))
    IO.print("loopback " ++ Nat.show(loopback))
    IO.print("other " ++ Nat.show(unlisted))

def write_step(+job_path: String, out: String) -> IO(Unit):
  do IO<Unit>:
    +job : B.Job <- load_job(job_path)
    step_gate(B.invented(job))
    write_phase(job, out)

def judge_step(job_path: String, out: String) -> IO(Unit):
  do IO<Unit>:
    +job : B.Job <- load_job(job_path)
    step_gate(B.invented(job))
    judge_phase(job, out)

# ---------------------------------------------------------------------------
# Command line
# ---------------------------------------------------------------------------
def usage() -> IO(Unit):
  do IO<Unit>:
    IO.print("kami-draft run JOB.json OUTDIR        the real run, in a plain terminal")
    IO.print("kami-draft rehearse JOB.json OUTDIR   an invented job, anywhere")
    IO.print("kami-draft check JOB.json             inputs, model names and machine status")
    IO.print("kami-draft verify OUTDIR              the files against their receipt")
    IO.print("kami-draft seal OUTDIR                record your review and approval")
    IO.print("kami-draft replay RECEIPT.json OUTDIR render a receipt, no model")
    IO.print("kami-draft labels | prompts           output labels or prompt templates")

def pick_inner(is_probe: Bool, is_write: Bool, is_judge: Bool, a: String, b: String) -> IO(Unit):
  match is_probe is_write is_judge:
    case True{} _ _:
      probe_child(a, b)
    case False{} True{} _:
      write_step(a, b)
    case False{} False{} True{}:
      judge_step(a, b)
    case False{} False{} False{}:
      usage()

def inner_step(+step: String, args: List<String>) -> IO(Unit):
  match args:
    case a <> b <> _:
      pick_inner(String.eq(step, "probe"), String.eq(step, "write"), String.eq(step, "judge"), a, b)
    case a <> Nil{}:
      render_phase(a)
    case _:
      usage()

def inner(args: List<String>) -> IO(Unit):
  match args:
    case step <> rest:
      inner_step(step, rest)
    case Nil{}:
      usage()

type Command is Data:
  Run{}
  Rehearse{}
  Check{}
  Verify{}
  Seal{}
  Replay{}
  Labels{}
  Prompts{}
  Inner{}
  Unknown{}

def command_named(+word: String) -> Command:
  Bool.pick(Command, String.eq(word, "run"), Run{},
    Bool.pick(Command, String.eq(word, "rehearse"), Rehearse{},
      Bool.pick(Command, String.eq(word, "check"), Check{},
        Bool.pick(Command, String.eq(word, "verify"), Verify{},
          Bool.pick(Command, String.eq(word, "seal"), Seal{},
            Bool.pick(Command, String.eq(word, "replay"), Replay{},
              Bool.pick(Command, String.eq(word, "labels"), Labels{},
                Bool.pick(Command, String.eq(word, "prompts"), Prompts{},
                  Bool.pick(Command, String.eq(word, "inner"), Inner{}, Unknown{})))))))))

def one_argument(command: Command, a: String) -> IO(Unit):
  match command:
    case Check{}:
      check(a)
    case Verify{}:
      do IO<Unit>:
        out : String <- F.absolute(a)
        verify_outputs(out)
    case Seal{}:
      seal(a)
    case _:
      usage()

def two_arguments(command: Command, program: String, a: String, b: String) -> IO(Unit):
  match command:
    case Run{}:
      compose(True{}, program, a, b)
    case Rehearse{}:
      compose(False{}, program, a, b)
    case Replay{}:
      replay(a, b)
    case _:
      usage()

def with_arguments(command: Command, program: String, args: List<String>) -> IO(Unit):
  match command args:
    case Inner{} more:
      inner(more)
    case Labels{} _:
      print_labels(L.all())
    case Prompts{} _:
      print_prompts()
    case c a <> Nil{}:
      one_argument(c, a)
    case c a <> b <> Nil{}:
      two_arguments(c, program, a, b)
    case _ _:
      usage()

def dispatch(args: List<String>) -> IO(Unit):
  match args:
    case program <> word <> rest:
      with_arguments(command_named(word), program, rest)
    case _:
      usage()

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    dispatch(args)
