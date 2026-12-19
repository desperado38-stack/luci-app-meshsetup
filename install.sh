#!/bin/sh
# One-line installer for luci-app-meshsetup on OpenWrt 23.05 / 24.10 / 25.12 (opkg & apk)
set -e

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"

echo "==> Installing luci-app-meshsetup files..."
cp -a "$SCRIPT_DIR/root/." /
mkdir -p /www/luci-static/resources/meshsetup /www/luci-static/resources/view/meshsetup
cp -f "$SCRIPT_DIR/htdocs/luci-static/resources/meshsetup/meshsetup.css" /www/luci-static/resources/meshsetup/meshsetup.css
cp -f "$SCRIPT_DIR/htdocs/luci-static/resources/view/meshsetup/index.js" /www/luci-static/resources/view/meshsetup/index.js

chmod 0755 \
	/etc/init.d/meshpair-cleanup \
	/etc/init.d/meshsetup-daemon \
	/etc/rc.button/wps \
	/etc/rc.button/mesh \
	/usr/libexec/meshpair-cgi \
	/usr/libexec/meshpair-client \
	/usr/libexec/meshpair-master \
	/usr/libexec/meshpair-udhcpc \
	/usr/libexec/meshsetup-daemon \
	/usr/libexec/rpcd/meshsetup \
	/www/cgi-bin/mesh-sync

/etc/init.d/meshpair-cleanup enable 2>/dev/null || true
/etc/init.d/meshsetup-daemon enable 2>/dev/null || true
/etc/init.d/meshsetup-daemon restart 2>/dev/null || true
/etc/init.d/rpcd restart

# Bust LuCI menu & resource cache (both opkg and apk systems)
[ -f /usr/lib/opkg/status ] && touch /usr/lib/opkg/status
[ -f /lib/apk/db/installed ] && touch /lib/apk/db/installed
rm -f /tmp/luci-indexcache.*

echo ""
echo "==> Checking wpad-mesh-openssl..."
if ls /lib/apk/packages/wpad-mesh* /usr/lib/opkg/info/wpad-mesh* >/dev/null 2>&1; then
	echo "    [OK] wpad-mesh is installed."
else
	echo "    [NOTE] wpad-mesh-openssl is NOT installed yet!"
	if command -v apk >/dev/null 2>&1; then
		echo "    Run: apk update && apk del wpad-basic-mbedtls wpad-openssl 2>/dev/null; apk add wpad-mesh-openssl && /etc/init.d/wpad restart && wifi reload"
	else
		echo "    Run: opkg update && opkg remove wpad-basic-mbedtls wpad-openssl 2>/dev/null; opkg install wpad-mesh-openssl && /etc/init.d/wpad restart && wifi reload"
	fi
fi

echo ""
echo "==> Done! Log out and log back into LuCI, then open: Network -> Wireless Mesh"
