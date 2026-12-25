# GLITCH//CORE — Raspberry Pi 5 first-boot checklist

This checklist is for the first physical test of the **console-first** image.
It does not assume that LXQt, Wi-Fi firmware, Bluetooth, audio, or a signed
APT repository are already complete.

## Before writing the SD card

- Back up the SD card first: writing the image overwrites its contents.
- Verify the downloaded image SHA-256 against the accompanying
  `.sha256` file.
- Use a reliable SD-card reader and write the image to the intended card.
- Safely eject the card after writing.
- Connect a keyboard and either HDMI display or a supported serial console.
- Connect Ethernet for the first network test if available.

## First boot — console and root filesystem

After login, run:

```sh
uname -m
uname -r
getconf PAGE_SIZE
cat /proc/cmdline
findmnt /
lsblk -f
systemctl is-system-running
systemctl --failed
```

Expected first milestones:

- `uname -m` reports `aarch64`.
- `getconf PAGE_SIZE` reports `4096` for the initial 4 KiB kernel build.
- The kernel release includes the GLITCH//CORE Pi 5 suffix.
- The root filesystem is mounted from the SD-card ext4 partition.
- systemd reaches a usable console login.

## Pi 5 hardware checks

Run the following to collect basic device visibility:

```sh
ip -br link
lsusb
lspci -nn
rfkill list
dmesg --level=err,warn
journalctl -b -p err --no-pager
```

Check independently:

- USB devices and keyboard input.
- Ethernet link and DHCP.
- Wi-Fi device detection and firmware availability.
- Bluetooth controller detection.
- HDMI display output.
- Audio device detection and playback, once ALSA and the matching kernel drivers are installed.
- GPIO and temperature sensor visibility.

Do not mark a feature as working merely because its driver module exists; test the actual device.

## APT/dpkg checkpoint

The first image contains native ARM64 APT and dpkg. Check their command-line versions:

```sh
apt-get --version
dpkg --version
```

The initial image intentionally has no live GLITCH//CORE repository configured.
Do not run `apt update` until the repository signing key and signed Release
metadata have been published and verified.

## Save a first-boot report

Capture the command output and the boot journal before changing configuration.
Record the image SHA-256, kernel release, page size, board model, and any missing
devices. This lets the next kernel/firmware iteration be compared against the
same baseline.

## Release boundary

A successful CI image build is not proof of a successful physical boot. The
first release gate is a stable systemd console login. LXQt, Mesa acceleration,
audio, signed repository updates, and installer work remain separate gates.
