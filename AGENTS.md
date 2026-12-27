# AGENTS.md

`MmDawN/IPQ-CI-VIK`（`ipq-slim` 分支）协作规范。

## 维护范围

- **`op-1104`（`.github/workflows/QCA-ALL.yml`）**：`qualcommax/ipq60xx`（`aarch64_cortex-a53`），源 `LiBwrt/LibWrt`（`25.12-nss`，不要切到 ImmortalWrt）。目标已限定：仅构建 `IPQ60XX-WIFI-NO.txt`（仅 `link_nn6000-v2`）。
- `jdcloud_re-ss-01`（`192.168.114.2`）直接使用 VIKINGYFY 现成固件，不在本仓库维护；`IPQ60XX-WIFI-YES.txt` 跟随上游。
- 其他平台工作流、X86.txt、TEST.txt、Packages.sh 和 Handles.sh 跟随上游。构建时跳过 Packages.sh 和 Handles.sh。

## 硬性约束

- **安全**：严禁提交密码、Token、AccessKey、订阅链接或私钥；`rclone`、`known_hosts`、旧证书不写入 `sysupgrade.conf`。
- **路径**：`WRT-CORE.yml` 执行 `Settings.sh` 时工作目录为 `./wrt/`，引用本仓库文件必须用 `"$GITHUB_WORKSPACE/..."`。
- **`tailscale` / `openclash`**：均使用 feed 自带包；禁止用 `UPDATE_PACKAGE` 模糊删除 `tailscale`（会误删 `luci-app-tailscale-community`），替换任意 feed 包时需连同 `./package/feeds/packages/<name>` 软链一起删除。

## 文件规范

- **`Config/GENERAL.txt`**：停用可选包时优先整行注释，保留平台默认值及依赖选择。不要加行尾注释。
- **`Scripts/Settings.sh`**：无 `.sh` 后缀的 `uci-defaults` 需显式 `chmod +x`；改 UCI 前检查 section 存在，动态查找 `name='wan'` 的 firewall zone，`list` 选项用 `delete` + `add_list`。
- **三份 `uci-defaults` 同步**：`99-homelab-defaults` 与 `homelab-sec/ASU/op-pve/defaults.sh`、`homelab-sec/ASU/op-relay/defaults.sh` 为显式三份维护（仅顶部 `Device Profile` 块与 `TAG` 不同）；修改公共默认项时须同步核对三份。

## 验证

- 改脚本后跑 `bash -n Scripts/Settings.sh`。
- 正式编译前建议对 `QCA-ALL.yml` 传 `TEST=true` 校验两个设备的 `.config`。
