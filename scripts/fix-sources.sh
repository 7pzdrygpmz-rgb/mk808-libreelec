#!/usr/bin/env bash
# Usage: fix-sources.sh <LibreELEC.tv checkout> [sources dir]
# Points packages whose upstream download is unreliable to an equivalent
# tarball (same file, same SHA256) and drops bad cached downloads.
set -euo pipefail

le="$(cd "$1" && pwd)"
sources="${2:-}"

# zlib.net/fossils answers automated clients with an HTML page.
# The GitHub release asset is the same tarball (SHA256 checked by LibreELEC).
sed -i 's|^PKG_URL="https://zlib.net/fossils/${PKG_NAME}-${PKG_VERSION}.tar.gz"|PKG_URL="https://github.com/madler/zlib/releases/download/v${PKG_VERSION}/${PKG_NAME}-${PKG_VERSION}.tar.gz"|' \
  "$le/packages/compress/zlib/package.mk"
grep -q 'github.com/madler/zlib' "$le/packages/compress/zlib/package.mk"

# Tarballs mirrored, unchanged, in the "sources" release of this repo.
here="$(cd "$(dirname "$0")/.." && pwd)"
mirror="https://github.com/${GITHUB_REPOSITORY:-7pzdrygpmz-rgb/mk808-libreelec}/releases/download/sources"
grep -vE '^\s*(#|$)' "$here/sources-mirror.list" | while read -r pkgmk file; do
  sed -i "s|^PKG_URL=.*|PKG_URL=\"$mirror/$file\"|" "$le/$pkgmk"
  grep -qF "$mirror/$file" "$le/$pkgmk" || { echo "fix-sources: could not redirect $pkgmk"; exit 1; }
  echo "fix-sources: $pkgmk -> $mirror/$file"
  pkg="$(basename "$(dirname "$pkgmk")")"
  if [ -n "$sources" ] && [ -d "$sources/$pkg" ] && [ ! -f "$sources/$pkg/$file" ]; then
    rm -rf "$sources/$pkg"
  fi
done

# A failed run may have cached the HTML page instead of the tarball.
if [ -n "$sources" ] && [ -d "$sources/zlib" ]; then
  rm -rf "$sources/zlib"
fi

echo "fix-sources: done"
