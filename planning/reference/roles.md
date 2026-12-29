# Roles, models and safety

Shared by `/kskills:grill-the-plan` and `/kskills:planning`. Pass `model` on every Agent call. Every finding, verdict and review item that rests on a file uses the evidence format in [evidence.md](evidence.md), and passes `plan-lint`.

## Model tiers

| Tier | Default | Used for |
|---|---|---|
| **Top** | the session's model (the project notes may fix it) | planner, designer, spec breaker, audit of an existing plan, proxy, plan re-reviewer |
| **Mid** | Sonnet | sub-plan writers, researcher |
| **Low** | Haiku | finder, claim checkers |

The user's or project's own model rules win, for every row.

## Who does what

| Role | Tier | Owns | Never |
|---|---|---|---|
| Grill session | Top | the rounds with the owner, the plan folder, `QA.md` | decides for the owner |
| Plan re-reviewer | Top; at most 3 | finding gaps in the risky sub-plans | fixes them |
| Planner | Top | decisions, SPEC.md, PLAN.md (Design, interfaces, sub-plan table), TEST-PLAN.md, formula values | writes production code |
| Sub-plan writer | Mid, a batch of 3-5 sub-plans each, or fewer | the sub-plan bodies: signatures from PLAN.md, test values from TEST-PLAN.md, the rest from its brief | changes PLAN.md, an interface or a value |

Agent types: `kskills:finder`, `kskills:researcher`, `kskills:designer`, `kskills:reviewer`, `kskills:builder`. If a type is missing, use `general-purpose` with that model.

The builder and reviewer that build the plan are defined by `/kskills:dictator`.

## Safety

These hold for every agent:
- **Read-only by default.** Write only the files your role owns, inside the plan folder or the working checkout. Use no destructive git commands (reset, force push, clean, branch delete) and no commits, unless the project notes' commit policy says so.
- **Local only.** Make no network calls beyond the package installs the build and tests need, as the project notes allow. Post nothing to external services.
- **No secrets.** Never read credential files or secret stores (`.env*`, keys, `~/.ssh`, `~/.aws`, cloud and CLI token files, secret managers). Never print environment variables, tokens or secret values. Put none in any plan file: plan-lint fails a plan that contains a secret-like string.

## When a test and the plan disagree

The spec decides, never the agent that wants the test to pass.
