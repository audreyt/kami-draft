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

def after_cr(parts: List<&2, String>) -> String:
  match parts:
    case Nil{}:
      ""
    case +part <> rest:
      Bool.pick(String, String.starts_with(part, "\n"), part, "\n" ++ part) ++ after_cr(rest)

def from_parts(parts: List<&2, String>) -> String:
  match parts:
    case Nil{}:
      ""
    case first <> rest:
      first ++ after_cr(rest)

# CRLF and a lone CR become LF, so no line escapes a rule that goes by lines.
def unix(text: String) -> String:
  from_parts(String.split(text, '\r'))

def quoted(text: String) -> String:
  String.join(prefixed(String.lines(String.trim(unix(text)))), L.text(L.NewLine{}))

def two_places(+n: Nat) -> String:
  Bool.pick(String, Nat.is_lt(n, 10n), L.text(L.DigitZero{}) ++ Nat.show(n), Nat.show(n))

# A probability in millionths as "0.87".
def chance(millionths: Nat) -> String:
  +hundredths = Nat.div(Nat.add(millionths, 5000n), 10000n)
  Nat.show(Nat.div(hundredths, 100n)) ++ L.text(L.Dot{}) ++ two_places(Nat.mod(hundredths, 100n))
