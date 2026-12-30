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
  SizeLine{has_digit: Bool, size: U32, out: List<&2, U32>}
  SizeExt{size: U32, out: List<&2, U32>}
  SizeLF{size: U32, out: List<&2, U32>}
  Payload{left: Nat, out: List<&2, U32>}
  PayloadCR{out: List<&2, U32>}
  PayloadLF{out: List<&2, U32>}
  LastCR{out: List<&2, U32>}
  LastLF{out: List<&2, U32>}
  Finished{out: List<&2, U32>}
  Broken{}

def is_broken(c: Chunk) -> Bool:
  match c:
    case Broken{}:
      True{}
    case _:
      False{}

def in_range(+c: U32, low: U32, high: U32) -> Bool:
  Bool.and(U32.is_ge(c, low), U32.is_le(c, high))

def hex_value(+c: U32) -> Maybe<&2, U32>:
  Bool.pick(Maybe<&2, U32>, in_range(c, 48, 57), Some{U32.sub(c, 48)},
    Bool.pick(Maybe<&2, U32>, in_range(c, 97, 102), Some{U32.sub(c, 87)},
      Bool.pick(Maybe<&2, U32>, in_range(c, 65, 70), Some{U32.sub(c, 55)}, None{})))

def size_within(ok: Bool, next: U32, out: List<&2, U32>) -> Chunk:
  match ok:
    case True{}:
      SizeLine{True{}, next, out}
    case False{}:
      Broken{}

def add_hex(safe: Bool, size: U32, v: U32, out: List<&2, U32>) -> Chunk:
  match safe:
    case True{}:
      +next = (size * 16 + v : U32)
      size_within(U32.is_le(next, 104857600), next, out)
    case False{}:
      Broken{}

def size_step(hex: Maybe<&2, U32>, cr: Bool, semicolon: Bool, has_digit: Bool, +size: U32, out: List<&2, U32>) -> Chunk:
  match hex cr semicolon has_digit:
    case Some{v} _ _ _:
      add_hex(U32.is_le(size, 6553600), size, v, out)
    case None{} True{} _ True{}:
      SizeLF{size, out}
    case None{} False{} True{} True{}:
      SizeExt{size, out}
    case _ _ _ _:
      Broken{}

def ext_step(cr: Bool, lf: Bool, size: U32, out: List<&2, U32>) -> Chunk:
  match cr lf:
    case True{} _:
      SizeLF{size, out}
    case False{} True{}:
      Broken{}
    case False{} False{}:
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

def lf_step(lf: Bool, size: U32, out: List<&2, U32>) -> Chunk:
  match lf:
    case True{}:
      after_size(U32.to_nat(size), out)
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
      SizeLine{False{}, 0, out}
    case False{}:
      Broken{}

def chunk_step(c: Chunk, +b: U32) -> Chunk:
  match c:
    case SizeLine{has_digit, size, out}:
      size_step(hex_value(b), U32.is_eq(b, 13), U32.is_eq(b, 59), has_digit, size, out)
    case SizeExt{size, out}:
      ext_step(U32.is_eq(b, 13), U32.is_eq(b, 10), size, out)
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
  chunk_end(chunk_all(bytes, SizeLine{False{}, 0, Nil{}}))

# ---------------------------------------------------------------------------
# The reply: strict CRLF headers, first-colon split and OWS-only trimming
# ---------------------------------------------------------------------------
type LineSplit is Data:
  LsNormal{cur: String, lines: List<&2, String>}
  LsCR{cur: String, lines: List<&2, String>}
  LsBad{}

def ls_normal_step(cr: Bool, lf: Bool, c: U32, cur: String, lines: List<&2, String>) -> LineSplit:
  match cr lf:
    case True{} _:
      LsCR{cur, lines}
    case False{} True{}:
      LsBad{}
    case False{} False{}:
      LsNormal{SCon{Chr{c}, cur}, lines}

def ls_cr_step(lf: Bool, cur: String, lines: List<&2, String>) -> LineSplit:
  match lf:
    case True{}:
      LsNormal{"", String.reverse(cur) <> lines}
    case False{}:
      LsBad{}

def ls_step(st: LineSplit, +c: U32) -> LineSplit:
  match st:
    case LsNormal{cur, lines}:
      ls_normal_step(U32.is_eq(c, 13), U32.is_eq(c, 10), c, cur, lines)
    case LsCR{cur, lines}:
      ls_cr_step(U32.is_eq(c, 10), cur, lines)
    case LsBad{}:
      LsBad{}

def ls_run(text: String, st: LineSplit) -> LineSplit:
  match text:
    case SNil{}:
      st
    case SCon{Chr{c}, rest}:
      ls_run(rest, ls_step(st, c))

def ls_finish(st: LineSplit) -> Maybe<&2, List<&2, String>>:
  match st:
    case LsNormal{SNil{}, SNil{} <> rest}:
      Some{List.reverse(&2, String, rest)}
    case _:
      None{}

def split_crlf(head: String) -> Maybe<&2, List<&2, String>>:
  ls_finish(ls_run(head, LsNormal{"", Nil{}}))

def is_ows(+c: U32) -> Bool:
  Bool.or(U32.is_eq(c, 32), U32.is_eq(c, 9))

type OwsState is Data:
  OwsAt{skipping: Bool, acc: String}

def ows_step(skipping: Bool, ows: Bool, c: U32, acc: String) -> OwsState:
  match skipping ows:
    case True{} True{}:
      OwsAt{True{}, acc}
    case _ _:
      OwsAt{False{}, SCon{Chr{c}, acc}}

def ows_rev(s: String, st: OwsState) -> String:
  match s st:
    case SNil{} OwsAt{_, acc}:
      acc
    case SCon{Chr{+c}, rest} OwsAt{skipping, acc}:
      ows_rev(rest, ows_step(skipping, is_ows(c), c, acc))

def trim_ows(s: String) -> String:
  ows_rev(ows_rev(s, OwsAt{True{}, ""}), OwsAt{True{}, ""})

def all_ascii_digits(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{Chr{+c}, rest}:
      Bool.and(in_range(c, 48, 57), all_ascii_digits(rest))

def valid_header_name_chars(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{Chr{+c}, rest}:
      Bool.and(Bool.and(in_range(c, 33, 126), Bool.not(U32.is_eq(c, 58))), valid_header_name_chars(rest))

def valid_header_name(+s: String) -> Bool:
  Bool.and(Bool.not(String.is_empty(s)), valid_header_name_chars(s))

type HeaderPair is Data:
  HeaderPair{name: String, value: String}

def split_colon_go(s: String, acc: String) -> Maybe<&2, HeaderPair>:
  match s:
    case SNil{}:
      None{}
    case SCon{Chr{58}, rest}:
      Some{HeaderPair{String.reverse(acc), rest}}
    case SCon{Chr{c}, rest}:
      split_colon_go(rest, SCon{Chr{c}, acc})

def split_colon(line: String) -> Maybe<&2, HeaderPair>:
  split_colon_go(line, "")

def status_read(ok: Bool, code: String) -> Maybe<&2, Nat>:
  match ok:
    case True{}:
      Nat.read(code)
    case False{}:
      None{}

def status_of(parts: List<&2, String>) -> Maybe<&2, Nat>:
  match parts:
    case version <> +code <> _:
      status_read(Bool.and(String.starts_with(version, "HTTP/"), Bool.and(Nat.is_eq(String.length(code), 3n), all_ascii_digits(code))), code)
    case _:
      None{}

type CLState is Data:
  NoCL{}
  HasCL{n: Nat}
  BadCL{}

type HeadInfo is Data:
  HeadOk{code: Nat, is_chunked: Bool, cl: CLState}
  HeadBad{}

def parse_cl_step(ok: Bool, acc: U32, c: U32) -> Maybe<&2, U32>:
  match ok:
    case True{}:
      Some{(acc * 10 + (c - 48) : U32)}
    case False{}:
      None{}

def parse_cl_u32(s: String, cur: Maybe<&2, U32>) -> Maybe<&2, U32>:
  match s cur:
    case _ None{}:
      None{}
    case SNil{} Some{+acc}:
      Bool.pick(Maybe<&2, U32>, U32.is_le(acc, 104857600), Some{acc}, None{})
    case SCon{Chr{+c}, rest} Some{+acc}:
      parse_cl_u32(rest, parse_cl_step(Bool.and(in_range(c, 48, 57), U32.is_le(acc, 10485760)), acc, c))

def u32_to_maybe_nat(m: Maybe<&2, U32>) -> Maybe<&2, Nat>:
  match m:
    case Some{n}:
      Some{U32.to_nat(n)}
    case None{}:
      None{}

def parse_cl(+val: String) -> Maybe<&2, Nat>:
  Bool.pick(Maybe<&2, Nat>, Bool.not(String.is_empty(val)), u32_to_maybe_nat(parse_cl_u32(val, Some{0})), None{})

def merge_cl(prev: CLState, next: Maybe<&2, Nat>) -> CLState:
  match prev next:
    case NoCL{} Some{n}:
      HasCL{n}
    case HasCL{+m} Some{+n}:
      Bool.pick(CLState, Nat.is_eq(m, n), HasCL{m}, BadCL{})
    case _ _:
      BadCL{}

def apply_header(+code: Nat, +is_chunked: Bool, +cl: CLState, +name: String, +val: String) -> HeadInfo:
  +lower = String.to_lower(name)
  +trimmed = trim_ows(val)
  Bool.pick(HeadInfo, String.eq(lower, "transfer-encoding"),
    HeadOk{code, Bool.or(is_chunked, String.contains(String.to_lower(trimmed), "chunked")), cl},
    Bool.pick(HeadInfo, String.eq(lower, "content-length"),
      HeadOk{code, is_chunked, merge_cl(cl, parse_cl(trimmed))},
      HeadOk{code, is_chunked, cl}))

def header_step(info: HeadInfo, pair: Maybe<&2, HeaderPair>) -> HeadInfo:
  match info pair:
    case HeadOk{code, is_chunked, cl} Some{HeaderPair{+name, val}}:
      Bool.pick(HeadInfo, valid_header_name(name), apply_header(code, is_chunked, cl, name, val), HeadBad{})
    case _ _:
      HeadBad{}

def parse_headers(lines: List<&2, String>, info: HeadInfo) -> HeadInfo:
  match lines:
    case Nil{}:
      info
    case l <> rest:
      parse_headers(rest, header_step(info, split_colon(l)))

def headers_with_status(m: Maybe<&2, Nat>, rest: List<&2, String>) -> HeadInfo:
  match m:
    case Some{code}:
      parse_headers(rest, HeadOk{code, False{}, NoCL{}})
    case None{}:
      HeadBad{}

def parse_status_and_headers(lines: List<&2, String>) -> HeadInfo:
  match lines:
    case first <> rest:
      headers_with_status(status_of(String.split(first, ' ')), rest)
    case Nil{}:
      HeadBad{}

def head_from_lines(m: Maybe<&2, List<&2, String>>) -> HeadInfo:
  match m:
    case Some{lines}:
      parse_status_and_headers(lines)
    case None{}:
      HeadBad{}

def parse_head(h: String) -> HeadInfo:
  head_from_lines(split_crlf(h))

def keep_bytes(ok: Bool, want: Nat, bytes: List<&2, U32>) -> Maybe<&2, List<&2, U32>>:
  match ok:
    case True{}:
      Some{List.take(&2, U32, bytes, want)}
    case False{}:
      None{}

# Fewer bytes than announced is a broken reply.
def exactly(+want: Nat, +bytes: List<&2, U32>) -> Maybe<&2, List<&2, U32>>:
  keep_bytes(Nat.is_le(want, List.length(&2, U32, bytes)), want, bytes)

def body_bytes(is_chunked: Bool, cl: CLState, rest: List<&2, U32>) -> Maybe<&2, List<&2, U32>>:
  match is_chunked cl:
    case _ BadCL{}:
      None{}
    case True{} _:
      dechunk(rest)
    case False{} HasCL{n}:
      exactly(n, rest)
    case False{} NoCL{}:
      Some{rest}

def text_of(bytes: Maybe<&2, List<&2, U32>>) -> Maybe<&2, String>:
  match bytes:
    case Some{b}:
      U.text_of(b)
    case None{}:
      None{}

def with_status(code: Nat, body: Maybe<&2, String>) -> Maybe<&2, Response>:
  match body:
    case Some{b}:
      Some{Response{code, b}}
    case None{}:
      None{}

def from_info(info: HeadInfo, rest: List<&2, U32>) -> Maybe<&2, Response>:
  match info:
    case HeadOk{code, is_chunked, cl}:
      with_status(code, text_of(body_bytes(is_chunked, cl, rest)))
    case HeadBad{}:
      None{}

def from_head(head: Maybe<&2, String>, rest: List<&2, U32>) -> Maybe<&2, Response>:
  match head:
    case Some{h}:
      from_info(parse_head(h), rest)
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

def chunk_done(c: Chunk) -> Bool:
  match c:
    case Finished{_}:
      True{}
    case Broken{}:
      True{}
    case _:
      False{}

def complete_info(info: HeadInfo, rest: List<&2, U32>) -> Bool:
  match info:
    case HeadBad{}:
      True{}
    case HeadOk{_, _, BadCL{}}:
      True{}
    case HeadOk{_, True{}, _}:
      chunk_done(chunk_all(rest, SizeLine{False{}, 0, Nil{}}))
    case HeadOk{_, False{}, HasCL{n}}:
      Nat.is_le(n, List.length(&2, U32, rest))
    case HeadOk{_, False{}, NoCL{}}:
      False{}

def complete_head(head: Maybe<&2, String>, rest: List<&2, U32>) -> Bool:
  match head:
    case Some{h}:
      complete_info(parse_head(h), rest)
    case None{}:
      True{}

def complete_split(s: Split) -> Bool:
  match s:
    case InBody{h, r}:
      complete_head(U.text_of(List.reverse(&2, U32, h)), List.reverse(&2, U32, r))
    case InHead{_, _}:
      False{}

# True when a framed (Content-Length or chunked) reply is already complete, or
# malformed, so the socket does not have to wait for EOF.
def is_complete(bytes: List<&2, U32>) -> Bool:
  complete_split(split_all(bytes, InHead{0n, Nil{}}))
