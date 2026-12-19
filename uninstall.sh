#!/bin/sh
# Clean uninstaller for luci-app-meshsetup
set -e

[ -x /usr/libexec/meshpair-master ] && /usr/libexec/meshpair-master stop 2>/dev/null || true
/etc/init.d/meshsetup-daemon stop 2>/dev/null || true
/etc/init.d/meshsetup-daemon disable 2>/dev/null || true
/etc/init.d/meshpair-cleanup disable 2>/dev/null || true

rm -f \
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
	/www/cgi-bin/mesh-sync \
	/usr/share/luci/menu.d/luci-app-meshsetup.json \
	/usr/share/rpcd/acl.d/luci-app-meshsetup.json \
	/etc/meshsetup-rollback.json \
	/tmp/meshsetup-sync-status.json \
	/tmp/mesh-chan-plan.json

rm -rf \
	/usr/share/meshsetup \
	/www/luci-static/resources/meshsetup \
	/www/luci-static/resources/view/meshsetup

/etc/init.d/rpcd restart 2>/dev/null || true
[ -f /usr/lib/opkg/status ] && touch /usr/lib/opkg/status
[ -f /lib/apk/db/installed ] && touch /lib/apk/db/installed
rm -f /tmp/luci-indexcache.*

echo "==> luci-app-meshsetup removed."
