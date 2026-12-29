import Base
import ../kernel/probability.bend as Probability

# Scalar encoding for b2r: 0 for rejection, 1 + n for acceptance of n.
# In particular, accepting zero must be distinct from rejecting it.
def code(result: Maybe<&2, Nat>) -> Nat:
  match result:
    case None{}:
      0n
    case Some{n}:
      1n+n

def decode(n: Nat) -> Nat:
  code(Probability.checked(n))
