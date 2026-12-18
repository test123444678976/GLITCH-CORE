#!/usr/bin/env bash
# CI fixture suite is executed on a native ubuntu-24.04-arm runner.
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PREPARE="$ROOT/scripts/lfs/prepare-arm64-chroot-rootfs.sh"
BUILDER="$ROOT/scripts/lfs/build-arm64-toolchain-chapter7.sh"
LOCK="$ROOT/config/lfs-toolchain.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$(uname -s)" == Linux && "$(uname -m)" == aarch64 ]] || fail "Run ARM64 Chapter 7 tests on a native AArch64 Linux runner."
[[ "$(id -u)" -eq 0 ]] || fail "Run ARM64 Chapter 7 fixture tests as root."
bash -n "$PREPARE" || fail "ARM64 chroot preparation script has invalid syntax."
bash -n "$BUILDER" || fail "ARM64 Chapter 7 builder has invalid syntax."
for required in \
  'LFS_TGT=aarch64-lfs-linux-gnu' \
  'uname -m)" == aarch64' \
  'ld-linux-aarch64.so.1' \
  'Machine:.*AArch64' \
  'target="$(/usr/bin/gcc -dumpmachine)"' \
  '.glitchcore-chapter6-complete' \
  '.glitchcore-chroot-ready'; do
  grep -Fq -- "$required" "$PREPARE" || fail "Missing ARM64 chroot safeguard: $required"
done
if grep -Fq 'ld-linux-x86-64.so.2' "$PREPARE" || grep -Fq 'x86_64-lfs-linux-gnu' "$PREPARE"; then
  fail "ARM64 chroot bootstrap contains an x86_64 loader or target."
fi
grep -Fq 'test-arm64-toolchain-chapter7.sh' "$ROOT/.github/workflows/arm64-pi4-chapter7.yml" || fail "Chapter 7 workflow does not run its regression suite."
grep -Fq 'normalize-arm64-libstdcxx-libdir.sh "$LFS"' "$ROOT/.github/workflows/arm64-pi4-chapter7.yml" || fail "Chapter 7 workflow does not normalize the ARM64 runtime directory before chroot preparation."
grep -Fq "Thread model: posix" "$ROOT/.github/workflows/arm64-pi4-chapter7.yml" || fail "Chapter 7 workflow does not verify the final POSIX C++ thread runtime."
grep -Fq "std::thread worker" "$ROOT/.github/workflows/arm64-pi4-chapter7.yml" || fail "Chapter 7 workflow does not compile and run its native std::thread smoke test."
grep -Fq 'LFS_TGT=aarch64-lfs-linux-gnu' "$BUILDER" || fail "Chapter 7 builder does not select the AArch64 target."
grep -Fq 'uname -m)" == aarch64' "$BUILDER" || fail "Chapter 7 builder does not require the native AArch64 runner."
grep -Fq 'CHAPTER7_TEMPORARY_PACKAGES' "$LOCK" || fail "Chapter 7 source contract is missing."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
target="$tmp/rootfs"
mkdir -p "$target/tools" "$target/tools-aarch64" "$target/usr/bin" "$target/usr/sbin" "$target/usr/lib"
touch "$target/tools/.glitchcore-chapter6-complete"
cp -L /usr/bin/env "$target/usr/bin/env"
cp -L /bin/bash "$target/usr/bin/bash"
cp -L "$(command -v gcc)" "$target/usr/bin/gcc"
cp -L "$(command -v as)" "$target/usr/bin/as"
cp -L "$(command -v ld)" "$target/usr/bin/ld"
cp -L /usr/bin/false "$target/usr/bin/false"
cp -L /usr/bin/head "$target/usr/bin/head"
cp -L "$(command -v chroot)" "$target/usr/sbin/chroot"
cp -L /lib/ld-linux-aarch64.so.1 "$target/usr/lib/ld-linux-aarch64.so.1"
cp -L /lib/aarch64-linux-gnu/libc.so.6 "$target/usr/lib/libc.so.6"
libstdcpp="$(gcc -print-file-name=libstdc++.so.6)"
[[ -f "$libstdcpp" ]] || fail "Host ARM64 libstdc++ fixture source is missing."
cp -L "$libstdcpp" "$target/usr/lib/libstdc++.so.6"
ln -s usr/bin "$target/bin"
ln -s usr/lib "$target/lib"
ln -s usr/sbin "$target/sbin"

bash "$PREPARE" --prepare-only "$target" >/dev/null || fail "Valid ARM64 rootfs preparation fixture was rejected."
for path in etc/hosts etc/passwd etc/group var/log/btmp var/log/lastlog home/tester; do
  [[ -e "$target/$path" ]] || fail "ARM64 rootfs preparation omitted $path."
done
for binary in usr/bin/bash usr/bin/gcc usr/sbin/chroot; do
  readelf -h "$target/$binary" | grep -Eq 'Machine:.*AArch64' || fail "Fixture binary $binary is not AArch64."
done
[[ -s "$target/usr/lib/ld-linux-aarch64.so.1" ]] || fail "ARM64 dynamic loader missing."
[[ ! -e "$target/lib64" && ! -L "$target/lib64" ]] || fail "ARM64 rootfs created an x86_64 /lib64 directory."
[[ ! -e "$target/tools/.glitchcore-chroot-ready" ]] || fail "Preparation-only mode falsely marked the chroot ready."

missing_marker="$tmp/missing-marker"
cp -a "$target" "$missing_marker"
rm "$missing_marker/tools/.glitchcore-chapter6-complete"
if bash "$PREPARE" --prepare-only "$missing_marker" >/dev/null 2>&1; then
  fail "ARM64 preparation accepted a rootfs without the Chapter 6 marker."
fi
if bash "$PREPARE" --prepare-only / >/dev/null 2>&1; then
  fail "ARM64 preparation accepted the host root filesystem."
fi

# Build a source-manifest fixture to exercise the Chapter 7 preflight without
# compiling packages or mounting filesystems.
preflight="$tmp/preflight"
mkdir -p "$preflight"/{sources,tools,usr/bin,usr/sbin,usr/lib,dev/pts,dev/shm,proc,sys,run}
touch "$preflight/tools/.glitchcore-chapter6-complete" "$preflight/tools/.glitchcore-chroot-ready"
cat > "$preflight/CHAPTER-7-CHROOT-PREP-INFO.txt" <<'EOF'
LFS_BOOK=13.1-systemd
TARGET=aarch64-lfs-linux-gnu
CHROOT_SMOKE=passed
PATH=/usr/bin:/usr/sbin
CHAPTER7_TEMPORARY_PACKAGES=not-built
EOF
packages="$(awk -F= '$1=="CHAPTER7_TEMPORARY_PACKAGES"{sub(/^[^=]*=/,"");print;count++}END{if(count!=1)exit 1}' "$LOCK")"
IFS=',' read -r -a archives <<< "$packages"
[[ "${#archives[@]}" -eq 8 ]] || fail "Expected eight Chapter 7 archives."
for archive in "${archives[@]}"; do
  printf 'fixture archive: %s\n' "$archive" > "$preflight/sources/$archive"
  printf 'https://example.invalid/lfs/%s\n' "$archive" >> "$preflight/sources/wget-list"
  (cd "$preflight/sources" && md5sum -- "$archive") >> "$preflight/sources/md5sums"
done
bash "$BUILDER" --check-only "$preflight" >/dev/null || fail "Valid ARM64 Chapter 7 builder preflight was rejected."
[[ ! -e "$preflight/tools/.glitchcore-chapter7-temporary-tools-complete" ]] || fail "Check-only mode created a Chapter 7 completion marker."
echo "GLITCH//CORE Raspberry Pi 4B ARM64 Chapter 7 regression tests: OK"
