# skills

Personal Claude Code skills, used in every project.

| Skill | What it does |
|---|---|
| `/grill-the-plan` | Grills a new idea or an existing plan in rounds until every requirement is testable, then verifies every fact it rests on with quoted evidence (Haiku verifiers). Stops before planning. |
| `/planning` | Turns a settled spec into a plan folder of self-contained sub-plans, sized for one sub-agent each. |
| `/implement` | Builds an approved plan, one sub-plan at a time: red tests, test review, locked tests, green code, gate, review. |
| `/chief-alone`, `/chief-together` | Chief-of-staff modes for running several tickets through sub-agents. |

`planning/scripts/plan-lint` checks plan folders and agent reports deterministically: evidence quotes, structure, factual findings and size caps.

Each project keeps its own conventions (plans root, tickets, gate commands, test report formats) in its project notes. See [planning/reference/project-notes.md](planning/reference/project-notes.md).

## Install

```bash
git clone git@github.com:arenalkyle/skills.git
for s in grill-the-plan planning implement chief-alone chief-together; do ln -s "$PWD/skills/$s" ~/.claude/skills/$s; done
```

Current state: [STATUS.md](STATUS.md).
