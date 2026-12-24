# immortalwrt-x86-64-generic（squashfs-combined-efi）精简构建

从 [smallprogram/OpenWrtAction](https://github.com/smallprogram/OpenWrtAction)（MIT）裁剪而来的单目标构建：只产出
`immortalwrt-x86-64-generic-squashfs-combined-efi.img.gz`，适用于 x86-64（J4125 等）刷机。

与原项目的差异：

| 项目 | 原项目 | 本仓库 |
|---|---|---|
| 目标 | 38 个（openwrt / immortalwrt / lede） | 1 个：immortalwrt x86/64 `DEVICE_generic` |
| 镜像产物 | squashfs + ext4 + BIOS/EFI + vdi/vmdk/vhdx/qcow2 + tar.gz，约 40 GB/次 | 只有 `squashfs-combined-efi.img.gz`（约 180 MB）+ `.manifest` |
| 软件包 | 762 个 | 原样保留（`config/seed.config` / `config/DEVICE_generic.config`） |
| 工作流 | 9 个，含 GHCR 缓存、自动重试、维护者私有仓库 dispatch | 1 个：`Build_x86.yml`，手动触发 |
| 外部硬编码 | 依赖 URL / 缓存镜像指向 `smallprogram`，需要 PAT 触发 `smallprogram/MyAction` | 无（仅引用社区上游仓库与 `smallprogram` 的两个开源 feed） |

## 目录

```
.github/workflows/Build_x86.yml      唯一的构建工作流（手动触发）
config/seed.config                   包清单（新增/删除包改这里）
config/DEVICE_generic.config         完整 .config；首次由 seed 生成后由人工放回，日常直接使用
diy_script/immortalwrt_diy/          diy-part1/2/3.sh：feeds、自定义包、默认 IP/SSH/BBR 修补
diy_script/custom_feeds_and_packages.sh   额外 feeds 与自定义主题/包克隆列表
diy_script/immortalwrt_dependence    编译依赖 apt 包列表
diy_script/custom_packages/banip/    banip 离线数据
library/                             偶发下载失败时注入 dl/ 的缓存包
scripts/make-defconfig.sh            本地从 seed 重新生成 DEVICE_generic.config
```

## 首次使用

1. 在 GitHub 建一个**公开**仓库，把本目录内容推到 `main`。
2. 仓库 Settings → Actions → General 确认允许 workflow 写入（默认 `GITHUB_TOKEN` 已够用：`contents: write`）。
3. Actions → `Build_x86` → Run workflow（`fresh` 不勾选）。
4. 约 3.5 小时后，Releases 出现 `x86-YYYY.MM.DD_HH.MM.SS`，下载 `immortalwrt-x86-64-generic-squashfs-combined-efi.img.gz` 即可刷机。

首次建议先跑一次 `fresh=true`：用 `config/seed.config` 走一遍 `make defconfig`，把当前分支下真实可用的包集合生成出来，
产物里的 `DEVICE_generic.generated.config`（在 Actions 的 artifact `immortalwrt-x86-64-generic-direct` 中）就是这一版的准确 `.config`。

## 日常维护

- **上游源码更新**：不用做任何事。每次手动触发都会重新克隆 `immortalwrt` 的 `openwrt-25.12` 分支（含 feeds）。
- **大版本升级**：改 `Build_x86.yml` 里的 `SOURCE_BRANCH`（如 `openwrt-25.12` → `openwrt-26.x`），
  先以 `fresh=true` 跑一次，把 artifact 中的 `DEVICE_generic.generated.config` 覆盖到 `config/DEVICE_generic.config` 提交。
- **增删软件包**：编辑 `config/seed.config` → 触发 `Build_x86` 且 `fresh=true`。
- **本地重新生成 .config**（不跑完整编译，只需先完成 feeds）：
  ```bash
  git clone -b openwrt-25.12 --single-branch https://github.com/immortalwrt/immortalwrt.git ~/immortalwrt
  cd ~/immortalwrt
  bash <本仓库>/diy_script/immortalwrt_diy/diy-part1.sh && ./scripts/feeds update -a
  bash <本仓库>/diy_script/immortalwrt_diy/diy-part2.sh && ./scripts/feeds update -i && ./scripts/feeds install -a
  bash <本仓库>/diy_script/immortalwrt_diy/diy-part3.sh
  bash <本仓库>/scripts/make-defconfig.sh
  ```

## 构建失败怎么排查

按步骤顺序看 Actions 日志：

| 失败步骤 | 常见原因 | 处理 |
|---|---|---|
| DIY Part 1/2 | 某个 `git clone` 的上游仓库改名/删分支、`custom_feeds_and_packages.sh` 里新增/移除 | 改 `custom_feeds_and_packages.sh` 的仓库地址或分支 |
| Install Feeds | 自定义包目录结构变化，feed 名与目录不一致 | 看日志中 `./scripts/feeds install` 报错的具体包名 |
| Apply Default Config | OpenWrt 分支里包名变更，`make defconfig` 输出里少了包或多了新包 | 对比 `git diff config/DEVICE_generic.config` 合理即可 |
| Compile | 绝大多数是上游包与当前源码不兼容（GCC、musl、Rust/Go 版本）；或 DIY 脚本里的 `sed` 补丁不再匹配 | 工作流的 Compile 已带 `V=s`，在日志里搜索最后一个 `ERROR:` 找到出错的包；临时在 `config/seed.config` 注释掉该包后以 `fresh=true` 重新触发 |

## 注意事项

- **构建时长约 3.5 小时**：762 个包、五套代理栈（passwall/passwall2/ssr-plus/openclash/homeproxy）、14 个主题、
  193 个 kmod 全量编译。GitHub 公开仓库不限时长；不要加定时触发，否则会排队。
- **Actions artifact 14 天过期**，且只保留最近 5 个（见 `Cleanup Old Artifacts`）；Releases 不自动删除，约 180 MB/次，请按需手动清理旧 Release。
- **`luci-app-ghfu` 升级源**：固件里的「GitHub Firmware Upgrade」默认指向 `smallprogram/OpenWrtAction` 的 Releases，
  刷了本仓库的固件后需要在 LuCI 里把仓库改为 `<你的用户名>/<仓库名>` 才会看到自己的发布。
- **开源许可**：`luci-app-ghfu`、`luci-app-accesspolicycontroller`、`luci-theme-vantage*` 等为 GPL-3.0，自用分发无影响；
  如再分发修改版需附源码。其余为本仓库 MIT。
- **上游开源 feed 依赖维护者的仓库**：`smallprogram/openwrt-ghfu`、`smallprogram/openwrt-access-policy-controller`
  （仅在维护者停更且仓库被删时才需要从 `custom_feeds_and_packages.sh` 移除；其余全是社区仓库）。
