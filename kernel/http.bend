# HTTP/1.1 towards a model server on loopback: one request, one reply, then
# close. Replies with Content-Length, chunked replies and replies that end at
# the close are read; anything else is no reply.

import Base
import ../lib/utf8.bend as U

type Response is Data:
  Response{status: Nat, body: String}

def head(method: String, port: Nat, path: String) -> String:
  method ++ " " ++ path ++ " HTTP/1.1\r\nHost: 127.0.0.1:" ++ Nat.show(port) ++ "\r\nConnection: close\r\n"

def get(port: Nat, path: String) -> String:
  head("GET", port, path) ++ "\r\n"

def post(port: Nat, path: String, +body: String) -> String:
  head("POST", port, path) ++ "Content-Type: application/json\r\nContent-Length: " ++ Nat.show(U.size(body, 0n)) ++ "\r\n\r\n" ++ body

# ---------------------------------------------------------------------------
# Head and body part at the first CR LF CR LF.
# ---------------------------------------------------------------------------
type Split is Data:
  InHead{seen: Nat, rev: List<&2, U32>}
  InBody{head_rev: List<&2, U32>, body_rev: List<&2, U32>}

def expected(seen: Nat) -> U32:
  match seen:
    case 0n:
      13
    case 1n:
      10
    case 2n:
      13
    case _:
      10

def head_hit(last: Bool, seen: Nat, rev: List<&2, U32>, b: U32) -> Split:
  match last:
    case True{}:
      InBody{b <> rev, Nil{}}
    case False{}:
      InHead{1n+seen, b <> rev}

def head_miss(cr: Bool, rev: List<&2, U32>, b: U32) -> Split:
  match cr:
    case True{}:
      InHead{1n, b <> rev}
    case False{}:
      InHead{0n, b <> rev}

def head_step(hit: Bool, +seen: Nat, rev: List<&2, U32>, +b: U32) -> Split:
  match hit:
    case True{}:
      head_hit(Nat.is_eq(seen, 3n), seen, rev, b)
    case False{}:
      head_miss(U32.is_eq(b, 13), rev, b)

def split_step(s: Split, +b: U32) -> Split:
  match s:
    case InHead{+seen, rev}:
      head_step(U32.is_eq(b, expected(seen)), seen, rev, b)
    case InBody{h, r}:
      InBody{h, b <> r}

def split_all(bytes: List<&2, U32>, s: Split) -> Split:
  match bytes:
    case Nil{}:
      s
    case b <> rest:
      split_all(rest, split_step(s, b))

# ---------------------------------------------------------------------------
# Chunked transfer
# ---------------------------------------------------------------------------
type Chunk is Data:
  SizeLine{size: Nat, out: List<&2, U32>}
  SizeExt{size: Nat, out: List<&2, U32>}
  SizeLF{size: Nat, out: List<&2, U32>}
  Payload{left: Nat, out: List<&2, U32>}
  PayloadCR{out: List<&2, U32>}
  PayloadLF{out: List<&2, U32>}
  LastCR{out: List<&2, U32>}
  LastLF{out: List<&2, U32>}
  Finished{out: List<&2, U32>}
  Broken{}

def in_range(+c: U32, low: U32, high: U32) -> Bool:
  Bool.and(U32.is_ge(c, low), U32.is_le(c, high))

def hex_value(+c: U32) -> Maybe<&2, Nat>:
  Bool.pick(Maybe<&2, Nat>, in_range(c, 48, 57), Some{U32.to_nat(U32.sub(c, 48))},
    Bool.pick(Maybe<&2, Nat>, in_range(c, 97, 102), Some{U32.to_nat(U32.sub(c, 87))},
      Bool.pick(Maybe<&2, Nat>, in_range(c, 65, 70), Some{U32.to_nat(U32.sub(c, 55))}, None{})))

def size_step(hex: Maybe<&2, Nat>, cr: Bool, semicolon: Bool, size: Nat, out: List<&2, U32>) -> Chunk:
  match hex cr semicolon:
    case Some{v} _ _:
      SizeLine{Nat.add(Nat.mul(size, 16n), v), out}
    case None{} True{} _:
      SizeLF{size, out}
    case None{} False{} True{}:
      SizeExt{size, out}
    case None{} False{} False{}:
      Broken{}

def ext_step(cr: Bool, size: Nat, out: List<&2, U32>) -> Chunk:
  match cr:
    case True{}:
      SizeLF{size, out}
    case False{}:
      SizeExt{size, out}

# After the last chunk comes one empty line; without it the reply is cut off.
def after_size(size: Nat, out: List<&2, U32>) -> Chunk:
  match size:
    case 0n:
      LastCR{out}
    case 1n+n:
      Payload{1n+n, out}

def last_cr(cr: Bool, out: List<&2, U32>) -> Chunk:
  match cr:
    case True{}:
      LastLF{out}
    case False{}:
      Broken{}

def last_lf(lf: Bool, out: List<&2, U32>) -> Chunk:
  match lf:
    case True{}:
      Finished{out}
    case False{}:
      Broken{}

def lf_step(lf: Bool, size: Nat, out: List<&2, U32>) -> Chunk:
  match lf:
    case True{}:
      after_size(size, out)
    case False{}:
      Broken{}

def payload_step(left: Nat, b: U32, out: List<&2, U32>) -> Chunk:
  match left:
    case 0n:
      Broken{}
    case 1n:
      PayloadCR{b <> out}
    case 1n+n:
      Payload{n, b <> out}

def cr_step(cr: Bool, out: List<&2, U32>) -> Chunk:
  match cr:
    case True{}:
      PayloadLF{out}
    case False{}:
      Broken{}

def next_size(lf: Bool, out: List<&2, U32>) -> Chunk:
  match lf:
    case True{}:
      SizeLine{0n, out}
    case False{}:
      Broken{}

def chunk_step(c: Chunk, +b: U32) -> Chunk:
  match c:
    case SizeLine{size, out}:
      size_step(hex_value(b), U32.is_eq(b, 13), U32.is_eq(b, 59), size, out)
    case SizeExt{size, out}:
      ext_step(U32.is_eq(b, 13), size, out)
    case SizeLF{size, out}:
      lf_step(U32.is_eq(b, 10), size, out)
    case Payload{left, out}:
      payload_step(left, b, out)
    case PayloadCR{out}:
      cr_step(U32.is_eq(b, 13), out)
    case PayloadLF{out}:
      next_size(U32.is_eq(b, 10), out)
    case LastCR{out}:
      last_cr(U32.is_eq(b, 13), out)
    case LastLF{out}:
      last_lf(U32.is_eq(b, 10), out)
    case Finished{out}:
      Finished{out}
    case Broken{}:
      Broken{}

def chunk_all(bytes: List<&2, U32>, c: Chunk) -> Chunk:
  match bytes:
    case Nil{}:
      c
    case b <> rest:
      chunk_all(rest, chunk_step(c, b))

def chunk_end(c: Chunk) -> Maybe<&2, List<&2, U32>>:
  match c:
    case Finished{out}:
      Some{List.reverse(&2, U32, out)}
    case _:
      None{}

def dechunk(bytes: List<&2, U32>) -> Maybe<&2, List<&2, U32>>:
  chunk_end(chunk_all(bytes, SizeLine{0n, Nil{}}))

# ---------------------------------------------------------------------------
# The reply
# ---------------------------------------------------------------------------
def trimmed(lines: List<&2, String>) -> List<&2, String>:
  match lines:
    case Nil{}:
      Nil{}
    case l <> rest:
      String.to_lower(String.trim(l)) <> trimmed(rest)

def status_of(parts: List<&2, String>) -> Maybe<&2, Nat>:
  match parts:
    case _ <> code <> _:
      Nat.read(code)
    case _:
      None{}

def status(lines: List<&2, String>) -> Maybe<&2, Nat>:
  match lines:
    case first <> _:
      status_of(String.split(first, ' '))
    case Nil{}:
      None{}

def chunked(lines: List<&2, String>) -> Bool:
  match lines:
    case Nil{}:
      False{}
    case +l <> rest:
      Bool.or(Bool.and(String.starts_with(l, "transfer-encoding:"), String.contains(l, "chunked")), chunked(rest))

def length_value(parts: List<&2, String>) -> Maybe<&2, Nat>:
  match parts:
    case _ <> value <> _:
      Nat.read(String.trim(value))
    case _:
      None{}

def pick_length(here: Bool, line: String, later: Maybe<&2, Nat>) -> Maybe<&2, Nat>:
  match here:
    case True{}:
      length_value(String.split(line, ':'))
    case False{}:
      later

def content_length(lines: List<&2, String>) -> Maybe<&2, Nat>:
  match lines:
    case Nil{}:
      None{}
    case +l <> rest:
      pick_length(String.starts_with(l, "content-length:"), l, content_length(rest))

def keep_bytes(ok: Bool, want: Nat, bytes: List<&2, U32>) -> Maybe<&2, List<&2, U32>>:
  match ok:
    case True{}:
      Some{List.take(&2, U32, bytes, want)}
    case False{}:
      None{}

# Fewer bytes than announced is a broken reply.
def exactly(+want: Nat, +bytes: List<&2, U32>) -> Maybe<&2, List<&2, U32>>:
  keep_bytes(Nat.is_le(want, List.length(&2, U32, bytes)), want, bytes)

def body_bytes(is_chunked: Bool, length: Maybe<&2, Nat>, rest: List<&2, U32>) -> Maybe<&2, List<&2, U32>>:
  match is_chunked length:
    case True{} _:
      dechunk(rest)
    case False{} Some{n}:
      exactly(n, rest)
    case False{} None{}:
      Some{rest}

def text_of(bytes: Maybe<&2, List<&2, U32>>) -> Maybe<&2, String>:
  match bytes:
    case Some{b}:
      U.text_of(b)
    case None{}:
      None{}

def with_status(code: Maybe<&2, Nat>, body: Maybe<&2, String>) -> Maybe<&2, Response>:
  match code body:
    case Some{c} Some{b}:
      Some{Response{c, b}}
    case _ _:
      None{}

def assemble(+lines: List<&2, String>, rest: List<&2, U32>) -> Maybe<&2, Response>:
  with_status(status(lines), text_of(body_bytes(chunked(lines), content_length(lines), rest)))

def from_head(head: Maybe<&2, String>, rest: List<&2, U32>) -> Maybe<&2, Response>:
  match head:
    case Some{h}:
      assemble(trimmed(String.split(h, '\n')), rest)
    case None{}:
      None{}

def from_split(s: Split) -> Maybe<&2, Response>:
  match s:
    case InBody{h, r}:
      from_head(U.text_of(List.reverse(&2, U32, h)), List.reverse(&2, U32, r))
    case InHead{_, _}:
      None{}

def response(bytes: List<&2, U32>) -> Maybe<&2, Response>:
  from_split(split_all(bytes, InHead{0n, Nil{}}))
