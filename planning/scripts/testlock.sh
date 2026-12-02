#!/usr/bin/env bash
# Lock a sub-plan's tests so implementers cannot change them unnoticed. Only the orchestrator runs lock, allow, fingerprint.
#   testlock.sh lock        <plan> <SP-NN> <file|dir>...  record sha256 of files (dirs expand to tracked files); paths from code repo root
#   testlock.sh verify      <plan> <SP-NN|all>            fail if a locked file changed or is gone, or the lock file is missing
#   testlock.sh guard       <plan> <SP-NN> <red_sha>      fail unless red_sha is an ancestor of HEAD and every later commit
#                                                         touching a locked file is listed in <SP-NN>.arbiter
#   testlock.sh allow       <plan> <SP-NN> <sha>          record an arbiter commit as authorized
#   testlock.sh fingerprint <plan> <SP-NN>                one hash over the lock file, allow list, gate.sh and this script
# Run from the code repo root. Locks live in <plan>/tests/locks/.
set -euo pipefail

usage() { sed -n '2,9p' "$0"; exit 2; }
cmd=${1:-}; plan=${2:-}; sp=${3:-}
[[ -n $cmd && -n $plan && -n $sp ]] || usage
dir="$plan/tests/locks"; locks="$dir/$sp.sha256"; allow="$dir/$sp.arbiter"
need_locks() { [[ -s $locks ]] || { echo "testlock: lock file missing for $sp" >&2; exit 1; }; }

case $cmd in
  lock)
    shift 3
    (( $# > 0 )) || { echo "testlock: no files given" >&2; exit 2; }
    files=()
    for p in "$@"; do
      if [[ -d $p ]]; then mapfile -t -O "${#files[@]}" files < <(git ls-files -- "$p")
      elif [[ -f $p ]]; then files+=("$p")
      else echo "testlock: missing $p" >&2; exit 1; fi
    done
    (( ${#files[@]} > 0 )) || { echo "testlock: no tracked files under $*" >&2; exit 1; }
    mkdir -p "$dir"; touch "$locks"
    for f in "${files[@]}"; do
      awk -v f="$f" '$2 != f' "$locks" > "$locks.tmp"
      sha256sum "$f" >> "$locks.tmp"
      mv "$locks.tmp" "$locks"
    done
    sort -k2 -o "$locks" "$locks"
    echo "testlock: $sp has $(wc -l < "$locks") locked file(s)"
    ;;
  verify)
    if [[ $sp == all ]]; then
      shopt -s nullglob; set_files=("$dir"/*.sha256)
      (( ${#set_files[@]} > 0 )) || { echo "testlock: no lock files in $dir" >&2; exit 1; }
    else
      need_locks; set_files=("$locks")
    fi
    rc=0
    for l in "${set_files[@]}"; do
      if ! out=$(sha256sum --quiet -c "$l" 2>&1); then
        echo "testlock: LOCKED TEST CHANGED in $(basename "$l" .sha256). Only the arbiter edits locked tests." >&2
        echo "$out" >&2; rc=1
      fi
    done
    (( rc == 0 )) && echo "testlock: locked tests unchanged (${#set_files[@]} lock file(s))"
    exit $rc
    ;;
  guard)
    red=${4:-}; [[ -n $red ]] || usage
    need_locks
    git merge-base --is-ancestor "$red" HEAD || { echo "testlock: red_sha $red is not an ancestor of HEAD (rebased? relock)" >&2; exit 1; }
    mapfile -t paths < <(awk '{print $2}' "$locks")
    git ls-files --error-unmatch -- "${paths[@]}" > /dev/null || { echo "testlock: locked path not tracked in this repo" >&2; exit 1; }
    bad=0
    while read -r c; do
      [[ -z $c ]] && continue
      if ! { [[ -f $allow ]] && grep -qx "$c" "$allow"; }; then
        echo "testlock: commit $(git log -1 --format='%h %s' "$c") changes locked files and is not an authorized arbiter commit" >&2
        bad=1
      fi
    done < <(git log --format=%H "$red..HEAD" -- "${paths[@]}")
    (( bad == 0 )) && echo "testlock: no unauthorized changes since $red"
    exit $bad
    ;;
  allow)
    sha=$(git rev-parse --verify "${4:?sha required}^{commit}")
    mkdir -p "$dir"; echo "$sha" >> "$allow"; echo "testlock: authorized $sha for $sp"
    ;;
  fingerprint)
    need_locks
    cat "$locks" "$allow" "$plan/scripts/gate.sh" "$plan/scripts/testlock.sh" 2>/dev/null | sha256sum | cut -d' ' -f1
    ;;
  *) usage ;;
esac
