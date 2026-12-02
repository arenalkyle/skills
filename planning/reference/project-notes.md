# Project notes

The skills are global; each project's conventions live with the project. Find the notes in the repo's `CLAUDE.md` under `## Planning`, or in the file that section names. Read them before step 1 of any of the three skills. Where the notes say nothing, the default applies.

| Topic | What the notes say | Default |
|---|---|---|
| Workspace root | the directory evidence paths are relative to (plan-lint's `<root>`) | the repo root |
| Plans root | where plan folders go | `docs/plans/` in the repo |
| Decision log | where decisions go, and their format | `decisions/NNN-<slug>.md` in the plan folder |
| ADRs | folder, numbering, template | `adrs/` drafts in the plan folder |
| Models | the top tier (Opus or Sonnet), and any per-role override | top = the session model |
| Isolation | `worktrees` (parallel sub-plans, one worktree each) or `none` | `none`: sub-plans run one at a time in the current checkout |
| Commits | `none` (the owner commits), `one per plan`, or `one per sub-plan` | `none` |
| PRs | `none`, `one per plan`, or `one per sub-plan` | `none` |
| Tickets | `none`, or the ticket a plan belongs to and the command or link for updating it (it may be remote) | `none`: the skills never touch a ticket system |
| First step | a required step before tests, such as a read-back | none |
| Network | what the gate may fetch (package installs) | package installs only |
| Standards | the index file and rules per domain; whether findings cite rule ids; the suppression policy | the repo's lint config |
| Gate | build, test and lint commands; each test runner's machine-readable report and how to read test names from it; mutation task; skip-marker patterns; docs checks | ask the owner while planning, then propose the line for the notes |
| Review history | a file of recurring review findings (review.md "Closing the loop") | `docs/review-history.md`, created on first use |
| Writing | style guides for docs, PR text and user-facing text | none |
| CI backstop | a CI check that runs `testlock.sh verify` | none |

When planning hits a gap in the notes, it asks the owner and then proposes the line for the notes file. It never invents a convention.
