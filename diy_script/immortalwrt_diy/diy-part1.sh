#!/bin/bash
#
# CLHouse DIY Part 1 (Before feeds update)
#
set -euo pipefail

CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PARENT_DIR="$(dirname "$CURRENT_DIR")"
# shellcheck source=../custom_feeds_and_packages.sh
source "$PARENT_DIR/custom_feeds_and_packages.sh"

cp -a feeds.conf.default feeds.conf.default.bak
sed -i '/^#/d' feeds.conf.default
sed -i -e 's|git.openwrt.org/feed|github.com/openwrt|g' -e 's|git.openwrt.org/project|github.com/openwrt|g' feeds.conf.default

temp_file=$(mktemp)
for ((i=${#repos[@]}-1; i>=0; i--)); do
  repo="${repos[$i]}"
  feed_name=$(echo "$repo" | awk '{print $2}')
  if ! grep -q "src-git $feed_name " feeds.conf.default; then
    echo "$repo" > "$temp_file"
    cat feeds.conf.default >> "$temp_file"
    mv "$temp_file" feeds.conf.default
    echo "Added feed: $repo"
  else
    echo "Skipped feed (already exists): $repo"
  fi
done
[ -f "$temp_file" ] && rm -f "$temp_file"

echo "Updated feeds.conf.default:"
cat feeds.conf.default

clone_custom_packages
