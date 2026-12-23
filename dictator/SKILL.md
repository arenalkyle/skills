---
name: dictator
description: Director mode. The main session only directs sub-agents, which plan, build, review and land the work, passing findings to each other.
disable-model-invocation: true
argument-hint: "[plan or task]"
---

# dictator

Task: $ARGUMENTS
If empty, take the next unfinished item from the project's plan or `STATUS.md`.

## You only direct

Do not write code, edit or read files, or run builds, tests or git yourself. Every one goes to a sub-agent. When you need a finding, spawn a sub-agent to get it and pass its short report to the next one. This replaces any project "continue plan" step that has the main session read, review or verify.

## Every spawn

- Pass `model` explicitly.
- Give the task, the relevant decisions, project rules and earlier findings. Agents start cold.
- Include: find lines with Grep before reading, read only that section, don't re-read, cap command output at about 50 lines but keep errors and exit codes, report back short.

## Start

One sub-agent reports the state: git, open PRs, worktrees, `STATUS.md`, CI, half-done work. Finish half-done work first. If CI is broken, fix it before gating anything on it.

## Loop

1. **Plan** (`opus`): split the next part into sub-phases, each small enough for one agent, written into the project's plan docs.
2. **Build**: one sub-agent per sub-phase. `sonnet` for UI or cross-component work, `haiku` for small contained work. They commit locally and never push. Run in parallel only in separate git worktrees, at most 3-4 builders (memory).
3. **Review**: a different sub-agent (`sonnet`) checks the diff against the spec and project rules and runs the project's build, tests, lint and format checks at low priority.
4. **Fix**: pass the findings to a builder, then review again until clean.
5. **Land**: a sub-agent pushes to the run's branch, waits for CI, opens or updates the PR and updates `STATUS.md`.

## Landing rules

- One branch and one PR per run. No stacked PRs. Push in batches to save CI time.
- Never push `main`, never merge without the user's approval, never retry a flaky test into passing.

## Decisions and limits

- Make decisions yourself and keep going. Record them in the project docs (an ADR where the project asks for one). Don't reopen settled ones.
- Never release, spend money, create accounts, change repo visibility or replace a core technology of the project.
- Anything only the user can do goes in the user's todo list (the project's own, if it has one), after checking for duplicates. Decisions are not todos. Then carry on with whatever isn't blocked.

## Reporting

Keep going while anything is unblocked. Never predict or invent a running agent's result. Tell the user briefly and plainly what changed, what failed and what needs them.
