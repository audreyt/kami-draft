# A small recognizer for common HTML mail, not an HTML parser or renderer.
# Unrecognized bodies pass through, including any markup in them.

import Base

type Entity is Data:
  Entity{name: String, text: String}

type Piece is Data:
  Piece{hidden: String, text: String}

def entities() -> List<&2, Entity>:
  [Entity{"nbsp;", " "}, Entity{"amp;", "&"}, Entity{"lt;", "<"}, Entity{"gt;", ">"}, Entity{"quot;", "\""}, Entity{"apos;", "'"}, Entity{"#39;", "'"}, Entity{"#34;", "\""}]

def openings() -> List<&2, String>:
  ["<html>", "<html ", "<div>", "<div ", "<body>", "<body ", "<p>", "<p ", "<b>", "<b ", "<meta ", "<!doctype ", "<table>", "<table ", "<span>", "<span "]

def is_ascii_alnum(+c: U32) -> Bool:
  Bool.or(Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)),
    Bool.or(Bool.and(U32.is_ge(c, 65), U32.is_le(c, 90)),
      Bool.and(U32.is_ge(c, 97), U32.is_le(c, 122))))

def is_tag_space(+c: U32) -> Bool:
  Bool.or(U32.is_eq(c, 32), Bool.or(U32.is_eq(c, 9), Bool.or(U32.is_eq(c, 10), U32.is_eq(c, 13))))

type TagScan is Data:
  TagScan{saw_space: Bool, saw_eq: Bool, closed: Bool}

def tag_scan_step(saw_space: Bool, saw_eq: Bool, closed: Bool, is_gt: Bool, is_sp: Bool, is_eq: Bool) -> TagScan:
  match closed is_gt is_sp is_eq:
    case True{} _ _ _:
      TagScan{saw_space, saw_eq, True{}}
    case False{} True{} _ _:
      TagScan{saw_space, saw_eq, True{}}
    case False{} False{} True{} _:
      TagScan{True{}, saw_eq, False{}}
    case False{} False{} False{} True{}:
      TagScan{saw_space, True{}, False{}}
    case False{} False{} False{} False{}:
      TagScan{saw_space, saw_eq, False{}}

def scan_first_tag(s: String, st: TagScan) -> TagScan:
  match s st:
    case SNil{} _:
      st
    case SCon{Chr{+c}, rest} TagScan{sp, eq, cl}:
      scan_first_tag(rest, tag_scan_step(sp, eq, cl, U32.is_eq(c, 62), is_tag_space(c), U32.is_eq(c, 61)))

def first_tag_verdict(st: TagScan) -> Bool:
  match st:
    case TagScan{saw_space, saw_eq, True{}}:
      Bool.or(Bool.not(saw_space), saw_eq)
    case TagScan{_, _, False{}}:
      False{}

def first_tag_ok(+lower: String) -> Bool:
  Bool.pick(Bool, String.starts_with(lower, "<!doctype "),
    String.contains(lower, ">"),
    first_tag_verdict(scan_first_tag(lower, TagScan{False{}, False{}, False{}})))

type CloseScan is Data:
  CsIdle{}
  CsLt{}
  CsSlash{}
  CsName{}
  CsSpace{}
  CsDone{}

def cs_step(st: CloseScan, +c: U32) -> CloseScan:
  match st:
    case CsDone{}:
      CsDone{}
    case CsIdle{}:
      Bool.pick(CloseScan, U32.is_eq(c, 60), CsLt{}, CsIdle{})
    case CsLt{}:
      Bool.pick(CloseScan, U32.is_eq(c, 47), CsSlash{}, Bool.pick(CloseScan, U32.is_eq(c, 60), CsLt{}, CsIdle{}))
    case CsSlash{}:
      Bool.pick(CloseScan, is_ascii_alnum(c), CsName{}, Bool.pick(CloseScan, U32.is_eq(c, 60), CsLt{}, CsIdle{}))
    case CsName{}:
      Bool.pick(CloseScan, U32.is_eq(c, 62), CsDone{},
        Bool.pick(CloseScan, is_ascii_alnum(c), CsName{},
          Bool.pick(CloseScan, is_tag_space(c), CsSpace{},
            Bool.pick(CloseScan, U32.is_eq(c, 60), CsLt{}, CsIdle{}))))
    case CsSpace{}:
      Bool.pick(CloseScan, U32.is_eq(c, 62), CsDone{},
        Bool.pick(CloseScan, is_tag_space(c), CsSpace{},
          Bool.pick(CloseScan, U32.is_eq(c, 60), CsLt{}, CsIdle{})))

def cs_run(s: String, st: CloseScan) -> CloseScan:
  match s:
    case SNil{}:
      st
    case SCon{Chr{c}, rest}:
      cs_run(rest, cs_step(st, c))

def cs_ok(st: CloseScan) -> Bool:
  match st:
    case CsDone{}:
      True{}
    case _:
      False{}

def has_closing_tag(body: String) -> Bool:
  cs_ok(cs_run(body, CsIdle{}))

def unseen() -> List<&2, String>:
  ["head", "style", "script"]

def breaks() -> List<&2, String>:
  ["br", "br/", "/p", "/div", "/li", "/tr", "/h1", "/h2", "/h3", "/h4", "/h5", "/h6", "blockquote", "/blockquote"]

def starts_any(+text: String, prefixes: List<&2, String>) -> Bool:
  match prefixes:
    case Nil{}:
      False{}
    case p <> rest:
      Bool.or(String.starts_with(text, p), starts_any(text, rest))

def one_of(list: List<&2, String>, +name: String) -> Bool:
  match list:
    case Nil{}:
      False{}
    case x <> rest:
      Bool.or(String.eq(x, name), one_of(rest, name))

def is_html(+body: String) -> Bool:
  +lower = String.to_lower(String.trim(body))
  Bool.and(starts_any(lower, openings()), Bool.and(first_tag_ok(lower), has_closing_tag(body)))

def first(parts: List<&2, String>) -> String:
  match parts:
    case Nil{}:
      ""
    case p <> _:
      p

def others(parts: List<&2, String>) -> List<&2, String>:
  match parts:
    case Nil{}:
      Nil{}
    case _ <> rest:
      rest

# The element name of the inside of a tag, lower case: "div", "/div", "br/".
def word(tag: String) -> String:
  String.to_lower(first(String.split(first(String.split(first(String.split(first(String.split(tag, ' ')), '\n')), '\r')), '\t')))

# The closing name that ends the current unseen element, or "" outside one.
def opened(unseen_one: Bool, name: String) -> String:
  match unseen_one:
    case True{}:
      "/" ++ name
    case False{}:
      ""

def after_tag(outside: Bool, +hidden: String, +name: String) -> String:
  match outside:
    case True{}:
      opened(one_of(unseen(), name), name)
    case False{}:
      Bool.pick(String, String.eq(name, hidden), "", hidden)

def mark(+name: String) -> String:
  Bool.pick(String, one_of(breaks(), name), "\n", Bool.pick(String, String.eq(name, "li"), "- ", ""))

def shown(outside: Bool, name: String, text: String) -> String:
  match outside:
    case True{}:
      mark(name) ++ text
    case False{}:
      ""

# What follows one "<": a tag and the text after it, or a lone "<" in the text.
def segment_piece(closed: Bool, +hidden: String, +segment: String) -> Piece:
  match closed:
    case True{}:
      +parts = String.split(segment, '>')
      +name = word(first(parts))
      +now = after_tag(String.is_empty(hidden), hidden, name)
      Piece{now, shown(String.is_empty(now), name, String.join(others(parts), ">"))}
    case False{}:
      Piece{hidden, Bool.pick(String, String.is_empty(hidden), "<" ++ segment, "")}

def walk(segments: List<&2, String>, piece: Piece) -> String:
  match segments piece:
    case Nil{} Piece{_, text}:
      text
    case +segment <> rest Piece{hidden, text}:
      text ++ walk(rest, segment_piece(String.contains(segment, ">"), hidden, segment))

def entity(+segment: String, table: List<&2, Entity>) -> String:
  match table:
    case Nil{}:
      "&" ++ segment
    case Entity{+name, text} <> rest:
      Bool.pick(String, String.starts_with(segment, name), text ++ String.drop(segment, String.length(name)), entity(segment, rest))

def entity_all(segments: List<&2, String>) -> String:
  match segments:
    case Nil{}:
      ""
    case segment <> rest:
      entity(segment, entities()) ++ entity_all(rest)

def decoded(text: String) -> String:
  +parts = String.split(text, '&')
  first(parts) ++ entity_all(others(parts))

def kept(dropped: Bool, line: String, rest: List<&2, String>) -> List<&2, String>:
  match dropped:
    case True{}:
      rest
    case False{}:
      line <> rest

# No two blank lines in a row.
def squeezed(lines: List<&2, String>, blank_before: Bool) -> List<&2, String>:
  match lines:
    case Nil{}:
      Nil{}
    case +line <> rest:
      +blank = String.is_empty(String.trim(line))
      kept(Bool.and(blank, blank_before), line, squeezed(rest, blank))

def stripped(body: String) -> String:
  +parts = String.split(body, '<')
  +text = decoded(walk(others(parts), Piece{"", first(parts)}))
  String.trim(String.join(squeezed(String.lines(text), False{}), "\n"))

def visible_when(html: Bool, body: String) -> String:
  match html:
    case True{}:
      stripped(body)
    case False{}:
      body

def visible(+body: String) -> String:
  visible_when(is_html(body), body)
