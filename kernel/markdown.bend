# CommonMark-aware Markdown block scanner for source section extraction.
# Tracks fenced code blocks (` and ~, length-matched, 0..3 space indent),
# HTML blocks (CommonMark types 1..7), ATX headings (0..3 space indent, 1..6 #
# plus space/tab/EOL), setext headings, and leading UTF-8 BOM.

import Base
import ./lines.bend as N

type Indent is Data:
  Indent{count: Nat, rest: String}

type MdState is Data:
  MdNormal{}
  MdFence{ch: U32, len: Nat}
  MdType1{}
  MdComment{}
  MdPI{}
  MdDecl{}
  MdCdata{}
  MdBlank{}

def strip_bom(text: String) -> String:
  match text:
    case SCon{Chr{65279}, rest}:
      rest
    case other:
      other

type CountState is Data:
  CountAt{counting: Bool, count: Nat, rev: String}

def count_step(counting: Bool, same: Bool, c: U32, count: Nat, rev: String) -> CountState:
  match counting same:
    case True{} True{}:
      CountAt{True{}, 1n+count, rev}
    case _ _:
      CountAt{False{}, count, SCon{Chr{c}, rev}}

def count_run(s: String, +ch: U32, st: CountState) -> Indent:
  match s st:
    case SNil{} CountAt{_, count, rev}:
      Indent{count, String.reverse(rev)}
    case SCon{Chr{+c}, more} CountAt{counting, count, rev}:
      count_run(more, ch, count_step(counting, U32.is_eq(c, ch), c, count, rev))

def count_char(s: String, ch: U32, n: Nat) -> Indent:
  count_run(s, ch, CountAt{True{}, n, ""})

def is_sp_tab(+c: U32) -> Bool:
  Bool.or(U32.is_eq(c, 32), U32.is_eq(c, 9))

def only_sp_tab(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{Chr{c}, rest}:
      Bool.and(is_sp_tab(c), only_sp_tab(rest))

type SpState is Data:
  SpAt{skipping: Bool, acc: String}

def sp_step(skipping: Bool, sp: Bool, c: U32, acc: String) -> SpState:
  match skipping sp:
    case True{} True{}:
      SpAt{True{}, acc}
    case _ _:
      SpAt{False{}, SCon{Chr{c}, acc}}

def sp_rev(s: String, st: SpState) -> String:
  match s st:
    case SNil{} SpAt{_, acc}:
      acc
    case SCon{Chr{+c}, rest} SpAt{skipping, acc}:
      sp_rev(rest, sp_step(skipping, is_sp_tab(c), c, acc))

def trim_sp_tab(s: String) -> String:
  sp_rev(sp_rev(s, SpAt{True{}, ""}), SpAt{True{}, ""})

def is_ascii_alpha(+c: U32) -> Bool:
  Bool.or(Bool.and(U32.is_ge(c, 65), U32.is_le(c, 90)), Bool.and(U32.is_ge(c, 97), U32.is_le(c, 122)))

def is_tag_name_char(+c: U32) -> Bool:
  Bool.or(is_ascii_alpha(c), Bool.or(Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57)), U32.is_eq(c, 45)))

def is_html_delim(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{Chr{+c}, rest}:
      Bool.or(is_sp_tab(c),
        Bool.or(U32.is_eq(c, 62),
          Bool.and(U32.is_eq(c, 47), String.starts_with(rest, ">"))))

def is_type1_delim(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{Chr{+c}, _}:
      Bool.or(is_sp_tab(c), U32.is_eq(c, 62))

def matches_type1(+lower: String, +tag: String) -> Bool:
  Bool.and(String.starts_with(lower, tag), is_type1_delim(String.drop(lower, String.length(tag))))

def opens_type1(+lower: String) -> Bool:
  Bool.or(matches_type1(lower, "<pre"),
    Bool.or(matches_type1(lower, "<script"),
      Bool.or(matches_type1(lower, "<style"), matches_type1(lower, "<textarea"))))

def closes_type1(+line: String) -> Bool:
  +lower = String.to_lower(line)
  Bool.or(String.contains(lower, "</pre>"),
    Bool.or(String.contains(lower, "</script>"),
      Bool.or(String.contains(lower, "</style>"), String.contains(lower, "</textarea>"))))

def opens_decl(rest: String) -> Bool:
  match rest:
    case SCon{Chr{60}, SCon{Chr{33}, SCon{Chr{c}, _}}}:
      is_ascii_alpha(c)
    case _:
      False{}

def type6_tags() -> List<&2, String>:
  ["address", "article", "aside", "base", "basefont", "blockquote", "body", "caption", "center", "col", "colgroup", "dd", "details", "dialog", "dir", "div", "dl", "dt", "fieldset", "figcaption", "figure", "footer", "form", "frame", "frameset", "h1", "h2", "h3", "h4", "h5", "h6", "head", "header", "hr", "html", "iframe", "legend", "li", "link", "main", "menu", "menuitem", "nav", "noframes", "ol", "optgroup", "option", "p", "param", "search", "section", "summary", "table", "tbody", "td", "tfoot", "th", "thead", "title", "tr", "track", "ul"]

def matches_type6_any(+after_lt: String, tags: List<&2, String>) -> Bool:
  match tags:
    case Nil{}:
      False{}
    case +tag <> rest:
      Bool.or(Bool.and(String.starts_with(after_lt, tag), is_html_delim(String.drop(after_lt, String.length(tag)))), matches_type6_any(after_lt, rest))

def opens_type6(+lower: String) -> Bool:
  Bool.pick(Bool, String.starts_with(lower, "</"),
    matches_type6_any(String.drop(lower, 2n), type6_tags()),
    Bool.and(String.starts_with(lower, "<"), matches_type6_any(String.drop(lower, 1n), type6_tags())))

# CommonMark type 7: standalone open/close HTML tag followed only by spaces/tabs.
type T7Scan is Data:
  T7Name{}
  T7Attrs{}
  T7After{}
  T7Bad{}

def t7_step(st: T7Scan, +c: U32) -> T7Scan:
  match st:
    case T7Name{}:
      Bool.pick(T7Scan, is_tag_name_char(c), T7Name{},
        Bool.pick(T7Scan, U32.is_eq(c, 62), T7After{},
          Bool.pick(T7Scan, Bool.or(is_sp_tab(c), U32.is_eq(c, 47)), T7Attrs{}, T7Bad{})))
    case T7Attrs{}:
      Bool.pick(T7Scan, U32.is_eq(c, 62), T7After{},
        Bool.pick(T7Scan, U32.is_eq(c, 60), T7Bad{}, T7Attrs{}))
    case T7After{}:
      Bool.pick(T7Scan, is_sp_tab(c), T7After{}, T7Bad{})
    case T7Bad{}:
      T7Bad{}

def t7_run(s: String, st: T7Scan) -> Bool:
  match s st:
    case SNil{} T7After{}:
      True{}
    case SNil{} _:
      False{}
    case SCon{Chr{c}, rest} _:
      t7_run(rest, t7_step(st, c))

def t7_start(s: String) -> Bool:
  match s:
    case SCon{Chr{c}, rest}:
      Bool.and(is_ascii_alpha(c), t7_run(rest, T7Name{}))
    case SNil{}:
      False{}

def opens_type7(+rest: String) -> Bool:
  Bool.pick(Bool, String.starts_with(rest, "</"),
    t7_start(String.drop(rest, 2n)),
    Bool.and(String.starts_with(rest, "<"), t7_start(String.drop(rest, 1n))))

def html_end_same_line(st: MdState, +line: String) -> MdState:
  match st:
    case MdType1{}:
      Bool.pick(MdState, closes_type1(line), MdNormal{}, MdType1{})
    case MdComment{}:
      Bool.pick(MdState, String.contains(line, "-->"), MdNormal{}, MdComment{})
    case MdPI{}:
      Bool.pick(MdState, String.contains(line, "?>"), MdNormal{}, MdPI{})
    case MdDecl{}:
      Bool.pick(MdState, String.contains(line, ">"), MdNormal{}, MdDecl{})
    case MdCdata{}:
      Bool.pick(MdState, String.contains(line, "]]>"), MdNormal{}, MdCdata{})
    case other:
      other

def open_html_state(+rest: String) -> Maybe<&2, MdState>:
  +lower = String.to_lower(rest)
  Bool.pick(Maybe<&2, MdState>, opens_type1(lower), Some{MdType1{}},
    Bool.pick(Maybe<&2, MdState>, String.starts_with(rest, "<!--"), Some{MdComment{}},
      Bool.pick(Maybe<&2, MdState>, String.starts_with(rest, "<?"), Some{MdPI{}},
        Bool.pick(Maybe<&2, MdState>, String.starts_with(rest, "<![CDATA["), Some{MdCdata{}},
          Bool.pick(Maybe<&2, MdState>, opens_decl(rest), Some{MdDecl{}},
            Bool.pick(Maybe<&2, MdState>, Bool.or(opens_type6(lower), opens_type7(rest)), Some{MdBlank{}}, None{}))))))

def open_fence_from(+ch: U32, ind: Indent) -> Maybe<&2, MdState>:
  match ind:
    case Indent{+len, +after}:
      Bool.pick(Maybe<&2, MdState>, Bool.and(Nat.is_ge(len, 3n), Bool.or(U32.is_eq(ch, 126), Bool.not(String.contains(after, "`")))), Some{MdFence{ch, len}}, None{})

def open_fence(+rest: String) -> Maybe<&2, MdState>:
  Bool.pick(Maybe<&2, MdState>, String.starts_with(rest, "```"), open_fence_from(96, count_char(rest, 96, 0n)),
    Bool.pick(Maybe<&2, MdState>, String.starts_with(rest, "~~~"), open_fence_from(126, count_char(rest, 126, 0n)), None{}))

def closes_fence_ind(open_len: Nat, ind: Indent) -> Bool:
  match ind:
    case Indent{len, after}:
      Bool.and(Nat.is_ge(len, open_len), only_sp_tab(after))

def closes_fence(ch: U32, open_len: Nat, ind: Indent) -> Bool:
  match ind:
    case Indent{spaces, rest}:
      Bool.and(Nat.is_le(spaces, 3n), closes_fence_ind(open_len, count_char(rest, ch, 0n)))

def normal_open_of(m_fence: Maybe<&2, MdState>, m_html: Maybe<&2, MdState>, +line: String) -> MdState:
  match m_fence m_html:
    case Some{f} _:
      f
    case None{} Some{h}:
      html_end_same_line(h, line)
    case None{} None{}:
      MdNormal{}

def next_from_normal(ind: Indent, +line: String) -> MdState:
  match ind:
    case Indent{spaces, +rest}:
      Bool.pick(MdState, Nat.is_le(spaces, 3n), normal_open_of(open_fence(rest), open_html_state(rest), line), MdNormal{})

def next_state(st: MdState, +line: String) -> MdState:
  match st:
    case MdNormal{}:
      next_from_normal(count_char(line, 32, 0n), line)
    case MdFence{+ch, +len}:
      Bool.pick(MdState, closes_fence(ch, len, count_char(line, 32, 0n)), MdNormal{}, MdFence{ch, len})
    case MdType1{}:
      Bool.pick(MdState, closes_type1(line), MdNormal{}, MdType1{})
    case MdComment{}:
      Bool.pick(MdState, String.contains(line, "-->"), MdNormal{}, MdComment{})
    case MdPI{}:
      Bool.pick(MdState, String.contains(line, "?>"), MdNormal{}, MdPI{})
    case MdDecl{}:
      Bool.pick(MdState, String.contains(line, ">"), MdNormal{}, MdDecl{})
    case MdCdata{}:
      Bool.pick(MdState, String.contains(line, "]]>"), MdNormal{}, MdCdata{})
    case MdBlank{}:
      Bool.pick(MdState, only_sp_tab(line), MdNormal{}, MdBlank{})

def atx_after_hashes(+hashes: Nat, +after: String) -> Bool:
  Bool.and(Bool.and(Nat.is_ge(hashes, 1n), Nat.is_le(hashes, 6n)),
    Bool.or(String.is_empty(after), Bool.or(String.starts_with(after, " "), String.starts_with(after, "\t"))))

def atx_ind(ind: Indent) -> Bool:
  match ind:
    case Indent{hashes, after}:
      atx_after_hashes(hashes, after)

def is_atx_heading_ind(ind: Indent) -> Bool:
  match ind:
    case Indent{spaces, rest}:
      Bool.and(Nat.is_le(spaces, 3n), atx_ind(count_char(rest, 35, 0n)))

def is_atx_heading(line: String) -> Bool:
  is_atx_heading_ind(count_char(line, 32, 0n))

def indent_rest(ind: Indent) -> String:
  match ind:
    case Indent{_, rest}:
      rest

def atx_text(line: String) -> String:
  indent_rest(count_char(line, 32, 0n))

def setext_run_ok(ind: Indent) -> Bool:
  match ind:
    case Indent{count, after}:
      Bool.and(Nat.is_ge(count, 1n), only_sp_tab(after))

def is_setext_underline_ind(ind: Indent) -> Bool:
  match ind:
    case Indent{spaces, +rest}:
      Bool.and(Nat.is_le(spaces, 3n),
        Bool.or(setext_run_ok(count_char(rest, 61, 0n)), setext_run_ok(count_char(rest, 45, 0n))))

def is_setext_underline(line: String) -> Bool:
  is_setext_underline_ind(count_char(line, 32, 0n))

def is_list_marker(+rest: String) -> Bool:
  Bool.or(String.starts_with(rest, "- "),
    Bool.or(String.starts_with(rest, "* "),
      Bool.or(String.starts_with(rest, "+ "), N.is_marker(Maybe.default(&2, String, List.head(&2, String, String.split(rest, ' ')), "")))))

def is_para_line_ind(ind: Indent) -> Bool:
  match ind:
    case Indent{spaces, +rest}:
      Bool.and(Nat.is_le(spaces, 3n),
        Bool.and(Bool.not(only_sp_tab(rest)),
          Bool.and(Bool.not(atx_ind(count_char(rest, 35, 0n))),
            Bool.and(Bool.not(Maybe.is_some(&2, MdState, open_fence(rest))),
              Bool.and(Bool.not(Maybe.is_some(&2, MdState, open_html_state(rest))),
                Bool.and(Bool.not(String.starts_with(rest, ">")), Bool.not(is_list_marker(rest))))))))

def is_para_line(line: String) -> Bool:
  is_para_line_ind(count_char(line, 32, 0n))

def is_normal(st: MdState) -> Bool:
  match st:
    case MdNormal{}:
      True{}
    case _:
      False{}

def next_is_setext(rest: List<&2, String>) -> Bool:
  match rest:
    case next <> _:
      is_setext_underline(next)
    case Nil{}:
      False{}

def is_setext_start(+st: MdState, +line: String, rest: List<&2, String>) -> Bool:
  Bool.and(is_normal(st), Bool.and(is_para_line(line), next_is_setext(rest)))

def is_atx_here(+st: MdState, +line: String) -> Bool:
  Bool.and(is_normal(st), is_atx_heading(line))

def heading_matches(atx: Bool, setext: Bool, +line: String, +wanted: String) -> Bool:
  match atx setext:
    case True{} _:
      String.eq(atx_text(line), wanted)
    case False{} True{}:
      String.eq(trim_sp_tab(atx_text(line)), wanted)
    case False{} False{}:
      False{}

def inside_after(inside: Bool, is_heading: Bool, matches: Bool) -> Bool:
  match inside:
    case True{}:
      Bool.not(is_heading)
    case False{}:
      Bool.and(is_heading, matches)

def keep_line(now: Bool, line: String, rest: List<&2, String>) -> List<&2, String>:
  match now:
    case True{}:
      line <> rest
    case False{}:
      rest

def section_lines(lines: List<&2, String>, +wanted: String, +inside: Bool, +st: MdState) -> List<&2, String>:
  match lines:
    case Nil{}:
      Nil{}
    case +line <> +rest:
      +atx = is_atx_here(st, line)
      +setext = is_setext_start(st, line, rest)
      +is_h = Bool.or(atx, setext)
      +now = inside_after(inside, is_h, heading_matches(atx, setext, line, wanted))
      keep_line(now, line, section_lines(rest, wanted, now, next_state(st, line)))

def headings_named(lines: List<&2, String>, +wanted: String, +st: MdState) -> Nat:
  match lines:
    case Nil{}:
      0n
    case +line <> +rest:
      +atx = is_atx_here(st, line)
      +setext = is_setext_start(st, line, rest)
      Nat.add(Bool.pick(Nat, heading_matches(atx, setext, line, wanted), 1n, 0n), headings_named(rest, wanted, next_state(st, line)))

def prepare_lines(text: String) -> List<&2, String>:
  String.lines(N.unix(strip_bom(text)))
