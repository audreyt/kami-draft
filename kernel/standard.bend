# AIA 1.0 review alternatives (Apache-2.0, see ../THIRD_PARTY.md).
# These strings identify lines in a supplied quotation, not text to insert.
import Base
import ./lines.bend as N

def contrary(reviewed: Bool) -> String:
  match reviewed:
    case True{}:
      "AI-generated content was not reviewed."
    case False{}:
      "AI-generated content was reviewed and approved."

def keep(matches: Bool, line: String, rest: List<&2, String>) -> List<&2, String>:
  match matches:
    case True{}:
      rest
    case False{}:
      line <> rest

def select_lines(lines: List<&2, String>, +omit: String) -> List<&2, String>:
  match lines:
    case Nil{}:
      Nil{}
    case +line <> rest:
      keep(String.eq(N.trim_blank(line), omit), line, select_lines(rest, omit))

def selected(text: String, reviewed: Bool) -> String:
  String.join(select_lines(String.lines(N.unix(text)), contrary(reviewed)), "\n")
