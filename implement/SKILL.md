---
name: implement
description: Build an approved /planning plan folder sub-plan by sub-plan, as red tests, review, locked tests, green code, a gate and review. Resumes an interrupted run.
disable-model-invocation: true
---

# implement

You orchestrate. Agents write the tests and the code. The sub-plan frontmatter is the source of truth for status, and the gate is the only evidence that work is done. Rerun the gate yourself; never mark work done from an agent's report alone. The session model runs this; Sonnet is enough.

Reference: [layout, gate and branches](../planning/reference/layout.md), [roles and test integrity](../planning/reference/roles.md), [project notes](../planning/reference/project-notes.md). Lock script: `<plan>/scripts/testlock.sh`. The project notes and repo rules override the first two.

## Steps

1. **Load.**
   - **Plan:** the path given as the argument. Otherwise, the only plan folder at stage `approved` or `implementing`. Otherwise, list the candidates and ask.
   - **Read** `PLAN.md`, `STATUS.md` and roles.md. Stop if the stage is not `approved` or `implementing`, then set it to `implementing`. Outside ticket repos, create `plan/<slug>` (layout.md "Branches").
   - **Resume.** For each sub-plan that is not yet `merged`, read its status and any handoff, then run `git status` in its worktree. Pick up at the matching step:

     | Status | Resume at |
     |---|---|
     | `todo` | 3.1 |
     | `red` | 3.2 |
     | `locked` | 3.4 |
     | `green` | 3.5 |
     | `reviewed` | 3.7 |
     | `done` | the merge, unless `git branch --merged` shows it already landed: then set `merged` |
     | `blocked` | top-level step 5, from the open dispute file |

     Then:
     - Stop if the private area is missing.
     - Check every fingerprint against `fingerprints.txt`.
     - Commit a dirty worktree as `wip(SP-NN)` only if `verify` and `guard` pass. Otherwise, report it.
     - At `green`, holdout files that are committed but not locked get locked now.
     - Dead agents are replaced by fresh ones. A replacement reviewer gets the previous review file and the diff. A replacement implementer without a handoff starts from the worktree state.

2. **Pick the path** for each sub-plan, from `PLAN.md` and its `kind`:
   - **`kind: code`, subagent-driven:** step 3.
   - **`kind: code`, native:** step 3, but you are the implementer in 3.4. The test author and the reviewer are still separate agents.
   - **`kind: docs` or `config`:** an implementer (you, if native), then the gate, then a reviewer. No red or lock stage.

3. **Run each ready sub-plan** (layout.md "Branches" defines ready). Run ready sub-plans in parallel, one worktree each. When one starts, set `base_sha` and `branch`. Brief every agent with:
   - the sub-plan path, `PLAN.md` and `SPEC.md`;
   - the worktree, and the directory the gate runs from;
   - `base_sha` and `red_sha`;
   - its row from roles.md. The test author and reviewer also get "Keeping tests honest", and the arbiter "Test, implementation or plan";
   - the reviewer and arbiter only: the private area's absolute path;
   - "rtk command rewrites are normal".

   Implementer briefs leave out the private area. Update `status`, and the ticket where the repo uses tickets, at each stage.

   1. **Red.** The test author makes the project's required first commit, if any, then writes the visible tests and stubs (roles.md "Red for the right reason"). It commits `test(SP-NN): red` and writes `findings/SP-NN-guesses.md`. Run `gate.sh SP-NN red` yourself. Add any extra test files it reports to the Lock list. Send any guess that changes a file, a signature or an assertion to an Opus planner before going on. If the project opens a PR per sub-plan, open it as a draft now. Set `status: red`.
   2. **Test review.** The reviewer checks the tests (roles.md "Review, then lock"). Wrong tests go back to the test author. Done when the reviewer approves every test.
   3. **Lock.** Run `testlock.sh lock <plan> SP-NN <Lock paths>`. Set `red_sha` to HEAD. Write the fingerprint to `fingerprints.txt`. Set `status: locked`.
   4. **Green.** The implementer, on the sub-plan's `model`, makes `gate.sh SP-NN green` pass. A reported `blocked` goes to top-level step 5 (Disputes): set `status: blocked`. Set `status: green` when it reports a passing gate.
   5. **Verify.** Check the fingerprint, then run the green gate yourself. If it fails, send it back to the implementer with the gate output.
   6. **Review.** Continue the same reviewer. It commits the holdouts (roles.md "Holdout"). Lock them straight away (`testlock.sh lock <plan> SP-NN <holdout files>`), move `red_sha` to HEAD, and replace the fingerprint. The reviewer then runs the gate and reviews the diff since `base_sha` against the sub-plan, SPEC.md, the Global Constraints and the private `REVIEW-FOCUS.md`. Its review is `reviews/SP-NN-review.md` (or the PR review, if the project notes say so), following roles.md "Reviewer checklist". It ends in `approve`, `changes needed` or `blocked: <reason>`. Run `check-evidence.sh` on the review, and send it back if any quote fails. Set `status: reviewed` on approve. Send `blocked` to an Opus planner, or to the owner if it needs them.
   7. **Fix.** `changes needed` goes back to the implementer. A second failed review escalates the model (roles.md "Escalation"). Done when the review says `approve` and your own green gate run passes. Then:
      - set `status: done`;
      - merge, or mark the PR ready (layout.md "Branches");
      - set `merged` when the merge lands;
      - update `STATUS.md`.

4. **Final review.** When every sub-plan is `merged`, set the stage to `final review`. Run every sub-plan's green gate on the integrated code and `testlock.sh verify <plan> all`. Then dispatch an Opus final reviewer over the whole change, against `SPEC.md`, `REVIEW-FOCUS.md` and `decisions/`. It writes `reviews/FINAL-review.md`. Fix its findings as new sub-plans, through the same loop.

5. **Disputes**, at any point. Run `check-evidence.sh` on the dispute file, and return it to its author if a quote fails. Send `findings/DISPUTE-NNN.md` to a fresh Opus arbiter with the sub-plan, the test, the TEST-PLAN row and the SPEC.md section. Apply the ruling (roles.md). Other sub-plans keep running.

6. **Spec changes**, at any point. Record the owner's change as a decision that supersedes the old one, then update `SPEC.md`. An Opus planner revises the sub-plans named in the decision's **Affects**. Changes to locked tests go through an arbiter commit (`Arbiter: decision-NNN`), followed by `allow` and a relock. Work that has already merged gets a new sub-plan.

7. **Finish.** Open the final PR where layout.md "Branches" calls for one. Promote the ADR drafts the owner approved. Set the stage to `awaiting merge` and list what the owner must do. The owner merges. Then set the stage to `done`, and remove the worktrees and the private area.

## When to stop and ask the owner
- The spec is silent on a dispute.
- A fingerprint doesn't match.
- A sub-plan still fails after escalating to Sonnet and being re-planned.
- A step needs credentials, accounts, money, or anything irreversible.

Keep going on every sub-plan the blocker doesn't touch.
