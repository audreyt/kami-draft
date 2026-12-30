# What a model server answered, and whether the text may be used.

import Base
import ../lib/json.bend as J
import ./jget.bend as G
import ./lines.bend as N

type Chat is Data:
  Chat{content: String, served: String, input_tokens: Nat, output_tokens: Nat, finish: String}

def text_or_empty(m: Maybe<&2, String>) -> String:
  Maybe.default(&2, String, m, "")

def nat_or_zero(m: Maybe<&2, Nat>) -> Nat:
  Maybe.default(&2, Nat, m, 0n)

def first_of(m: Maybe<&2, List<&2, J.Json>>) -> Maybe<&2, J.Json>:
  match m:
    case Some{v <> _}:
      Some{v}
    case _:
      None{}

def or_else(-A: Data, first: Maybe<&2, A>, second: Maybe<&2, A>) -> Maybe<&2, A>:
  match first:
    case Some{x}:
      Some{x}
    case None{}:
      second

def digits_only(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{c, rest}:
      Bool.and(Char.is_digit(c), digits_only(rest))

def keep_nat(ok: Bool, n: Maybe<&2, Nat>) -> Maybe<&2, Nat>:
  match ok:
    case True{}:
      n
    case False{}:
      None{}

def read_digits(+s: String) -> Maybe<&2, Nat>:
  keep_nat(Bool.and(Bool.not(String.is_empty(s)), digits_only(s)), Nat.read(s))

type Shift is Data:
  Up{by: Nat}
  Down{by: Nat}

# An exponent is bounded, so a hostile number cannot grow the text.
def shift_within(ok: Bool, down: Bool, n: Nat) -> Maybe<&2, Shift>:
  match ok down:
    case False{} _:
      None{}
    case True{} True{}:
      Some{Down{n}}
    case True{} False{}:
      Some{Up{n}}

def shift_read(m: Maybe<&2, Nat>, down: Bool) -> Maybe<&2, Shift>:
  match m:
    case Some{+n}:
      shift_within(Nat.is_le(n, 400n), down, n)
    case None{}:
      None{}

def shift_signed(minus: Bool, plus: Bool, e: String) -> Maybe<&2, Shift>:
  match minus plus:
    case True{} _:
      shift_read(read_digits(String.drop(e, 1n)), True{})
    case False{} True{}:
      shift_read(read_digits(String.drop(e, 1n)), False{})
    case False{} False{}:
      shift_read(read_digits(e), False{})

def shift_of(+e: String) -> Maybe<&2, Shift>:
  shift_signed(String.starts_with(e, "-"), String.starts_with(e, "+"), e)

def zeros(n: Nat) -> String:
  match n:
    case 0n:
      ""
    case 1n+more:
      "0" ++ zeros(more)

def all_zeros(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{c, rest}:
      Bool.and(Char.is_eq(c, '0'), all_zeros(rest))

def digits_in(+s: String) -> Bool:
  Bool.and(Bool.not(String.is_empty(s)), digits_only(s))

def int_from_parts(+whole: String, fraction: String) -> Maybe<&2, Nat>:
  Bool.pick(Maybe<&2, Nat>, all_zeros(fraction), read_digits(whole), None{})

def int_pointed(ok: Bool, +digits: String, +point: Nat) -> Maybe<&2, Nat>:
  match ok:
    case False{}:
      None{}
    case True{}:
      +padded = digits ++ zeros(point)
      int_from_parts(String.take(padded, point), String.drop(padded, point))

def int_shifted(+whole: String, +fraction: String, ok: Bool, shift: Maybe<&2, Shift>) -> Maybe<&2, Nat>:
  match shift:
    case None{}:
      None{}
    case Some{Up{+n}}:
      int_pointed(Bool.and(ok, Nat.is_le(n, 12n)), whole ++ fraction, Nat.add(String.length(whole), n))
    case Some{Down{n}}:
      int_pointed(ok, zeros(n) ++ whole ++ fraction, String.length(whole))

def int_decimal(pieces: List<&2, String>, shift: Maybe<&2, Shift>) -> Maybe<&2, Nat>:
  match pieces:
    case +whole <> Nil{}:
      int_shifted(whole, "", digits_in(whole), shift)
    case +whole <> +fraction <> Nil{}:
      int_shifted(whole, fraction, Bool.and(digits_in(whole), digits_in(fraction)), shift)
    case _:
      None{}

def int_parts(pieces: List<&2, String>) -> Maybe<&2, Nat>:
  match pieces:
    case number <> Nil{}:
      int_decimal(String.split(number, '.'), Some{Up{0n}})
    case number <> exponent <> Nil{}:
      int_decimal(String.split(number, '.'), shift_of(exponent))
    case _:
      None{}

# Exact non-negative integral JSON numbers: 11, 11.0, 1.1e1 -> Some{11n}; 11.5 -> None.
def whole_number(number: String) -> Maybe<&2, Nat>:
  int_parts(String.split(String.to_lower(number), 'e'))

def usage_nat(m: Maybe<&2, J.Json>) -> Maybe<&2, Nat>:
  match m:
    case Some{J.JNumber{t}}:
      whole_number(t)
    case _:
      None{}

def chat_from(content: Maybe<&2, String>, +x: J.Json) -> Maybe<&2, Chat>:
  match content:
    case None{}:
      None{}
    case Some{c}:
      +u = G.get(x, "usage")
      Some{Chat{c, text_or_empty(G.text(G.get(x, "model"))),
        nat_or_zero(or_else(Nat, usage_nat(G.at(u, "prompt_tokens")), usage_nat(G.at(u, "input_tokens")))),
        nat_or_zero(or_else(Nat, usage_nat(G.at(u, "completion_tokens")), usage_nat(G.at(u, "output_tokens")))),
        text_or_empty(G.text(G.at(first_of(G.list(G.get(x, "choices"))), "finish_reason")))}}

# The first choice's final text. Reasoning ("reasoning_content") is never read.
def chat(+x: J.Json) -> Maybe<&2, Chat>:
  chat_from(G.text(G.at(G.at(first_of(G.list(G.get(x, "choices"))), "message"), "content")), x)

def chat_parsed(m: Maybe<&2, J.Json>) -> Maybe<&2, Chat>:
  match m:
    case Some{x}:
      chat(x)
    case None{}:
      None{}

def chat_of(body: String) -> Maybe<&2, Chat>:
  chat_parsed(J.parse(body))

# ---------------------------------------------------------------------------
# Probabilities from 0 to 1, in millionths rounded down: "0.873" is 873000,
# "1.2e-05" is 12. Anything else, and anything above 1, is refused.
# ---------------------------------------------------------------------------
# "0…01": the whole part of exactly one.
def is_one(s: String) -> Bool:
  match s:
    case SNil{}:
      False{}
    case SCon{+c, +rest}:
      Bool.or(Bool.and(Char.is_eq(c, '1'), String.is_empty(rest)), Bool.and(Char.is_eq(c, '0'), is_one(rest)))

def one_or_less(zero: Bool, one: Bool, fraction: String) -> Maybe<&2, Nat>:
  match zero one:
    case True{} _:
      read_digits(String.take(fraction ++ "000000", 6n))
    case False{} True{}:
      Bool.pick(Maybe<&2, Nat>, all_zeros(fraction), Some{1000000n}, None{})
    case False{} False{}:
      None{}

# `point` digits of `digits` stand before the decimal point.
def valued(digits: String, +point: Nat) -> Maybe<&2, Nat>:
  +padded = digits ++ zeros(point)
  +whole = String.take(padded, point)
  one_or_less(all_zeros(whole), is_one(whole), String.drop(padded, point))

def pointed(ok: Bool, digits: String, point: Nat) -> Maybe<&2, Nat>:
  match ok:
    case True{}:
      valued(digits, point)
    case False{}:
      None{}

def shifted(+whole: String, +fraction: String, ok: Bool, shift: Maybe<&2, Shift>) -> Maybe<&2, Nat>:
  match shift:
    case None{}:
      None{}
    case Some{Up{n}}:
      pointed(ok, whole ++ fraction, Nat.add(String.length(whole), n))
    case Some{Down{n}}:
      pointed(ok, zeros(n) ++ whole ++ fraction, String.length(whole))

def mantissa(pieces: List<&2, String>, shift: Maybe<&2, Shift>) -> Maybe<&2, Nat>:
  match pieces:
    case +whole <> Nil{}:
      shifted(whole, "", digits_in(whole), shift)
    case +whole <> +fraction <> Nil{}:
      shifted(whole, fraction, Bool.and(digits_in(whole), digits_in(fraction)), shift)
    case _:
      None{}

def number_parts(pieces: List<&2, String>) -> Maybe<&2, Nat>:
  match pieces:
    case number <> Nil{}:
      mantissa(String.split(number, '.'), Some{Up{0n}})
    case number <> exponent <> Nil{}:
      mantissa(String.split(number, '.'), shift_of(exponent))
    case _:
      None{}

def millionths(number: String) -> Maybe<&2, Nat>:
  number_parts(String.split(String.to_lower(number), 'e'))

def number_of(m: Maybe<&2, J.Json>) -> Maybe<&2, Nat>:
  match m:
    case Some{J.JNumber{t}}:
      millionths(t)
    case _:
      None{}

def add_answer(a: Maybe<&2, Nat>, rest: Maybe<&2, List<&2, Nat>>) -> Maybe<&2, List<&2, Nat>>:
  match a rest:
    case Some{x} Some{xs}:
      Some{x <> xs}
    case _ _:
      None{}

# Answers "q0" .. "q(n-1)" of a System One reply, in order.
def answers_from(+answers: Maybe<&2, J.Json>, count: Nat, +i: Nat) -> Maybe<&2, List<&2, Nat>>:
  match count:
    case 0n:
      Some{Nil{}}
    case 1n+more:
      add_answer(number_of(G.at(G.at(answers, "q" ++ Nat.show(i)), "noul")), answers_from(answers, more, 1n+i))

def served(x: J.Json) -> String:
  text_or_empty(G.text(G.get(x, "model")))

def from_model(ok: Bool, x: J.Json, count: Nat) -> Maybe<&2, List<&2, Nat>>:
  match ok:
    case True{}:
      answers_from(G.get(x, "answers"), count, 0n)
    case False{}:
      None{}

# The probabilities of a System One reply, only from the model that was asked.
def judged(+x: J.Json, count: Nat, api: String) -> Maybe<&2, List<&2, Nat>>:
  from_model(String.eq(served(x), api), x, count)

# ---------------------------------------------------------------------------
# A model text that may go into the letter or the disclosure.
# ---------------------------------------------------------------------------
def has_reasoning_tag(+lower: String) -> Bool:
  Bool.or(String.contains(lower, "<think"),
    Bool.or(String.contains(lower, "</think"),
      Bool.or(String.contains(lower, "<reasoning"),
        Bool.or(String.contains(lower, "</reasoning"), String.contains(lower, "<redacted_thinking")))))

def acceptable(+content: String) -> Bool:
  +trimmed = String.trim(content)
  +lower = String.to_lower(content)
  Bool.and(N.has_visible(content),
    Bool.and(Bool.not(has_reasoning_tag(lower)),
      Bool.and(Bool.not(String.contains(content, "```")), Nat.is_le(String.length(trimmed), 4000n))))

# Only an answer the model finished by itself; a cut-off one is refused.
def complete(finish: String) -> Bool:
  String.eq(finish, "stop")

# A finished, acceptable text; a list answer must also hold at least one item.
def fits(list: Bool, +content: String, finish: String) -> Bool:
  Bool.and(complete(finish), Bool.and(acceptable(content), Bool.or(Bool.not(list), Bool.not(List.is_empty(&2, String, N.items(content))))))

# And only from the model that was asked.
def usable(list: Bool, content: String, finish: String, api: String, served_by: String) -> Bool:
  Bool.and(String.eq(served_by, api), fits(list, content, finish))

def input_tokens(+x: J.Json) -> Nat:
  +u = G.get(x, "usage")
  nat_or_zero(or_else(Nat, usage_nat(G.at(u, "input_tokens")), usage_nat(G.at(u, "prompt_tokens"))))

def output_tokens(+x: J.Json) -> Nat:
  +u = G.get(x, "usage")
  nat_or_zero(or_else(Nat, usage_nat(G.at(u, "output_tokens")), usage_nat(G.at(u, "completion_tokens"))))

def any_model_id(items: List<&2, J.Json>, +api: String) -> Bool:
  match items:
    case Nil{}:
      False{}
    case item <> rest:
      Bool.or(String.eq(text_or_empty(G.text(G.get(item, "id"))), api), any_model_id(rest, api))

def models_list_has(m: Maybe<&2, List<&2, J.Json>>, api: String) -> Bool:
  match m:
    case Some{items}:
      any_model_id(items, api)
    case None{}:
      False{}

def models_json_has(m: Maybe<&2, J.Json>, api: String) -> Bool:
  match m:
    case Some{x}:
      models_list_has(G.list(G.get(x, "data")), api)
    case None{}:
      False{}

# True iff a /v1/models JSON response lists `api` as an exact `data[].id`.
def models_has(body: String, api: String) -> Bool:
  models_json_has(J.parse(body), api)
