# Verify the integer probability decoder independently of JSON and rendering.
import Base
import ../kernel/probability.bend as Probability

law zero_is_a_probability:
  {Probability.stored("0") == Some{0n} : Maybe<&2, Nat>}

# Inspect the option before comparing a large Nat, including on mutants.
def exactly_one(value: Maybe<&2, Nat>) -> Bool:
  match value:
    case Some{n}:
      Nat.is_eq(n, 1000000n)
    case None{}:
      False{}

def refused(value: Maybe<&2, Nat>) -> Bool:
  match value:
    case Some{_}:
      False{}
    case None{}:
      True{}

law a_million_is_one:
  {exactly_one(Probability.checked(1000000n)) == True{} : Bool}

law the_endpoint_decodes:
  {exactly_one(Probability.stored("1000000")) == True{} : Bool}

law one_extra_millionth_is_refused:
  {refused(Probability.stored("1000001")) == True{} : Bool}

law a_fractional_millionth_is_refused:
  {Probability.stored("0.5") == None{} : Maybe<&2, Nat>}
