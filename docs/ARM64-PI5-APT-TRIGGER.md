# GLITCH//CORE Raspberry Pi 5 ARM64 APT build trigger

This file intentionally triggers `.github/workflows/arm64-pi5-apt.yml` on the Pi 5 feature branch. The workflow reuses the verified generic AArch64 Chapter 8 dpkg checkpoint from the legacy ARM64 build and rebuilds APT 3.0.4 on the Pi 5 development branch.

APT workflow file is now present on this branch; this commit triggers the Pi 5-native APT rebuild.

Trigger path aligned with the Pi 5 workflow.


<!-- CI retrigger 2026-12-26: verify the existing Pi 5-native APT/dpkg checkpoint without invoking the legacy Pi 4 bootstrap -->
