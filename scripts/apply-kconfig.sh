#!/usr/bin/env bash
# Usage: apply-kconfig.sh <kernel .config> <fragment>
# Replaces every symbol named in the fragment with the fragment's line.
set -euo pipefail

conf="$1"
frag="$2"

while IFS= read -r line; do
  case "$line" in
    CONFIG_*=*)
      sym="${line%%=*}"
      ;;
    "# CONFIG_"*" is not set")
      sym="${line#\# }"
      sym="${sym%% *}"
      ;;
    *)
      continue
      ;;
  esac
  grep -vE "^${sym}=|^# ${sym} is not set$" "$conf" > "$conf.tmp" || true
  printf '%s\n' "$line" >> "$conf.tmp"
  mv "$conf.tmp" "$conf"
done < "$frag"
