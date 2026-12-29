# Standard sub-plan sections

Planning copies this file into a plan folder as `STANDARD.md`. A sub-plan section whose whole body is `Standard.` means the text below.

## Gate
Write the sub-plan's tests first, with the exact values in Tests, and see each fail on an assertion or because the feature is missing (an unknown CLI flag exits), never on a typo, import or syntax error; tests marked `Red: passes` in `tests/TEST-PLAN.md` are exempt. Then make them pass. Run the commands under `## Gates` in `PLAN.md` that cover the files you changed; the full set runs once, at landing.

## Report
In your caller's form, if it gave one; otherwise at most 10 lines, plus one per test or failure: each test's result, the command run, the files changed, and guesses made. Save anything a later sub-plan needs to `findings/SP-NN-notes.md`, at most 10 lines.

## Stop and report when
- A test's expected value looks wrong, or the spec and this sub-plan disagree. Don't change the value; cite both.
- A file, signature or setting this sub-plan consumes does not exist.
- Two attempts at the same step failed.
