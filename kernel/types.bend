# The shapes the kernel and the shell hand around. Data only, no decisions.

import Base

type Role is Data:
  Writer{}
  Judge{}

# Why a model was called. Every call in a receipt has one.
type Purpose is Data:
  Reply{}
  Readers{}
  Questions{reader: Nat}
  Explain{source: Nat}
  Judging{reader: Nat}

# One model call as the receipt keeps it. `answers` are probabilities in
# millionths, one for each question of a judging call. `request` is what was
# sent and `served` the model id the server answered with.
type Call is Data:
  Call{purpose: Purpose, accepted: Bool, output: String, answers: List<&2, Nat>, input_tokens: Nat, output_tokens: Nat, millis: Nat, request: String, served: String}

# What is known about one model, the engine that ran it and the machine it ran
# on. `api` is the id the server is asked for and must answer with.
type Card is Data:
  Card{name: String, repo: String, revision: String, file: String, quantisation: String, sha256: String, engine: String, commit: String, machine: String, api: String}

# A quoted source. `standard` sources explain the attribution statement;
# the others are background, explained by the writer when `explain` is set.
type Source is Data:
  Source{cite: String, text: String, standard: Bool, explain: Bool}

# One fact the author gives as input, as a plain field.
type Choice is Data:
  Choice{field: String, value: String}

# What the probe inside the sandbox saw.
type Sandbox is Data:
  Sandbox{outside_denied: Bool, loopback_allowed: Bool, other_denied: Bool}

# Everything the output can be made of.
type Store is Data:
  Store{rehearsal: Bool, reviewed: Bool, language: String, author: String, choices: List<&2, Choice>, messages: Nat, drafts: Nat, sandbox: Sandbox, sources: List<&2, Source>, writer: Card, judge: Card, calls: List<&2, Call>}
