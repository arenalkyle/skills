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
    assert len(skills) == 4, 'expected four skill folders'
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

state_ignored() {
  local f
  for f in STATUS.md RUN.md HANDOFF.md; do
    [[ -z $(git ls-files "$f") ]] && git check-ignore -q "$f" || return 1
  done
}

scripts_lf() {
  local eol
  eol=$(git ls-files --eol) || return 1
  ! grep -E '(^|[[:space:]])[iw]/(crlf|mixed)' <<<"$eol"
}

skill_files=(grill-the-plan/SKILL.md planning/SKILL.md dictator/SKILL.md wind-down/SKILL.md)

no_model_key() {
  local f
  for f in "${skill_files[@]}"; do
    awk 'NR==1 && $0!="---"{exit} NR>1 && $0=="---"{exit} /^model[[:space:]]*:/{exit 1}' "$f" || return 1
  done
}

models_line() {
  local f
  for f in "${skill_files[@]}"; do
    awk 'seen && NF {found = /^\*\*Models:\*\*/; exit} /^# /{seen=1} END{exit !found}' "$f" || return 1
  done
}

# text_scan <commits|names> <path>...: prints each offending line of the files under the paths.
text_scan() {
  python3 - "$@" <<'PY'
import glob, json, os, re, sys

test, paths = sys.argv[1], sys.argv[2:]
files = []
for p in paths:
    found = [os.path.join(d, f) for d, _, fs in os.walk(p) for f in fs] if os.path.isdir(p) else [p]
    if not found or not os.path.exists(p):
        sys.exit(f'  nothing to read: {p}')
    files += sorted(found)

if test == 'commits':
    bad = re.compile(r'never[ ]committed|git[-]ignored|deleted[ ]on[ ]approval|containing[ ].QA[.]md.')
    def problems(line):
        return bad.findall(line)
else:
    plugin = json.load(open('.claude-plugin/plugin.json', encoding='utf-8'))['name']
    agents = [os.path.basename(a)[:-3] for a in glob.glob('agents/*.md')]
    prefixed = re.compile(re.escape(plugin) + r':([A-Za-z0-9_-]+)')
    alone = re.compile('`(' + '|'.join(map(re.escape, agents)) + ')`')
    command = re.compile(r'''(?:^|[\s`'"(\[{])(/(?:grill-the-plan|planning|dictator|wind-down))(?![\w/-])''')
    def problems(line):
        unknown = [f'{plugin}:{x}' for x in prefixed.findall(line)
                   if not (os.path.isfile(f'{x}/SKILL.md') or x in agents)]
        return unknown + alone.findall(line) + command.findall(line)

count = 0
for f in files:
    with open(f, encoding='utf-8') as text:
        for n, line in enumerate(text, 1):
            for hit in problems(line):
                print(f'  {f}:{n}: {hit}')
                count += 1
sys.exit(count != 0)
PY
}

# check_text <name> <path>...: both text checks over the paths, folders recursively.
check_text() {
  local name=$1
  shift
  if text_scan commits "$@"; then ok "no commit claims: $name"; else bad "no commit claims: $name"; fi
  if text_scan names "$@"; then ok "names resolve: $name"; else bad "names resolve: $name"; fi
}

check "manifest" manifest
check "chief skills are gone" chief_gone
check "plan folders are ignored" plans_ignored
check "state files are ignored" state_ignored
check "scripts have LF" scripts_lf
check "no model in frontmatter" no_model_key
check "models line" models_line
check_text "skill text" planning/reference grill-the-plan planning dictator wind-down README.md

if [[ $fails != 0 ]]; then echo "$fails failed"; exit 1; fi
echo "all passed"
