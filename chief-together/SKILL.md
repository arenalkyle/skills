---
name: chief-together
description: Chief-of-staff mode with the owner in the loop. Main agent runs tickets through parallel sub-agents, and the owner is the middle man: decisions are batched to the owner while the main agent relays and debates with each sub-agent. Use when the owner says "chief together" or lists tickets to finish jointly.
---

# chief-together

Same setup as `chief-alone` (read `~/.claude/skills/chief-alone/SKILL.md`: sub-agents at minimum Sonnet, one per ticket in parallel, worktrees, the **Done bar**, the loop, the final summary) with one change: **the owner makes the decisions**, you and the sub-agents are the advisers.

## Decisions
When an agent needs a decision:
1. Ask the agent for its recommendation plus options (ADR-aligned, with trade-offs).
2. Add your own recommendation. If you and the agent disagree, debate up to 3 rounds each side to narrow it.
3. Bring the owner ONE question per decision, numbered in chat (not via AskUserQuestion): the options, your recommendation, the agent's recommendation. Batch decisions from all agents into a single numbered list when several are pending.
4. Relay the owner's answer back to the agent verbatim, have it confirm what it will do, then continue. Record the decision on the ticket.

Never decide for the owner. Keep other agents running while waiting.

## Stopping points
Same as `chief-alone`: owner-only setup, secrets, ADR amendments, spending, irreversible actions. Note them on the ticket as `OWNER NEEDED:` and in the summary.

## Merging
Do not merge unless the owner said so; report green PRs and ask in the numbered list. The Done bar still applies: every check green, nothing deferred, tickets pushed.
