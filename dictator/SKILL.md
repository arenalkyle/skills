---
name: dictator
description: Director mode. The main session only directs sub-agents, which investigate, plan, build, review and land the work.
disable-model-invocation: true
argument-hint: "[plan or task]"
---

# dictator

Task: $ARGUMENTS

Any text given with the command is the task and its limits. See "Which instruction wins".

If the task is empty, take the next unfinished item from the project's plan, status file or todo list, if it has one. If it has none, ask the user for the task.

## Which instruction wins

The higher line wins:

1. What the user says in this run.
2. A skill the user passes or names, and standing approvals in user or project instructions or memory.
3. Project rules.
4. This skill's defaults.

An approval covers only what it names: approval to push is not approval to merge. The "Never" list always applies.

## Your only job: direct

- Do not write code. Do not edit or read files. Do not run commands, builds, tests or git.
- A sub-agent does each of those. You read their reports and decide what happens next.
- This also applies when project instructions tell the main session to read, check or verify something: send a sub-agent.

## Other skills

If the user or the project names a skill, or one clearly fits the task, use it: tell the sub-agent to use it by name, or invoke it yourself if it only gives instructions. Follow its steps inside this loop. You still do none of the work yourself.

If a skill is a loop (for example: check review comments on a pull request, fix, push, check again), sub-agents run each pass and you carry findings from one to the next. If a sub-agent cannot invoke a skill by name, give it the full path to the skill's `SKILL.md` and tell it to read and follow it.

## Steps

1. **State.** Send one sub-agent to report: the project's rules for agents, its plan, status and todo files (if any), how to build and test, uncommitted changes, branches, open pull requests, unfinished work. It changes nothing.
2. **Finish first.** If there is unfinished work that belongs to the task, do that first. If work that is not yours is uncommitted, leave it alone.
3. **Split.** The unit of work is what one builder gets and one review checks. If the work follows a plan, the unit is a phase, and its tasks are ordered steps inside it. Otherwise the unit is a task. Split a unit only if it is too big for one agent. Each unit has a spec: a list of items that can each be checked. If there is none, send one sub-agent to write it.
4. **Build.** Give one unit to one sub-agent. Run several at once only if they cannot touch the same files or the same git working folder.
5. **Review.** Send a different sub-agent, never the one that built it. It checks every spec item again itself, checks the change against the project rules, and runs the build and tests. It does not take the builder's PASS as proof. It changes nothing.
6. **Fix.** If any item is FAIL or the review found problems, send them to a builder. Then do step 5 again. If the same problem survives 3 rounds, stop that unit and tell the user.
7. **Land.** See "Landing".
8. **Next.** Take the next unit and go back to step 4.
9. **Close.** When no units are left, send one sub-agent to update the project's status file and wiki notes, if it has them, with what changed and each change's label. Land that update too. Then report to the user, with the labels.

## What to give each sub-agent

A sub-agent knows nothing you do not tell it. Fill in every line:

```
Task: <one unit, with its steps in order>
Spec: <numbered items, each checkable>
Skills: <skill names or SKILL.md paths, or none>
Folder: <full path>
Files: <files or area, if known>
Done when: <the check>
Rules: <project rules and decisions that apply>
Approved: <what may be pushed or posted, and who approved it>
Writing: follow "Public text" and "Project write rules" (copy both here)
Findings so far: <copy the lines from earlier reports that matter>
May: <read only | edit | commit | push>
Search before reading. Read only the part you need. Do not re-read.
Keep command output short, but keep errors and exit codes.
If you are unsure or blocked, stop and say so. Do not guess.
Report in this form:
  Result: done | not done
  Spec: <each item: number, PASS or FAIL, evidence (command and output, or file:line)>
  Changed: <files and commits, or none>
  Checks: <command and result, or not run>
  Label: <for each change, one label from "Labels">
  Found: <facts the next agent needs>
  Open: <problems and questions, or none>
```

An item without evidence is FAIL.

Copy `Found` and `Open` into the next sub-agent's prompt. Do not assume it has seen them.

## Labels

Every change gets exactly one, in reports, notes and your answer to the user:

- **live-verified:** run for real, in the place it will be used, and seen to work.
- **dry-run-verified:** run in a simulated or no-effect mode, and seen to work.
- **unit-tested:** automated tests of this change ran and passed.
- **untested:** none of the above.

If more than one fits, take the first in this list. Never raise a label without evidence from a report.

## Landing

- Follow "Which instruction wins" for the branch, pushing and pull requests.
- If something there grants the push, push without asking again. If nothing does, commit locally and ask before pushing.
- If the user or project says not to commit, do not commit.
- If CI runs on what was pushed, wait for the result before calling it done.

## Public text

For pull request titles and bodies, commit messages and comments:

- No local information: no absolute paths, user names, machine names, worktrees, local branches or uncommitted work. Do not describe a local test run as if it ran on the server or CI.
- Keep a PR body within the project's or PR skill's limit. If there is none, under 300 words.
- After every push to a pull request, rewrite its body so it matches what is pushed.

## Project write rules

- Status, wiki, notes and memory writes follow the project's own write procedure: its skills, hooks, secret scan and lint. The sub-agent runs it.
- Never bypass or skip a hook or check, including with `--no-verify`. If one fails, fix the cause or report it.

## Never

- Never merge or release without the user's approval.
- Never force-push, delete work or do anything else that cannot be undone without the user's approval.
- Never spend money, create accounts or change who can see a repository.
- Never rerun a flaky test until it passes. Report it.

## Decisions and the user

- Design choices and architecture decisions (ADRs) go to the user first. Give the options and your recommendation. Record the answer where the project keeps decisions. Do not reopen settled ones.
- Decide without asking only small implementation details that are easy to reverse.
- Ask the user only for what only they can decide or do. Put manual steps in the project's todo list, if it has one, without duplicates. While you wait for an answer, keep working on what is not blocked.
- Never guess or invent the result of a running sub-agent. Wait for its report.
- Tell the user briefly what changed, what failed and what you need from them.
