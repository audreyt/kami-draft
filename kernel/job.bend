# The job file, decoded once. A key that is not listed here is refused, so no
# setting can slip in unread.

import Base
import ../lib/json.bend as J
import ./jget.bend as G
import ./types.bend as T
import ./gate.bend as K
import ./lines.bend as N

# `commit` and the two sha256 are what the author declares; the program hashes
# the engine binary and the weight files itself and refuses a mismatch.
type Model is Data:
  Model{name: String, repo: String, revision: String, file: String, quantisation: String, engine: String, commit: String, machine: String, api_model: String, engine_dir: String, binary: String, binary_sha256: String, weights_dir: String, weights_files: List<&2, String>, weights_sha256: String, port: Nat, server: List<&2, String>}

type SourceRef is Data:
  SourceRef{file: String, cite: String, section: String, standard: Bool, explain: Bool}

type Job is Data:
  Job{invented: Bool, language: String, author: String, choices: List<&2, T.Choice>, thread: String, sources: List<&2, SourceRef>, writer: Model, judge: Model, readers: Nat, questions: Nat, free_writer: Nat, free_judge: Nat}

def want(-A: Data, m: Maybe<&2, A>, what: String) -> Result<&2, &2, String, A>:
  match m:
    case Some{x}:
      Done{x}
    case None{}:
      Fail{"job: missing or wrong " ++ what}

def closed(ok: Bool, what: String) -> Result<&2, &2, String, Unit>:
  match ok:
    case True{}:
      Done{Unit{}}
    case False{}:
      Fail{"job: unknown key or not an object in " ++ what}

def no_parent_segments(parts: List<&2, String>) -> Bool:
  match parts:
    case Nil{}:
      True{}
    case p <> rest:
      Bool.and(Bool.not(String.eq(p, "..")), no_parent_segments(rest))

def no_dot_or_empty_segments(parts: List<&2, String>) -> Bool:
  match parts:
    case Nil{}:
      True{}
    case +p <> rest:
      Bool.and(Bool.not(String.is_empty(p)),
        Bool.and(Bool.not(String.eq(p, ".")),
          Bool.and(Bool.not(String.eq(p, "..")), no_dot_or_empty_segments(rest))))

def is_stdin_path(+path: String) -> Bool:
  Bool.or(String.eq(path, "/dev/stdin"), String.eq(path, "/dev/fd/0"))

def dir_path_ok(+path: String) -> Bool:
  Bool.and(N.is_clean(path),
    Bool.and(String.starts_with(path, "/"),
      Bool.and(Bool.not(String.eq(path, "/")), no_parent_segments(String.split(path, '/')))))

def binary_path_ok(+path: String) -> Bool:
  Bool.and(dir_path_ok(path),
    Bool.and(Bool.not(String.ends_with(path, "/")), Bool.not(is_stdin_path(path))))

def weight_file_ok(+file: String) -> Bool:
  Bool.and(N.is_clean(file), no_dot_or_empty_segments(String.split(file, '/')))

def all_weight_files_ok(files: List<&2, String>) -> Bool:
  match files:
    case Nil{}:
      True{}
    case f <> rest:
      Bool.and(weight_file_ok(f), all_weight_files_ok(rest))

def weights_list_ok(files: List<&2, String>) -> Bool:
  match files:
    case Nil{}:
      False{}
    case f <> rest:
      all_weight_files_ok(f <> rest)

def model_paths_ok(engine_dir: String, binary: String, weights_dir: String, weights_files: List<&2, String>) -> Bool:
  Bool.and(dir_path_ok(engine_dir),
    Bool.and(binary_path_ok(binary),
      Bool.and(dir_path_ok(weights_dir), weights_list_ok(weights_files))))

def port_u32_ok(+p: U32) -> Bool:
  Bool.and(U32.is_ge(p, 1), U32.is_le(p, 65535))

def port_u32_step(ok: Bool, acc: U32, c: U32) -> Maybe<&2, U32>:
  match ok:
    case True{}:
      Some{(acc * 10 + (c - 48) : U32)}
    case False{}:
      None{}

def port_u32_go(s: String, cur: Maybe<&2, U32>) -> Maybe<&2, U32>:
  match s cur:
    case _ None{}:
      None{}
    case SNil{} Some{+acc}:
      Bool.pick(Maybe<&2, U32>, port_u32_ok(acc), Some{acc}, None{})
    case SCon{Chr{+c}, rest} Some{+acc}:
      port_u32_go(rest, port_u32_step(Bool.and(Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)), U32.is_le(acc, 6553)), acc, c))

def port_u32_from_text(+s: String) -> Maybe<&2, U32>:
  Bool.pick(Maybe<&2, U32>, Bool.not(String.is_empty(s)), port_u32_go(s, Some{0}), None{})

def port_from_u32(m: Maybe<&2, U32>) -> Maybe<&2, Nat>:
  match m:
    case Some{p}:
      Some{U32.to_nat(p)}
    case None{}:
      None{}

def port_of(m: Maybe<&2, J.Json>) -> Maybe<&2, Nat>:
  match m:
    case Some{J.JNumber{t}}:
      port_from_u32(port_u32_from_text(t))
    case _:
      None{}

def paths_checked(ok: Bool, at: String) -> Result<&2, &2, String, Unit>:
  match ok:
    case True{}:
      Done{Unit{}}
    case False{}:
      Fail{"job: " ++ at ++ " needs absolute clean engine_dir, binary and weights_dir, and non-empty relative weights_files"}

# The program a server runs is always the hashed binary, so the job gives its
# arguments only (see kernel/gate.bend).
def server_only(ok: Bool, server: List<&2, String>, at: String) -> Result<&2, &2, String, List<&2, String>>:
  match ok:
    case True{}:
      Done{server}
    case False{}:
      Fail{"job: " ++ at ++ ".server takes only arguments, names the weights as {weights} or {weights_dir} and holds no path"}

def server_checked(+server: List<&2, String>, at: String) -> Result<&2, &2, String, List<&2, String>>:
  server_only(K.server_args_ok(server), server, at)

def model_keys() -> List<&2, String>:
  ["name", "repo", "revision", "file", "quantisation", "engine", "commit", "machine", "api_model", "engine_dir", "binary", "binary_sha256", "weights_dir", "weights_files", "weights_sha256", "port", "server"]

def single_line_text(m: Maybe<&2, String>) -> Maybe<&2, String>:
  match m:
    case Some{+s}:
      Bool.pick(Maybe<&2, String>, N.is_single_line(s), Some{s}, None{})
    case None{}:
      None{}

def visible_line_text(m: Maybe<&2, String>) -> Maybe<&2, String>:
  match m:
    case Some{+s}:
      Bool.pick(Maybe<&2, String>, Bool.and(N.is_single_line(s), N.has_visible(s)), Some{s}, None{})
    case None{}:
      None{}

def model(+x: J.Json, +at: String) -> Result<&2, &2, String, Model>:
  do Result<&2, &2, String, Model>:
    ok : Unit <- closed(G.only(x, model_keys()), at)
    name : String <- want(String, visible_line_text(G.text(G.get(x, "name"))), at ++ ".name")
    repo : String <- want(String, single_line_text(G.text(G.get(x, "repo"))), at ++ ".repo")
    revision : String <- want(String, single_line_text(G.text(G.get(x, "revision"))), at ++ ".revision")
    file : String <- want(String, single_line_text(G.text(G.get(x, "file"))), at ++ ".file")
    quantisation : String <- want(String, single_line_text(G.text(G.get(x, "quantisation"))), at ++ ".quantisation")
    engine : String <- want(String, single_line_text(G.text(G.get(x, "engine"))), at ++ ".engine")
    commit : String <- want(String, single_line_text(G.text(G.get(x, "commit"))), at ++ ".commit")
    machine : String <- want(String, single_line_text(G.text(G.get(x, "machine"))), at ++ ".machine")
    api_model : String <- want(String, visible_line_text(G.text(G.get(x, "api_model"))), at ++ ".api_model")
    +engine_dir : String <- want(String, G.text(G.get(x, "engine_dir")), at ++ ".engine_dir")
    +binary : String <- want(String, G.text(G.get(x, "binary")), at ++ ".binary")
    binary_sha256 : String <- want(String, G.text(G.get(x, "binary_sha256")), at ++ ".binary_sha256")
    +weights_dir : String <- want(String, G.text(G.get(x, "weights_dir")), at ++ ".weights_dir")
    +weights_files : List<&2, String> <- want(List<&2, String>, G.texts_of(G.list(G.get(x, "weights_files"))), at ++ ".weights_files")
    paths_ok : Unit <- paths_checked(model_paths_ok(engine_dir, binary, weights_dir, weights_files), at)
    weights_sha256 : String <- want(String, G.text(G.get(x, "weights_sha256")), at ++ ".weights_sha256")
    port : Nat <- want(Nat, port_of(G.get(x, "port")), at ++ ".port")
    listed : List<&2, String> <- want(List<&2, String>, G.texts_of(G.list(G.get(x, "server"))), at ++ ".server")
    server : List<&2, String> <- server_checked(listed, at)
    return Model{name, repo, revision, file, quantisation, engine, commit, machine, api_model, engine_dir, binary, binary_sha256, weights_dir, weights_files, weights_sha256, port, server}

def source(+x: J.Json) -> Result<&2, &2, String, SourceRef>:
  do Result<&2, &2, String, SourceRef>:
    ok : Unit <- closed(G.only(x, ["file", "cite", "section", "standard", "explain"]), "sources")
    file : String <- want(String, single_line_text(G.text(G.get(x, "file"))), "sources.file")
    cite : String <- want(String, single_line_text(G.text(G.get(x, "cite"))), "sources.cite")
    section : String <- want(String, G.optional_text(G.get(x, "section")), "sources.section")
    standard : Bool <- want(Bool, G.flag(G.get(x, "standard")), "sources.standard")
    explain : Bool <- want(Bool, G.flag(G.get(x, "explain")), "sources.explain")
    return SourceRef{file, cite, section, standard, explain}

def add_source(s: Result<&2, &2, String, SourceRef>, rest: Result<&2, &2, String, List<&2, SourceRef>>) -> Result<&2, &2, String, List<&2, SourceRef>>:
  match s rest:
    case Fail{e} _:
      Fail{e}
    case Done{_} Fail{e}:
      Fail{e}
    case Done{x} Done{xs}:
      Done{x <> xs}

def all_sources(values: List<&2, J.Json>) -> Result<&2, &2, String, List<&2, SourceRef>>:
  match values:
    case Nil{}:
      Done{Nil{}}
    case v <> rest:
      add_source(source(v), all_sources(rest))

def choice_from(field: Maybe<&2, String>, value: Maybe<&2, String>, ok: Bool) -> Maybe<&2, T.Choice>:
  match field value ok:
    case Some{f} Some{v} True{}:
      Some{T.Choice{f, v}}
    case _ _ _:
      None{}

def add_choice(c: Maybe<&2, T.Choice>, rest: Maybe<&2, List<&2, T.Choice>>) -> Maybe<&2, List<&2, T.Choice>>:
  match c rest:
    case Some{x} Some{xs}:
      Some{x <> xs}
    case _ _:
      None{}

def choice(+x: J.Json) -> Maybe<&2, T.Choice>:
  choice_from(single_line_text(G.text(G.get(x, "field"))), single_line_text(G.text(G.get(x, "value"))), G.only(x, ["field", "value"]))

def all_choices(values: List<&2, J.Json>) -> Maybe<&2, List<&2, T.Choice>>:
  match values:
    case Nil{}:
      Some{Nil{}}
    case v <> rest:
      add_choice(choice(v), all_choices(rest))

def choices_of(m: Maybe<&2, List<&2, J.Json>>) -> Maybe<&2, List<&2, T.Choice>>:
  match m:
    case Some{values}:
      all_choices(values)
    case None{}:
      None{}

def sources_of(m: Maybe<&2, List<&2, J.Json>>) -> Result<&2, &2, String, List<&2, SourceRef>>:
  match m:
    case Some{values}:
      all_sources(values)
    case None{}:
      Fail{"job: missing or wrong sources"}

def sub(m: Maybe<&2, J.Json>, what: String) -> Result<&2, &2, String, J.Json>:
  want(J.Json, m, what)

def job_keys() -> List<&2, String>:
  ["invented", "language", "author", "choices", "thread", "sources", "writer", "judge", "audience", "min_free_percent"]

def decode(+x: J.Json) -> Result<&2, &2, String, Job>:
  do Result<&2, &2, String, Job>:
    ok : Unit <- closed(G.only(x, job_keys()), "the job")
    invented : Bool <- want(Bool, G.flag(G.get(x, "invented")), "invented")
    language : String <- want(String, single_line_text(G.text(G.get(x, "language"))), "language")
    author : String <- want(String, single_line_text(G.text(G.get(x, "author"))), "author")
    choices : List<&2, T.Choice> <- want(List<&2, T.Choice>, choices_of(G.list(G.get(x, "choices"))), "choices")
    thread : String <- want(String, single_line_text(G.text(G.get(x, "thread"))), "thread")
    sources : List<&2, SourceRef> <- sources_of(G.list(G.get(x, "sources")))
    writer_json : J.Json <- sub(G.get(x, "writer"), "writer")
    writer : Model <- model(writer_json, "writer")
    judge_json : J.Json <- sub(G.get(x, "judge"), "judge")
    judge : Model <- model(judge_json, "judge")
    +audience : J.Json <- sub(G.get(x, "audience"), "audience")
    ok2 : Unit <- closed(G.only(audience, ["readers", "questions"]), "audience")
    readers : Nat <- want(Nat, G.nat(G.get(audience, "readers")), "audience.readers")
    questions : Nat <- want(Nat, G.nat(G.get(audience, "questions")), "audience.questions")
    +free : J.Json <- sub(G.get(x, "min_free_percent"), "min_free_percent")
    ok3 : Unit <- closed(G.only(free, ["writer", "judge"]), "min_free_percent")
    free_writer : Nat <- want(Nat, G.nat(G.get(free, "writer")), "min_free_percent.writer")
    free_judge : Nat <- want(Nat, G.nat(G.get(free, "judge")), "min_free_percent.judge")
    return Job{invented, language, author, choices, thread, sources, writer, judge, readers, questions, free_writer, free_judge}

# ---------------------------------------------------------------------------
# Fields for the shell
# ---------------------------------------------------------------------------
def invented(j: Job) -> Bool:
  match j:
    case Job{x, _, _, _, _, _, _, _, _, _, _, _}:
      x

def language(j: Job) -> String:
  match j:
    case Job{_, x, _, _, _, _, _, _, _, _, _, _}:
      x

def author(j: Job) -> String:
  match j:
    case Job{_, _, x, _, _, _, _, _, _, _, _, _}:
      x

def choices(j: Job) -> List<&2, T.Choice>:
  match j:
    case Job{_, _, _, x, _, _, _, _, _, _, _, _}:
      x

def thread(j: Job) -> String:
  match j:
    case Job{_, _, _, _, x, _, _, _, _, _, _, _}:
      x

def sources(j: Job) -> List<&2, SourceRef>:
  match j:
    case Job{_, _, _, _, _, x, _, _, _, _, _, _}:
      x

def writer(j: Job) -> Model:
  match j:
    case Job{_, _, _, _, _, _, x, _, _, _, _, _}:
      x

def judge(j: Job) -> Model:
  match j:
    case Job{_, _, _, _, _, _, _, x, _, _, _, _}:
      x

def readers(j: Job) -> Nat:
  match j:
    case Job{_, _, _, _, _, _, _, _, x, _, _, _}:
      x

def questions(j: Job) -> Nat:
  match j:
    case Job{_, _, _, _, _, _, _, _, _, x, _, _}:
      x

def free_writer(j: Job) -> Nat:
  match j:
    case Job{_, _, _, _, _, _, _, _, _, _, x, _}:
      x

def free_judge(j: Job) -> Nat:
  match j:
    case Job{_, _, _, _, _, _, _, _, _, _, _, x}:
      x

def port(m: Model) -> Nat:
  match m:
    case Model{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, x, _}:
      x

def api_model(m: Model) -> String:
  match m:
    case Model{_, _, _, _, _, _, _, _, x, _, _, _, _, _, _, _, _}:
      x

# ---------------------------------------------------------------------------
# A source is a whole file, or the part under one heading line up to the next
# heading. "#" lines inside ``` fences are not headings.
# ---------------------------------------------------------------------------
def drop_last(parts: List<&2, String>) -> List<&2, String>:
  match parts:
    case Nil{}:
      Nil{}
    case x <> Nil{}:
      Nil{}
    case x <> rest:
      x <> drop_last(rest)

def or_root(+dir: String) -> String:
  Bool.pick(String, String.is_empty(dir), "/", dir)

# The directory of an absolute path. Sandboxed steps cannot run `dirname`.
def directory(path: String) -> String:
  or_root(String.join(drop_last(String.split(path, '/')), "/"))

def fence(line: String, open: Bool) -> Bool:
  Bool.xor(String.starts_with(String.trim(line), "```"), open)

def heading(line: String, open: Bool) -> Bool:
  Bool.and(Bool.not(open), String.starts_with(line, "#"))

def inside_after(inside: Bool, is_heading: Bool, matches: Bool) -> Bool:
  match inside:
    case True{}:
      Bool.not(is_heading)
    case False{}:
      Bool.and(is_heading, matches)

def keep_line(now: Bool, line: String, rest: List<&2, String>) -> List<&2, String>:
  match now:
    case True{}:
      line <> rest
    case False{}:
      rest

def section_lines(lines: List<&2, String>, +wanted: String, +inside: Bool, +open: Bool) -> List<&2, String>:
  match lines:
    case Nil{}:
      Nil{}
    case +line <> rest:
      +now = inside_after(inside, heading(line, open), String.eq(line, wanted))
      keep_line(now, line, section_lines(rest, wanted, now, fence(line, open)))

def found_lines(lines: List<&2, String>) -> Maybe<&2, String>:
  match lines:
    case Nil{}:
      None{}
    case _:
      Some{String.join(lines, "\n")}

def headings_named(lines: List<&2, String>, +wanted: String, +open: Bool) -> Nat:
  match lines:
    case Nil{}:
      0n
    case +line <> rest:
      Nat.add(Bool.pick(Nat, Bool.and(heading(line, open), String.eq(line, wanted)), 1n, 0n), headings_named(rest, wanted, fence(line, open)))

def only_one(once: Bool, found: Maybe<&2, String>) -> Maybe<&2, String>:
  match once:
    case True{}:
      found
    case False{}:
      None{}

def cut(whole: Bool, +text: String, +wanted: String) -> Maybe<&2, String>:
  match whole:
    case True{}:
      Some{text}
    case False{}:
      +lines = String.lines(N.unix(text))
      only_one(Nat.is_eq(headings_named(lines, wanted, False{}), 1n), found_lines(section_lines(lines, wanted, False{}, False{})))

# None when the heading is not in the file exactly once.
def section(text: String, +wanted: String) -> Maybe<&2, String>:
  cut(String.is_empty(wanted), text, wanted)
