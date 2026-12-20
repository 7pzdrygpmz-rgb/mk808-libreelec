#!/usr/bin/env bash
# Usage: add-device.sh <LibreELEC.tv checkout>
# Adds the RK3066 device to the Rockchip project of a LibreELEC tree.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
le="$(cd "$1" && pwd)"
dev="$le/projects/Rockchip/devices/RK3066"

mkdir -p "$dev/linux/default" "$dev/patches/linux"
cp "$here/device/RK3066/options" "$dev/options"
cp "$here/device/RK3066/patches/linux/"*.patch "$dev/patches/linux/"
cp "$le/projects/Rockchip/devices/RK3288/linux/default/linux.arm.conf" \
   "$dev/linux/default/linux.arm.conf"
"$here/scripts/apply-kconfig.sh" "$dev/linux/default/linux.arm.conf" \
   "$here/device/RK3066/kernel.fragment"

echo "added device RK3066 to $le"
