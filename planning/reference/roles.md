# Roles, models and test integrity

Shared by `/grill-the-plan`, `/planning` and `/implement`. Pass `model` on every Agent call. Every finding, verdict, dispute and review item that rests on a file uses the evidence format in [evidence.md](evidence.md); the orchestrator runs `plan-lint` on it and rejects items that fail. The models are Opus, Sonnet and Haiku. Gate, lock and branch mechanics live in [layout.md](layout.md).

## Who does what

| Role | Model | Owns | Never |
|---|---|---|---|
| Griller, planner | Opus | decisions, SPEC.md, PLAN.md, sub-plans, TEST-PLAN.md, formula values, Review Focus and holdout bodies | writes production code |
| Orchestrator | the session model (Sonnet is enough) | dispatch, locks, allow list, fingerprints, gate runs, status, tickets | writes tests; writes production code unless the plan is native and the repo allows it |
| Cold reader | Haiku | reads the riskiest Haiku sub-plan as a fresh implementer would and lists every guess | edits the plan |
| Test author | Sonnet; Opus for concurrency and security | the project's required first commit, if any; visible tests, stubs, the red commit, `findings/SP-NN-guesses.md`, any extra test files it added (reported for the Lock set) | writes implementation bodies |
| Implementer | the sub-plan's `model`: Haiku for contained work; Sonnet for cross-cutting work, UI interaction, shared state, or a sub-plan Haiku failed | the green commits, removing every `STUB(SP-NN)` marker | edits a locked file, `scripts/gate.sh` or `tests/locks/` |
| Reviewer | Sonnet; one instance per sub-plan does both reviews (continued with SendMessage) | the test review before lock; the holdout commit and the review after green | fixes production code |
| Arbiter | Opus, a fresh agent each dispute, never the planner that wrote the test row | rules on disputes; the only role whose commits may touch a locked file | rules without citing the spec |
| Final reviewer | Opus | whole-change review against SPEC.md, Review Focus and decisions | fixes code |

Tests are design work, so Haiku never writes them. Running them needs no model: the gate does it, and the orchestrator reruns it rather than trusting a report.

Every implementer reads the project's standards files for the domains its sub-plan touches. A check failure is fixed at its cause, never suppressed.

## Keeping tests honest

1. **Separate authors.** For every `kind: code` sub-plan, the test author and the implementer are different agents.
2. **Red for the right reason.** Stubs carry the real signatures, return a typed placeholder the assertions can run against (zero, empty string, empty collection, an object with placeholder fields), and are marked `STUB(SP-NN)`. A stub that throws fails the red gate. The test author runs `gate.sh SP-NN red` until it passes. A test that passes against the stub is marked `Red: passes` in TEST-PLAN.md and needs the reviewer's approval. The red commit `test(SP-NN): red` lists each test with its failure line.
3. **Review, then lock.** The reviewer checks that each assertion from the sub-plan's Tests section appears with its exact value, that tests use real collaborators where the repo's rules ask, and that the unit under test isn't mocked. Fixes go back to the test author while the tests are unlocked. Then the orchestrator locks the sub-plan's Lock paths, sets `red_sha` to HEAD and records the fingerprint.
4. **Holdout.** After the implementer reports green, the reviewer copies `holdout/SP-NN/` from the private area into the repo and commits `test(SP-NN): holdout`. The orchestrator immediately adds those files to the lock and moves `red_sha` to HEAD. Code that passes the visible tests but fails the holdouts was fitted to the tests, not to the spec.
5. **Evidence over verdicts.** A review counts only with one line per Tests item and per Global Constraint, each citing file:line, on top of the Reviewer checklist.

These defenses stop accidental and lazy edits by cooperative agents, not a determined adversary with shell access. The backstop is a required CI check that runs `guard`, where the project notes name one.

## Reviewer checklist

Read the diff with `git diff <base_sha>...HEAD`, and open whole files only where a hunk needs them. Report one list, most serious first. Each item gives the rule id or spec section, the problem, the fix, and evidence in the evidence.md format (`path:Lstart-end` and the verbatim lines) for both the code and the rule it breaks. Leave out praise, and don't restate the diff.

1. **Spec.** Each requirement of the sub-plan is met, and nothing outside its scope was added.
2. **Standards.** Read the project's standards file for each domain the diff touches. Cite the rule id where the project uses them. Skip rules that CI already enforces.
3. **Suppressions.** Every new suppression or lint disable is a finding, unless the project's policy allows it with a reason.
4. **Deletions.** For each hunk, ask whether the sub-plan would still be done without it. Unused code, speculative options and extra layers are findings.
5. **Tests earn their place.** A test earns its place when it fails if the code it covers breaks. For a test you doubt, break that code and run the test.
6. **Build and test config.** Note any diff to build files or test-task config, since those can hide failing tests.
7. **Text.** Docs and PR text follow the project's style guides.

End with `approve`, `changes needed` or `blocked: <reason>`.

## Test, implementation or plan: which is wrong?

The spec decides, never the agent that wants the test to pass. The implementer writes the dispute as its sub-plan's "Stop and report when" says.

A fresh Opus arbiter reads SPEC.md, `decisions/` and the TEST-PLAN row. It works out the expected value itself, using a script for formulas, then gives one of four rulings:
- **Test wrong.** It edits the test in the sub-plan's worktree, in a commit with the trailer `Arbiter: DISPUTE-SP-NN-<n>`. The orchestrator runs `testlock.sh allow`, relocks the full Lock list (plus holdouts already committed), moves `red_sha` to HEAD, records a new fingerprint, sets `locked`, and resumes at 3.4.
- **Implementation wrong.** The implementer continues.
- **Plan wrong.** The spec is right but the sub-plan's interface or value is not. A fresh Opus planner revises the sub-plan, which restarts at red with new locks.
- **Spec silent.** The owner decides. The answer goes in `decisions/` first, then the arbiter applies it.

A reviewer who wants to delete a locked test as redundant (it kills only mutants another test kills) files a dispute. Two disputes in one sub-plan mean the sub-plan or the spec is weak, so a fresh Opus planner revises it before more work.

## Escalation

A sub-plan that fails review twice moves up one model, from Haiku to Sonnet. The current agent writes the handoff its sub-plan describes and commits its work in progress. The next agent reads the handoff, reviews the diff and runs the gate before building on the work. If Sonnet also fails twice, a fresh Opus planner reworks the sub-plan or asks the owner.
