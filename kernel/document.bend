# A document is a list of references. No reference carries text: the only
# strings that can reach the output are what `resolve` finds in the receipt
# (model output and facts), in the author's input, in a quoted source or in the
# table of fixed labels. LAWS.bend says what follows from this.

import Base
import ./types.bend as T
import ./labels.bend as L
import ./lines.bend as N
import ./standard.bend as Std

type Ref is Data:
  Fixed{label: L.Label}
  Index{n: Nat}
  ByAuthor{}
  ByLanguage{}
  ChoiceField{i: Nat}
  ChoiceValue{i: Nat}
  MessageCount{}
  DraftCount{}
  SourceCite{source: Nat}
  SourceQuote{source: Nat}
  Said{call: Nat}
  SaidQuoted{call: Nat}
  SaidLine{call: Nat, line: Nat}
  CallIn{call: Nat}
  CallOut{call: Nat}
  Chance{call: Nat, question: Nat}
  CardName{role: T.Role}
  CardCell{role: T.Role}
  CardApi{role: T.Role}
  CardRepo{role: T.Role}
  CardRevision{role: T.Role}
  CardFile{role: T.Role}
  CardQuant{role: T.Role}
  CardSha{role: T.Role}
  CardEngine{role: T.Role}
  CardCommit{role: T.Role}

# ---------------------------------------------------------------------------
# Fields of the receipt
# ---------------------------------------------------------------------------
def rehearsal(s: T.Store) -> Bool:
  match s:
    case T.Store{x, _, _, _, _, _, _, _, _, _, _, _}:
      x

def reviewed(s: T.Store) -> Bool:
  match s:
    case T.Store{_, x, _, _, _, _, _, _, _, _, _, _}:
      x

def language(s: T.Store) -> String:
  match s:
    case T.Store{_, _, x, _, _, _, _, _, _, _, _, _}:
      x

def author(s: T.Store) -> String:
  match s:
    case T.Store{_, _, _, x, _, _, _, _, _, _, _, _}:
      x

def choices(s: T.Store) -> List<&2, T.Choice>:
  match s:
    case T.Store{_, _, _, _, x, _, _, _, _, _, _, _}:
      x

def messages(s: T.Store) -> Nat:
  match s:
    case T.Store{_, _, _, _, _, x, _, _, _, _, _, _}:
      x

def drafts(s: T.Store) -> Nat:
  match s:
    case T.Store{_, _, _, _, _, _, x, _, _, _, _, _}:
      x

def sandbox(s: T.Store) -> T.Sandbox:
  match s:
    case T.Store{_, _, _, _, _, _, _, x, _, _, _, _}:
      x

def sources(s: T.Store) -> List<&2, T.Source>:
  match s:
    case T.Store{_, _, _, _, _, _, _, _, x, _, _, _}:
      x

def writer(s: T.Store) -> T.Card:
  match s:
    case T.Store{_, _, _, _, _, _, _, _, _, x, _, _}:
      x

def judge(s: T.Store) -> T.Card:
  match s:
    case T.Store{_, _, _, _, _, _, _, _, _, _, x, _}:
      x

def calls(s: T.Store) -> List<&2, T.Call>:
  match s:
    case T.Store{_, _, _, _, _, _, _, _, _, _, _, x}:
      x

# The receipt after more calls, and after the author has reviewed it.
def with_calls(s: T.Store, made: List<&2, T.Call>) -> T.Store:
  match s:
    case T.Store{rehearsal, reviewed, language, author, choices, messages, drafts, sandbox, sources, writer, judge, _}:
      T.Store{rehearsal, reviewed, language, author, choices, messages, drafts, sandbox, sources, writer, judge, made}

def sealed(s: T.Store) -> T.Store:
  match s:
    case T.Store{rehearsal, _, language, author, choices, messages, drafts, sandbox, sources, writer, judge, made}:
      T.Store{rehearsal, True{}, language, author, choices, messages, drafts, sandbox, sources, writer, judge, made}

def card_of(+s: T.Store, role: T.Role) -> T.Card:
  match role:
    case T.Writer{}:
      writer(s)
    case T.Judge{}:
      judge(s)

def card_name(c: T.Card) -> String:
  match c:
    case T.Card{x, _, _, _, _, _, _, _, _, _}:
      x

def card_repo(c: T.Card) -> String:
  match c:
    case T.Card{_, x, _, _, _, _, _, _, _, _}:
      x

def card_revision(c: T.Card) -> String:
  match c:
    case T.Card{_, _, x, _, _, _, _, _, _, _}:
      x

def card_file(c: T.Card) -> String:
  match c:
    case T.Card{_, _, _, x, _, _, _, _, _, _}:
      x

def card_quantisation(c: T.Card) -> String:
  match c:
    case T.Card{_, _, _, _, x, _, _, _, _, _}:
      x

def card_sha(c: T.Card) -> String:
  match c:
    case T.Card{_, _, _, _, _, x, _, _, _, _}:
      x

def card_engine(c: T.Card) -> String:
  match c:
    case T.Card{_, _, _, _, _, _, x, _, _, _}:
      x

def card_commit(c: T.Card) -> String:
  match c:
    case T.Card{_, _, _, _, _, _, _, x, _, _}:
      x

def card_api(c: T.Card) -> String:
  match c:
    case T.Card{_, _, _, _, _, _, _, _, _, x}:
      x

def purpose(c: T.Call) -> T.Purpose:
  match c:
    case T.Call{x, _, _, _, _, _, _, _, _}:
      x

def accepted(c: T.Call) -> Bool:
  match c:
    case T.Call{_, x, _, _, _, _, _, _, _}:
      x

def output(c: T.Call) -> String:
  match c:
    case T.Call{_, _, x, _, _, _, _, _, _}:
      x

def answers(c: T.Call) -> List<&2, Nat>:
  match c:
    case T.Call{_, _, _, x, _, _, _, _, _}:
      x

def said_text(c: T.Call) -> String:
  String.trim(output(c))

def said_quoted(c: T.Call) -> String:
  N.quoted(said_text(c))

def tokens_in(c: T.Call) -> String:
  match c:
    case T.Call{_, _, _, _, x, _, _, _, _}:
      Nat.show(x)

def tokens_out(c: T.Call) -> String:
  match c:
    case T.Call{_, _, _, _, _, x, _, _, _}:
      Nat.show(x)

def choice_field(c: T.Choice) -> String:
  match c:
    case T.Choice{x, _}:
      x

def choice_value(c: T.Choice) -> String:
  match c:
    case T.Choice{_, x}:
      x

def cite(s: T.Source) -> String:
  match s:
    case T.Source{x, _, _, _}:
      x

def source_quote(s: Maybe<&2, T.Source>, sealed: Bool) -> Maybe<&2, String>:
  match s:
    case Some{T.Source{_, text, True{}, _}}:
      Some{N.quoted(Std.selected(text, sealed))}
    case Some{T.Source{_, text, False{}, _}}:
      Some{N.quoted(text)}
    case None{}:
      None{}

def is_standard(s: T.Source) -> Bool:
  match s:
    case T.Source{_, _, x, _}:
      x

def is_explained(s: T.Source) -> Bool:
  match s:
    case T.Source{_, _, _, x}:
      x

# ---------------------------------------------------------------------------
# What a reference stands for, and nothing more
# ---------------------------------------------------------------------------
def omap(~A: Data, ~B: Data, ~f: A -> B, m: Maybe<&2, A>) -> Maybe<&2, B>:
  match m:
    case None{}:
      None{}
    case Some{x}:
      Some{f(x)}

def line_of(m: Maybe<&2, T.Call>, line: Nat) -> Maybe<&2, String>:
  match m:
    case None{}:
      None{}
    case Some{c}:
      omap(~String, ~String, ~N.table_cell, List.get(&2, String, N.items(output(c)), line))

def chance_of(m: Maybe<&2, T.Call>, question: Nat) -> Maybe<&2, String>:
  match m:
    case None{}:
      None{}
    case Some{c}:
      omap(~Nat, ~String, ~N.chance, List.get(&2, Nat, answers(c), question))

def resolve(+s: T.Store, r: Ref) -> Maybe<&2, String>:
  match r:
    case Fixed{label}:
      Some{L.text(label)}
    case Index{n}:
      Some{Nat.show(n)}
    case ByAuthor{}:
      Some{author(s)}
    case ByLanguage{}:
      Some{language(s)}
    case ChoiceField{i}:
      omap(~T.Choice, ~String, ~choice_field, List.get(&2, T.Choice, choices(s), i))
    case ChoiceValue{i}:
      omap(~T.Choice, ~String, ~choice_value, List.get(&2, T.Choice, choices(s), i))
    case MessageCount{}:
      Some{Nat.show(messages(s))}
    case DraftCount{}:
      Some{Nat.show(drafts(s))}
    case SourceCite{i}:
      omap(~T.Source, ~String, ~cite, List.get(&2, T.Source, sources(s), i))
    case SourceQuote{i}:
      source_quote(List.get(&2, T.Source, sources(s), i), reviewed(s))
    case Said{i}:
      omap(~T.Call, ~String, ~said_text, List.get(&2, T.Call, calls(s), i))
    case SaidQuoted{i}:
      omap(~T.Call, ~String, ~said_quoted, List.get(&2, T.Call, calls(s), i))
    case SaidLine{i, line}:
      line_of(List.get(&2, T.Call, calls(s), i), line)
    case CallIn{i}:
      omap(~T.Call, ~String, ~tokens_in, List.get(&2, T.Call, calls(s), i))
    case CallOut{i}:
      omap(~T.Call, ~String, ~tokens_out, List.get(&2, T.Call, calls(s), i))
    case Chance{i, question}:
      chance_of(List.get(&2, T.Call, calls(s), i), question)
    case CardName{role}:
      Some{card_name(card_of(s, role))}
    case CardCell{role}:
      Some{N.table_cell(card_name(card_of(s, role)))}
    case CardApi{role}:
      Some{card_api(card_of(s, role))}
    case CardRepo{role}:
      Some{card_repo(card_of(s, role))}
    case CardRevision{role}:
      Some{card_revision(card_of(s, role))}
    case CardFile{role}:
      Some{card_file(card_of(s, role))}
    case CardQuant{role}:
      Some{card_quantisation(card_of(s, role))}
    case CardSha{role}:
      Some{card_sha(card_of(s, role))}
    case CardEngine{role}:
      Some{card_engine(card_of(s, role))}
    case CardCommit{role}:
      Some{card_commit(card_of(s, role))}

def glue_right(x: String, b: Maybe<&2, String>) -> Maybe<&2, String>:
  match b:
    case Some{y}:
      Some{x ++ y}
    case None{}:
      None{}

# Both halves, or nothing: one reference that does not resolve stops the whole document.
def glue(a: Maybe<&2, String>, b: Maybe<&2, String>) -> Maybe<&2, String>:
  match a:
    case Some{x}:
      glue_right(x, b)
    case None{}:
      None{}

# The only way the program makes output text.
def render(+s: T.Store, refs: List<&2, Ref>) -> Maybe<&2, String>:
  match refs:
    case Nil{}:
      Some{""}
    case r <> rest:
      glue(resolve(s, r), render(s, rest))

# ---------------------------------------------------------------------------
# Calls
# ---------------------------------------------------------------------------
def role_of(p: T.Purpose) -> T.Role:
  match p:
    case T.Judging{_}:
      T.Judge{}
    case _:
      T.Writer{}

def same_role(a: T.Role, b: T.Role) -> Bool:
  match a b:
    case T.Writer{} T.Writer{}:
      True{}
    case T.Judge{} T.Judge{}:
      True{}
    case _ _:
      False{}

def same_purpose(a: T.Purpose, b: T.Purpose) -> Bool:
  match a b:
    case T.Reply{} T.Reply{}:
      True{}
    case T.Readers{} T.Readers{}:
      True{}
    case T.Questions{x} T.Questions{y}:
      Nat.is_eq(x, y)
    case T.Explain{x} T.Explain{y}:
      Nat.is_eq(x, y)
    case T.Judging{x} T.Judging{y}:
      Nat.is_eq(x, y)
    case _ _:
      False{}

def found(here: Bool, later: Nat) -> Nat:
  match here:
    case True{}:
      0n
    case False{}:
      1n+later

# Where the first accepted call with this purpose stands; past the end if none.
def find(calls: List<&2, T.Call>, +p: T.Purpose) -> Nat:
  match calls:
    case Nil{}:
      0n
    case +c <> rest:
      found(Bool.and(accepted(c), same_purpose(purpose(c), p)), find(rest, p))

def has_call(calls: List<&2, T.Call>, +p: T.Purpose) -> Bool:
  match calls:
    case Nil{}:
      False{}
    case +c <> rest:
      Bool.or(Bool.and(accepted(c), same_purpose(purpose(c), p)), has_call(rest, p))

def has_role(calls: List<&2, T.Call>, +role: T.Role) -> Bool:
  match calls:
    case Nil{}:
      False{}
    case c <> rest:
      Bool.or(same_role(role_of(purpose(c)), role), has_role(rest, role))

def purpose_label(p: T.Purpose) -> L.Label:
  match p:
    case T.Reply{}:
      L.PurposeReply{}
    case T.Readers{}:
      L.PurposeReaders{}
    case T.Questions{_}:
      L.PurposeQuestions{}
    case T.Explain{_}:
      L.PurposeExplain{}
    case T.Judging{_}:
      L.PurposeJudging{}

def text_at(m: Maybe<&2, T.Call>) -> String:
  match m:
    case Some{c}:
      said_text(c)
    case None{}:
      ""

# The accepted text of the call with this purpose, "" if there is none.
def said_of(+calls: List<&2, T.Call>, p: T.Purpose) -> String:
  text_at(List.get(&2, T.Call, calls, find(calls, p)))

# The run-time twin of the naming law: every call's model name is in the text.
def served_by(c: T.Call) -> String:
  match c:
    case T.Call{_, _, _, _, _, _, _, _, x}:
      x

def single_line_ok(s: String) -> Bool:
  N.is_single_line(s)

def table_cell(s: String) -> String:
  N.table_cell(s)

def card_ids_valid(+name: String, +api: String) -> Bool:
  Bool.and(Bool.and(N.is_single_line(name), N.has_visible(name)),
    Bool.and(N.is_single_line(api), N.has_visible(api)))

def card_fields_safe(c: T.Card) -> Bool:
  match c:
    case T.Card{name, repo, revision, file, quantisation, sha256, engine, commit, machine, api}:
      Bool.and(card_ids_valid(name, api),
        Bool.and(N.is_single_line(repo),
          Bool.and(N.is_single_line(revision),
            Bool.and(N.is_single_line(file),
              Bool.and(N.is_single_line(quantisation),
                Bool.and(N.is_single_line(sha256),
                  Bool.and(N.is_single_line(engine),
                    Bool.and(N.is_single_line(commit), N.is_single_line(machine)))))))))

def choices_safe(list: List<&2, T.Choice>) -> Bool:
  match list:
    case Nil{}:
      True{}
    case T.Choice{f, v} <> rest:
      Bool.and(Bool.and(N.is_single_line(f), N.is_single_line(v)), choices_safe(rest))

def sources_safe(list: List<&2, T.Source>) -> Bool:
  match list:
    case Nil{}:
      True{}
    case T.Source{c, _, _, _} <> rest:
      Bool.and(N.is_single_line(c), sources_safe(rest))

def store_metadata_safe(+s: T.Store) -> Bool:
  Bool.and(N.is_single_line(language(s)),
    Bool.and(N.is_single_line(author(s)),
      Bool.and(choices_safe(choices(s)),
        Bool.and(sources_safe(sources(s)),
          Bool.and(card_fields_safe(writer(s)), card_fields_safe(judge(s)))))))

def meta_guard(+s: T.Store) -> List<&2, Ref>:
  Bool.pick(List<&2, Ref>, store_metadata_safe(s), Nil{}, [Said{List.length(&2, T.Call, calls(s))}])

# An accepted answer came from the model the card names; both ids are visible and in the text.
def one_named(+s: T.Store, +c: T.Call, +text: String) -> Bool:
  +card = card_of(s, role_of(purpose(c)))
  Bool.and(card_ids_valid(card_name(card), card_api(card)), Bool.and(Bool.or(Bool.not(accepted(c)), String.eq(served_by(c), card_api(card))), Bool.and(String.contains(text, card_name(card)), String.contains(text, card_api(card)))))

def all_named(+s: T.Store, calls: List<&2, T.Call>, +text: String) -> Bool:
  match calls:
    case Nil{}:
      True{}
    case c <> rest:
      Bool.and(one_named(s, c, text), all_named(s, rest, text))

# ---------------------------------------------------------------------------
# How much of the text a model wrote
# ---------------------------------------------------------------------------
type Scale is Data:
  AllAI{}
  MostlyAI{}
  EvenBlend{}
  MostlyHuman{}
  AllHuman{}

def pick_scale(no_ai: Bool, no_human: Bool, most: Bool, half: Bool) -> Scale:
  match no_ai no_human most half:
    case True{} _ _ _:
      AllHuman{}
    case False{} True{} _ _:
      AllAI{}
    case False{} False{} True{} _:
      MostlyAI{}
    case False{} False{} False{} True{}:
      EvenBlend{}
    case False{} False{} False{} False{}:
      MostlyHuman{}

# Six tenths or more from models is "primarily AI", four to six tenths a blend.
def scale(+ai: Nat, +human: Nat) -> Scale:
  pick_scale(Nat.is_eq(ai, 0n), Nat.is_eq(human, 0n), Nat.is_ge(Nat.mul(ai, 10n), Nat.mul(Nat.add(ai, human), 6n)), Nat.is_ge(Nat.mul(ai, 10n), Nat.mul(Nat.add(ai, human), 4n)))

def written_size_text(text: String) -> Nat:
  String.length(String.trim(text))

def written_size(add: Bool, c: T.Call, rest: Nat) -> Nat:
  match add:
    case True{}:
      Nat.add(written_size_text(output(c)), rest)
    case False{}:
      rest

def model_size(calls: List<&2, T.Call>) -> Nat:
  match calls:
    case Nil{}:
      0n
    case +c <> rest:
      written_size(Bool.and(accepted(c), same_role(role_of(purpose(c)), T.Writer{})), c, model_size(rest))

def choices_size(list: List<&2, T.Choice>) -> Nat:
  match list:
    case Nil{}:
      0n
    case +c <> rest:
      Nat.add(Nat.add(String.length(choice_field(c)), String.length(choice_value(c))), choices_size(rest))

def scale_of(+s: T.Store) -> Scale:
  scale(model_size(calls(s)), Nat.add(String.length(author(s)), choices_size(choices(s))))

def scale_code(x: Scale) -> L.Label:
  match x:
    case AllAI{}:
      L.CodeEAI{}
    case MostlyAI{}:
      L.CodePAI{}
    case EvenBlend{}:
      L.CodeHAb{}
    case MostlyHuman{}:
      L.CodePh{}
    case AllHuman{}:
      L.CodeEh{}

def scale_name(x: Scale) -> L.Label:
  match x:
    case AllAI{}:
      L.NameEAI{}
    case MostlyAI{}:
      L.NamePAI{}
    case EvenBlend{}:
      L.NameHAb{}
    case MostlyHuman{}:
      L.NamePh{}
    case AllHuman{}:
      L.NameEh{}

# Nobody has reviewed the text until the author seals it.
def review_code(sealed: Bool) -> L.Label:
  match sealed:
    case True{}:
      L.CodeR{}
    case False{}:
      L.CodeNr{}

def review_name(sealed: Bool) -> L.Label:
  match sealed:
    case True{}:
      L.NameR{}
    case False{}:
      L.NameNr{}

# ---------------------------------------------------------------------------
# The disclosure
# ---------------------------------------------------------------------------
def cat(a: List<&2, Ref>, b: List<&2, Ref>) -> List<&2, Ref>:
  List.append(&2, Ref, a, b)

def rehearsal_mark(on: Bool) -> List<&2, Ref>:
  match on:
    case True{}:
      [Fixed{L.Rehearsal{}}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}]
    case False{}:
      Nil{}

def title() -> List<&2, Ref>:
  [Fixed{L.Title{}}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}]

def both_names(writer_used: Bool, judge_used: Bool) -> List<&2, Ref>:
  match writer_used judge_used:
    case True{} True{}:
      [CardName{T.Writer{}}, Fixed{L.Comma{}}, CardName{T.Judge{}}]
    case True{} False{}:
      [CardName{T.Writer{}}]
    case False{} True{}:
      [CardName{T.Judge{}}]
    case False{} False{}:
      Nil{}

def model_names(+calls: List<&2, T.Call>) -> List<&2, Ref>:
  both_names(has_role(calls, T.Writer{}), has_role(calls, T.Judge{}))

# "AIA PAI Nc Hin Nr "
def code_line(amount: Scale, sealed: Bool) -> List<&2, Ref>:
  [Fixed{L.AiaPrefix{}}, Fixed{L.Space{}}, Fixed{scale_code(amount)}, Fixed{L.Space{}}, Fixed{L.CodeNc{}}, Fixed{L.Space{}}, Fixed{L.CodeHin{}}, Fixed{L.Space{}}, Fixed{review_code(sealed)}, Fixed{L.Space{}}]

# " v1.0" and "AIA Primarily AI, New content, Human-initiated, No human review, "
def words_line(amount: Scale, sealed: Bool) -> List<&2, Ref>:
  [Fixed{L.Space{}}, Fixed{L.AiaVersion{}}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}, Fixed{L.AiaPrefix{}}, Fixed{L.Space{}}, Fixed{scale_name(amount)}, Fixed{L.Comma{}}, Fixed{L.NameNc{}}, Fixed{L.Comma{}}, Fixed{L.NameHin{}}, Fixed{L.Comma{}}, Fixed{review_name(sealed)}, Fixed{L.Comma{}}]

def version_end() -> List<&2, Ref>:
  [Fixed{L.Space{}}, Fixed{L.AiaVersion{}}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}]

def statement_of(+amount: Scale, +sealed: Bool, +made: List<&2, T.Call>) -> List<&2, Ref>:
  cat(code_line(amount, sealed),
  cat(model_names(made),
  cat(words_line(amount, sealed),
  cat(model_names(made),
      version_end()))))

# "AIA PAI Nc Hin Nr <models> v1.0" and the same in words.
def statement(+s: T.Store) -> List<&2, Ref>:
  statement_of(scale_of(s), reviewed(s), calls(s))

def standard_source(standard: Bool, +i: Nat) -> List<&2, Ref>:
  match standard:
    case True{}:
      [SourceQuote{i}, Fixed{L.NewLine{}}, Fixed{L.ParenOpen{}}, SourceCite{i}, Fixed{L.ParenClose{}}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}]
    case False{}:
      Nil{}

def standard_sources(list: List<&2, T.Source>, +i: Nat) -> List<&2, Ref>:
  match list:
    case Nil{}:
      Nil{}
    case src <> rest:
      cat(standard_source(is_standard(src), i), standard_sources(rest, 1n+i))

def field_line(label: L.Label, value: List<&2, Ref>) -> List<&2, Ref>:
  cat([Fixed{L.Bullet{}}, Fixed{label}, Fixed{L.Colon{}}], cat(value, [Fixed{L.NewLine{}}]))

def engine_of(used: Bool, +role: T.Role) -> List<&2, Ref>:
  match used:
    case True{}:
      [Fixed{L.Comma{}}, CardEngine{role}, Fixed{L.At{}}, CardCommit{role}]
    case False{}:
      Nil{}

# This program and the engines that ran the models: the standard's "AI application used".
def applications(+calls: List<&2, T.Call>) -> List<&2, Ref>:
  cat([Fixed{L.Program{}}, Fixed{L.Space{}}, Fixed{L.Version{}}],
  cat(engine_of(has_role(calls, T.Writer{}), T.Writer{}),
      engine_of(has_role(calls, T.Judge{}), T.Judge{})))

def fields(+s: T.Store) -> List<&2, Ref>:
  cat(field_line(L.FieldProportion{}, [Fixed{scale_name(scale_of(s))}]),
  cat(field_line(L.FieldContributions{}, [Fixed{L.NameNc{}}]),
  cat(field_line(L.FieldInitiative{}, [Fixed{L.NameHin{}}]),
  cat(field_line(L.FieldReview{}, [Fixed{review_name(reviewed(s))}]),
      field_line(L.FieldApplication{}, applications(calls(s)))))))

def model_line(used: Bool, +role: T.Role) -> List<&2, Ref>:
  match used:
    case True{}:
      field_line(L.FieldModel{}, [CardName{role}, Fixed{L.Space{}}, Fixed{L.ParenOpen{}}, Fixed{L.ServedAs{}}, CardApi{role}, Fixed{L.Comma{}}, CardRepo{role}, Fixed{L.At{}}, CardRevision{role}, Fixed{L.Comma{}}, CardFile{role}, Fixed{L.Comma{}}, CardQuant{role}, Fixed{L.Comma{}}, Fixed{L.FieldSha{}}, Fixed{L.Space{}}, CardSha{role}, Fixed{L.ParenClose{}}])
    case False{}:
      Nil{}

def models(+calls: List<&2, T.Call>) -> List<&2, Ref>:
  cat(model_line(has_role(calls, T.Writer{}), T.Writer{}),
  cat(model_line(has_role(calls, T.Judge{}), T.Judge{}),
      [Fixed{L.NewLine{}}]))

def rejected_mark(ok: Bool) -> List<&2, Ref>:
  match ok:
    case True{}:
      Nil{}
    case False{}:
      [Fixed{L.Rejected{}}]

def step(+c: T.Call, +i: Nat) -> List<&2, Ref>:
  cat([Fixed{L.RowStart{}}, Index{1n+i}, Fixed{L.Cell{}}, Fixed{purpose_label(purpose(c))}],
  cat(rejected_mark(accepted(c)),
      [Fixed{L.Cell{}}, CardCell{role_of(purpose(c))}, Fixed{L.Cell{}}, CallIn{i}, Fixed{L.Cell{}}, CallOut{i}, Fixed{L.RowEnd{}}, Fixed{L.NewLine{}}]))

def steps(calls: List<&2, T.Call>, +i: Nat) -> List<&2, Ref>:
  match calls:
    case Nil{}:
      Nil{}
    case c <> rest:
      cat(step(c, i), steps(rest, 1n+i))

def steps_head() -> List<&2, Ref>:
  [Fixed{L.HeadSteps{}}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}, Fixed{L.StepsHead{}}, Fixed{L.NewLine{}}, Fixed{L.StepsRule{}}, Fixed{L.NewLine{}}]

def steps_table(calls: List<&2, T.Call>) -> List<&2, Ref>:
  cat(steps_head(), cat(steps(calls, 0n), [Fixed{L.NewLine{}}]))

def choice_lines(list: List<&2, T.Choice>, +i: Nat) -> List<&2, Ref>:
  match list:
    case Nil{}:
      Nil{}
    case _ <> rest:
      cat(field_line(L.FieldAuthorInput{}, [ChoiceField{i}, Fixed{L.Colon{}}, ChoiceValue{i}]), choice_lines(rest, 1n+i))

def network_label(s: T.Sandbox) -> L.Label:
  match s:
    case T.Sandbox{True{}, True{}, True{}}:
      L.LoopbackOnly{}
    case _:
      L.NotSandboxed{}

def inputs(+s: T.Store) -> List<&2, Ref>:
  cat(field_line(L.FieldLanguage{}, [ByLanguage{}]),
  cat(field_line(L.FieldAuthor{}, [ByAuthor{}]),
  cat(choice_lines(choices(s), 0n),
  cat(field_line(L.FieldThread{}, [MessageCount{}]),
  cat(field_line(L.FieldDrafts{}, [DraftCount{}]),
  cat(field_line(L.FieldNetwork{}, [Fixed{network_label(sandbox(s))}]),
      [Fixed{L.NewLine{}}]))))))

def question_rows(answered: List<&2, Nat>, +readers_at: Nat, +reader: Nat, +questions_at: Nat, +judging_at: Nat, +q: Nat) -> List<&2, Ref>:
  match answered:
    case Nil{}:
      Nil{}
    case _ <> rest:
      cat([Fixed{L.RowStart{}}, SaidLine{readers_at, reader}, Fixed{L.Cell{}}, SaidLine{questions_at, q}, Fixed{L.Cell{}}, Chance{judging_at, q}, Fixed{L.RowEnd{}}, Fixed{L.NewLine{}}],
          question_rows(rest, readers_at, reader, questions_at, judging_at, 1n+q))

def judging_arity_ok(questions: List<&2, String>, answered: List<&2, Nat>) -> Bool:
  Nat.is_eq(List.length(&2, String, questions), List.length(&2, Nat, answered))

# A reader whose judging call is missing or has fewer/more answers than
# questions makes the whole document fail.
def reader_answers(q_call: Maybe<&2, T.Call>, j_call: Maybe<&2, T.Call>, +readers_at: Nat, +reader: Nat, +questions_at: Nat, +judging_at: Nat) -> List<&2, Ref>:
  match q_call j_call:
    case Some{qc} Some{+jc}:
      +ans = answers(jc)
      Bool.pick(List<&2, Ref>, judging_arity_ok(N.items(output(qc)), ans),
        question_rows(ans, readers_at, reader, questions_at, judging_at, 0n),
        [Chance{judging_at, List.length(&2, Nat, ans)}])
    case _ _:
      [Said{judging_at}]

def reader_block(present: Bool, +made: List<&2, T.Call>, +reader: Nat) -> List<&2, Ref>:
  match present:
    case False{}:
      Nil{}
    case True{}:
      +questions_at = find(made, T.Questions{reader})
      +judging_at = find(made, T.Judging{reader})
      reader_answers(List.get(&2, T.Call, made, questions_at), List.get(&2, T.Call, made, judging_at), find(made, T.Readers{}), reader, questions_at, judging_at)

def reader_rows(+made: List<&2, T.Call>, fuel: Nat, +reader: Nat) -> List<&2, Ref>:
  match fuel:
    case 0n:
      Nil{}
    case 1n+more:
      cat(reader_block(has_call(made, T.Questions{reader}), made, reader), reader_rows(made, more, 1n+reader))

def audience_part(on: Bool, +made: List<&2, T.Call>) -> List<&2, Ref>:
  match on:
    case False{}:
      Nil{}
    case True{}:
      cat([Fixed{L.HeadAudience{}}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}, Fixed{L.AudienceHead{}}, Fixed{L.NewLine{}}, Fixed{L.AudienceRule{}}, Fixed{L.NewLine{}}],
      cat(reader_rows(made, List.length(&2, T.Call, made), 0n), [Fixed{L.NewLine{}}]))

def explanation(explain: Bool, +made: List<&2, T.Call>, +i: Nat) -> List<&2, Ref>:
  match explain:
    case True{}:
      [SaidQuoted{find(made, T.Explain{i})}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}]
    case False{}:
      Nil{}

def background_one(standard: Bool, explain: Bool, +made: List<&2, T.Call>, +i: Nat) -> List<&2, Ref>:
  match standard:
    case True{}:
      Nil{}
    case False{}:
      cat([Fixed{L.HeadSource{}}, SourceCite{i}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}],
      cat(explanation(explain, made, i), [SourceQuote{i}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}]))

def background_sources(+made: List<&2, T.Call>, list: List<&2, T.Source>, +i: Nat) -> List<&2, Ref>:
  match list:
    case Nil{}:
      Nil{}
    case +src <> rest:
      cat(background_one(is_standard(src), is_explained(src), made, i), background_sources(made, rest, 1n+i))

def background(+made: List<&2, T.Call>, list: List<&2, T.Source>) -> List<&2, Ref>:
  cat([Fixed{L.HeadBackground{}}, Fixed{L.NewLine{}}, Fixed{L.NewLine{}}], background_sources(made, list, 0n))

# `audience` False gives the text the judge reads, so it cannot read its own marks.
def disclosure(+s: T.Store, audience: Bool) -> List<&2, Ref>:
  +made = calls(s)
  cat(meta_guard(s),
  cat(rehearsal_mark(rehearsal(s)),
  cat(title(),
  cat(statement(s),
  cat(standard_sources(sources(s), 0n),
  cat(fields(s),
  cat(models(made),
  cat(steps_table(made),
  cat(inputs(s),
  cat(audience_part(audience, made),
      background(made, sources(s))))))))))))

def letter(+s: T.Store) -> List<&2, Ref>:
  cat(rehearsal_mark(rehearsal(s)), [Said{find(calls(s), T.Reply{})}, Fixed{L.NewLine{}}])
