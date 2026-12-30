# Proofs of LAWS.bend.

import Base
import ./kernel/types.bend as T
import ./kernel/labels.bend as Lab
import ./kernel/document.bend as D
import ./kernel/thread.bend as M
import ./kernel/html.bend as V
import ./kernel/gate.bend as Gate
import ./kernel/prompts.bend as P
import ./kernel/requests.bend as Q
import ./kernel/answers.bend as A
import ./kernel/http.bend as H
import ./kernel/jget.bend as G
import ./kernel/lines.bend as N
import ./lib/json.bend as J
import ./lib/utf8.bend as U
import ./LAWS.bend as Law

# ---------------------------------------------------------------------------
# Truth values
# ---------------------------------------------------------------------------
def or_true(b: Bool) -> {Bool.or(b, True{}) == True{} : Bool}:
  match b:
    case True{}:
      {==}
    case False{}:
      {==}

def or_assoc(a: Bool, +b: Bool, +c: Bool) -> {Bool.or(Bool.or(a, b), c) == Bool.or(a, Bool.or(b, c)) : Bool}:
  match a:
    case True{}:
      {==}
    case False{}:
      {==}

# ---------------------------------------------------------------------------
# Render is the references, one after the other
# ---------------------------------------------------------------------------
def glue_default(a: Maybe<&2, String>, b: Maybe<&2, String>, +rest: String, ih: {Maybe.default(&2, String, b, rest) == rest : String}) -> {Maybe.default(&2, String, D.glue(a, b), String.append(Maybe.default(&2, String, a, ""), rest)) == String.append(Maybe.default(&2, String, a, ""), rest) : String}:
  match a b:
    case None{} _:
      {==}
    case Some{x} None{}:
      {==}
    case Some{+x} Some{+y}:
      Equal.cong(String, String, t => String.append(x, t), y, rest, ih)

def renders_joined(+s: T.Store, refs: List<&2, D.Ref>) -> {Maybe.default(&2, String, D.render(s, refs), Law.joined(s, refs)) == Law.joined(s, refs) : String}:
  match refs:
    case Nil{}:
      {==}
    case +r <> +rest:
      glue_default(D.resolve(s, r), D.render(s, rest), Law.joined(s, rest), renders_joined(s, rest))

def Law.emitted_text_is_what_the_references_stand_for(s, refs, text, rendered):
  Equal.trans(String, text, Maybe.default(&2, String, D.render(s, refs), Law.joined(s, refs)), Law.joined(s, refs),
    Equal.sym(String, Maybe.default(&2, String, D.render(s, refs), Law.joined(s, refs)), text,
      Equal.cong(Maybe<&2, String>, String, m => Maybe.default(&2, String, m, Law.joined(s, refs)), D.render(s, refs), Some{text}, rendered)),
    renders_joined(s, refs))

def present_glue(a: Maybe<&2, String>, b: Maybe<&2, String>) -> {Law.present(D.glue(a, b)) == Bool.and(Law.present(a), Law.present(b)) : Bool}:
  match a b:
    case None{} _:
      {==}
    case Some{x} None{}:
      {==}
    case Some{x} Some{y}:
      {==}

def render_present(+s: T.Store, refs: List<&2, D.Ref>) -> {Law.present(D.render(s, refs)) == Law.all_resolve(s, refs) : Bool}:
  match refs:
    case Nil{}:
      {==}
    case +r <> +rest:
      Equal.trans(Bool, Law.present(D.glue(D.resolve(s, r), D.render(s, rest))), Bool.and(Law.present(D.resolve(s, r)), Law.present(D.render(s, rest))), Bool.and(Law.present(D.resolve(s, r)), Law.all_resolve(s, rest)),
        present_glue(D.resolve(s, r), D.render(s, rest)),
        Equal.cong(Bool, Bool, t => Bool.and(Law.present(D.resolve(s, r)), t), Law.present(D.render(s, rest)), Law.all_resolve(s, rest), render_present(s, rest)))

def Law.every_emitted_reference_resolves(s, refs, text, rendered):
  Equal.trans(Bool, Law.all_resolve(s, refs), Law.present(D.render(s, refs)), True{},
    Equal.sym(Bool, Law.present(D.render(s, refs)), Law.all_resolve(s, refs), render_present(s, refs)),
    Equal.cong(Maybe<&2, String>, Bool, m => Law.present(m), D.render(s, refs), Some{text}, rendered))

def glue_none(a: Maybe<&2, String>) -> {D.glue(a, None{}) == None{} : Maybe<&2, String>}:
  match a:
    case Some{x}:
      {==}
    case None{}:
      {==}

# ---------------------------------------------------------------------------
# Each reference reads its own field
# ---------------------------------------------------------------------------
def choice_fields(m: Maybe<&2, T.Choice>) -> {D.omap(~T.Choice, ~String, ~D.choice_field, m) == Law.field_of(m) : Maybe<&2, String>}:
  match m:
    case Some{T.Choice{f, v}}:
      {==}
    case None{}:
      {==}

def choice_values(m: Maybe<&2, T.Choice>) -> {D.omap(~T.Choice, ~String, ~D.choice_value, m) == Law.value_of(m) : Maybe<&2, String>}:
  match m:
    case Some{T.Choice{f, v}}:
      {==}
    case None{}:
      {==}

def source_cites(m: Maybe<&2, T.Source>) -> {D.omap(~T.Source, ~String, ~D.cite, m) == Law.cite_of(m) : Maybe<&2, String>}:
  match m:
    case Some{T.Source{c, t, st, ex}}:
      {==}
    case None{}:
      {==}

def source_texts(m: Maybe<&2, T.Source>, +reviewed: Bool) -> {D.source_quote(m, reviewed) == Law.quote_of(m, reviewed) : Maybe<&2, String>}:
  match m:
    case Some{T.Source{c, t, True{}, ex}}:
      {==}
    case Some{T.Source{c, t, False{}, ex}}:
      {==}
    case None{}:
      {==}

def call_texts(m: Maybe<&2, T.Call>) -> {D.omap(~T.Call, ~String, ~D.said_text, m) == Law.said_by(m) : Maybe<&2, String>}:
  match m:
    case Some{T.Call{p, a, o, an, it, ot, ms, rq, sv}}:
      {==}
    case None{}:
      {==}

def call_quoted(m: Maybe<&2, T.Call>) -> {D.omap(~T.Call, ~String, ~D.said_quoted, m) == Law.quoted_by(m) : Maybe<&2, String>}:
  match m:
    case Some{T.Call{p, a, o, an, it, ot, ms, rq, sv}}:
      {==}
    case None{}:
      {==}

def cell_mapped(m: Maybe<&2, String>) -> {D.omap(~String, ~String, ~N.table_cell, m) == Law.cell_text(m) : Maybe<&2, String>}:
  match m:
    case Some{s}:
      {==}
    case None{}:
      {==}

def call_lines(m: Maybe<&2, T.Call>, line: Nat) -> {D.line_of(m, line) == Law.line_by(m, line) : Maybe<&2, String>}:
  match m:
    case Some{T.Call{p, a, o, an, it, ot, ms, rq, sv}}:
      cell_mapped(List.get(&2, String, N.items(o), line))
    case None{}:
      {==}

def call_ins(m: Maybe<&2, T.Call>) -> {D.omap(~T.Call, ~String, ~D.tokens_in, m) == Law.tokens_in_by(m) : Maybe<&2, String>}:
  match m:
    case Some{T.Call{p, a, o, an, it, ot, ms, rq, sv}}:
      {==}
    case None{}:
      {==}

def call_outs(m: Maybe<&2, T.Call>) -> {D.omap(~T.Call, ~String, ~D.tokens_out, m) == Law.tokens_out_by(m) : Maybe<&2, String>}:
  match m:
    case Some{T.Call{p, a, o, an, it, ot, ms, rq, sv}}:
      {==}
    case None{}:
      {==}

def chances(x: Maybe<&2, Nat>) -> {D.omap(~Nat, ~String, ~N.chance, x) == Law.chance_text(x) : Maybe<&2, String>}:
  match x:
    case Some{p}:
      {==}
    case None{}:
      {==}

def call_chances(m: Maybe<&2, T.Call>, question: Nat) -> {D.chance_of(m, question) == Law.chance_by(m, question) : Maybe<&2, String>}:
  match m:
    case Some{T.Call{p, a, o, an, it, ot, ms, rq, sv}}:
      chances(List.get(&2, Nat, an, question))
    case None{}:
      {==}

def named_card(c: T.Card) -> {Some{D.card_name(c)} == Law.name_on(c) : Maybe<&2, String>}:
  match c:
    case T.Card{a, b, c2, d, e, f, g, h, i, j}:
      {==}

def cell_card(c: T.Card) -> {Some{N.table_cell(D.card_name(c))} == Law.cell_on(c) : Maybe<&2, String>}:
  match c:
    case T.Card{a, b, c2, d, e, f, g, h, i, j}:
      {==}

def api_card(c: T.Card) -> {Some{D.card_api(c)} == Law.api_on(c) : Maybe<&2, String>}:
  match c:
    case T.Card{a, b, c2, d, e, f, g, h, i, j}:
      {==}

def repo_card(c: T.Card) -> {Some{D.card_repo(c)} == Law.repo_on(c) : Maybe<&2, String>}:
  match c:
    case T.Card{a, b, c2, d, e, f, g, h, i, j}:
      {==}

def revision_card(c: T.Card) -> {Some{D.card_revision(c)} == Law.revision_on(c) : Maybe<&2, String>}:
  match c:
    case T.Card{a, b, c2, d, e, f, g, h, i, j}:
      {==}

def file_card(c: T.Card) -> {Some{D.card_file(c)} == Law.file_on(c) : Maybe<&2, String>}:
  match c:
    case T.Card{a, b, c2, d, e, f, g, h, i, j}:
      {==}

def quant_card(c: T.Card) -> {Some{D.card_quantisation(c)} == Law.quant_on(c) : Maybe<&2, String>}:
  match c:
    case T.Card{a, b, c2, d, e, f, g, h, i, j}:
      {==}

def sha_card(c: T.Card) -> {Some{D.card_sha(c)} == Law.sha_on(c) : Maybe<&2, String>}:
  match c:
    case T.Card{a, b, c2, d, e, f, g, h, i, j}:
      {==}

def engine_card(c: T.Card) -> {Some{D.card_engine(c)} == Law.engine_on(c) : Maybe<&2, String>}:
  match c:
    case T.Card{a, b, c2, d, e, f, g, h, i, j}:
      {==}

def commit_card(c: T.Card) -> {Some{D.card_commit(c)} == Law.commit_on(c) : Maybe<&2, String>}:
  match c:
    case T.Card{a, b, c2, d, e, f, g, h, i, j}:
      {==}

def Law.every_reference_reads_its_own_source(s, r):
  match s:
    case T.Store{rehearsal, reviewed, language, author, choices, messages, drafts, probe, sources, writer, judge, calls}:
      match r:
        case D.Fixed{l}:
          {==}
        case D.Index{n}:
          {==}
        case D.ByAuthor{}:
          {==}
        case D.ByLanguage{}:
          {==}
        case D.ChoiceField{i}:
          choice_fields(List.get(&2, T.Choice, choices, i))
        case D.ChoiceValue{i}:
          choice_values(List.get(&2, T.Choice, choices, i))
        case D.MessageCount{}:
          {==}
        case D.DraftCount{}:
          {==}
        case D.SourceCite{i}:
          source_cites(List.get(&2, T.Source, sources, i))
        case D.SourceQuote{i}:
          source_texts(List.get(&2, T.Source, sources, i), reviewed)
        case D.Said{i}:
          call_texts(List.get(&2, T.Call, calls, i))
        case D.SaidQuoted{i}:
          call_quoted(List.get(&2, T.Call, calls, i))
        case D.SaidLine{i, line}:
          call_lines(List.get(&2, T.Call, calls, i), line)
        case D.CallIn{i}:
          call_ins(List.get(&2, T.Call, calls, i))
        case D.CallOut{i}:
          call_outs(List.get(&2, T.Call, calls, i))
        case D.Chance{i, question}:
          call_chances(List.get(&2, T.Call, calls, i), question)
        case D.CardName{role}:
          match role:
            case T.Writer{}:
              named_card(writer)
            case T.Judge{}:
              named_card(judge)
        case D.CardCell{role}:
          match role:
            case T.Writer{}:
              cell_card(writer)
            case T.Judge{}:
              cell_card(judge)
        case D.CardApi{role}:
          match role:
            case T.Writer{}:
              api_card(writer)
            case T.Judge{}:
              api_card(judge)
        case D.CardRepo{role}:
          match role:
            case T.Writer{}:
              repo_card(writer)
            case T.Judge{}:
              repo_card(judge)
        case D.CardRevision{role}:
          match role:
            case T.Writer{}:
              revision_card(writer)
            case T.Judge{}:
              revision_card(judge)
        case D.CardFile{role}:
          match role:
            case T.Writer{}:
              file_card(writer)
            case T.Judge{}:
              file_card(judge)
        case D.CardQuant{role}:
          match role:
            case T.Writer{}:
              quant_card(writer)
            case T.Judge{}:
              quant_card(judge)
        case D.CardSha{role}:
          match role:
            case T.Writer{}:
              sha_card(writer)
            case T.Judge{}:
              sha_card(judge)
        case D.CardEngine{role}:
          match role:
            case T.Writer{}:
              engine_card(writer)
            case T.Judge{}:
              engine_card(judge)
        case D.CardCommit{role}:
          match role:
            case T.Writer{}:
              commit_card(writer)
            case T.Judge{}:
              commit_card(judge)

def Law.one_unresolved_reference_refuses_the_document(s, before, r, after, missing):
  match before:
    case Nil{}:
      %Equal.sym(Maybe<&2, String>, D.resolve(s, r), None{}, missing) : {D.glue(_, D.render(s, after)) == None{} : Maybe<&2, String>}
      {==}
    case +b <> +more:
      %Equal.sym(Maybe<&2, String>, D.render(s, Law.with(D.Ref, more, r, after)), None{}, Law.one_unresolved_reference_refuses_the_document(s, more, r, after, missing)) : {D.glue(D.resolve(s, b), _) == None{} : Maybe<&2, String>}
      glue_none(D.resolve(s, b))

# ---------------------------------------------------------------------------
# Model text
# ---------------------------------------------------------------------------
def get_at(before: List<&2, T.Call>, +c: T.Call, +after: List<&2, T.Call>) -> {List.get(&2, T.Call, Law.with(T.Call, before, c, after), List.length(&2, T.Call, before)) == Some{c} : Maybe<&2, T.Call>}:
  match before:
    case Nil{}:
      {==}
    case b <> more:
      get_at(more, c, after)

def Law.model_text_is_the_receipt_verbatim(rehearsal, reviewed, language, author, choices, messages, drafts, probe, sources, writer, judge, before, purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served, after):
  %Equal.sym(Maybe<&2, T.Call>, List.get(&2, T.Call, Law.with(T.Call, before, T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}, after), List.length(&2, T.Call, before)), Some{T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}}, get_at(before, T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}, after)) : {D.omap(~T.Call, ~String, ~D.said_text, _) == Some{String.trim(output)} : Maybe<&2, String>}
  {==}

def Law.no_call_no_model_text(rehearsal, reviewed, language, author, choices, messages, drafts, probe, sources, writer, judge, i):
  match i:
    case 0n:
      {==}
    case 1n+p:
      {==}

def Law.a_fixed_reference_is_its_table_entry(s, l):
  {==}

def Law.the_printed_table_lists_every_fixed_string(l):
  match l:
    case Lab.Rehearsal{}:
      {==}
    case Lab.Title{}:
      {==}
    case Lab.HeadSteps{}:
      {==}
    case Lab.HeadAudience{}:
      {==}
    case Lab.HeadBackground{}:
      {==}
    case Lab.HeadSource{}:
      {==}
    case Lab.NewLine{}:
      {==}
    case Lab.Bullet{}:
      {==}
    case Lab.Colon{}:
      {==}
    case Lab.Comma{}:
      {==}
    case Lab.Space{}:
      {==}
    case Lab.ParenOpen{}:
      {==}
    case Lab.ParenClose{}:
      {==}
    case Lab.At{}:
      {==}
    case Lab.RowStart{}:
      {==}
    case Lab.Cell{}:
      {==}
    case Lab.RowEnd{}:
      {==}
    case Lab.StepsHead{}:
      {==}
    case Lab.StepsRule{}:
      {==}
    case Lab.AudienceHead{}:
      {==}
    case Lab.AudienceRule{}:
      {==}
    case Lab.QuoteMark{}:
      {==}
    case Lab.Dot{}:
      {==}
    case Lab.DigitZero{}:
      {==}
    case Lab.AiaPrefix{}:
      {==}
    case Lab.AiaVersion{}:
      {==}
    case Lab.CodeEAI{}:
      {==}
    case Lab.CodePAI{}:
      {==}
    case Lab.CodeHAb{}:
      {==}
    case Lab.CodePh{}:
      {==}
    case Lab.CodeEh{}:
      {==}
    case Lab.CodeNc{}:
      {==}
    case Lab.CodeHin{}:
      {==}
    case Lab.CodeR{}:
      {==}
    case Lab.CodeNr{}:
      {==}
    case Lab.NameEAI{}:
      {==}
    case Lab.NamePAI{}:
      {==}
    case Lab.NameHAb{}:
      {==}
    case Lab.NamePh{}:
      {==}
    case Lab.NameEh{}:
      {==}
    case Lab.NameNc{}:
      {==}
    case Lab.NameHin{}:
      {==}
    case Lab.NameR{}:
      {==}
    case Lab.NameNr{}:
      {==}
    case Lab.FieldProportion{}:
      {==}
    case Lab.FieldContributions{}:
      {==}
    case Lab.FieldInitiative{}:
      {==}
    case Lab.FieldReview{}:
      {==}
    case Lab.FieldApplication{}:
      {==}
    case Lab.FieldModel{}:
      {==}
    case Lab.FieldSha{}:
      {==}
    case Lab.FieldLanguage{}:
      {==}
    case Lab.FieldAuthor{}:
      {==}
    case Lab.FieldAuthorInput{}:
      {==}
    case Lab.FieldThread{}:
      {==}
    case Lab.FieldDrafts{}:
      {==}
    case Lab.FieldNetwork{}:
      {==}
    case Lab.LoopbackOnly{}:
      {==}
    case Lab.NotSandboxed{}:
      {==}
    case Lab.Program{}:
      {==}
    case Lab.Version{}:
      {==}
    case Lab.PurposeReply{}:
      {==}
    case Lab.PurposeReaders{}:
      {==}
    case Lab.PurposeQuestions{}:
      {==}
    case Lab.PurposeExplain{}:
      {==}
    case Lab.PurposeJudging{}:
      {==}
    case Lab.Rejected{}:
      {==}
    case Lab.ServedAs{}:
      {==}

def Law.every_quoted_line_is_marked():
  {==}

# ---------------------------------------------------------------------------
# Every model is named
# ---------------------------------------------------------------------------
def names_append(a: List<&2, D.Ref>, +b: List<&2, D.Ref>, +role: T.Role) -> {Law.names(D.cat(a, b), role) == Bool.or(Law.names(a, role), Law.names(b, role)) : Bool}:
  match a:
    case Nil{}:
      {==}
    case +r <> +rest:
      Equal.trans(Bool, Bool.or(Law.names_role(r, role), Law.names(D.cat(rest, b), role)), Bool.or(Law.names_role(r, role), Bool.or(Law.names(rest, role), Law.names(b, role))), Bool.or(Bool.or(Law.names_role(r, role), Law.names(rest, role)), Law.names(b, role)),
        Equal.cong(Bool, Bool, t => Bool.or(Law.names_role(r, role), t), Law.names(D.cat(rest, b), role), Bool.or(Law.names(rest, role), Law.names(b, role)), names_append(rest, b, role)),
        Equal.sym(Bool, Bool.or(Bool.or(Law.names_role(r, role), Law.names(rest, role)), Law.names(b, role)), Bool.or(Law.names_role(r, role), Bool.or(Law.names(rest, role), Law.names(b, role))), or_assoc(Law.names_role(r, role), Law.names(rest, role), Law.names(b, role))))

def names_left(+a: List<&2, D.Ref>, +b: List<&2, D.Ref>, +role: T.Role, e: {Law.names(a, role) == True{} : Bool}) -> {Law.names(D.cat(a, b), role) == True{} : Bool}:
  %Equal.sym(Bool, Law.names(D.cat(a, b), role), Bool.or(Law.names(a, role), Law.names(b, role)), names_append(a, b, role)) : {_ == True{} : Bool}
  %Equal.sym(Bool, Law.names(a, role), True{}, e) : {Bool.or(_, Law.names(b, role)) == True{} : Bool}
  {==}

def names_right(+a: List<&2, D.Ref>, +b: List<&2, D.Ref>, +role: T.Role, e: {Law.names(b, role) == True{} : Bool}) -> {Law.names(D.cat(a, b), role) == True{} : Bool}:
  %Equal.sym(Bool, Law.names(D.cat(a, b), role), Bool.or(Law.names(a, role), Law.names(b, role)), names_append(a, b, role)) : {_ == True{} : Bool}
  %Equal.sym(Bool, Law.names(b, role), True{}, e) : {Bool.or(Law.names(a, role), _) == True{} : Bool}
  or_true(Law.names(a, role))

def role_same(r: T.Role) -> {Law.is_role(r, r) == True{} : Bool}:
  match r:
    case T.Writer{}:
      {==}
    case T.Judge{}:
      {==}

def named_here(+role: T.Role, +more: List<&2, D.Ref>) -> {Law.names(D.Fixed{Lab.Cell{}} <> D.CardCell{role} <> more, role) == True{} : Bool}:
  %Equal.sym(Bool, Law.is_role(role, role), True{}, role_same(role)) : {Bool.or(_, Law.names(more, role)) == True{} : Bool}
  {==}

def step_names(+purpose: T.Purpose, +accepted: Bool, +output: String, +answers: List<&2, Nat>, +input_tokens: Nat, +output_tokens: Nat, +millis: Nat, +request: String, +served: String, +i: Nat) -> {Law.names(D.step(T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}, i), D.role_of(purpose)) == True{} : Bool}:
  names_right([D.Fixed{Lab.RowStart{}}, D.Index{1n+i}, D.Fixed{Lab.Cell{}}, D.Fixed{D.purpose_label(purpose)}], D.cat(D.rejected_mark(accepted), [D.Fixed{Lab.Cell{}}, D.CardCell{D.role_of(purpose)}, D.Fixed{Lab.Cell{}}, D.CallIn{i}, D.Fixed{Lab.Cell{}}, D.CallOut{i}, D.Fixed{Lab.RowEnd{}}, D.Fixed{Lab.NewLine{}}]), D.role_of(purpose),
    names_right(D.rejected_mark(accepted), [D.Fixed{Lab.Cell{}}, D.CardCell{D.role_of(purpose)}, D.Fixed{Lab.Cell{}}, D.CallIn{i}, D.Fixed{Lab.Cell{}}, D.CallOut{i}, D.Fixed{Lab.RowEnd{}}, D.Fixed{Lab.NewLine{}}], D.role_of(purpose),
      named_here(D.role_of(purpose), [D.Fixed{Lab.Cell{}}, D.CallIn{i}, D.Fixed{Lab.Cell{}}, D.CallOut{i}, D.Fixed{Lab.RowEnd{}}, D.Fixed{Lab.NewLine{}}])))

def steps_names(before: List<&2, T.Call>, +purpose: T.Purpose, +accepted: Bool, +output: String, +answers: List<&2, Nat>, +input_tokens: Nat, +output_tokens: Nat, +millis: Nat, +request: String, +served: String, +after: List<&2, T.Call>, +i: Nat) -> {Law.names(D.steps(Law.with(T.Call, before, T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}, after), i), D.role_of(purpose)) == True{} : Bool}:
  match before:
    case Nil{}:
      names_left(D.step(T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}, i), D.steps(after, 1n+i), D.role_of(purpose),
        step_names(purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served, i))
    case +b <> +more:
      names_right(D.step(b, i), D.steps(Law.with(T.Call, more, T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}, after), 1n+i), D.role_of(purpose),
        steps_names(more, purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served, after, 1n+i))

def table_names(+made: List<&2, T.Call>, +role: T.Role, e: {Law.names(D.steps(made, 0n), role) == True{} : Bool}) -> {Law.names(D.steps_table(made), role) == True{} : Bool}:
  names_right(D.steps_head(), D.cat(D.steps(made, 0n), [D.Fixed{Lab.NewLine{}}]), role,
    names_left(D.steps(made, 0n), [D.Fixed{Lab.NewLine{}}], role, e))

def disclosure_names(+s: T.Store, +audience: Bool, +role: T.Role, e: {Law.names(D.steps_table(D.calls(s)), role) == True{} : Bool}) -> {Law.names(D.disclosure(s, audience), role) == True{} : Bool}:
  +made = D.calls(s)
  +tail = D.cat(D.inputs(s), D.cat(D.audience_part(audience, made), D.background(made, D.sources(s))))
  +t6 = D.cat(D.steps_table(made), tail)
  +t5 = D.cat(D.models(made), t6)
  +t4 = D.cat(D.fields(s), t5)
  +t3 = D.cat(D.standard_sources(D.sources(s), 0n), t4)
  +t2 = D.cat(D.statement(s), t3)
  +t1 = D.cat(D.title(), t2)
  +t0 = D.cat(D.rehearsal_mark(D.rehearsal(s)), t1)
  names_right(D.meta_guard(s), t0, role,
  names_right(D.rehearsal_mark(D.rehearsal(s)), t1, role,
  names_right(D.title(), t2, role,
  names_right(D.statement(s), t3, role,
  names_right(D.standard_sources(D.sources(s), 0n), t4, role,
  names_right(D.fields(s), t5, role,
  names_right(D.models(made), t6, role,
  names_left(D.steps_table(made), tail, role, e))))))))

def Law.the_disclosure_names_every_model(rehearsal, reviewed, language, author, choices, messages, drafts, probe, sources, writer, judge, before, purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served, after, audience):
  +made = Law.with(T.Call, before, T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}, after)
  disclosure_names(T.Store{rehearsal, reviewed, language, author, choices, messages, drafts, probe, sources, writer, judge, made}, audience, D.role_of(purpose),
    table_names(made, D.role_of(purpose),
      steps_names(before, purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served, after, 0n)))

def role_is_same(r: T.Role) -> {D.same_role(r, r) == True{} : Bool}:
  match r:
    case T.Writer{}:
      {==}
    case T.Judge{}:
      {==}

def has_role_at(before: List<&2, T.Call>, +purpose: T.Purpose, +accepted: Bool, +output: String, +answers: List<&2, Nat>, +input_tokens: Nat, +output_tokens: Nat, +millis: Nat, +request: String, +served: String, +after: List<&2, T.Call>) -> {D.has_role(Law.with(T.Call, before, T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}, after), D.role_of(purpose)) == True{} : Bool}:
  match before:
    case Nil{}:
      %Equal.sym(Bool, D.same_role(D.role_of(purpose), D.role_of(purpose)), True{}, role_is_same(D.role_of(purpose))) : {Bool.or(_, D.has_role(after, D.role_of(purpose))) == True{} : Bool}
      {==}
    case +b <> +more:
      %Equal.sym(Bool, D.has_role(Law.with(T.Call, more, T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}, after), D.role_of(purpose)), True{}, has_role_at(more, purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served, after)) : {Bool.or(D.same_role(D.role_of(D.purpose(b)), D.role_of(purpose)), _) == True{} : Bool}
      or_true(D.same_role(D.role_of(D.purpose(b)), D.role_of(purpose)))

def writer_listed(judge_used: Bool) -> {Law.names(D.both_names(True{}, judge_used), T.Writer{}) == True{} : Bool}:
  match judge_used:
    case True{}:
      {==}
    case False{}:
      {==}

def judge_listed(writer_used: Bool) -> {Law.names(D.both_names(writer_used, True{}), T.Judge{}) == True{} : Bool}:
  match writer_used:
    case True{}:
      {==}
    case False{}:
      {==}

def names_model(role: T.Role, +made: List<&2, T.Call>, e: {D.has_role(made, role) == True{} : Bool}) -> {Law.names(D.model_names(made), role) == True{} : Bool}:
  match role:
    case T.Writer{}:
      %Equal.sym(Bool, D.has_role(made, T.Writer{}), True{}, e) : {Law.names(D.both_names(_, D.has_role(made, T.Judge{})), T.Writer{}) == True{} : Bool}
      writer_listed(D.has_role(made, T.Judge{}))
    case T.Judge{}:
      %Equal.sym(Bool, D.has_role(made, T.Judge{}), True{}, e) : {Law.names(D.both_names(D.has_role(made, T.Writer{}), _), T.Judge{}) == True{} : Bool}
      judge_listed(D.has_role(made, T.Writer{}))

def Law.the_statement_names_every_model(rehearsal, reviewed, language, author, choices, messages, drafts, probe, sources, writer, judge, before, purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served, after):
  +made = Law.with(T.Call, before, T.Call{purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served}, after)
  +s : T.Store = T.Store{rehearsal, reviewed, language, author, choices, messages, drafts, probe, sources, writer, judge, made}
  +amount = D.scale_of(s)
  +rest = D.cat(D.words_line(amount, reviewed), D.cat(D.model_names(made), D.version_end()))
  names_right(D.code_line(amount, reviewed), D.cat(D.model_names(made), rest), D.role_of(purpose),
    names_left(D.model_names(made), rest, D.role_of(purpose),
      names_model(D.role_of(purpose), made, has_role_at(before, purpose, accepted, output, answers, input_tokens, output_tokens, millis, request, served, after))))

def Law.a_writer_name_is_the_writer_card(rehearsal, reviewed, language, author, choices, messages, drafts, probe, sources, name, repo, revision, file, quantisation, sha, engine, commit, machine, api, judge, calls):
  {==}

def Law.a_model_line_says_what_it_answers_as(role):
  match role:
    case T.Writer{}:
      {==}
    case T.Judge{}:
      {==}

def Law.the_named_model_passes():
  {==}

def Law.another_model_under_a_listed_name_is_caught():
  {==}

# ---------------------------------------------------------------------------
# No review claim without the seal
# ---------------------------------------------------------------------------
def claims_append(a: List<&2, D.Ref>, +b: List<&2, D.Ref>) -> {Law.claims_review(D.cat(a, b)) == Bool.or(Law.claims_review(a), Law.claims_review(b)) : Bool}:
  match a:
    case Nil{}:
      {==}
    case +r <> +rest:
      Equal.trans(Bool, Bool.or(Law.is_review_claim(r), Law.claims_review(D.cat(rest, b))), Bool.or(Law.is_review_claim(r), Bool.or(Law.claims_review(rest), Law.claims_review(b))), Bool.or(Bool.or(Law.is_review_claim(r), Law.claims_review(rest)), Law.claims_review(b)),
        Equal.cong(Bool, Bool, t => Bool.or(Law.is_review_claim(r), t), Law.claims_review(D.cat(rest, b)), Bool.or(Law.claims_review(rest), Law.claims_review(b)), claims_append(rest, b)),
        Equal.sym(Bool, Bool.or(Bool.or(Law.is_review_claim(r), Law.claims_review(rest)), Law.claims_review(b)), Bool.or(Law.is_review_claim(r), Bool.or(Law.claims_review(rest), Law.claims_review(b))), or_assoc(Law.is_review_claim(r), Law.claims_review(rest), Law.claims_review(b))))

def quiet_cat(+a: List<&2, D.Ref>, +b: List<&2, D.Ref>, ea: {Law.claims_review(a) == False{} : Bool}, eb: {Law.claims_review(b) == False{} : Bool}) -> {Law.claims_review(D.cat(a, b)) == False{} : Bool}:
  %Equal.sym(Bool, Law.claims_review(D.cat(a, b)), Bool.or(Law.claims_review(a), Law.claims_review(b)), claims_append(a, b)) : {_ == False{} : Bool}
  %Equal.sym(Bool, Law.claims_review(a), False{}, ea) : {Bool.or(_, Law.claims_review(b)) == False{} : Bool}
  eb

def quiet_code_line(amount: D.Scale) -> {Law.claims_review(D.code_line(amount, False{})) == False{} : Bool}:
  match amount:
    case D.AllAI{}:
      {==}
    case D.MostlyAI{}:
      {==}
    case D.EvenBlend{}:
      {==}
    case D.MostlyHuman{}:
      {==}
    case D.AllHuman{}:
      {==}

def quiet_words_line(amount: D.Scale) -> {Law.claims_review(D.words_line(amount, False{})) == False{} : Bool}:
  match amount:
    case D.AllAI{}:
      {==}
    case D.MostlyAI{}:
      {==}
    case D.EvenBlend{}:
      {==}
    case D.MostlyHuman{}:
      {==}
    case D.AllHuman{}:
      {==}

def quiet_names(writer_used: Bool, judge_used: Bool) -> {Law.claims_review(D.both_names(writer_used, judge_used)) == False{} : Bool}:
  match writer_used judge_used:
    case True{} True{}:
      {==}
    case True{} False{}:
      {==}
    case False{} True{}:
      {==}
    case False{} False{}:
      {==}

def Law.unsealed_text_is_never_called_reviewed(rehearsal, language, author, choices, messages, drafts, probe, sources, writer, judge, calls):
  +s : T.Store = T.Store{rehearsal, False{}, language, author, choices, messages, drafts, probe, sources, writer, judge, calls}
  +amount = D.scale_of(s)
  +quiet = quiet_names(D.has_role(calls, T.Writer{}), D.has_role(calls, T.Judge{}))
  +names = D.model_names(calls)
  +last = D.cat(names, D.version_end())
  +middle = D.cat(D.words_line(amount, False{}), last)
  quiet_cat(D.code_line(amount, False{}), D.cat(names, middle), quiet_code_line(amount),
    quiet_cat(names, middle, quiet_names(D.has_role(calls, T.Writer{}), D.has_role(calls, T.Judge{})),
      quiet_cat(D.words_line(amount, False{}), last, quiet_words_line(amount),
        quiet_cat(names, D.version_end(), quiet_names(D.has_role(calls, T.Writer{}), D.has_role(calls, T.Judge{})), {==}))))

# ---------------------------------------------------------------------------
def Law.only_the_unreviewed_quote_before_sealing():
  {==}

def Law.only_the_reviewed_quote_after_sealing():
  {==}

def Law.an_old_standard_never_invents_a_review_quote():
  {==}

# Proportion
# ---------------------------------------------------------------------------
def Law.no_human_words_is_entirely_ai():
  {==}

def Law.six_tenths_is_primarily_ai():
  {==}

def Law.half_is_a_blend():
  {==}

def Law.little_model_text_is_primarily_human():
  {==}

def Law.no_model_text_is_human():
  {==}

def Law.a_rehearsal_letter_says_so_first(reviewed, language, author, choices, messages, drafts, probe, sources, writer, judge, calls):
  {==}

# ---------------------------------------------------------------------------
# Drafts
# ---------------------------------------------------------------------------
def Law.a_message_marked_draft_is_a_draft(id, from, date, subject, body, labels):
  {==}

def member_with(before: List<&2, String>, +after: List<&2, String>) -> {G.member(Law.with(String, before, "DRAFT", after), "DRAFT") == True{} : Bool}:
  match before:
    case Nil{}:
      {==}
    case +b <> +more:
      %Equal.sym(Bool, G.member(Law.with(String, more, "DRAFT", after), "DRAFT"), True{}, member_with(more, after)) : {Bool.or(String.eq(b, "DRAFT"), _) == True{} : Bool}
      or_true(String.eq(b, "DRAFT"))

def Law.a_message_labelled_draft_is_a_draft(id, from, date, subject, body, before, after, flag):
  %Equal.sym(Bool, G.member(Law.with(String, before, "DRAFT", after), "DRAFT"), True{}, member_with(before, after)) : {Bool.or(flag, Bool.or(_, String.starts_with(id, "draft"))) == True{} : Bool}
  or_true(flag)

def Law.a_message_with_a_draft_id_is_a_draft(rest, from, date, subject, body, labels, flag):
  %Equal.sym(Bool, Bool.or(G.member(labels, "DRAFT"), True{}), True{}, or_true(G.member(labels, "DRAFT"))) : {Bool.or(flag, _) == True{} : Bool}
  or_true(flag)

def keep_append(draft: Bool, +b: M.Message, +x: List<&2, M.Message>, +y: List<&2, M.Message>) -> {M.keep_sent(draft, b, List.append(&2, M.Message, x, y)) == List.append(&2, M.Message, M.keep_sent(draft, b, x), y) : List<&2, M.Message>}:
  match draft:
    case True{}:
      {==}
    case False{}:
      {==}


def keep_with(draft: Bool, +b: M.Message, +x: List<&2, M.Message>, +m: M.Message, +y: List<&2, M.Message>) -> {M.keep_sent(draft, b, Law.with(M.Message, x, m, y)) == Law.with(M.Message, M.keep_sent(draft, b, x), m, y) : List<&2, M.Message>}:
  match draft:
    case True{}:
      {==}
    case False{}:
      {==}


def Law.a_draft_never_joins_the_conversation(before, m, after, draft):
  match before:
    case Nil{}:
      %Equal.sym(Bool, M.is_draft(m), True{}, draft) : {M.keep_sent(_, m, M.conversation(after)) == M.conversation(after) : List<&2, M.Message>}
      {==}
    case +b <> +more:
      %Equal.sym(List<&2, M.Message>, M.conversation(Law.with(M.Message, more, m, after)), List.append(&2, M.Message, M.conversation(more), M.conversation(after)), Law.a_draft_never_joins_the_conversation(more, m, after, draft)) : {M.keep_sent(M.is_draft(b), b, _) == List.append(&2, M.Message, M.keep_sent(M.is_draft(b), b, M.conversation(more)), M.conversation(after)) : List<&2, M.Message>}
      keep_append(M.is_draft(b), b, M.conversation(more), M.conversation(after))

def Law.every_sent_message_stays_in_order(before, m, after, sent):
  match before:
    case Nil{}:
      %Equal.sym(Bool, M.is_draft(m), False{}, sent) : {M.keep_sent(_, m, M.conversation(after)) == m <> M.conversation(after) : List<&2, M.Message>}
      {==}
    case +b <> +more:
      %Equal.sym(List<&2, M.Message>, M.conversation(Law.with(M.Message, more, m, after)), Law.with(M.Message, M.conversation(more), m, M.conversation(after)), Law.every_sent_message_stays_in_order(more, m, after, sent)) : {M.keep_sent(M.is_draft(b), b, _) == Law.with(M.Message, M.keep_sent(M.is_draft(b), b, M.conversation(more)), m, M.conversation(after)) : List<&2, M.Message>}
      keep_with(M.is_draft(b), b, M.conversation(more), m, M.conversation(after))

def Law.the_reply_instruction_never_depends_on_the_mail(language, author, choices, one, other):
  {==}

def Law.the_reader_instructions_never_depend_on_quoted_text(count, thread, letter, other):
  {==}

def Law.the_question_instructions_never_depend_on_quoted_text(count, reader, letter, other):
  {==}

def Law.the_explanation_instruction_never_depends_on_the_source(language, source, other):
  {==}

def Law.reasoning_never_becomes_text(content, reasoning):
  {==}

def and_false(x: Bool) -> {Bool.and(x, False{}) == False{} : Bool}:
  match x:
    case True{}:
      {==}
    case False{}:
      {==}

def Law.a_cut_off_answer_is_not_usable(list, content, api, served):
  and_false(String.eq(served, api))

def Law.an_answer_from_another_model_is_not_usable(list, content, finish, api, served, differs):
  %Equal.sym(Bool, String.eq(served, api), False{}, differs) : {Bool.and(_, A.fits(list, content, finish)) == False{} : Bool}
  {==}

def Law.a_whole_answer_from_the_asked_model_is_usable():
  {==}

def Law.a_judgement_from_another_model_is_refused(x, count, api, differs):
  %Equal.sym(Bool, String.eq(A.served(x), api), False{}, differs) : {A.from_model(_, x, count) == None{} : Maybe<&2, List<&2, Nat>>}
  {==}

# ---------------------------------------------------------------------------
# Gates
# ---------------------------------------------------------------------------
def Law.every_session_variable_is_seen():
  {==}

def any_variable_with(before: List<&2, String>, +after: List<&2, String>) -> {Gate.any_agent_variable(Law.with(String, before, "CLAUDECODE", after)) == True{} : Bool}:
  match before:
    case Nil{}:
      {==}
    case +b <> +more:
      %Equal.sym(Bool, Gate.any_agent_variable(Law.with(String, more, "CLAUDECODE", after)), True{}, any_variable_with(more, after)) : {Bool.or(G.member(Gate.agent_variables(), b), _) == True{} : Bool}
      or_true(G.member(Gate.agent_variables(), b))

def Law.a_session_variable_anywhere_marks_the_session(before, after, commands):
  %Equal.sym(Bool, Gate.any_agent_variable(Law.with(String, before, "CLAUDECODE", after)), True{}, any_variable_with(before, after)) : {Bool.or(_, Gate.any_agent_command(commands)) == True{} : Bool}
  {==}

def Law.an_agent_above_marks_the_session():
  {==}

def Law.a_coding_agent_binary_above_marks_the_session():
  {==}

def Law.a_plain_terminal_is_not_an_agent_session():
  {==}

def Law.a_real_run_inside_an_agent_session_is_refused(invented):
  match invented:
    case True{}:
      {==}
    case False{}:
      {==}

def Law.a_real_run_in_a_plain_terminal_is_allowed(invented):
  match invented:
    case True{}:
      {==}
    case False{}:
      {==}

def Law.a_real_run_from_an_unknown_caller_is_refused(invented):
  match invented:
    case True{}:
      {==}
    case False{}:
      {==}

def Law.a_rehearsal_needs_an_invented_job(who):
  match who:
    case Gate.Agent{}:
      {==}
    case Gate.Plain{}:
      {==}
    case Gate.Unclear{}:
      {==}

def Law.a_whole_chain_is_known():
  {==}

def Law.a_chain_that_breaks_off_is_unknown():
  {==}

def Law.a_chain_deeper_than_the_limit_is_unknown():
  {==}

def Law.an_unknown_chain_is_not_a_plain_terminal():
  {==}

def Law.an_agent_variable_tells_even_without_a_chain():
  {==}

def Law.a_step_that_reaches_outside_is_refused(made_up, marked):
  {==}

def Law.a_real_step_in_an_agent_session_is_refused():
  {==}

def Law.a_real_step_in_a_plain_terminal_runs():
  {==}

def Law.a_rehearsal_step_runs_in_an_agent_session():
  {==}

def Law.a_busy_port_is_never_used():
  {==}

def Law.unknown_memory_is_not_enough(needed):
  {==}

def Law.a_probe_that_reached_outside_is_not_a_sandbox(loopback, other):
  {==}

def Law.a_path_with_a_quote_makes_no_profile():
  {==}

def Law.a_short_reply_body_is_refused():
  {==}

def Law.a_truncated_chunked_body_is_refused():
  {==}

def Law.a_whole_chunked_body_is_read():
  {==}

def Law.the_directory_of_a_path():
  {==}

def Law.an_unknown_job_key_is_refused():
  {==}

def Law.a_bold_only_body_reaches_the_prompt_as_text():
  {==}

def Law.inline_markup_in_plain_mail_is_not_html_detection():
  {==}

def Law.markup_becomes_the_visible_text():
  {==}

def Law.quoted_history_is_kept():
  {==}

def Law.unseen_elements_are_left_out():
  {==}

def Law.plain_text_is_left_alone():
  {==}

def Law.a_body_without_markup_is_unchanged(body, plain):
  %Equal.sym(Bool, V.is_html(body), False{}, plain) : {V.visible_when(_, body) == body : String}
  {==}

def Law.a_model_reads_the_visible_text(id, from, date, subject, body, labels, draft):
  {==}

def Law.an_uppercase_tag_is_still_a_tag():
  {==}

def Law.quoted_material_cannot_close_its_block():
  {==}

def Law.a_carriage_return_cannot_leave_a_quote():
  {==}

def Law.a_heading_that_appears_twice_is_refused():
  {==}

def Law.a_heading_that_appears_once_is_found():
  {==}

def Law.a_plain_message_is_read():
  {==}

def Law.a_draft_flag_that_is_not_true_or_false_is_refused():
  {==}

def Law.labels_that_are_not_a_list_are_refused():
  {==}

def Law.a_label_that_is_not_text_is_refused():
  {==}

def Law.an_id_that_is_not_text_is_refused():
  {==}

def Law.the_thread_is_never_a_source():
  {==}

def Law.another_file_is_not_the_thread():
  {==}

def Law.a_failed_comparison_never_allows_a_source(extra):
  {==}

def Law.the_server_we_start_is_the_binary_we_hashed():
  {==}

def Law.a_server_argument_with_a_path_is_refused():
  {==}

def Law.a_server_that_does_not_load_the_hashed_weights_is_refused():
  {==}

def Law.the_usual_server_arguments_are_accepted():
  {==}

def Law.the_server_sandbox_refuses_the_network():
  {==}

def Law.the_server_sandbox_allows_no_outgoing_connection():
  {==}

def Law.a_server_that_reaches_outside_is_not_fenced():
  {==}

def Law.a_server_that_reaches_other_local_ports_is_not_fenced():
  {==}

def Law.a_server_that_reaches_nothing_is_fenced():
  {==}

def Law.nothing_printed_is_no_process():
  {==}

def Law.the_whole_process_group_is_never_stopped():
  {==}

def Law.the_first_process_is_never_stopped():
  {==}

def Law.a_negative_number_is_no_process():
  {==}

def Law.words_are_no_process():
  {==}

def Law.the_number_our_start_printed_is_ours():
  {==}

def Law.a_listener_we_did_not_start_is_not_ours():
  {==}

def Law.a_worker_of_our_server_is_ours():
  {==}

def Law.a_port_nobody_holds_is_not_ours():
  {==}

def Law.one_stranger_among_the_listeners_is_enough():
  {==}

def Law.only_our_server_and_its_own_are_stopped():
  {==}

def Law.a_probability_above_one_is_refused():
  {==}

def Law.two_is_no_probability():
  {==}

def Law.a_negative_probability_is_refused():
  {==}

def Law.a_large_exponent_is_refused():
  {==}

def Law.a_small_probability_in_exponent_form_is_read():
  {==}

def Law.a_receipt_keeps_both_probability_endpoints():
  {==}

def Law.a_receipt_refuses_one_extra_millionth():
  {==}

def Law.a_bad_second_probability_refuses_the_call():
  {==}

def Law.a_receipt_does_not_round_fractional_millionths():
  {==}

def Law.a_receipt_refuses_negative_millionths():
  {==}

def Law.a_reply_without_its_last_line_is_refused():
  {==}

def Law.the_public_example_revision_passes():
  {==}

def Law.matching_private_revisions_are_not_a_release():
  {==}

def Law.a_stale_example_receipt_fails():
  {==}

def Law.the_apache_text_needs_its_attribution(digest):
  {==}

def Law.a_notice_without_the_apache_text_fails():
  {==}

def Law.the_apache_text_and_notice_pass():
  {==}

def Law.duplicate_object_keys_are_refused(v1, v2):
  {==}

def Law.distinct_object_keys_are_accepted(v1, v2):
  {==}

def Law.duplicate_job_key_is_refused():
  {==}

def Law.duplicate_thread_draft_key_is_refused():
  {==}

def Law.json_parse_refuses_duplicate_keys():
  {==}

def Law.json_parse_accepts_distinct_keys():
  {==}

def Law.non_terminal_low_surrogate_is_replaced():
  {==}

def Law.valid_surrogate_pair_is_decoded():
  {==}

def Law.relative_binary_is_refused():
  {==}

def Law.relative_weights_dir_is_refused():
  {==}

def Law.empty_weights_dir_is_refused():
  {==}

def Law.empty_weights_list_is_refused():
  {==}

def Law.stdin_token_binary_is_refused():
  {==}

def Law.dev_stdin_binary_is_refused():
  {==}

def Law.absolute_weight_file_is_refused():
  {==}

def Law.parent_traversal_weight_file_is_refused():
  {==}

def Law.newline_in_weight_file_is_refused():
  {==}

def Law.absolute_model_paths_and_unicode_weights_are_accepted():
  {==}

def Law.escaped_openssl_digest_is_refused():
  {==}

def Law.valid_sha256_digest_is_accepted():
  {==}

def Law.relative_self_path_is_refused():
  {==}

def Law.absolute_self_path_is_accepted():
  {==}

def Law.openssl_digest_argv_refuses_options_relative_and_stdin():
  {==}

def Law.openssl_digest_argv_omits_double_dash_for_safe_paths():
  {==}

def Law.lsof_txt_path_ignores_warnings_and_non_txt_entries():
  {==}

def Law.lsof_txt_path_extracts_txt_with_warnings_spaces_and_chinese():
  {==}

def Law.thread_header_strips_newlines():
  {==}

def Law.thread_header_strips_unicode_line_separators():
  {==}

def Law.thread_header_keeps_ordinary_and_chinese_names():
  {==}

def bar_prefixed_all(lines: List<&2, String>) -> {M.all_bar_prefixed(M.prefix_bar(lines)) == True{} : Bool}:
  match lines:
    case Nil{}:
      {==}
    case _ <> rest:
      bar_prefixed_all(rest)

def Law.every_prefixed_body_line_starts_with_bar(lines):
  bar_prefixed_all(lines)

def Law.thread_body_cannot_emit_raw_separator_on_lf():
  {==}

def Law.thread_body_cannot_emit_raw_separator_on_cr_or_u2028():
  {==}

def Law.thread_body_keeps_chinese_text():
  {==}

def Law.judge_instructions_never_depend_on_question_text(q1, q2, i):
  {==}

def Law.judge_state_quotes_and_spaces_questions():
  {==}

def Law.judge_state_keeps_chinese_question():
  {==}

def Law.zero_port_is_refused():
  {==}

def Law.out_of_range_port_is_refused():
  {==}

def Law.valid_ports_are_accepted():
  {==}

def Law.high_port_probe_stays_in_range():
  {==}

def Law.oversized_chunk_size_is_broken(v, out):
  {==}

def Law.empty_chunk_size_line_is_broken(out):
  {==}

def Law.bare_lf_in_chunk_extension_is_broken(sz, out):
  {==}

def Law.valid_chunk_extension_cr_continues(sz, out):
  {==}

def Law.complete_content_length_reply_does_not_wait_for_eof():
  {==}

def Law.short_content_length_reply_is_not_complete():
  {==}

def Law.close_delimited_reply_waits_for_eof():
  {==}

def Law.colon_in_content_length_is_refused():
  {==}

def Law.indented_content_length_is_refused():
  {==}

def Law.bare_lf_in_http_headers_is_refused():
  {==}

def Law.valid_crlf_content_length_reply_is_accepted():
  {==}

def Law.blank_model_name_is_not_named():
  {==}

def Law.whitespace_model_name_is_not_named():
  {==}

def Law.visible_chinese_model_name_is_named():
  {==}

def Law.single_line_field_refuses_breaks():
  {==}

def Law.single_line_field_accepts_chinese_names():
  {==}

def Law.table_cell_escapes_pipes_and_preceding_backslashes():
  {==}

def Law.table_cell_keeps_ordinary_and_chinese_text():
  {==}

def Law.explanation_headings_are_quoted_in_disclosure():
  {==}

def Law.explanation_text_is_preserved_inside_quote():
  {==}

def Law.shorter_judging_answers_refuse_disclosure():
  {==}

def Law.matching_judging_answers_render_disclosure():
  {==}

def Law.indexed_purpose_requires_nat_at():
  {==}

def Law.plain_purpose_refuses_at():
  {==}

def Law.indexed_purpose_with_nat_at_is_accepted():
  {==}

def Law.unicode_separators_and_nbsp_cannot_keep_contrary_review():
  {==}

def Law.unicode_line_sep_cannot_leave_quote():
  {==}

def Law.trailing_spaces_do_not_change_model_size():
  {==}

def Law.trimmed_chinese_model_size_matches_visible_length():
  {==}

def Law.uppercase_think_tag_is_unacceptable():
  {==}

def Law.unicode_blank_reply_is_unacceptable():
  {==}

def Law.chinese_reply_is_acceptable():
  {==}

def Law.cr_separated_items_are_split():
  {==}

def Law.integral_float_usage_number_decodes():
  {==}

def Law.scientific_usage_number_decodes():
  {==}

def Law.fractional_usage_number_is_refused():
  {==}

def Law.models_list_requires_exact_id():
  {==}

def Law.plain_angle_brackets_sharing_tag_prefix_are_not_html():
  {==}

def Law.html_with_attributes_and_chinese_text_is_recognized():
  {==}

def Law.wrong_typed_sent_at_or_subject_refuses_message():
  {==}

def Law.invalid_utf8_file_bytes_are_refused():
  {==}

def Law.oversized_file_bytes_are_refused():
  {==}

def Law.valid_utf8_chinese_file_bytes_decode():
  {==}

def Law.tilde_fence_hides_inner_heading():
  {==}

def Law.longer_backtick_fence_not_closed_by_three():
  {==}

def Law.four_space_backticks_do_not_hide_heading():
  {==}

def Law.indented_atx_and_setext_headings_end_section():
  {==}

def Law.html_comment_and_todo_do_not_cut_section():
  {==}

def Law.html_pre_div_and_cdata_hide_inner_headings():
  {==}

def Law.bom_does_not_hide_first_heading():
  {==}

def Law.unicode_sep_splits_heading_and_vt_is_refused():
  {==}

def Law.chinese_markdown_section_is_extracted():
  {==}

def Law.malformed_mutant_entry_fails_decode():
  {==}

def Law.mixed_valid_and_malformed_mutants_fail_decode():
  {==}

def Law.empty_mutant_manifest_fails_decode():
  {==}

def Law.valid_mutant_manifest_decodes():
  {==}

def Law.unsafe_temp_dir_is_refused():
  {==}

def Law.safe_temp_dir_is_accepted():
  {==}

def Law.unsafe_custom_temp_dir_is_refused():
  {==}

def Law.safe_custom_temp_dir_is_accepted():
  {==}
