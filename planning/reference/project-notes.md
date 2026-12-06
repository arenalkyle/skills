# Project notes

The skills are global; each person's and project's conventions live with them. Read the notes before step 1 of any of the three skills.

## Finding them

1. A `## Planning` section in the repo's `CLAUDE.md` or `AGENTS.md`, or the file that section names.
2. If there isn't one, infer each topic from context already loaded or one lookup away:
   - `CLAUDE.md`, `AGENTS.md`, README and `CONTRIBUTING`;
   - existing plan, ADR and decision folders;
   - ticket files (for example, Markdown files named after ticket ids such as `ENG-123.md`);
   - CI config and package scripts.
3. Show the owner the inferred lines in one block, with each topic's source, and ask once. Then propose them as a `## Planning` section.

Where nothing settles a topic, the default applies. Never block on a missing topic that has a default.

| Topic | What the notes say | Default |
|---|---|---|
| Workspace root | the directory evidence paths are relative to (plan-lint's `<root>`) | the repo root |
| Plans root | where plan folders go | `docs/plans/` in the repo |
| Decision log | where decisions go, and their format | `decisions/NNN-<slug>.md` in the plan folder |
| ADRs | folder, numbering, template | `adrs/` drafts in the plan folder |
| Models | the top tier (Opus or Sonnet), and any per-role override | top = the session model |
| Isolation | `none`, `one worktree per plan` (sub-plans run one at a time inside it), or `worktree per sub-plan` (parallel) | `none`: sub-plans run one at a time in the current checkout |
| Commits | `none` (the owner commits), `one per plan` (one per repo the plan changes; the commit message carries anything the notes require, such as a read-back), or `one per sub-plan` | `none` |
| PRs | `none`, `one per plan` (one per repo the plan changes), or `one per sub-plan` | `none` |
| Tickets | the system (or `none`); where a ticket's text is read from (a local file such as `tickets/<ID>.md`, or a command); how to update it (a command, or `manual`, meaning tell the owner what to change); per plan or per sub-plan | `none`: the skills never touch a ticket system, and never call a remote one unless the notes give the command |
| First step | a required step before tests, such as a read-back, and where its text goes (for example, a section of the commit message) | none |
| Network | what the gate may fetch (package installs) | package installs only |
| Standards | the index file and rules per domain; whether findings cite rule ids; the suppression policy | the repo's lint config |
| Gate | build, test and lint commands; each test runner's machine-readable report and how to read test names from it; mutation task; skip-marker patterns; docs checks | ask the owner while planning, then propose the line for the notes |
| Review history | a file of recurring review findings (review.md "Closing the loop") | `docs/review-history.md`, created on first use |
| Writing | style guides for docs, PR text and user-facing text | none |
| CI backstop | a CI check that runs `node testlock.ts verify` | none |

When planning hits a gap in the notes, it asks the owner and then proposes the line for the notes file. It never invents a convention.
