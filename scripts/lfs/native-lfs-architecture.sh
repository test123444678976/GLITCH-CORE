#!/usr/bin/env bash
# Shared GLITCH//CORE helper for native LFS chroot build runners.
glitchcore_lfs_detect_arch() {
  local root="\${1:-}"
  [[ -n "$root" && -d "$root" && ! -L "$root" ]] || {
    echo "ERROR: Invalid LFS root for architecture detection." >&2
    return 2
  }
  if [[ -e "$root/usr/lib/ld-linux-aarch64.so.1" ]]; then
    printf '%s\n' arm64
  elif [[ -e "$root/usr/lib/ld-linux-x86-64.so.2" || -e "$root/lib64/ld-linux-x86-64.so.2" ]]; then
    printf '%s\n' amd64
  else
    echo "ERROR: Cannot identify LFS target from its dynamic loader." >&2
    return 1
  fi
}

glitchcore_lfs_triplet() {
  case "\${1:-}" in
    amd64) printf '%s\n' x86_64-lfs-linux-gnu ;;
    arm64) printf '%s\n' aarch64-lfs-linux-gnu ;;
    *) echo "ERROR: Unsupported LFS target architecture: \${1:-<empty>}" >&2; return 2 ;;
  esac
}

glitchcore_lfs_require_native_runner() {
  local arch="\${1:-}" machine
  [[ "$(uname -s)" == Linux ]] || {
    echo "ERROR: Native LFS builds require a Linux host." >&2
    return 1
  }
  machine="$(uname -m)"
  case "$arch:$machine" in
    amd64:x86_64|arm64:aarch64) return 0 ;;
    amd64:*) echo "ERROR: amd64 LFS target requires an x86_64 runner, got $machine." >&2 ;;
    arm64:*) echo "ERROR: arm64 LFS target requires a native AArch64 runner, got $machine." >&2 ;;
    *) echo "ERROR: Unsupported LFS target architecture: $arch." >&2 ;;
  esac
  return 1
}
