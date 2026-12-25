# skills

Personal Claude Code skills, used in every project.

| Skill | What it does |
|---|---|
| `/grill-the-plan` | Grills a new idea or an existing plan in rounds until every requirement is testable, then verifies every fact it rests on with quoted evidence (Haiku verifiers). One long-lived General does the searching and writing; the questions and answers are kept in a git-ignored `QA.md`. Stops before planning. |
| `/planning` | Turns a settled spec into a plan folder of self-contained sub-plans, built by `/dictator` (lean, default) or `/implement` (`strict`). |
| `/implement` | Builds an approved plan, one sub-plan at a time: red tests, test review, locked tests, green code, gate, review. |
| `/chief-alone`, `/chief-together` | Chief-of-staff modes for running several tickets through sub-agents. |
| `/dictator` | The main session only directs: sub-agents investigate, build, review and land the work. Works with any models. |

`planning/scripts/plan-lint` checks plan folders and agent reports deterministically: evidence quotes, structure, factual findings and size caps.

Other scripts in `planning/scripts/` (tests: `planning/scripts/tests/run.sh`):
- `gate.ts` is the generic gate engine each plan copies; the plan's commands go in `gate-conf.ts` (see `gate-conf.example.ts`).
- `new-subplan` writes a sub-plan skeleton with the standard sections filled in.
- `overlaps` lists unfinished plans and open PRs that may overlap a new spec.
- `context-report <session.jsonl>` shows where a session's context went: fixed load, thinking, output and tool results.

Defaults: no ticket system, no commits, no PRs, no worktrees (sub-plans run one at a time); the top model tier is whatever you plan with (Opus or Sonnet). Agents are read-only outside their own files, make no network calls beyond package installs, and never read or print secrets. Each project overrides the defaults in its project notes, a `## Planning` section in `CLAUDE.md` or `AGENTS.md`. Without one, the skills infer your setup from the context you already have (your docs layout, ticket files such as `ENG-123.md`, CI config), show you what they inferred, and propose the section. See [project-notes.md](planning/reference/project-notes.md).

## Agents

Lean sub-agent types in `agents/`.

| Agent | What it does |
|---|---|
| `finder` | Finds code, files, facts and history in a repository and reports where they are. Read-only. |
| `runner` | Runs builds, tests, linters and other checks, or reads long logs and CI output, and reports only what matters. |
| `researcher` | Judges a factual question that needs reading and reasoning, and reports it with evidence. Writes only the findings file it is given. |
| `designer` | Proposes options for an open design question, with costs and a recommendation. Never decides or writes code. |
| `builder` | Implements one clearly specified unit of work, checks it and commits locally if allowed. |
| `fixer` | Fixes review findings and merges reviewed branches, checks the result and commits locally if allowed (a low-effort trial). |
| `reviewer` | Independently checks finished work against its spec and the project's rules, without changing it. |

`reviewer` mentions [rtk](https://github.com/rtk-ai/rtk); it is optional, plain `git diff` works without it.

## Install

```bash
git clone git@github.com:arenalkyle/skills.git
for s in grill-the-plan planning implement chief-alone chief-together dictator; do ln -s "$PWD/skills/$s" ~/.claude/skills/$s; done
mkdir -p ~/.claude/agents && ln -s "$PWD"/skills/agents/*.md ~/.claude/agents/
```

## Status line

[statusline](statusline/README.md) shows effort, context, cache efficiency and turn, session and daily cost. It is a script, not a skill.

Current state: [STATUS.md](STATUS.md).
