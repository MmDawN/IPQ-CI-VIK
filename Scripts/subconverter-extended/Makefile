# SPDX-License-Identifier: MIT

include $(TOPDIR)/rules.mk

PKG_NAME:=subconverter-extended
PKG_VERSION:=1.16.1
PKG_RELEASE:=1

ifeq ($(ARCH_PACKAGES),aarch64_cortex-a53)
  SCE_ARCH:=aarch64_cortex-a53
  PKG_HASH:=a85e304200fb6ebe0ba5caae3a0e51aaf3b86a2882c019b7f0940c817bc09b2c
else ifeq ($(ARCH_PACKAGES),x86_64)
  SCE_ARCH:=x86_64
  PKG_HASH:=49b54dd42e8974f2bc5848d20a5eb4997ff20790d3952f280cd0decb226af909
else
  SCE_ARCH:=$(ARCH_PACKAGES)
  PKG_HASH:=skip
endif

PKG_SOURCE:=SubConverter-Extended-v$(PKG_VERSION)-openwrt-$(SCE_ARCH).ipk
PKG_SOURCE_URL:=https://github.com/Aethersailor/SubConverter-Extended/releases/download/v$(PKG_VERSION)/

PKG_LICENSE:=GPL-3.0-only
PKG_MAINTAINER:=Aethersailor

RSTRIP:=:
STRIP:=true

include $(INCLUDE_DIR)/package.mk

define Package/subconverter-extended
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=Web Servers/Proxies
  TITLE:=SubConverter-Extended portable package with LuCI
  URL:=https://github.com/Aethersailor/SubConverter-Extended
  DEPENDS:=+luci-base +luci-i18n-base-zh-cn +curl +jsonfilter +ca-bundle +libgcc1 +libstdcpp6 +libpcre2
endef

define Package/subconverter-extended/description
  Prebuilt official OpenWrt release of SubConverter-Extended with LuCI interface.
endef

define Package/subconverter-extended/conffiles
/etc/config/subconverter-extended
endef

define Build/Prepare
	rm -rf $(PKG_BUILD_DIR)
	mkdir -p $(PKG_BUILD_DIR)/ipk $(PKG_BUILD_DIR)/rootfs
	tar -xzf $(DL_DIR)/$(PKG_SOURCE) -C $(PKG_BUILD_DIR)/ipk
	tar -xzf $(PKG_BUILD_DIR)/ipk/data.tar.gz -C $(PKG_BUILD_DIR)/rootfs
endef

define Build/Configure
endef

define Build/Compile
endef

define Package/subconverter-extended/install
	$(CP) $(PKG_BUILD_DIR)/rootfs/. $(1)/
endef

$(eval $(call BuildPackage,subconverter-extended))
