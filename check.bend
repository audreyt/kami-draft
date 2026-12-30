# One command to verify everything: `bend check.bend` in this directory.
# 1. The proofs, checked again by the Lean-proved BendTT kernel (--verdict).
# 2. The native cases.
# 3. Every wrong program in mutants/mutations.json: each one must still type-check
#    and the proofs must refuse it.
# 4. The shipped example receipt still replays into files that verify.
# 5. With bend2rattle (`b2r`) installed: the four units in b2r/, translated and
#    proved by its own prover, which must refute a law for each of their wrong
#    programs. Without b2r this step is reported as skipped.

import Base
import ./lib/json.bend as J
import ./kernel/jget.bend as G
import ./io/files.bend as F
import ./kernel/distribution.bend as Dist
import ./kernel/job.bend as Job
import ./kernel/receipt.bend as R
import ./kernel/types.bend as T
import ./kernel/document.bend as D
import ./kernel/mutants.bend as MCheck

def shown(r: Result<&1, &1, U32 & String, U32 & (String & String)>) -> String:
  match r:
    case Fail{(_, message)}:
      "cannot run: " ++ message
    case Done{(_, (out, err))}:
      out ++ err

def run(program: String, args: List<String>) -> IO(String):
  do IO<String>:
    r : Result<&1, &1, U32 & String, U32 & (String & String)> <- Process.run(program, args, "", 4000000, 1800000)
    return shown(r)

def passed(+out: String) -> Bool:
  Bool.and(String.contains(out, "ALL PROOFS CHECK"), Bool.not(String.contains(out, "SOME PROOFS FAIL")))

# A refusal is a failed proof in the laws or their proofs; a crash, a timeout or
# a broken tool is not one.
def refusal(+out: String) -> Bool:
  Bool.and(Bool.not(passed(out)), Bool.or(String.contains(out, "PROOF.bend:"), String.contains(out, "LAWS.bend:")))

def read(path: String) -> IO(String):
  F.read(path)

def temp_base(env: Result<&1, &1, U32 & String, String>) -> String:
  match env:
    case Done{v}:
      v
    case Fail{_}:
      ""

def make_temp_custom(ok: Bool, base: String) -> IO(String):
  match ok:
    case True{}:
      do IO<String>:
        out : String <- F.output("/usr/bin/mktemp", ["-d", MCheck.temp_template(base)])
        return String.trim(out)
    case False{}:
      IO.die(String, 1, "check: refusing unsafe TMPDIR: " ++ base)

def make_temp_branch(empty: Bool, +base: String) -> IO(String):
  match empty:
    case True{}:
      do IO<String>:
        out : String <- F.output("/usr/bin/mktemp", ["-d"])
        return String.trim(out)
    case False{}:
      make_temp_custom(MCheck.safe_temp_root(base), base)

def make_temp_in(+base: String) -> IO(String):
  make_temp_branch(String.is_empty(base), base)

def make_temp() -> IO(String):
  do IO<String>:
    env : Result<&1, &1, U32 & String, String> <- IO.get_env("TMPDIR")
    make_temp_in(temp_base(env))

def remove_temp_checked(ok: Bool, dir: String) -> IO(Unit):
  match ok:
    case True{}:
      do IO<Unit>:
        out : String <- F.output("/bin/rm", ["-rf", "--", dir])
        return Unit{}
    case False{}:
      IO.die(Unit, 1, "check: refusing to remove non-temporary directory: " ++ dir)

def remove_temp(+dir: String) -> IO(Unit):
  do IO<Unit>:
    env : Result<&1, &1, U32 & String, String> <- IO.get_env("TMPDIR")
    remove_temp_checked(MCheck.safe_temp_dir_in(temp_base(env), dir), dir)

def write_done(got: File & Result<&1, &1, U32 & String, Unit>) -> IO(Unit):
  match got:
    case (file, r):
      do IO<Unit>:
        File.close(file)
        IO.pass(Unit, r)

def write_opened(r: Result<&1, &1, U32 & String, File>, text: String) -> IO(Unit):
  do IO<Unit>:
    file : File <- IO.pass(File, r)
    got : File & Result<&1, &1, U32 & String, Unit> <- File.write(file, text)
    write_done(got)

def write(path: String, text: String) -> IO(Unit):
  do IO<Unit>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "w")
    write_opened(r, text)

def one(found: Bool) -> Nat:
  match found:
    case True{}:
      1n
    case False{}:
      0n

def occurrences(text: String, +needle: String) -> Nat:
  match text:
    case SNil{}:
      0n
    case SCon{+c, +rest}:
      Nat.add(one(String.starts_with(SCon{c, rest}, needle)), occurrences(rest, needle))

def splice(here: Bool, c: Char, +rest: String, needle: String, by: String, later: String) -> String:
  match here:
    case True{}:
      by ++ String.drop(SCon{c, rest}, String.length(needle))
    case False{}:
      SCon{c, later}

def replaced(text: String, +needle: String, +by: String) -> String:
  match text:
    case SNil{}:
      SNil{}
    case SCon{+c, +rest}:
      splice(String.starts_with(SCon{c, rest}, needle), c, rest, needle, by, replaced(rest, needle, by))

def verdict_of(typed: Bool, refused: Bool) -> String:
  match typed refused:
    case False{} _:
      "BROKEN   (the wrong program does not type-check)"
    case True{} True{}:
      "refused "
    case True{} False{}:
      "ACCEPTED (no law refuses it)"

def judge_mutant(+tmp: String, +m: MCheck.Mutation, found: Nat) -> IO(Nat):
  match m found:
    case MCheck.Mutation{+name, file, find, replace} 1n:
      do IO<Nat>:
        +path : String = tmp ++ "/tree/" ++ file
        before : String <- read(path)
        write(path, replaced(before, find, replace))
        typed : String <- run("bend", [path])
        proofs : String <- run("bend", [tmp ++ "/tree/PROOF.bend"])
        +ok : Bool = passed(typed)
        +refused : Bool = refusal(proofs)
        IO.print(verdict_of(ok, refused) ++ " " ++ name)
        return Bool.pick(Nat, Bool.and(ok, refused), 0n, 1n)
    case MCheck.Mutation{name, _, _, _} _:
      do IO<Nat>:
        IO.print("BROKEN   (its text is not found exactly once) " ++ name)
        return 1n

def with_copy(+dir: String, +m: MCheck.Mutation) -> IO(Nat):
  match m:
    case MCheck.Mutation{name, +file, +find, replace}:
      do IO<Nat>:
        copied : String <- F.output("/bin/cp", ["-R", ".", dir ++ "/tree"])
        before : String <- read(dir ++ "/tree/" ++ file)
        failed : Nat <- judge_mutant(dir, MCheck.Mutation{name, file, find, replace}, occurrences(before, find))
        remove_temp(dir)
        return failed

def mutants(list: List<&2, MCheck.Mutation>) -> IO(Nat):
  match list:
    case Nil{}:
      do IO<Nat>:
        return 0n
    case +m <> rest:
      do IO<Nat>:
        dir : String <- make_temp()
        one_failed : Nat <- with_copy(dir, m)
        others : Nat <- mutants(rest)
        return Nat.add(one_failed, others)

# Check the actual shipped copies, including the source section after extraction.
def fixture_matches(job: Maybe<&2, J.Json>, receipt: Maybe<&2, T.Store>, standard: String, notes: Maybe<&2, String>) -> Bool:
  match job receipt notes:
    case Some{config} Some{T.Store{True{}, False{}, _, _, _, _, _, _, T.Source{_, quote, True{}, False{}} <> T.Source{_, excerpt, False{}, True{}} <> Nil{}, _, judge, _}} Some{section}:
      revision = Maybe.default(&2, String, G.text(G.at(G.get(config, "judge"), "commit")), "")
      Bool.and(Dist.pinned(revision, D.card_commit(judge)), Bool.and(String.eq(standard, quote), String.eq(section, excerpt)))
    case _ _ _:
      False{}

def distribution() -> IO(Bool):
  do IO<Bool>:
    job : String <- read("example/job.json")
    receipt : String <- read("example/receipt.json")
    standard : String <- read("example/sources/standard.md")
    notes : String <- read("example/sources/how-replies-are-made.md")
    +notice : String <- read("THIRD_PARTY.md")
    sum : String <- F.output("/usr/bin/openssl", ["dgst", "-sha256", "-r", "LICENSES/Apache-2.0.txt"])
    +attributed : Bool = Bool.and(String.contains(notice, "aiattribution/aiattribution.github.io/blob/ef98db15e90a393bc65b8fee0f065bc80e5dd15c/src/lib/common/constants.ts"), String.contains(notice, "LICENSES/Apache-2.0.txt"))
    return Bool.and(Dist.licensed(attributed, String.take(sum, 64n)), fixture_matches(J.parse(job), R.decode(receipt), standard, Job.section(notes, "## Checked rules")))

def rejected_alias(r: F.Ran()) -> Bool:
  match r:
    case (code, (out, err)):
      Bool.and(U32.is_eq(code, 1), String.contains(out ++ err, "a source is the thread itself"))

# A copy with the same bytes is a different file. A second name for the
# original is not. Check the real adapter and the CLI that must call it.
def file_identity(+dir: String) -> IO(Bool):
  do IO<Bool>:
    +thread : String = dir ++ "/thread.json"
    +source : String = dir ++ "/sources/standard.md"
    F.make_directory(dir ++ "/sources")
    job : String <- read("example/job.json")
    write(dir ++ "/job.json", job)
    +mail : String <- read("example/thread.json")
    write(thread, mail)
    write(dir ++ "/copy", mail)
    linked : String <- F.output("/bin/ln", [thread, source])
    copy : Bool <- F.distinct_source(thread, dir ++ "/copy")
    alias : Bool <- F.distinct_source(thread, source)
    checked : F.Ran() <- F.run(dir ++ "/kami-draft", ["check", dir ++ "/job.json"])
    return Bool.and(copy, Bool.and(Bool.not(alias), rejected_alias(checked)))

def replay_in(+dir: String) -> IO(Bool):
  do IO<Bool>:
    built : String <- run("bend", ["main.bend", "-o", dir ++ "/kami-draft"])
    replayed : String <- run(dir ++ "/kami-draft", ["replay", "example/receipt.json", dir ++ "/out"])
    verified : String <- run(dir ++ "/kami-draft", ["verify", dir ++ "/out"])
    identity : Bool <- file_identity(dir)
    remove_temp(dir)
    return Bool.and(identity, String.contains(verified, "verify OK"))

def shipped_example() -> IO(Bool):
  do IO<Bool>:
    dir : String <- make_temp()
    replay_in(dir)

# `second` names the b2r step that passed or was skipped; "" means it failed.
def finish(proofs: Bool, cases: Bool, example: Bool, failed: Bool, broken: Nat, +total: Nat, second: String) -> IO(Unit):
  match proofs cases example failed broken total:
    case True{} True{} True{} False{} 0n 1n+_:
      IO.print("VERIFIED: proofs (verdict), cases, the example receipt, " ++ second ++ " and " ++ Nat.show(total) ++ " refused wrong programs")
    case _ _ _ _ _ _:
      do IO<Unit>:
        IO.print("NOT VERIFIED")
        IO.exit(1)

def say(ok: Bool, name: String) -> String:
  match ok:
    case True{}:
      "ok       " ++ name
    case False{}:
      "FAILED   " ++ name

def unit_verdict(result: F.Ran()) -> IO(Bool):
  match result:
    case (+code, (+out, err)):
      do IO<Bool>:
        IO.print_err(err)
        return Bool.and(U32.is_eq(code, 0), String.contains(out, "Verified: "))

def unit_check(+unit: String, kernel: String, dir: String, extra: List<String>) -> IO(Bool):
  do IO<Bool>:
    args : List<String> = ["verify", "kernel/" ++ kernel ++ ".bend", "--laws", "b2r/" ++ unit ++ ".bend", "--proof", "antt", "--mutations", "b2r/mutants/" ++ unit, "--release", "--workers", "3", "--receipt", dir ++ "/" ++ unit ++ ".json"]
    result : F.Ran() <- F.run("b2r", List.append(&1, String, args, extra))
    +ok : Bool <- unit_verdict(result)
    IO.print(say(ok, "b2r verify, " ++ unit ++ " (b2r/" ++ unit ++ ".bend)"))
    return ok

def all_units(+dir: String) -> IO(String):
  do IO<String>:
    gate : Bool <- unit_check("gate", "gate", dir, Nil{})
    drafts : Bool <- unit_check("drafts", "thread", dir, Nil{})
    document : Bool <- unit_check("document", "document", dir, Nil{})
    receipt : Bool <- unit_check("receipt", "probability", dir, ["--require-core"])
    return Bool.pick(String, Bool.and(gate, Bool.and(drafts, Bool.and(document, receipt))), "the four b2r units", "")

# Set KAMI_DRAFT_PROOFS to a new directory outside the source tree to
# keep the individual release receipts. Never remove a caller's directory.
def receipts(dest: Result<&1, &1, U32 & String, String>) -> IO(String):
  match dest:
    case Done{+dir}:
      do IO<String>:
        F.make_directory(dir)
        all_units(dir)
    case Fail{_}:
      do IO<String>:
        +dir : String <- make_temp()
        verdict : String <- all_units(dir)
        remove_temp(dir)
        return verdict

def second_check(found: Bool) -> IO(String):
  match found:
    case True{}:
      do IO<String>:
        dest : Result<&1, &1, U32 & String, String> <- IO.get_env("KAMI_DRAFT_PROOFS")
        receipts(dest)
    case False{}:
      do IO<String>:
        IO.print("skipped  b2r verify: b2r (bend2rattle) is not installed")
        return "no b2r units (not installed)"

def run_mutants_manifest(m: Maybe<&2, List<&2, MCheck.Mutation>>, proofs_ok: Bool, cases_ok: Bool, example_ok: Bool, +second: String) -> IO(Unit):
  match m:
    case Some{+list}:
      do IO<Unit>:
        broken : Nat <- mutants(list)
        finish(proofs_ok, cases_ok, example_ok, String.is_empty(second), broken, List.length(&2, MCheck.Mutation, list), second)
    case None{}:
      do IO<Unit>:
        IO.print("FAILED   mutants/mutations.json (malformed or empty)")
        IO.print("NOT VERIFIED")
        IO.exit(1)

def verify() -> IO(Unit):
  do IO<Unit>:
    proofs : String <- run("bend", ["PROOF.bend", "--verdict"])
    +proofs_ok : Bool = passed(proofs)
    IO.print(say(proofs_ok, "proofs (bend PROOF.bend --verdict)"))
    cases : String <- run("bend", ["cases.bend"])
    +cases_ok : Bool = String.contains(cases, "ALL CASES PASS")
    IO.print(say(cases_ok, "cases (bend cases.bend)"))
    +packaged : Bool <- distribution()
    IO.print(say(packaged, "example sources, public engine pin and third-party license"))
    replays : Bool <- shipped_example()
    +example_ok : Bool = replays
    IO.print(say(example_ok, "the example receipt replays and verifies; hard link refused, copy allowed"))
    version : String <- run("b2r", ["--version"])
    units : String <- second_check(Bool.not(String.starts_with(version, "cannot run")))
    +second : String = units
    text : String <- read("mutants/mutations.json")
    run_mutants_manifest(MCheck.decode_manifest(J.parse(text)), proofs_ok, cases_ok, Bool.and(packaged, example_ok), second)

def finish_code(ok: Bool) -> IO(Unit):
  match ok:
    case True{}:
      do IO<Unit>:
        return Unit{}
    case False{}:
      IO.exit(1)

def relaunched(+out: String, gone: String) -> IO(Unit):
  do IO<Unit>:
    IO.write(out)
    finish_code(String.contains(out, "VERIFIED:"))

# `bend check.bend` runs a program in the compiler's run mode, where this one
# faults after its first copied tree (Bend 2.0.41); the compiled binary is fine.
# So the script compiles itself and runs the binary.
def build_and_run(script: String) -> IO(Unit):
  do IO<Unit>:
    +dir : String <- make_temp()
    built : String <- run("bend", [script, "-o", dir ++ "/check"])
    out : String <- run(dir ++ "/check", [])
    remove_temp(dir)
    relaunched(out, built)

def pick(interpreted: Bool, script: String) -> IO(Unit):
  match interpreted:
    case True{}:
      build_and_run(script)
    case False{}:
      verify()

def start(args: List<String>) -> IO(Unit):
  match args:
    case +program <> _:
      pick(String.ends_with(program, ".bend"), program)
    case Nil{}:
      verify()

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    start(args)
