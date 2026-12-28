#!/usr/bin/env bash
# Manifest and repo checks for the plugin. Run: tests/plugin.sh
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
fails=0
ok()   { echo "ok $1"; }
bad()  { echo "FAIL $1"; fails=$((fails+1)); }
check() { if "$2"; then ok "$1"; else bad "$1"; fi; }
if ! python3 -c '' >/dev/null 2>&1; then
  python3() { python "$@"; }
  export -f python3
fi

manifest() {
  python3 - <<'PY'
import json, os, sys

def versioned(node):
    if isinstance(node, dict):
        return 'version' in node or any(versioned(v) for v in node.values())
    return isinstance(node, list) and any(versioned(v) for v in node)

try:
    plugin, market = (json.load(open(f'.claude-plugin/{n}.json', encoding='utf-8'))
                      for n in ('plugin', 'marketplace'))
    assert not versioned(plugin) and not versioned(market), 'a version key is set'
    assert plugin['name'] in [p['name'] for p in market['plugins']], 'plugin names differ'
    skills = plugin['skills']
    assert len(skills) == 3, 'expected three skill folders'
    for folder in skills:
        assert os.path.isfile(os.path.join(folder, 'SKILL.md')), f'no SKILL.md in {folder}'
except (OSError, ValueError, KeyError, AssertionError) as e:
    sys.exit(f'  {e!r}')
PY
}

chief_gone() {
  local s
  for s in alone together; do [[ ! -e "chief-$s" ]] || return 1; done
  git grep -nE 'chief[-](alone|together)'
  [[ $? == 1 ]]
}

plans_ignored() {
  local tracked rule
  tracked=$(git ls-files docs/plans) || return 1
  rule=$(git check-ignore -v docs/plans/x) || return 1
  [[ -z $tracked && $rule == .gitignore:* ]]
}

scripts_lf() {
  local eol
  eol=$(git ls-files --eol) || return 1
  ! grep -E '(^|[[:space:]])[iw]/(crlf|mixed)' <<<"$eol"
}

check "manifest" manifest
check "chief skills are gone" chief_gone
check "plan folders are ignored" plans_ignored
check "scripts have LF" scripts_lf

if [[ $fails != 0 ]]; then echo "$fails failed"; exit 1; fi
echo "all passed"
