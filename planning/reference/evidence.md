# Evidence and claims

Shared by `/grill-the-plan`, `/planning` and `/implement`. Every finding, verdict, dispute and review item that rests on a file uses this format, so a reviewer can open the exact lines and `check-evidence.sh` can test the quote mechanically.

## Evidence format

A citation in backticks, `path:Lstart-end` (or `path:Ln` for one line), with the path relative to the workspace root and its extension included. Under it, the exact lines, verbatim, each prefixed with `> `:

```markdown
**Evidence:** `docs/engineering/typescript/code.md:L30-31`
> - Each app has `src/`, with one folder per feature, `src/<feature>/`, and an optional top-level `src/common/` (STR-3).
```

Quote only the lines you rely on. For command output, give the command in backticks and its output in a fenced block instead.

`${CLAUDE_SKILL_DIR}/../planning/scripts/check-evidence.sh <file.md> <workspace root>` exits 1 when a quote is not at its cited lines, a range is out of bounds, or a file is missing. A finding whose evidence fails the check is rejected.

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
- A claim stays `unverified` until it has evidence that passes `check-evidence.sh`.

## Verification sweep

1. Group the `unverified` claims by area (the same files or the same command) into batches of 5-8.
2. Dispatch one Haiku verifier per batch, in parallel. Its brief:
   - the claims, verbatim;
   - the workspace root;
   - this file's "Evidence format";
   - "Read-only. For each claim, return a verdict (`confirmed`, `refuted` or `unclear`) with evidence. Quote what the source says, even when it refutes the claim. Never edit files."
3. Write the verdicts into CLAIMS.md, then run `check-evidence.sh`. Re-dispatch each failed entry once to a fresh verifier. If it fails again, mark it `unclear`.
4. Recheck every `refuted` verdict yourself by opening the cited lines.
5. A `refuted` or `unclear` claim reopens every decision listed in its **Needed by**.

Done when no `unverified` claim remains and every reopened decision has been re-decided.
