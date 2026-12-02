# Project notes

The skills are global; each project's conventions live with the project. Find the notes in the repo's `CLAUDE.md` under `## Planning`, or in the file that section names. Read them before step 1 of any of the three skills. Where the notes are silent, use the default.

| Topic | What the notes say | Default |
|---|---|---|
| Workspace root | the directory evidence paths are relative to (plan-lint's `<root>`) | the repo root |
| Plans root | where plan folders go | `docs/plans/` in the repo the plan changes |
| Decision log | where decisions go, and their format | `decisions/NNN-<slug>.md` in the plan folder |
| ADRs | the folder, numbering and template | `adrs/` drafts in the plan folder |
| Tickets | the tool, who creates them, the status mapping, where handoffs go | no tickets; handoffs in `handoffs/` |
| Branches and PRs | one PR per sub-plan, or an integration branch | integration branch `plan/<slug>` |
| First commit | a required commit before tests (for example, a read-back) | none |
| Main session code | whether the main session may write code (native mode) | allowed |
| Standards | the index file and the rules per domain; whether findings cite rule ids; the suppression policy | the repo's lint config |
| Gate | build, test and lint commands; where each test runner writes a machine-readable report and how to read test names from it; mutation task; skip-marker patterns; docs checks | ask the owner while planning, then record the answer in the notes |
| Review | which agent reviews, and whether the sub-plan review is the PR review | a Sonnet reviewer per sub-plan |
| Writing | the style guides for docs, PR text and user-facing text | none |
| CI backstop | the CI check that runs `testlock.sh guard` | none |

Planning fills a gap it hits in the notes by asking the owner, then proposes the line for the notes file. It never invents a convention.
