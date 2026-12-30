# Files and programs. Nothing here decides anything; failures end the program
# with a message that names a path or a program, never a text from a file.

import Base
import ../kernel/gate.bend as K
import ../lib/utf8.bend as U

def Ran() -> Type:
  U32 & (String & String)

def checked_utf8(decoded: U.FileText, path: String) -> IO(String):
  match decoded:
    case U.OkText{text}:
      IO.pure(String, text)
    case U.InvalidUtf8{}:
      IO.die(String, 1, "invalid UTF-8 in " ++ path)
    case U.TooLarge{}:
      IO.die(String, 1, "file exceeds size limit: " ++ path)

def read_done(got: File & Result<&1, &1, U32 & String, List<&2, U32>>, path: String, cap: U32) -> IO(String):
  match got:
    case (file, r):
      do IO<String>:
        File.close(file)
        bytes : List<&2, U32> <- IO.pass(List<&2, U32>, r)
        checked_utf8(U.decode_file(bytes, cap), path)

def read_opened(r: Result<&1, &1, U32 & String, File>, path: String, +cap: U32) -> IO(String):
  match r:
    case Fail{_}:
      IO.die(String, 1, "cannot open " ++ path)
    case Done{file}:
      do IO<String>:
        got : File & Result<&1, &1, U32 & String, List<&2, U32>> <- File.read_bytes(file, (cap + 1 : U32))
        read_done(got, path, cap)

def read_max(+path: String, cap: U32) -> IO(String):
  do IO<String>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "r")
    read_opened(r, path, cap)

def read(+path: String) -> IO(String):
  read_max(path, 100000000)

def write_done(got: File & Result<&1, &1, U32 & String, Unit>) -> IO(Unit):
  match got:
    case (file, r):
      do IO<Unit>:
        File.close(file)
        IO.pass(Unit, r)

def write_opened(r: Result<&1, &1, U32 & String, File>, path: String, text: String) -> IO(Unit):
  match r:
    case Fail{_}:
      IO.die(Unit, 1, "cannot write " ++ path)
    case Done{file}:
      do IO<Unit>:
        got : File & Result<&1, &1, U32 & String, Unit> <- File.write(file, text)
        write_done(got)

def write(+path: String, text: String) -> IO(Unit):
  do IO<Unit>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "w")
    write_opened(r, path, text)

def ran(r: Result<&1, &1, U32 & String, U32 & (String & String)>, program: String) -> IO(Ran()):
  match r:
    case Fail{(_, message)}:
      IO.die(Ran(), 1, "cannot run " ++ program ++ ": " ++ message)
    case Done{out}:
      IO.pure(Ran(), out)

# A program with literal arguments, no shell, up to a day.
def run(+program: String, args: List<String>) -> IO(Ran()):
  do IO<Ran()>:
    r : Result<&1, &1, U32 & String, U32 & (String & String)> <- Process.run(program, args, "", 20000000, 86400000)
    ran(r, program)

def status(r: Ran()) -> U32:
  match r:
    case (code, _):
      code

def is_regular_file(path: String) -> IO(Bool):
  do IO<Bool>:
    r : Ran() <- run("/bin/test", ["-f", path])
    return U32.is_eq(status(r), 0)

def distinct_source(thread: String, source: String) -> IO(Bool):
  do IO<Bool>:
    result : Ran() <- run("/bin/test", [thread, "-ef", source])
    return K.source_allowed(U32.to_nat(status(result)))

def stdout(r: Ran()) -> String:
  match r:
    case (_, (out, _)):
      out

def checked(ok: Bool, out: String, what: String) -> IO(String):
  match ok:
    case True{}:
      IO.pure(String, out)
    case False{}:
      IO.die(String, 1, what ++ " failed")

def output_of(r: Ran(), what: String) -> IO(String):
  match r:
    case (+code, (out, _)):
      checked(U32.is_eq(code, 0), out, what)

# The standard output of a program that must succeed.
def output(+program: String, args: List<String>) -> IO(String):
  do IO<String>:
    r : Ran() <- run(program, args)
    output_of(r, program)

def absolute(path: String) -> IO(String):
  do IO<String>:
    out : String <- output("/bin/realpath", [path])
    return String.trim(out)

def make_directory(path: String) -> IO(Unit):
  do IO<Unit>:
    out : String <- output("/bin/mkdir", [path])
    return Unit{}

# Written beside, then moved over, so a reader never sees half a file. Outside
# the sandbox only: a sandboxed step may run no other program.
def replace(+path: String, text: String) -> IO(Unit):
  do IO<Unit>:
    write(path ++ ".next", text)
    out : String <- output("/bin/mv", ["-f", path ++ ".next", path])
    return Unit{}
