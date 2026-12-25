#!/bin/bash
#
# CLHouse DIY Part 2 (After feeds update, before feeds install)
#
set -euo pipefail

# Refresh Go toolchain from upstream openwrt/packages so latest xray-core/sing-box/tailscale always build cleanly
inject_feed() {
    local repo_url="$1"
    local feed_dir="$2"
    shift 2
    local paths=("$@")

    echo "Refreshing ${paths[*]} from ${repo_url} -> ${feed_dir} ..."
    rm -rf temp_repo
    git clone --filter=blob:none --sparse --depth=1 "$repo_url" temp_repo >/dev/null 2>&1
    (cd temp_repo && git sparse-checkout set "${paths[@]}" >/dev/null 2>&1)

    local fallback_time
    fallback_time=$(git -C temp_repo log -1 --format=%cd --date=unix 2>/dev/null || date +%s)

    for p in "${paths[@]}"; do
        if [ -d "temp_repo/$p" ]; then
            local pkg_name feed_name symlink_path dest_path file_time
            pkg_name=$(basename "$p")
            dest_path="$feed_dir/$pkg_name"
            feed_name=$(echo "$feed_dir" | cut -d'/' -f2)
            symlink_path="package/feeds/$feed_name/$pkg_name"

            if [ -h "$symlink_path" ] || [ -d "$symlink_path" ]; then
                rm -rf "$symlink_path"
            fi
            rm -rf "$dest_path"
            cp -r "temp_repo/$p" "$dest_path"

            file_time=$(git -C temp_repo log -1 --format=%cd --date=unix -- "$p" 2>/dev/null || true)
            [ -z "$file_time" ] && file_time="$fallback_time"
            find "$dest_path" -exec touch -m -d @"$file_time" {} +
            echo "Updated package tree: $dest_path"
        fi
    done

    rm -rf temp_repo
}

inject_feed "https://github.com/openwrt/packages.git" "feeds/packages/lang" "lang/golang"

# --- CLHouse Fresh-Install Defaults (ignored when sysupgrade keeps existing config) ---
# Default LAN IP -> 192.168.8.1, Hostname -> CLHouse
sed -i 's/192\.168\.1\.1/192.168.8.1/g' package/base-files/files/bin/config_generate
sed -i "s/hostname='ImmortalWrt'/hostname='CLHouse'/g" package/base-files/files/bin/config_generate

# --- Static files injected into rootfs ---
mkdir -p files/etc/sysctl.d files/etc/uci-defaults

# Enable TCP BBR
cat << 'EOF' > files/etc/sysctl.d/99-bbr.conf
net.ipv4.tcp_congestion_control=bbr
EOF

# First-boot initialization (safe for both fresh flash and sysupgrade -k)
cat << 'EOF' > files/etc/uci-defaults/99-clhouse-defaults
#!/bin/sh

# 1. Keep OpenSSH on port 22 and move Dropbear to 2222 so they never collide
if uci -q get dropbear.@dropbear[0] >/dev/null 2>&1; then
    cur_port="$(uci -q get dropbear.@dropbear[0].Port)"
    if [ -z "$cur_port" ] || [ "$cur_port" = "22" ]; then
        /etc/init.d/dropbear stop 2>/dev/null || true
        uci set dropbear.@dropbear[0].Port='2222'
        uci commit dropbear
    fi
fi

SSHD_CONFIG="/etc/ssh/sshd_config"
if [ -f "$SSHD_CONFIG" ]; then
    sed -i 's/^#*PermitRootLogin.*/PermitRootLogin yes/' "$SSHD_CONFIG"
    sed -i 's/^#*Port.*/Port 22/' "$SSHD_CONFIG"
fi

if [ -x /etc/init.d/sshd ]; then
    /etc/init.d/sshd enable 2>/dev/null || true
    /etc/init.d/sshd restart 2>/dev/null || /etc/init.d/sshd start 2>/dev/null || true
fi

# 2. Default LuCI theme to Vantage only on fresh install (preserve existing user theme on upgrade)
cur_media="$(uci -q get luci.main.mediaurlbase)"
if [ -z "$cur_media" ] || [ "$cur_media" = "/luci-static/bootstrap" ]; then
    if [ -d /www/luci-static/vantage ]; then
        uci set luci.themes.Vantage='/luci-static/vantage'
        uci set luci.main.mediaurlbase='/luci-static/vantage'
        uci commit luci
    fi
fi

# 3. Default ghfu repo to chenwhao/CLhouse-x86-firmware only on fresh install
if uci -q get ghfu.main >/dev/null 2>&1; then
    cur_sel="$(uci -q get ghfu.main.selected_release)"
    if [ -z "$cur_sel" ]; then
        uci set ghfu.main.github_repo='chenwhao/CLhouse-x86-firmware'
        uci commit ghfu
    fi
fi

exit 0
EOF
chmod +x files/etc/uci-defaults/99-clhouse-defaults

echo "CLHouse DIY Part 2 complete."
