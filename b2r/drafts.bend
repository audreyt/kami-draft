# A second check of "drafts are never used", on concrete threads: bend2rattle
# translates kernel/thread.bend, its prover proves these in another kernel, and
# it must refute a law for each wrong program in mutants/drafts. So the laws
# stand here without Bend proofs: a wrong kernel must still type-check. The
# universal forms are in ../LAWS.bend, proved by `bend PROOF.bend --verdict`.

import Base
import ../kernel/thread.bend as Threads

def sent(id: String) -> Threads.Message:
  Threads.Message{id, "b@example.org", "", "", "hello", ["INBOX"], False{}}

def labelled() -> Threads.Message:
  Threads.Message{"m2", "a@example.org", "", "", "CANARY", ["DRAFT"], False{}}

def by_id() -> Threads.Message:
  Threads.Message{"draft00", "a@example.org", "", "", "CANARY", Nil{}, False{}}

def flagged() -> Threads.Message:
  Threads.Message{"m4", "a@example.org", "", "", "CANARY", Nil{}, True{}}

law a_labelled_draft_is_left_out:
  {Threads.conversation([sent("m1"), labelled(), sent("m3")]) == [sent("m1"), sent("m3")] : List<&2, Threads.Message>}

law a_draft_id_is_left_out:
  {Threads.conversation([by_id(), sent("m1")]) == [sent("m1")] : List<&2, Threads.Message>}

law a_flagged_draft_is_left_out:
  {Threads.conversation([flagged(), sent("m1")]) == [sent("m1")] : List<&2, Threads.Message>}

law every_draft_is_counted:
  {Threads.count_drafts([sent("m1"), labelled(), by_id(), flagged()]) == 3n : Nat}
