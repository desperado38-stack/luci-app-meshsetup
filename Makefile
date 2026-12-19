# SPDX-License-Identifier: Apache-2.0

include $(TOPDIR)/rules.mk

LUCI_TITLE:=One-Click 802.11s Wireless & Hybrid Mesh Setup
LUCI_DEPENDS:=+luci-base +ucode +ucode-mod-fs +ucode-mod-ubus +ucode-mod-uci +iw +uhttpd +wpad-mesh-openssl
LUCI_PKGARCH:=all

PKG_NAME:=luci-app-meshsetup
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_LICENSE:=Apache-2.0

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
