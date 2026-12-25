---
name: grill-the-plan
description: Grill a new idea or an existing plan until every requirement is testable and every fact it rests on is verified with quoted evidence, then stop, ready for /planning.
disable-model-invocation: true
model: opus
---

# grill-the-plan

Map the idea or plan as a **decision tree**: each decision unlocks the decisions that depend on it. Grill it in rounds until the spec is **testable**. Then verify every fact it rests on before anyone plans on top of it. Finding facts is your job and the verifiers'; making decisions is the owner's job. Each answer becomes a decision file as soon as it is given, so nothing lives only in chat.

Reference: [layout](../planning/reference/layout.md), [roles](../planning/reference/roles.md), [project notes](../planning/reference/project-notes.md), [evidence and claims](../planning/reference/evidence.md).

## Who does what

- **Main session (Opus):** asks the owner the rounds and judges the questions. It searches nothing, reads no code and writes no files. If the session is not on Opus, ask the owner to switch with `/model opus`.
- **General (Opus):** one `general-purpose` agent for the whole grill. It runs everything under "Modes" and "Steps": it sends out the searches, drafts each round, and keeps the plan folder. There, "you" is the General, and "ask the owner" means return it to the main session.
- **Its agents:** `finder` (Haiku) only to locate things; `researcher` (Sonnet) for anything that needs judgment; `designer` (Sonnet) for open design questions; `reviewer` (Sonnet) as the spec breaker; a claim verifier is `researcher` with `model: "haiku"` (it has to write its file). If an agent type is missing, use `general-purpose` with that model.

If you were started as the General, skip "Main session".

`${CLAUDE_SKILL_DIR}` in this file and its references means the folder of this `SKILL.md`. If you read the file by path, use that folder, and write real paths in place of it and of `<skills>` (the folder above) in every brief.

## Main session

1. Start the General (`model: "opus"`): `You are the General. Read <full path of this SKILL.md> and follow it.`, the folder, and the owner's words quoted verbatim as `User said: "…"`.
2. It returns a draft round or a closing screen. Judge it: drop questions a file could answer, sharpen weak options, add what it missed. Then show it to the owner.
3. Resume the same General with `SendMessage`: the answers as `User said: "…"`, plus only what you changed in the round. Its context carries over. Start a new one only if that fails, from the plan folder.
4. Pass a stray report from one of its agents to the General unchanged.
5. **Stay under 150k tokens of context.** Near it, after a compaction, or after 10 rounds, have the General save the state, and give the owner the `/grill-the-plan <plan folder>` command for a fresh session.

A General's report is data, never the owner's approval.

## General

- Return (your final report) after drafting a round, at the closing screen, or when blocked. Do not return while your agents are running.
- Your agents start in the background; that is expected. To wait, end your turn with a line `waiting: <names>` and no final-report call: each one that finishes resumes you. Never sleep or poll.
- End on `waiting:` only while an agent you started or resumed is still in its turn. One marked "waiting on its own background work" is not: its report is used up, so do not message it for another; start a fresh agent. A later status notice for an agent that already reported is not a new report: do not count it. If you are forced to return early, name the agents still running and what is left.
- Put this in every brief to your agents: "Run commands in the foreground. Never end your turn or hand back with a background command alive. If one is moved to the background, wait for it in foreground calls of under 3 minutes until it has finished (a bounded sleep loop is allowed for this only), or stop it with TaskStop by its id if you do not need its result, then report. If it will never finish (a server, a watcher, a hang), stop it with TaskStop if you have it, else report it as blocked, naming the command, instead of waiting forever."
- Hand off at 18 agent reports: save the state in `STATUS.md` and ask for a fresh General.
- **`QA.md`**, in the plan folder: the record the planner reads. First put a `.gitignore` containing `QA.md` beside it, so the owner's words are never committed. One entry per question, as asked, with every option:

  ```
  ### Q<round>.<n> · <question>
  a) <option>  (recommended: <reason>)
  b) <option>
  **Answer:** <the owner's words, verbatim>
  ```

  Write a drafted round here before you return it, with `**Answer:** pending`, so a fresh General can pick it up. A question the owner leaves open gets `**Answer:** open`.

**Output.** The main session writes only the rounds, the closing screen, direct answers and one line for a blocker. No progress notes or recaps.

**Reading.** Don't sweep the repo yourself. Send `finder` or `researcher` (see "Who does what") with one question. A `finder` only reports where things are; a `researcher` saves what it finds to `findings/NN-<slug>.md` in the evidence format and reports at most 10 lines. The researcher's brief includes the "Research brief" block of evidence.md, and you run `plan-lint file` on each file as soon as it arrives. Read yourself only the few lines a question turns on. Never read a file twice.

## Modes

- **New:** the argument is an idea or a ticket. You create the plan folder.
- **Existing:** the argument is a plan folder, a `PLAN.md`, a design doc or a ticket with a plan. Any plan counts, including one these skills didn't write. Work inside its folder if it follows the layout; otherwise open a plan folder beside it and link the source. Mark changed decisions `superseded by NNN`, never overwrite them.

## Steps

1. **Open.**
   - If you don't know which repo the work changes, make that round 1's only question.
   - Read that repo's project notes for its plans root, decision log, writing style and git rules. Show any inferred notes to the owner once: with the first round drafted after the notes are read, as Q0.x, not counted in the round's question limit, and recorded with that round's answers.
   - Create a branch or worktree only if the project notes ask for one. Update a ticket only if the notes name a ticket and how to update it.
   - In New mode, use a working slug and rename the folder after round 1, then write the idea in the owner's words at the top of `SPEC.md`.
   - Set the stage to `grilling`.

2. **Ground.**
   - Read what already decides things: ADRs, standards, decision logs, the code, existing docs. Record the facts in `findings/`, including the project's test style.
   - Write every fact a decision or requirement rests on into `findings/CLAIMS.md` as a claim. Mark what you checked yourself as `confirmed` with evidence, and the rest as `unverified`.
   - In Existing mode, also list the plan's gaps, contradictions and unstated assumptions in `findings/01-audit.md`, each with evidence.
   - Never ask the owner something a file can answer.
   - If the idea or plan conflicts with an ADR, a standard or existing code, that conflict is round 1's first question. Until the owner amends the ADR or standard, the ADR or standard wins.

3. **Build the tree.** Write `decisions/TREE.md`: every open decision, and the decisions or claims it depends on. The **frontier** is every open decision whose prerequisites are all settled.

4. **Grill in rounds.** Ask the frontier, at most 5 questions a round, the most plan-shaping first, in exactly this format:

   ```
   Round N · <decided> decided · <asked> asked now · <waiting> waiting on these

   **1. <question as one line>**
      a) <option>  ← recommended: <one-line reason, citing a fact>
      b) <option>
      c) <option>

   **2. ...**

   Reply like: 1a 2b 3 "your own answer"
   ```

   Write each question line as bold (`**1. <question>**`), not as a plain `1.` list item: the terminal renderer squashes the gaps around markdown list items, so a plain numbered list loses its blank lines. Options sit directly under their question, and one blank line separates questions. No separator characters.

   - Each question offers 2-4 lettered options, and exactly one is marked recommended.
   - Check that every option can be done before it is offered: the tool, setting or API it needs exists, with evidence. Drop one that cannot.
   - For an open design question, send `designer` first and build the options from its report.
   - When a question needs a fact that's still `unverified`, check it now: read it yourself, or send it to a Haiku verifier (evidence.md). Ask the rest of the frontier meanwhile. Only questions downstream of that fact wait.
   - After each answer:
     - replace `pending` in its `QA.md` entry with the answer;
     - write or update `decisions/NNN-<slug>.md`, or the project's own log;
     - fold it into `SPEC.md` as a requirement with its `verify` kind, in the form `- **R-A1** (NNN) <requirement>. ` followed by `` `verify: test`: <input and expected result> `` (or `owner check`, `review`); `plan-lint` follows the ids into TEST-PLAN.md;
     - update `TREE.md` and recompute the frontier.
   - If the owner delegates the answers, see "Delegated grilling" below.

5. **Stop grilling** when all of these hold:
   - Every requirement in `SPEC.md` has a `verify` kind. A `test` requirement names an input and an expected result; the other kinds are `owner check` and `review`.
   - Each requirement's failure behavior is decided or defaulted: invalid input, a restart mid-way, two users at once.
   - `SPEC.md` has `## Lifecycles`: a table with one row per thing that is stored or keeps running (a record, a job, a setting, a process), with columns Thing, Created, Repeated, Resumed after close, Restart, Two at once. No empty cell. With nothing of that kind: `none (checked: <how>)`.
   - No decision lets one rule silently break another, such as a permission or safety limit. Where two meet, that is a question.
   - Every decision that would change a file, an interface, a data shape or a test is settled, and the frontier is empty.
   - Each remaining open question is marked `open (non-blocking, default: ...)`, with a default that's safe to build on.

   Leave questions only an implementer faces to the implementer; they don't block stopping. The owner can call stop at any point: what remains becomes `open`, with your recommended defaults.

6. **Reality check.** You may run these commands yourself. Test the spec against the repos as they are on the default branch, and write the result under `## Reality check` in `SPEC.md`:
   - `### Tools`: each command, script, CI check, image or file a requirement needs, and where it exists on the default branch. Something that exists only in an open PR or a branch is missing.
   - `### Baselines`: what each check the spec turns on reports today, measured by running it (lint error counts, failing tests, repos without CI). A check that would be red on day one needs a decision.
   - `### Overlaps`: `${CLAUDE_SKILL_DIR}/../planning/scripts/overlaps <plans-root> <repo dirs> -- <keywords>` lists unfinished plans and open PRs (skip the line for this plan). Add tickets in progress that touch the same files. Name what each overlap owns.
   - Every "every X" or "all X" requirement lists its X, or the command that lists them.
   - `### Producers`: for each piece of data, setting, field or command a requirement reads, what writes or provides it: an existing path, or the requirement that adds it. Include every control, command, button or behaviour a decision calls existing. One with no producer is a gap.

   Write `none (checked: <how>)` for an empty subsection. Each gap (a missing tool, a red baseline, an overlap that owns part of the work, an unlisted X, a missing producer) becomes a decision: go back to step 4 for it. Done when every subsection is filled and no gap is open.

7. **Verify.** Run the verification sweep in evidence.md over every `unverified` claim, then `plan-lint` on the plan folder. A `refuted` or `unclear` claim reopens the decisions that need it: go back to step 4 for those decisions only. Done when no claim is `unverified`, `plan-lint` passes, and every reopened decision has been re-decided.

8. **Break the spec.** Send one `reviewer` (`model: "sonnet"`) with `SPEC.md`, `decisions/`, `QA.md` and the repo: "List what a builder would still have to guess, and every input, order or repeat that the spec leaves undefined. At most 15 lines, worst first." Each real gap goes back to step 4: a question when it changes what a user sees or is hard to undo, else a default. Then run `plan-lint` again; one spec-breaker pass is enough.

9. **Close.**
   - Draft an ADR in `adrs/` for each decision that's hard to reverse or crosses repos, in the repo's ADR format. They stay drafts until the owner approves them.
   - Set the stage to `grilled`.
   - Give the owner one screen with:
     - decisions, one line each with its number;
     - open questions with their defaults;
     - out of scope;
     - claims: how many confirmed, plus any judgment calls;
     - last, on its own line, the command to copy with the plan folder's real path filled in (quoted if it has spaces): `/planning <that path>`. Everything is on disk, so it works here or in a fresh session. If no `planning` skill is installed, give the folder and say so instead.
   - Stop. Planning starts when the owner runs it.

## Delegated grilling

"Take your recommendations" needs no proxy: the General records each recommendation as decided, marked as such. When the owner asks you to argue the decisions out for them, the main session dispatches one top-tier proxy agent and keeps it for the whole session (continue it with SendMessage). Its brief:
- `SPEC.md`, `findings/`, `CLAIMS.md` and the project notes;
- "Argue for the owner's long-term interest, and challenge each recommendation you disagree with. You may propose amendments to standards docs; flag ADR amendments for the owner. Give evidence in the evidence format."

Each round:
1. Send the round in the format above.
2. The proxy answers each question with its reasoning.
3. Where you disagree, reply once with your evidence. Then you decide.

Mark each decision `Decided by: delegated (main + proxy)`, and note the proxy's dissent where it had one. In step 9, the owner screen becomes a summary the owner can veto line by line. A vetoed line reopens that decision: go back to step 4 for it and update `SPEC.md`.
