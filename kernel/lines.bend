# Text shapes used by the document: the lines of a list answer, a quote block
# and a probability.

import Base
import ./labels.bend as L

def all_digits(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{c, rest}:
      Bool.and(Char.is_digit(c), all_digits(rest))

def numbered(+token: String) -> Bool:
  +size = String.length(token)
  +last = String.drop(token, Nat.sub(size, 1n))
  +digits = String.take(token, Nat.sub(size, 1n))
  Bool.and(Bool.or(String.eq(last, "."), String.eq(last, ")")), Bool.and(Bool.not(String.is_empty(digits)), all_digits(digits)))

def is_marker(+token: String) -> Bool:
  Bool.or(String.eq(token, "-"), Bool.or(String.eq(token, "*"), Bool.or(String.eq(token, "•"), numbered(token))))

def unmarked_parts(parts: List<&2, String>, whole: String) -> String:
  match parts:
    case Nil{}:
      whole
    case +first <> rest:
      Bool.pick(String, is_marker(first), String.trim(String.join(rest, " ")), whole)

# A list line without its "-", "*", "•", "1." or "2)" marker.
def unmarked(+line: String) -> String:
  unmarked_parts(String.split(line, ' '), line)

def keep(empty: Bool, line: String, rest: List<&2, String>) -> List<&2, String>:
  match empty:
    case True{}:
      rest
    case False{}:
      line <> rest

def cleaned(lines: List<&2, String>) -> List<&2, String>:
  match lines:
    case Nil{}:
      Nil{}
    case line <> rest:
      +item = unmarked(String.trim(line))
      keep(String.is_empty(item), item, cleaned(rest))

def items(text: String) -> List<&2, String>:
  cleaned(String.lines(text))

def prefixed(lines: List<&2, String>) -> List<&2, String>:
  match lines:
    case Nil{}:
      Nil{}
    case line <> rest:
      (L.text(L.QuoteMark{}) ++ line) <> prefixed(rest)

def is_line_break_code(+c: U32) -> Bool:
  Bool.or(U32.is_eq(c, 10),
    Bool.or(U32.is_eq(c, 11),
      Bool.or(U32.is_eq(c, 12),
        Bool.or(U32.is_eq(c, 13),
          Bool.or(U32.is_eq(c, 133),
            Bool.or(U32.is_eq(c, 8232), U32.is_eq(c, 8233)))))))

def is_control_code(+c: U32) -> Bool:
  Bool.or(U32.is_lt(c, 32),
    Bool.or(U32.is_eq(c, 127),
      Bool.or(U32.is_eq(c, 133),
        Bool.or(U32.is_eq(c, 8232), U32.is_eq(c, 8233)))))

def is_blank_code(+c: U32) -> Bool:
  Bool.or(U32.is_eq(c, 32),
    Bool.or(Bool.and(U32.is_ge(c, 9), U32.is_le(c, 13)),
      Bool.or(U32.is_eq(c, 133),
        Bool.or(U32.is_eq(c, 160),
          Bool.or(U32.is_eq(c, 5760),
            Bool.or(U32.is_eq(c, 6158),
              Bool.or(Bool.and(U32.is_ge(c, 8192), U32.is_le(c, 8205)),
                Bool.or(U32.is_eq(c, 8232),
                  Bool.or(U32.is_eq(c, 8233),
                    Bool.or(U32.is_eq(c, 8239),
                      Bool.or(U32.is_eq(c, 8287),
                        Bool.or(U32.is_eq(c, 8288),
                          Bool.or(U32.is_eq(c, 12288), U32.is_eq(c, 65279))))))))))))))

def is_clean(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{Chr{c}, rest}:
      Bool.and(Bool.not(is_control_code(c)), is_clean(rest))

def is_single_line(s: String) -> Bool:
  is_clean(s)

def is_blank(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{Chr{c}, rest}:
      Bool.and(is_blank_code(c), is_blank(rest))

def has_visible(s: String) -> Bool:
  Bool.not(is_blank(s))

type TrimState is Data:
  TrimAt{skipping: Bool, acc: String}

def trim_step(skipping: Bool, blank: Bool, c: U32, acc: String) -> TrimState:
  match skipping blank:
    case True{} True{}:
      TrimAt{True{}, acc}
    case _ _:
      TrimAt{False{}, SCon{Chr{c}, acc}}

def drop_left_rev(s: String, st: TrimState) -> String:
  match s st:
    case SNil{} TrimAt{_, acc}:
      acc
    case SCon{Chr{+c}, rest} TrimAt{skipping, acc}:
      drop_left_rev(rest, trim_step(skipping, is_blank_code(c), c, acc))

def trim_blank(s: String) -> String:
  drop_left_rev(drop_left_rev(s, TrimAt{True{}, ""}), TrimAt{True{}, ""})

def has_vt_or_ff(s: String) -> Bool:
  match s:
    case SNil{}:
      False{}
    case SCon{Chr{+c}, rest}:
      Bool.or(Bool.or(U32.is_eq(c, 11), U32.is_eq(c, 12)), has_vt_or_ff(rest))

type UnixState is Data:
  UnixAt{prev_cr: Bool, acc: String}

def unix_step(prev_cr: Bool, cr: Bool, lf: Bool, brk: Bool, c: U32, acc: String) -> UnixState:
  match prev_cr cr lf brk:
    case True{} False{} True{} _:
      UnixAt{False{}, acc}
    case _ True{} _ _:
      UnixAt{True{}, SCon{'\n', acc}}
    case _ False{} _ True{}:
      UnixAt{False{}, SCon{'\n', acc}}
    case _ False{} _ False{}:
      UnixAt{False{}, SCon{Chr{c}, acc}}

def unix_go(text: String, st: UnixState) -> String:
  match text st:
    case SNil{} UnixAt{_, acc}:
      String.reverse(acc)
    case SCon{Chr{+c}, rest} UnixAt{prev_cr, acc}:
      unix_go(rest, unix_step(prev_cr, U32.is_eq(c, 13), U32.is_eq(c, 10), is_line_break_code(c), c, acc))

# CRLF, CR, VT, FF, NEL, U+2028 and U+2029 become LF, tail-recursively.
def unix(text: String) -> String:
  unix_go(text, UnixAt{False{}, ""})

def single_line_go(text: String, acc: String) -> String:
  match text:
    case SNil{}:
      String.reverse(acc)
    case SCon{Chr{+c}, rest}:
      single_line_go(rest, SCon{Chr{Bool.pick(U32, U32.is_eq(c, 10), 32, c)}, acc})

def single_line(text: String) -> String:
  single_line_go(unix(text), "")

type CellState is Data:
  CellAt{slashes: Nat, acc: String}

def flush_slashes(n: Nat, acc: String) -> String:
  match n:
    case 0n:
      acc
    case 1n+more:
      flush_slashes(more, SCon{'\\', acc})

def cell_step(is_slash: Bool, is_pipe: Bool, c: U32, +slashes: Nat, acc: String) -> CellState:
  match is_slash is_pipe:
    case True{} _:
      CellAt{1n+slashes, acc}
    case False{} True{}:
      CellAt{0n, SCon{'|', flush_slashes(Nat.add(Nat.add(slashes, slashes), 1n), acc)}}
    case False{} False{}:
      CellAt{0n, SCon{Chr{c}, flush_slashes(slashes, acc)}}

def cell_go(s: String, st: CellState) -> String:
  match s st:
    case SNil{} CellAt{slashes, acc}:
      String.reverse(flush_slashes(slashes, acc))
    case SCon{Chr{+c}, rest} CellAt{slashes, acc}:
      cell_go(rest, cell_step(U32.is_eq(c, 92), U32.is_eq(c, 124), c, slashes, acc))

# Escape '|' (and any run of '\' directly before it) for Markdown table cells.
def table_cell(s: String) -> String:
  cell_go(single_line(s), CellAt{0n, ""})

type PipeScan is Data:
  PipeAt{odd_slash: Bool, found: Bool}

def pipe_scan_step(found: Bool, is_slash: Bool, is_pipe: Bool, odd_slash: Bool) -> PipeScan:
  match found is_slash is_pipe odd_slash:
    case True{} _ _ _:
      PipeAt{False{}, True{}}
    case False{} True{} _ _:
      PipeAt{Bool.not(odd_slash), False{}}
    case False{} False{} True{} False{}:
      PipeAt{False{}, True{}}
    case False{} False{} _ _:
      PipeAt{False{}, False{}}

def pipe_scan_go(s: String, st: PipeScan) -> Bool:
  match s st:
    case SNil{} PipeAt{_, found}:
      found
    case SCon{Chr{+c}, rest} PipeAt{odd_slash, found}:
      pipe_scan_go(rest, pipe_scan_step(found, U32.is_eq(c, 92), U32.is_eq(c, 124), odd_slash))

def has_unescaped_pipe(s: String) -> Bool:
  pipe_scan_go(s, PipeAt{False{}, False{}})

def quoted(text: String) -> String:
  String.join(prefixed(String.lines(String.trim(unix(text)))), L.text(L.NewLine{}))

def two_places(+n: Nat) -> String:
  Bool.pick(String, Nat.is_lt(n, 10n), L.text(L.DigitZero{}) ++ Nat.show(n), Nat.show(n))

# A probability in millionths as "0.87".
def chance(millionths: Nat) -> String:
  +hundredths = Nat.div(Nat.add(millionths, 5000n), 10000n)
  Nat.show(Nat.div(hundredths, 100n)) ++ L.text(L.Dot{}) ++ two_places(Nat.mod(hundredths, 100n))
