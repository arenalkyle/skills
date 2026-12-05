#!/usr/bin/env bash
# Plan gate engine. Copy into <plan>/scripts/ beside gate.conf; never edit per plan.
#   gate.sh SP-NN red|green [row]     run from the checkout root of the sub-plan's repo
# Plan-specific commands live in <plan>/scripts/gate.conf (see gate.conf.example).
set -euo pipefail

usage="usage: gate.sh SP-NN red|green [batch row]"
sp=${1:?$usage}; mode=${2:?$usage}; row=${3:-}
[[ $mode == red || $mode == green ]] || { echo "$usage" >&2; exit 2; }
plan="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
file=$(ls "$plan"/sub-plans/"$sp"-*.md 2>/dev/null | head -1)
[[ -n $file ]] || { echo "gate: no sub-plan $sp" >&2; exit 2; }
fm() { awk -v k="$1" '/^---$/{n++; next} n==1 && $1==k":" {sub(/^[^:]+:[ ]*/, ""); sub(/[ ]*#.*$/, ""); print; exit}' "$file"; }
repo=$(fm repo); kind=$(fm kind); base=$(fm base_sha)
label="$sp${row:+ row $row} $mode"
fail() { echo "GATE FAIL $label: $*" >&2; exit 1; }
pass() { echo "GATE PASS $label"; exit 0; }
report_dir="${TMPDIR:-/tmp}/gate-$(basename "$plan")/$sp${row:+-r$row}-$mode"
rm -rf "$report_dir"; mkdir -p "$report_dir"

ASSERTION_RE='Assert'   # gate.conf may override: matched against a failure's type and message
conf="$plan/scripts/gate.conf"
[[ -f $conf ]] || fail "missing $conf"
# shellcheck source=/dev/null
source "$conf"
declare -F profile_of >/dev/null || fail "gate.conf defines no profile_of"
p=$(profile_of "$repo"); [[ -n $p ]] || fail "gate.conf has no profile for repo $repo"
has() { declare -F "$1" >/dev/null; }

# Batch row files: the Files cell of row $row in the sub-plan's "## Batch" table, backticked paths.
BATCH_FILES=()
if [[ -n $row ]]; then
  cells=$(awk -F'|' -v r="$row" '/^## /{b=($0=="## Batch")} b && NF>3 {gsub(/^ +| +$/,"",$2); if ($2==r) print $3}' "$file")
  [[ -n $cells ]] || fail "no row $row in ## Batch"
  mapfile -t BATCH_FILES < <(grep -oE '`[^`]+`' <<<"$cells" | tr -d '`')
fi
export BATCH_FILES

# TEST-PLAN rows for this sub-plan with Verify = test: "name<TAB>red".
tests() {
  awk -F'|' -v sp="$sp" 'NF>5 { for (i=2;i<=6;i++) gsub(/^ +| +$/, "", $i); if ($6==sp && $3=="test") print $4 "\t" $5 }' \
    "$plan/tests/TEST-PLAN.md" | sed 's/`//g'
}

run_tests() { # prints the report dir; the profile writes JUnit XML files into it
  has "${p}_tests" || fail "gate.conf defines no ${p}_tests"
  "${p}_tests" "$report_dir" >"$report_dir.log" 2>&1 || true
  compgen -G "$report_dir/*.xml" >/dev/null || fail "no JUnit XML in $report_dir; see $report_dir.log"
}

junit() { # junit result <name> | junit failures
  python3 - "$report_dir" "$ASSERTION_RE" "$@" <<'PY'
import sys, glob, re, xml.etree.ElementTree as ET
d, assert_re, cmd = sys.argv[1], re.compile(sys.argv[2]), sys.argv[3]
cases = [tc for f in sorted(glob.glob(d + '/*.xml')) for tc in ET.parse(f).iter('testcase')]
def state(tc):
    f, e = tc.find('failure'), tc.find('error')
    if tc.find('skipped') is not None: return 'skipped'
    if f is None and e is None: return 'passed'
    bad = f if f is not None else e
    return 'assertion' if f is not None and assert_re.search((bad.get('type') or '') + ' ' + (bad.get('message') or '')) else 'error'
if cmd == 'failures':
    print(sum(state(tc) in ('assertion', 'error') for tc in cases)); sys.exit()
name = sys.argv[4]
for tc in cases:
    n, c = tc.get('name', ''), tc.get('classname', '')
    if name in (n, f'{c}.{n}', f'{c} > {n}', f'{c}#{n}') or n.endswith(' > ' + name):
        print(state(tc)); sys.exit()
print('missing')
PY
}

check_names() { # $1 = red|green
  local n=0 name red r
  while IFS=$'\t' read -r name red; do
    n=$((n+1)); r=$(junit result "$name")
    if [[ $1 == green ]]; then [[ $r == passed ]] || fail "test '$name' is $r"
    elif [[ $red == passes ]]; then [[ $r == passed ]] || fail "Red: passes test '$name' is $r"
    else [[ $r == assertion ]] || fail "test '$name' must fail on an assertion, got $r"; fi
  done < <(tests)
  (( n > 0 )) || fail "no TEST-PLAN test rows for $sp"
}

changed_files() { # tracked changes since base plus untracked files, optionally limited to pathspecs
  { git diff --name-only --diff-filter=AM "$base" -- "$@"; git ls-files -o --exclude-standard -- "$@"; } | sort -u
}

no_new_markers() {
  [[ -n $base ]] || fail "base_sha is empty in $file"
  local re_var="${p}_markers" globs_var="${p}_globs[@]" added untracked
  if [[ -n ${!re_var:-} ]]; then
    local globs=("${!globs_var:-.}")
    added=$(git diff "$base" -- "${globs[@]}" | grep -E '^\+' | grep -vE '^\+\+\+' || true)
    untracked=$(git ls-files -o --exclude-standard -- "${globs[@]}")
    # Nothing is committed during work, so new files are untracked: read them whole.
    [[ -z $untracked ]] || added+=$'\n'$(xargs cat <<<"$untracked")
    grep -qE "${!re_var}" <<<"$added" && fail "new skip, only or suppression marker since $base"
  fi
  if git grep -n --untracked -F "STUB($sp)" -- . >/dev/null; then fail "STUB($sp) marker left"; fi
  return 0
}

lock_verify() { "$plan/scripts/testlock.sh" verify "$plan" "$sp" || fail "locked test files changed"; }

if [[ $mode == red ]]; then
  [[ $kind == code ]] || { echo "gate: $sp is $kind; no red step"; pass; }
  run_tests; check_names red; pass
fi

case $kind in
  code)
    lock_verify
    if has "${p}_build"; then "${p}_build" || fail "${p}_build"; fi
    run_tests
    (( $(junit failures) == 0 )) || fail "a test failed; see $report_dir.log"
    check_names green
    no_new_markers
    if has "${p}_mutation"; then "${p}_mutation" || fail "${p}_mutation"; fi ;;
  config)
    [[ -s $plan/tests/locks/$sp.sha256 ]] && lock_verify
    if has "${p}_build"; then "${p}_build" || fail "${p}_build"; fi
    if [[ -n $(tests) ]]; then run_tests; check_names green; fi ;;
  docs)
    if has "${p}_docs"; then
      if (( ${#BATCH_FILES[@]} )); then files=("${BATCH_FILES[@]}")
      else [[ -n $base ]] || fail "base_sha is empty in $file"; mapfile -t files < <(changed_files); fi
      (( ${#files[@]} == 0 )) || "${p}_docs" "${files[@]}" || fail "${p}_docs"
    fi ;;
  *) fail "unknown kind $kind" ;;
esac
fn="check_${sp//-/_}"
if has "$fn"; then "$fn" || fail "$fn"; fi
pass
