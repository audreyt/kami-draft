# The receipt stores an integer count of millionths, including both endpoints.
import Base

def checked(+n: Nat) -> Maybe<&2, Nat>:
  Bool.pick(Maybe<&2, Nat>, Nat.is_le(n, 1000000n), Some{n}, None{})

def stored(digits: String) -> Maybe<&2, Nat>:
  do Maybe<&2, Nat>:
    n : Nat <- Nat.read(digits)
    checked(n)
