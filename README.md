# skills

Claude Code skills and agents, installed as one plugin, `kskills`.

| Skill | What it does |
|---|---|
| `/kskills:grill-the-plan` | Grills a new idea or an existing plan in rounds until every requirement is testable, then verifies every fact it rests on with quoted evidence (Haiku verifiers). The session asks and writes while sub-agents do the research; the questions and answers are kept in the plan folder. Stops before planning. |
| `/kskills:planning` | Turns a settled spec into a plan folder of self-contained sub-plans, reviews the risky ones and asks you to approve the plan. After other long work in the session, one planner sub-agent writes it. Built by `/kskills:dictator`. |
| `/kskills:dictator` | The main session only directs: a General sub-agent has other sub-agents investigate, plan, build, review and land the work. It keeps `RUN.md` so a run can be resumed, follows a plan's choices on commits, isolation and pull requests, and never pushes to the default branch. |

`planning/scripts/plan-lint` checks plan folders and agent reports deterministically: evidence quotes, structure, factual findings and size caps.

Other scripts in `planning/scripts/` (tests: `planning/scripts/tests/run.sh`):
- `new-subplan` writes a sub-plan skeleton with the standard sections filled in.
- `overlaps` lists unfinished plans and open PRs that may overlap a new spec.
- `context-report <session.jsonl>` shows where a session's context went: fixed load, thinking, output and tool results. `context-report --now <word>` prints the context size, in tokens, of the agent whose latest shell command holds `<word>`, or `unknown`.

Plan defaults: no ticket system, no commits, no PRs, no worktrees (sub-plans run one at a time); the top model tier is the session's model (see [Models per job](#models-per-job)). Agents are read-only outside their own files and never read or print secrets. Each project overrides the defaults in its project notes, a `## Planning` section in `CLAUDE.md` or `AGENTS.md`. Without one, the skills infer your setup from the context you already have (your docs layout, ticket files such as `ENG-123.md`, CI config), show you what they inferred, and propose the section. See [project-notes.md](planning/reference/project-notes.md).

## Agents

Lean sub-agent types in `agents/`.

| Agent | What it does |
|---|---|
| `kskills:finder` | Finds code, files, facts and history in a repository and reports where they are. Read-only. |
| `kskills:runner` | Runs builds, tests, linters and other checks, or reads long logs and CI output, and reports only what matters. |
| `kskills:researcher` | Judges a factual question that needs reading and reasoning, and reports it with evidence. Writes only the findings file it is given. |
| `kskills:designer` | Proposes options for an open design question, with costs and a recommendation. Never decides or writes code. |
| `kskills:builder` | Implements one clearly specified unit of work, checks it and commits locally if allowed. |
| `kskills:fixer` | Fixes review findings and merges reviewed branches, checks the result and commits locally if allowed. |
| `kskills:reviewer` | Independently checks finished work against its spec and the project's rules, without changing it. |

`kskills:reviewer` mentions [rtk](https://github.com/rtk-ai/rtk); it is optional, plain `git diff` works without it.

## Install

1. First move any older personal copies of these skills and agents out of `~/.claude/skills/` and `~/.claude/agents/`, because a personal copy wins the short name.
2. In a Claude Code session, add the marketplace:
   ```
   /plugin marketplace add https://github.com/arenalkyle/skills.git
   ```
3. Install the plugin:
   ```
   /plugin install kskills@arenalkyle
   ```

## Updating

Run `/plugin marketplace update arenalkyle` in a session, or `claude plugin update kskills@arenalkyle` in a shell. Updates are not automatic by default.

## Working on the skills

To load your own clone in place, run `claude plugin marketplace add <path to the clone>`, then install the plugin as above. Edits take effect at the next session start or `/reload-plugins`, and the plugin serves whatever branch is checked out.

## Models per job

Opus is recommended for the session: on another model, each skill says so and waits for your answer.

| Model | What runs on it |
|---|---|
| The session's | The grill's questions and writing, design proposals, the spec breaker, the audit of an existing plan and the proxy; the planner and the plan reviewers; dictator's General and its reviews of risky work |
| Sonnet | Fact finding, sub-plan writers, dictator's other reviews and most building |
| Haiku | Lookups, claim checks and running checks |

A sub-plan names its own builder's model. Your own or the project's model rules win.

## Needs

- Python 3. Without it, quotes are checked by hand.
- Git Bash on Windows.
- `gh`, optional: without it, `overlaps` lists no open PRs.

## Status line

[statusline](statusline/README.md) shows effort, context, cache efficiency and turn, session and daily cost. It is a script, not a skill, and the plugin does not install it: copy it by hand, as its README says.

Current state: [STATUS.md](STATUS.md).
