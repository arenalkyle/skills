---
name: planning
description: Turn a settled spec into a plan folder of self-contained sub-plans, each one a sub-agent can build test-first, ready for /implement.
disable-model-invocation: true
model: opus
---

# planning

Write the plan for an engineer who has never seen this codebase or this conversation. They write good code once they know the exact interface and the exact test. What they cannot know is what you decided: files, names and signatures, the spec's values, which tests prove each deliverable. A plan is that set of decisions and nothing more. A plan longer than the code it describes has written the code instead.

Reference: [layout, templates, gate and branches](reference/layout.md), [roles and test integrity](reference/roles.md), [project notes](reference/project-notes.md), [evidence and claims](reference/evidence.md). The project notes and repo rules override the first two. The frontmatter `model` covers only the first turn: if planning will span turns (owner review), ask the owner to run `/model opus`.

## Steps

1. **Find the spec.** A `SPEC.md` from `/grill-the-plan`, a design doc, or a ticket with acceptance criteria. Done when every requirement has a `verify` kind and decided failure behavior. A `test` requirement names an input and an expected result; the other kinds are `owner check` and `review`. List each requirement that falls short and ask the owner, or run `/grill-the-plan`.

2. **Open the plan folder** from the layout, and the private area. Copy `${CLAUDE_SKILL_DIR}/scripts/testlock.sh` into its `scripts/`, so the plan carries its own lock tool. Write `STATUS.md` at stage `planning`. Link or copy the spec into `SPEC.md`.

3. **Read the code.** Find the files the spec touches, one existing file per pattern to follow, and the real build, test and lint commands. Record in `findings/00-codebase.md` only what a lookup would not show: conventions, gotchas, the why. Done when every requirement maps to a file path.

4. **Design, then write `PLAN.md`.** Answer each of these in one or two lines, citing the project's standards:
   - **Placement:** which module and package. Use the project's scaffold rather than inventing a layout.
   - **Model:** the types, and who owns them.
   - **Data flow:** where data enters, what transforms it, and where it ends, naming each store.
   - **Concurrency:** which thread or task runs each step, and what passes between them.
   - **Saving:** when state is written, in which transaction, and what happens on failure.
   - **Test layers:** which layer catches each risk.

   Pick the smallest design that meets the spec, and name one rejected alternative. Put the answers under `## Design` in `PLAN.md`, together with the header, Global Constraints (exact values copied from the spec) and the file map. A design that contradicts the project's design doc or ADRs stops for the owner.

5. **Cut sub-plans.** Each one is a deliverable a reviewer could reject while approving its neighbor.
   - **Size by counts.** At most about 5 source files touched, 8 visible tests and 300 changed lines per sub-plan. One-line config or wiring edits and test files don't count toward the 5; don't split a sub-plan just to keep wiring apart. That keeps the implementer at roughly 15% of its context; agents can't measure a percentage, but they can count. Fold setup, config and docs into the sub-plan whose deliverable needs them.
   - **Kind.** Any change to production source is `kind: code` and has at least one visible test.
   - **Bugs.** One sub-plan per root cause. The sub-plan states the reproduction (command, input, observed result) and the root cause in 1-2 sentences. Its first visible test reproduces the bug and fails on an assertion. The fix is the smallest change the root cause needs.
   - **Seams at interfaces.** Where two sub-plans meet, the exact signature appears in both Interfaces blocks.
   - **Model** from roles.md. **Depends on** only what it consumes, so independent sub-plans can run in parallel.
   - **Lock scope.** The test files, plus the shared fixtures and test config those tests rely on.
   - **Tickets.** Where the project uses tickets, create one per sub-plan as the notes say, and fill in `ticket:`. Record `model` in the ticket only if the ticket tool supports it; the sub-plan frontmatter is the source of truth.

   Done when every template section holds decisions, not placeholders.

6. **Write `tests/TEST-PLAN.md`:** one row per requirement, and at least one visible test for each `test` requirement. Compute every formula's expected value yourself, with a script for arithmetic, so the test author only transcribes it. Put the visible test names and assertions in each sub-plan's Tests section.

7. **Review Focus.** In the private area, write `REVIEW-FOCUS.md`: the inputs or failure modes the spec implies that no visible test exercises, most likely first. Cover sub-plans with formulas, concurrency, security, parsing or persistence, up to 5 per plan. Write each one's holdout test body to `holdout/SP-NN/<repo path>`. Put the count in `PLAN.md`.

8. **Write `scripts/gate.sh`** to layout.md "gate.sh". Run it in `red` mode on the current code, in a scratch export or worktree (never the main checkout): a red result is fine, but the script must not crash.

9. **Self-review.** Fix each issue in place:
   - **Coverage:** every requirement has a TEST-PLAN row and a sub-plan.
   - **Steps:** each step lets the implementer write exactly one reasonable thing. A step that decides nothing is a gap. A function body that the signature and tests already fix is a transcript: cut it.
   - **Consistency:** names and types match across every Interfaces block.
   - **Stands alone:** each sub-plan cites paths, never "see above", and its gate is a command.
   - **Proportion:** if code blocks make up most of the plan, replace bodies with signatures and assertions.

   Done when a full pass finds nothing.

10. **Verify the plan's claims.** Add every fact the plan rests on to `findings/CLAIMS.md`: paths, commands, signatures it consumes, report locations. Run the verification sweep (evidence.md) and `plan-lint`. A refuted claim is fixed in the plan before the cold read.

11. **Cold read.** Dispatch one Haiku cold reader on the riskiest Haiku sub-plan, with only that sub-plan, `PLAN.md` and `SPEC.md`. Fix every guess it lists that would change a file, a signature or an assertion. The other sub-plans get their cold read from the test author's guess list during `/implement`.

12. **Hand off.** Choose execution. Every `kind: code` sub-plan gets a separate test author agent. **Native** (this session implements) is allowed for `kind: docs` and `kind: config`, and for code only when the plan has at most 2 sub-plans with no interface between them and the repo lets the main session write code. Otherwise use **subagent-driven**. Write the choice into `PLAN.md`.

    Then give the owner the following, plus any project-notes lines you propose:
    - the plan path;
    - the sub-plan table;
    - the execution choice with its reason;
    - the open decisions.

    After the owner approves, set the stage to `approved`. `/implement` starts from there.
