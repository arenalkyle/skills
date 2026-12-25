# Plan folder, templates, gate and branches

Shared by `/grill-the-plan`, `/planning` and `/implement`. One plan, one folder.

## Where

`<plans-root>/<YYYY-MM-DD>-<slug>/`. `<plans-root>` comes from the project notes. When the project already has a home for plans or decisions, write there and link it from this folder; one log per thing.

**One plan checkout.** The plan folder lives in one checkout only: wherever the project notes put it (a main checkout, or a plan worktree). Every agent gets its absolute path; worktrees never hold their own copy. Agents write only `findings/`; the orchestrator writes everything else.

**Private area:** `~/.claude/plans-private/<plan-slug>/`, where `<plan-slug>` is the plan folder's name including the date. It holds `REVIEW-FOCUS.md` (with the holdout specs), `holdout/SP-NN/<repo path>` (bodies the reviewer writes after green) and `fingerprints.txt` (one line `SP-NN <hash>` per sub-plan, replaced in place). Planner, orchestrator, reviewers and arbiter use it; implementer briefs leave it out.

## Layout

```
PLAN.md        goal, spec link, Design, Global Constraints, file map, sub-plan table
STANDARD.md    the standard sub-plan sections, copied from reference/standard-sections.md
STATUS.md      current state only, overwritten in place; a view of the sub-plan frontmatter
SPEC.md        the spec (or a link); /grill-the-plan writes it from decisions/
QA.md          every question asked, its options and the owner's answer; git-ignored, deleted on approval
decisions/     NNN-<slug>.md, one decision each; TREE.md, open decisions and what they depend on
findings/      CLAIMS.md (the claims ledger, evidence.md); NN-<slug>.md research; SP-NN-guesses.md (test author); GUESSES.md (writers' guesses and their resolutions); DISPUTE-SP-NN-N.md disputes and plan conflicts
adrs/          draft ADRs; promoted to the repo's ADR folder once the owner approves
sub-plans/     SP-NN-<slug>.md, one per sub-agent run; frontmatter is the source of truth for status
tests/         TEST-PLAN.md, locks/SP-NN.sha256, locks/SP-NN.arbiter
scripts/       gate.ts and testlock.ts (copied, never edited), gate-conf.ts (this plan's commands), helpers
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
**Gate:** `<absolute plan path>/node scripts/gate.ts SP-NN red|green`, run from the checkout root.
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
model: haiku | sonnet | opus    # the implementer; sonnet unless the work is fully decided (haiku) or needs top tier
depends_on: [SP-..]
base_sha:                       # orchestrator, HEAD when the sub-plan starts
risk: none | state | concurrency | persistence | security | parsing   # picks what the re-review reads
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
- Lock: the files `testlock.ts` freezes after the test review: these test files, plus the shared fixtures and test config they rely on. A file another sub-plan already locks is not locked again; this sub-plan adds its tests in its own test file, or depends on that sub-plan.

## Interfaces
- Consumes: `exact signature` from SP-NN
- Consumes: `exact signature` from `path/in/the/repo`
- Produces: `exact name, parameters and return type`

## Tests
Visible tests, each: name, assertions with the spec's exact values (formula results computed by the planner), spec reference. At least one for `kind: code`. `kind: docs` lists checks (Vale, links, id lint); `kind: config` a load or validation test, or a check command.

## Steps
- [ ] The project's required first step, if any (for example, a read-back).
- [ ] One action each, ending on a checkable result: a command and the output that means it passed.
- [ ] Last: `node gate.ts SP-NN green` prints its PASS line.

## Gate
Standard.

## Report
Standard.

## Out of scope
What this sub-plan leaves alone.

## Stop and report when
Standard.
```

One item per line in Interfaces, so `plan-lint` can check it: the signature is the same text in the producer, the consumer and `PLAN.md` "## Interfaces".

`Standard.` as a section's whole body means that section of the plan's `STANDARD.md`. Write a section out only when this sub-plan differs. `scripts/new-subplan <plan> SP-NN <slug> <kind> <repo> <model> [deps] [--batch]` writes this skeleton with the standard sections filled.

**Batch sub-plans.** When several sub-plans would be the same change applied to different files, write one sub-plan with a `## Batch` table after Steps. Every row gets its own agent and runs `node gate.ts SP-NN green <row>`. The orchestrator keeps each row's status in the table; the frontmatter `status` is the least advanced row's.

```markdown
## Batch
| Row | Files | Status |
|---|---|---|
| 1 | `plugins/a/decisions.md`, `plugins/b/decisions.md` | todo |
| 2 | `plugins/c/decisions.md` | todo |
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

## gate.ts

`node <plan>/scripts/gate.ts SP-NN red|green [row]`, run from the checkout root, exits non-zero on any failure. It is the generic engine from the planning skill's `scripts/gate.ts`, copied unchanged. The plan's own commands go in `scripts/gate-conf.ts`, written from the project notes' Gate section to the contract in `scripts/gate-conf.example.ts`: a exported `profileOf` mapping `repo:` to a `Profile` (`tests` writing JUnit XML into a folder; optional `build`, `mutation`, `markers`/`globs` and `docs`) and a `checks` map of one sub-plan's extra checks keyed by id. When the project notes keep shared profiles, `gate-conf.ts` imports them and adds only the `checks`.

- **red** (`kind: code`): runs the tests and passes only when every TEST-PLAN test name for the sub-plan appears in the JUnit report, each `Red: fails` test fails on an assertion (not a compile error or missing symbol) and each `Red: passes` test passes. Other kinds have no red step.
- **green**, `kind: code`: `node testlock.ts verify`; `_build`; every test passes; every TEST-PLAN name shows as passed (exit code alone doesn't count); no new `_markers` match since `base_sha`, untracked files included; no `STUB(SP-NN)`; `_mutation`.
- **green**, `kind: config`: `node testlock.ts verify` when locked, `_build`, and the TEST-PLAN tests when it has any. `kind: docs`: `_docs` on the files changed since `base_sha`, or on the batch row's files.
- Every green run ends with the sub-plan's `checks` entry, when it has one.

Before every gate run the orchestrator compares `node testlock.ts fingerprint <plan> SP-NN` with its line in `fingerprints.txt`. A mismatch means the gate, lock or allow list was edited: stop and report.

## Isolation, commits and PRs

These come from the project notes (defaults: no worktrees, no commits, no PRs). Without worktrees, sub-plans run one at a time in the current checkout, and locks are content hashes, so nothing needs a commit. With one worktree per plan, every sub-plan works in it in turn. With a worktree per sub-plan, each works in its own and is merged into the plan branch when it's `done`. Any rebase changes the files' history but not their hashes: relock only when a locked file's content changed.
