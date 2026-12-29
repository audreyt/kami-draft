# A model server of our own on a loopback port: started, waited for, stopped.
# We only ever stop a process that our start printed, and what grew from it
# (kernel/gate.bend).

import Base
import ./files.bend as F
import ./web.bend as W
import ../kernel/http.bend as H
import ../kernel/gate.bend as K

# The one shell line. It starts the server in the engine's directory and a
# watchdog that stops the server if this program ends first: politely, then for
# good after five seconds. It carries no words and no decision: `$0` is the
# directory, `$1` the log, then the argv.
def launcher() -> String:
  "cd \"$0\" || exit 1; log=\"$1\"; shift; \"$@\" >\"$log\" 2>&1 </dev/null & s=$!; (while kill -0 \"$PPID\" 2>/dev/null && kill -0 \"$s\" 2>/dev/null; do sleep 1; done; kill -0 \"$s\" 2>/dev/null || exit 0; kill \"$s\"; sleep 5; kill -0 \"$s\" 2>/dev/null && kill -9 \"$s\") </dev/null >/dev/null 2>&1 & echo \"$s\""

# The process number of the server, None if the launcher printed anything else.
def start(dir: String, log: String, argv: List<String>) -> IO(Maybe<&2, String>):
  do IO<Maybe<&2, String>>:
    out : String <- F.output("/bin/sh", "-c" <> launcher() <> dir <> log <> argv)
    return K.own_pid(out)

def processes() -> IO(List<&2, K.Proc>):
  do IO<List<&2, K.Proc>>:
    out : String <- F.output("/bin/ps", ["-axo", "pid=,ppid=,command="])
    return K.processes(String.lines(out))

# Who listens on the port; lsof exits 1 when nobody does.
def listeners(port: Nat) -> IO(List<&2, Nat>):
  do IO<List<&2, Nat>>:
    r : F.Ran() <- F.run("/usr/sbin/lsof", ["-nP", "-t", "-iTCP:" ++ Nat.show(port), "-sTCP:LISTEN"])
    return K.pids(String.lines(F.stdout(r)))

def alive_of(r: F.Ran()) -> Bool:
  U32.is_eq(F.status(r), 0)

def alive(pid: String) -> IO(Bool):
  do IO<Bool>:
    r : F.Ran() <- F.run("/bin/kill", ["-0", pid])
    return alive_of(r)

def answered(m: Maybe<&2, H.Response>) -> Maybe<&2, String>:
  match m:
    case Some{H.Response{status, body}}:
      Bool.pick(Maybe<&2, String>, Nat.is_eq(status, 200n), Some{body}, None{})
    case None{}:
      None{}

# The body of GET /v1/models once it answers 200 while our process lives; None
# if the process ends or the fuel (one second each) runs out.
def ready(fuel: Nat, +port: U32, +pid: String, got: Maybe<&2, String>, up: Bool) -> IO(Maybe<&2, String>):
  match fuel:
    case 0n:
      IO.pure(Maybe<&2, String>, None{})
    case 1n+more:
      match got up:
        case _ False{}:
          IO.pure(Maybe<&2, String>, None{})
        case Some{body} True{}:
          IO.pure(Maybe<&2, String>, Some{body})
        case None{} True{}:
          do IO<Maybe<&2, String>>:
            IO.sleep(1000)
            r : Maybe<&2, H.Response> <- W.exchange(port, H.get(U32.to_nat(port), "/v1/models"), 30000)
            still : Bool <- alive(pid)
            ready(more, port, pid, answered(r), still)

def wait_ready(+port: U32, +pid: String) -> IO(Maybe<&2, String>):
  do IO<Maybe<&2, String>>:
    still : Bool <- alive(pid)
    ready(900n, port, pid, None{}, still)

def signal(+how: String, list: List<&2, Nat>) -> IO(Unit):
  match list:
    case Nil{}:
      IO.pure(Unit, Unit{})
    case p <> rest:
      do IO<Unit>:
        r : F.Ran() <- F.run("/bin/kill", [how, Nat.show(p)])
        signal(how, rest)

def any_alive(list: List<&2, Nat>) -> IO(Bool):
  match list:
    case Nil{}:
      IO.pure(Bool, False{})
    case p <> rest:
      do IO<Bool>:
        one : Bool <- alive(Nat.show(p))
        others : Bool <- any_alive(rest)
        return Bool.or(one, others)

# True once none of them is left, looking every half second.
def gone(fuel: Nat, +list: List<&2, Nat>, still: Bool) -> IO(Bool):
  match fuel still:
    case _ False{}:
      IO.pure(Bool, True{})
    case 0n True{}:
      IO.pure(Bool, False{})
    case 1n+more True{}:
      do IO<Bool>:
        IO.sleep(500)
        left : Bool <- any_alive(list)
        gone(more, list, left)

def surely(ok: Bool) -> IO(Unit):
  match ok:
    case True{}:
      IO.pure(Unit, Unit{})
    case False{}:
      IO.die(Unit, 1, "kami-draft: a model server that we started is still running; stop it by hand")

def for_good(done: Bool, +list: List<&2, Nat>) -> IO(Unit):
  match done:
    case True{}:
      IO.pure(Unit, Unit{})
    case False{}:
      do IO<Unit>:
        signal("-KILL", list)
        still : Bool <- any_alive(list)
        ok : Bool <- gone(20n, list, still)
        surely(ok)

# Stop our server and all it started: politely, and for good after a minute.
# Returns only once every one of them has ended.
def stop(+pid: String) -> IO(Unit):
  do IO<Unit>:
    +all : List<&2, K.Proc> <- processes()
    +mine : List<&2, Nat> = K.tree(all, all, Maybe.default(&2, Nat, Nat.read(pid), 0n))
    signal("-TERM", mine)
    still : Bool <- any_alive(mine)
    done : Bool <- gone(120n, mine, still)
    for_good(done, mine)
