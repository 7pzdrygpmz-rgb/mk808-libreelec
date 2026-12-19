#!/usr/bin/env bash
# Usage: pack.sh <LibreELEC.tv checkout after "make release"> <output dir>
#
# Produces:
#   boot-nand.img                   Android boot image for the NAND "boot"
#                                   partition (zImage + appended DTB)
#   LibreELEC-MK808-sdcard.img.xz   microSD image: LIBREELEC (FAT32, SYSTEM)
#                                   + STORAGE (ext4, grows on first boot)
#   rk3066a-mk808-kodi.dtb, kernel.config, SHA256SUMS
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
le="$(cd "$1" && pwd)"
out="$(mkdir -p "$2" && cd "$2" && pwd)"
w="$(mktemp -d)"
trap 'rm -rf "$w"' EXIT

build="$(ls -d "$le"/build.*-RK3066.arm-* | head -1)"
ksrc="$(ls -d "$build"/build/linux-[0-9]* | head -1)"
tarball="$(find "$le/target" -maxdepth 1 -name '*RK3066*.tar' | head -1)"
[ -n "$tarball" ] || { echo "pack: no release tarball in $le/target"; exit 1; }
echo "pack: kernel tree $ksrc"
echo "pack: release $tarball"

tar -xf "$tarball" -C "$w"
rel="$(ls -d "$w"/*/ | head -1)"
kernel="$rel/target/KERNEL"
system="$rel/target/SYSTEM"

# --- device tree --------------------------------------------------------------
cpp -nostdinc -undef -D__DTS__ -x assembler-with-cpp \
    -I "$ksrc/include" \
    -I "$ksrc/arch/arm/boot/dts/rockchip" \
    -I "$ksrc/scripts/dtc/include-prefixes" \
    "$here/dts/rk3066a-mk808-kodi.dts" -o "$w/mk808.dts"
dtc -q -I dts -O dtb -o "$out/rk3066a-mk808-kodi.dtb" "$w/mk808.dts"
fdtget "$out/rk3066a-mk808-kodi.dtb" /gpu@10090000 status | grep -qx okay
fdtget "$out/rk3066a-mk808-kodi.dtb" /nand-controller@10500000 status | grep -qx disabled
echo "pack: DTB ok (GPU on, NAND controller off)"

# --- NAND boot image ----------------------------------------------------------
# Layout copied from the stock recovery.img header:
# kernel 0x60408000, ramdisk 0x62000000, second 0x60f00000, tags 0x60088000,
# page size 16 KiB.
cat "$kernel" "$out/rk3066a-mk808-kodi.dtb" > "$w/zImage-dtb"

mkdir -p "$w/rd/.mk808"
( cd "$w/rd" && find . | cpio -o -H newc --quiet ) | gzip -9 > "$w/ramdisk.gz"

mkbootimg \
  --kernel "$w/zImage-dtb" \
  --ramdisk "$w/ramdisk.gz" \
  --base 0x60000000 \
  --kernel_offset 0x00408000 \
  --ramdisk_offset 0x02000000 \
  --second_offset 0x00f00000 \
  --tags_offset 0x00088000 \
  --pagesize 16384 \
  --header_version 0 \
  --cmdline "" \
  -o "$out/boot-nand.img"

python3 - "$out/boot-nand.img" <<'EOF'
import struct, sys
h = open(sys.argv[1], 'rb').read(48)
magic = h[:8]
ksz, kaddr, rsz, raddr, ssz, saddr, taddr, page = struct.unpack('<8I', h[8:40])
assert magic == b'ANDROID!', magic
assert (kaddr, raddr, saddr, taddr, page) == (0x60408000, 0x62000000, 0x60f00000, 0x60088000, 16384), \
    [hex(x) for x in (kaddr, raddr, saddr, taddr, page)]
print(f"pack: boot-nand.img kernel {ksz} bytes at {kaddr:#x}, page {page}")
EOF

limit=$((0x8000 * 512))   # NAND boot partition: 0x8000 sectors = 16 MiB
size=$(stat -c %s "$out/boot-nand.img")
echo "pack: boot-nand.img $size bytes (partition $limit)"
[ "$size" -le "$limit" ] || { echo "pack: boot image does not fit the NAND boot partition"; exit 1; }

# --- microSD image ------------------------------------------------------------
p1_start=16; p1=512; p2=256   # MiB
img="$out/LibreELEC-MK808-sdcard.img"
truncate -s $((p1_start + p1 + p2 + 1))M "$img"
parted -s "$img" \
  mklabel msdos \
  mkpart primary fat32 ${p1_start}MiB $((p1_start + p1))MiB \
  mkpart primary ext4 $((p1_start + p1))MiB $((p1_start + p1 + p2))MiB \
  set 1 boot on

truncate -s ${p1}M "$w/p1.fat"
mkfs.vfat -F 32 -n LIBREELEC "$w/p1.fat" >/dev/null
mcopy -i "$w/p1.fat" "$kernel" ::/KERNEL
mcopy -i "$w/p1.fat" "$system" ::/SYSTEM
for f in KERNEL.md5 SYSTEM.md5; do
  [ -f "$rel/target/$f" ] && mcopy -i "$w/p1.fat" "$rel/target/$f" ::/$f
done
mcopy -i "$w/p1.fat" "$out/boot-nand.img" ::/boot-nand.img
mcopy -i "$w/p1.fat" "$out/rk3066a-mk808-kodi.dtb" ::/rk3066a-mk808-kodi.dtb
fsck.fat -n "$w/p1.fat" >/dev/null
dd if="$w/p1.fat" of="$img" bs=1M seek=$p1_start conv=notrunc status=none

mkdir -p "$w/p2"
touch "$w/p2/.please_resize_me"
truncate -s ${p2}M "$w/p2.ext4"
mkfs.ext4 -q -F -L STORAGE -O ^orphan_file -m 0 -d "$w/p2" "$w/p2.ext4"
e2fsck -n "$w/p2.ext4" >/dev/null
dd if="$w/p2.ext4" of="$img" bs=1M seek=$((p1_start + p1)) conv=notrunc status=none

xz -T0 -6 -f "$img"

cp "$ksrc/.config" "$out/kernel.config"
( cd "$out" && sha256sum boot-nand.img rk3066a-mk808-kodi.dtb LibreELEC-MK808-sdcard.img.xz kernel.config > SHA256SUMS )
ls -l "$out"
