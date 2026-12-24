#!/bin/bash
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# Description: Force regeneration of config/DEVICE_generic.config from config/seed.config
#              after the feeds have been installed (same as running Build_x86 with fresh=true).
#
# Run from the immortalwrt source root (e.g. ~/immortalwrt), with $GITHUB_WORKSPACE unset:
#   bash /path/to/x86-firmware/scripts/make-defconfig.sh
#
# The script only reads/writes the files in this repository; it does not build anything.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${REPO_DIR}/config/DEVICE_generic.config"
SEED="${REPO_DIR}/config/seed.config"

if [ ! -f .config ] && [ ! -d feeds ]; then
  echo "Run this from the immortalwrt source root after 'scripts/feeds update -a' and 'scripts/feeds install -a'." >&2
  exit 1
fi

echo "== 1. feeds.conf.default and feeds =="
grep -E '^src-git' feeds.conf.default

echo "== 2. seed -> .config, make defconfig =="
cp "$SEED" .config
make defconfig
# sanity: the trimmed image selection must survive defconfig
grep -q '^CONFIG_TARGET_ROOTFS_SQUASHFS=y$' .config
grep -q '^CONFIG_GRUB_EFI_IMAGES=y$' .config
grep -q '^CONFIG_TARGET_IMAGES_GZIP=y$' .config
if grep -q '^CONFIG_GRUB_IMAGES=y$' .config || grep -q '^CONFIG_TARGET_ROOTFS_EXT4FS=y$' .config; then
  echo "Image selection drifted: BIOS/EXT4 images were re-enabled. Check config/seed.config." >&2
  exit 1
fi

echo "== 3. write back config/DEVICE_generic.config =="
cp .config "$TARGET"
echo "enabled packages: $(grep -c '^CONFIG_PACKAGE_.*=y$' "$TARGET")"
echo "done. review with: git -C '$REPO_DIR' diff --stat"
