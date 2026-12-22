# sd-ramroot

**Boot Arch Linux into a compressed RAM-backed root filesystem, before the real system starts.**

`A quick look at how the concept works:` https://www.youtube.com/watch?v=LZBQwwqR4RI 

`sd-ramroot` is an **experimental** boot-time project for Arch Linux using **mkinitcpio + systemd in the initramfs**. Instead of continuing to boot directly from the original disk-backed root, it copies the already-mounted root filesystem into an **ext4 filesystem on zram**, moves that filesystem into `/sysroot`, and lets systemd perform its normal `switch-root`.

The result is an Arch Linux root filesystem running from a compressed, volatile RAM-backed block device.

Experimental / Changes made to the RAM root are lost at reboot unless saved elsewhere.

- **Early-boot integration:** runs before systemd switches from initramfs to the real root.
- **Compressed RAM root:** allocates a zram device and formats it as ext4 without a journal.
- **Opt-in boot mode:** the service is gated by the kernel parameter `rd.sd-ramroot=1`.
- **RAM-aware sizing:** estimates used root data, adds configurable overhead/free space, and checks `MemAvailable` before proceeding.
- **Configurable compression:** the included configuration selects `lz4` by default.
- **Preserves a normal boot path:** a separate GRUB entry can enable RAM-root mode without changing the default entry.
- **Visible boot process:** logs device allocation, memory estimates, copy operation and root replacement.

## Boot flow

1. GRUB boots the Arch kernel and systemd-based initramfs with `rd.sd-ramroot=1`.
2. The regular root filesystem becomes available at `/sysroot`.
3. `sd-ramroot.service` launches the initramfs worker.
4. The worker measures root usage and available memory, then calculates a logical zram size.
5. It allocates `/dev/zramN`, selects compression, creates ext4 and mounts the new root.
6. It copies the source root with `tar` through `pv`, preserving ACLs and extended attributes as requested by the script.
7. It adjusts the copied `/etc/fstab` root entry (when enabled), moves the original root aside, and moves the RAM root onto `/sysroot`.
8. systemd continues `switch-root` into the new RAM-backed root.

## Project layout

```text
etc/grub.d/40_sd_ramroot                   #  experimental GRUB menu entry template
etc/mkinitcpio.conf                        #  example mkinitcpio configuration
etc/sd-ramroot.conf                        #  runtime settings
usr/lib/initcpio/install/sd-ramroot        #  mkinitcpio install hook
usr/lib/sd-ramroot/sd-ramroot              #  initramfs worker
usr/lib/systemd/system/sd-ramroot.service  #  Systemd service activation for the main sd-ramroot copy script
usr/share/doc/sd-ramroot/README.md         #  technical notes
install.sh / uninstall.sh                  #  deployment helpers
LICENSE                                    #  MIT
```

## Requirements

- Arch Linux on a test system or VM or Usb, using a **systemd-based mkinitcpio initramfs**.
- GRUB for the supplied menu entry, or an equivalent bootloader configuration.
- A kernel with zram and ext4 support.
- Sufficient available memory to hold the compressed root and leave room for the running system.
- Required initramfs tools included by the custom mkinitcpio hook, notably `tar`, `pv`, `zramctl`, `mkfs.ext4` and `findmnt`.

## Try it safely

1. **Back up** your bootloader configuration, `/etc/mkinitcpio.conf` and important data. Make sure the normal Arch boot entry still works.
2. Review `install.sh`, `etc/mkinitcpio.conf`, `etc/grub.d/40_sd_ramroot` and `etc/sd-ramroot.conf` for your machine.
3. From the repository directory, run the installer explicitly with Bash:

   ```bash
   sudo bash ./install.sh
   ```

4. Check that `sd-ramroot` is in the `HOOKS` array **after** `systemd`; regenerate the initramfs if needed:

   ```bash
   sudo mkinitcpio -P
   ```

5. Confirm that `/boot/grub/grub.cfg` contains the experimental entry and that the entry uses the **correct root UUID and kernel/initramfs paths**.
6.  Boot the **experimental** GRUB entry. Do not enable `rd.sd-ramroot=1` globally.

## Configuration

`/etc/sd-ramroot.conf` is copied into the initramfs at build time. Rebuild initramfs after changing it.

| Setting | Included value | Purpose |
|---|---|---|
| `compression_algorithm` | `lz4` | zram compression algorithm |
| `filesystem_overhead_percent` | `20` | extra logical capacity relative to measured root usage |
| `filesystem_free_mib` | `512` | additional logical free space |
| `minimum_available_ram_mib` | `1024` | minimum RAM reserved outside the estimated zram size |
| `maximum_ram_percent` | `80` | upper limit on estimated logical size relative to `MemAvailable` |
| `filesystem_label` | `RAMROOT` | ext4 volume label |
| `show_progress` | `no` | configuration option; current copy pipeline uses `pv` directly |
| `comment_root_fstab` | `yes` | comments the original `/` entry in the RAM copy |

## Verify and troubleshoot

After a successful boot:

```bash
findmnt /
zramctl
journalctl -b -u sd-ramroot.service --no-pager
```

Expected root source: a `/dev/zramN` device (the number may vary). To inspect the initramfs:

```bash
lsinitcpio -l /boot/initramfs-linux.img | grep -E 'sd-ramroot|zram|mkfs.ext4|tar|pv'
```

For early-boot failures, use a rescue/normal boot entry and inspect the initramfs service and `/run/sd-ramroot/state` when accessible.

## Known limitations / work in progress

- **Volatile root:** package installs, logs and edits made inside the RAM root are not automatically written back to the original disk.
- **Memory pressure:** a large root or poorly compressible data may exceed available RAM; the script uses estimates and does not implement live writeback.
- **Mount boundaries:** the copy uses `tar --one-file-system`; separately mounted directories are not copied as independent filesystems.
- **Rollback:** `uninstall.sh` removes program files but leaves configuration, GRUB changes and initramfs cleanup to the administrator.

## Rollback

Boot the **normal GRUB entry** (without `rd.sd-ramroot=1`). Remove `sd-ramroot` from the mkinitcpio `HOOKS`, restore or adjust the GRUB configuration, and regenerate initramfs:

```bash
sudo mkinitcpio -P
sudo grub-mkconfig -o /boot/grub/grub.cfg
```

The provided `uninstall.sh` can remove installed program files, but review it first and complete the manual configuration cleanup.

