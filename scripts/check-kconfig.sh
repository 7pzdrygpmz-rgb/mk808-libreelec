#!/usr/bin/env bash
# Usage: check-kconfig.sh <final kernel .config> <fragment>
# Fails if a symbol the fragment sets did not survive olddefconfig.
set -euo pipefail

conf="$1"
frag="$2"
bad=0

while IFS= read -r line; do
  case "$line" in
    CONFIG_*=*)
      if ! grep -qxF -- "$line" "$conf"; then
        echo "kconfig: missing: $line (have: $(grep -E "^(# )?${line%%=*}[= ]" "$conf" || echo none))"
        bad=1
      fi
      ;;
    "# CONFIG_"*" is not set")
      sym="${line#\# }"
      sym="${sym%% *}"
      if grep -qE "^${sym}=[ym]" "$conf"; then
        echo "kconfig: should be off: $sym"
        bad=1
      fi
      ;;
  esac
done < "$frag"

[ "$bad" = 0 ] && echo "kconfig: all fragment symbols present"
exit "$bad"
