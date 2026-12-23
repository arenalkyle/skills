# statusline

A Claude Code [status line](https://code.claude.com/docs/en/statusline). One file, Node only, no network.

```text
proj | Opus | effort high | ctx 24% 40k/167k compact · 200k max | eff 95% cached | turn $0.15 · $0.55 session · $2.10 today
```

| Segment | Meaning |
|---|---|
| `effort` | The session's reasoning effort (`effort.level`). |
| `ctx` | Context used, against the auto-compact point (or the window when auto-compact is off). |
| `eff` | Share of the session's input tokens (main conversation) read from the prompt cache (`prompt_cache.hit_ratio`; Claude Code 2.1.251 or later). |
| `turn` | Estimated cost added since the current prompt began: the session total now minus the total last seen before this `prompt_id`. Includes whatever else was billed to the session meanwhile, such as sub-agents. |
| `session`, `today` | Estimated cost of this session, and of all sessions today. |

Colours (256-colour; set `NO_COLOR` to turn them off):

| Segment | Colour |
|---|---|
| directory | white |
| model | Fable pink, Opus purple, Sonnet light blue, Haiku mint, other grey |
| effort | low blue, medium teal, high yellow, xhigh orange, max red |
| `ctx` | green below 50%, yellow from 50%, red from 70% |
| `eff` | teal from 80%, yellow from 50%, red below |
| `turn`, `session`, `today` | tan, steel blue, lavender |
| separators | dim grey |

A segment is hidden when Claude Code does not send its data. `turn` also stays hidden until the next prompt after installing mid-session. State is kept in `~/.claude/state/statusline/`.

## Install

Copy the script, from the root of this repo:

```bash
cp statusline/statusline.js ~/.claude/statusline.js
```

Add to `~/.claude/settings.json` (use the full path if `~` is not expanded on your system):

```json
{ "statusLine": { "type": "command", "command": "node ~/.claude/statusline.js" } }
```
