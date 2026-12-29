# kami-draft

**Every passage has a source.**

kami-draft writes one reply to an email thread, plus an AI attribution disclosure for it, using models on your computer. It writes a receipt that anyone can check. It does not send email.

The program is written in [Bend](https://bend-lang.com). Its proofs cover decisions in the kernel. File access, sandbox enforcement and process control need runtime checks.

## What you get

The three main files in a new run directory are:

- `letter.md`: the reply.
- `disclosure.md`: an [AI Attribution 1.0](https://aiattribution.github.io/) statement, then a record of model calls, weight hashes, engines, author input, a reader simulation with judge probabilities, quoted background sources and any requested explanations.
- `receipt.json`: the requests recorded so far, acceptance flags, decoded writer text and judge probabilities. An unusable writer reply can still have text. A missing or malformed response, an HTTP error or a failed judgement can leave a rejected call with no answer. The receipt is not a log of raw responses. `kami-draft verify` renders it again and compares the result with the two files, byte for byte.

Keep the run directory private. `thread.snapshot.json` includes drafts; `job.snapshot.json` includes local paths. The receipt contains the filtered conversation inside requests, author choices and quoted sources. Check the quotes and model text before sharing `letter.md` or `disclosure.md`.

## Try it in one command, without any model

On macOS, install [Bend 2.0.41](https://bend-lang.com/) and clang 14 or later (Xcode Command Line Tools). Run this from the repository root with `example/out` absent:

```sh
bend main.bend -o kami-draft && ./kami-draft replay example/receipt.json example/out
```

Read `example/out/disclosure.md`. The repair café thread has three sent messages and a marked draft. The program reads all four but uses only the three sent messages in the conversation. `example/receipt.json` is an offline replay fixture, not evidence of a fresh model run.

The fixture retains the first four writer responses from an earlier invented rehearsal. The explanation repeats the updated source notes. The two judge requests use the rebuilt disclosure; their probabilities are sample values from the earlier fixture, not new measurements. These three simulated calls have zero token counts and timings. The engine revisions and sandbox flags illustrate the receipt format.

## Run it with your own models

The job file names two local model servers. The example job uses:

| Role | Engine | Weights |
|---|---|---|
| writer | [DwarfStar](https://github.com/antirez/ds4) (`antirez/ds4`) | [`antirez/mistral-5-nano-gguf`](https://huggingface.co/antirez/mistral-5-nano-gguf), MXFP4, for a Mac with 128 GB |
| judge | Bison, from [BisonFold at `4d2a73ca`](https://github.com/audreyt/bisonfold/tree/4d2a73ca8369c6a209918fe82a27b9d1861bd5c4) | [`pratikgx/bison-1-MLX-4bit`](https://huggingface.co/pratikgx/bison-1-MLX-4bit) |

Copy **all of `example/`** into a new directory. The paths to `thread.json` and `sources/` are relative to `job.json`. Keep the rehearsal inputs invented.

```sh
cp -R example practice
```

In `practice/job.json`, set the engine and weights paths, the actual engine revisions and the SHA-256 sums (`openssl dgst -sha256 -r FILE`). Replace both all-zero binary hashes. For multiple weight files, hash the list of `<sha256>  <name>` lines in the order given, with two spaces and a newline after each name. `server` lists arguments only: use `{weights}` or `{weights_dir}` and no literal path. The program hashes the binary and weights before starting either server.

```sh
./kami-draft check practice/job.json
./kami-draft rehearse practice/job.json rehearsal-out
./kami-draft verify rehearsal-out
```

`check` reads the inputs and prints counts, model names, engine and first weight file readability, port status, memory and caller status. It can print `MISSING` and exit 0. Inspect those lines; this command neither checks hashes nor starts a model.

For your own thread, copy `practice/` to a new private directory outside version control, such as `$HOME/kami-private/`. Replace the inputs and set `"invented": false`. Run these commands in a plain terminal. Each `replay`, `rehearse` or `run` needs a new output directory that does not yet exist.

```sh
./kami-draft check "$HOME/kami-private/job.json"
./kami-draft run "$HOME/kami-private/job.json" "$HOME/kami-private/reply-out"
./kami-draft verify "$HOME/kami-private/reply-out"
# Only after you review and approve both files:
./kami-draft seal "$HOME/kami-private/reply-out"
./kami-draft verify "$HOME/kami-private/reply-out"
```

`run` refuses a caller it recognizes as a coding agent, or an incomplete process chain. It checks known environment variables and process names. An unrecognized agent could still see the output, so use a plain terminal.

### What a run does

1. Reads the job and the whole thread. Before reading each source it compares file identities with `/bin/test -ef`, so another name for the thread (including a hard link) fails. A separate copy is a different file: keep private text out of sources and leave the inputs unchanged during the run. The program saves the full thread, then filters out marked drafts when it builds the conversation from the snapshot.
2. Hashes engines and weights against the job.
3. Tests sandbox profiles at runtime with `sandbox-exec`. The probes try one outside address and an unlisted loopback port. The model-step probe also checks the configured writer port.
4. Checks memory and port availability for each server, writer first and judge second. After launch it checks the advertised model and listener process tree. After each phase it signals the processes identified from a process snapshot and checks for survivors. A watchdog attempts to stop the server if the parent dies. These checks cannot guarantee cleanup after a crash.
5. Renders the files under a profile that denies network access and verifies the result.

## The job file

```json
{
  "invented": false,
  "language": "English",
  "author": "Your name",
  "choices": [{ "field": "share_working_draft", "value": "yes" }],
  "thread": "thread.json",
  "sources": [{ "file": "sources/x.md", "cite": "https://…", "section": "## Heading", "standard": false, "explain": true }],
  "writer": { "…": "see example/job.json" },
  "judge": { "…": "see example/job.json" },
  "audience": { "readers": 2, "questions": 3 },
  "min_free_percent": { "writer": 25, "judge": 25 }
}
```

- `choices` are your decision, as plain fields. No sentence of yours is needed.
- `thread.json` is `{"messages": [...]}` with `from`, `body`, and optionally `message_id`, `sent_at`, `subject`, `labels`, `draft`. A message is a draft if `draft` is true, a label is `DRAFT` or its id starts with `draft`. The decoder treats missing or null markers as absent and refuses other wrong types.
- HTML cleanup is partial. The trimmed body must start with a [recognized prefix](kernel/html.bend) and contain `</`. For example, `<b>Hi</b>` becomes `Hi`, but `<em>Hi</em>` and `Type <b>Hi</b>` pass through unchanged. This is not a browser or a sanitizer. Supply plain text if the exact content matters.
- A source is a whole file or the part under `section` up to the next heading. The heading must appear exactly once. For background sources, `explain` asks the writer for an explanation. `standard` sources appear under the statement. Put each AIA review alternative on its own line as in [standard.md](example/sources/standard.md). The renderer omits the contrary English review line and never invents a missing quote. Check any custom wording yourself.
- Unknown keys in the job and its configuration objects are refused.

## What the laws promise

[`LAWS.bend`](LAWS.bend) states them in comments and types; [`PROOF.bend`](PROOF.bend) proves them.

- **Provenance.** A document is a list of references, and no reference can carry text. Each reference reads its own field of the receipt: a model's output, a fact, your input, a quoted source or a label from [one table](kernel/labels.bend). Whatever is rendered is exactly what its references stand for, and one reference that stands for nothing refuses the whole document.
- **Model names and ids.** The AIA statement lists model names. The detailed model lines give the configured API ids. The program rejects answers under a different id.
- **Review.** The statement takes its review status from the receipt. `seal` records your review and approval. The example quotes only the corresponding AIA review sentence.
- **Drafts.** The conversation excludes marked drafts and preserves the order of the other messages. This says nothing about copies in quoted history or other inputs.
- **Mail bodies.** Bodies outside the HTML recognizer pass through unchanged. Specific examples check tag removal, entities and quoted history.
- **Mail is data.** No instruction to the writer depends on the text of a message or a source: quoted material goes only into the user message, where it cannot close its block, and in a quote no carriage return leaves the quote. (The judge is asked the questions that the writer drew up, and it can only answer with probabilities.)
- **Writer replies.** The decoder selects `message.content`, not `reasoning_content`, and rejects text cut off at the token limit.
- **Gates.** Given the caller classification, probe results and process table, the rules decide whether a step may run and which processes belong to the server. The laws cover these decisions and the construction of launch arguments. The OS observations and effects are runtime checks.
- **Probabilities.** The judge returns fractions between 0 and 1. The receipt stores integer millionths from 0 through 1,000,000. Both decoders reject values above one.

`kami-draft labels` prints the fixed output labels. `kami-draft prompts` shows instruction templates and example block formatting, not the actual requests.

## What it does not promise

- That a model wrote something true, kind or good. Read it before you send it.
- That text in a message cannot sway what a model writes: it is quoted and never an instruction, but the model reads it.
- That the effects are correct: `main.bend` and `io/` are Bend and type-checked, but files, processes and sockets are not proved. `verify` checks the outputs against the receipt.
- That everything a server loads is hashed: the engine binary and the weight files are; libraries, tokenizers and settings beside them are not.
- That stripped text matches what a browser displays. Markup and hidden text may reach a model.
- That a receipt is honest: whoever can edit the files can edit the receipt too.

The proportion in the statement counts the characters of the accepted model outputs against your name and choices.

Runtime dependencies include the model weights and engines, the Bend compiler and runtime, macOS `sandbox-exec`, `openssl`, `ps`, `lsof`, `memory_pressure`, `kill`, `mv`, `realpath`, `mkdir`, `test` and `sh`. See [the server launcher and watchdog](io/server.bend).

## Verify

For `bend check.bend` you also need Lean **4.34.0** (elan toolchain `leanprover/lean4:v4.34.0`) to build the BendTT kernel on first use, or set `BENDTT` to the absolute path of a compatible, already built `bendtt` executable. An empty `HOME` has no cached kernel. Keep `clang` on `PATH` for the native builds.

```sh
bend check.bend
```

The command checks the proofs with BendTT (`bend PROOF.bend --verdict`), runs native cases and verifies a replay of the shipped example. It tests a hard link against a separate copy, checks the example sources and BisonFold revision against the receipt, and checks the third-party attribution and Apache license digest with `openssl`. Each mutation in `mutants/mutations.json` must type-check and then fail a proof. The open law files are statements; check `PROOF.bend` for the proofs.

With [bend2rattle](https://github.com/audreyt/bend2rattle) 0.6.0 (`b2r`) and its AnTT prover installed, `check.bend` also runs `b2r verify --release` on four units: gates, draft filtering, document references and names, and receipt probability decoding. AnTT proves concrete cases on translated definitions and must refute a specified law for each mutation in `b2r/mutants/`. The probability unit uses `--require-core`. The three larger units allow reader fallback. These checks do not replace the general BendTT proofs. Without `b2r` the command reports a skip. Set `KAMI_DRAFT_PROOFS` to a new directory outside the repository to keep the four verification receipts.

To compare six integer probability cases across native Bend, Wasm and Rust, install Rust with the `wasm32-unknown-unknown` target and use a new receipt path:

```sh
b2r verify kernel/probability.bend --laws b2r/receipt.bend --proof antt \
  --mutations b2r/mutants/receipt --workers 2 --release --require-core \
  --compare native,wasm,rust --cases b2r/cases.json \
  --compare-harness b2r/probe.bend --receipt receipt-proof.json
```

This tests the integer bound after parsing, not equivalence of the binaries.

Bend 2.0.41 note: a program like `check.bend` that walks large strings in a loop can fault in `bend FILE.bend` run mode; the compiled binary does not, so `check.bend` compiles itself first.

## Layout

| Path | What |
|---|---|
| `kernel/` | every decision: decoding, HTML to text, the document and its disclosure, gates, prompts, requests, receipts, HTTP framing |
| `LAWS.bend`, `PROOF.bend` | the laws and their proofs |
| `main.bend`, `io/` | the shell: commands, files, processes, sockets |
| `lib/` | JSON and UTF-8, copied from BisonFold (CC0) |
| `check.bend`, `cases.bend`, `mutants/`, `b2r/` | verification |
| `example/` | the invented job, its sources and its receipt |

## Who wrote the code

The original development session used Claude Sonnet 5.6 (`claude-sonnet-5-6`) in omo. GPT-6.2 Astra (`gpt-6.2-astra`) reviewed the code, and GPT-6.3 Astra (`gpt-6.3-astra`) made the pre-publication fixes. These are coding credits. The writer and judge in a job are separate local models.

## License

Original kami-draft work: [CC0 1.0](LICENSE). The AI Attribution Toolkit excerpts in the example, receipt, code and tests remain under [Apache-2.0](LICENSES/Apache-2.0.txt). See [third-party sources and scope](THIRD_PARTY.md). Other quoted material retains its own terms.
