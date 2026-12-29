#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

#移除luci-app-attendedsysupgrade
find ./feeds/luci/collections/ -type f -name "Makefile" -exec sed -i "/attendedsysupgrade/d" {} +
#修改默认主题
find ./feeds/luci/collections/ -type f -name "Makefile" -exec sed -i "s/luci-theme-bootstrap/luci-theme-$WRT_THEME/g" {} +
#修改immortalwrt.lan关联IP
find ./feeds/luci/modules/luci-mod-system/ -type f -name "flash.js" -exec sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" {} +
#添加编译日期标识
find ./feeds/luci/modules/luci-mod-status/ -type f -name "10_system.js" -exec sed -i "s/(\(luciversion || ''\))/(\1) + (' \/ $WRT_MARK-$WRT_DATE')/g" {} +

#修改默认WIFI账号密码
WIFI_UC="./package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc"
ROUTER_TOOL="./package/emortal/luci-app-router-tool/root/etc/config/router-tool"
for file in "$ROUTER_TOOL" "$WIFI_UC"; do
	[ -f "$file" ] && sed -i "s/ssid '.*'/ssid '$WRT_SSID'/g; s/key '.*'/key '$WRT_WORD'/g" "$file"
done

CFG_FILE="./package/base-files/files/bin/config_generate"
#修改默认IP地址
sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" $CFG_FILE
#修改默认主机名
sed -i "s/hostname='.*'/hostname='$WRT_NAME'/g" $CFG_FILE

#配置文件修改
echo "CONFIG_PACKAGE_luci=y" >> ./.config
echo "CONFIG_LUCI_LANG_zh_Hans=y" >> ./.config
echo "CONFIG_PACKAGE_luci-theme-$WRT_THEME=y" >> ./.config
# echo "CONFIG_PACKAGE_luci-app-$WRT_THEME=y" >> ./.config
# echo "CONFIG_PACKAGE_luci-app-$WRT_THEME-config=y" >> ./.config

#引入私有扩展配置
if [ -f "$GITHUB_WORKSPACE/Config/PRIVATE.txt" ]; then
	echo "Applying private configurations from PRIVATE.txt..."
	cat $GITHUB_WORKSPACE/Config/PRIVATE.txt >> ./.config
fi

#手动调整的插件
if [ -n "$WRT_PACKAGE" ]; then
	echo -e "$WRT_PACKAGE" >> ./.config
fi

#高通平台调整
# LibWrt 25.12-nss 没有上游脚本使用的 nowifi.dtsi，沿用原设备树。
# DTS_PATH="./target/linux/qualcommax/dts/"
# if [[ "${WRT_TARGET^^}" == *"QUALCOMMAX"* ]]; then
# 	#无WIFI配置调整Q6大小
# 	if [[ "$WRT_WIFI" == "WIFI-NO" ]]; then
# 		find $DTS_PATH -type f ! -iname '*nowifi*' -exec sed -i 's/ipq\(6018\|8074\).dtsi/ipq\1-nowifi.dtsi/g' {} +
# 		echo "qualcommax set up nowifi successfully!"
# 	fi
# fi

#固化非敏感通用默认配置（仅全新刷机/恢复出厂首次启动执行）
mkdir -p ./package/base-files/files/etc/uci-defaults
cat << 'EOF' > ./package/base-files/files/etc/uci-defaults/zz-homelab-defaults
#!/bin/sh
# Shared homelab uci-defaults baseline (POSIX sh / BusyBox ash).
# Maintained explicitly in 4 copies — keep common settings in sync:
#   1. homelab-sec/ASU/op-pve/defaults.sh        (ImmortalWrt ASU)
#   2. homelab-sec/ASU/op-relay/defaults.sh      (ImmortalWrt ASU)
#   3. homelab-sec/ASU/op-xy/defaults.sh         (ImmortalWrt ASU)
#   4. IPQ-CI-VIK/Scripts/Settings.sh            (LibWrt CI zz-homelab-defaults)
#
# The marker travels with /etc/config/system on a settings-preserving upgrade.

# ===== Device Profile (op-1104) =====
HOSTNAME=''              # Keep CI build-time WRT_NAME
LAN_CIDR=''              # Keep CI build-time WRT_IP
ENABLE_NTP_SERVER='0'
ENABLE_UPNP='1'
ENABLE_DDNS_PRIVATEIP='1'
ENABLE_IPV6='1'
THEME='argon'
# ====================================

TAG='op-1104-defaults'
[ "$(uci -q get 'system.@system[0].homelab_initialized')" = 1 ] && exit 0

for section in 'system.@system[0]' network.wan6 dhcp.lan \
    'dhcp.@dnsmasq[0]' 'dropbear.@dropbear[0]' luci.main uhttpd.main; do
    uci -q get "$section" >/dev/null || {
        logger -t "$TAG" "Missing UCI section: $section"
        exit 1
    }
done
if [ -n "$LAN_CIDR" ]; then
    uci -q get network.lan >/dev/null || {
        logger -t "$TAG" 'Missing UCI section: network.lan'
        exit 1
    }
fi

wan_zone=''
i=0
while uci -q get "firewall.@zone[$i]" >/dev/null; do
    if [ "$(uci -q get "firewall.@zone[$i].name")" = wan ]; then
        wan_zone="firewall.@zone[$i]"
        break
    fi
    i=$((i + 1))
done
[ -n "$wan_zone" ] || { logger -t "$TAG" 'Missing WAN firewall zone'; exit 1; }

[ -n "$HOSTNAME" ] && { uci set "system.@system[0].hostname=$HOSTNAME" || exit 1; }
uci set 'system.@system[0].zonename=Asia/Shanghai' || exit 1
uci set 'system.@system[0].timezone=CST-8' || exit 1
if [ "$ENABLE_NTP_SERVER" = '1' ] && uci -q get system.ntp >/dev/null; then
    uci set 'system.ntp.enable_server=1' || exit 1
fi

if [ -n "$LAN_CIDR" ]; then
    uci -q delete network.lan.ipaddr
    uci add_list "network.lan.ipaddr=$LAN_CIDR" || exit 1
fi
uci set 'dhcp.@dnsmasq[0].rebind_protection=0' || exit 1
if [ "$ENABLE_IPV6" = '1' ]; then
    uci set "$wan_zone.masq6=1" || exit 1
    uci set 'network.wan6.sourcefilter=0' || exit 1
    uci set 'network.wan6.sendclientid=hardware' || exit 1
    ula_now="$(uci -q get network.globals.ula_prefix)"
    if [ -z "$ula_now" ] || [ "$ula_now" = 'auto' ]; then
        uci set "network.globals.ula_prefix=$(hexdump -vn 5 -e '"fd" 1/1 "%02x:" 2/2 "%x:"' /dev/urandom):/48" || exit 1
    fi
    uci set 'dhcp.lan.ra=server' || exit 1
    uci set 'dhcp.lan.ra_slaac=1' || exit 1
    uci set 'dhcp.lan.force=1' || exit 1
    uci set 'dhcp.lan.ra_default=2' || exit 1
    uci set 'dhcp.lan.max_preferred_lifetime=1800' || exit 1
    uci set 'dhcp.lan.max_valid_lifetime=3600' || exit 1
    uci -q delete dhcp.lan.ra_flags
    uci add_list 'dhcp.lan.ra_flags=none' || exit 1
else
    uci set 'network.wan6.auto=0' || exit 1
    uci -q delete network.lan.ip6assign || true
    uci -q delete network.globals.ula_prefix || true
    uci set 'dhcp.lan.ra=disabled' || exit 1
    uci set 'dhcp.lan.dhcpv6=disabled' || exit 1
    uci set 'dhcp.lan.ndp=disabled' || exit 1
fi

uci -q delete dropbear.@dropbear[0].DirectInterface
uci set 'dropbear.@dropbear[0].GatewayPorts=on' || exit 1

if [ -n "$THEME" ]; then
    uci set "luci.main.mediaurlbase=/luci-static/$THEME" || exit 1
fi
uci set 'uhttpd.main.redirect_https=0' || exit 1
uci -q delete uhttpd.main.listen_https
uci add_list 'uhttpd.main.listen_https=0.0.0.0:443' || exit 1
uci add_list 'uhttpd.main.listen_https=[::]:443' || exit 1

if [ "$ENABLE_UPNP" = '1' ] && uci -q get upnpd.config >/dev/null; then
    uci set 'upnpd.config.enabled=1' || exit 1
    uci commit upnpd || exit 1
fi
if [ "$ENABLE_DDNS_PRIVATEIP" = '1' ] && uci -q get ddns.global >/dev/null; then
    uci set 'ddns.global.upd_privateip=1' || exit 1
    uci commit ddns || exit 1
fi
if uci -q get bitsrunlogin-go.config >/dev/null; then
    uci set 'bitsrunlogin-go.config.domain=10.0.0.55' || exit 1
    uci -q delete bitsrunlogin-go.config.usertype || true
    uci set 'bitsrunlogin-go.config.duration=60' || exit 1
    uci commit bitsrunlogin-go || exit 1
fi
if [ "$ENABLE_IPV6" = '1' ] && uci -q get openclash.config >/dev/null; then
    uci set 'openclash.config.ipv6_dns=1' || exit 1
    uci set 'openclash.config.fakeip_range6=0' || exit 1
    uci commit openclash || exit 1
fi
if [ "$ENABLE_IPV6" = '1' ]; then
    cat <<'EOF_WAN6' > /etc/hotplug.d/iface/99-wan6-retry || exit 1
#!/bin/sh
[ "$ACTION" = "ifup" ] && [ "$INTERFACE" = "wan" ] || exit 0
(
    sleep 8
    ifstatus wan6 | grep -q '"up": true' || {
        logger -t wan6-retry 'wan6 not up after wan ifup, triggering ifup wan6'
        ifup wan6
    }
) &
EOF_WAN6
    chmod +x /etc/hotplug.d/iface/99-wan6-retry || exit 1
    grep -qxF '/etc/hotplug.d/iface/99-wan6-retry' /etc/sysupgrade.conf 2>/dev/null \
        || echo '/etc/hotplug.d/iface/99-wan6-retry' >> /etc/sysupgrade.conf || exit 1
fi
if [ -x /etc/init.d/qemu-ga ]; then
    /etc/init.d/qemu-ga enable || exit 1
fi

for package in network firewall dhcp dropbear luci uhttpd; do
    uci commit "$package" || exit 1
done
uci set 'system.@system[0].homelab_initialized=1' || exit 1
uci commit system || exit 1
exit 0
EOF
chmod +x ./package/base-files/files/etc/uci-defaults/zz-homelab-defaults
