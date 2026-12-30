# Strict decoding of mutants/mutations.json and safe temporary directory guard
# for check.bend.

import Base
import ../lib/json.bend as J
import ./jget.bend as G
import ./lines.bend as N

type Mutation is Data:
  Mutation{name: String, file: String, find: String, replace: String}

def non_empty_text(m: Maybe<&2, String>) -> Maybe<&2, String>:
  match m:
    case Some{+s}:
      Bool.pick(Maybe<&2, String>, Bool.not(String.is_empty(s)), Some{s}, None{})
    case None{}:
      None{}

def build_mutation(ok: Bool, name: Maybe<&2, String>, file: Maybe<&2, String>, find: Maybe<&2, String>, replace: Maybe<&2, String>) -> Maybe<&2, Mutation>:
  match ok name file find replace:
    case True{} Some{n} Some{f} Some{a} Some{b}:
      Some{Mutation{n, f, a, b}}
    case _ _ _ _ _:
      None{}

def decode_mutation(+v: J.Json) -> Maybe<&2, Mutation>:
  build_mutation(G.only(v, ["name", "file", "find", "replace"]),
    non_empty_text(G.text(G.get(v, "name"))),
    non_empty_text(G.text(G.get(v, "file"))),
    non_empty_text(G.text(G.get(v, "find"))),
    G.text(G.get(v, "replace")))

def cons_mutation(m: Maybe<&2, Mutation>, rest: Maybe<&2, List<&2, Mutation>>) -> Maybe<&2, List<&2, Mutation>>:
  match m rest:
    case Some{x} Some{xs}:
      Some{x <> xs}
    case _ _:
      None{}

# Any malformed entry fails the whole list instead of being silently dropped.
def decode_mutations(values: List<&2, J.Json>) -> Maybe<&2, List<&2, Mutation>>:
  match values:
    case Nil{}:
      Some{Nil{}}
    case v <> rest:
      cons_mutation(decode_mutation(v), decode_mutations(rest))

def non_empty_list(m: Maybe<&2, List<&2, Mutation>>) -> Maybe<&2, List<&2, Mutation>>:
  match m:
    case Some{x <> rest}:
      Some{x <> rest}
    case _:
      None{}

def decode_array(m: Maybe<&2, List<&2, J.Json>>) -> Maybe<&2, List<&2, Mutation>>:
  match m:
    case Some{values}:
      non_empty_list(decode_mutations(values))
    case None{}:
      None{}

def manifest_checked(ok: Bool, x: J.Json) -> Maybe<&2, List<&2, Mutation>>:
  match ok:
    case True{}:
      decode_array(G.list(G.get(x, "mutations")))
    case False{}:
      None{}

def decode_manifest(m: Maybe<&2, J.Json>) -> Maybe<&2, List<&2, Mutation>>:
  match m:
    case Some{+x}:
      manifest_checked(G.only(x, ["format", "mutations"]), x)
    case None{}:
      None{}

def no_parent(parts: List<&2, String>) -> Bool:
  match parts:
    case Nil{}:
      True{}
    case p <> rest:
      Bool.and(Bool.not(String.eq(p, "..")), no_parent(rest))

def temp_prefix(+dir: String) -> Bool:
  Bool.or(String.starts_with(dir, "/tmp/"),
    Bool.or(String.starts_with(dir, "/private/tmp/"),
      Bool.or(String.starts_with(dir, "/var/folders/"), String.starts_with(dir, "/private/var/folders/"))))

def safe_temp_dir(+dir: String) -> Bool:
  Bool.and(N.is_clean(dir),
    Bool.and(temp_prefix(dir),
      Bool.and(Nat.is_gt(String.length(dir), 6n), no_parent(String.split(dir, '/')))))

def trim_slashes_rev(s: String) -> String:
  match s:
    case SCon{Chr{47}, rest}:
      trim_slashes_rev(rest)
    case other:
      other

def strip_trailing_slash(s: String) -> String:
  String.reverse(trim_slashes_rev(String.reverse(s)))

def safe_temp_root(+root: String) -> Bool:
  +r = strip_trailing_slash(root)
  Bool.and(N.is_clean(root),
    Bool.and(String.starts_with(r, "/"),
      Bool.and(Bool.not(String.is_empty(r)),
        Bool.and(Bool.not(String.eq(r, "/")), no_parent(String.split(r, '/'))))))

def temp_template(+root: String) -> String:
  strip_trailing_slash(root) ++ "/kami-check.XXXXXXXXXX"

def has_slash(s: String) -> Bool:
  match s:
    case SNil{}:
      False{}
    case SCon{Chr{+c}, rest}:
      Bool.or(U32.is_eq(c, 47), has_slash(rest))

def safe_temp_suffix(+s: String) -> Bool:
  Bool.and(Bool.not(String.is_empty(s)), Bool.not(has_slash(s)))

def safe_temp_dir_custom(+base: String, +dir: String) -> Bool:
  +prefix = strip_trailing_slash(base) ++ "/kami-check."
  Bool.and(safe_temp_root(base),
    Bool.and(N.is_clean(dir),
      Bool.and(no_parent(String.split(dir, '/')),
        Bool.and(String.starts_with(dir, prefix),
          safe_temp_suffix(String.drop(dir, String.length(prefix)))))))

def safe_temp_dir_branch(empty: Bool, base: String, dir: String) -> Bool:
  match empty:
    case True{}:
      safe_temp_dir(dir)
    case False{}:
      safe_temp_dir_custom(base, dir)

def safe_temp_dir_in(+base: String, dir: String) -> Bool:
  safe_temp_dir_branch(String.is_empty(base), base, dir)
