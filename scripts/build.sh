#!/usr/bin/env bash
set -Eeuo pipefail

# Raspberry Pi 4B image entry point. This creates an SD-card .img, not an ISO.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
exec bash "$ROOT/scripts/image/build-rpi4-arm64-image.sh" "$@"
