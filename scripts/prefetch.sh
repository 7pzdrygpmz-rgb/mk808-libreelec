#!/usr/bin/env bash
# Usage: PROJECT=.. DEVICE=.. ARCH=.. prefetch.sh <LibreELEC.tv checkout>
# Downloads the sources of every package the image needs, before compiling,
# and lists every package whose download fails (exit 1 if any).
set -uo pipefail

cd "$1"
tmp="$(mktemp -d)"

scripts/pkgjson | scripts/genbuildplan.py --with-json "$tmp/plan.json" --build image > "$tmp/plan" \
  || { echo "prefetch: could not compute the build plan"; exit 1; }

python3 - "$tmp/plan.json" > "$tmp/pkgs" <<'EOF'
import json, sys
names = set()
for step in json.load(open(sys.argv[1])):
    names.add(step["name"].split(":")[0])
    for unpack in step.get("unpacks") or []:
        names.add(unpack.split(":")[0])
print("\n".join(sorted(names)))
EOF
echo "prefetch: $(wc -l < "$tmp/pkgs") packages in the build plan"

fetch() {
  local pkg="$1" log
  log="$(mktemp)"
  if scripts/get "$pkg" > "$log" 2>&1; then
    rm -f "$log"
  else
    echo "$pkg" >> "$FAILED"
    { echo "prefetch: FAILED $pkg"; grep -E 'Cannot get|Incorrect checksum|ERROR|failed' "$log" | tail -4; } >&2
    rm -f "$log"
  fi
}
export -f fetch
export FAILED="$tmp/failed"
: > "$FAILED"

xargs -a "$tmp/pkgs" -P 4 -I{} bash -c 'fetch "$@"' _ {}

if [ -s "$FAILED" ]; then
  echo "prefetch: $(wc -l < "$FAILED") package(s) could not be downloaded:"
  sort "$FAILED"
  exit 1
fi
echo "prefetch: all sources present"
