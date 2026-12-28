---
name: planning
description: Turn a settled spec into a plan folder of self-contained sub-plans, each one a sub-agent can build test-first, built by /kskills:dictator.
disable-model-invocation: true
---

# planning

**Models:** the planner and the plan reviewers run on this session's model, sub-plan writers on Sonnet, lookups and claim checks on Haiku. Your own or the project's model rules win.

Write the plan for an engineer who has never seen this codebase or this conversation. They write good code once they know the exact interface and the exact test. What they cannot know is what you decided: files, names and signatures, the spec's values, which tests prove each deliverable. A plan is that set of decisions and nothing more. A plan longer than the code it describes has written the code instead.

Reference: [layout, templates and branches](reference/layout.md) and [roles, models and safety](reference/roles.md), read at the start. [Project notes](reference/project-notes.md) only when the project has no notes of its own; [evidence and claims](reference/evidence.md) at step 8. The project notes and repo rules override the first two.

**Context budget.** Your context is the plan's bottleneck. Decide in files, not in thinking: a design reasoned out in thinking and then typed into PLAN.md is paid for twice, and a past run spent a third of its context that way. Writers write the sub-plans; Explore agents answer sweep questions; scripts write boilerplate. `scripts/context-report <session.jsonl>` shows where a run's context went. Plan on the session's model; your own or the project's model rules win. After each step, run `<python> ${CLAUDE_SKILL_DIR}/scripts/context-report --now <word>`, with a word you make up once per session or agent. No Python, a failed command and `unknown` all mean unmeasured. The limit is 150k tokens; unmeasured, 10 agent reports since this session or agent started. At the limit, start no agents, let running ones finish, file everything owed, then save `Next:` in `STATUS.md` and the unsettled guesses. A planner then returns `handoff` and the session starts a new one with the same brief; a session planning itself gives the owner `/kskills:planning <plan folder>`.

**Output.** Write only the closing handoff, questions for the owner and one line for a blocker, plus, where this file calls for them, the model question, the no-agents message, the no-Python line and the resume command. No progress notes or recaps.

## Who plans

Before anything else: if this session is not on Opus, or you cannot tell, and the plan folder's `STATUS.md` has no model line for this model, say this, once per conversation, and wait for "go" or a yes to stay:

```
Opus is recommended for this. This session is on <model, or "a model I cannot name">. Switch with `/model opus` and say go, or say yes to stay.
```

When the model cannot be named, say this instead, and ask once more after a bare yes:

```
Opus is recommended for this. This session is on a model I cannot name. Switch with `/model opus` and say go, or tell me which model this is (opus, sonnet, haiku or fable) to stay on it.
```

A kept model is recorded in `STATUS.md` as `- **Model:** <model>, kept on the owner's word`; give a planner that line in its brief.

If this conversation already ran `grill-the-plan` or other long work, don't plan in it. Send one planner sub-agent (agent type `general-purpose`) on the session's model, passed by its short name (`opus`, `sonnet`, `haiku` or `fable`) unless your own or the project's model rules say otherwise, and keep it for the whole plan; start a new one only after it returns `handoff` or fails. Its brief, paths only: this skill's folder, `${CLAUDE_SKILL_DIR}`; read and follow the `SKILL.md` there as the planner, skipping "Who plans", and take that folder wherever the file refers to its own skill folder; the plan folder; the arguments; "You can't ask the owner: send your questions with `SendMessage` to `main` and go on with what is not blocked. Give a final report only for the end, `handoff` or `blocker`; with all work waiting on the owner, end your turn with a line `waiting: owner` and no final report. Without the Agent tool, return `NO-AGENTS` as a `blocker`. To wait for your agents, end your turn with a line `waiting: <names>` and no final report; never sleep or poll. Report at most 10 lines, plus the sub-plan table." You only pass its questions and handoff to the owner, and send the answers back with SendMessage.

On a `NO-AGENTS` blocker, show this:

```
Agents here cannot start other agents, which this needs. Update Claude Code to v2.1.219 or later, or set `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` to 2 or more. I advise against going on without that. Say "proceed" to go on in this one session.
```

Only after the owner says "proceed", plan in this session: say so in one line, and still start the writers, verifiers and reviewers. If none can start, add "This session cannot start agents either, so nothing would be checked independently."

In a fresh conversation, plan here.

## Steps

0. **Read the stage** in the plan folder's `STATUS.md`. `grilling`: ask whether to finish the grill (`/kskills:grill-the-plan <folder>`). `planning`: carry on from the step under `Next:`; a sub-plan that had no plan-lint error when you resumed is written: no later step edits it, review fixes included, without the owner's yes; name its problem and fix under the open decisions. `grilled`, or no folder: plan. Any later stage: ask before replanning. After each step, update `Next:`. Then find Python once, as [evidence and claims](reference/evidence.md) says, and use it as `<python>` in every brief and call. With none, say "No Python 3 found, so quotes are checked by hand.", check quotes by hand and go on.

1. **Find the spec.** If the folder has `QA.md`, read it first: every question the owner was asked, the options, and their answer. Your own questions and the owner's answers go into `QA.md` too, in the grill's form (`### Q<round>.<n>`, the options, `**Answer:**`), verbatim. Where `SPEC.md` says less than an answer, the answer wins and `SPEC.md` is fixed. A `SPEC.md` from `/kskills:grill-the-plan`, a design doc, or a ticket with acceptance criteria. Done when every requirement has a `verify` kind and decided failure behavior. A `test` requirement names an input and an expected result; the other kinds are `owner check` and `review`. `SPEC.md` also has a `## Reality check` (tools on the default branch, measured baselines, overlapping work); plan-lint warns when it's missing. List each requirement that falls short, and a missing reality check. For a source a grill wrote, ask the owner to run `/kskills:grill-the-plan` on them (if it isn't installed, ask the questions yourself). For a ticket or design doc no grill wrote, offer a grill or carrying on. On carrying on, first open the plan folder and set stage `planning` (step 2), then record the answer and write `SPEC.md`, with ids that point to the source, `verify` kinds, Lifecycles and a Reality check, in the format in [layout.md](reference/layout.md). Finding them mid-plan costs the planning context.

2. **Open the plan folder** from the layout. Copy `${CLAUDE_SKILL_DIR}/reference/standard-sections.md` to `STANDARD.md`, so the plan carries its own standard sections. Write `STATUS.md` at stage `planning`. Link or copy the spec into `SPEC.md`, or keep the one step 1 wrote. Write a kept model's line into `STATUS.md`.

3. **Read the code.** Find the files the spec touches, one existing file per pattern to follow, and the real build, test and lint commands. Record in `findings/00-codebase.md` only what a lookup would not show: conventions, gotchas, the why. If the grill left a findings file on the code, reuse it: add only what's missing, and give writers its path too. A sweep question ("which of these 50 items are CI wiring?", "which repos have CI?") goes to an Explore agent that answers in at most 10 lines. Read only the claims the spec's requirements cite. Done when every requirement maps to a file path.

4. **Design in `PLAN.md`.** Write `## Design` into the file first and revise it there; think about one choice at a time, never about the whole design before writing. Answer each of these in one or two lines, citing the project's standards:
   - **Placement:** which module and package. Use the project's scaffold rather than inventing a layout.
   - **Model:** the types, and who owns them.
   - **Data flow:** where data enters, what transforms it, and where it ends, naming each store.
   - **Concurrency:** which thread or task runs each step, and what passes between them.
   - **Saving:** when state is written, in which transaction, and what happens on failure.
   - **Test layers:** which layer catches each risk.

   Pick the smallest design that meets the spec, and name one rejected alternative. Put the answers under `## Design` in `PLAN.md`, together with the header (it has `**Root:**`, the folder evidence paths are relative to), Global Constraints (exact values copied from the spec) and the file map. Put the build, test and lint commands under `## Gates` in `PLAN.md`. A design that contradicts the project's design doc or ADRs stops for the owner.

5. **Cut sub-plans.** Each one is a deliverable a reviewer could reject while approving its neighbor.
   - **Size by counts.** At most about 5 source files touched, 8 tests and 300 changed lines per sub-plan. One-line config or wiring edits and test files don't count toward the 5; don't split a sub-plan just to keep wiring apart. That keeps the builder at roughly 15% of its context; agents can't measure a percentage, but they can count. Fold setup, config and docs into the sub-plan whose deliverable needs them.
   - **Kind.** Any change to production source is `kind: code` and has at least one test. Mark a test that already passes `Red: passes` in TEST-PLAN.md; no one needs to approve it.
   - **Bugs.** One sub-plan per root cause. The sub-plan states the reproduction (command, input, observed result) and the root cause in 1-2 sentences. Its first test reproduces the bug and fails on an assertion. The fix is the smallest change the root cause needs.
   - **Seams at interfaces.** Where two sub-plans meet, the exact signature appears in both Interfaces blocks.
   - **Model.** `haiku` only where the files, signatures and test values leave nothing to decide; `sonnet` otherwise, and always for security, concurrency or data loss. **Depends on** only what it consumes, plus the earlier sub-plan that edits the same file, so independent sub-plans can run in parallel.
   - **Batch** the same change over different files into one sub-plan with a `## Batch` table (layout.md).
   - **ADRs.** Drafts go in `adrs/`; a docs sub-plan moves the approved ones into the repo.

   Write the sub-plan table into `PLAN.md`, and under `## Interfaces` every signature that crosses a sub-plan boundary. Finish both, and `tests/TEST-PLAN.md` (step 6), before any writer starts: a writer that has to guess a type or a dependency costs a rework. Set `risk:` in each sub-plan's frontmatter (layout.md). Scaffold each sub-plan with `scripts/new-subplan`; Gate, Report and Stop and report when stay `Standard.` unless a sub-plan differs.

   Then send the bodies to sub-plan writers (roles.md): one `kskills:builder` (Sonnet) per batch of 3-5 related sub-plans, fewer when the plan has fewer (a chain of dependent ones may share a batch). Write in dependency waves: batches in the same wave run in parallel, and a later wave is given the written sub-plans it depends on. `plan-lint` is this skill's `scripts/plan-lint`, a Python script run as `<python> <path> <plan folder> <workspace root>` (the root evidence paths are relative to); put that full command in each brief. Brief each with the absolute paths of `PLAN.md`, `SPEC.md`, `findings/00-codebase.md`, `tests/TEST-PLAN.md`, layout.md "Sub-plan", its scaffolds and the decisions they rest on, plus: "Fill every section with decisions, about 1,000 words at most per sub-plan. Copy signatures from PLAN.md and test values from TEST-PLAN.md exactly. Read only the files a sub-plan's Read first names. Run plan-lint on the plan folder and leave no error in your own files; others' errors are not yours. Return plan-lint's summary line and a list of the guesses you made, nothing else." Record every guess in `findings/GUESSES.md` as a row `| SP | Guess | Resolution |`, and give each a resolution: fixed (in `PLAN.md` first, then in the sub-plans), asked the owner, or `builder decides: <why>`. Read a written sub-plan yourself only where a guess or a plan-lint error points.

   Done when plan-lint reports no sub-plan errors and every guess is settled.

6. **Write `tests/TEST-PLAN.md`:** one row per requirement with its id (`R-A1`) in the first column, and at least one test for each `test` requirement. Compute every formula's expected value yourself, with a script for arithmetic, so the builder only transcribes it; put those values under the table. Each sub-plan's writer puts the test names and assertions in its Tests section, from TEST-PLAN.md. A failure mode the spec implies that these tests miss goes into TEST-PLAN.md too, before the writers start.

7. **Self-review.** Run `plan-lint` first and fix its errors. Fix each of its warnings (no source, shared file without an order, over size) or give the reason in `PLAN.md`. Then check what a script cannot, and fix each issue in place:
   - **Coverage:** every requirement has a TEST-PLAN row and a sub-plan.
   - **Steps:** each step lets the builder write exactly one reasonable thing. A step that decides nothing is a gap. A function body that the signature and tests already fix is a transcript: cut it.
   - **Consistency:** names and types match across every Interfaces block.
   - **Producers:** everything a sub-plan consumes (a type, field, setting or command) exists in the code or is produced by a sub-plan it depends on.
   - **Stands alone:** each sub-plan cites paths, never "see above", and the commands it must pass are under `## Gates`.
   - **Proportion:** if code blocks make up most of the plan, replace bodies with signatures and assertions.

   Done when a full pass finds nothing.

8. **Verify the plan's claims.** Add to `findings/CLAIMS.md` only the facts the plan rests on that no one has confirmed: paths, commands, signatures it consumes, and literals copied from source into a sub-plan (a loop, a list, a regex). Cite the source next to the literal, so plan-lint catches drift. Run the verification sweep (evidence.md), or skip it when there are no such claims, then run `plan-lint`. Brief each claim checker, on Haiku, as evidence.md says, with the ledger format and the full command. A refuted claim is fixed in the plan before the re-review.

9. **Re-review.** After every other fix, so nothing is patched unread. Take the sub-plans whose `risk:` is not `none`, the worst first, and send at most 3 `kskills:reviewer` agents on the session's model, about 8 sub-plans each, related ones together. Each gets those sub-plans, `PLAN.md`, `SPEC.md`, `QA.md` and this brief: "Read code only where a sub-plan cites it. For each problem give the input or order of events, the wrong result and the fix: what a builder would have to guess, what breaks on repeat, resume, restart or two at once, and where two sub-plans disagree. At most 25 lines, worst first. Change nothing."
    - One fix round. Then resume each reviewer that found a problem (`SendMessage`) to check only its own problems and the fixed lines.
    - Run `plan-lint` again.
    - Name any risky sub-plan that got no review in the handoff. With none risky, review the single riskiest one.

10. **Hand off.** Write the execution line in `PLAN.md` from the project notes (isolation, commits, PRs). Run `plan-lint` on the plan folder until it passes.

    Then give the owner the following, plus any project-notes lines you propose:
    - the plan path;
    - the sub-plan table;
    - the execution choice with its reason;
    - the open decisions;
    - the ADR drafts: approving the plan approves them, except those the owner names, which leave the docs sub-plan.

    After the owner approves, set the stage to `approved`; `QA.md` stays. `/kskills:dictator <plan folder>` starts from there. Name that command with the real folder path. If that skill isn't installed, say so and name what is.
