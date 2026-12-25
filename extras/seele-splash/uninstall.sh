#!/bin/bash
# Remove the SEELE boot splash logo and rebuild the boot images. Run with sudo.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run with: sudo $0"; exit 1; }
rm -f /etc/mkinitcpio.conf.d/zz-eva-seele-splash.conf /etc/initcpio/install/eva-seele-splash
rm -rf /usr/local/share/eva-seele-splash
omarchy-update-boot-splash
echo "Stock Omarchy boot splash restored."
