---
name: wind-down
description: Watch the plan usage and, at the percentage the user gives, close the session out. Sub-agents wrap up, no new ones start, and the state is written to STATUS.md and HANDOFF.md.
disable-model-invocation: true
argument-hint: "<1-95> [weekly] | off"
---

# wind-down

**Models:** this runs in the main session, on whatever model it has.

Arguments: $ARGUMENTS

The **stop point** is the percentage the user typed. The **limit** is 100%: reaching it before everything is written is a failed shutdown, so be quick and brief from the stop point on.

`<wd>` below is `<python> "${CLAUDE_SKILL_DIR}/scripts/wind-down"`, where `<python>` is the first of `python3`, `python`, `py -3` that runs Python 3. With none, say that this skill needs Python 3 and stop.

## Start

Run `<wd> start <arguments>`, then act on what it prints:

- `watching <id>: ...`: run `<wd> watch <id>` as a background command (`run_in_background`), tell the user the rest of the line, and go on with the work you had.
- `id <id>` and `stop <used>`: usage is already there. Go to "Wind down".
- `unknown`: say you cannot see the usage, so nothing is being watched. It works inside Kiln, or with this plugin's status line installed (`statusline/README.md`) after its first reply. Never guess a number.
- Anything else, `off` included: pass the line on and stop.

## While watching

The background command ends with one line:

- `stop <used>`: go to "Wind down".
- `stale`: run `<wd> watch <id>` in the background again and end your turn. Say nothing: the turn itself refreshes the number.
- `unknown`: tell the user in one line that the usage can no longer be read and the watch has ended.
- `replaced` or `off`: do nothing.

## Wind down

New agents are now refused by a hook. Do not get round it. Do not message a finished agent either: that starts it again.

1. **Tell the agents.** Send each agent that is still running this, with `SendMessage`:

   > Winding down: usage is at the stop point. Finish the edit you are on and start nothing new. Save your work: a local commit if you are allowed to commit, by path and never `STATUS.md`, `HANDOFF.md`, `RUN.md` or `docs/plans/`; otherwise leave the files in place. Push nothing. If you have agents of your own running, send them this message and wait for them. Then report in at most 10 lines: done, half-done, what is left, build and test state, uncommitted files, and the names of your agents.

2. **Write the state now,** before waiting, as "State files" says.
3. **Wait.** With agents still running, run `<wd> grace <id>` in the background and end your turn. When it ends:
   - `refresh`: run it again and end your turn.
   - `cutoff: ...`: stop every agent still running with `TaskStop`, its own agents first where you can reach them. Write down what each left, from its last report and the changed files, and which ones you could not reach.
4. **Finish the state files** with the reports.
5. **Tell the user** in a few lines what stopped, where the state is and when the window resets. End with one line to paste into a new session, in a code block, with real paths (quoted if they have spaces):

   ```
   /kskills:dictator Continue the work in <path of HANDOFF.md>: read it first, then go on with what is left.
   ```

   After a dictator run it is `/kskills:dictator <plan folder>`, or its same task when there is no plan. Then stop.

Stay stopped, also after the window resets. When the user says in their own words to go on, run `<wd> off` first. Sub-agents never run it.

## State files

- **`STATUS.md`** (`docs/STATUS.md` if the project keeps it there; create it in the project's top folder if there is none): the short current state, overwritten in place, with a pointer to the handoff.
- **`HANDOFF.md`**, beside it: done, half-done, what is left, build and test state, uncommitted files, and each agent's report. Enough for a fresh session to go on without this conversation. Read an existing one first and keep what is still open in it.
- Another session may be writing them too: read each again just before you write it.
- Never stage, commit or push them.

**In a dictator run** you have one agent, the General: the message goes to it, and it passes it on. The handoff file is its `RUN.md`, with the State left `running`, and `STATUS.md` points to it. The General writes it itself, since it cannot start an agent for it; you write it if the General is gone. Start no new General.

## What it cannot do

- Usage can pass the stop point between two readings, by more when many agents run.
- While you wait on agents, a short turn refreshes the number every 5 to 15 minutes. That costs a little usage.
- `/clear`, or closing the session, ends the watch: type the command again. `/clear` also lets agents start again.
- A finished agent can still be woken by a message; the hook does not see that.
