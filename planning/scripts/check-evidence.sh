#!/usr/bin/env bash
# Check that every evidence quote in a Markdown file really appears at its cited lines.
#   check-evidence.sh <file.md> <root>
# An evidence entry is a line containing `path:Lstart-end` (or `path:Ln`) in backticks, followed by
# quote lines starting with "> ". Paths are relative to <root>, or absolute. Whitespace is normalized
# and leading "> " is stripped; the quote must appear within the cited lines. Exit 1 on any mismatch.
set -euo pipefail
[[ $# -eq 2 ]] || { sed -n '2,6p' "$0"; exit 2; }
python3 - "$1" "$2" <<'EOF'
import re, sys, os
md, root = sys.argv[1], sys.argv[2]
cite = re.compile(r'`([^`\s]+?):L(\d+)(?:-(\d+))?`')
lines = open(md, encoding='utf-8').read().splitlines()
norm = lambda s: ' '.join(s.split())
bad = checked = 0
i = 0
while i < len(lines):
    m = cite.search(lines[i])
    if not m:
        i += 1; continue
    path, a = m.group(1), int(m.group(2)); b = int(m.group(3) or a)
    j = i + 1; quote = []
    while j < len(lines) and lines[j].startswith('>'):
        quote.append(lines[j][1:].lstrip() if lines[j] != '>' else ''); j += 1
    i = j
    if not quote:
        print(f"MISSING QUOTE  {md}:{i}  {path}:L{a}-{b}"); bad += 1; continue
    full = path if os.path.isabs(path) else os.path.join(root, path)
    try:
        src = open(full, encoding='utf-8', errors='replace').read().splitlines()
    except OSError:
        print(f"NO SUCH FILE   {path}"); bad += 1; continue
    if a < 1 or b < a or b > len(src):
        print(f"BAD RANGE      {path}:L{a}-{b} (file has {len(src)} lines)"); bad += 1; continue
    checked += 1
    if norm(' '.join(quote)) not in norm(' '.join(src[a-1:b])):
        print(f"QUOTE NOT FOUND {path}:L{a}-{b}"); bad += 1
print(f"check-evidence: {checked} quote(s) checked, {bad} problem(s)")
sys.exit(1 if bad else 0)
EOF
