# Roles, models, safety and test integrity

Shared by `/grill-the-plan`, `/planning` and `/implement`. Pass `model` on every Agent call. Every finding, verdict, dispute and review item that rests on a file uses the evidence format in [evidence.md](evidence.md), and passes `plan-lint`.

## Model tiers

| Tier | Default | Used for |
|---|---|---|
| **Top** | the session's model when planning (Opus or Sonnet; the project notes may fix it) | grilling, planning, arbitration, final review |
| **Mid** | Sonnet | sub-plan lead, implementer, test author, cold reader |
| **Low** | Haiku | reviewer, claim verifiers |

Writing code and tests is the harder job, so it goes to the mid tier. Checking finished work against the plan is the easier job most of the time, so it goes to the low tier. Tests are design work, so the low tier never writes them. Running them needs no model: the gate does it.

## Who does what

| Role | Tier | Owns | Never |
|---|---|---|---|
| Grill main | Opus | the rounds with the owner, judging the questions | searches or writes files |
| Grill General | Mid; one per grill | searches, round drafts, the plan folder, `QA.md` | decides for the owner |
| Plan re-reviewer | Mid; at most 3 | finding gaps in the risky sub-plans | fixes them |
| Planner | Top | decisions, SPEC.md, PLAN.md (Design, interfaces, sub-plan table), TEST-PLAN.md, formula values, Review Focus and holdout specs | writes production code |
| Sub-plan writer | Mid, a batch of 3-5 sub-plans each | the sub-plan bodies, from PLAN.md and its brief | changes PLAN.md, an interface or a value |
| Orchestrator | the session | dispatch, locks, fingerprints, gate runs, status | writes tests; writes production code beyond the main-session limit below |
| Sub-plan lead | Mid; a fresh one per sub-plan | its sub-plan's stages: dispatch, locks, fingerprint, gate runs, frontmatter `status` | writes tests or production code; commits; writes `STATUS.md`; rules on disputes |
| Test author | Mid; Top for concurrency and security | visible tests, stubs, the project's required first step (if any), `findings/SP-NN-guesses.md` | writes implementation bodies |
| Implementer | Mid; the sub-plan's `model` may raise it | the production code, removing every `STUB(SP-NN)` marker | edits a locked file, `scripts/` or `tests/locks/` |
| Reviewer | Low; Mid for concurrency and security; one instance per sub-plan does both reviews (continued with SendMessage; if that isn't available, a fresh one gets the first review) | the test review before lock; writing the holdout bodies from their specs, then the code review, after green | fixes code |
| Verifier | Low | its own `findings/verify-<batch>.md` | edits anything else |
| Arbiter | Top, a fresh agent each dispute | rules on disputes; the only role that edits a locked test | rules without citing the spec |
| Final reviewer | Top | whole-change review | fixes code |

**Main-session limit.** The main session writes production code only when the change is under 50 lines and the plan gives that code nearly verbatim. Everything else goes to an implementer.

Every implementer reads the project's standards files for the domains its sub-plan touches. A check failure is fixed at its cause, never suppressed.

## Safety

These hold for every agent:
- **Read-only by default.** Write only the files your role owns, inside the plan folder or the working checkout. Use no destructive git commands (reset, force push, clean, branch delete) and no commits, unless the project notes' commit policy says so.
- **Local only.** Make no network calls beyond what the gate needs (package installs, as the project notes allow). Post nothing to external services.
- **No secrets.** Never read credential files or secret stores (`.env*`, keys, `~/.ssh`, `~/.aws`, cloud and CLI token files, secret managers). Never print environment variables, tokens or secret values. Put none in any plan file: plan-lint fails a plan that contains a secret-like string.

## Keeping tests honest

1. **Separate authors.** For every `kind: code` sub-plan, the test author and the implementer are different agents.
2. **Red for the right reason.** Stubs carry the real signatures, return a typed placeholder the assertions can run against, and are marked `STUB(SP-NN)`. A stub that throws fails the red gate. A test that already passes is marked `Red: passes` in TEST-PLAN.md, and the reviewer approves it. The test author runs `gate.ts SP-NN red` until it passes.
3. **Review, then lock.** The reviewer checks:
   - each assertion from the sub-plan's Tests section appears with its exact value;
   - tests use real collaborators where the project's rules ask for them;
   - the unit under test isn't mocked.

   Then the orchestrator locks the sub-plan's Lock paths and records the fingerprint. Locks are content hashes, so they work without commits.
4. **Holdout.** After the implementer reports green, the reviewer writes each holdout spec in `REVIEW-FOCUS.md` (input, expected value, failure mode) as a test body against the real fakes, saves it to `holdout/SP-NN/<repo path>` in the private area, and copies it into the checkout. The orchestrator locks those files too. Code that passes the visible tests but fails the holdouts was fitted to the tests, not the spec.
5. **Evidence over verdicts.** A review counts only when it follows [review.md](review.md).

These defenses stop accidental and lazy edits by cooperative agents, not a determined adversary. Where the project has CI, a required check that runs `node testlock.ts verify` is the backstop.

## Test, implementation or plan: which is wrong?

The spec decides, never the agent that wants the test to pass. The implementer writes the dispute as its sub-plan's "Stop and report when" section says.

A fresh top-tier arbiter reads SPEC.md, `decisions/` and the TEST-PLAN row, and works out the expected value itself (with a script, for formulas). Its ruling is one of:
- **Test wrong.** It edits the test, and the orchestrator relocks and records a new fingerprint.
- **Implementation wrong.** The implementer continues.
- **Plan wrong.** The spec is right, but the sub-plan's interface or value is not. A fresh top-tier planner revises the sub-plan, which restarts at red.
- **Spec silent.** The owner decides; record it in `decisions/` first.

Two disputes in one sub-plan mean the sub-plan or the spec is weak. A planner revises it before any more work.

## Escalation

A sub-plan that fails review twice gets a fresh mid-tier implementer. The current agent writes the handoff its sub-plan describes. The next agent reads the handoff, reviews the diff and runs the gate before building on the work. If that implementer also fails twice, a top-tier planner reworks the sub-plan or asks the owner.
