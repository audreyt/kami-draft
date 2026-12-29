---
name: kami-draft
description: Use when someone wants a reply to an email thread with an AI attribution disclosure written only by their local models, or wants such a receipt checked.
---

# kami-draft: a reply and its attribution, from local models only

The point of this tool is that no cloud model writes or reads the letter. You are probably a cloud model. So:

- **Never run `kami-draft run` or `seal`.** Leave both to the person in a plain terminal. Do not try to bypass the agent checks.
- **Never open the outputs of a real run.** The thread snapshot includes drafts. Requests in the receipt can contain the filtered conversation, author choices, letter, disclosure and sources. Keep snapshots, receipts and logs private.
- **Never write a sentence of the letter or the disclosure** into a job file, a source or a choice. Choices are plain fields (`share_working_draft: yes`), not prose.

## Preparing a job

1. Copy all of `example/` to a new directory so relative paths work. Use invented data for practice. The program reads and saves the entire thread, then excludes marked drafts from the conversation. Omit drafts if they must not be read or saved. HTML cleanup is partial.
2. Choose only sources the person is willing to show recipients. A source can quote a whole file or one section. A hard link to the thread fails, but a separate copy can expose private mail. Check any custom AIA lines against the review status.
3. Record the person's decision as `choices`. Ask them if it is unclear; do not guess.
4. Set the model paths and sha256 sums. `server` holds the server's arguments only, names the weights as `{weights}` or `{weights_dir}` and holds no path.
5. `./kami-draft check practice/job.json` prints counts, model names and machine status. Read both model lines: `MISSING` can accompany exit 0. It checks only the first weights file for readability, not hashes.
6. Use `./kami-draft rehearse practice/job.json rehearsal-out` only on invented input (`"invented": true`) in a new output directory. Failed calls may have no saved answer.
7. Have the person prepare private inputs separately, set `"invented": false` and use a different, nonexistent output directory in a plain terminal:

```sh
./kami-draft run /path/to/job.json /path/to/new-output-directory
```

## Checking

- Have the person run `./kami-draft verify OUTDIR` to compare the files with the receipt. It does not authenticate the receipt. The AIA statement lists model names; the detailed lines include API ids. Only the person can confirm review and approval.
- `bend check.bend` proves the laws and checks the wrong programs. Run it after any change to `kernel/`, `LAWS.bend` or `PROOF.bend`. Never weaken a law to let a change pass.
