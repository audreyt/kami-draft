# What may start: the real run (only from a plain terminal that can be told
# apart from an agent), a model server (only the hashed binary, on a free port,
# with enough memory, in a sandbox) and the model phases (only behind a sandbox
# that the probe has seen working). And what may be stopped: only what we
# started.

import Base
import ./types.bend as T
import ./jget.bend as G
import ./lines.bend as N

# Environment variables that agent harnesses set in the shells they drive. A
# login shell may export other variables of theirs, so only these exact names count.
def agent_variables() -> List<&2, String>:
  ["PI_CODING_AGENT", "PI_SESSION_ID", "PI_SESSION_FILE", "SENPI_RUNTIME", "SENPI_KILL_GUARD_AGENT_PID", "OMO_NATIVE", "CLAUDECODE", "CLAUDE_CODE_ENTRYPOINT", "CLAUDE_AGENT_SDK_VERSION", "CODEX_SANDBOX", "CODEX_SANDBOX_NETWORK_DISABLED", "CODEX_THREAD_ID", "CODEX_CI", "OPENCODE", "GEMINI_CLI", "CURSOR_AGENT", "AGENT"]

# Coding agents that may stand above this process.
def agent_programs() -> List<&2, String>:
  ["omo", "senpi", "claude", "codex", "opencode", "gemini", "agy", "cursor-agent", "aider", "goose", "crush", "amp", "droid", "qwen", "kimi", "copilot", "pi"]

# Programs whose first argument names what really runs.
def interpreters() -> List<&2, String>:
  ["bun", "node", "python", "python3", "deno", "sh", "bash", "zsh"]

def base_name(path: String) -> String:
  Maybe.default(&2, String, List.last(&2, String, String.split(path, '/')), "")

def keep_word(empty: Bool, w: String, rest: List<&2, String>) -> List<&2, String>:
  match empty:
    case True{}:
      rest
    case False{}:
      w <> rest

def non_empty(words: List<&2, String>) -> List<&2, String>:
  match words:
    case Nil{}:
      Nil{}
    case +w <> rest:
      keep_word(String.is_empty(w), w, non_empty(rest))

def words(line: String) -> List<&2, String>:
  non_empty(String.split(line, ' '))

def argument_is_agent(rest: List<&2, String>) -> Bool:
  match rest:
    case Nil{}:
      False{}
    case s <> _:
      G.member(agent_programs(), base_name(s))

def command_words(parts: List<&2, String>) -> Bool:
  match parts:
    case Nil{}:
      False{}
    case first <> rest:
      +program = base_name(first)
      Bool.or(G.member(agent_programs(), program), Bool.and(G.member(interpreters(), program), argument_is_agent(rest)))

def is_agent_command(command: String) -> Bool:
  command_words(words(command))

def any_agent_command(commands: List<&2, String>) -> Bool:
  match commands:
    case Nil{}:
      False{}
    case c <> rest:
      Bool.or(is_agent_command(c), any_agent_command(rest))

def any_agent_variable(names: List<&2, String>) -> Bool:
  match names:
    case Nil{}:
      False{}
    case n <> rest:
      Bool.or(G.member(agent_variables(), n), any_agent_variable(rest))

def inside_agent(names: List<&2, String>, commands: List<&2, String>) -> Bool:
  Bool.or(any_agent_variable(names), any_agent_command(commands))

def first_part(parts: List<&2, String>) -> String:
  match parts:
    case Nil{}:
      ""
    case x <> _:
      x

type Proc is Data:
  Proc{pid: Nat, parent: Nat, command: String}

def proc_from(pid: Maybe<&2, Nat>, parent: Maybe<&2, Nat>, rest: List<&2, String>) -> Maybe<&2, Proc>:
  match pid parent:
    case Some{p} Some{q}:
      Some{Proc{p, q, String.join(rest, " ")}}
    case _ _:
      None{}

def proc_words(parts: List<&2, String>) -> Maybe<&2, Proc>:
  match parts:
    case p <> q <> rest:
      proc_from(Nat.read(p), Nat.read(q), rest)
    case _:
      None{}

def add_proc(p: Maybe<&2, Proc>, rest: List<&2, Proc>) -> List<&2, Proc>:
  match p:
    case Some{x}:
      x <> rest
    case None{}:
      rest

# The lines of `ps -axo pid=,ppid=,command=`.
def processes(lines: List<&2, String>) -> List<&2, Proc>:
  match lines:
    case Nil{}:
      Nil{}
    case line <> rest:
      add_proc(proc_words(words(line)), processes(rest))

def pick_proc(same: Bool, p: Proc, later: Maybe<&2, Proc>) -> Maybe<&2, Proc>:
  match same:
    case True{}:
      Some{p}
    case False{}:
      later

def proc_pid(p: Proc) -> Nat:
  match p:
    case Proc{pid, _, _}:
      pid

def proc_of(list: List<&2, Proc>, +pid: Nat) -> Maybe<&2, Proc>:
  match list:
    case Nil{}:
      None{}
    case +p <> rest:
      pick_proc(Nat.is_eq(proc_pid(p), pid), p, proc_of(rest, pid))

def add_command(command: String, rest: Maybe<&2, List<&2, String>>) -> Maybe<&2, List<&2, String>>:
  match rest:
    case Some{commands}:
      Some{command <> commands}
    case None{}:
      None{}

def step_up(m: Maybe<&2, Proc>, next: Nat -> Maybe<&2, List<&2, String>>) -> Maybe<&2, List<&2, String>>:
  match m:
    case None{}:
      None{}
    case Some{Proc{_, parent, command}}:
      add_command(command, next(parent))

def climbed(top: Bool, m: Maybe<&2, Proc>, next: Nat -> Maybe<&2, List<&2, String>>) -> Maybe<&2, List<&2, String>>:
  match top:
    case True{}:
      Some{Nil{}}
    case False{}:
      step_up(m, next)

# The commands of this process and of everything above it, up to the first
# process (whose parent is 0). None when the chain breaks off or is deeper than
# `fuel`: then nobody knows what stands above.
def ancestry(+list: List<&2, Proc>, fuel: Nat, +pid: Nat) -> Maybe<&2, List<&2, String>>:
  match fuel:
    case 0n:
      None{}
    case 1n+more:
      climbed(Nat.is_eq(pid, 0n), proc_of(list, pid), parent => ancestry(list, more, parent))

# Who runs this: an agent, a person in a plain terminal, or nobody can tell.
type Caller is Data:
  Agent{}
  Plain{}
  Unclear{}

def told(agent: Bool) -> Caller:
  match agent:
    case True{}:
      Agent{}
    case False{}:
      Plain{}

def untold(marked: Bool) -> Caller:
  match marked:
    case True{}:
      Agent{}
    case False{}:
      Unclear{}

def caller(+names: List<&2, String>, chain: Maybe<&2, List<&2, String>>) -> Caller:
  match chain:
    case Some{commands}:
      told(inside_agent(names, commands))
    case None{}:
      untold(any_agent_variable(names))

type Verdict is Data:
  Allow{}
  AgentSession{}
  UnknownCaller{}
  NotInvented{}

# The real run starts only from a plain terminal; a rehearsal runs anywhere but
# only on a job that says it is invented.
def gate(real: Bool, invented: Bool, who: Caller) -> Verdict:
  match real invented who:
    case True{} _ Agent{}:
      AgentSession{}
    case True{} _ Unclear{}:
      UnknownCaller{}
    case True{} _ Plain{}:
      Allow{}
    case False{} True{} _:
      Allow{}
    case False{} False{} _:
      NotInvented{}

# A model step runs only where the outside is refused (EPERM, code 1), and a
# real one never where an agent variable is set.
def step_allowed(made_up: Bool, marked: Bool, outside: Nat) -> Bool:
  Bool.and(Nat.is_eq(outside, 1n), Bool.or(made_up, Bool.not(marked)))

# A model server is started only on a port that nothing listens on.
def may_start(busy: Bool) -> Bool:
  Bool.not(busy)

def percent_of(parts: List<&2, String>) -> Maybe<&2, Nat>:
  match parts:
    case _ <> value <> _:
      Nat.read(first_part(String.split(String.trim(value), '%')))
    case _:
      None{}

def pick_percent(here: Bool, line: String, later: Maybe<&2, Nat>) -> Maybe<&2, Nat>:
  match here:
    case True{}:
      percent_of(String.split(line, ':'))
    case False{}:
      later

# "System-wide memory free percentage: 82%" from `memory_pressure -Q`.
def free_percent(lines: List<&2, String>) -> Maybe<&2, Nat>:
  match lines:
    case Nil{}:
      None{}
    case +line <> rest:
      pick_percent(String.contains(line, "free percentage"), line, free_percent(rest))

def enough_free(free: Maybe<&2, Nat>, needed: Nat) -> Bool:
  match free:
    case Some{f}:
      Nat.is_ge(f, needed)
    case None{}:
      False{}

# ---------------------------------------------------------------------------
# The sandbox. Codes from the probe: 0 connected, 1 EPERM, 61 ECONNREFUSED.
# ---------------------------------------------------------------------------
def facts(outside: Nat, loopback: Nat, other: Nat) -> T.Sandbox:
  +code = loopback
  T.Sandbox{Nat.is_eq(outside, 1n), Bool.or(Nat.is_eq(code, 0n), Nat.is_eq(code, 61n)), Nat.is_eq(other, 1n)}

def sandboxed(s: T.Sandbox) -> Bool:
  match s:
    case T.Sandbox{a, b, c}:
      Bool.and(a, Bool.and(b, c))

def quote_free(+s: String) -> Bool:
  Bool.not(Bool.or(String.contains(s, "\""), String.contains(s, "\\")))

def allow_ports(ports: List<&2, Nat>) -> String:
  match ports:
    case Nil{}:
      ""
    case p <> rest:
      "(allow network-outbound (remote ip \"localhost:" ++ Nat.show(p) ++ "\"))\n" ++ allow_ports(rest)

# A profile that lets the child read, write into the run directory and talk to
# the given loopback ports. None when a path could break out of the profile.
def profile_from(ok: Bool, self: String, out: String, ports: List<&2, Nat>) -> Maybe<&2, String>:
  match ok:
    case True{}:
      Some{"(version 1)\n(deny default)\n(allow process-exec (literal \"" ++ self ++ "\"))\n(allow file-read*)\n(allow file-write* (subpath \"" ++ out ++ "\"))\n(allow sysctl-read)\n(allow file-write* (literal \"/dev/tty\"))\n(allow file-ioctl (literal \"/dev/tty\"))\n" ++ allow_ports(ports)}
    case False{}:
      None{}

def profile(+self: String, +out: String, ports: List<&2, Nat>) -> Maybe<&2, String>:
  profile_from(Bool.and(quote_free(self), quote_free(out)), self, out, ports)

# ---------------------------------------------------------------------------
# The model server: it receives the mail, so it gets no network but connections
# to its own loopback port, and it is always the binary that was hashed.
# ---------------------------------------------------------------------------
def server_profile(+port: Nat) -> String:
  "(version 1)\n(allow default)\n(deny network*)\n(allow network-bind (local ip \"localhost:" ++ Nat.show(port) ++ "\"))\n(allow network-inbound (local ip \"localhost:" ++ Nat.show(port) ++ "\"))\n"

# What the probe must see under that profile: nothing outside, nothing else local.
def server_sandboxed(s: T.Sandbox) -> Bool:
  match s:
    case T.Sandbox{outside, _, other}:
      Bool.and(outside, other)

def names_weights(args: List<&2, String>) -> Bool:
  match args:
    case Nil{}:
      False{}
    case +a <> rest:
      Bool.or(Bool.or(String.eq(a, "{weights}"), String.eq(a, "{weights_dir}")), names_weights(rest))

def no_path(args: List<&2, String>) -> Bool:
  match args:
    case Nil{}:
      True{}
    case a <> rest:
      Bool.and(Bool.not(String.contains(a, "/")), no_path(rest))

def server_args_ok(+args: List<&2, String>) -> Bool:
  Bool.and(names_weights(args), no_path(args))

def launch_argv(profile: String, binary: String, args: List<String>) -> List<String>:
  "/usr/bin/sandbox-exec" <> "-f" <> profile <> "/usr/bin/nice" <> "-n" <> "10" <> binary <> args

# /bin/test THREAD -ef SOURCE: 0 means the same file, even under a
# different name. Only a negative comparison permits reading the source.
def source_allowed(status: Nat) -> Bool:
  match status:
    case 0n:
      False{}
    case 1n:
      True{}
    case _:
      False{}

# ---------------------------------------------------------------------------
# Stopping: only the process our own start printed, and what grew from it.
# ---------------------------------------------------------------------------
def pid_if(ok: Bool, text: String) -> Maybe<&2, String>:
  match ok:
    case True{}:
      Some{text}
    case False{}:
      None{}

# Digits only, and never 0 (the whole process group) or 1.
def own_pid(printed: String) -> Maybe<&2, String>:
  +text = String.trim(printed)
  pid_if(Bool.and(N.all_digits(text), Nat.is_ge(Maybe.default(&2, Nat, Nat.read(text), 0n), 2n)), text)

def up_from(m: Maybe<&2, Proc>, up: Nat -> Bool) -> Bool:
  match m:
    case None{}:
      False{}
    case Some{Proc{_, parent, _}}:
      up(parent)

def here_or_above(here: Bool, m: Maybe<&2, Proc>, up: Nat -> Bool) -> Bool:
  match here:
    case True{}:
      True{}
    case False{}:
      up_from(m, up)

def descends(+list: List<&2, Proc>, fuel: Nat, +pid: Nat, +root: Nat) -> Bool:
  match fuel:
    case 0n:
      False{}
    case 1n+more:
      here_or_above(Nat.is_eq(pid, root), proc_of(list, pid), parent => descends(list, more, parent, root))

def keep_pid(ours: Bool, pid: Nat, rest: List<&2, Nat>) -> List<&2, Nat>:
  match ours:
    case True{}:
      pid <> rest
    case False{}:
      rest

# Our server and everything started from it.
def tree(+all: List<&2, Proc>, rest: List<&2, Proc>, +root: Nat) -> List<&2, Nat>:
  match rest:
    case Nil{}:
      Nil{}
    case +p <> more:
      keep_pid(descends(all, 32n, proc_pid(p), root), proc_pid(p), tree(all, more, root))

def all_descend(+list: List<&2, Proc>, listeners: List<&2, Nat>, +root: Nat) -> Bool:
  match listeners:
    case Nil{}:
      True{}
    case l <> more:
      Bool.and(descends(list, 32n, l, root), all_descend(list, more, root))

# Something listens on our port, and every listener is of our server's tree.
def owned(list: List<&2, Proc>, +listeners: List<&2, Nat>, root: Nat) -> Bool:
  match listeners:
    case Nil{}:
      False{}
    case _:
      all_descend(list, listeners, root)

def add_nat(n: Maybe<&2, Nat>, rest: List<&2, Nat>) -> List<&2, Nat>:
  match n:
    case Some{x}:
      x <> rest
    case None{}:
      rest

def is_lower_hex_code(+c: U32) -> Bool:
  Bool.or(Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)), Bool.and(U32.is_ge(c, 97), U32.is_le(c, 102)))

def all_lower_hex(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{Chr{c}, rest}:
      Bool.and(is_lower_hex_code(c), all_lower_hex(rest))

def is_sha256(+s: String) -> Bool:
  Bool.and(Nat.is_eq(String.length(s), 64n), all_lower_hex(s))

def shift_port(room: Bool, port: U32) -> U32:
  match room:
    case True{}:
      (port + 1000 : U32)
    case False{}:
      (port - 1000 : U32)

def probe_other_port_u32(+port: U32) -> U32:
  shift_port(U32.is_le(port, 64535), port)

def probe_other_port(port: Nat) -> Nat:
  U32.to_nat(probe_other_port_u32(U32.from_nat(port)))

def self_path_ok(+path: String) -> Bool:
  Bool.and(N.is_clean(path),
    Bool.and(String.starts_with(path, "/"),
      Bool.and(Bool.not(String.ends_with(path, "/")), quote_free(path))))

def no_parent_seg(parts: List<&2, String>) -> Bool:
  match parts:
    case Nil{}:
      True{}
    case p <> rest:
      Bool.and(Bool.not(String.eq(p, "..")), no_parent_seg(rest))

def is_stdin_target(+path: String) -> Bool:
  Bool.or(String.eq(path, "/dev/stdin"), String.eq(path, "/dev/fd/0"))

# Paths passed to `/usr/bin/openssl dgst -sha256 -r <path>` must be clean
# absolute file paths (never option-like tokens such as `-` or `--`, and never
# stdin device aliases), so `--` is omitted and LibreSSL on macOS accepts it.
def hash_path_ok(+path: String) -> Bool:
  Bool.and(N.is_clean(path),
    Bool.and(String.starts_with(path, "/"),
      Bool.and(Bool.not(String.ends_with(path, "/")),
        Bool.and(Bool.not(is_stdin_target(path)), no_parent_seg(String.split(path, '/'))))))

def openssl_digest_argv(+path: String) -> Maybe<&1, List<String>>:
  Bool.pick(Maybe<&1, List<String>>, hash_path_ok(path),
    Some{["dgst", "-sha256", "-r", path]},
    None{})

def lsof_txt_step(is_txt: Bool, is_other_fd: Bool, is_path: Bool, in_txt: Bool, line: String, next: Bool -> Maybe<&2, String>) -> Maybe<&2, String>:
  match is_txt is_other_fd is_path:
    case True{} _ _:
      next(True{})
    case False{} True{} _:
      next(False{})
    case False{} False{} True{}:
      Some{String.drop(line, 1n)}
    case False{} False{} False{}:
      next(in_txt)

def lsof_txt_go(lines: List<&2, String>, +in_txt: Bool) -> Maybe<&2, String>:
  match lines:
    case Nil{}:
      None{}
    case +line <> rest:
      lsof_txt_step(String.eq(line, "ftxt"), String.starts_with(line, "f"), Bool.and(in_txt, String.starts_with(line, "n/")), in_txt, line, state => lsof_txt_go(rest, state))

# First executable path (`ftxt` -> `n/...`) from `lsof -a -p PID -d txt -Fn`.
# Ignores warnings, process headers and non-txt descriptors.
def lsof_txt_path(lines: List<&2, String>) -> Maybe<&2, String>:
  lsof_txt_go(lines, False{})

# The lines of `lsof -t`.
def pids(lines: List<&2, String>) -> List<&2, Nat>:
  match lines:
    case Nil{}:
      Nil{}
    case line <> rest:
      add_nat(Nat.read(String.trim(line)), pids(rest))
