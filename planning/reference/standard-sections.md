# Standard sub-plan sections

Planning copies this file into the plan folder as `STANDARD.md`. A sub-plan section whose whole body is `Standard.` means the text below, with `SP-NN` as that sub-plan's id. A sub-plan that needs something different writes its own section instead.

## Gate
`node <plan>/scripts/gate.ts SP-NN green` from the checkout root of the sub-plan's `repo`. A batch row runs `node gate.ts SP-NN green <row>`. Green is the line `GATE PASS SP-NN green` and exit code 0.

## Report
Report the gate output tail, the files you changed, and any guesses you made. Don't commit, and leave `status` to the orchestrator.

## Stop and report when
- A locked test looks wrong. Write `findings/DISPUTE-SP-NN-<n>.md`, citing the test and the spec in the evidence format (`path:Lstart-end` plus the verbatim lines), with: the failing gate output, the smallest input that shows it, the value the test asserts, the value the spec gives and how it follows from the spec. Finish every other test, then report `blocked`.
- The spec and this sub-plan disagree: the same file, titled `Plan conflict`, then report `blocked`.
- After about 30 tool calls, or two failed attempts at the same step: write the handoff (done, half-done, root causes, what's left, gate state), report.
