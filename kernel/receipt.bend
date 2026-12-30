# The receipt: the whole Store as JSON. Rendering a decoded receipt gives the
# same text, so anyone can check a letter against its receipt.

import Base
import ../lib/json.bend as J
import ./jget.bend as G
import ./probability.bend as Prob
import ./types.bend as T
import ./labels.bend as L
import ./lines.bend as N

# ---------------------------------------------------------------------------
# Writing
# ---------------------------------------------------------------------------
def machine_of(p: T.Purpose, writer_on: String, judge_on: String) -> String:
  match p:
    case T.Judging{_}:
      judge_on
    case _:
      writer_on

def purpose_json(p: T.Purpose) -> J.Json:
  match p:
    case T.Reply{}:
      G.object([G.Entry{"kind", G.str("reply")}])
    case T.Readers{}:
      G.object([G.Entry{"kind", G.str("readers")}])
    case T.Questions{n}:
      G.object([G.Entry{"kind", G.str("questions")}, G.Entry{"at", G.num(n)}])
    case T.Explain{n}:
      G.object([G.Entry{"kind", G.str("explain")}, G.Entry{"at", G.num(n)}])
    case T.Judging{n}:
      G.object([G.Entry{"kind", G.str("judging")}, G.Entry{"at", G.num(n)}])

def nums(values: List<&2, Nat>) -> List<&2, J.Json>:
  match values:
    case Nil{}:
      Nil{}
    case n <> rest:
      G.num(n) <> nums(rest)

# Each call also names the machine that served it, from its model's card.
def call_json(c: T.Call, writer_on: String, judge_on: String) -> J.Json:
  match c:
    case T.Call{+purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}:
      G.object([G.Entry{"purpose", purpose_json(purpose)}, G.Entry{"machine", G.str(machine_of(purpose, writer_on, judge_on))}, G.Entry{"accepted", G.truth(accepted)}, G.Entry{"output", G.str(output)}, G.Entry{"answers", G.array(nums(answers))}, G.Entry{"input_tokens", G.num(input_tokens)}, G.Entry{"output_tokens", G.num(output_tokens)}, G.Entry{"millis", G.num(millis)}, G.Entry{"request", G.str(request)}, G.Entry{"served", G.str(served)}])

def calls_json(calls: List<&2, T.Call>, +writer_on: String, +judge_on: String) -> List<&2, J.Json>:
  match calls:
    case Nil{}:
      Nil{}
    case c <> rest:
      call_json(c, writer_on, judge_on) <> calls_json(rest, writer_on, judge_on)

def card_json(c: T.Card) -> J.Json:
  match c:
    case T.Card{name, repo, revision, file, quantisation, sha256, engine, commit, machine, api}:
      G.object([G.Entry{"name", G.str(name)}, G.Entry{"api_model", G.str(api)}, G.Entry{"repo", G.str(repo)}, G.Entry{"revision", G.str(revision)}, G.Entry{"file", G.str(file)}, G.Entry{"quantisation", G.str(quantisation)}, G.Entry{"sha256", G.str(sha256)}, G.Entry{"engine", G.str(engine)}, G.Entry{"commit", G.str(commit)}, G.Entry{"machine", G.str(machine)}])

def source_json(s: T.Source) -> J.Json:
  match s:
    case T.Source{cite, text, standard, explain}:
      G.object([G.Entry{"cite", G.str(cite)}, G.Entry{"text", G.str(text)}, G.Entry{"standard", G.truth(standard)}, G.Entry{"explain", G.truth(explain)}])

def sources_json(sources: List<&2, T.Source>) -> List<&2, J.Json>:
  match sources:
    case Nil{}:
      Nil{}
    case s <> rest:
      source_json(s) <> sources_json(rest)

def choice_json(c: T.Choice) -> J.Json:
  match c:
    case T.Choice{field, value}:
      G.object([G.Entry{"field", G.str(field)}, G.Entry{"value", G.str(value)}])

def choices_json(choices: List<&2, T.Choice>) -> List<&2, J.Json>:
  match choices:
    case Nil{}:
      Nil{}
    case c <> rest:
      choice_json(c) <> choices_json(rest)

def sandbox_json(s: T.Sandbox) -> J.Json:
  match s:
    case T.Sandbox{a, b, c}:
      G.object([G.Entry{"outside_denied", G.truth(a)}, G.Entry{"loopback_allowed", G.truth(b)}, G.Entry{"other_denied", G.truth(c)}])

def card_machine(c: T.Card) -> String:
  match c:
    case T.Card{_, _, _, _, _, _, _, _, machine, _}:
      machine

def write(s: T.Store) -> J.Json:
  match s:
    case T.Store{rehearsal, reviewed, language, author, choices, messages, drafts, sandbox, sources, +writer, +judge, calls}:
      G.object([G.Entry{"program", G.str(L.text(L.Program{}))}, G.Entry{"version", G.str(L.text(L.Version{}))}, G.Entry{"rehearsal", G.truth(rehearsal)}, G.Entry{"reviewed", G.truth(reviewed)}, G.Entry{"language", G.str(language)}, G.Entry{"author", G.str(author)}, G.Entry{"choices", G.array(choices_json(choices))}, G.Entry{"messages", G.num(messages)}, G.Entry{"drafts", G.num(drafts)}, G.Entry{"sandbox", sandbox_json(sandbox)}, G.Entry{"sources", G.array(sources_json(sources))}, G.Entry{"writer", card_json(writer)}, G.Entry{"judge", card_json(judge)}, G.Entry{"calls", G.array(calls_json(calls, card_machine(writer), card_machine(judge)))}])

def encode(s: T.Store) -> String:
  J.pretty(write(s), 0n, "\n")

# ---------------------------------------------------------------------------
# Reading
# ---------------------------------------------------------------------------
def guard(ok: Bool) -> Maybe<&2, Unit>:
  match ok:
    case True{}:
      Some{Unit{}}
    case False{}:
      None{}

def single_line_field(m: Maybe<&2, String>) -> Maybe<&2, String>:
  match m:
    case Some{+s}:
      Bool.pick(Maybe<&2, String>, N.is_single_line(s), Some{s}, None{})
    case None{}:
      None{}

def visible_line_field(m: Maybe<&2, String>) -> Maybe<&2, String>:
  match m:
    case Some{+s}:
      Bool.pick(Maybe<&2, String>, Bool.and(N.is_single_line(s), N.has_visible(s)), Some{s}, None{})
    case None{}:
      None{}

def purpose_indexed(+kind: String, +at: Nat) -> Maybe<&2, T.Purpose>:
  Bool.pick(Maybe<&2, T.Purpose>, String.eq(kind, "questions"), Some{T.Questions{at}},
    Bool.pick(Maybe<&2, T.Purpose>, String.eq(kind, "explain"), Some{T.Explain{at}},
      Bool.pick(Maybe<&2, T.Purpose>, String.eq(kind, "judging"), Some{T.Judging{at}}, None{})))

def purpose_plain(+kind: String) -> Maybe<&2, T.Purpose>:
  Bool.pick(Maybe<&2, T.Purpose>, String.eq(kind, "reply"), Some{T.Reply{}},
    Bool.pick(Maybe<&2, T.Purpose>, String.eq(kind, "readers"), Some{T.Readers{}}, None{}))

def purpose_from(kind: Maybe<&2, String>, at: Maybe<&2, Nat>) -> Maybe<&2, T.Purpose>:
  match kind at:
    case Some{k} None{}:
      purpose_plain(k)
    case Some{k} Some{n}:
      purpose_indexed(k, n)
    case None{} _:
      None{}

def purpose_checked(has_at: Bool, kind: Maybe<&2, String>, at: Maybe<&2, Nat>) -> Maybe<&2, T.Purpose>:
  match has_at at:
    case False{} _:
      purpose_from(kind, None{})
    case True{} Some{n}:
      purpose_from(kind, Some{n})
    case True{} None{}:
      None{}

def cons_of(-A: Data, m: Maybe<&2, A>, rest: Maybe<&2, List<&2, A>>) -> Maybe<&2, List<&2, A>>:
  match m rest:
    case Some{x} Some{xs}:
      Some{x <> xs}
    case _ _:
      None{}

def all_of(~A: Data, ~f: @+x: J.Json -> Maybe<&2, A>, values: List<&2, J.Json>) -> Maybe<&2, List<&2, A>>:
  match values:
    case Nil{}:
      Some{Nil{}}
    case v <> rest:
      cons_of(A, f(v), all_of(~A, ~f, rest))

def list_of(~A: Data, ~f: @+x: J.Json -> Maybe<&2, A>, m: Maybe<&2, List<&2, J.Json>>) -> Maybe<&2, List<&2, A>>:
  match m:
    case Some{values}:
      all_of(~A, ~f, values)
    case None{}:
      None{}

# Only integer millionths, with the exact same upper bound as a judge's reply.
def probability(+x: J.Json) -> Maybe<&2, Nat>:
  match x:
    case J.JNumber{digits}:
      Prob.stored(digits)
    case _:
      None{}

def card(+x: J.Json) -> Maybe<&2, T.Card>:
  do Maybe<&2, T.Card>:
    ok : Unit <- guard(G.unique_object(x))
    name : String <- visible_line_field(G.text(G.get(x, "name")))
    repo : String <- single_line_field(G.text(G.get(x, "repo")))
    revision : String <- single_line_field(G.text(G.get(x, "revision")))
    file : String <- single_line_field(G.text(G.get(x, "file")))
    quantisation : String <- single_line_field(G.text(G.get(x, "quantisation")))
    sha256 : String <- single_line_field(G.text(G.get(x, "sha256")))
    engine : String <- single_line_field(G.text(G.get(x, "engine")))
    commit : String <- single_line_field(G.text(G.get(x, "commit")))
    machine : String <- single_line_field(G.text(G.get(x, "machine")))
    api : String <- visible_line_field(G.text(G.get(x, "api_model")))
    return T.Card{name, repo, revision, file, quantisation, sha256, engine, commit, machine, api}

def purpose_of(m: Maybe<&2, J.Json>) -> Maybe<&2, T.Purpose>:
  match m:
    case Some{+p}:
      do Maybe<&2, T.Purpose>:
        ok : Unit <- guard(G.only(p, ["kind", "at"]))
        purpose_checked(Maybe.is_some(&2, J.Json, G.get(p, "at")), G.text(G.get(p, "kind")), G.nat(G.get(p, "at")))
    case None{}:
      None{}

def call(+x: J.Json) -> Maybe<&2, T.Call>:
  do Maybe<&2, T.Call>:
    ok : Unit <- guard(G.unique_object(x))
    purpose : T.Purpose <- purpose_of(G.get(x, "purpose"))
    accepted : Bool <- G.flag(G.get(x, "accepted"))
    output : String <- G.text(G.get(x, "output"))
    answers : List<&2, Nat> <- list_of(~Nat, ~probability, G.list(G.get(x, "answers")))
    input_tokens : Nat <- G.nat(G.get(x, "input_tokens"))
    output_tokens : Nat <- G.nat(G.get(x, "output_tokens"))
    millis : Nat <- G.nat(G.get(x, "millis"))
    request : String <- G.text(G.get(x, "request"))
    served : String <- G.text(G.get(x, "served"))
    return T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}

def source(+x: J.Json) -> Maybe<&2, T.Source>:
  do Maybe<&2, T.Source>:
    ok : Unit <- guard(G.unique_object(x))
    cite : String <- single_line_field(G.text(G.get(x, "cite")))
    body : String <- G.text(G.get(x, "text"))
    standard : Bool <- G.flag(G.get(x, "standard"))
    explain : Bool <- G.flag(G.get(x, "explain"))
    return T.Source{cite, body, standard, explain}

def choice(+x: J.Json) -> Maybe<&2, T.Choice>:
  do Maybe<&2, T.Choice>:
    ok : Unit <- guard(G.unique_object(x))
    field : String <- single_line_field(G.text(G.get(x, "field")))
    value : String <- single_line_field(G.text(G.get(x, "value")))
    return T.Choice{field, value}

def sandbox(+x: J.Json) -> Maybe<&2, T.Sandbox>:
  do Maybe<&2, T.Sandbox>:
    ok : Unit <- guard(G.unique_object(x))
    a : Bool <- G.flag(G.get(x, "outside_denied"))
    b : Bool <- G.flag(G.get(x, "loopback_allowed"))
    c : Bool <- G.flag(G.get(x, "other_denied"))
    return T.Sandbox{a, b, c}

def sandbox_of(m: Maybe<&2, J.Json>) -> Maybe<&2, T.Sandbox>:
  match m:
    case Some{x}:
      sandbox(x)
    case None{}:
      None{}

def card_of(m: Maybe<&2, J.Json>) -> Maybe<&2, T.Card>:
  match m:
    case Some{x}:
      card(x)
    case None{}:
      None{}

# A receipt of another program or version renders differently, so it is refused.
def same_program(+x: J.Json) -> Bool:
  Bool.and(String.eq(Maybe.default(&2, String, G.text(G.get(x, "program")), ""), L.text(L.Program{})), String.eq(Maybe.default(&2, String, G.text(G.get(x, "version")), ""), L.text(L.Version{})))

def read(+x: J.Json) -> Maybe<&2, T.Store>:
  do Maybe<&2, T.Store>:
    uniq : Unit <- guard(G.unique_object(x))
    ok : Unit <- guard(same_program(x))
    rehearsal : Bool <- G.flag(G.get(x, "rehearsal"))
    reviewed : Bool <- G.flag(G.get(x, "reviewed"))
    language : String <- single_line_field(G.text(G.get(x, "language")))
    author : String <- single_line_field(G.text(G.get(x, "author")))
    choices : List<&2, T.Choice> <- list_of(~T.Choice, ~choice, G.list(G.get(x, "choices")))
    messages : Nat <- G.nat(G.get(x, "messages"))
    drafts : Nat <- G.nat(G.get(x, "drafts"))
    probe : T.Sandbox <- sandbox_of(G.get(x, "sandbox"))
    sources : List<&2, T.Source> <- list_of(~T.Source, ~source, G.list(G.get(x, "sources")))
    writer : T.Card <- card_of(G.get(x, "writer"))
    judge : T.Card <- card_of(G.get(x, "judge"))
    calls : List<&2, T.Call> <- list_of(~T.Call, ~call, G.list(G.get(x, "calls")))
    return T.Store{rehearsal, reviewed, language, author, choices, messages, drafts, probe, sources, writer, judge, calls}

def decode_json(m: Maybe<&2, J.Json>) -> Maybe<&2, T.Store>:
  match m:
    case Some{x}:
      read(x)
    case None{}:
      None{}

def decode(text: String) -> Maybe<&2, T.Store>:
  decode_json(J.parse(text))
