# The letter being answered. A thread is JSON {"messages": [{"message_id"?,
# "from", "to"?, "sent_at"?, "subject"?, "body", "labels"?, "draft"?}]}.
# Decoding includes drafts. Only conversation filters them out of the mail block.

import Base
import ../lib/json.bend as J
import ./jget.bend as G
import ./html.bend as H
import ./lines.bend as N

type Message is Data:
  Message{id: String, from: String, date: String, subject: String, body: String, labels: List<&2, String>, draft: Bool}

def is_draft(m: Message) -> Bool:
  match m:
    case Message{id, _, _, _, _, labels, draft}:
      Bool.or(draft, Bool.or(G.member(labels, "DRAFT"), String.starts_with(id, "draft")))

def keep_sent(draft: Bool, m: Message, rest: List<&2, Message>) -> List<&2, Message>:
  match draft:
    case True{}:
      rest
    case False{}:
      m <> rest

# The messages that were sent, in order.
def conversation(messages: List<&2, Message>) -> List<&2, Message>:
  match messages:
    case Nil{}:
      Nil{}
    case +m <> rest:
      keep_sent(is_draft(m), m, conversation(rest))

def text_or(m: Maybe<&2, J.Json>, other: String) -> String:
  match m:
    case Some{J.JText{t}}:
      t
    case _:
      other

# A message needs a sender and a body. An id, labels or draft flag of the wrong
# type refuses the thread: a misread one could let a draft through.
def message_from(unique: Bool, from: Maybe<&2, String>, body: Maybe<&2, String>, id: Maybe<&2, String>, labels: Maybe<&2, List<&2, String>>, draft: Maybe<&2, Bool>, +x: J.Json) -> Maybe<&2, Message>:
  match unique from body id labels draft:
    case True{} Some{f} Some{b} Some{i} Some{l} Some{d}:
      Some{Message{i, f, text_or(G.get(x, "sent_at"), ""), text_or(G.get(x, "subject"), ""), b, l, d}}
    case _ _ _ _ _ _:
      None{}

def message(+x: J.Json) -> Maybe<&2, Message>:
  message_from(G.unique_object(x), G.text(G.get(x, "from")), G.text(G.get(x, "body")), G.optional_text(G.get(x, "message_id")), G.optional_texts(G.get(x, "labels")), G.optional_flag(G.get(x, "draft")), x)

def add_message(m: Maybe<&2, Message>, rest: Maybe<&2, List<&2, Message>>) -> Maybe<&2, List<&2, Message>>:
  match m rest:
    case Some{x} Some{xs}:
      Some{x <> xs}
    case _ _:
      None{}

def all_messages(values: List<&2, J.Json>) -> Maybe<&2, List<&2, Message>>:
  match values:
    case Nil{}:
      Some{Nil{}}
    case v <> rest:
      add_message(message(v), all_messages(rest))

def decode_list(m: Maybe<&2, List<&2, J.Json>>) -> Maybe<&2, List<&2, Message>>:
  match m:
    case Some{values}:
      all_messages(values)
    case None{}:
      None{}

def decode_checked(ok: Bool, x: J.Json) -> Maybe<&2, List<&2, Message>>:
  match ok:
    case True{}:
      decode_list(G.list(G.get(x, "messages")))
    case False{}:
      None{}

def decode(+x: J.Json) -> Maybe<&2, List<&2, Message>>:
  decode_checked(G.unique_object(x), x)

def count_drafts(messages: List<&2, Message>) -> Nat:
  match messages:
    case Nil{}:
      0n
    case m <> rest:
      Nat.add(Bool.pick(Nat, is_draft(m), 1n, 0n), count_drafts(rest))

def safe_header(s: String) -> String:
  N.single_line(s)

def prefix_bar(lines: List<&2, String>) -> List<&2, String>:
  match lines:
    case Nil{}:
      Nil{}
    case line <> rest:
      ("| " ++ line) <> prefix_bar(rest)

def safe_body(body: String) -> String:
  String.join(prefix_bar(String.lines(N.unix(body))), "\n")

def all_bar_prefixed(lines: List<&2, String>) -> Bool:
  match lines:
    case Nil{}:
      True{}
    case line <> rest:
      Bool.and(String.starts_with(line, "| "), all_bar_prefixed(rest))

# The block of quoted mail that a model reads as data.
def block(m: Message) -> String:
  match m:
    case Message{_, from, date, subject, body, _, _}:
      "From: " ++ safe_header(from) ++ "\nDate: " ++ safe_header(date) ++ "\nSubject: " ++ safe_header(subject) ++ "\n\n" ++ safe_body(H.visible(body)) ++ "\n"

def blocks(messages: List<&2, Message>) -> String:
  match messages:
    case Nil{}:
      ""
    case m <> rest:
      block(m) ++ "---\n" ++ blocks(rest)
