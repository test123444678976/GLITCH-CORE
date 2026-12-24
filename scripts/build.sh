#!/usr/bin/env bash
set -Eeuo pipefail

# Production/test ISO entry point: package a completed x86_64 LFS desktop rootfs.
# The historical BusyBox-only prototype remains available as scripts/build-rescue.sh.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
exec bash "$ROOT/scripts/image/build-x86_64-iso.sh" "$@"
