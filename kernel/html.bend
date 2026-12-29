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
  ["<html", "<div", "<body", "<p>", "<p ", "<b>", "<b ", "<meta", "<!doctype", "<table", "<span"]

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
  Bool.and(starts_any(String.to_lower(String.trim(body)), openings()), String.contains(body, "</"))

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
