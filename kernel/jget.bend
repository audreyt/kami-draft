# Reading and building JSON values (lib/json.bend).

import Base
import ../lib/json.bend as J

type Entry is Data:
  Entry{key: String, value: J.Json}

def pick_field(same: Bool, value: J.Json, later: Maybe<&2, J.Json>) -> Maybe<&2, J.Json>:
  match same:
    case True{}:
      Some{value}
    case False{}:
      later

def lookup(fields: J.Json, +key: String) -> Maybe<&2, J.Json>:
  match fields:
    case J.JField{k, v, more}:
      pick_field(String.eq(k, key), v, lookup(more, key))
    case _:
      None{}

def get(x: J.Json, key: String) -> Maybe<&2, J.Json>:
  match x:
    case J.JObject{fields}:
      lookup(fields, key)
    case _:
      None{}

def at(m: Maybe<&2, J.Json>, key: String) -> Maybe<&2, J.Json>:
  match m:
    case Some{x}:
      get(x, key)
    case None{}:
      None{}

def member(list: List<&2, String>, +x: String) -> Bool:
  match list:
    case Nil{}:
      False{}
    case y <> rest:
      Bool.or(String.eq(y, x), member(rest, x))

def field_has(fields: J.Json, +key: String) -> Bool:
  match fields:
    case J.JField{k, _, more}:
      Bool.or(String.eq(k, key), field_has(more, key))
    case _:
      False{}

def no_duplicates(fields: J.Json) -> Bool:
  match fields:
    case J.JField{+k, _, +more}:
      Bool.and(Bool.not(field_has(more, k)), no_duplicates(more))
    case J.JEnd{}:
      True{}
    case _:
      False{}

def unique_object(x: J.Json) -> Bool:
  match x:
    case J.JObject{fields}:
      no_duplicates(fields)
    case _:
      False{}

def keys_in(fields: J.Json, +allowed: List<&2, String>) -> Bool:
  match fields:
    case J.JField{k, _, more}:
      Bool.and(member(allowed, k), keys_in(more, allowed))
    case J.JEnd{}:
      True{}
    case _:
      False{}

# An object with no duplicate keys and no key outside `allowed`.
def only(x: J.Json, allowed: List<&2, String>) -> Bool:
  match x:
    case J.JObject{+fields}:
      Bool.and(no_duplicates(fields), keys_in(fields, allowed))
    case _:
      False{}

def text(m: Maybe<&2, J.Json>) -> Maybe<&2, String>:
  match m:
    case Some{J.JText{t}}:
      Some{t}
    case _:
      None{}

def nat(m: Maybe<&2, J.Json>) -> Maybe<&2, Nat>:
  match m:
    case Some{J.JNumber{t}}:
      Nat.read(t)
    case _:
      None{}

def flag(m: Maybe<&2, J.Json>) -> Maybe<&2, Bool>:
  match m:
    case Some{J.JTruth{b}}:
      Some{b}
    case _:
      None{}

def elements(items: J.Json) -> List<&2, J.Json>:
  match items:
    case J.JItem{head, tail}:
      head <> elements(tail)
    case _:
      Nil{}

def list(m: Maybe<&2, J.Json>) -> Maybe<&2, List<&2, J.Json>>:
  match m:
    case Some{J.JList{items}}:
      Some{elements(items)}
    case _:
      None{}

# Optional fields: absent or null is the empty value, present must have its
# type. Anything else is None, so the reader refuses it instead of guessing.
def optional_text(m: Maybe<&2, J.Json>) -> Maybe<&2, String>:
  match m:
    case None{}:
      Some{""}
    case Some{J.JNull{}}:
      Some{""}
    case Some{J.JText{t}}:
      Some{t}
    case Some{_}:
      None{}

def optional_flag(m: Maybe<&2, J.Json>) -> Maybe<&2, Bool>:
  match m:
    case None{}:
      Some{False{}}
    case Some{J.JNull{}}:
      Some{False{}}
    case Some{J.JTruth{b}}:
      Some{b}
    case Some{_}:
      None{}

def one_text(m: Maybe<&2, J.Json>, rest: Maybe<&2, List<&2, String>>) -> Maybe<&2, List<&2, String>>:
  match m rest:
    case Some{J.JText{t}} Some{ts}:
      Some{t <> ts}
    case _ _:
      None{}

# A list of nothing but text.
def texts(values: List<&2, J.Json>) -> Maybe<&2, List<&2, String>>:
  match values:
    case Nil{}:
      Some{Nil{}}
    case v <> rest:
      one_text(Some{v}, texts(rest))

def texts_of(m: Maybe<&2, List<&2, J.Json>>) -> Maybe<&2, List<&2, String>>:
  match m:
    case Some{values}:
      texts(values)
    case None{}:
      None{}

def optional_texts(+m: Maybe<&2, J.Json>) -> Maybe<&2, List<&2, String>>:
  match m:
    case None{}:
      Some{Nil{}}
    case Some{J.JNull{}}:
      Some{Nil{}}
    case Some{_}:
      texts_of(list(m))

def nth(values: List<&2, J.Json>, n: Nat) -> Maybe<&2, J.Json>:
  List.get(&2, J.Json, values, n)

def fields(entries: List<&2, Entry>) -> J.Json:
  match entries:
    case Nil{}:
      J.JEnd{}
    case Entry{k, v} <> rest:
      J.JField{k, v, fields(rest)}

def object(entries: List<&2, Entry>) -> J.Json:
  J.JObject{fields(entries)}

def items(values: List<&2, J.Json>) -> J.Json:
  match values:
    case Nil{}:
      J.JEnd{}
    case v <> rest:
      J.JItem{v, items(rest)}

def array(values: List<&2, J.Json>) -> J.Json:
  J.JList{items(values)}

def str(s: String) -> J.Json:
  J.JText{s}

def num(n: Nat) -> J.Json:
  J.JNumber{Nat.show(n)}

def truth(b: Bool) -> J.Json:
  J.JTruth{b}
