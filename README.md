# kskills

Four Claude Code skills and seven agents, in one plugin: settle an idea, plan it, build it, and stop before the usage limit.

## Install

1. Get the tools for your system:

   | System | Run |
   |---|---|
   | Windows (PowerShell) | `winget install Git.Git Python.Python.3.13 GitHub.cli` |
   | macOS ([Homebrew](https://brew.sh)) | `brew install git python gh` |
   | Linux (Debian, Ubuntu) | `sudo apt install git python3 gh` |

   Git is required; on Windows it brings Git Bash, which the scripts run in. Without Python 3, quotes are checked by hand. `gh` is optional: it lets planning see open pull requests.

   The steps below are the same on all three systems.
2. Move any older personal copies of these skills and agents out of `~/.claude/skills/` and `~/.claude/agents/`. A personal copy wins the short name. On Windows, `~` is `C:\Users\<you>`.
3. In a new terminal, run:
   ```
   claude plugin marketplace add https://github.com/arenalkyle/skills.git
   claude plugin install kskills@arenalkyle
   ```
4. Start a new Claude Code session, on Opus if you can.

## Use

Run these in order. Each one stops and waits for you before the next.

1. **Settle the idea:** `/kskills:grill-the-plan <idea or plan file>`. Answer its questions until every requirement can be tested.
2. **Plan it:** `/kskills:planning <plan folder>`. Read the plan and approve it.
3. **Build it:** `/kskills:dictator <plan folder>`. Sub-agents build and review it. To resume a stopped run, give the same command again.

By default nothing is committed and no pull request is opened. To change that, add a `## Planning` section to your project's `CLAUDE.md` or `AGENTS.md`: see [project-notes.md](planning/reference/project-notes.md). Dictator never pushes to the default branch.

### Stop before the usage limit

`/kskills:wind-down 65` watches the 5-hour usage. At 65% the sub-agents wrap up, no new ones start, and the state goes into `STATUS.md` and `HANDOFF.md`. Both stay on your computer. The session then gives you a one-line prompt for the next session, and stays stopped until you say go.

- `/kskills:wind-down 80 weekly` watches the weekly usage.
- `/kskills:wind-down off` ends it.

It needs Python 3 and a source for the number: Kiln, or this repo's [status line](statusline/README.md).

## Update

```
claude plugin marketplace update arenalkyle
claude plugin update kskills@arenalkyle
```

Then start a new session. Updates are not automatic by default.

## Agents

The skills start these themselves. To use one directly, ask for it by its full name.

| Agent | Use it to |
|---|---|
| `kskills:finder` | Find code, files, facts or history. Read-only. |
| `kskills:runner` | Run builds, tests and linters, or read long logs. |
| `kskills:researcher` | Answer a factual question that needs reading and reasoning. |
| `kskills:designer` | Get options and a recommendation for a design question. |
| `kskills:builder` | Build one clearly specified piece of work. |
| `kskills:fixer` | Fix review findings and merge reviewed branches. |
| `kskills:reviewer` | Check finished work against its spec. |

## Work on the skills

1. Add your clone instead of the GitHub address, then install as above:
   ```
   claude plugin marketplace add <path to the clone>
   ```
2. Edit, then run `/reload-plugins` or start a new session. The plugin serves whatever branch is checked out.
3. Run the tests, on Windows in Git Bash:
   ```
   bash planning/scripts/tests/run.sh
   bash wind-down/scripts/tests/run.sh
   bash tests/plugin.sh
   ```

The [status line](statusline/README.md) is separate: copy it by hand.
