# Cases run as a native program (`bend cases.bend`): the paths that the laws do
# not reach, such as number formats, HTTP framing, decoding and a whole render.

import Base
import ./kernel/types.bend as T
import ./kernel/document.bend as D
import ./kernel/thread.bend as M
import ./kernel/gate.bend as K
import ./kernel/job.bend as B
import ./kernel/answers.bend as A
import ./kernel/http.bend as H
import ./kernel/receipt.bend as R
import ./kernel/prompts.bend as P
import ./kernel/mutants.bend as MCheck
import ./lib/json.bend as J
import ./lib/utf8.bend as U

def nats(values: List<&2, Nat>) -> String:
  match values:
    case Nil{}:
      ""
    case n <> rest:
      Nat.show(n) ++ "," ++ nats(rest)

def opt_nat(m: Maybe<&2, Nat>) -> String:
  match m:
    case Some{n}:
      Nat.show(n)
    case None{}:
      "none"

def opt_text(m: Maybe<&2, String>) -> String:
  match m:
    case Some{t}:
      t
    case None{}:
      "none"

def check(ok: Bool, name: String, got: String) -> IO(Nat):
  match ok:
    case True{}:
      do IO<Nat>:
        return 0n
    case False{}:
      do IO<Nat>:
        IO.print("FAIL " ++ name ++ ": " ++ got)
        return 1n

def same(+got: String, want: String, name: String) -> IO(Nat):
  check(String.eq(got, want), name, got)

def response_text(m: Maybe<&2, H.Response>) -> String:
  match m:
    case Some{H.Response{status, body}}:
      Nat.show(status) ++ " " ++ body
    case None{}:
      "none"

def bytes_of(chars: List<&2, Char>) -> List<&2, U32>:
  match chars:
    case Nil{}:
      Nil{}
    case Chr{c} <> rest:
      c <> bytes_of(rest)

# ASCII only: the cases below build replies from ASCII and raw UTF-8 bytes.
def ascii(s: String) -> List<&2, U32>:
  bytes_of(String.to_list(s))

def append(a: List<&2, U32>, b: List<&2, U32>) -> List<&2, U32>:
  List.append(&2, U32, a, b)

def chunked_reply() -> List<&2, U32>:
  append(ascii("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n2\r\n"),
  append([228, 184], append(ascii("\r\n4\r\n"),
  append([173, 230, 150, 135], ascii("\r\n0\r\n\r\n")))))

def length_reply() -> List<&2, U32>:
  ascii("HTTP/1.1 404 Not Found\r\nContent-Length: 4\r\n\r\ngone and more")

def short_reply() -> List<&2, U32>:
  ascii("HTTP/1.1 200 OK\r\nContent-Length: 10\r\n\r\ncut")

def chat_json() -> String:
  "{\"model\":\"m-1\",\"choices\":[{\"message\":{\"reasoning_content\":\"hidden\",\"content\":\"visible\"},\"finish_reason\":\"stop\"}],\"usage\":{\"prompt_tokens\":7,\"completion_tokens\":3}}"

def judged_json() -> String:
  "{\"model\":\"j-1\",\"answers\":{\"q0\":{\"type\":\"noul\",\"noul\":0.873},\"q1\":{\"type\":\"noul\",\"noul\":1}},\"usage\":{\"input_tokens\":5}}"

def chat_text(m: Maybe<&2, A.Chat>) -> String:
  match m:
    case Some{A.Chat{content, served, input, output, finish}}:
      content ++ " " ++ served ++ " " ++ Nat.show(input) ++ " " ++ Nat.show(output) ++ " " ++ finish
    case None{}:
      "none"

def chat_of(m: Maybe<&2, J.Json>) -> String:
  match m:
    case Some{x}:
      chat_text(A.chat(x))
    case None{}:
      "unparsed"

def judged_text(m: Maybe<&2, List<&2, Nat>>) -> String:
  match m:
    case Some{values}:
      nats(values)
    case None{}:
      "none"

def judged_of(m: Maybe<&2, J.Json>) -> String:
  match m:
    case Some{x}:
      judged_text(A.judged(x, 2n, "j-1"))
    case None{}:
      "unparsed"

def job_json(extra: String) -> String:
  "{\"invented\":true,\"language\":\"English\",\"author\":\"Ada\",\"choices\":[{\"field\":\"share\",\"value\":\"yes\"}],\"thread\":\"t.json\",\"sources\":[{\"file\":\"s.md\",\"cite\":\"c\",\"standard\":false,\"explain\":true}]," ++
  "\"writer\":{\"name\":\"W\",\"repo\":\"r\",\"revision\":\"v\",\"file\":\"f\",\"quantisation\":\"q\",\"engine\":\"e\",\"commit\":\"c\",\"machine\":\"m\",\"api_model\":\"a\",\"engine_dir\":\"/d\",\"binary\":\"/b\",\"binary_sha256\":\"0\",\"weights_dir\":\"/w\",\"weights_files\":[\"a\"],\"weights_sha256\":\"0\",\"port\":19001,\"server\":[\"--port\",\"{port}\",\"-m\",\"{weights}\"]}," ++
  "\"judge\":{\"name\":\"J\",\"repo\":\"r\",\"revision\":\"v\",\"file\":\"f\",\"quantisation\":\"q\",\"engine\":\"e\",\"commit\":\"c\",\"machine\":\"m\",\"api_model\":\"a\",\"engine_dir\":\"/d\",\"binary\":\"/b\",\"binary_sha256\":\"0\",\"weights_dir\":\"/w\",\"weights_files\":[\"a\"],\"weights_sha256\":\"0\",\"port\":19002,\"server\":[\"--model\",\"{weights_dir}\"]}," ++
  "\"audience\":{\"readers\":2,\"questions\":2},\"min_free_percent\":{\"writer\":25,\"judge\":25}" ++ extra ++ "}"

def job_text(r: Result<&2, &2, String, B.Job>) -> String:
  match r:
    case Fail{e}:
      e
    case Done{B.Job{invented, language, author, _, thread, _, _, _, readers, questions, _, _}}:
      "ok " ++ author ++ " " ++ thread ++ " " ++ Nat.show(readers) ++ " " ++ Nat.show(questions)

def job_of(m: Maybe<&2, J.Json>) -> String:
  match m:
    case Some{x}:
      job_text(B.decode(x))
    case None{}:
      "unparsed"

def thread_json() -> String:
  "{\"messages\":[{\"from\":\"a@example.org\",\"body\":\"first\",\"labels\":[\"SENT\"]},{\"message_id\":\"draft001\",\"from\":\"me@example.org\",\"body\":\"CANARY\"},{\"from\":\"b@example.org\",\"body\":\"second\",\"labels\":[\"INBOX\"]},{\"from\":\"me@example.org\",\"body\":\"CANARY two\",\"labels\":[\"DRAFT\"]}]}"

def thread_text(m: Maybe<&2, List<&2, M.Message>>) -> String:
  match m:
    case Some{+messages}:
      Nat.show(M.count_drafts(messages)) ++ " " ++ M.blocks(M.conversation(messages))
    case None{}:
      "none"

def thread_of(m: Maybe<&2, J.Json>) -> String:
  match m:
    case Some{x}:
      thread_text(M.decode(x))
    case None{}:
      "unparsed"

def sections() -> String:
  "# Top\n\nintro\n\n## One\n\n```sh\n# not a heading\n```\nkept\n\n## Two\n\ngone\n"

def card(name: String) -> T.Card:
  T.Card{name, "repo/x", "rev1", "w.bin", "q4", "abc", "Engine", "c0ffee", "laptop", "m"}

def call(purpose: T.Purpose, output: String, answers: List<&2, Nat>) -> T.Call:
  T.Call{purpose, True{}, output, answers, 10n, 5n, 1n, "{}", "m"}

def sample() -> T.Store:
  T.Store{True{}, False{}, "English", "Ada", [T.Choice{"share", "yes"}], 2n, 1n, T.Sandbox{True{}, True{}, True{}},
    [T.Source{"https://example.org/standard", "The work was primarily AI-generated.", True{}, False{}}, T.Source{"notes.md", "line one\nline two", False{}, True{}}],
    card("Writer One"), card("Judge Two"),
    [call(T.Reply{}, "Dear Bo,\nyes.\n", Nil{}), call(T.Readers{}, "1. a partner\n2) a funder\n", Nil{}), call(T.Questions{0n}, "- is it a draft?\n- who wrote it?\n", Nil{}), call(T.Explain{1n}, "These are notes.", Nil{}), call(T.Judging{0n}, "", [873000n, 120000n])]}

def rendered(m: Maybe<&2, String>) -> String:
  match m:
    case Some{t}:
      t
    case None{}:
      "REFUSED"

def has(+text: String, +part: String, name: String) -> IO(Nat):
  check(String.contains(text, part), name, "missing " ++ part ++ " in:\n" ++ text)

def round_trip(m: Maybe<&2, T.Store>) -> String:
  match m:
    case Some{+s}:
      rendered(D.render(s, D.disclosure(s, True{})))
    case None{}:
      "unreadable receipt"

def received_call(receipt: Maybe<&2, T.Store>) -> String:
  match receipt:
    case Some{T.Store{_, _, _, _, _, _, _, _, _, _, _, c <> Nil{}}}:
      nats(D.answers(c))
    case None{}:
      "refused"
    case _:
      "unexpected calls"

def received_answers(values: List<&2, Nat>) -> String:
  test = D.with_calls(sample(), [call(T.Judging{0n}, "", values)])
  received_call(R.decode(R.encode(test)))

def ps_lines() -> List<&2, String>:
  ["    1     0 /sbin/launchd", "   90     1 /Applications/Term.app/Contents/MacOS/term server", "  101    90 -zsh", "  102   101 /bin/sh -c ps", "  200     1 bun /opt/bin/omo", "  201   200 /bin/sh -c ps"]

def profile_text(m: Maybe<&2, String>) -> String:
  opt_text(m)

def caller_text(who: K.Caller) -> String:
  match who:
    case K.Agent{}:
      "agent"
    case K.Plain{}:
      "plain"
    case K.Unclear{}:
      "unclear"

def who_above(pid: Nat) -> String:
  caller_text(K.caller(Nil{}, K.ancestry(K.processes(ps_lines()), 16n, pid)))

def total(a: Nat, b: Nat) -> Nat:
  Nat.add(a, b)

def is_invalid_utf8(x: U.FileText) -> Bool:
  match x:
    case U.InvalidUtf8{}:
      True{}
    case _:
      False{}

def finish(+failed: Nat) -> IO(Unit):
  match failed:
    case 0n:
      IO.print("ALL CASES PASS (36)")
    case 1n+_:
      do IO<Unit>:
        IO.print(Nat.show(failed) ++ " CASES FAIL")
        IO.exit(1)

def main() -> IO(Unit):
  do IO<Unit>:
    n1 : Nat <- same(opt_nat(A.millionths("0.873")), "873000", "millionths")
    n2 : Nat <- same(opt_nat(A.millionths("1")) ++ " " ++ opt_nat(A.millionths("1.5")) ++ " " ++ opt_nat(A.millionths("1e-3")) ++ " " ++ opt_nat(A.millionths("")), "1000000 none 1000 none", "millionths edges")
    n3 : Nat <- same(response_text(H.response(chunked_reply())), "200 中文", "chunked utf-8 split across chunks")
    n4 : Nat <- same(response_text(H.response(length_reply())), "404 gone", "content-length")
    n5 : Nat <- same(response_text(H.response(short_reply())), "none", "short body")
    n6 : Nat <- same(chat_of(J.parse(chat_json())), "visible m-1 7 3 stop", "chat decode")
    n7 : Nat <- same(judged_of(J.parse(judged_json())), "873000,1000000,", "judged decode")
    n8 : Nat <- same(job_of(J.parse(job_json(""))), "ok Ada t.json 2 2", "job decode")
    n9 : Nat <- same(job_of(J.parse(job_json(",\"extra\":1"))), "job: unknown key or not an object in the job", "job unknown key")
    n10 : Nat <- same(thread_of(J.parse(thread_json())), "2 From: a@example.org\nDate: \nSubject: \n\n| first\n---\nFrom: b@example.org\nDate: \nSubject: \n\n| second\n---\n", "drafts excluded")
    n11 : Nat <- same(opt_text(B.section(sections(), "## One")), "## One\n\n```sh\n# not a heading\n```\nkept\n", "section under a heading")
    n12 : Nat <- same(opt_text(B.section(sections(), "## Missing")), "none", "missing heading")
    +store : T.Store = sample()
    +shown : String = rendered(D.render(store, D.disclosure(store, True{})))
    n13 : Nat <- has(shown, "AIA PAI Nc Hin Nr Writer One, Judge Two v1.0", "statement")
    n14 : Nat <- has(shown, "| a partner | is it a draft? |", "audience row")
    n15 : Nat <- has(shown, "| 0.87 |", "probability")
    n16 : Nat <- has(shown, "> The work was primarily AI-generated.", "quoted standard")
    n17 : Nat <- same(rendered(D.render(store, D.letter(store))), "Rehearsal on an invented example\n\nDear Bo,\nyes.\n", "letter")
    n18 : Nat <- same(round_trip(R.decode(R.encode(store))), shown, "receipt round trip")
    n19 : Nat <- same(who_above(102n), "plain", "plain ancestry")
    n20 : Nat <- same(who_above(201n), "agent", "agent ancestry")
    n23 : Nat <- same(who_above(999n), "unclear", "missing process")
    n24 : Nat <- same(opt_nat(A.millionths("9.9e-07")) ++ " " ++ opt_nat(A.millionths("1.0")) ++ " " ++ opt_nat(A.millionths("1.000001")), "0 1000000 none", "tiny and whole probabilities")
    n21 : Nat <- same(opt_nat(K.free_percent(["The system has 137438953472", "System-wide memory free percentage: 82%"])), "82", "free memory")
    n22 : Nat <- has(profile_text(K.profile("/opt/kami", "/tmp/out", [19001n])), "(allow network-outbound (remote ip \"localhost:19001\"))", "profile port")
    +failed : Nat = total(n1, total(n2, total(n3, total(n4, total(n5, total(n6, total(n7, total(n8, total(n9, total(n10, total(n11, total(n12, total(n13, total(n14, total(n15, total(n16, total(n17, total(n18, total(n19, total(n20, total(n21, total(n22, total(n23, n24)))))))))))))))))))))))
    good : Nat <- same(received_answers([0n, 1n, 999999n, 1000000n]), "0,1,999999,1000000,", "receipt integer millionths round trip")
    bad : Nat <- same(received_answers([0n, 1500000n]), "refused", "one bad probability rejects the receipt")
    dup_j : Nat <- same(job_of(J.parse(job_json(",\"invented\":false"))), "unparsed", "duplicate job json key refused")
    dup_t : Nat <- same(thread_of(J.parse("{\"messages\":[{\"from\":\"a\",\"body\":\"x\",\"draft\":false,\"draft\":true}]}")), "unparsed", "duplicate thread json key refused")
    zh_sec : Nat <- same(opt_text(B.section("\u{FEFF}## 規則\n\n~~~\n## 假標題\n~~~\n保留\n  ## 下一節\n略過\n", "## 規則")), "## 規則\n\n~~~\n## 假標題\n~~~\n保留", "chinese bom tilde and indented heading section")
    http_bad : Nat <- same(response_text(H.response(ascii("HTTP/1.1 200 OK\r\nContent-Length: 4:99\r\n\r\ngoneTRAIL"))), "none", "malformed content-length refused")
    http_ext : Nat <- same(response_text(H.response(ascii("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n2;x\nHI\r\nNO\r\n0\r\n\r\n"))), "none", "bare lf in chunk extension refused")
    http_big : Nat <- same(response_text(H.response(ascii("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n1000000000000\r\n0\r\n\r\n"))), "none", "oversized chunk header refused without crash")
    usage_fl : Nat <- same(chat_of(J.parse("{\"model\":\"m-1\",\"choices\":[{\"message\":{\"content\":\"你好\"},\"finish_reason\":\"stop\"}],\"usage\":{\"prompt_tokens\":11.0,\"completion_tokens\":2.2e1}}")), "你好 m-1 11 22 stop", "integral float usage and chinese content")
    expl_q : Nat <- has(shown, "> These are notes.", "background explanation is quoted")
    mut_bad : Nat <- check(Maybe.is_none(&2, List<&2, MCheck.Mutation>, MCheck.decode_manifest(J.parse("{\"format\":\"v1\",\"mutations\":[{\"name\":\"x\"}]}"))), "malformed mutant manifest refused", "accepted")
    utf8_bad : Nat <- check(is_invalid_utf8(U.decode_file([255], 10)), "invalid utf8 refused", "accepted")
    finish(total(failed, total(good, total(bad, total(dup_j, total(dup_t, total(zh_sec, total(http_bad, total(http_ext, total(http_big, total(usage_fl, total(expl_q, total(mut_bad, utf8_bad)))))))))))))
