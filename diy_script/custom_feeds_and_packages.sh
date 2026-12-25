#!/bin/bash
#
# CLHouse x86_64 Custom Feeds & Packages (Minimal & Independent)
#

# Only include the 4 essential third-party feeds needed by CLHouse
export repos=(
  "src-git passwall_packages https://github.com/Openwrt-Passwall/openwrt-passwall-packages.git"
  "src-git passwall2 https://github.com/Openwrt-Passwall/openwrt-passwall2.git"
  "src-git OpenClash https://github.com/vernesong/OpenClash.git"
  "src-git ghfu https://github.com/smallprogram/openwrt-ghfu.git"
)

clone_custom_packages() {
    local path="package/custom_packages/"

    rm -rf "${path}"
    mkdir -p "${path}"

    # Themes & Dashboard
    git clone --depth=1 https://github.com/anothaDev/luci-theme-vantage.git "${path}luci-theme-vantage"
    git clone --depth=1 https://github.com/itsmaiGe/luci-theme-7dollar.git "${path}luci-theme-7dollar"
    git clone --depth=1 https://github.com/jerrykuku/luci-theme-argon.git "${path}luci-theme-argon"

    # Traffic monitor (bandix-plus uses prebuilt binary release, no Rust host build required)
    git clone --depth=1 https://github.com/timsaya/openwrt-bandix-plus.git "${path}openwrt-bandix-plus"
    git clone --depth=1 https://github.com/timsaya/luci-app-bandix-plus.git "${path}luci-app-bandix-plus"

    # Prevent third-party theme packages from forcibly hijacking luci.main.mediaurlbase on install/upgrade
    local target="luci.main.mediaurlbase="
    find "${path}" -type f \( -name "Makefile" -o -path "*/etc/uci-defaults/*" \) | while read -r file; do
        if grep -q "${target}" "${file}"; then
            echo "Neutralizing forced theme override in: ${file}"
            sed -i "/${target}/s/^\([[:blank:]]*\)\([^#[:blank:]]\)/\1# \2/" "${file}"
        fi
    done
}
