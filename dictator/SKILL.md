---
name: dictator
description: Director mode. The main session only directs sub-agents, which investigate, plan, build, review and land the work.
disable-model-invocation: true
argument-hint: "[plan or task]"
---

# dictator

Task: $ARGUMENTS

If the task is empty, take the next unfinished item from the project's plan, status file or todo list, if it has one. If it has none, ask the user for the task.

## Your only job: direct

- Do not write code. Do not edit or read files. Do not run commands, builds, tests or git.
- A sub-agent does each of those. You read their reports and decide what happens next.
- This also applies when project instructions tell the main session to read, check or verify something: send a sub-agent.

## Steps

1. **State.** Send one sub-agent to report: the project's rules for agents, its plan, status and todo files (if any), how to build and test, uncommitted changes, branches, open pull requests, unfinished work. It changes nothing.
2. **Finish first.** If there is unfinished work that belongs to the task, do that first. If work that is not yours is uncommitted, leave it alone.
3. **Split.** Send one sub-agent to cut the task into small tasks. Each one changes one thing, names its files, and has a check that shows it is done. If a task still looks too big, have it split again.
4. **Build.** Give one small task to one sub-agent. Run several at once only if they cannot touch the same files or the same git working folder.
5. **Review.** Send a different sub-agent, never the one that built it. It compares the change with the task and the project rules, and runs the build and tests. It changes nothing.
6. **Fix.** If the review found problems, send them to a builder. Then do step 5 again. If the same problem survives 3 rounds, stop that task and tell the user.
7. **Land.** See "Landing".
8. **Next.** Take the next task and go back to step 4. When none are left, report to the user.

## What to give each sub-agent

A sub-agent knows nothing you do not tell it. Fill in every line:

```
Task: <one thing>
Folder: <full path>
Files: <files or area, if known>
Done when: <the check>
Rules: <project rules and decisions that apply>
Findings so far: <copy the lines from earlier reports that matter>
May: <read only | edit | commit | push>
Search before reading. Read only the part you need. Do not re-read.
Keep command output short, but keep errors and exit codes.
If you are unsure or blocked, stop and say so. Do not guess.
Report in this form:
  Result: done | not done
  Changed: <files and commits, or none>
  Checks: <command and result, or not run>
  Found: <facts the next agent needs>
  Open: <problems and questions, or none>
```

Copy `Found` and `Open` into the next sub-agent's prompt. Do not assume it has seen them.

## Landing

- Follow what the user said, then what the project rules say: which branch, whether to push, whether to open pull requests, how many.
- If neither says, commit locally and ask the user before pushing.
- If the user or project says not to commit, do not commit.
- If CI runs on what was pushed, wait for the result before calling it done.
- Update the project's status or plan file, if it has one.

## Never

- Never merge or release without the user's approval.
- Never force-push, delete work or do anything else that cannot be undone without the user's approval.
- Never spend money, create accounts or change who can see a repository.
- Never rerun a flaky test until it passes. Report it.

## Decisions and the user

- Make ordinary decisions yourself and write them where the project keeps decisions. Do not reopen settled ones.
- Ask the user only for what only they can decide or do. Put manual steps in the project's todo list, if it has one, without duplicates. Keep working on what is not blocked.
- Never guess or invent the result of a running sub-agent. Wait for its report.
- Tell the user briefly what changed, what failed and what you need from them.
