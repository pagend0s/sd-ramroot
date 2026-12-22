#!/usr/bin/bash
#set -Eeuo pipefail

if [[ $EUID -ne 0 ]]; then
    echo 'Run this installer as root.' >&2
    exit 1
fi

root_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

DEPENDENCIES=(tar pv rsync util-linux e2fsprogs)

for pkg in "$(DEPENDENCIES[@])"; do
    if ! pacman -Q "$pkg" &>/dev/null; then
        echo "Missing dependency: $pkg"
        pacman -S --needed --noconfirm "$pkg"
    else
        echo "Dependency OK: $pkg"
    fi
done

chmod +x "$root_dir/usr/lib/initcpio/install/sd-ramroot"
chmod +x "$root_dir/usr/lib/sd-ramroot/sd-ramroot"
chmod +x "$root_dir/usr/lib/systemd/system/sd-ramroot.service"
chmod +x "$root_dir/etc/grub.d/40_sd_ramroot"

install -Dm755 "$root_dir/usr/lib/initcpio/install/sd-ramroot" /usr/lib/initcpio/install/sd-ramroot
install -Dm755 "$root_dir/usr/lib/sd-ramroot/sd-ramroot" /usr/lib/sd-ramroot/sd-ramroot
install -Dm644 "$root_dir/usr/lib/systemd/system/sd-ramroot.service" /usr/lib/systemd/system/sd-ramroot.service
install -Dm644 "$root_dir/usr/share/doc/sd-ramroot/README.md" /usr/share/doc/sd-ramroot/README.md

if [[ ! -e /etc/sd-ramroot.conf ]]; then
    install -Dm644 "$root_dir/etc/sd-ramroot.conf" /etc/sd-ramroot.conf
else
    install -Dm644 "$root_dir/etc/sd-ramroot.conf" /etc/sd-ramroot.conf.new
    echo 'Kept existing /etc/sd-ramroot.conf; installed new template as /etc/sd-ramroot.conf.new'
fi

mkdir -p /usr/lib/systemd/system/initrd-switch-root.target.wants/
ln -snf ../sd-ramroot.service /usr/lib/systemd/system/initrd-switch-root.target.wants/sd-ramroot.service

systemctl daemon-reload

#Modify HOOKS
# Desired HOOKS value (edit to your needs)
NEW='HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block filesystems fsck sd-ramroot)'

# 1) Backup
cp -a /etc/mkinitcpio.conf /etc/mkinitcpio.conf.bak.$(date +%F_%H%M%S)

# 2) Replace the first non-comment HOOKS= line
sed -i -E "0,/^[[:space:]]*HOOKS[[:space:]]*=/{
  /^[[:space:]]*#/! s|^[[:space:]]*HOOKS[[:space:]]*=.*$|$NEW|
}" /etc/mkinitcpio.conf

# 3) Verify
grep -E '^[[:space:]]*HOOKS[[:space:]]*=' /etc/mkinitcpio.conf

sleep 3

mkinitcpio -P

#END - of HOOKS

#START - custom sd-ramroot grub
root_UUID="$(findmnt -no UUID /)"

search="root_UUID"
replace=$root_UUID
cp "$root_dir/etc/grub.d/40_sd_ramroot" /etc/grub.d/
sed -i "s|$search|$replace|g" "/etc/grub.d/40_sd_ramroot"

grub-mkconfig -o /boot/grub/grub.cfg
#END - custom sd-ramroot grub entry

#Enable service

systemctl enable sd-ramroot


cat <<'EOF'
Installed sd-ramroot.
EOF
