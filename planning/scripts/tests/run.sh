#!/usr/bin/env bash
# Tests for gate.ts, new-subplan, plan-lint's sub-plan, spec and findings checks, and overlaps. Run: tests/run.sh
set -uo pipefail
S="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REF="$S/../reference"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fails=0
ok()   { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
expect() { # name, expected exit (0|nonzero), grep pattern or "", command...
  local name=$1 want=$2 pat=$3; shift 3
  local out code; out=$("$@" 2>&1); code=$?
  if [[ $want == 0 && $code != 0 ]] || [[ $want != 0 && $code == 0 ]]; then bad "$name (exit $code): ${out:0:300}"; return; fi
  [[ -z $pat ]] || grep -qE "$pat" <<<"$out" || { bad "$name (no /$pat/): ${out:0:300}"; return; }
  ok "$name"
}

# --- plan folder ---
P="$T/plans/2026-01-01-demo"; mkdir -p "$P"/{scripts,tests}
cp "$S/gate.ts" "$S/testlock.ts" "$P/scripts/"
cp "$REF/standard-sections.md" "$P/STANDARD.md"
printf -- '---\nupdated: 2099-01-01\n---\n# Demo status\n- **Stage:** planning\n' >"$P/STATUS.md"

# new-subplan scaffold: unfilled sections and title are errors
"$S/new-subplan" "$P" SP-01 widget code app haiku >/dev/null
expect "scaffold left unfilled fails lint" 1 'S410.*Goal' python3 "$S/plan-lint" "$P" "$T"
expect "scaffold title placeholder flagged" 1 'S413' python3 "$S/plan-lint" "$P" "$T"
expect "new-subplan refuses to overwrite" 1 'exists' "$S/new-subplan" "$P" SP-01 widget code app haiku

fill() { # file: fill every empty scaffold section
  python3 - "$1" <<'PY'
import sys, re
p = sys.argv[1]; s = open(p).read()
s = s.replace('title: <deliverable>', 'title: Widget')
for h, b in [('Goal', 'Make the widget.'), ('Read first', '`SPEC.md`'), ('Files', '- Create: `src/w.sh`'),
             ('Interfaces', '- Produces: `w()`'), ('Tests', '- `adds` asserts 2.'), ('Out of scope', 'Nothing else.')]:
    s = s.replace(f'## {h}\n\n', f'## {h}\n{b}\n\n', 1)
open(p, 'w').write(s)
PY
}
fill "$P"/sub-plans/SP-01-widget.md
expect "filled sub-plan with Standard. passes" 0 '0 error' python3 "$S/plan-lint" "$P" "$T"
mv "$P/STANDARD.md" "$T/std.md"
expect "Standard. without STANDARD.md fails" 1 'S411' python3 "$S/plan-lint" "$P" "$T"
mv "$T/std.md" "$P/STANDARD.md"

# batch tables
"$S/new-subplan" "$P" SP-02 docs-batch docs app haiku SP-01 --batch >/dev/null
fill "$P"/sub-plans/SP-02-docs-batch.md
expect "one-row batch fails" 1 'S414' python3 "$S/plan-lint" "$P" "$T"
sed -i 's/^| 1 | `path`, `path` | todo |$/| 1 | `a.md` | todo |\n| 2 | `b.md`, `c.md` | todo |/' "$P"/sub-plans/SP-02-docs-batch.md
expect "two-row batch passes" 0 '0 error' python3 "$S/plan-lint" "$P" "$T"

# reality check
printf '# Spec\n' >"$P/SPEC.md"
expect "planning stage: missing reality check warns" 0 'R700' python3 "$S/plan-lint" "$P" "$T"
sed -i 's/Stage:\*\* planning/Stage:** grilled/' "$P/STATUS.md"
expect "grilled stage: missing reality check fails" 1 'R700' python3 "$S/plan-lint" "$P" "$T"
printf '# Spec\n## Reality check\n### Tools\n- `x` on main\n### Baselines\nnone: checked\n' >"$P/SPEC.md"
expect "empty Overlaps fails" 1 'R701.*Overlaps' python3 "$S/plan-lint" "$P" "$T"
printf '### Overlaps\n- none\n' >>"$P/SPEC.md"
expect "missing Producers fails" 1 'R701.*Producers' python3 "$S/plan-lint" "$P" "$T"
printf '### Producers\n- none (checked: no data read)\n' >>"$P/SPEC.md"
expect "grilled stage: missing Lifecycles fails" 1 'R702' python3 "$S/plan-lint" "$P" "$T"
cp "$P/SPEC.md" "$T/spec.md"
printf '## Lifecycles\n| Thing | Created | Repeated | Resumed | Restart | Two at once |\n|---|---|---|---|---|---|\n| card | on stop | | keep | keep | lock |\n' >>"$P/SPEC.md"
expect "empty lifecycle cell fails" 1 'R703.*card' python3 "$S/plan-lint" "$P" "$T"
cp "$T/spec.md" "$P/SPEC.md"; printf '## Lifecycles\nnone (checked: nothing is stored)\n' >>"$P/SPEC.md"
expect "full reality check passes" 0 '0 error' python3 "$S/plan-lint" "$P" "$T"

# --- plan-lint across sub-plans ---
W="$T/graph"; H="$W/plan"; mkdir -p "$H"/{sub-plans,tests,findings} "$W/src"
printf 'pub fn old() {}\n' >"$W/src/a.rs"
printf -- '---\nupdated: 2099-01-01\n---\n- **Stage:** approved\n' >"$H/STATUS.md"
sp() { # id deps interfaces file
  { printf -- '---\nid: %s\ntitle: t\nkind: docs\nrepo: app\nmodel: haiku\ndepends_on: [%s]\nstatus: todo\n%s---\n' "$1" "$2" "${5:-}"
    printf '## Goal\nx\n## Read first\nx\n## Files\n- Modify: `%s`\n## Interfaces\n%b\n' "$4" "$3"
    for h in Tests Steps Gate Report 'Out of scope' 'Stop and report when'; do printf '## %s\nx\n' "$h"; done
  } >"$H/sub-plans/$1-x.md"
}
lint() { python3 "$S/plan-lint" "$H" "$W"; }
sp SP-01 '' '- Produces: `fn made(a: u32) -> u32`' src/one.rs
sp SP-02 SP-01 '- Consumes: `fn made(a: u32) -> u32` from SP-01\n- Consumes: `fn old()` from `src/a.rs`' src/two.rs
expect "matching interfaces pass" 0 '0 error.s., 0 warning' lint
sp SP-02 '' '- Consumes: `fn made(a: u32) -> u32` from SP-01' src/two.rs
expect "consuming without depending fails" 1 'C603.*SP-01' lint
sp SP-02 SP-01 '- Consumes: `fn made(a: u64) -> u32` from SP-01' src/two.rs
expect "changed signature fails" 1 'C604.*does not produce' lint
sp SP-02 SP-01 '- Consumes: `fn gone()` from `src/a.rs`' src/two.rs
expect "symbol missing from the code fails" 1 'C603.*gone' lint
printf '## Interfaces\n- `fn other()`\n' >"$H/PLAN.md"; printf '| SP-01 |\n| SP-02 |\n' >>"$H/PLAN.md"
sp SP-02 SP-01 '- Consumes: `fn made(a: u32) -> u32` from SP-01' src/two.rs
expect "shared signature missing from PLAN.md fails" 1 'C604.*PLAN.md' lint
rm "$H/PLAN.md"
sp SP-02 SP-01 '- Consumes: the maker' src/two.rs
expect "unsourced Consumes only warns" 0 'C605' lint
sp SP-02 '' '- Produces: `b()`' src/one.rs
expect "one file, no order, warns" 0 'C606.*src/one.rs' lint
sp SP-01 SP-02 '- Produces: `a()`' src/one.rs; sp SP-02 SP-01 '- Produces: `b()`' src/two.rs
expect "dependency loop fails" 1 'C602' lint
sp SP-01 '' '- Produces: `a()`' src/one.rs 'risk: state
'; sp SP-02 '' '- Produces: `b()`' src/two.rs 'risk: scary
'
expect "unknown risk fails" 1 'S404.*scary' lint
sp SP-02 '' '- Produces: `b()`' src/two.rs
printf -- '- **R-A1** (001) Adds. `verify: review`\n' >"$H/SPEC.md"
printf '| Requirement | Verify | Test | Red | Sub-plan |\n|---|---|---|---|---|\n' >"$H/tests/TEST-PLAN.md"
expect "requirement without a test row fails" 1 'C601.*R-A1' lint
printf '| R-A1 | review | - | - | SP-01 |\n' >>"$H/tests/TEST-PLAN.md"
expect "covered requirement passes" 0 '0 error' lint
printf '| SP | Guess | Resolution |\n|---|---|---|\n| SP-01 | uses u32 | |\n' >"$H/findings/GUESSES.md"
expect "unresolved guess fails" 1 'C608' lint
sed -i 's/| uses u32 | |/| uses u32 | fixed in PLAN.md |/' "$H/findings/GUESSES.md"
printf '### Q1 · Which?\na) x\nb) y\n\n### Q2 · Why?\n**Answer:** see line 5\n' >"$H/QA.md"
expect "unanswered question fails" 1 'C609' lint
sed -i 's/^b) y$/b) y\n**Answer:** a/' "$H/QA.md"
expect "answered QA passes, prose not linted as evidence" 0 '0 error' lint
printf '### Q1 · Which?\n**Answer:**\n"a"\n' >"$H/QA.md"
expect "answer on the next line passes" 0 '0 error' lint
printf '### Q1 · Which?\n**Answer:** pending\n' >"$H/QA.md"
expect "pending answer fails" 1 'C609' lint
rm "$H/QA.md"

# --- plan-lint edge cases ---
quiet() { local out; out=$(lint) || { echo "$out"; return 1; }; grep -q '0 error.s., 0 warning' <<<"$out" || { echo "$out"; return 1; }; }
sp SP-01 '' '- Produces:\n  `fn made(a: u32) -> u32`' src/one.rs
sp SP-02 SP-01 '- Consumes: `fn made(a: u32) -> u32`\n  from SP-01' src/two.rs
expect "wrapped Interfaces items are read whole" 0 "" quiet
sp SP-02 SP-01 '```\n- Consumes: the maker\n```' src/two.rs
expect "a code block in Interfaces is not checked" 0 "" quiet
sp SP-01 '' '- Produces: `a()`' 'src/one.rs` (`m` becomes `pub(crate)`) and `src/shared.rs'
sp SP-02 '' '- Produces: `b()`' 'src/two.rs` (`x` becomes `pub(crate)`)'
expect "names in a Files note are not files" 0 "" quiet
sp SP-02 '' '- Produces: `b()`' 'src/two.rs`,\n  `src/one.rs'
expect "wrapped Modify line is counted" 0 'C606.*src/one.rs' lint
sp SP-02 '' '- Produces: `b()`' src/two.rs
sed -i '/^## Tests/a - one test\n  - a1\n  - a2\n  - a3\n  - a4\n  - a5\n  - a6\n  - a7\n  - a8' "$H/sub-plans/SP-02-x.md"
expect "nested test bullets are not tests" 0 "" quiet
mkdir -p "$W/app/src"; printf 'fn inrepo() {}\n' >"$W/app/src/b.rs"
WA=$(cygpath -m "$W" 2>/dev/null || echo "$W")
sp SP-02 '' "- Consumes: \`fn inrepo()\` from \`src/b.rs\`\n- Consumes: \`fn old()\` from \`$WA/src/a.rs\`" src/two.rs
expect "from a repo-relative or absolute path passes" 0 "" quiet
sp SP-02 '' '- Consumes: `fn nothing()` from `src/nope.rs`' src/two.rs
expect "from a missing file fails" 1 'C603.*nope' lint
sp SP-02 '' '- Produces: `b()`' src/two.rs 'risk:
'
expect "unset risk warns" 0 'S417' lint
sp SP-02 '' '- Produces: `b()`' src/two.rs
printf -- '- R1: adds. `verify: review`\n' >>"$H/SPEC.md"
expect "requirement without an id warns" 0 'C601.*without an id' lint
printf -- '- **R-A1** (001) Adds. `verify: review`\n' >"$H/SPEC.md"
printf -- '---\nupdated: 2099-01-01\n---\n- **Stage:** grilled\n' >"$H/STATUS.md"
printf '## Lifecycles\n- none (checked: grep)\n' >>"$H/SPEC.md"
expect "bulleted none under Lifecycles passes" 1 'R700' lint
expect "bulleted none raises no R703" 1 '' bash -c '! python3 "$1/plan-lint" "$2" "$3" | grep -q R703 && exit 1' _ "$S" "$H" "$W"
printf -- '---\nupdated: 2099-01-01\n---\n- **Stage:** approved\n' >"$H/STATUS.md"

# --- plan-lint file on findings ---
F="$T/lint/findings"; mkdir -p "$F"
printf 'one\ntwo\n' >"$T/lint/a.rs"
printf -- '- The second row is two.\n`a.rs:L2`\n> two\n' >"$F/01-good.md"
expect "finding: citation under its item fails without a citation on the item" 1 'F701' python3 "$S/plan-lint" file "$F/01-good.md" "$T/lint"
printf 'The second row is two.\n`a.rs:L2`\n> two\n\n## Unverified\nIs one used? Not checked.\n' >"$F/02-good.md"
expect "finding: sentence, citation, quote and an open question pass" 0 '0 error' python3 "$S/plan-lint" file "$F/02-good.md" "$T/lint"
printf -- '- The second row is two: `a.rs:L2`\n> two\n' >"$F/03-good.md"
expect "finding: list item with its citation passes" 0 '0 error' python3 "$S/plan-lint" file "$F/03-good.md" "$T/lint"
printf -- '- Nothing backs this.\n' >"$F/04-bad.md"
expect "finding: list item without evidence fails in file mode" 1 'F701' python3 "$S/plan-lint" file "$F/04-bad.md" "$T/lint"
printf 'Two is there, `a.rs:2`.\n' >"$F/05-bad.md"
expect "finding: backticked line without L fails" 1 'E101' python3 "$S/plan-lint" file "$F/05-bad.md" "$T/lint"
printf '| Item | Where |\n|---|---|\n| two | `a.rs:2` |\n' >"$F/06-table.md"
expect "finding: a table may point to a line" 0 '0 error' python3 "$S/plan-lint" file "$F/06-table.md" "$T/lint"
printf 'word %.0s' {1..501} >"$F/07-long.md"
expect "finding: over 500 words fails in file mode" 1 'B601.*cap 500' python3 "$S/plan-lint" file "$F/07-long.md" "$T/lint"
expect "verifier output keeps the report cap" 0 '0 error' bash -c "cp '$F/07-long.md' '$F/verify-1.md' && python3 '$S/plan-lint' file '$F/verify-1.md' '$T/lint'"

# --- gate.ts in a scratch repo ---
R="$T/repo"; mkdir -p "$R"; cd "$R" || exit 1
git init -q; git config user.email t@t; git config user.name t
echo base >a.md; git add .; git commit -qm base; base=$(git rev-parse HEAD)
sed -i "s/^base_sha:.*/base_sha: $base/" "$P"/sub-plans/SP-0{1,2}-*.md
cat >"$P/tests/TEST-PLAN.md" <<'EOF'
| Requirement (SPEC.md §) | Verify | Test name | Red | Sub-plan |
|---|---|---|---|---|
| §1 | test | `adds` | fails | SP-01 |
| §1 | test | `keeps` | passes | SP-01 |
EOF
# The fake runner reads $T/state: red, green, or broken.
export T
cat >"$P/scripts/gate-conf.ts" <<'EOF'
import { readFileSync, writeFileSync } from 'node:fs';
export class GateFail extends Error {}
export const fail = (m: string): never => { throw new GateFail(m); };
export interface Profile { tests?: (d: string, log: number) => void; docs?: (f: readonly string[]) => boolean; markers?: RegExp; globs: readonly string[] }
export const ASSERTION_RE = /AssertionError/;
const app: Profile = {
  tests(dir) {
    const f = { red: '<failure type="AssertionError" message="2 != 3"/>', broken: '<error type="ReferenceError" message="w is not defined"/>' }[readFileSync(`${process.env['T']}/state`, 'utf8').trim()] ?? '';
    writeFileSync(`${dir}/r.xml`, `<testsuite><testcase classname="w" name="adds">${f}</testcase><testcase classname="w" name="keeps"/></testsuite>`);
  },
  docs: (files) => files.every((f) => !readFileSync(f, 'utf8').includes('BAD')),
  markers: /\.skip\b/,
  globs: ['*.js'],
};
export const profileOf = (repo: string): Profile | undefined => (repo === 'app' ? app : undefined);
export interface CheckContext { batchFiles: readonly string[] }
export const checks: Record<string, (c: CheckContext) => void> = {
  'SP-02': (c) => { if (c.batchFiles.length > 0 && !['a.md', 'b.md'].includes(c.batchFiles[0] ?? '')) fail('check_SP_02'); },
};
EOF
G="$P/scripts/gate.ts"
echo red >"$T/state";    expect "red: assertion failure passes red" 0 'GATE PASS SP-01 red' node "$G" SP-01 red
echo broken >"$T/state"; expect "red: compile-style error fails red" 1 'must fail on an assertion, got error' node "$G" SP-01 red
echo green >"$T/state";  expect "red: passing test fails red" 1 'got passed' node "$G" SP-01 red
mkdir -p tests; echo 't' >tests/w.test.js
node "$P/scripts/testlock.ts" lock "$P" SP-01 tests/w.test.js >/dev/null 2>&1
expect "green passes" 0 'GATE PASS SP-01 green' node "$G" SP-01 green
echo 'it.skip(1)' >new.js;  expect "green: new skip marker fails" 1 'marker' node "$G" SP-01 green; rm new.js
echo '// STUB(SP-01)' >s.js; expect "green: STUB marker fails" 1 'STUB' node "$G" SP-01 green; rm s.js
echo 'x' >>tests/w.test.js; expect "green: locked test edit fails" 1 'locked' node "$G" SP-01 green
git checkout -q -- . 2>/dev/null; echo 't' >tests/w.test.js
echo red >"$T/state"; expect "green: failing test fails" 1 'a test failed' node "$G" SP-01 green
echo ok >b.md; echo ok >c.md
expect "docs batch row passes" 0 'GATE PASS SP-02 row 2 green' node "$G" SP-02 green 2
echo BAD >c.md; expect "docs batch row with bad file fails" 1 'docs check failed' node "$G" SP-02 green 2
expect "unknown batch row fails" 1 'no row 9' node "$G" SP-02 green 9
expect "docs whole-diff check sees c.md" 1 'docs check failed' node "$G" SP-02 green
mv "$P/scripts/gate-conf.ts" "$T/conf"; expect "missing gate-conf.ts fails" 1 'missing' node "$G" SP-01 green; mv "$T/conf" "$P/scripts/gate-conf.ts"

# --- overlaps ---
expect "overlaps lists unfinished plan" 0 '2026-01-01-demo · grilled' "$S/overlaps" "$T/plans"

echo; (( fails == 0 )) && echo "all passed" || { echo "$fails failed"; exit 1; }
