# Plan folder, templates and branches

Shared by `/kskills:grill-the-plan` and `/kskills:planning`. One plan, one folder.

## Where

`<plans-root>/<YYYY-MM-DD>-<slug>/`. `<plans-root>` comes from the project notes. When the project already has a home for plans or decisions, write there and link it from this folder; one log per thing.

**One plan checkout.** The plan folder lives in one checkout only: wherever the project notes put it (a main checkout, or a plan worktree). Every agent gets its absolute path; worktrees never hold their own copy. Builders and research agents write only `findings/` there, except that builders set batch rows; sub-plan writers also write sub-plan bodies; the planner, the grill session and `/kskills:dictator` write the rest.

## Layout

```
PLAN.md        goal, spec link, Design, Global Constraints, file map, sub-plan table
STANDARD.md    the standard sub-plan sections, copied from reference/standard-sections.md
STATUS.md      current state only, overwritten in place; a view of the sub-plan frontmatter
RUN.md         dictator's run state (with no plan it sits in the project's top folder)
SPEC.md        the spec (or a link); /kskills:grill-the-plan writes it from decisions/, /kskills:planning for a source no grill wrote
QA.md          every question asked, its options and the owner's answer
decisions/     NNN-<slug>.md, one decision each; TREE.md, open decisions and what they depend on
findings/      CLAIMS.md (the claims ledger, evidence.md); NN-<slug>.md research; GUESSES.md (writers' guesses and their resolutions); SP-NN-notes.md (what a later sub-plan needs)
adrs/          draft ADRs; those approved with the plan are moved to the repo's ADR folder by a docs sub-plan
sub-plans/     SP-NN-<slug>.md, one per sub-agent run; frontmatter is the source of truth for status
tests/         TEST-PLAN.md
reviews/       saved review reports, in review.md's format
```

Create a folder only when something goes in it.

## PLAN.md

```markdown
# <Feature> plan

**Goal:** one sentence.
**Spec:** SPEC.md (or path). Builders read both.
**Root:** the folder evidence paths are relative to.
**Architecture:** 2-3 sentences.
**Tech stack:** key languages, libraries, test tools.
**Execution:** isolation, commits and PRs from the project notes, in one line.

## Design
The answers from planning step 4, and one rejected alternative.

## Gates
The build, test and lint commands, one each.

## Global Constraints
One line each, exact values copied from the spec. Every sub-plan inherits these.

## File map
| Path | Responsibility | Sub-plans |

## Sub-plans
| ID | Title | Kind | Model | Depends on |

## Interfaces
Every signature that crosses a sub-plan boundary, one per line, each in backticks or inside a fenced block (plan-lint finds no bare line).
```

## Sub-plan (`sub-plans/SP-NN-<slug>.md`)

The whole brief for one agent with no access to this conversation. It cites paths and sections, never "see above".

```markdown
---
id: SP-NN
title: <deliverable>
kind: code | docs | config      # any change to production source is code
repo: <repo>                    # the repo this sub-plan changes
model: <name>                   # the builder, any model name the Agent tool takes; sonnet unless the work is fully decided (haiku) or needs top tier
depends_on: [SP-..]
risk: none | state | concurrency | persistence | security | parsing   # picks what the re-review reads
status: todo | done | blocked
---
## Goal
One sentence: the deliverable a reviewer can approve or reject alone.

## Read first
Exact paths and sections: SPEC.md sections, decisions, the one existing file whose pattern to follow.

## Files
- Create: `path`
- Modify: `path`
- Test: `path`

## Interfaces
- Consumes: `exact signature` from SP-NN
- Consumes: `exact signature` from `path/in/the/repo`
- Produces: `exact name, parameters and return type`

## Tests
Tests, each: name, assertions with the spec's exact values (formula results computed by the planner), spec reference. At least one for `kind: code`. `kind: docs` lists checks (Vale, links, id lint); `kind: config` a load or validation test, or a check command.

## Steps
- [ ] The project's required first step, if any (for example, a read-back).
- [ ] One action each, ending on a checkable result: a command and the output that means it passed.
- [ ] Last: the sub-plan's tests and the PLAN.md gates that cover them pass.

## Gate
Standard.

## Report
Standard.

## Out of scope
What this sub-plan leaves alone.

## Stop and report when
Standard.
```

To name lines in Files, write `path:Lstart-end` (`path:Ln` for one) and quote those lines verbatim under the item, each starting with "> " (evidence.md "Evidence format").

One item per line in Interfaces, so `plan-lint` can check it: the signature is the same text in the producer, the consumer and `PLAN.md` "## Interfaces".

`Standard.` as a section's whole body means that section of the plan's `STANDARD.md`. Write a section out only when this sub-plan differs. `bash scripts/new-subplan <plan> SP-NN <slug> <kind> <repo> <model> [deps] [--batch]` writes this skeleton with the standard sections filled.

**Batch sub-plans.** When several sub-plans would be the same change applied to different files, write one sub-plan with a `## Batch` table after Steps. One builder works through the rows and sets each row's status in the table; the frontmatter `status` is the least advanced row's.

```markdown
## Batch
| Row | Files | Status |
|---|---|---|
| 1 | `plugins/a/decisions.md`, `plugins/b/decisions.md` | todo |
| 2 | `plugins/c/decisions.md` | todo |
```

## tests/TEST-PLAN.md

```markdown
| Requirement (R- id) | Verify | Test name | Red | Sub-plan |
|---|---|---|---|---|
| R-A1 | test | `adds` | fails | SP-01 |
```
The first column is the requirement's id from SPEC.md; `plan-lint` follows it. `Verify` is `test`, `owner check` or `review`. `Red` is `fails` (the default) or `passes`, for a characterization test that already passes before the change. Every requirement has a row.

## SPEC.md

```markdown
## Requirements
- **R-A1** (NNN) <requirement>. `verify: test`: <input and expected result>

## Lifecycles
| Thing | Created | Repeated | Resumed after close | Restart | Two at once |
|---|---|---|---|---|---|

## Reality check
### Tools
### Baselines
### Overlaps
### Producers
```
`verify` is `test`, `owner check` or `review`. `(NNN)` is the decision, or a pointer into the source when no grill wrote it. State the decided failure behaviour. No Lifecycles cell is empty; with nothing to list, `none (checked: <how>)` replaces the table.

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
- **Stage:** grilling | grilled | planning | approved | implementing | done
- **Model:** <model>, kept on the owner's word
- **Sub-plans:** SP-01 done, SP-02 todo, ...
- **Next:** the step planning carries on from
- **Blocked / owner needed:** ...
```
The `Model:` line is optional, only for a kept model. A report from an agent that writes no file is saved on arrival in `findings/NN-<slug>.md`, inside a code fence. A grill also keeps here what the owner said about later work, agents still running and where their results land, owed filing, and proposals nobody has approved, marked so.

The repo's own `STATUS.md` gets one pointer line to this file, not a copy.

## Isolation, commits and PRs

These come from the project notes (defaults: no worktrees, no commits, no PRs). Without worktrees, sub-plans run one at a time in the current checkout. With one worktree per plan, every sub-plan works in it in turn. With a worktree per sub-plan, each works in its own and is merged into the plan branch when it's `done`.
