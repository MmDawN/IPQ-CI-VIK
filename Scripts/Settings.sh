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
cat << 'EOF' > ./package/base-files/files/etc/uci-defaults/99-homelab-defaults
#!/bin/sh

if uci -q get dropbear.@dropbear[0] >/dev/null; then
	uci set dropbear.@dropbear[0].GatewayPorts='on'
	uci commit dropbear
fi

if uci -q get upnpd.config >/dev/null; then
	uci set upnpd.config.enabled='1'
	uci commit upnpd
fi

if uci -q get ddns.global >/dev/null; then
	uci set ddns.global.upd_privateip='1'
	uci commit ddns
fi

if uci -q get dhcp.@dnsmasq[0] >/dev/null; then
	uci set dhcp.@dnsmasq[0].rebind_protection='0'
fi

if uci -q get uhttpd.main >/dev/null; then
	uci -q delete uhttpd.main.listen_https
	uci add_list uhttpd.main.listen_https='0.0.0.0:443'
	uci add_list uhttpd.main.listen_https='[::]:443'
	uci set uhttpd.main.redirect_https='0'
	uci commit uhttpd
fi

if uci -q get dhcp.lan >/dev/null; then
	uci set dhcp.lan.ra='server'
	uci set dhcp.lan.force='1'
	uci set dhcp.lan.ra_default='2'
	uci set dhcp.lan.max_preferred_lifetime='1800'
	uci set dhcp.lan.max_valid_lifetime='3600'
	uci -q delete dhcp.lan.ra_flags
	uci add_list dhcp.lan.ra_flags='none'
fi
uci commit dhcp

if uci -q get network.wan6 >/dev/null; then
	uci set network.wan6.sourcefilter='0'
	uci set network.wan6.sendclientid='hardware'
	uci commit network
fi

i=0
while uci -q get "firewall.@zone[$i]" >/dev/null; do
	if [ "$(uci -q get "firewall.@zone[$i].name")" = "wan" ]; then
		uci set "firewall.@zone[$i].masq6=1"
	fi
	i=$((i + 1))
done
uci commit firewall

exit 0
EOF
chmod +x ./package/base-files/files/etc/uci-defaults/99-homelab-defaults

# 仅对 WIFI-YES 写入 IPQ 无线默认值，保留已有无线配置。
if [[ "$WRT_WIFI" == "WIFI-YES" ]]; then
	mkdir -p ./package/base-files/files/etc/uci-defaults
	cat > ./package/base-files/files/etc/uci-defaults/98-homelab-wifi <<EOF
#!/bin/sh
[ "\$(uci -q get 'system.@system[0].homelab_initialized')" = 1 ] && exit 0
[ -s /etc/config/wireless ] || wifi config
for d in \$(uci -q show wireless | sed -n "s/^\(wireless\.[^.]*\)=wifi-device$/\1/p"); do
	case "\$(uci -q get "\$d.band")" in
		5g)
			uci set "\$d.country=CN"
			uci set "\$d.channel=149"
			uci set "\$d.htmode=HE80"
			uci set "\$d.txpower=20"
			uci set "\$d.cell_density=0"
			;;
		2g)
			uci set "\$d.disabled=1"
			;;
	esac
done
for iface in \$(uci -q show wireless | sed -n "s/^\(wireless\.[^.]*\)=wifi-iface$/\1/p"); do
	uci set "\$iface.ssid='$WRT_SSID'"
	uci set "\$iface.encryption='psk2+ccmp'"
	uci set "\$iface.key='$WRT_WORD'"
done
uci commit wireless
exit 0
EOF
	chmod +x ./package/base-files/files/etc/uci-defaults/98-homelab-wifi
fi
