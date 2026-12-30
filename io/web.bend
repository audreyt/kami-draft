# One HTTP exchange with a server on loopback. Parsing is kernel/http.bend.

import Base
import ../kernel/http.bend as H

# Reply bytes are kept newest first until the server closes.
def onto(chunk: List<&2, U32>, got: List<&2, U32>) -> List<&2, U32>:
  match chunk:
    case Nil{}:
      got
    case b <> rest:
      onto(rest, b <> got)

def close_with(sock: Socket, got: Maybe<&2, List<&2, U32>>) -> IO(Maybe<&2, List<&2, U32>>):
  do IO<Maybe<&2, List<&2, U32>>>:
    Socket.close(sock)
    return got

def Poll_() -> Type:
  Socket & Poll<&1, &1, Result<&1, &1, U32 & String, Maybe<&1, List<&2, U32>>>, Unit>

def bytes_of(m: Maybe<&1, List<&2, U32>>) -> Maybe<&2, List<&2, U32>>:
  match m:
    case Some{b}:
      Some{b}
    case None{}:
      None{}

def give_up(at: Poll_()) -> IO(Maybe<&2, List<&2, U32>>):
  match at:
    case (sock, _):
      close_with(sock, None{})

def finish_or_read(done: Bool, sock: Socket, ordered: List<&2, U32>, wait: U32, cont: Poll_() -> IO(Maybe<&2, List<&2, U32>>)) -> IO(Maybe<&2, List<&2, U32>>):
  match done:
    case True{}:
      close_with(sock, Some{ordered})
    case False{}:
      do IO<Maybe<&2, List<&2, U32>>>:
        next : Poll_() <- TCP.try_recv_bytes(sock, 65536, wait)
        cont(next)

def receive(fuel: Nat, at: Poll_(), +wait: U32, got: List<&2, U32>) -> IO(Maybe<&2, List<&2, U32>>):
  match fuel:
    case 0n:
      give_up(at)
    case 1n+more:
      match at:
        case (sock, Ready{Done{Some{chunk}}}):
          +next_got = onto(chunk, got)
          +ordered = List.reverse(&2, U32, next_got)
          finish_or_read(H.is_complete(ordered), sock, ordered, wait, next => receive(more, next, wait, next_got))
        case (sock, Ready{Done{None{}}}):
          close_with(sock, Some{List.reverse(&2, U32, got)})
        case (sock, _):
          close_with(sock, None{})

def sent_done(r: Result<&1, &1, (U32 & String) & List<&2, U32>, Unit>) -> Bool:
  match r:
    case Done{_}:
      True{}
    case Fail{_}:
      False{}

def after_send(ok: Bool, sock: Socket, +wait: U32) -> IO(Maybe<&2, List<&2, U32>>):
  match ok:
    case False{}:
      close_with(sock, None{})
    case True{}:
      do IO<Maybe<&2, List<&2, U32>>>:
        first : Poll_() <- TCP.try_recv_bytes(sock, 65536, wait)
        receive(100000000n, first, wait, Nil{})

def sent(got: Socket & Result<&1, &1, (U32 & String) & List<&2, U32>, Unit>, wait: U32) -> IO(Maybe<&2, List<&2, U32>>):
  match got:
    case (sock, r):
      after_send(sent_done(r), sock, wait)

def connected(r: Result<&1, &1, U32 & String, Socket>, request: String, wait: U32) -> IO(Maybe<&2, List<&2, U32>>):
  match r:
    case Fail{_}:
      IO.pure(Maybe<&2, List<&2, U32>>, None{})
    case Done{sock}:
      do IO<Maybe<&2, List<&2, U32>>>:
        out : Socket & Result<&1, &1, (U32 & String) & List<&2, U32>, Unit> <- TCP.send(sock, request)
        sent(out, wait)

def parsed(m: Maybe<&2, List<&2, U32>>) -> Maybe<&2, H.Response>:
  match m:
    case Some{bytes}:
      H.response(bytes)
    case None{}:
      None{}

# None when nothing answers, or the answer is not whole HTTP. `wait` is how long
# each read may take, in milliseconds.
def exchange(port: U32, request: String, wait: U32) -> IO(Maybe<&2, H.Response>):
  do IO<Maybe<&2, H.Response>>:
    r : Result<&1, &1, U32 & String, Socket> <- TCP.connect("127.0.0.1", port)
    bytes : Maybe<&2, List<&2, U32>> <- connected(r, request, wait)
    return parsed(bytes)

# The errno of a connection attempt: 0 when it connects.
def closed_code(r: Result<&1, &1, U32 & String, Socket>) -> IO(Nat):
  match r:
    case Fail{(code, _)}:
      IO.pure(Nat, U32.to_nat(code))
    case Done{sock}:
      do IO<Nat>:
        Socket.close(sock)
        return 0n

def reach(host: String, port: U32) -> IO(Nat):
  do IO<Nat>:
    r : Result<&1, &1, U32 & String, Socket> <- TCP.connect(host, port)
    closed_code(r)
