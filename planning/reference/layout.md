# Plan folder, templates, gate and branches

Shared by `/grill-the-plan`, `/planning` and `/implement`. One plan, one folder.

## Where

`<plans-root>/<YYYY-MM-DD>-<slug>/`. `<plans-root>` comes from the project notes. When the project already has a home for plans or decisions, write there and link it from this folder; one log per thing.

**One plan checkout.** The plan folder lives in one checkout only: wherever the project notes put it (a main checkout, or a plan worktree). Every agent gets its absolute path; worktrees never hold their own copy. Agents write only `findings/`; the orchestrator writes everything else.

**Private area:** `~/.claude/plans-private/<plan-slug>/`, where `<plan-slug>` is the plan folder's name including the date. It holds `REVIEW-FOCUS.md`, `holdout/SP-NN/<repo path>` and `fingerprints.txt` (one line `SP-NN <hash>` per sub-plan, replaced in place). Planner, orchestrator, reviewers and arbiter use it; implementer briefs leave it out.

## Layout

```
PLAN.md        goal, spec link, Global Constraints, file map, sub-plan table
STATUS.md      current state only, overwritten in place; a view of the sub-plan frontmatter
SPEC.md        the spec (or a link); /grill-the-plan writes it from decisions/
decisions/     NNN-<slug>.md, one decision each; TREE.md, open decisions and what they depend on
findings/      CLAIMS.md (the claims ledger, evidence.md); NN-<slug>.md research; SP-NN-guesses.md (test author); DISPUTE-SP-NN-N.md disputes and plan conflicts
adrs/          draft ADRs; promoted to the repo's ADR folder once the owner approves
sub-plans/     SP-NN-<slug>.md, one per sub-agent run; frontmatter is the source of truth for status
tests/         TEST-PLAN.md, locks/SP-NN.sha256, locks/SP-NN.arbiter
scripts/       gate.sh, plus helpers the plan needs
reviews/       SP-NN-review.md, FINAL-review.md
handoffs/      SP-NN-handoff.md (or where the project notes put handoffs)
```

Create a folder only when something goes in it.

## PLAN.md

```markdown
# <Feature> plan

**Goal:** one sentence.
**Spec:** SPEC.md (or path). Executors read both.
**Architecture:** 2-3 sentences.
**Tech stack:** key languages, libraries, test tools.
**Gate:** `<absolute plan path>/scripts/gate.sh SP-NN red|green`, run from the checkout root.
**Execution:** isolation, commits and PRs from the project notes, in one line.
**Review Focus:** kept in the private area (count: N).

## Global Constraints
One line each, exact values copied from the spec. Every sub-plan inherits these.

## File map
| Path | Responsibility | Sub-plans |

## Sub-plans
| ID | Title | Kind | Model | Depends on |
```

## Sub-plan (`sub-plans/SP-NN-<slug>.md`)

The whole brief for one agent with no access to this conversation. It cites paths and sections, never "see above".

```markdown
---
id: SP-NN
title: <deliverable>
kind: code | docs | config      # any change to production source is code
repo: <repo>                    # the repo this sub-plan changes; the gate runs there
model: haiku | sonnet
depends_on: [SP-..]
base_sha:                       # orchestrator, HEAD when the sub-plan starts
status: todo | red | locked | green | reviewed | done | blocked
---
## Goal
One sentence: the deliverable a reviewer can approve or reject alone.

## Read first
Exact paths and sections: SPEC.md sections, decisions, the one existing file whose pattern to follow.

## Files
- Create: `path`
- Modify: `path:lines`
- Test: `path`
- Lock: the files `testlock.sh` freezes after the test review: these test files, plus the shared fixtures and test config they rely on. A file another sub-plan already locks is not locked again; this sub-plan adds its tests in its own test file, or depends on that sub-plan.

## Interfaces
- Consumes: exact signatures from earlier sub-plans.
- Produces: exact names, parameters and return types later sub-plans rely on.

## Tests
Visible tests, each: name, assertions with the spec's exact values (formula results computed by the planner), spec reference. At least one for `kind: code`. `kind: docs` lists checks (Vale, links, id lint); `kind: config` a load or validation test, or a check command.

## Steps
- [ ] The project's required first step, if any (for example, a read-back).
- [ ] One action each, ending on a checkable result: a command and the output that means it passed.
- [ ] Last: `gate.sh SP-NN green` prints its PASS line.

## Gate
`<absolute plan path>/scripts/gate.sh SP-NN green` from the checkout root, and what green looks like.

## Report
Report the gate output tail, the files you changed, and any guesses you made. Don't commit, and leave `status` to the orchestrator.

## Out of scope
What this sub-plan leaves alone.

## Stop and report when
- A locked test looks wrong. Write `findings/DISPUTE-SP-NN-<n>.md`, citing the test and the spec in the evidence format (`path:Lstart-end` plus the verbatim lines), with: the failing gate output, the smallest input that shows it, the value the test asserts, the value the spec gives and how it follows from the spec. Finish every other test, then report `blocked`.
- The spec and this sub-plan disagree: the same file, titled `Plan conflict`, then report `blocked`.
- After about 30 tool calls, or two failed attempts at the same step: write the handoff (done, half-done, root causes, what's left, gate state), report.
```

## tests/TEST-PLAN.md

```markdown
| Requirement (SPEC.md §) | Verify | Test name | Red | Sub-plan |
```
`Verify` is `test`, `owner check` or `review`. `Red` is `fails` (the default) or `passes`, for a characterization test that already passes before the change; the gate reads it, and the reviewer approves each `passes`. Every requirement has a row. Holdout tests are listed only in the private `REVIEW-FOCUS.md`.

## decisions/NNN-<slug>.md

```markdown
# NNN: <question as a decision>
**Status:** decided | open (non-blocking, default: ...) | superseded by NNN
**Decision:** one paragraph.
**Why:** the reason, including the owner's words when they gave one.
**Rejected:** alternatives, one line each.
**Affects:** SPEC.md §, sub-plans.
```

## STATUS.md

```markdown
---
updated: YYYY-MM-DD
---
# <Feature> status
- **Stage:** grilling | grilled | planning | approved | implementing | final review | awaiting merge | done
- **Sub-plans:** SP-01 done, SP-02 green, ...
- **Next:** ...
- **Blocked / owner needed:** ...
```
The repo's own `STATUS.md` gets one pointer line to this file, not a copy.

## gate.sh

`<plan>/scripts/gate.sh SP-NN red|green`, run from the checkout root, exit non-zero on any failure. It finds its plan folder from its own path, reads `repo`, `kind` and `base_sha` from the sub-plan's frontmatter, runs each package's own test script (never a bare runner that picks up unrelated projects), and calls `<plan>/scripts/testlock.sh` with the plan's absolute path. Commands and report formats come from the project notes.

- **red:** builds, runs the sub-plan's visible tests, and passes only when every TEST-PLAN test name for the sub-plan appears in the runner's report, and each `Red: fails` test fails on an assertion (not a compile error or missing symbol) while each `Red: passes` test passes.
- **green:** in order:
  1. `testlock.sh verify <plan> SP-NN` (and `guard`, only where the project commits during work);
  2. the build, every test suite and lint;
  3. every TEST-PLAN test name for the sub-plan shows as passed in the runner's report (exit code alone doesn't count);
  4. no new skip, ignore, only or disabled markers since `base_sha`;
  5. no `STUB(SP-NN)` marker;
  6. the repo's mutation task on changed classes, where one exists.
- Green steps 1, 3 and 5 apply only to `kind: code`. `kind: docs` runs the docs checks; `kind: config` the load or validation test.

Before every gate run the orchestrator compares `testlock.sh fingerprint <plan> SP-NN` with its line in `fingerprints.txt`. A mismatch means the gate, lock or allow list was edited: stop and report.

## Isolation, commits and PRs

These come from the project notes (defaults: no worktrees, no commits, no PRs). Without worktrees, sub-plans run one at a time in the current checkout, and locks are content hashes, so nothing needs a commit. With one worktree per plan, every sub-plan works in it in turn. With a worktree per sub-plan, each works in its own and is merged into the plan branch when it's `done`. Any rebase changes the files' history but not their hashes: relock only when a locked file's content changed.
