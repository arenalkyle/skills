---
name: planning
description: Turn a settled spec into a plan folder of self-contained sub-plans, each one a sub-agent can build test-first, built by /dictator (lean, the default) or /implement (strict).
disable-model-invocation: true
---

# planning

Write the plan for an engineer who has never seen this codebase or this conversation. They write good code once they know the exact interface and the exact test. What they cannot know is what you decided: files, names and signatures, the spec's values, which tests prove each deliverable. A plan is that set of decisions and nothing more. A plan longer than the code it describes has written the code instead.

Reference: [layout, templates, gate and branches](reference/layout.md) and [roles and test integrity](reference/roles.md), read at the start. [Project notes](reference/project-notes.md) only when the project has no notes of its own; [evidence and claims](reference/evidence.md) at step 10. The project notes and repo rules override the first two.

**Context budget.** Your context is the plan's bottleneck. Decide in files, not in thinking: a design reasoned out in thinking and then typed into PLAN.md is paid for twice, and a past run spent a third of its context that way. Writers write the sub-plans; Explore agents answer sweep questions; scripts write boilerplate. `scripts/context-report <session.jsonl>` shows where a run's context went. Plan on the top tier (roles.md): the session model, Opus or Sonnet as the project notes say.

**Output.** Write only the closing handoff, questions for the owner and one line for a blocker. No progress notes or recaps.

## Who plans

If this conversation already ran `grill-the-plan` or other long work, don't plan in it. Send one planner sub-agent on the top tier (`model: "opus"` unless the project notes say otherwise) and keep it for the whole plan. Its brief, paths only: this skill's folder, `${CLAUDE_SKILL_DIR}`; read and follow the `SKILL.md` there as the planner, skipping "Who plans", and take that folder wherever the file refers to its own skill folder; the plan folder; the arguments; "You can't ask the owner: return your questions and stop. If you can't start agents, write the sub-plans and do the checks yourself. To wait for your agents, end your turn with a line `waiting: <names>` and no final report; never sleep or poll. Report at most 10 lines, plus the sub-plan table." You only pass its questions and handoff to the owner, and send the answers back with SendMessage.

In a fresh conversation, plan here.

## Modes

- **Lean** (default): `/dictator <plan folder>` builds it, one builder and one reviewer per sub-plan. No gate scripts, locked tests, holdouts or private area.
- **Strict** (the argument says `strict`, for work where a test fitted to the code would be costly): `/implement` builds it. Every step below applies as written.

In lean mode:
- **Step 2:** copy `${CLAUDE_SKILL_DIR}/reference/standard-sections-lean.md` to `STANDARD.md`. Copy no scripts and open no private area.
- **Step 5:** scaffold with `scripts/new-subplan --lean` and leave out the `Lock:` line. Mark a test that already passes `Red: passes` in TEST-PLAN.md; no one needs to approve it. Set `model: haiku` where the files, signatures and test values leave nothing to decide; `sonnet` otherwise, and always for security, concurrency or data loss. Put the build, test and lint commands under `## Gates` in `PLAN.md`.
- **Steps 7 and 8:** skip. A failure mode the visible tests miss goes into that sub-plan's Tests.
- **Step 10:** claim only facts that no one has confirmed. Skip the sweep when there are none.
- **Step 11:** the re-review runs in full. There is no test author: the builder is the first to read the other sub-plans.

## Steps

1. **Find the spec.** If the folder has `QA.md`, read it first: every question the owner was asked, the options, and their answer. Where `SPEC.md` says less than an answer, the answer wins and `SPEC.md` is fixed. A `SPEC.md` from `/grill-the-plan`, a design doc, or a ticket with acceptance criteria. Done when every requirement has a `verify` kind and decided failure behavior. A `test` requirement names an input and an expected result; the other kinds are `owner check` and `review`. `SPEC.md` also has a `## Reality check` (tools on the default branch, measured baselines, overlapping work); plan-lint warns when it's missing. List each requirement that falls short, and a missing reality check, and ask the owner to run `/grill-the-plan` on them (if it isn't installed, ask the questions yourself). Finding them mid-plan costs the planning context.

2. **Open the plan folder** from the layout, and the private area. Copy `${CLAUDE_SKILL_DIR}/scripts/testlock.ts` and `gate.ts` into its `scripts/`, and `${CLAUDE_SKILL_DIR}/reference/standard-sections.md` to `STANDARD.md`, so the plan carries its own tools. Write `STATUS.md` at stage `planning`. Link or copy the spec into `SPEC.md`.

3. **Read the code.** Find the files the spec touches, one existing file per pattern to follow, and the real build, test and lint commands. Record in `findings/00-codebase.md` only what a lookup would not show: conventions, gotchas, the why. A sweep question ("which of these 50 items are CI wiring?", "which repos have CI?") goes to an Explore agent that answers in at most 10 lines. Read only the claims the spec's requirements cite. Done when every requirement maps to a file path.

4. **Design in `PLAN.md`.** Write `## Design` into the file first and revise it there; think about one choice at a time, never about the whole design before writing. Answer each of these in one or two lines, citing the project's standards:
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
   - **Model** from roles.md. **Depends on** only what it consumes, plus the earlier sub-plan that edits the same file, so independent sub-plans can run in parallel.
   - **Lock scope.** The test files, plus the shared fixtures and test config those tests rely on.
   - **Batch** the same change over different files into one sub-plan with a `## Batch` table (layout.md).

   Write the sub-plan table into `PLAN.md`, and under `## Interfaces` every signature that crosses a sub-plan boundary. Finish both, and `tests/TEST-PLAN.md` (step 6), before any writer starts: a writer that has to guess a type or a dependency costs a rework. Set `risk:` in each sub-plan's frontmatter (layout.md). Scaffold each sub-plan with `scripts/new-subplan`; Gate, Report and Stop and report when stay `Standard.` unless a sub-plan differs.

   Then send the bodies to sub-plan writers (roles.md): one Mid `builder` per batch of 3-5 related sub-plans (a chain of dependent ones may share a batch). Write in dependency waves: batches in the same wave run in parallel, and a later wave is given the written sub-plans it depends on. `plan-lint` is this skill's `scripts/plan-lint`, a Python script run as `python3 <path> <plan folder> <repo root>`; put that full command in each brief. Brief each with the absolute paths of `PLAN.md`, `SPEC.md`, `findings/00-codebase.md`, layout.md "Sub-plan", its scaffolds and the decisions they rest on, plus: "Fill every section with decisions, about 1,000 words at most per sub-plan. Copy signatures and values from PLAN.md exactly. Read only the files a sub-plan's Read first names. Run plan-lint on the plan folder and fix your files. Return plan-lint's summary line and a list of the guesses you made, nothing else." Record every guess in `findings/GUESSES.md` as a row `| SP | Guess | Resolution |`, and give each a resolution: fixed (in `PLAN.md` first, then in the sub-plans), asked the owner, or `builder decides: <why>`. Read a written sub-plan yourself only where a guess or a plan-lint error points.

   Done when plan-lint reports no sub-plan errors and every guess is settled.

6. **Write `tests/TEST-PLAN.md`:** one row per requirement, and at least one visible test for each `test` requirement. Compute every formula's expected value yourself, with a script for arithmetic, so the test author only transcribes it. Put the visible test names and assertions in each sub-plan's Tests section.

7. **Review Focus.** In the private area, write `REVIEW-FOCUS.md`: the inputs or failure modes the spec implies that no visible test exercises, most likely first. Cover sub-plans with formulas, concurrency, security, parsing or persistence, up to 5 per plan. Write each as a holdout spec: sub-plan, test name, input, expected value (computed, as in step 6) and the failure mode it catches. The reviewer writes the test body after green, against the real fakes (roles.md "Holdout"). Put the count in `PLAN.md`.

8. **Write `scripts/gate-conf.ts`** to layout.md "gate.ts" and `${CLAUDE_SKILL_DIR}/scripts/gate-conf.example.ts`, from the project notes' Gate section. When the notes keep shared profiles, import them and write only the `checks` entries. Run `node gate.ts` in `red` mode on the current code, in a scratch export or worktree (never the main checkout): a red result is fine, but the script must not crash.

9. **Self-review.** Run `plan-lint` first and fix its errors. Fix each of its warnings (no source, shared file without an order, over size) or give the reason in `PLAN.md`. Then check what a script cannot, and fix each issue in place:
   - **Coverage:** every requirement has a TEST-PLAN row and a sub-plan.
   - **Steps:** each step lets the implementer write exactly one reasonable thing. A step that decides nothing is a gap. A function body that the signature and tests already fix is a transcript: cut it.
   - **Consistency:** names and types match across every Interfaces block.
   - **Producers:** everything a sub-plan consumes (a type, field, setting or command) exists in the code or is produced by a sub-plan it depends on.
   - **Stands alone:** each sub-plan cites paths, never "see above", and its gate is a command.
   - **Proportion:** if code blocks make up most of the plan, replace bodies with signatures and assertions.

   Done when a full pass finds nothing.

10. **Verify the plan's claims.** Add every fact the plan rests on to `findings/CLAIMS.md`: paths, commands, signatures it consumes, report locations, and every literal copied from source into a sub-plan (a loop, a list, a regex). Cite the source next to the literal, so plan-lint catches drift. Run the verification sweep (evidence.md) and `plan-lint`. A refuted claim is fixed in the plan before the cold read.

11. **Re-review.** After every other fix, so nothing is patched unread. Take the sub-plans whose `risk:` is not `none`, the worst first, and send at most 3 mid-tier `reviewer` agents, about 8 sub-plans each, related ones together. Each gets those sub-plans, `PLAN.md`, `SPEC.md`, `QA.md` and this brief: "Read code only where a sub-plan cites it. For each problem give the input or order of events, the wrong result and the fix: what an implementer would have to guess, what breaks on repeat, resume, restart or two at once, and where two sub-plans disagree. At most 25 lines, worst first. Change nothing."
    - One fix round. Then resume each reviewer (`SendMessage`) to check only its own problems and the fixed lines.
    - Run `plan-lint` again.
    - Name any risky sub-plan that got no review in the handoff. With none risky, review the single riskiest one.

12. **Hand off.** Write the execution line in `PLAN.md` from the project notes (isolation, commits, PRs). Run `plan-lint` on the plan folder until it passes.

    Then give the owner the following, plus any project-notes lines you propose:
    - the plan path;
    - the sub-plan table;
    - the execution choice with its reason;
    - the open decisions.

    After the owner approves, delete `QA.md` (its lasting decisions are in `decisions/`) and set the stage to `approved`. `/dictator <plan folder>` (lean) or `/implement` (strict) starts from there. Name that command with the real folder path. If that skill isn't installed, say so and name what is.
