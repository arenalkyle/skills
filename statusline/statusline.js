#!/usr/bin/env node
const fs = require("fs");
const os = require("os");
const path = require("path");

const CLAUDE_DIR = process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), ".claude");
const STATE_DIR = path.join(CLAUDE_DIR, "state", "statusline");
// Claude Code compacts this far below the window (400k -> 367k, 1M -> 967k).
const RESERVE = 33_000;
// "auto" window on native 1M models.
const AUTO_WINDOW = 400_000;

const readJson = (file) => {
  try {
    return JSON.parse(fs.readFileSync(file, "utf8"));
  } catch {
    return {};
  }
};

const parseTokens = (value) => {
  const m = /^(\d+(?:\.\d+)?)([km])?$/i.exec(String(value ?? "").trim());
  if (!m) return null;
  return Number(m[1]) * ({ k: 1e3, m: 1e6 }[m[2]?.toLowerCase()] ?? 1);
};

const fmt = (n) => (n >= 1e6 ? `${+(n / 1e6).toFixed(1)}M` : `${Math.round(n / 1000)}k`);

/** Token count at which auto-compact fires, or null when it is off. */
function compactAt(modelId, size) {
  const settings = readJson(path.join(CLAUDE_DIR, "settings.json"));
  const env = { ...settings.env, ...process.env };
  const global = readJson(path.join(os.homedir(), ".claude.json"));
  const enabled = settings.autoCompactEnabled ?? global.autoCompactEnabled ?? true;
  if (!enabled || env.DISABLE_AUTO_COMPACT === "1" || env.DISABLE_COMPACT === "1") return null;

  const id = modelId.replace(/\[.*\]$/, "");
  const configured =
    env.CLAUDE_CODE_AUTO_COMPACT_WINDOW ??
    settings.modelSettings?.[id]?.autoCompactWindow ??
    settings.autoCompactWindow;
  const auto = size >= 1e6 ? AUTO_WINDOW : size;
  const window = Math.min(parseTokens(configured) ?? auto, size);

  const pct = Number(env.CLAUDE_AUTOCOMPACT_PCT_OVERRIDE);
  const limit = window - RESERVE;
  return pct > 0 ? Math.min(limit, Math.round((window * pct) / 100)) : limit;
}

/** Records this session's cost and returns today's total across sessions. */
function spentToday(sessionId, cost) {
  const day = new Date().toLocaleDateString("sv");
  const dayDir = path.join(STATE_DIR, day);
  const file = path.join(dayDir, `${sessionId.replace(/[^\w-]/g, "")}.json`);
  fs.mkdirSync(dayDir, { recursive: true });

  let { base } = readJson(file);
  if (base === undefined) {
    // A session carried over from an earlier day only counts what it adds today.
    const earlier = fs
      .readdirSync(STATE_DIR)
      .filter((d) => d < day)
      .sort()
      .reverse()
      .map((d) => readJson(path.join(STATE_DIR, d, path.basename(file))).cost)
      .find((c) => c !== undefined);
    base = earlier ?? 0;
  }
  fs.writeFileSync(file, JSON.stringify({ base, cost }));

  return fs.readdirSync(dayDir).reduce((sum, name) => {
    const entry = readJson(path.join(dayDir, name));
    return sum + Math.max(0, (entry.cost ?? 0) - (entry.base ?? 0));
  }, 0);
}

/**
 * Cost added since the current prompt began: total cost now minus the total last seen
 * before this `prompt_id` appeared. Null when that starting total was never seen.
 */
function turnCost(sessionId, promptId, cost) {
  const dir = path.join(STATE_DIR, "turns");
  const file = path.join(dir, `${sessionId.replace(/[^\w-]/g, "")}.json`);
  const prev = readJson(file);
  // Before the first prompt there is no id: just remember the total.
  const id = promptId ?? prev.id;
  let base = id !== prev.id ? prev.cost : prev.base;
  // A total below the starting point means the counter restarted.
  if (!(base <= cost)) base = undefined;
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(file, JSON.stringify({ id, base, cost }));
  return promptId && base !== undefined ? cost - base : null;
}

function render(data) {
  const modelId = data.model?.id ?? "";
  const model = data.model?.display_name ?? (modelId || "claude");
  const dir = data.workspace?.current_dir ?? data.cwd ?? "";
  const effort = data.effort?.level;
  const parts = [dir.split(/[\\/]/).filter(Boolean).pop(), model, effort && `effort ${effort}`];

  const cw = data.context_window ?? {};
  const size = cw.context_window_size;
  if (size) {
    const used = cw.total_input_tokens ?? 0;
    const at = compactAt(modelId, size);
    const limit = at ?? size;
    const pct = Math.round((used / limit) * 100);
    const color = pct >= 70 ? "\x1b[31m" : pct >= 50 ? "\x1b[33m" : "\x1b[32m";
    const tail = at === null ? "(auto-compact off)" : `compact · ${fmt(size)} max`;
    parts.push(`${color}ctx ${pct}%\x1b[0m ${fmt(used)}/${fmt(limit)} ${tail}`);
  }

  // Efficiency: share of this session's input tokens read from the prompt cache.
  const hit = data.prompt_cache?.hit_ratio;
  if (typeof hit === "number") parts.push(`eff ${Math.round(hit * 100)}% cached`);

  const cost = data.cost?.total_cost_usd;
  if (typeof cost === "number") {
    let turn = "";
    try {
      const spent = data.session_id ? turnCost(data.session_id, data.prompt_id, cost) : null;
      if (spent !== null) turn = `turn $${spent.toFixed(2)} · `;
    } catch {
      // Same as below: never blank the line over state.
    }
    let today = "";
    try {
      if (data.session_id) today = ` · $${spentToday(data.session_id, cost).toFixed(2)} today`;
    } catch {
      // An unwritable state dir must not blank the status line.
    }
    parts.push(`${turn}$${cost.toFixed(2)} session${today}`);
  }

  return parts.filter(Boolean).join(" | ");
}

let raw = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (chunk) => (raw += chunk));
process.stdin.on("end", () => {
  try {
    process.stdout.write(render(JSON.parse(raw)));
  } catch {
    process.stdout.write("ctx: ?%");
  }
});
