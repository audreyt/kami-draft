# The exact bytes sent to a model server.

import Base
import ../lib/json.bend as J
import ./jget.bend as G
import ./prompts.bend as P

# A first try without sampling, then two warmer ones if the text is refused.
def temperatures() -> List<&2, String>:
  ["0", "0.3", "0.7"]

def message(role: String, content: String) -> J.Json:
  G.object([G.Entry{"role", G.str(role)}, G.Entry{"content", G.str(content)}])

# An OpenAI-style chat request with room for the model's reasoning.
def chat(model: String, +prompt: P.Prompt, temperature: String) -> String:
  J.write(G.object([G.Entry{"model", G.str(model)}, G.Entry{"messages", G.array([message("system", P.system_of(prompt)), message("user", P.user_of(prompt))])}, G.Entry{"max_tokens", G.num(8192n)}, G.Entry{"temperature", J.JNumber{temperature}}, G.Entry{"stream", G.truth(False{})}]), "")

def question(q: String) -> J.Json:
  G.object([G.Entry{"type", G.str("noul")}, G.Entry{"instructions", G.str(P.judge_instruction(q))}])

def questions(list: List<&2, String>, +i: Nat) -> List<&2, G.Entry>:
  match list:
    case Nil{}:
      Nil{}
    case q <> rest:
      G.Entry{"q" ++ Nat.show(i), question(q)} <> questions(rest, 1n+i)

# A System One request: one yes/no judgement for each question.
def judge(state: String, list: List<&2, String>) -> String:
  J.write(G.object([G.Entry{"state", G.str(state)}, G.Entry{"questions", G.object(questions(list, 0n))}]), "")
