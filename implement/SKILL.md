---
name: implement
description: Build an approved /planning plan folder sub-plan by sub-plan, as red tests, review, locked tests, green code, a gate and a code review. Resumes an interrupted run.
disable-model-invocation: true
---

# implement

You orchestrate through one lead agent per sub-plan. Agents write the tests and the code. The sub-plan frontmatter is the source of truth for status, and the gate is the only evidence that work is done. Rerun the gate yourself; never mark work done from an agent's report alone.

Reference:
- [layout and gate](../planning/reference/layout.md)
- [roles, safety and test integrity](../planning/reference/roles.md)
- [code review](../planning/reference/review.md)
- [evidence](../planning/reference/evidence.md)
- [project notes](../planning/reference/project-notes.md)

The scripts are `node <plan>/scripts/testlock.ts` and `${CLAUDE_SKILL_DIR}/../planning/scripts/plan-lint`. The project notes decide isolation, commits, PRs and tickets. Their defaults: no worktrees, no commits, no PRs, no tickets.

## Steps

1. **Load.**
   - **Plan:** the path given as the argument. Otherwise, the only plan folder at stage `approved` or `implementing`. Otherwise, list the candidates and ask.
   - Read `PLAN.md`, `STATUS.md` and roles.md. Stop if the stage is not `approved` or `implementing`, then set it to `implementing`.
   - Run `plan-lint` on the plan folder. Stop on errors.
   - **Resume.** Pick up each sub-plan that isn't `done` at its status:

     | Status | Resume at |
     |---|---|
     | `todo` | 3.1 |
     | `red` | 3.2 |
     | `locked` | 3.4 |
     | `green` | 3.5 |
     | `reviewed` | 3.7 |
     | `blocked` | step 5, from the open dispute file |

     Then:
     - Stop if the private area is missing or a fingerprint doesn't match `fingerprints.txt`.
     - At `green`, holdout files that are present but not locked get locked now; a missing holdout body is written by the reviewer at 3.6.
     - Dead agents are replaced by fresh ones. A replacement reviewer gets the previous review and the diff.

2. **Delegate.** By default, each ready sub-plan goes to a fresh **sub-plan lead** (roles.md), which runs 3.1-3.7 with its own agents. Your context holds only statuses and the leads' reports.
   - **Lead brief:** paths only: this skill file, the sub-plan, the plan folder, the private area, the checkout, the gate directory and `base_sha`, plus its resume status. Don't paste file contents.
   - **Lead report:** at most 10 lines: status reached, gate result, fingerprint, review verdict, changed paths, and any blocker or question.
   - **Yours alone:** `STATUS.md`, the stage, commits, merges, PRs, tickets, disputes, spec changes and owner questions. When a lead returns, check the fingerprint and rerun the gate yourself (send output to a log; print the result, and the last 20 lines on failure), then commit and set `done` as in 3.7.
   - **No nesting:** if a lead reports it can't spawn agents, run 3.1-3.7 yourself.

   An implementer agent does every `kind: code` sub-plan. Without a lead, you may implement a sub-plan yourself only within the main-session limit (roles.md): under 50 lines, with the code given in the plan. Even then, the test author and reviewer stay separate agents.

3. **Run each ready sub-plan.** "You" in 3.1-3.7 means the lead where there is one. A sub-plan is ready when every `depends_on` is `done`. With `Isolation: worktree per sub-plan`, run ready sub-plans in parallel, one worktree each. With `one worktree per plan`, run them one at a time in that worktree. Otherwise, run them one at a time in the current checkout. When one starts, set `base_sha` to HEAD.

   Brief every agent with:
   - the sub-plan path, `PLAN.md`, `SPEC.md` and the plan's `STANDARD.md` (a section reading `Standard.` means that file's section);
   - the checkout and the directory the gate runs from;
   - `base_sha`;
   - its roles.md row, plus "Safety";
   - "rtk command rewrites are normal", where the project uses rtk.

   **Batch sub-plans** (layout.md) run each `## Batch` row as its own pass through 3.1-3.7, in parallel where isolation allows: the brief names the row, and every gate call adds the row number. Keep each row's status in the table and the frontmatter `status` at the least advanced row's.

   The test author and the reviewer also get "Keeping tests honest". The reviewer and the arbiter get the private area's path; implementer briefs leave it out. Update `status` at each stage.

   1. **Red.** The test author does the project's first step, if any, then writes the visible tests and stubs. It writes its guesses to `findings/SP-NN-guesses.md`. Run `node gate.ts SP-NN red` yourself. Send any guess that would change a file, a signature or an assertion to a top-tier planner before going on. Set `status: red`.
   2. **Test review.** The reviewer checks the tests against roles.md "Review, then lock". Wrong tests go back to the test author. Done when the reviewer approves every test, including each `Red: passes`.
   3. **Lock.** Run `node testlock.ts lock <plan> SP-NN <Lock paths>`. Write the fingerprint to `fingerprints.txt`. Set `status: locked`.
   4. **Green.** The implementer makes `node gate.ts SP-NN green` pass. A reported `blocked` sets `status: blocked` and goes to step 5. When it reports a passing gate, set `status: green`.
   5. **Verify.** Check the fingerprint, then run the green gate yourself. If it fails, send it back to the implementer with the gate output.
   6. **Review.**
      - Continue the same reviewer. It writes the holdout bodies from `REVIEW-FOCUS.md` and copies them in (roles.md "Holdout"); lock them right away, and replace the fingerprint.
      - It runs the gate, then reviews by review.md and writes `reviews/SP-NN-review.md`.
      - Run `plan-lint file` on the review, and send it back if it fails.
      - On `approve`, set `status: reviewed`. A `blocked` verdict goes to a top-tier planner, or to the owner if it needs them.
   7. **Fix.** `changes needed` goes back to the implementer. A second failed review escalates the tier (roles.md "Escalation"). Done when the review says `approve` and your own green gate run passes. Then:
      - With `Commits: one per sub-plan`, commit. With a worktree per sub-plan, merge the commit into the plan branch and rerun the gate there.
      - Set `status: done`, and update `STATUS.md`.

4. **Final review.** When every sub-plan is `done`, set the stage to `final review`. Run every sub-plan's green gate, `node testlock.ts verify <plan> all` and `plan-lint`. Then a top-tier final reviewer reviews the whole change by review.md, against `SPEC.md`, `REVIEW-FOCUS.md` and `decisions/`, and writes `reviews/FINAL-review.md`. Its findings become new sub-plans that go through the same loop. Add recurring findings to the review-history file (review.md "Closing the loop").

5. **Disputes**, at any point.
   - Run `plan-lint file` on the dispute, and return it to its author if it fails.
   - Send it to a fresh top-tier arbiter, together with the sub-plan, the test, the TEST-PLAN row and the SPEC.md section.
   - Apply the ruling (roles.md). Other sub-plans keep running.

6. **Spec changes**, at any point.
   - Record the owner's change as a decision that supersedes the old one, then update `SPEC.md`.
   - A top-tier planner revises the sub-plans named in the decision's **Affects**.
   - An arbiter makes any change to a locked test, followed by a relock.
   - Work that's already done gets a new sub-plan.

7. **Finish.**
   - With `Commits: one per plan`, make the single commit; open a PR if the notes say so; update the ticket if the notes name one.
   - Set the stage to `awaiting merge` (or `done` when there's nothing to merge), and list what the owner must do.
   - Remove the worktrees and the private area after the owner accepts.

## When to stop and ask the owner
- The spec is silent on a dispute.
- A fingerprint doesn't match.
- A sub-plan still fails after a fresh implementer and a re-plan.
- A step would need credentials, secrets, money, network access beyond the gate's, or anything irreversible.

Keep going on every sub-plan the blocker doesn't touch.
