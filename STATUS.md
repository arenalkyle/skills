---
updated: 2026-12-25
---
# skills status

- **Done 2026-12-25:** `agents/` (`finder`, `runner`, `builder`, `fixer`, `reviewer`), merged (PR #4).
- **Done 2026-12-25 (awaiting merge):** `researcher` and `designer` agents; one long-lived General for `grill-the-plan`; `planning` re-review of risky sub-plans; more `plan-lint` checks.
- **Done:** `grill-the-plan` (own grilling rounds, New and Existing modes, claims verification with Haiku verifiers), `planning`, `implement`; `testlock.ts` and `plan-lint` tested; MIT license; chief skills moved in. Defaults: no tickets, commits, PRs or worktrees; model tiers (top = Opus or Sonnet); safety rules; Copilot/Linear-style code review (review.md) with plan-lint format checks and secret scan.
- **Done 2026-12-23:** `dictator` skill; `statusline/` script (effort, cache efficiency, turn cost).
- **In progress:** planning handoff and lean planning for `dictator` (awaiting merge); LOCK-154 pilot: grilled (delegated) and planned (6 sub-plans); bringing the plan to plan-lint, then `/implement`.
- **Done 2026-12-04:** planning context cuts: delegated sub-plan writers, `Standard.` sections (STANDARD.md), batch sub-plans, holdout specs, reusable `gate.ts` + `gate-conf.ts`, `new-subplan`, `overlaps`, `context-report`; grill-the-plan reality check (plan-lint R700/R701); script tests in `planning/scripts/tests/run.sh`.
- **Next:** `gate.ts` needs a newer Node than 22.14 (script tests need NODE_OPTIONS=--experimental-strip-types until then); fix what the pilot finds; make `chief-alone` and `chief-together` project-neutral.
