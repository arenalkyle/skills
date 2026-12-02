# Evidence and claims

Shared by `/grill-the-plan`, `/planning` and `/implement`. Every finding, verdict, dispute and review item that rests on a file uses this format, so a reviewer can open the exact lines and `plan-lint` can test the quote mechanically.

## Evidence format

A citation in backticks, `path:Lstart-end` (or `path:Ln` for one line), with the path relative to the workspace root and its extension included. Under it, the exact lines, verbatim, each prefixed with `> `:

```markdown
**Evidence:** `docs/engineering/typescript/code.md:L30-31`
> - Each app has `src/`, with one folder per feature, `src/<feature>/`, and an optional top-level `src/common/` (STR-3).
```

Quote only the lines you rely on. For command output, give the command in backticks and its output in a fenced block instead.

## plan-lint

`${CLAUDE_SKILL_DIR}/../planning/scripts/plan-lint` makes the rules in this file and layout.md mechanical. Every problem prints as `CODE path:line: message -- fix: ...`.
- `plan-lint <plan-dir> <root>` checks a whole plan folder.
- `plan-lint file <report.md> <root>` checks one report.
- `--fix-lines` re-anchors a citation whose quote has moved.

It checks:
- **Evidence:** citation format, verbatim quotes at the cited lines, stale quotes, quote length.
- **Structure:** claim, decision, sub-plan and STATUS structure; allowed states; the PLAN.md table against the sub-plan files.
- **Factual findings:** each statement in `findings/` cites evidence or a claim.
- **Size:** word caps per document, and placeholder text.

**Every agent runs it on what it wrote and reports only when it passes.** The orchestrator reruns it before accepting a report, and rejects any report that fails. Because plan-lint re-reads every quote on each run, a stale fact fails the lint instead of sitting in the plan.

## Claims ledger (`findings/CLAIMS.md`)

Every fact a plan rests on, one block each:

```markdown
### C-NNN · unverified | confirmed | refuted | unclear | judgment
**Claim:** one checkable sentence ("`FINDING_CHECKS` maps a name to `(dir: string) => Finding[]`").
**Needed by:** decision NNN, SPEC R-n, SP-NN.
**Evidence:** `path:Lstart-end`
> verbatim lines
**Note:** for refuted or unclear, what the source actually says.
```

- A claim is **checkable** when a file read or a command settles it: something exists, a line says X, a command prints Y, nothing else references Z. Phrase claims that way.
- A **judgment** ("this design is simplest") is not sent to verifiers; it goes back to grilling or review.
- A claim stays `unverified` until it has evidence that passes `plan-lint`.

## Verification sweep

1. Group the `unverified` claims by area (the same files or the same command) into batches of 5-8.
2. Dispatch one Haiku verifier per batch, in parallel. Its brief:
   - the claims, verbatim;
   - the workspace root;
   - this file's "Evidence format";
   - "Change nothing except your own output file, `findings/verify-<batch>.md`. In it, write one claim block per claim in the ledger format, with your verdict (`confirmed`, `refuted` or `unclear`) and evidence. Quote what the source says, even when it refutes the claim. Run `plan-lint file findings/verify-<batch>.md <root>` and fix every error before you report."
3. Copy the verdicts into CLAIMS.md, delete the batch files, and run `plan-lint` on the plan folder. Re-dispatch each failed entry once to a fresh verifier. If it fails again, mark it `unclear`.
4. Recheck every `refuted` verdict yourself by opening the cited lines.
5. A `refuted` or `unclear` claim reopens every decision listed in its **Needed by**.

Done when no `unverified` claim remains and every reopened decision has been re-decided.
