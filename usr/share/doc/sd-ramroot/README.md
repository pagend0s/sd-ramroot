# sd-ramroot for mkinitcpio systemd initramfs

Experimental native systemd-initrd implementation for Arch Linux.

It waits until the normal root filesystem is mounted at `/sysroot`, copies that
filesystem to an ext4 filesystem on zram, replaces `/sysroot` with the zram
filesystem, and lets systemd continue with `switch-root`.

The hook is opt-in. It does nothing unless the kernel command line contains:

    rd.sd-ramroot=1

## Package contents

- `usr/lib/initcpio/install/sd-ramroot`: mkinitcpio install hook
- `usr/lib/sd-ramroot/sd-ramroot`: initrd worker
- `usr/lib/systemd/system/sd-ramroot.service`: initrd systemd unit
- `etc/sd-ramroot.conf`: configuration
- `install.sh` and `uninstall.sh`: deployment helpers
- `grub-example.cfg`: example custom GRUB entry

## Install

From the extracted directory:

    sudo ./install.sh

Then ensure `/etc/mkinitcpio.conf` contains `systemd` and `sd-ramroot`, with
`sd-ramroot` after `systemd`, for example:

    HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block filesystems fsck sd-ramroot)

Rebuild:

    sudo mkinitcpio -P

Inspect the image:

    lsinitcpio -l /boot/initramfs-linux.img | grep -E 'sd-ramroot|rsync|zramctl|mkfs.ext4'

Add `rd.sd-ramroot=1` only to a separate test GRUB entry. Do not add it globally
until the setup has booted successfully several times.

## Useful kernel parameters

- `rd.sd-ramroot=1`: enable the feature
- `rd.sd-ramroot=0`: explicitly disable it
- `rd.systemd.unit=emergency.target`: enter initrd emergency mode
- `systemd.log_level=debug`: verbose systemd logging

## Diagnostics

In an initrd emergency shell:

    journalctl -b -u sd-ramroot.service
    cat /run/sd-ramroot/state
	
	mkdir -p /tmp/initramfs-check/
	cd initramfs-check/
	lsinitcpio -x /boot/initramfs-linux.img # compare: wc -l /tmp/initramfs-check/usr/lib/sd-ramroot/sd-ramroot | wc -l /usr/lib/sd-ramroot/sd-ramroot

After a successful boot:

    findmnt /
    zramctl
    journalctl -b -u sd-ramroot.service

Expected root source:

    /dev/zram0

The exact zram number can differ if another zram device already exists.

## Rollback

Boot the normal GRUB entry without `rd.sd-ramroot=1`, then run:

    sudo ./uninstall.sh
    sudo mkinitcpio -P
