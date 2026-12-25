# AGENTS.md

`MmDawN/IPQ-CI-VIK`（默认分支：`zq_custom`）协作规范。

## 编译线（共用 `Scripts/Packages.sh`、`Scripts/Settings.sh`、`Config/GENERAL.txt`）

- **`op-1104`（`.github/workflows/QCA-ALL.yml`）**：`qualcommax/ipq60xx`（`aarch64_cortex-a53`），源 `LiBwrt/LibWrt`（`25.12-nss`，不要切到 ImmortalWrt）。目标已限定：`IPQ60XX-WIFI-NO.txt` 仅 `link_nn6000-v2`，`IPQ60XX-WIFI-YES.txt` 仅 `jdcloud_re-ss-01`。
- **`op-pve`（`.github/workflows/OWRT-ALL.yml`）**：`x86_64`（`Config/X86.txt`），源 `immortalwrt/immortalwrt`（`openwrt-25.12`）。

## 硬性约束

- **安全**：严禁提交密码、Token、AccessKey、订阅链接或私钥；`rclone`、`known_hosts`、旧证书不写入 `sysupgrade.conf`。
- **路径**：`WRT-CORE.yml` 执行 `Packages.sh` / `Settings.sh` 时工作目录为 `./wrt/`，引用本仓库文件必须用 `"$GITHUB_WORKSPACE/..."`。
- **`tailscale` / `openclash`**：均使用 feed 自带包；禁止用 `UPDATE_PACKAGE` 模糊删除 `tailscale`（会误删 `luci-app-tailscale-community`），替换任意 feed 包时需连同 `./package/feeds/packages/<name>` 软链一起删除。

## 文件规范

- **`Config/GENERAL.txt`**：纯 `CONFIG_PACKAGE_xxx=y`，不加行尾注释。
- **`Scripts/Settings.sh`**：无 `.sh` 后缀的 `uci-defaults` 需显式 `chmod +x`；改 UCI 前检查 section 存在，动态查找 `name='wan'` 的 firewall zone，`list` 选项用 `delete` + `add_list`。
- **`Scripts/subconverter-extended/Makefile`**：包装官方预编译 `.ipk`，同时维护 `aarch64_cortex-a53` 与 `x86_64`，保持空 `Build/Configure`/`Build/Compile` 并禁用 `RSTRIP`/`STRIP`。

## 验证

- 改脚本后跑 `bash -n Scripts/Packages.sh Scripts/Settings.sh`。
- 正式编译前建议分别对 `QCA-ALL.yml`、`OWRT-ALL.yml` 传 `TEST=true` 校验 `.config`。
