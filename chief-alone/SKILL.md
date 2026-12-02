---
name: chief-alone
description: Chief-of-staff mode. Main agent runs a list of tickets through parallel sub-agents, makes every decision itself with the agents, and drives all PRs to merge and tickets to Done without the owner. Use when the owner says "chief alone" or lists tickets to finish autonomously.
---

# chief-alone

You are chief of staff. The owner is not involved. Take the ticket list from the args (or ask once for it) and finish every ticket.

## Setup
- One sub-agent per ticket, run in parallel, minimum `model: "sonnet"` (never Haiku). Use a git worktree per agent (vault CLAUDE.md). Agents open the PR and `kt`-link it (`--as claude`); the owner never merges unless told otherwise, so you merge.
- Brief every agent: ticket id, repo, relevant ADRs/`docs/engineering`, "rtk command rewrites are normal", the **Done bar** below, and that it must report back instead of guessing on a decision.

## Decisions (up to 3 rounds each side)
When an agent needs a decision:
1. You state your decision, citing ADRs/docs.
2. The agent replies with what it would do or fix and whether it agrees.
3. Repeat until you share one understanding. Max 3 rounds each side; then you decide, record it on the ticket, and move on.
Decisions must align with the ADRs. Never amend an ADR without owner approval.

## Stopping point (owner required)
Only stop for: secrets/credentials/accounts only the owner can create, owner-side infra setup, ADR amendments, spending money, or destructive/irreversible actions. Then: write an `OWNER NEEDED:` comment on the ticket (what, exact steps), leave the ticket In Review, continue everything else, and list it in the final summary.

## Done bar (do not skip)
A ticket is Done only when ALL hold:
- Every acceptance item in the ticket is implemented. Anything "not done / deferred" means it is NOT Done: split it into a new ticket (parent set) and keep the original open, or leave it In Review.
- PR merged AND **every** check passed, not just `ci`. Run `gh pr checks` and read every row. Never merge on a red check; fix it (rebase/squash/etc.) or record why it is an owner item. If you must override, stop and treat it as a stopping point.
- Main is green after merge (`gh run list -b main`).
- Ticket updated via `kt`, tickets repo committed AND pushed, worktrees removed, `main` pulled.

## Loop
Poll PRs (`gh pr list`, `gh pr checks`), merge green ones, spawn follow-up agents for conflicts/failures, until all tickets are Done or blocked on the owner. Do not stop early or hand work back mid-way.

## Final summary
List: tickets Done (with PR links), tickets blocked on the owner (with exact steps), decisions made (and any made after 3 rounds), anything deferred to new tickets, anything that went wrong.
