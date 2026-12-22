#!/usr/bin/bash
set -Eeuo pipefail

if [[ $EUID -ne 0 ]]; then
    echo 'Run this uninstaller as root.' >&2
    exit 1
fi

rm -f /usr/lib/initcpio/install/sd-ramroot
rm -f /usr/lib/sd-ramroot/sd-ramroot
rm -f /usr/lib/systemd/system/sd-ramroot.service
rm -f /usr/share/doc/sd-ramroot/README.md
rmdir --ignore-fail-on-non-empty /usr/lib/sd-ramroot /usr/share/doc/sd-ramroot 2>/dev/null || true

cat <<'EOF'
Removed sd-ramroot program files.
The configuration files in /etc were preserved.
Remove sd-ramroot from HOOKS and run: mkinitcpio -P
EOF
