#!/bin/bash
# Install the SEELE boot splash logo and rebuild the boot images. Run with sudo.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run with: sudo $0"; exit 1; }
D="$(cd "$(dirname "$0")" && pwd)"
install -Dm644 "$D/Logo.qml"     /usr/local/share/eva-seele-splash/Logo.qml
install -Dm644 "$D/seele.png"    /usr/local/share/eva-seele-splash/seele.png
install -Dm644 "$D/stock.sha256" /usr/local/share/eva-seele-splash/stock.sha256
install -Dm644 "$D/eva-seele-splash.hook"     /etc/initcpio/install/eva-seele-splash
install -Dm644 "$D/zz-eva-seele-splash.conf"  /etc/mkinitcpio.conf.d/zz-eva-seele-splash.conf
echo "== Rebuilding boot images =="
omarchy-update-boot-splash
echo "== Done. Reboot to see the SEELE unlock screen. =="
