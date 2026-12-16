#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET_INPUT="${1:-}"
ARCH_INPUT="${2:-}"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ -n "$TARGET_INPUT" ]] || fail "Usage: $0 /absolute/path/to/LFS-rootfs [amd64|arm64]"
[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" ]] || fail "Target must be an existing absolute directory."
TARGET="$(realpath -e "$TARGET_INPUT")"
[[ "$TARGET" != "/" ]] || fail "Refusing to modify host root."
[[ -d "$TARGET/etc" && -d "$TARGET/usr" ]] || fail "Target does not look like an LFS rootfs."

# Determine APT's architecture from the target rootfs, never from the build
# runner. An explicit override is useful for isolated fixture tests.
if [[ -n "$ARCH_INPUT" ]]; then
  TARGET_ARCH="$ARCH_INPUT"
elif [[ -e "$TARGET/usr/lib/ld-linux-aarch64.so.1" ]]; then
  TARGET_ARCH=arm64
elif [[ -e "$TARGET/usr/lib/ld-linux-x86-64.so.2" ]]; then
  TARGET_ARCH=amd64
else
  fail "Cannot infer target architecture: expected the AArch64 or x86_64 glibc loader in /usr/lib."
fi
case "$TARGET_ARCH" in
  amd64|arm64) ;;
  *) fail "Unsupported target APT architecture: $TARGET_ARCH" ;;
esac

# Never follow target-internal symlinks while writing configuration.
for relative in \
  etc etc/apt etc/apt/sources.list.d etc/apt/trusted.gpg.d \
  var var/lib var/lib/dpkg var/lib/apt var/lib/apt/lists var/lib/apt/lists/partial \
  var/cache var/cache/apt var/cache/apt/archives var/cache/apt/archives/partial \
  etc/apt/apt.conf etc/apt/sources.list var/lib/dpkg/status; do
  [[ ! -L "$TARGET/$relative" ]] || fail "Refusing symlink in target configuration path: $relative"
done
for bin in usr/bin/dpkg usr/bin/dpkg-deb usr/bin/apt-get usr/bin/apt-cache; do
  [[ -x "$TARGET/$bin" ]] || fail "Required native target executable missing: $bin"
done

install -d -m 0755 "$TARGET/etc/apt"
tmp_conf="$(mktemp)"
trap 'rm -f "$tmp_conf"' EXIT
sed "s/@APT_ARCH@/$TARGET_ARCH/g" "$ROOT/config/apt/apt.conf" > "$tmp_conf"
grep -Fqx "APT::Architecture \"$TARGET_ARCH\";" "$tmp_conf" || fail "Generated APT architecture configuration is invalid."
if grep -Fq '@APT_ARCH@' "$tmp_conf"; then fail "Unexpanded APT architecture placeholder."; fi
install -m 0644 "$tmp_conf" "$TARGET/etc/apt/apt.conf"
install -D -m 0644 "$ROOT/config/apt/sources.list" "$TARGET/etc/apt/sources.list"
install -d -m 0755 "$TARGET/etc/apt/sources.list.d" "$TARGET/etc/apt/trusted.gpg.d" \
  "$TARGET/var/lib/dpkg" "$TARGET/var/lib/apt/lists/partial" \
  "$TARGET/var/cache/apt/archives/partial"
if [[ ! -e "$TARGET/var/lib/dpkg/status" ]]; then
  install -m 0644 /dev/null "$TARGET/var/lib/dpkg/status"
fi
echo "APT/dpkg configuration initialized in: $TARGET"
echo "Target architecture: $TARGET_ARCH"
echo "No repository is enabled; install and verify the GLITCH//CORE archive key before adding a source."
echo "This configures the target only; it does not copy host binaries or claim package operations have passed."
