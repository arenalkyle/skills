#!/usr/bin/env node
const fs = require("fs");
const os = require("os");
const path = require("path");

const CLAUDE_DIR = process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), ".claude");
const STATE_DIR = path.join(CLAUDE_DIR, "state", "statusline");
// Most transcript bytes read per refresh; a long session catches up over a few refreshes.
const SCAN_BUDGET = 32 * 1024 * 1024;
// Claude Code compacts this far below the window (400k -> 367k, 1M -> 967k).
const RESERVE = 33_000;
// "auto" window on native 1M models.
const AUTO_WINDOW = 400_000;

// 256-colour codes. https://no-color.org turns them all off.
const paint = (code, text) =>
  process.env.NO_COLOR ? text : `\x1b[38;5;${code}m${text}\x1b[0m`;
const MODEL_COLORS = { fable: 213, opus: 141, sonnet: 117, haiku: 157 };
const EFFORT_COLORS = { low: 75, medium: 79, high: 220, xhigh: 208, max: 196 };
const COLORS = { other: 252, dir: 255, turn: 180, session: 110, today: 146, input: 109, output: 174, separator: 240 };
const [GOOD, WARN, BAD] = [114, 221, 203];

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

/** The session's transcript and those of its sub-agents. */
function transcripts(main) {
  const files = [main];
  const walk = (dir) => {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const file = path.join(dir, entry.name);
      if (entry.isDirectory()) walk(file);
      else if (entry.name.endsWith(".jsonl")) files.push(file);
    }
  };
  const subagents = path.join(main.replace(/\.jsonl$/, ""), "subagents");
  if (fs.existsSync(subagents)) walk(subagents);
  return files;
}

/** Adds the usage of one transcript line. One response spans several lines in a row. */
function count(total, line) {
  if (!line.includes('"usage"')) return;
  let entry;
  try {
    entry = JSON.parse(line);
  } catch {
    return;
  }
  const { id, usage } = entry.message ?? {};
  if (entry.type !== "assistant" || !id || !usage) return;
  const input =
    (usage.input_tokens ?? 0) +
    (usage.cache_creation_input_tokens ?? 0) +
    (usage.cache_read_input_tokens ?? 0);
  const output = usage.output_tokens ?? 0;
  const repeat = id === total.id;
  total.in += input - (repeat ? total.lastIn : 0);
  total.out += output - (repeat ? total.lastOut : 0);
  Object.assign(total, { id, lastIn: input, lastOut: output });
}

/**
 * Tokens of the whole session, sub-agents included, read from the transcripts from where the
 * last refresh stopped. Null until everything has been read once.
 */
function sessionTokens(sessionId, transcript) {
  const dir = path.join(STATE_DIR, "tokens");
  const stateFile = path.join(dir, `${sessionId.replace(/[^\w-]/g, "")}.json`);
  const state = readJson(stateFile);
  let budget = SCAN_BUDGET;
  let complete = true;
  let input = 0;
  let output = 0;

  for (const file of transcripts(transcript)) {
    const { size } = fs.statSync(file);
    let total = state[file];
    if (!total || size < total.offset) total = { offset: 0, in: 0, out: 0 };
    state[file] = total;

    const left = size - total.offset;
    if (left > 0 && budget <= 0) complete = false;
    else if (left > 0) {
      const fd = fs.openSync(file, "r");
      try {
        const read = (length) => {
          const buffer = Buffer.alloc(length);
          return buffer.subarray(0, fs.readSync(fd, buffer, 0, length, total.offset));
        };
        let chunk = read(Math.min(left, budget));
        // A single line longer than what is left of the budget: take the rest of the file.
        if (chunk.lastIndexOf(10) < 0 && chunk.length < left) chunk = read(left);
        // A line still being written stays for the next refresh.
        const end = chunk.lastIndexOf(10) + 1;
        for (const line of chunk.toString("utf8", 0, end).split("\n")) count(total, line);
        total.offset += end;
        budget -= chunk.length;
        if (chunk.length < left) complete = false;
      } finally {
        fs.closeSync(fd);
      }
    }
    input += total.in;
    output += total.out;
  }

  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(stateFile, JSON.stringify(state));
  return complete && input + output > 0 ? { input, output } : null;
}

const short = (n) =>
  n >= 1e6 ? `${(n / 1e6).toFixed(1)}M` : n >= 1e3 ? `${(n / 1e3).toFixed(1)}k` : `${n}`;

function render(data) {
  const modelId = data.model?.id ?? "";
  const model = data.model?.display_name ?? (modelId || "claude");
  const dir = data.workspace?.current_dir ?? data.cwd ?? "";
  const effort = data.effort?.level;
  const folder = dir.split(/[\\/]/).filter(Boolean).pop();
  const family = /fable|opus|sonnet|haiku/i.exec(`${modelId} ${model}`)?.[0].toLowerCase();
  const parts = [
    folder && paint(COLORS.dir, folder),
    paint(MODEL_COLORS[family] ?? COLORS.other, model),
    effort && paint(EFFORT_COLORS[effort] ?? COLORS.other, `effort ${effort}`),
  ];

  const cw = data.context_window ?? {};
  const size = cw.context_window_size;
  if (size) {
    const used = cw.total_input_tokens ?? 0;
    const at = compactAt(modelId, size);
    const limit = at ?? size;
    const pct = Math.round((used / limit) * 100);
    const color = pct >= 70 ? BAD : pct >= 50 ? WARN : GOOD;
    const tail = at === null ? "(auto-compact off)" : `compact · ${fmt(size)} max`;
    parts.push(paint(color, `ctx ${pct}% ${fmt(used)}/${fmt(limit)} ${tail}`));
  }

  // Efficiency: share of this session's input tokens read from the prompt cache.
  const hit = data.prompt_cache?.hit_ratio;
  if (typeof hit === "number") {
    const pct = hit * 100;
    // Teal rather than the context green, so the two neighbours stay apart.
    const color = pct >= 80 ? 43 : pct >= 50 ? WARN : BAD;
    parts.push(paint(color, `eff ${pct.toFixed(2)}% cached`));
  }

  try {
    const used =
      data.session_id && data.transcript_path
        ? sessionTokens(data.session_id, data.transcript_path)
        : null;
    if (used) {
      parts.push(
        [
          paint(COLORS.input, `in ${short(used.input)}`),
          paint(COLORS.output, `out ${short(used.output)}`),
        ].join(paint(COLORS.separator, " · ")),
      );
    }
  } catch {
    // Missing or unreadable transcripts hide the segment.
  }

  const cost = data.cost?.total_cost_usd;
  if (typeof cost === "number") {
    let turn = "";
    try {
      const spent = data.session_id ? turnCost(data.session_id, data.prompt_id, cost) : null;
      if (spent !== null) turn = paint(COLORS.turn, `turn $${spent.toFixed(2)}`);
    } catch {
      // Same as below: never blank the line over state.
    }
    let today = "";
    try {
      if (data.session_id) {
        today = paint(COLORS.today, `$${spentToday(data.session_id, cost).toFixed(2)} today`);
      }
    } catch {
      // An unwritable state dir must not blank the status line.
    }
    const session = paint(COLORS.session, `$${cost.toFixed(2)} session`);
    parts.push([turn, session, today].filter(Boolean).join(paint(COLORS.separator, " · ")));
  }

  return parts.filter(Boolean).join(paint(COLORS.separator, " | "));
}

/** Saves the plan usage for the wind-down skill, in the shape of Kiln's snapshots. */
function saveLimits({ session_id: id, transcript_path, rate_limits }) {
  if (!rate_limits || !/^[\w-]+$/.test(id ?? "")) return;
  const file = path.join(STATE_DIR, `limits-${id}.json`);
  const payload = { transcript_path, rate_limits };
  fs.mkdirSync(STATE_DIR, { recursive: true });
  fs.writeFileSync(`${file}.tmp`, JSON.stringify({ ts: new Date().toISOString(), payload }));
  fs.renameSync(`${file}.tmp`, file);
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
  try {
    saveLimits(JSON.parse(raw));
  } catch {
    // The line is already printed; the skill reports a missing number itself.
  }
});
