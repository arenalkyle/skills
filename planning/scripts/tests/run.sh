#!/usr/bin/env bash
# Tests for new-subplan, plan-lint's sub-plan, spec and findings checks, overlaps and context-report. Run: tests/run.sh
set -uo pipefail
S="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REF="$S/../reference"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fails=0
ok()   { echo "ok   $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
if ! python3 -c '' >/dev/null 2>&1; then
  python3() { python "$@"; }
  export -f python3
fi
sub() { # file, python regex (multiline), replacement: rewrite the file in place
  python3 - "$@" <<'PY'
import re, sys
path, pattern, repl = sys.argv[1:]
with open(path, encoding='utf-8') as f:
    text = f.read()
with open(path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(re.sub(pattern, repl, text, flags=re.M))
PY
}
expect() { # name, expected exit (0|nonzero), grep pattern or "", command...
  local name=$1 want=$2 pat=$3; shift 3
  local out code; out=$("$@" 2>&1); code=$?
  if [[ $want == 0 && $code != 0 ]] || [[ $want != 0 && $code == 0 ]]; then bad "$name (exit $code): ${out:0:300}"; return; fi
  [[ -z $pat ]] || grep -qE "$pat" <<<"$out" || { bad "$name (no /$pat/): ${out:0:300}"; return; }
  ok "$name"
}

# --- plan folder ---
P="$T/plans/2026-01-01-demo"; mkdir -p "$P"
cp "$REF/standard-sections.md" "$P/STANDARD.md"
printf -- '---\nupdated: 2099-01-01\n---\n# Demo status\n- **Stage:** planning\n' >"$P/STATUS.md"

# new-subplan scaffold: unfilled sections and title are errors
"$S/new-subplan" "$P" SP-01 widget code app haiku >/dev/null
expect "scaffold left unfilled fails lint" 1 'S410.*Goal' python3 "$S/plan-lint" "$P" "$T"
expect "scaffold title placeholder flagged" 1 'S413' python3 "$S/plan-lint" "$P" "$T"
expect "new-subplan refuses to overwrite" 1 'exists' "$S/new-subplan" "$P" SP-01 widget code app haiku
expect "new-subplan rejects an unknown flag" 1 'unknown option: --lean' "$S/new-subplan" "$P" SP-09 other code app haiku --lean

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
sub "$P"/sub-plans/SP-02-docs-batch.md '^\| 1 \| `path`, `path` \| todo \|$' '| 1 | `a.md` | todo |\n| 2 | `b.md`, `c.md` | todo |'
expect "two-row batch passes" 0 '0 error' python3 "$S/plan-lint" "$P" "$T"

# reality check
printf '# Spec\n' >"$P/SPEC.md"
expect "planning stage: missing reality check warns" 0 'R700' python3 "$S/plan-lint" "$P" "$T"
sub "$P/STATUS.md" 'Stage:\*\* planning' 'Stage:** grilled'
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
lint() {
  [[ -e $H/PLAN.md ]] || printf '| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
  [[ -e $H/tests/TEST-PLAN.md ]] || printf '| Requirement | Verify | Test | Red | Sub-plan |\n|---|---|---|---|---|\n' >"$H/tests/TEST-PLAN.md"
  python3 "$S/plan-lint" "$H" "$W"
}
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
printf '| Requirement | Verify | Test | Red | Sub-plan |\n|---|---|---|---|---|\n| R-A9 | review | - | - | SP-01 |\n' >"$H/tests/TEST-PLAN.md"
expect "requirement without a test row fails" 1 'C601.*R-A1' lint
printf '| R-A1 | review | - | - | SP-01 |\n' >>"$H/tests/TEST-PLAN.md"
expect "covered requirement passes" 0 '0 error' lint
printf '| SP | Guess | Resolution |\n|---|---|---|\n| SP-01 | uses u32 | |\n' >"$H/findings/GUESSES.md"
expect "unresolved guess fails" 1 'C608' lint
sub "$H/findings/GUESSES.md" '\| uses u32 \| \|' '| uses u32 | fixed in PLAN.md |'
printf '### Q1 · Which?\na) x\nb) y\n\n### Q2 · Why?\n**Answer:** see line 5\n' >"$H/QA.md"
expect "unanswered question fails" 1 'C609' lint
sub "$H/QA.md" '^b\) y$' 'b) y\n**Answer:** a'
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
sub "$H/sub-plans/SP-02-x.md" '^(## Tests.*)$' '\1\n- one test\n  - a1\n  - a2\n  - a3\n  - a4\n  - a5\n  - a6\n  - a7\n  - a8'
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
expect "bulleted none raises no R703" 0 'R700' bash -c 'out=$(python3 "$1/plan-lint" "$2" "$3"); echo "$out"; ! grep -q R703 <<<"$out"' _ "$S" "$H" "$W"
printf '# Spec\n## Lifecycles\n| Thing | Created | Repeated | Resumed | Restart |\n|---|---|---|---|---|\n' >"$H/SPEC.md"
expect "short lifecycle table fails" 1 'R703.*needs a table' lint
printf -- '---\nupdated: 2099-01-01\n---\n- **Stage:** approved\n' >"$H/STATUS.md"
rm "$H/SPEC.md" "$H/findings/GUESSES.md"

# --- requirement ids in TEST-PLAN ---
printf -- '- **R-1** adds. `verify: review`\n' >"$H/SPEC.md"
printf '| Requirement | Verify | Test | Red | Sub-plan |\n|---|---|---|---|---|\n| §1 | review | - | - | SP-01 |\n' >"$H/tests/TEST-PLAN.md"
expect "TEST-PLAN without any R- id only warns" 0 'C601.*R-1' lint
printf '| R-1 | review | - | - | - |\n' >>"$H/tests/TEST-PLAN.md"
expect "requirement row without a sub-plan fails" 1 'C601.*R-1' lint
printf -- '- **R-A1** adds. `verify: test`\n' >"$H/SPEC.md"
printf '| Requirement | Verify | Test | Red | Sub-plan |\n|---|---|---|---|---|\n' >"$H/tests/TEST-PLAN.md"
expect "header-only TEST-PLAN fails an R- id requirement" 1 'C601.*R-A1' lint
rm "$H/SPEC.md" "$H/tests/TEST-PLAN.md"

# --- Interfaces ---
# clean: no errors (warnings allowed)
passes() { expect "$1" 0 "${2:-0 error}" lint; }
without() { # name, code that must not be reported
  local out code; out=$(lint 2>&1); code=$?
  # a crash also exits 1, so ask for the summary line a finished run prints
  if (( code > 1 )) || ! grep -qE '^plan-lint: [0-9]+ error' <<<"$out"; then bad "$1 (crashed, exit $code): ${out: -300}"
  elif grep -q "$2" <<<"$out"; then bad "$1: ${out:0:300}"; else ok "$1"; fi; }
crashed=$(lint() { echo Traceback; return 1; }; without probe C000)
expect "without fails when lint crashes" 0 'FAIL probe .crashed' echo "$crashed"
sp SP-01 '' '- Produces: the maker helper' src/one.rs
sp SP-02 SP-01 '- Consumes: `made` from SP-01' src/two.rs
passes "consuming from a prose Produces only warns" 'C604.*does not produce'
printf '## Interfaces\n- `fn other()`\n' >"$H/PLAN.md"; printf '| SP-01 |\n| SP-02 |\n' >>"$H/PLAN.md"
passes "prose Produces, signature not in PLAN.md, only warns" 'C604.*not in PLAN.md'
printf '## Design\n`fn made()` makes.\n## Interfaces\n- `fn made() -> u64`\n| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
sp SP-01 '' '- Produces: `fn made()`' src/one.rs
sp SP-02 SP-01 '- Consumes: `fn made()` from SP-01' src/two.rs
expect "PLAN.md match is whole and inside Interfaces only" 1 'C604.*not in PLAN.md' lint
printf '## Interfaces\n```rust\nfn made();\n```\n| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
passes "fenced signature in PLAN.md counts"
printf '## Design\nx\n| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
without "PLAN.md without Interfaces is not searched" C604
printf '## Interfaces\n```rust\nfn made(\n    a: u32,\n);\n```\n| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
sp SP-01 '' '- Produces: `fn made(a: u32)`' src/one.rs
sp SP-02 SP-01 '- Consumes: `fn made(a: u32)` from SP-01' src/two.rs
without "wrapped fenced signature in PLAN.md counts" C604
printf '## Interfaces\n```rust\n// adder (see below\nconst OPEN: char = %s;\nfn made(a: u32);\n```\n| SP-01 |\n| SP-02 |\n' "'('" >"$H/PLAN.md"
without "paren in a comment or literal holds no lines" C604
printf '## Interfaces\n```rust\nfn made(a: u32); // adds\n```\n| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
without "trailing comment is not part of a signature" C604
printf '## Interfaces\n```rust\n/* adder (see below\nfor more */\nfn made(a: u32);\n```\n| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
without "multi-line block comment is not part of a signature" C604
printf '## Interfaces\n```python\n#adder (see below\nfn made(a: u32); #and (more\n```\n| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
without "# comment without a space is dropped" C604
printf '## Interfaces\n```rust\n#[must_use] fn made(a: u32);\n```\n| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
sp SP-01 '' '- Produces: `#[must_use] fn made(a: u32)`' src/one.rs
sp SP-02 SP-01 '- Consumes: `#[must_use] fn made(a: u32)` from SP-01' src/two.rs
without "Rust attribute is not a comment" C604
printf '## Interfaces\n- `made()`\n| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
sp SP-01 '' '- Produces: `made()` returning u32' src/one.rs
sp SP-02 SP-01 '- Consumes: `made` from SP-01' src/two.rs
passes "bare name of a produced signature only warns" 'C604.*does not produce'
rm "$H/PLAN.md"
sp SP-01 '' '- Produces:\n  - `fn made()`\n  * `fn two()`' src/one.rs
passes "nested Produces are read"
sp SP-02 SP-01 '- Consumes:\n  - `fn made()` from SP-01\n  - `fn gone()` from SP-01' src/two.rs
expect "nested Consumes are checked" 1 'C604.*gone' lint
sp SP-02 SP-01 '- Consumes: `fn made()` from SP-01, `fn gone()` from SP-01' src/two.rs
expect "second entry on a Consumes line is checked" 1 'C604.*gone' lint
sp SP-02 '' '- Consumes: none' src/two.rs
without "Consumes: none is exempt" C605
printf 'func (s *S) Here() {}\n' >"$W/src/g.go"
sp SP-02 '' '- Consumes: `func (s *S) Gone()` from `src/g.go`' src/two.rs
expect "Go method resolves to its name" 1 'C603.*Gone' lint

# --- shared files and size ---
sp SP-01 '' '- Produces: `a()`' src/lib.rs
sp SP-02 '' '- Produces: `b()`' src/lib.rs
sub "$H/sub-plans/SP-02-x.md" '^repo: app$' 'repo: other'
without "same path in two repos is two files" C606
sp SP-02 '' '- Produces: `b()`' 'src/lib.rs:1-5,9-12'
passes "line ranges after a path are ignored" 'C606.*src/lib.rs'
sp SP-02 '' '- Produces: `b()`' src/two.rs
sub "$H/sub-plans/SP-02-x.md" '^(## Tests.*)$' '\1\n* t1\n* t2\n* t3\n* t4\n* t5\n* t6\n* t7\n* t8\n* t9'
passes "nine test bullets warn" 'C607.*9 tests'
printf '## Batch\n| Row | Files | Status |\n|---|---|---|\n| 1 | `a` | todo |\n| 2 | `b` | todo |\n' >>"$H/sub-plans/SP-02-x.md"
without "a batch sub-plan has no size limit" C607
sp SP-02 '' '- Produces: `b()`' src/two.rs

# --- guesses and QA ---
for cell in '' ' - |'; do
  printf '| SP | Guess | Resolution |\n|---|---|---|\n| SP-01 | uses u32 |%s\n' "$cell" >"$H/findings/GUESSES.md"
  expect "guess with resolution '${cell:- missing}' fails" 1 'C608' lint
done
rm "$H/findings/GUESSES.md"
for answer in '' ' Pending' ' pending.' '\npending' '\n\n---' ' pending\n\n---'; do
  printf "### Q1 · Which?\n**Answer:**$answer\n\n## Round 2\n" >"$H/QA.md"
  expect "answer '$answer' is no answer" 1 'C609' lint
done
printf '### Q1 · Which?\n```sh\n# a comment\n```\n**Answer:** a\n' >"$H/QA.md"
without "a comment in a code fence is no heading" C609
printf '### Q1 · Which?\n**Answer:** ghp_%s\n' "$(printf 'a%.0s' {1..30})" >"$H/QA.md"
expect "secret in QA.md fails" 1 'X801' lint
rm "$H/QA.md"

# --- quotes and "//" in fenced Interfaces ---
quoted() { # name, fence tag, signature on the first fence line (a second signature follows it)
  printf '## Interfaces\n```%s\n%s\nfn after()\n```\n| SP-01 |\n| SP-02 |\n' "$2" "$3" >"$H/PLAN.md"
  sp SP-01 '' "- Produces: \`$3\`\n- Produces: \`fn after()\`" src/one.rs
  sp SP-02 SP-01 "- Consumes: \`$3\` from SP-01\n- Consumes: \`fn after()\` from SP-01" src/two.rs
  without "$1" C604
}
for tag in python ''; do
  quoted "/* in a single-quoted string opens no comment ($tag)" "$tag" "def f(g='src/*.py')"
  quoted "paren in a single-quoted string holds no lines ($tag)" "$tag" "def f(sep='a(')"
  quoted "floor division is not a comment ($tag)" "$tag" "def f(n=10 // 3, m=10//2)"
done
quoted "floor division of a name in a python fence" python "def f(m=n//2)"
for tag in js jsx ts tsx; do
  quoted "any single-quoted string is a literal ($tag)" "$tag" "f(x: string, y: 'a(' , z: T & 'b(')"
done
for open in '=' '(' '[' '| '; do
  quoted "untagged string after $open" '' "def f(a, b $open'x(y')$([[ $open == '(' ]] && echo ')')$([[ $open == '[' ]] && echo ']')"
done
kept() { # name, fence body (printf format), signature it must still yield
  printf "## Interfaces\n\`\`\`\n$2\nfn after()\n\`\`\`\n| SP-01 |\n| SP-02 |\n" >"$H/PLAN.md"
  sp SP-01 '' "- Produces: \`$3\`\n- Produces: \`fn after()\`" src/one.rs
  sp SP-02 SP-01 "- Consumes: \`$3\` from SP-01\n- Consumes: \`fn after()\` from SP-01" src/two.rs
  without "$1" C604
}
kept "'static then a comment quoting a paren" "fn g(x: Box<dyn T + 'static>, // closes at '('\n) -> u8" "fn g(x: Box<dyn T + 'static>) -> u8"
kept "lifetimes then an apostrophe in a comment" "fn h<'a, 'b>(x: Foo<'a, 'b>) // both callers' data" "fn h<'a, 'b>(x: Foo<'a, 'b>)"
kept "bound lifetime then a quoted comma" "fn i(a: Box<dyn Fn() + 'a>, // split on ','\n)" "fn i(a: Box<dyn Fn() + 'a>)"
kept "'static bound then a quoted space" "struct S<T: 'static> // or ' '" "struct S<T: 'static>"
kept "lifetime bound then a quoted block comment" "fn j<T: Tr + 'a, /* sep ',' */ U>(a: T)" "fn j<T: Tr + 'a,  U>(a: T)"
kept "untagged // after a type is a comment" "def made(x: Int): String // Int, not Long" "def made(x: Int): String"
kept "untagged // after a paren is a comment" "def made(x) // TODO, later" "def made(x)"
kept "untagged comment starting with a number" "const MAX: u32 = 10 // 3 retries" "const MAX: u32 = 10"
quoted "prefixed single-quoted string is a literal" '' "def f(sep=rb'a(')"
for tag in rust ''; do
  quoted "lifetimes are not strings ($tag)" "$tag" "fn f<'a, 'b>(x: &'a str, y: &'b str, z: Foo<'a, '_>) -> Box<dyn T + 'static>"
  printf "## Interfaces\n\`\`\`%s\nfn made<'a>(x: &'a str, // don't (\n    y: u32, /* it's ( */\n) // y's\nfn after()\n\`\`\`\n| SP-01 |\n| SP-02 |\n" "$tag" >"$H/PLAN.md"
  sp SP-01 '' "- Produces: \`fn made<'a>(x: &'a str, y: u32)\`\n- Produces: \`fn after()\`" src/one.rs
  sp SP-02 SP-01 "- Consumes: \`fn made<'a>(x: &'a str, y: u32)\` from SP-01\n- Consumes: \`fn after()\` from SP-01" src/two.rs
  without "// and /* comments with apostrophes are dropped ($tag)" C604
done
printf '## Interfaces\n```\ndef made(x: Int, // count (of\n  y: Int)\n```\n| SP-01 |\n| SP-02 |\n' >"$H/PLAN.md"
sp SP-01 '' '- Produces: `def made(x: Int, y: Int)`' src/one.rs
sp SP-02 SP-01 '- Consumes: `def made(x: Int, y: Int)` from SP-01' src/two.rs
without "a // comment in an untagged def is dropped" C604
rm "$H/PLAN.md"

# --- requirements not written as bullets ---
sp SP-01 '' '- Produces: `a()`' src/one.rs; sp SP-02 '' '- Produces: `b()`' src/two.rs
printf '| Requirement | Verify | Test | Red | Sub-plan |\n|---|---|---|---|---|\n| R-A9 | review | - | - | SP-01 |\n' >"$H/tests/TEST-PLAN.md"
for req in '1. **R-A1** (001) Adds. `verify: review`' '**R-A1** (001) Adds.\n`verify: review`' 'R-A1 (001) Adds. `verify: review`' \
           '### R-A1\n\nAdds. `verify: review`' '| R-A1 | Adds | `verify: review` |'; do
  printf "$req\n" >"$H/SPEC.md"
  expect "non-bullet requirement is checked: $req" 0 'C601.*R-A1 has no' lint
done
for req in '1. Adds.' '- R-A1 (001) Adds.' '- **R-A1 (001)** Adds.' '- **R-A1:** Adds.' '- [ ] **R-A1** Adds.' '- Adds, unlike R-A2.'; do
  printf -- '%s `verify: review`\n' "$req" >"$H/SPEC.md"
  expect "item without an id warns: $req" 0 'C601.*without an id' lint
done
printf 'R-A1 is mentioned here, with `verify: review`.\n**R-A2** was dropped.\n\n| R-A3 | moved |\n\nEvery requirement has a `verify:` kind.\n```\n1. **R-A4** `verify: review`\n```\n> **R-A5** `verify: review`\n' >"$H/SPEC.md"
without "mentions of an id are not requirements" C601
rm "$H/SPEC.md" "$H/tests/TEST-PLAN.md"

# --- tests written as a table ---
tests_are() { # Tests section body
  sp SP-02 '' '- Produces: `b()`' src/two.rs
  sub "$H/sub-plans/SP-02-x.md" '^(## Tests.*\n).*' "\\1$1"
}
rows=$(printf '| t%s | 1 |\\n' 1 2 3 4 5 6 7 8 9)
tests_are "| Test name | Asserts |\\n|---|---|\\n$rows"
expect "tests written as a table are counted" 0 'C607.*9 tests' lint
tests_are "- \`adds\` with these values:\\n\\n| Input | Expected |\\n|---|---|\\n$rows"
without "a value table under a listed test is not tests" C607
tests_are "- \`adds\`\\n\\n| Test name | Asserts |\\n|---|---|\\n$rows"
without "a test table next to a list is not counted" C607
for head in 'Case | Expected' 'Input | Test value'; do
  tests_are "| $head |\\n|---|---|\\n$rows"
  without "a value table headed $head is not tests" C607
done
tests_are "| Test | Asserts |\\n|---|---|\\n$rows"
expect "a table headed Test is counted" 0 'C607.*9 tests' lint
tests_are "The test table below is prose.\\n| test one |\\n| test two |"
without "table-like lines without a header row are not tests" C607

# --- new-subplan frontmatter ---
expect "scaffold has a risk key" 0 '^risk:' grep '^risk:' "$P"/sub-plans/SP-01-widget.md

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

# --- plan-lint: quotes, secrets, false alarms and crashes ---
# bad samples are split with %s, so this file never holds one whole
Q="$T/quotes"; mkdir -p "$Q/my dir" "$Q/plan/sub-plans"
printf 'one\ntwo\nthree\n' >"$Q/a.txt"
printf 'real text\n' >"$Q/my dir/a.md"
one() { python3 "$S/plan-lint" file "$Q/r.md" "$Q" "$@"; }
cites() { printf 'A.\n`%s:L%s`\n%s\n' "$1" "$2" "$3" >"$Q/r.md"; } # path, rows, quote line
status() { printf '%b---\nupdated: %s\n---\n- **Stage:** planning\n' "$1" "$2" >"$Q/plan/STATUS.md"; } # prefix, date
whole() { python3 "$S/plan-lint" "$Q/plan" "$Q"; }

cites Makefile 1 '> made up'
expect "extensionless path is checked" 1 'E104' one
cites 'my dir/a.md' 1 '> made up'
expect "path with a space is checked" 1 'E106' one
cites a.txt '1,3' '> one'
expect "several ranges fail" 1 'E101' one
cites a.txt 1 '>'
expect "blank quote fails" 1 'E102' one

sk_word() {
  local out
  printf 'See docs/as%s\n' 'k-the-owner-which-option.md' >"$Q/r.md"
  out=$(one) || { echo "$out"; return 1; }
  grep -q '0 error' <<<"$out" || { echo "$out"; return 1; }
  printf 'key s%s\n' 'k-abcdefghij0123456789ABCD' >"$Q/r.md"
  out=$(one) && { echo "$out"; return 1; }
  grep -q 'X801' <<<"$out" || { echo "$out"; return 1; }
}
expect "sk inside a word passes" 0 "" sk_word

printf 'The status line %s shows cost.\n\nCall `example.com:%s`.\n' 2 443 >"$Q/r.md"
expect "prose and ports pass" 0 '0 error' one
printf 'A.\n```text\n`%s:L%s`\n> made up\n```\n' gone.md 1 >"$Q/r.md"
expect "fenced citation is ignored" 0 '0 error' one

placeholder() {
  local out
  status '' 2099-01-01
  printf '# Plan\nName the `TO%s` list.\n' DO >"$Q/plan/PLAN.md"
  out=$(whole) || { echo "$out"; return 1; }
  ! grep -q 'B602' <<<"$out" || { echo "$out"; return 1; }
  printf '# Plan\nTO%s\n' DO >"$Q/plan/PLAN.md"
  out=$(whole) && { echo "$out"; return 1; }
  grep -q 'B602' <<<"$out" || { echo "$out"; return 1; }
}
expect "placeholder in backticks passes" 0 "" placeholder
rm -f "$Q/plan/PLAN.md"

bom() {
  local out
  status '\357\273\277' 2099-01-01
  out=$(whole) || { echo "$out"; return 1; }
  ! grep -q 'P501' <<<"$out" || { echo "$out"; return 1; }
}
expect "BOM is read" 0 "" bom

unreadable() {
  local out
  printf '\377\376x\0\n\0' >"$Q/r.md"
  out=$(one 2>&1) && { echo "$out"; return 1; }
  grep -q 'E100' <<<"$out" && ! grep -q 'Traceback' <<<"$out" || { echo "$out"; return 1; }
  status '' "2026-02-$((31))"
  out=$(whole 2>&1) && { echo "$out"; return 1; }
  grep -q 'P501' <<<"$out" && ! grep -q 'Traceback' <<<"$out" || { echo "$out"; return 1; }
}
expect "UTF-16 and impossible date are errors" 0 "" unreadable

keeps_lf() {
  local out
  cites a.txt 1 '> two'
  out=$(one --fix-lines) || { echo "$out"; return 1; }
  grep -q 'FIXED' <<<"$out" || { echo "$out"; return 1; }
  [[ $(tr -cd '\r' <"$Q/r.md" | wc -c) -eq 0 ]] || { echo "CR byte written"; return 1; }
}
expect "fix-lines keeps LF" 0 "" keeps_lf

# --- plan-lint: file mode, core files, models, stages ---
C="$T/core"; CP="$C/plan"
stage() { printf -- '---\nupdated: 2099-01-01\n---\n- **Stage:** %s\n' "$1" >"$CP/STATUS.md"; }
fresh() { rm -rf "$C"; mkdir -p "$CP"/{sub-plans,findings,reviews,tests}; stage planning; }
cplan() { python3 "$S/plan-lint" "$CP" "$C"; }
cfile() { python3 "$S/plan-lint" file "$CP/$1" "$C"; }
sp4() { # file name, model
  { printf -- '---\nid: %s\ntitle: t\nkind: docs\nrepo: app\nmodel: %s\ndepends_on: []\nstatus: todo\n---\n' "${1:0:5}" "$2"
    for h in Goal 'Read first' Files Interfaces Tests Steps Gate Report 'Out of scope' 'Stop and report when'; do printf '## %s\nx\n' "$h"; done
  } >"$CP/sub-plans/$1"
}
table() { printf '| SP-01 |\n' >"$CP/PLAN.md"; }

fresh; printf '### C-1 maybe\n' >"$CP/findings/CLAIMS.md"
expect "file mode checks claims" 1 'C201' cfile findings/CLAIMS.md
fresh; printf 'Fine.\n' >"$CP/reviews/SP-01.md"
expect "file mode checks reviews" 1 'R904' cfile reviews/SP-01.md
fresh; printf '### C-001 · confirmed\n**Claim:** x\n**Needed by:** y\n' >"$CP/findings/verify-1.md"
expect "file mode checks verifier files" 1 'C205' cfile findings/verify-1.md

core_files() {
  local out
  stage approved
  printf '| R | Sub-plan |\n|---|---|\n' >"$CP/tests/TEST-PLAN.md"
  out=$(cplan) && { echo "$out"; return 1; }
  grep -q 'P506' <<<"$out" || { echo "$out"; return 1; }
  printf '# Plan\n' >"$CP/PLAN.md"; rm "$CP/tests/TEST-PLAN.md"
  out=$(cplan) && { echo "$out"; return 1; }
  grep -q 'P507' <<<"$out" || { echo "$out"; return 1; }
}
fresh; expect "approved needs its core files" 0 "" core_files
fresh; printf '| R | Sub-plan |\n|---|---|\n| x | SP-99 |\n' >"$CP/tests/TEST-PLAN.md"
expect "unknown sub-plan in a test row fails" 1 'C610.*SP-99' cplan

duplicate() {
  local out code
  table; sp4 SP-01-a.md haiku; sp4 SP-01-b.md haiku
  out=$(cplan) && { echo "$out"; return 1; }
  grep -q 'P508' <<<"$out" || { echo "$out"; return 1; }
  out=$("$S/new-subplan" "$CP" SP-01 z docs app sonnet 2>&1); code=$?
  [[ $code == 1 ]] && grep -q 'used' <<<"$out" || { echo "$code $out"; return 1; }
}
fresh; expect "duplicate id fails" 0 "" duplicate
fresh; table; sp4 SP-01-x.md haiku; : >"$CP/sub-plans/.DS_Store"
expect "stray files are not sub-plans" 0 '0 error' cplan
fresh; table; sp4 SP-01-x.md some-new-model
expect "any builder model" 0 '0 error' cplan
fresh; table; sp4 SP-01-x.md ''
expect "empty model fails" 1 'S404' cplan
fresh; printf 'word %.0s' {1..400} >>"$CP/STATUS.md"
expect "long status passes" 0 '0 error' cplan

unused_stages() {
  local out s
  for s in 'final review' 'awaiting merge'; do
    stage "$s"
    out=$(cplan) && { echo "$s: $out"; return 1; }
    grep -q 'P502' <<<"$out" || { echo "$s: $out"; return 1; }
  done
}
fresh; expect "unused stages fail" 0 "" unused_stages

notes() {
  local out
  printf -- '- Nothing backs this.\n' >"$CP/findings/SP-01-notes.md"
  out=$(cfile findings/SP-01-notes.md) || { echo "$out"; return 1; }
  out=$(cplan) || { echo "$out"; return 1; }
}
fresh; expect "sub-plan notes need no evidence" 0 "" notes

run_file() {
  local out f
  printf 'one\ntwo\nthree\n' >"$C/a.txt"
  { printf '`%s:L%s`\n> made up\n' Makefile 1 gone.md 1
    printf '`%s:L%s`\n>\n' a.txt 1
    printf '`%s:L%s`\n> one\n' a.txt '1,3'
    printf 'Two is there, `%s:%s`.\n' a.txt 2
  } >"$CP/RUN.md"
  cp "$CP/RUN.md" "$CP/RUN-2099-01-01.md"
  out=$(cplan) || { echo "$out"; return 1; }
  for f in RUN.md RUN-2099-01-01.md; do
    out=$(cfile "$f") || { echo "$out"; return 1; }
  done
  printf 'key s%s\n' 'k-abcdefghij0123456789ABCD' >>"$CP/RUN.md"
  out=$(cfile RUN.md) && { echo "$out"; return 1; }
  grep -q 'X801' <<<"$out" || { echo "$out"; return 1; }
  out=$(cplan) && { echo "$out"; return 1; }
  grep -q 'X801' <<<"$out" || { echo "$out"; return 1; }
}
fresh; expect "run file is the user's words" 0 "" run_file

# --- overlaps ---
expect "overlaps lists unfinished plan" 0 '2026-01-01-demo · grilled' "$S/overlaps" "$T/plans"

missing_folder() {
  local out code
  out=$(cd "$T" && "$S/overlaps" ./no-such-dir 2>&1); code=$?
  [[ $code == 2 ]] && grep -q 'no such folder' <<<"$out" || { echo "exit $code: $out"; return 1; }
}
expect "missing plans folder fails" 0 "" missing_folder

mkdir -p "$T/stub"
printf '#!/usr/bin/env bash\necho "#1 foo(bar) [x]"\n' >"$T/stub/gh"; chmod +x "$T/stub/gh"
expect "keyword is literal" 0 '#1 foo\(bar\)' env PATH="$T/stub:$PATH" "$S/overlaps" "$T/plans" "$T" -- 'foo('

done_plan() {
  local out stage
  for stage in done implementing; do
    mkdir -p "$T/stages/2026-01-01-$stage"
    printf -- '- **Stage:** %s\n' "$stage" >"$T/stages/2026-01-01-$stage/STATUS.md"
  done
  out=$("$S/overlaps" "$T/stages" 2>&1) || { echo "$out"; return 1; }
  grep -q '2026-01-01-implementing' <<<"$out" && ! grep -q '2026-01-01-done' <<<"$out" || { echo "$out"; return 1; }
}
expect "done plan is not listed" 0 "" done_plan

# --- context-report ---
zero='{"type":"assistant","message":{"id":"a","usage":{"input_tokens":0}}}'
call='{"type":"assistant","message":{"id":"b","usage":{"input_tokens":10,"cache_read_input_tokens":20,"cache_creation_input_tokens":30}}}'
printf '%s\n' "$zero" >"$T/zero.jsonl"
printf '%s\n' "$zero" "$call" >"$T/passing.jsonl"
zero_usage() {
  local out code
  out=$(python3 "$S/context-report" "$T/zero.jsonl" 2>&1); code=$?
  [[ $code == 1 ]] && grep -q 'no assistant calls with usage' <<<"$out" && ! grep -q Traceback <<<"$out" || { echo "exit $code: $out"; return 1; }
  out=$(python3 "$S/context-report" "$T/passing.jsonl" 2>&1); code=$?
  [[ $code == 0 ]] && ! grep -q Traceback <<<"$out" || { echo "exit $code: $out"; return 1; }
}
expect "zero usage does not crash" 0 "" zero_usage
expect "report prints to an ASCII pipe" 0 "" env PYTHONIOENCODING=ascii bash -c 'python3 "$1" "$2"' _ "$S/context-report" "$T/passing.jsonl"

turn() { # message id, input, cache read, cache creation, output, Bash command ("" for a text block)
  local block='{"type":"text","text":"ok"}'
  [[ -z $6 ]] || block='{"type":"tool_use","id":"t-'$1'","name":"Bash","input":{"command":"'$6'"}}'
  printf '{"type":"assistant","message":{"id":"%s","usage":{"input_tokens":%s,"cache_read_input_tokens":%s,"cache_creation_input_tokens":%s,"output_tokens":%s},"content":[%s]}}\n' "$1" "$2" "$3" "$4" "$5" "$block"
}
now_is() { # config folder, expected output
  local out code
  out=$(CLAUDE_CONFIG_DIR="$1" python3 "$S/context-report" --now word-1 2>&1); code=$?
  out=${out//$'\r'/}
  [[ $code == 0 && $out == "$2" ]] || { echo "exit $code, wanted $2: ${out:0:200}"; return 1; }
}

mkdir -p "$T/now-sum/projects/p"
turn a 10 20 30 99 'probe word-1' >"$T/now-sum/projects/p/s.jsonl"
expect "now: sums usage" 0 "" now_is "$T/now-sum" 60

mkdir -p "$T/now-last/projects/p" "$T/now-old/projects/p"
{ turn a 10 20 30 9 'probe word-1'; turn b 25 25 25 9 ''; } >"$T/now-last/projects/p/s.jsonl"
{ turn a 10 20 30 9 'probe word-1'; turn b 25 25 25 9 'other'; } >"$T/now-old/projects/p/s.jsonl"
now_latest() { now_is "$T/now-last" 75 && now_is "$T/now-old" unknown; }
expect "now: latest usage, latest command" 0 "" now_latest

mkdir -p "$T/now-agent/projects/p/s/subagents"
turn a 10 20 30 9 'probe word-1' >"$T/now-agent/projects/p/s/subagents/agent-x.jsonl"
turn b 100 200 300 9 'other' >"$T/now-agent/projects/p/s.jsonl"
expect "now: finds the agent" 0 "" now_is "$T/now-agent" 60

mkdir -p "$T/now-empty/projects" "$T/now-text/projects/p" "$T/now-bare"
echo 'not json word-1' >"$T/now-text/projects/p/s.jsonl"
now_unknown() { now_is "$T/now-empty" unknown && now_is "$T/now-text" unknown && now_is "$T/now-bare" unknown; }
expect "now: unknown" 0 "" now_unknown

echo; (( fails == 0 )) && echo "all passed" || { echo "$fails failed"; exit 1; }
