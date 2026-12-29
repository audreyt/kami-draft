# A second check of "nothing without provenance" and "every model is named", on
# a concrete receipt, by bend2rattle (see drafts.bend). Each wrong program in
# mutants/document must be refuted. Universal forms: ../LAWS.bend.

import Base
import ../kernel/types.bend as T
import ../kernel/document.bend as Doc

def card(name: String, api: String) -> T.Card:
  T.Card{name, "repo/x", "rev1", "w.bin", "q4", "abc", "Engine", "c0ffee", "laptop", api}

def reply() -> T.Call:
  T.Call{T.Reply{}, True{}, "Dear Bo.", Nil{}, 10n, 5n, 1n, "{}", "w-1"}

def judging(served: String) -> T.Call:
  T.Call{T.Judging{0n}, True{}, "", [870000n], 10n, 0n, 1n, "{}", served}

# The second model call answered as `served`.
def receipt(served: String) -> T.Store:
  T.Store{False{}, False{}, "English", "Ada", Nil{}, 1n, 0n, T.Sandbox{True{}, True{}, True{}}, Nil{}, card("Writer One", "w-1"), card("Judge Two", "j-2"), [reply(), judging(served)]}

law a_reference_to_nothing_writes_nothing:
  {Doc.render(receipt("j-2"), [Doc.ByAuthor{}, Doc.SaidLine{0n, 9n}]) == None{} : Maybe<&2, String>}

law model_text_is_the_receipts:
  {Doc.render(receipt("j-2"), [Doc.Said{0n}]) == Some{"Dear Bo."} : Maybe<&2, String>}

law the_language_is_the_authors_input:
  {Doc.resolve(receipt("j-2"), Doc.ByLanguage{}) == Some{"English"} : Maybe<&2, String>}

law a_text_naming_every_model_passes:
  {Doc.all_named(receipt("j-2"), Doc.calls(receipt("j-2")), "Writer One w-1 Judge Two j-2") == True{} : Bool}

law a_text_without_the_judge_fails:
  {Doc.all_named(receipt("j-2"), Doc.calls(receipt("j-2")), "Writer One w-1") == False{} : Bool}

law an_answer_from_another_model_fails:
  {Doc.all_named(receipt("x-9"), Doc.calls(receipt("x-9")), "Writer One w-1 Judge Two j-2 x-9") == False{} : Bool}

law the_statement_names_both_models:
  {String.contains(Maybe.default(&2, String, Doc.render(receipt("j-2"), Doc.statement(receipt("j-2"))), ""), "Writer One, Judge Two") == True{} : Bool}
