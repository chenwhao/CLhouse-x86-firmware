# CLhouse-x86-firmware

CLHouse x86_64 软路由专属的 **ImmortalWrt 25.12** 自维护云编译与灾备仓库，彻底解耦第三方全量打包项目，直连官方上游源码 `immortalwrt/immortalwrt`（`openwrt-25.12`）与核心插件原作者仓库。

## 适用硬件与环境

| 项目 | 规格 |
| :--- | :--- |
| **硬件平台** | Intel Celeron J4125 / 8 GB RAM / 256 GB SATA SSD / 4 × Intel I226-V 2.5GbE (`igc`) |
| **引导与分区** | UEFI + GPT，`/boot` 32 MB (`vfat`) + `rootfs` 4020 MB (`squashfs` + `f2fs` overlay) |
| **固件底包** | ImmortalWrt `openwrt-25.12`（`apk` 包管理器） |
| **构建产物** | `immortalwrt-x86-64-generic-squashfs-combined-efi.img.gz` + `.manifest` + `sha256sums.txt` |

## 仓库架构

```text
.github/workflows/
  Build_x86.yml                  核心自编译流水线（手动触发 + 每月定时验证 + 35项必选包门禁）
  Sync_Upstream_Backup.yml       上游冷备份工作流（零编译归档 smallprogram/OpenWrtAction 最新镜像）
config/
  seed.config                    CLHouse 精简配置种子（~190行，每次自动 make defconfig 适配上游）
diy_script/
  custom_feeds_and_packages.sh   精简第三方源（passwall2 / OpenClash / ghfu / vantage / 7dollar / argon / bandix-plus）
  immortalwrt_diy/diy-part1~3.sh feeds 注入、Go 工具链同步、CLHouse 首次启动默认配置（OpenSSH:22 / BBR）
  immortalwrt_dependence         Ubuntu 编译环境依赖列表
scripts/
  make-defconfig.sh              本地验证 seed.config 辅助脚本
```

## 内置核心软件与保留特性

- **网络与驱动**：`kmod-igc`（主力 I226-V）及常见救援网卡驱动（`igb` / `e1000e` / `r8125` / `r8168` / `rtl8152`）、`firewall4` + 软件 Flow Offloading + FullCone NAT、`dnsmasq-full`、TCP BBR。
- **代理与组网**：`luci-app-passwall2`（`xray-core` + `sing-box` + `hysteria` + `chinadns-ng`）、`luci-app-openclash`（备用）、`tailscale` + `luci-app-tailscale-community`。
- **界面与在线升级**：`luci-theme-vantage` + `luci-app-vantage*`、`luci-theme-7dollar`、`luci-theme-argon`、`luci-theme-bootstrap`、`luci-app-ghfu`。
- **监控与运维**：`openssh-server`（22 端口，Dropbear 自动退避至 2222 端口）、`luci-app-statistics`（`collectd`）、`bandix-plus`、`ksmbd`、`ddns-go`、`ttyd`、`diskman`、`commands`、`wol`，以及 Hermes / `wb2api` 依赖的 `flock`、`iputils-arping`、`curl`、`bash`、`ethtool`、`conntrack`。
- **安全门禁**：发布前自动核验 `.manifest` 必须包含全部 35 项核心包并校验 `gzip -t`，任何一项缺失即阻断发布。

## 日常使用与切换

### 1. 触发编译与上游冷备份
- **自编译固件**：进入 GitHub **Actions → `Build_x86` → Run workflow**（同时已配置每月自动编译一次做链路健康度验证）。
- **上游冷备份**：进入 **Actions → `Sync_Upstream_Backup` → Run workflow**（每月 15 日自动归档，标记为 `Pre-release`，不影响 `releases/latest` 指向你的自编译版本）。

### 2. 在路由器上无缝切换/升级
- **通过 LuCI `ghfu` 一键升级**：打开 LuCI → 系统 → GitHub Firmware Upgrade，将仓库地址改为 `chenwhao/CLhouse-x86-firmware` 即可直接拉取本仓库 `x86-*` Release 并保留配置升级。
- **首次切换建议**：
  1. 升级前先在路由器执行一次配置备份（LuCI 备份或 `sysupgrade -b /tmp/backup.tar.gz`）。
  2. 核对 Release 中附带的 `.manifest` 与 `sha256sums.txt`。
  3. 确认保留配置（`keep_config=1`），升级后 OpenSSH 密钥、Tailscale 状态、PassWall2、`wb2api` 及 Hermes 脚本均由 `/etc/sysupgrade.conf` 自动保留。

### 3. 大版本升级或插件调整
- **增删插件**：直接修改 `config/seed.config` 提交并重新触发 `Build_x86` 即可，无需维护数十万字节的静态 `.config`。
- **大版本升级**：触发 `Build_x86` 时在 `source_branch` 输入新分支名（如未来升级 `openwrt-26.x`），验证通过后更新 workflow 默认值。
