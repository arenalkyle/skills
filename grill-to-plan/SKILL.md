---
name: grill-to-plan
description: Grill the owner on an idea until every requirement is testable, recording each decision in a plan folder, then write the plan with /planning.
disable-model-invocation: true
model: opus
---

# grill-to-plan

Grilling and planning in one run, sharing one plan folder. Grilling ends when the spec is **testable**, not when the questions run out. Each answer becomes a decision file as it is given, so nothing lives only in chat.

Reference: [layout](../planning/reference/layout.md), [roles](../planning/reference/roles.md). Run in the main session: the owner answers every round. The frontmatter `model` covers only the first turn: unless the session is already on Opus, ask the owner to run `/model opus` before round 1.

## Steps

1. **Open the plan folder.** If the repo the idea changes is unknown, ask that in round 1 before creating anything. Read that repo's project notes ([project-notes.md](../planning/reference/project-notes.md)) for its plans root, decision log, writing style and git rules. Create the plan's branch or worktree as the notes say, and move the ticket to its in-progress status, if there is one. Use a working slug and rename the folder after round 1. Set the stage to `grilling`, and write the idea in the owner's words at the top of `SPEC.md`.

2. **Ground.** Load `mattpocock-skills:grilling` for the questioning style. Before the first round, read what already decides things: the repo's ADRs, decision notes, code, and existing docs. Record facts in `findings/`. Never ask the owner what a file can answer. If the idea or ticket conflicts with an ADR, a standard or existing code, that conflict is round 1's first question. Until the owner amends the ADR or standard, it wins.

3. **Grill in rounds.** If the owner delegates the answers, see "Delegated grilling" below. List the questions numbered in chat, at most five a round. Put the most plan-shaping question first, and give your recommended answer with each one. After each answer:
   - Write or update `decisions/NNN-<slug>.md` (or the repo's own decision log, if layout.md "Where" names one). A changed answer is marked `superseded by NNN` and kept.
   - Fold the decision into `SPEC.md` as a requirement with its `verify` kind.
   - Research any new unknown into `findings/` before the next round.

4. **Stop grilling** when all of these hold:
   - Every requirement in `SPEC.md` has a `verify` kind: `test` (it names an input and an expected result), `owner check` or `review` (for what no test can show, such as feel or wording).
   - Each requirement's failure behavior is decided or defaulted: invalid input, restart mid-way, two users at once.
   - Every question that would change a file, an interface, a data shape, or a test is decided.
   - Each remaining open question is marked `open (non-blocking, default: ...)`, and the default is safe to build on.
   - The owner confirms a one-screen summary with three lists: decisions (one line each, with its number), open questions with their defaults, and out of scope.
   Leave questions only an implementer faces (naming inside a function, which loop to use) to the implementer; they don't block stopping. The owner can call stop at any point: what remains becomes `open` with your recommended default.

5. **Draft ADRs.** For each decision that is hard to reverse or crosses repos, write `adrs/<slug>.md` in the repo's ADR format. They stay drafts until the owner approves.

6. **Plan.** Read `${CLAUDE_SKILL_DIR}/../planning/SKILL.md` and follow it from step 2, with `SPEC.md` as the spec. Step 1 is already met.

## Delegated grilling

When the owner hands the decisions to you, dispatch one Opus proxy agent and keep it for the whole session (continue it with SendMessage). Its brief:
- `SPEC.md`, `findings/` and the project notes;
- "Argue for the owner's long-term interest. Challenge each recommendation you disagree with."

Each round:
1. Send the numbered questions, each with your recommendation.
2. The proxy answers each one with its reasoning.
3. Where you disagree, reply once with your evidence. Then you decide.

Mark each decision `Decided by: delegated (main + proxy)`, and note the proxy's dissent where it had one. Step 4's owner confirmation becomes a summary that the owner can veto line by line. Implementation doesn't wait for it, but a veto counts as a spec change (`/implement` step 6).
