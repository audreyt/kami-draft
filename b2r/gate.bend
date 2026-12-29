# A second check of "who may start" and "only what we started is stopped", on
# concrete cases, by bend2rattle (see drafts.bend). Each wrong program in
# mutants/gate must be refuted. Universal forms: ../LAWS.bend.

import Base
import ../kernel/gate.bend as Gate

law a_thread_alias_is_refused:
  {Gate.source_allowed(0n) == False{} : Bool}

law a_distinct_source_is_allowed:
  {Gate.source_allowed(1n) == True{} : Bool}

law a_test_error_is_refused:
  {Gate.source_allowed(2n) == False{} : Bool}

# launchd, a stranger's server, our server and what it forked.
def procs() -> List<&2, Gate.Proc>:
  [Gate.Proc{1n, 0n, "/sbin/launchd"}, Gate.Proc{90n, 1n, "other-server"}, Gate.Proc{101n, 1n, "bison"}, Gate.Proc{102n, 101n, "bison-muscle"}]

law a_marked_session_is_an_agent:
  {Gate.caller(["CLAUDECODE"], Some{["-zsh"]}) == Gate.Agent{} : Gate.Caller}

law an_agent_above_is_seen:
  {Gate.caller(Nil{}, Some{["bun /opt/tools/omo --x"]}) == Gate.Agent{} : Gate.Caller}

law a_plain_terminal_is_plain:
  {Gate.caller(["HOME"], Some{["-zsh"]}) == Gate.Plain{} : Gate.Caller}

law a_broken_chain_is_unclear:
  {Gate.caller(Nil{}, None{}) == Gate.Unclear{} : Gate.Caller}

law an_agent_is_refused:
  {Gate.gate(True{}, False{}, Gate.Agent{}) == Gate.AgentSession{} : Gate.Verdict}

law an_unclear_caller_is_refused:
  {Gate.gate(True{}, False{}, Gate.Unclear{}) == Gate.UnknownCaller{} : Gate.Verdict}

law a_process_number_is_ours:
  {Gate.own_pid("4321") == Some{"4321"} : Maybe<&2, String>}

law zero_is_never_stopped:
  {Gate.own_pid("0") == None{} : Maybe<&2, String>}

law minus_one_is_never_stopped:
  {Gate.own_pid("-1") == None{} : Maybe<&2, String>}

law a_strangers_listener_is_not_ours:
  {Gate.owned(procs(), [90n], 101n) == False{} : Bool}

law our_childs_listener_is_ours:
  {Gate.owned(procs(), [102n], 101n) == True{} : Bool}

law only_our_tree_is_stopped:
  {Gate.tree(procs(), procs(), 101n) == [101n, 102n] : List<&2, Nat>}
