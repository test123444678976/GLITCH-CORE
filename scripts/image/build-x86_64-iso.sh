#!/usr/bin/env bash
set -Eeuo pipefail

# Build a bootable x86_64 ISO from a COMPLETE, native LFS root filesystem.
# This intentionally refuses the historical BusyBox-only prototype rootfs.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ROOTFS="${ROOTFS:-}"
KERNEL_IMAGE="${KERNEL_IMAGE:-}"
KERNEL_CONFIG="${KERNEL_CONFIG:-}"
BUSYBOX_STATIC="${BUSYBOX_STATIC:-}"
OUT="${OUT:-$ROOT/dist/GLITCH-CORE-x86_64.iso}"
WORK="${WORK:-$ROOT/work/iso-x86_64}"
LABEL="GLITCHCORE"

die(){ echo "ERROR: $*" >&2; exit 1; }
need(){ command -v "$1" >/dev/null 2>&1 || die "Missing host tool: $1"; }

[[ $EUID -eq 0 ]] || die "Run as root so SquashFS preserves LFS ownership and permissions."
[[ -n "$ROOTFS" && -d "$ROOTFS" ]] || die "Set ROOTFS to the completed x86_64 LFS root filesystem directory."
[[ -n "$KERNEL_IMAGE" && -s "$KERNEL_IMAGE" ]] || die "Set KERNEL_IMAGE to a built x86_64 bzImage."
[[ -n "$KERNEL_CONFIG" && -s "$KERNEL_CONFIG" ]] || die "Set KERNEL_CONFIG to the .config used for KERNEL_IMAGE."
[[ -n "$BUSYBOX_STATIC" && -x "$BUSYBOX_STATIC" ]] || die "Set BUSYBOX_STATIC to a statically linked BusyBox executable."

for tool in mksquashfs grub-mkrescue xorriso cpio gzip readelf file; do need "$tool"; done
[[ "$(file -b "$KERNEL_IMAGE")" == *"x86 boot"* || "$(file -b "$KERNEL_IMAGE")" == *"Linux kernel"* ]] || die "KERNEL_IMAGE does not look like a Linux x86 kernel image."
grep -Eq '^CONFIG_SQUASHFS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_SQUASHFS=y."
grep -Eq '^CONFIG_SQUASHFS_XZ=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_SQUASHFS_XZ=y."
grep -Eq '^CONFIG_ISO9660_FS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_ISO9660_FS=y."
grep -Eq '^CONFIG_BLK_DEV_SR=y || die "Kernel needs CONFIG_BLK_DEV_SR=y."
grep -Eq '^CONFIG_BLK_DEV_LOOP=y "Kernel needs CONFIG_OVERLAY_FS=y."
grep -Eq '^CONFIG_DEVTMPFS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_DEVTMPFS=y."

INIT="$ROOTFS/usr/lib/systemd/systemd"
[[ -x "$INIT" ]] || INIT="$ROOTFS/lib/systemd/systemd"
[[ -x "$INIT" ]] || die "Rootfs is not a complete systemd installation (/usr/lib/systemd/systemd missing)."
[[ -x "$ROOTFS/sbin/init" ]] || die "Rootfs must provide /sbin/init."
[[ -x "$ROOTFS/usr/bin/apt-get" && -x "$ROOTFS/usr/bin/dpkg" ]] || die "Rootfs must contain native apt-get and dpkg."
[[ -x "$ROOTFS/usr/bin/mate-session" ]] || die "Rootfs must contain the MATE session."
[[ -x "$ROOTFS/usr/bin/aplay" ]] || die "Rootfs must contain ALSA userspace (aplay)."
[[ -e "$ROOTFS/usr/lib/libGL.so.1" ]] || die "Rootfs must contain the Mesa/OpenGL runtime (libGL.so.1)."
readelf -h "$ROOTFS/usr/bin/apt-get" | grep -Eq 'Machine:.*(X86-64|Advanced Micro Devices X86-64)' || die "apt-get is not x86_64 ELF."

rm -rf "$WORK"
mkdir -p "$WORK/iso/boot/grub" "$WORK/initramfs/bin" "$WORK/initramfs/dev" "$WORK/initramfs/proc" "$WORK/initramfs/sys" "$WORK/initramfs/run"
for app in sh mount switch_root sleep; do
  "$BUSYBOX_STATIC" --list | grep -Fxq "$app" || die "Static BusyBox lacks required applet: $app"
done
install -m 0755 "$BUSYBOX_STATIC" "$WORK/initramfs/bin/busybox"
for app in sh mount switch_root sleep; do ln -s busybox "$WORK/initramfs/bin/$app"; done

cat > "$WORK/initramfs/init" <<'INIT'
#!/bin/busybox sh
set -eu
PATH=/bin
export PATH
mount -t devtmpfs devtmpfs /dev
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mkdir -p /cdrom /lower /cow /newroot
i=0
while [ ! -b /dev/sr0 ] && [ "$i" -lt 20 ]; do sleep 1; i=$((i+1)); done
[ -b /dev/sr0 ] || { echo "GLITCH//CORE: CD-ROM device not found"; exec sh; }
i=0
until mount -t iso9660 -o ro /dev/sr0 /cdrom 2>/dev/null; do
  i=$((i+1)); [ "$i" -lt 20 ] || { echo "GLITCH//CORE: cannot mount installation media"; exec sh; }; sleep 1
done
mount -t squashfs -o ro /cdrom/boot/rootfs.squashfs /lower
mount -t tmpfs -o mode=0755 tmpfs /cow
mkdir -p /cow/upper /cow/work
mount -t overlay overlay -o lowerdir=/lower,upperdir=/cow/upper,workdir=/cow/work /newroot
mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run
mount --move /dev /newroot/dev
mount --move /proc /newroot/proc
mount --move /sys /newroot/sys
mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /newroot/run
exec switch_root /newroot /sbin/init
INIT
chmod 0755 "$WORK/init"
(
  cd "$WORK/initramfs"
  find . -print0 | cpio --null -o --format=newc 2>/dev/null | gzip -9
) > "$WORK/initramfs.cpio.gz"

mksquashfs "$ROOTFS" "$WORK/iso/boot/rootfs.squashfs" -noappend -comp xz -b 1M
install -m 0644 "$KERNEL_IMAGE" "$WORK/iso/boot/vmlinuz"
install -m 0644 "$WORK/initramfs.cpio.gz" "$WORK/iso/boot/initramfs.cpio.gz"
cat > "$WORK/iso/boot/grub/grub.cfg" <<'GRUB'
set timeout=5
set default=0
menuentry "GLITCH//CORE x86_64 (LFS systemd)" {
  linux /boot/vmlinuz console=tty0 loglevel=4
  initrd /boot/initramfs.cpio.gz
}
GRUB

mkdir -p "$(dirname "$OUT")"
grub-mkrescue -o "$OUT" "$WORK/iso"
[[ -s "$OUT" ]] || die "ISO output was not created."
echo "Created: $OUT"
ls -lh "$OUT"
 "$KERNEL_CONFIG" || die "Kernel needs CONFIG_BLK_DEV_SR=y."
grep -Eq '^CONFIG_OVERLAY_FS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_OVERLAY_FS=y."
grep -Eq '^CONFIG_DEVTMPFS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_DEVTMPFS=y."

INIT="$ROOTFS/usr/lib/systemd/systemd"
[[ -x "$INIT" ]] || INIT="$ROOTFS/lib/systemd/systemd"
[[ -x "$INIT" ]] || die "Rootfs is not a complete systemd installation (/usr/lib/systemd/systemd missing)."
[[ -x "$ROOTFS/usr/bin/apt-get" && -x "$ROOTFS/usr/bin/dpkg" ]] || die "Rootfs must contain native apt-get and dpkg."
readelf -h "$ROOTFS/usr/bin/apt-get" | grep -Eq 'Machine:.*(X86-64|Advanced Micro Devices X86-64)' || die "apt-get is not x86_64 ELF."

rm -rf "$WORK"
mkdir -p "$WORK/iso/boot/grub" "$WORK/initramfs/bin" "$WORK/initramfs/dev" "$WORK/initramfs/proc" "$WORK/initramfs/sys" "$WORK/initramfs/run"
install -m 0755 "$BUSYBOX_STATIC" "$WORK/initramfs/bin/busybox"
for app in sh mount switch_root sleep; do ln -s busybox "$WORK/initramfs/bin/$app"; done

cat > "$WORK/initramfs/init" <<'INIT'
#!/bin/busybox sh
set -eu
PATH=/bin
export PATH
mount -t devtmpfs devtmpfs /dev
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mkdir -p /cdrom /lower /cow /newroot
i=0
while [ ! -b /dev/sr0 ] && [ "$i" -lt 20 ]; do sleep 1; i=$((i+1)); done
[ -b /dev/sr0 ] || { echo "GLITCH//CORE: CD-ROM device not found"; exec sh; }
i=0
until mount -t iso9660 -o ro /dev/sr0 /cdrom 2>/dev/null; do
  i=$((i+1)); [ "$i" -lt 20 ] || { echo "GLITCH//CORE: cannot mount installation media"; exec sh; }; sleep 1
done
mount -t squashfs -o ro /cdrom/boot/rootfs.squashfs /lower
mount -t tmpfs -o mode=0755 tmpfs /cow
mkdir -p /cow/upper /cow/work
mount -t overlay overlay -o lowerdir=/lower,upperdir=/cow/upper,workdir=/cow/work /newroot
mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run
mount --move /dev /newroot/dev
mount --move /proc /newroot/proc
mount --move /sys /newroot/sys
mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /newroot/run
exec switch_root /newroot /sbin/init
INIT
chmod 0755 "$WORK/init"
(
  cd "$WORK/initramfs"
  find . -print0 | cpio --null -o --format=newc 2>/dev/null | gzip -9
) > "$WORK/initramfs.cpio.gz"

mksquashfs "$ROOTFS" "$WORK/iso/boot/rootfs.squashfs" -noappend -comp xz -b 1M
install -m 0644 "$KERNEL_IMAGE" "$WORK/iso/boot/vmlinuz"
install -m 0644 "$WORK/initramfs.cpio.gz" "$WORK/iso/boot/initramfs.cpio.gz"
cat > "$WORK/iso/boot/grub/grub.cfg" <<'GRUB'
set timeout=5
set default=0
menuentry "GLITCH//CORE x86_64 (LFS systemd)" {
  linux /boot/vmlinuz console=tty0 root=live:CDLABEL=GLITCHCORE ro
  initrd /boot/initramfs.cpio.gz
}
GRUB

mkdir -p "$(dirname "$OUT")"
grub-mkrescue -o "$OUT" "$WORK/iso"
[[ -s "$OUT" ]] || die "ISO output was not created."
echo "Created: $OUT"
ls -lh "$OUT"
 "$KERNEL_CONFIG" || die "Kernel needs CONFIG_BLK_DEV_LOOP=y for the SquashFS image."
grep -Eq '^CONFIG_OVERLAY_FS=y "Kernel needs CONFIG_OVERLAY_FS=y."
grep -Eq '^CONFIG_DEVTMPFS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_DEVTMPFS=y."

INIT="$ROOTFS/usr/lib/systemd/systemd"
[[ -x "$INIT" ]] || INIT="$ROOTFS/lib/systemd/systemd"
[[ -x "$INIT" ]] || die "Rootfs is not a complete systemd installation (/usr/lib/systemd/systemd missing)."
[[ -x "$ROOTFS/usr/bin/apt-get" && -x "$ROOTFS/usr/bin/dpkg" ]] || die "Rootfs must contain native apt-get and dpkg."
readelf -h "$ROOTFS/usr/bin/apt-get" | grep -Eq 'Machine:.*(X86-64|Advanced Micro Devices X86-64)' || die "apt-get is not x86_64 ELF."

rm -rf "$WORK"
mkdir -p "$WORK/iso/boot/grub" "$WORK/initramfs/bin" "$WORK/initramfs/dev" "$WORK/initramfs/proc" "$WORK/initramfs/sys" "$WORK/initramfs/run"
install -m 0755 "$BUSYBOX_STATIC" "$WORK/initramfs/bin/busybox"
for app in sh mount switch_root sleep; do ln -s busybox "$WORK/initramfs/bin/$app"; done

cat > "$WORK/initramfs/init" <<'INIT'
#!/bin/busybox sh
set -eu
PATH=/bin
export PATH
mount -t devtmpfs devtmpfs /dev
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mkdir -p /cdrom /lower /cow /newroot
i=0
while [ ! -b /dev/sr0 ] && [ "$i" -lt 20 ]; do sleep 1; i=$((i+1)); done
[ -b /dev/sr0 ] || { echo "GLITCH//CORE: CD-ROM device not found"; exec sh; }
i=0
until mount -t iso9660 -o ro /dev/sr0 /cdrom 2>/dev/null; do
  i=$((i+1)); [ "$i" -lt 20 ] || { echo "GLITCH//CORE: cannot mount installation media"; exec sh; }; sleep 1
done
mount -t squashfs -o ro /cdrom/boot/rootfs.squashfs /lower
mount -t tmpfs -o mode=0755 tmpfs /cow
mkdir -p /cow/upper /cow/work
mount -t overlay overlay -o lowerdir=/lower,upperdir=/cow/upper,workdir=/cow/work /newroot
mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run
mount --move /dev /newroot/dev
mount --move /proc /newroot/proc
mount --move /sys /newroot/sys
mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /newroot/run
exec switch_root /newroot /sbin/init
INIT
chmod 0755 "$WORK/init"
(
  cd "$WORK/initramfs"
  find . -print0 | cpio --null -o --format=newc 2>/dev/null | gzip -9
) > "$WORK/initramfs.cpio.gz"

mksquashfs "$ROOTFS" "$WORK/iso/boot/rootfs.squashfs" -noappend -comp xz -b 1M
install -m 0644 "$KERNEL_IMAGE" "$WORK/iso/boot/vmlinuz"
install -m 0644 "$WORK/initramfs.cpio.gz" "$WORK/iso/boot/initramfs.cpio.gz"
cat > "$WORK/iso/boot/grub/grub.cfg" <<'GRUB'
set timeout=5
set default=0
menuentry "GLITCH//CORE x86_64 (LFS systemd)" {
  linux /boot/vmlinuz console=tty0 root=live:CDLABEL=GLITCHCORE ro
  initrd /boot/initramfs.cpio.gz
}
GRUB

mkdir -p "$(dirname "$OUT")"
grub-mkrescue -o "$OUT" "$WORK/iso"
[[ -s "$OUT" ]] || die "ISO output was not created."
echo "Created: $OUT"
ls -lh "$OUT"
 "$KERNEL_CONFIG" || die "Kernel needs CONFIG_BLK_DEV_SR=y."
grep -Eq '^CONFIG_OVERLAY_FS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_OVERLAY_FS=y."
grep -Eq '^CONFIG_DEVTMPFS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_DEVTMPFS=y."

INIT="$ROOTFS/usr/lib/systemd/systemd"
[[ -x "$INIT" ]] || INIT="$ROOTFS/lib/systemd/systemd"
[[ -x "$INIT" ]] || die "Rootfs is not a complete systemd installation (/usr/lib/systemd/systemd missing)."
[[ -x "$ROOTFS/usr/bin/apt-get" && -x "$ROOTFS/usr/bin/dpkg" ]] || die "Rootfs must contain native apt-get and dpkg."
readelf -h "$ROOTFS/usr/bin/apt-get" | grep -Eq 'Machine:.*(X86-64|Advanced Micro Devices X86-64)' || die "apt-get is not x86_64 ELF."

rm -rf "$WORK"
mkdir -p "$WORK/iso/boot/grub" "$WORK/initramfs/bin" "$WORK/initramfs/dev" "$WORK/initramfs/proc" "$WORK/initramfs/sys" "$WORK/initramfs/run"
install -m 0755 "$BUSYBOX_STATIC" "$WORK/initramfs/bin/busybox"
for app in sh mount switch_root sleep; do ln -s busybox "$WORK/initramfs/bin/$app"; done

cat > "$WORK/initramfs/init" <<'INIT'
#!/bin/busybox sh
set -eu
PATH=/bin
export PATH
mount -t devtmpfs devtmpfs /dev
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mkdir -p /cdrom /lower /cow /newroot
i=0
while [ ! -b /dev/sr0 ] && [ "$i" -lt 20 ]; do sleep 1; i=$((i+1)); done
[ -b /dev/sr0 ] || { echo "GLITCH//CORE: CD-ROM device not found"; exec sh; }
i=0
until mount -t iso9660 -o ro /dev/sr0 /cdrom 2>/dev/null; do
  i=$((i+1)); [ "$i" -lt 20 ] || { echo "GLITCH//CORE: cannot mount installation media"; exec sh; }; sleep 1
done
mount -t squashfs -o ro /cdrom/boot/rootfs.squashfs /lower
mount -t tmpfs -o mode=0755 tmpfs /cow
mkdir -p /cow/upper /cow/work
mount -t overlay overlay -o lowerdir=/lower,upperdir=/cow/upper,workdir=/cow/work /newroot
mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run
mount --move /dev /newroot/dev
mount --move /proc /newroot/proc
mount --move /sys /newroot/sys
mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /newroot/run
exec switch_root /newroot /sbin/init
INIT
chmod 0755 "$WORK/init"
(
  cd "$WORK/initramfs"
  find . -print0 | cpio --null -o --format=newc 2>/dev/null | gzip -9
) > "$WORK/initramfs.cpio.gz"

mksquashfs "$ROOTFS" "$WORK/iso/boot/rootfs.squashfs" -noappend -comp xz -b 1M
install -m 0644 "$KERNEL_IMAGE" "$WORK/iso/boot/vmlinuz"
install -m 0644 "$WORK/initramfs.cpio.gz" "$WORK/iso/boot/initramfs.cpio.gz"
cat > "$WORK/iso/boot/grub/grub.cfg" <<'GRUB'
set timeout=5
set default=0
menuentry "GLITCH//CORE x86_64 (LFS systemd)" {
  linux /boot/vmlinuz console=tty0 root=live:CDLABEL=GLITCHCORE ro
  initrd /boot/initramfs.cpio.gz
}
GRUB

mkdir -p "$(dirname "$OUT")"
grub-mkrescue -o "$OUT" "$WORK/iso"
[[ -s "$OUT" ]] || die "ISO output was not created."
echo "Created: $OUT"
ls -lh "$OUT"
 "$KERNEL_CONFIG" || die "Kernel needs CONFIG_OVERLAY_FS=y."
grep -Eq '^CONFIG_DEVTMPFS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_DEVTMPFS=y."

INIT="$ROOTFS/usr/lib/systemd/systemd"
[[ -x "$INIT" ]] || INIT="$ROOTFS/lib/systemd/systemd"
[[ -x "$INIT" ]] || die "Rootfs is not a complete systemd installation (/usr/lib/systemd/systemd missing)."
[[ -x "$ROOTFS/usr/bin/apt-get" && -x "$ROOTFS/usr/bin/dpkg" ]] || die "Rootfs must contain native apt-get and dpkg."
readelf -h "$ROOTFS/usr/bin/apt-get" | grep -Eq 'Machine:.*(X86-64|Advanced Micro Devices X86-64)' || die "apt-get is not x86_64 ELF."

rm -rf "$WORK"
mkdir -p "$WORK/iso/boot/grub" "$WORK/initramfs/bin" "$WORK/initramfs/dev" "$WORK/initramfs/proc" "$WORK/initramfs/sys" "$WORK/initramfs/run"
install -m 0755 "$BUSYBOX_STATIC" "$WORK/initramfs/bin/busybox"
for app in sh mount switch_root sleep; do ln -s busybox "$WORK/initramfs/bin/$app"; done

cat > "$WORK/initramfs/init" <<'INIT'
#!/bin/busybox sh
set -eu
PATH=/bin
export PATH
mount -t devtmpfs devtmpfs /dev
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mkdir -p /cdrom /lower /cow /newroot
i=0
while [ ! -b /dev/sr0 ] && [ "$i" -lt 20 ]; do sleep 1; i=$((i+1)); done
[ -b /dev/sr0 ] || { echo "GLITCH//CORE: CD-ROM device not found"; exec sh; }
i=0
until mount -t iso9660 -o ro /dev/sr0 /cdrom 2>/dev/null; do
  i=$((i+1)); [ "$i" -lt 20 ] || { echo "GLITCH//CORE: cannot mount installation media"; exec sh; }; sleep 1
done
mount -t squashfs -o ro /cdrom/boot/rootfs.squashfs /lower
mount -t tmpfs -o mode=0755 tmpfs /cow
mkdir -p /cow/upper /cow/work
mount -t overlay overlay -o lowerdir=/lower,upperdir=/cow/upper,workdir=/cow/work /newroot
mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run
mount --move /dev /newroot/dev
mount --move /proc /newroot/proc
mount --move /sys /newroot/sys
mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /newroot/run
exec switch_root /newroot /sbin/init
INIT
chmod 0755 "$WORK/init"
(
  cd "$WORK/initramfs"
  find . -print0 | cpio --null -o --format=newc 2>/dev/null | gzip -9
) > "$WORK/initramfs.cpio.gz"

mksquashfs "$ROOTFS" "$WORK/iso/boot/rootfs.squashfs" -noappend -comp xz -b 1M
install -m 0644 "$KERNEL_IMAGE" "$WORK/iso/boot/vmlinuz"
install -m 0644 "$WORK/initramfs.cpio.gz" "$WORK/iso/boot/initramfs.cpio.gz"
cat > "$WORK/iso/boot/grub/grub.cfg" <<'GRUB'
set timeout=5
set default=0
menuentry "GLITCH//CORE x86_64 (LFS systemd)" {
  linux /boot/vmlinuz console=tty0 root=live:CDLABEL=GLITCHCORE ro
  initrd /boot/initramfs.cpio.gz
}
GRUB

mkdir -p "$(dirname "$OUT")"
grub-mkrescue -o "$OUT" "$WORK/iso"
[[ -s "$OUT" ]] || die "ISO output was not created."
echo "Created: $OUT"
ls -lh "$OUT"
 "$KERNEL_CONFIG" || die "Kernel needs CONFIG_BLK_DEV_SR=y."
grep -Eq '^CONFIG_OVERLAY_FS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_OVERLAY_FS=y."
grep -Eq '^CONFIG_DEVTMPFS=y$' "$KERNEL_CONFIG" || die "Kernel needs CONFIG_DEVTMPFS=y."

INIT="$ROOTFS/usr/lib/systemd/systemd"
[[ -x "$INIT" ]] || INIT="$ROOTFS/lib/systemd/systemd"
[[ -x "$INIT" ]] || die "Rootfs is not a complete systemd installation (/usr/lib/systemd/systemd missing)."
[[ -x "$ROOTFS/usr/bin/apt-get" && -x "$ROOTFS/usr/bin/dpkg" ]] || die "Rootfs must contain native apt-get and dpkg."
readelf -h "$ROOTFS/usr/bin/apt-get" | grep -Eq 'Machine:.*(X86-64|Advanced Micro Devices X86-64)' || die "apt-get is not x86_64 ELF."

rm -rf "$WORK"
mkdir -p "$WORK/iso/boot/grub" "$WORK/initramfs/bin" "$WORK/initramfs/dev" "$WORK/initramfs/proc" "$WORK/initramfs/sys" "$WORK/initramfs/run"
install -m 0755 "$BUSYBOX_STATIC" "$WORK/initramfs/bin/busybox"
for app in sh mount switch_root sleep; do ln -s busybox "$WORK/initramfs/bin/$app"; done

cat > "$WORK/initramfs/init" <<'INIT'
#!/bin/busybox sh
set -eu
PATH=/bin
export PATH
mount -t devtmpfs devtmpfs /dev
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mkdir -p /cdrom /lower /cow /newroot
i=0
while [ ! -b /dev/sr0 ] && [ "$i" -lt 20 ]; do sleep 1; i=$((i+1)); done
[ -b /dev/sr0 ] || { echo "GLITCH//CORE: CD-ROM device not found"; exec sh; }
i=0
until mount -t iso9660 -o ro /dev/sr0 /cdrom 2>/dev/null; do
  i=$((i+1)); [ "$i" -lt 20 ] || { echo "GLITCH//CORE: cannot mount installation media"; exec sh; }; sleep 1
done
mount -t squashfs -o ro /cdrom/boot/rootfs.squashfs /lower
mount -t tmpfs -o mode=0755 tmpfs /cow
mkdir -p /cow/upper /cow/work
mount -t overlay overlay -o lowerdir=/lower,upperdir=/cow/upper,workdir=/cow/work /newroot
mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run
mount --move /dev /newroot/dev
mount --move /proc /newroot/proc
mount --move /sys /newroot/sys
mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /newroot/run
exec switch_root /newroot /sbin/init
INIT
chmod 0755 "$WORK/init"
(
  cd "$WORK/initramfs"
  find . -print0 | cpio --null -o --format=newc 2>/dev/null | gzip -9
) > "$WORK/initramfs.cpio.gz"

mksquashfs "$ROOTFS" "$WORK/iso/boot/rootfs.squashfs" -noappend -comp xz -b 1M
install -m 0644 "$KERNEL_IMAGE" "$WORK/iso/boot/vmlinuz"
install -m 0644 "$WORK/initramfs.cpio.gz" "$WORK/iso/boot/initramfs.cpio.gz"
cat > "$WORK/iso/boot/grub/grub.cfg" <<'GRUB'
set timeout=5
set default=0
menuentry "GLITCH//CORE x86_64 (LFS systemd)" {
  linux /boot/vmlinuz console=tty0 root=live:CDLABEL=GLITCHCORE ro
  initrd /boot/initramfs.cpio.gz
}
GRUB

mkdir -p "$(dirname "$OUT")"
grub-mkrescue -o "$OUT" "$WORK/iso"
[[ -s "$OUT" ]] || die "ISO output was not created."
echo "Created: $OUT"
ls -lh "$OUT"
