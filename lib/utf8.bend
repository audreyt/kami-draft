# UTF-8 decoding and byte length, from BisonFold's skeleton/wire.bend (CC0-1.0).
import Base

# ---------------------------------------------------------------------------
# UTF-8. Bytes that are not UTF-8 give no text.
# ---------------------------------------------------------------------------
type Text is Data:
  Reading{more: Nat, code: U32, least: U32, text: String}
  NotText{}

def lead(+b: U32, +text: String) -> Text:
  Bool.pick(Text, U32.is_lt(b, 128), Reading{0n, 0, 0, SCon{Chr{b}, text}},
    Bool.pick(Text, U32.is_lt(b, 194), NotText{},
      Bool.pick(Text, U32.is_lt(b, 224), Reading{1n, (b - 192 : U32), 128, text},
        Bool.pick(Text, U32.is_lt(b, 240), Reading{2n, (b - 224 : U32), 2048, text},
          Bool.pick(Text, U32.is_lt(b, 245), Reading{3n, (b - 240 : U32), 65536, text}, NotText{})))))

def is_scalar(+c: U32, least: U32) -> Bool:
  Bool.and(U32.is_ge(c, least), Bool.and(U32.is_lt(c, 1114112), Bool.or(U32.is_lt(c, 55296), U32.is_ge(c, 57344))))

def last_byte(ok: Bool, c: U32, text: String) -> Text:
  match ok:
    case True{}:
      Reading{0n, 0, 0, SCon{Chr{c}, text}}
    case False{}:
      NotText{}

def follow(ok: Bool, more: Nat, +code: U32, least: U32, text: String) -> Text:
  match ok more:
    case True{} 0n:
      last_byte(is_scalar(code, least), code, text)
    case True{} 1n+left:
      Reading{1n+left, code, least, text}
    case False{} _:
      NotText{}

def byte(t: Text, +b: U32) -> Text:
  match t:
    case Reading{0n, _, _, text}:
      lead(b, text)
    case Reading{1n+more, code, least, text}:
      follow(Bool.and(U32.is_ge(b, 128), U32.is_lt(b, 192)), more, (code * 64 + (b - 128) : U32), least, text)
    case NotText{}:
      NotText{}

def read_text(bytes: List<&2, U32>, t: Text) -> Text:
  match bytes:
    case Nil{}:
      t
    case b <> rest:
      read_text(rest, byte(t, b))

def text_end(t: Text) -> Maybe<&2, String>:
  match t:
    case Reading{0n, _, _, text}:
      Some{String.reverse(text)}
    case _:
      None{}

def text_of(bytes: List<&2, U32>) -> Maybe<&2, String>:
  text_end(read_text(bytes, Reading{0n, 0, 0, ""}))

type FileText is Data:
  OkText{text: String}
  InvalidUtf8{}
  TooLarge{}

type DecodeState is Data:
  DecAt{left: U32, t: Text}
  DecTooLarge{}

def decode_end(t: Text) -> FileText:
  match t:
    case Reading{0n, _, _, text}:
      OkText{String.reverse(text)}
    case _:
      InvalidUtf8{}

def decode_finish(st: DecodeState) -> FileText:
  match st:
    case DecTooLarge{}:
      TooLarge{}
    case DecAt{_, t}:
      decode_end(t)

def decode_at_cap(at_cap: Bool, left: U32, t: Text, b: U32) -> DecodeState:
  match at_cap:
    case True{}:
      DecTooLarge{}
    case False{}:
      DecAt{U32.sub(left, 1), byte(t, b)}

def decode_step(st: DecodeState, b: U32) -> DecodeState:
  match st:
    case DecTooLarge{}:
      DecTooLarge{}
    case DecAt{+left, t}:
      decode_at_cap(U32.is_eq(left, 0), left, t, b)

def decode_run(bytes: List<&2, U32>, st: DecodeState) -> DecodeState:
  match bytes:
    case Nil{}:
      st
    case b <> rest:
      decode_run(rest, decode_step(st, b))

# Strict UTF-8 decode with an explicit byte cap; reading cap+1 bytes turns
# silent truncation into TooLarge{}.
def decode_file(bytes: List<&2, U32>, limit: U32) -> FileText:
  decode_finish(decode_run(bytes, DecAt{limit, Reading{0n, 0, 0, ""}}))

def width(+c: U32) -> Nat:
  Bool.pick(Nat, U32.is_lt(c, 128), 1n, Bool.pick(Nat, U32.is_lt(c, 2048), 2n, Bool.pick(Nat, U32.is_lt(c, 65536), 3n, 4n)))

def size(text: String, +n: Nat) -> Nat:
  match text:
    case SNil{}:
      n
    case SCon{Chr{c}, rest}:
      size(rest, Nat.add(width(c), n))
