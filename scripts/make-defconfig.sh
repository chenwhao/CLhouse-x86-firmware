#!/bin/bash
#
# Local helper: verify config/seed.config against an initialized ImmortalWrt source tree.
# Run from the immortalwrt source root after feeds update/install:
#   bash /path/to/CLhouse-x86-firmware/scripts/make-defconfig.sh
#
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SEED="${REPO_DIR}/config/seed.config"

if [ ! -d feeds ]; then
  echo "Run this from the immortalwrt source root after 'scripts/feeds update -a && ./scripts/feeds install -a'." >&2
  exit 1
fi

cp "$SEED" .config
make defconfig

grep -q '^CONFIG_TARGET_ROOTFS_SQUASHFS=y$' .config
grep -q '^CONFIG_GRUB_EFI_IMAGES=y$' .config
grep -q '^CONFIG_TARGET_IMAGES_GZIP=y$' .config
grep -q '^CONFIG_TARGET_KERNEL_PARTSIZE=32$' .config
grep -q '^CONFIG_TARGET_ROOTFS_PARTSIZE=4020$' .config

echo "Verified .config successfully. Enabled packages: $(grep -c '^CONFIG_PACKAGE_.*=y$' .config)"
