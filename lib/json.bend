# JSON parser and writer, from BisonFold's skeleton/json.bend (CC0-1.0).
import Base

# JSON as one type. [a, b] is JList{JItem{a, JItem{b, JEnd{}}}}, and
# {"k": a} is JObject{JField{"k", a, JEnd{}}}. A number keeps its spelling.
type Json is Data:
  JNull{}
  JTruth{value: Bool}
  JNumber{text: String}
  JText{text: String}
  JList{items: Json}
  JObject{fields: Json}
  JItem{head: Json, tail: Json}
  JField{key: String, value: Json, more: Json}
  JEnd{}

# ---------------------------------------------------------------------------
# Reading: one step for each character, with the open lists and objects on a
# stack. What is inside them so far is kept with the last one first.
# ---------------------------------------------------------------------------
type Frame is Data:
  InList{before: Json}
  InObject{before: Json, key: String}

type Mode is Data:
  Want{}
  First{}
  WantKey{}
  FirstKey{}
  Colon{}
  After{}
  Chars{is_key: Bool, text: String}
  Escape{is_key: Bool, text: String}
  Hex{is_key: Bool, text: String, left: Nat, code: U32}
  Bare{text: String}
  Wrong{}

type Parse is Data:
  At{mode: Mode, stack: List<&2, Frame>, value: Json}

type Sort is Data:
  Space{}
  Quote{}
  Comma{}
  Colons{}
  OpenList{}
  CloseList{}
  OpenObject{}
  CloseObject{}
  Backslash{}
  Control{}
  Plain{}

def sort_mark(+c: U32) -> Sort:
  Bool.pick(Sort, U32.is_eq(c, 34), Quote{},
    Bool.pick(Sort, U32.is_eq(c, 44), Comma{},
      Bool.pick(Sort, U32.is_eq(c, 58), Colons{},
        Bool.pick(Sort, U32.is_eq(c, 91), OpenList{},
          Bool.pick(Sort, U32.is_eq(c, 92), Backslash{},
            Bool.pick(Sort, U32.is_eq(c, 93), CloseList{},
              Bool.pick(Sort, U32.is_eq(c, 123), OpenObject{},
                Bool.pick(Sort, U32.is_eq(c, 125), CloseObject{}, Plain{}))))))))

def sort_low(+c: U32) -> Sort:
  Bool.pick(Sort, Bool.or(U32.is_eq(c, 32), Bool.or(U32.is_eq(c, 10), Bool.or(U32.is_eq(c, 13), U32.is_eq(c, 9)))),
    Space{}, Control{})

def sort_if(low: Bool, +c: U32) -> Sort:
  match low:
    case True{}:
      sort_low(c)
    case False{}:
      sort_mark(c)

def sort(+c: U32) -> Sort:
  sort_if(U32.is_le(c, 32), c)

def wrong() -> Parse:
  At{Wrong{}, Nil{}, JNull{}}

def turn(xs: Json, done: Json) -> Json:
  match xs:
    case JItem{head, tail}:
      turn(tail, JItem{head, done})
    case JField{key, value, more}:
      turn(more, JField{key, value, done})
    case _:
      done

def begin(s: Sort, c: U32, stack: List<&2, Frame>, again: Mode) -> Parse:
  match s:
    case Space{}:
      At{again, stack, JNull{}}
    case Quote{}:
      At{Chars{False{}, ""}, stack, JNull{}}
    case OpenList{}:
      At{First{}, InList{JEnd{}} <> stack, JNull{}}
    case OpenObject{}:
      At{FirstKey{}, InObject{JEnd{}, ""} <> stack, JNull{}}
    case Plain{}:
      At{Bare{SCon{Chr{c}, ""}}, stack, JNull{}}
    case _:
      wrong()

def end_empty(stack: List<&2, Frame>, value: Json) -> Parse:
  match stack:
    case Nil{}:
      wrong()
    case _ <> rest:
      At{After{}, rest, value}

def first(+s: Sort, c: U32, stack: List<&2, Frame>) -> Parse:
  match s:
    case CloseList{}:
      end_empty(stack, JList{JEnd{}})
    case _:
      begin(s, c, stack, First{})

def key_or(s: Sort, stack: List<&2, Frame>, again: Mode, close: Parse) -> Parse:
  match s:
    case Space{}:
      At{again, stack, JNull{}}
    case Quote{}:
      At{Chars{True{}, ""}, stack, JNull{}}
    case CloseObject{}:
      close
    case _:
      wrong()

def colon(s: Sort, stack: List<&2, Frame>) -> Parse:
  match s:
    case Space{}:
      At{Colon{}, stack, JNull{}}
    case Colons{}:
      At{Want{}, stack, JNull{}}
    case _:
      wrong()

def after_in(frame: Frame, s: Sort, value: Json, rest: List<&2, Frame>) -> Parse:
  match frame s:
    case InList{before} Comma{}:
      At{Want{}, InList{JItem{value, before}} <> rest, JNull{}}
    case InList{before} CloseList{}:
      At{After{}, rest, JList{turn(JItem{value, before}, JEnd{})}}
    case InObject{before, key} Comma{}:
      At{WantKey{}, InObject{JField{key, value, before}, ""} <> rest, JNull{}}
    case InObject{before, key} CloseObject{}:
      At{After{}, rest, JObject{turn(JField{key, value, before}, JEnd{})}}
    case _ _:
      wrong()

def after_mark(stack: List<&2, Frame>, s: Sort, value: Json) -> Parse:
  match stack:
    case Nil{}:
      wrong()
    case frame <> rest:
      after_in(frame, s, value, rest)

def after(+s: Sort, stack: List<&2, Frame>, value: Json) -> Parse:
  match s:
    case Space{}:
      At{After{}, stack, value}
    case _:
      after_mark(stack, s, value)

# Two \u escapes can stand for one character. A half without the other is U+FFFD.
def is_high(+c: U32) -> Bool:
  Bool.and(U32.is_ge(c, 55296), U32.is_lt(c, 56320))

def is_low(+c: U32) -> Bool:
  Bool.and(U32.is_ge(c, 56320), U32.is_lt(c, 57344))

def whole(+c: U32) -> Char:
  Chr{Bool.pick(U32, Bool.or(is_high(c), is_low(c)), 65533, c)}

def safe_char(+c: U32) -> Char:
  Chr{Bool.pick(U32, is_low(c), 65533, c)}

def pair_or(pair: Bool, +low: U32, +high: U32, text: String) -> String:
  match pair:
    case True{}:
      SCon{Chr{(65536 + (high - 55296) * 1024 + (low - 56320) : U32)}, text}
    case False{}:
      SCon{safe_char(low), SCon{whole(high), text}}

def push_on(high: Bool, +c: U32, +last: U32, rest: String) -> String:
  match high:
    case True{}:
      pair_or(is_low(c), c, last, rest)
    case False{}:
      SCon{safe_char(c), SCon{Chr{last}, rest}}

# Put a character on text that has the last one first. A high half waits there for its low half.
def push(text: String, +c: U32) -> String:
  match text:
    case SNil{}:
      SCon{safe_char(c), ""}
    case SCon{Chr{+last}, rest}:
      push_on(is_high(last), c, last, rest)

def finish(text: String) -> String:
  match text:
    case SNil{}:
      ""
    case SCon{Chr{+last}, rest}:
      String.reverse(SCon{whole(last), rest})

def has_key(fields: Json, +key: String) -> Bool:
  match fields:
    case JField{k, _, more}:
      Bool.or(String.eq(k, key), has_key(more, key))
    case _:
      False{}

def name_frame(stack: List<&2, Frame>, +text: String) -> Parse:
  match stack:
    case InObject{+before, _} <> rest:
      Bool.pick(Parse, has_key(before, text), wrong(), At{Colon{}, InObject{before, text} <> rest, JNull{}})
    case _:
      wrong()

def end_text(is_key: Bool, text: String, stack: List<&2, Frame>) -> Parse:
  match is_key:
    case True{}:
      name_frame(stack, finish(text))
    case False{}:
      At{After{}, stack, JText{finish(text)}}

def chars(s: Sort, c: U32, +is_key: Bool, text: String, stack: List<&2, Frame>) -> Parse:
  match s:
    case Quote{}:
      end_text(is_key, text, stack)
    case Backslash{}:
      At{Escape{is_key, text}, stack, JNull{}}
    case Control{}:
      wrong()
    case Space{}:
      Bool.pick(Parse, U32.is_eq(c, 32), At{Chars{is_key, push(text, 32)}, stack, JNull{}}, wrong())
    case _:
      At{Chars{is_key, push(text, c)}, stack, JNull{}}

# What follows a backslash: the character that it stands for, 0 for \u, 1 if it means nothing.
def escaped(+c: U32) -> U32:
  Bool.pick(U32, U32.is_eq(c, 110), 10,
    Bool.pick(U32, U32.is_eq(c, 116), 9,
      Bool.pick(U32, U32.is_eq(c, 114), 13,
        Bool.pick(U32, U32.is_eq(c, 98), 8,
          Bool.pick(U32, U32.is_eq(c, 102), 12,
            Bool.pick(U32, U32.is_eq(c, 117), 0,
              Bool.pick(U32, Bool.or(U32.is_eq(c, 34), Bool.or(U32.is_eq(c, 92), U32.is_eq(c, 47))), c, 1)))))))

def escape(+to: U32, +is_key: Bool, +text: String, stack: List<&2, Frame>) -> Parse:
  At{Bool.pick(Mode, U32.is_eq(to, 1), Wrong{},
    Bool.pick(Mode, U32.is_eq(to, 0), Hex{is_key, text, 4n, 0}, Chars{is_key, push(text, to)})), stack, JNull{}}

# The value of a hexadecimal digit, or 16.
def digit(+c: U32) -> U32:
  Bool.pick(U32, Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)), (c - 48 : U32),
    Bool.pick(U32, Bool.and(U32.is_ge(c, 97), U32.is_le(c, 102)), (c - 87 : U32),
      Bool.pick(U32, Bool.and(U32.is_ge(c, 65), U32.is_le(c, 70)), (c - 55 : U32), 16)))

def hex_on(left: Nat, code: U32, is_key: Bool, text: String, stack: List<&2, Frame>) -> Parse:
  match left:
    case 0n:
      At{Chars{is_key, push(text, code)}, stack, JNull{}}
    case 1n+more:
      At{Hex{is_key, text, 1n+more, code}, stack, JNull{}}

def hex(ok: Bool, value: U32, left: Nat, code: U32, is_key: Bool, text: String, stack: List<&2, Frame>) -> Parse:
  match ok:
    case True{}:
      hex_on(Nat.sub(left, 1n), (code * 16 + value : U32), is_key, text, stack)
    case False{}:
      wrong()

# Numbers: -? (0 | [1-9][0-9]*) (. [0-9]+)? ([eE] [+-]? [0-9]+)?
type Num is Data:
  NStart{}
  NMinus{}
  NZero{}
  NWhole{}
  NDot{}
  NPart{}
  NExp{}
  NSign{}
  NPower{}
  NoNum{}

def num_digit(at: Num, zero: Bool) -> Num:
  match at:
    case NStart{}:
      Bool.pick(Num, zero, NZero{}, NWhole{})
    case NMinus{}:
      Bool.pick(Num, zero, NZero{}, NWhole{})
    case NWhole{}:
      NWhole{}
    case NDot{}:
      NPart{}
    case NPart{}:
      NPart{}
    case NExp{}:
      NPower{}
    case NSign{}:
      NPower{}
    case NPower{}:
      NPower{}
    case _:
      NoNum{}

def num_dot(at: Num) -> Num:
  match at:
    case NZero{}:
      NDot{}
    case NWhole{}:
      NDot{}
    case _:
      NoNum{}

def num_exp(at: Num) -> Num:
  match at:
    case NZero{}:
      NExp{}
    case NWhole{}:
      NExp{}
    case NPart{}:
      NExp{}
    case _:
      NoNum{}

def num_sign(at: Num, minus: Bool) -> Num:
  match at:
    case NStart{}:
      Bool.pick(Num, minus, NMinus{}, NoNum{})
    case NExp{}:
      NSign{}
    case _:
      NoNum{}

def num_step(+at: Num, +c: U32) -> Num:
  Bool.pick(Num, Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)), num_digit(at, U32.is_eq(c, 48)),
    Bool.pick(Num, U32.is_eq(c, 46), num_dot(at),
      Bool.pick(Num, Bool.or(U32.is_eq(c, 101), U32.is_eq(c, 69)), num_exp(at),
        Bool.pick(Num, Bool.or(U32.is_eq(c, 43), U32.is_eq(c, 45)), num_sign(at, U32.is_eq(c, 45)), NoNum{}))))

def num_end(at: Num) -> Bool:
  match at:
    case NZero{}:
      True{}
    case NWhole{}:
      True{}
    case NPart{}:
      True{}
    case NPower{}:
      True{}
    case _:
      False{}

def is_number(text: String, at: Num) -> Bool:
  match text:
    case SNil{}:
      num_end(at)
    case SCon{Chr{c}, rest}:
      is_number(rest, num_step(at, c))

def bare(+text: String) -> Maybe<&2, Json>:
  Bool.pick(Maybe<&2, Json>, String.eq(text, "null"), Some{JNull{}},
    Bool.pick(Maybe<&2, Json>, String.eq(text, "true"), Some{JTruth{True{}}},
      Bool.pick(Maybe<&2, Json>, String.eq(text, "false"), Some{JTruth{False{}}},
        Bool.pick(Maybe<&2, Json>, is_number(text, NStart{}), Some{JNumber{text}}, None{}))))

def bare_end(value: Maybe<&2, Json>, s: Sort, stack: List<&2, Frame>) -> Parse:
  match value:
    case None{}:
      wrong()
    case Some{v}:
      after(s, stack, v)

def bare_on(+s: Sort, c: U32, text: String, stack: List<&2, Frame>) -> Parse:
  match s:
    case Plain{}:
      At{Bare{SCon{Chr{c}, text}}, stack, JNull{}}
    case _:
      bare_end(bare(String.reverse(text)), s, stack)

def go(mode: Mode, s: Sort, +c: U32, +stack: List<&2, Frame>, value: Json) -> Parse:
  match mode:
    case Want{}:
      begin(s, c, stack, Want{})
    case First{}:
      first(s, c, stack)
    case WantKey{}:
      key_or(s, stack, WantKey{}, wrong())
    case FirstKey{}:
      key_or(s, stack, FirstKey{}, end_empty(stack, JObject{JEnd{}}))
    case Colon{}:
      colon(s, stack)
    case After{}:
      after(s, stack, value)
    case Chars{is_key, text}:
      chars(s, c, is_key, text, stack)
    case Escape{is_key, text}:
      escape(escaped(c), is_key, text, stack)
    case Hex{is_key, text, left, code}:
      hex(U32.is_lt(digit(c), 16), digit(c), left, code, is_key, text, stack)
    case Bare{text}:
      bare_on(s, c, text, stack)
    case Wrong{}:
      wrong()

def step(p: Parse, +c: U32) -> Parse:
  match p:
    case At{mode, stack, value}:
      go(mode, sort(c), c, stack, value)

def run(text: String, p: Parse) -> Parse:
  match text:
    case SNil{}:
      p
    case SCon{Chr{c}, rest}:
      run(rest, step(p, c))

def result(p: Parse) -> Maybe<&2, Json>:
  match p:
    case At{After{}, Nil{}, value}:
      Some{value}
    case _:
      None{}

# The space ends a number at the end of the text.
def parse(text: String) -> Maybe<&2, Json>:
  result(step(run(text, At{Want{}, Nil{}, JNull{}}), 32))

# ---------------------------------------------------------------------------
# Writing: each function puts its text in front of `rest`.
# ---------------------------------------------------------------------------
def hex_digit(+x: U32) -> Char:
  Chr{Bool.pick(U32, U32.is_lt(x, 10), (x + 48 : U32), (x + 87 : U32))}

def quote_low(+c: U32, +rest: String) -> String:
  Bool.pick(String, U32.is_eq(c, 10), "\\n" ++ rest,
    Bool.pick(String, U32.is_eq(c, 9), "\\t" ++ rest,
      Bool.pick(String, U32.is_eq(c, 13), "\\r" ++ rest,
        Bool.pick(String, U32.is_eq(c, 8), "\\b" ++ rest,
          Bool.pick(String, U32.is_eq(c, 12), "\\f" ++ rest,
            "\\u00" ++ SCon{hex_digit((c / 16 : U32)), SCon{hex_digit((c % 16 : U32)), rest}})))))

def quote_mark(mark: Bool, c: U32, rest: String) -> String:
  match mark:
    case True{}:
      SCon{Chr{92}, SCon{Chr{c}, rest}}
    case False{}:
      SCon{Chr{c}, rest}

def quote_one(low: Bool, +c: U32, rest: String) -> String:
  match low:
    case True{}:
      quote_low(c, rest)
    case False{}:
      quote_mark(Bool.or(U32.is_eq(c, 34), U32.is_eq(c, 92)), c, rest)

def quote_all(text: String, rest: String) -> String:
  match text:
    case SNil{}:
      SCon{Chr{34}, rest}
    case SCon{Chr{+c}, more}:
      quote_one(U32.is_lt(c, 32), c, quote_all(more, rest))

def quote(text: String, rest: String) -> String:
  SCon{Chr{34}, quote_all(text, rest)}

def truth(value: Bool, rest: String) -> String:
  match value:
    case True{}:
      "true" ++ rest
    case False{}:
      "false" ++ rest

def line(+pad: Nat, rest: String) -> String:
  SCon{Chr{10}, String.repeat(" ", pad) ++ rest}

# As Python writes it with indent=2 and ensure_ascii=False.
def pretty(x: Json, +pad: Nat, rest: String) -> String:
  match x:
    case JNull{}:
      "null" ++ rest
    case JTruth{value}:
      truth(value, rest)
    case JNumber{text}:
      text ++ rest
    case JText{text}:
      quote(text, rest)
    case JList{JEnd{}}:
      "[]" ++ rest
    case JList{items}:
      "[" ++ line(Nat.add(pad, 2n), pretty(items, Nat.add(pad, 2n), line(pad, "]" ++ rest)))
    case JObject{JEnd{}}:
      "{}" ++ rest
    case JObject{fields}:
      "{" ++ line(Nat.add(pad, 2n), pretty(fields, Nat.add(pad, 2n), line(pad, "}" ++ rest)))
    case JItem{head, JEnd{}}:
      pretty(head, pad, rest)
    case JItem{head, tail}:
      pretty(head, pad, "," ++ line(pad, pretty(tail, pad, rest)))
    case JField{key, value, JEnd{}}:
      quote(key, ": " ++ pretty(value, pad, rest))
    case JField{key, value, more}:
      quote(key, ": " ++ pretty(value, pad, "," ++ line(pad, pretty(more, pad, rest))))
    case JEnd{}:
      rest

def write(x: Json, rest: String) -> String:
  match x:
    case JNull{}:
      "null" ++ rest
    case JTruth{value}:
      truth(value, rest)
    case JNumber{text}:
      text ++ rest
    case JText{text}:
      quote(text, rest)
    case JList{items}:
      "[" ++ write(items, "]" ++ rest)
    case JObject{fields}:
      "{" ++ write(fields, "}" ++ rest)
    case JItem{head, JEnd{}}:
      write(head, rest)
    case JItem{head, tail}:
      write(head, "," ++ write(tail, rest))
    case JField{key, value, JEnd{}}:
      quote(key, ":" ++ write(value, rest))
    case JField{key, value, more}:
      quote(key, ":" ++ write(value, "," ++ write(more, rest)))
    case JEnd{}:
      rest
