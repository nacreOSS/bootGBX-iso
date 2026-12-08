# BootGBX ISO

Arch-based bootable USB image for the `bootGBX-gui` launcher. This ISO customizes Archiso's official `baseline` profile, boots on x86-64 BIOS/UEFI systems, autologs into a raw TTY, and starts the pixel-art launcher inside Cage. Games open in fullscreen SDL mGBA. The launcher tracks cumulative playtime per game and stores it alongside the game save metadata on the writable data partition.

## Build

The build uses Docker so the host does not need Archiso or root-level package changes. The script recompiles the sibling GUI with the host Rust toolchain, assembles the ISO in an Arch container, and writes output to `iso/build/out/`. It retains downloaded packages in `iso/cache/pacman/` and caches the Archiso builder image for later builds. The live filesystem uses fast LZ4 compression to reduce image build time; this can make the ISO larger than an LZMA build.

```sh
./iso/build-iso.sh
```

To point at a different checkout of the GUI:

```sh
BOOTGBX_GUI_DIR=/path/to/bootGBX-gui ./iso/build-iso.sh
```

Requirements: Docker with permission to run privileged containers, network access to Arch package mirrors, and enough free space for the package cache and ISO build. The Arch image tracks current repositories, so rebuilding later may include newer packages.

To refresh the cached Archiso builder after updating the Arch base image, run `docker pull archlinux:base-devel` followed by `docker build --pull --no-cache -f iso/Dockerfile.builder -t bootgbx-archiso-builder:latest iso/`.

## Run in QEMU

```sh
./run-iso.sh
```

The script boots the newest ISO and attaches `iso/cache/bootgbx-data.img`, a sparse 1 GiB ext4 disk labeled `BOOTGBX-DATA`. It creates that disk on first run. QEMU needs KVM access for acceleration; it falls back to TCG when KVM is unavailable. It defaults to VirtIO VGA without host GL and exposes an Intel HDA sound card to the guest, with QEMU's PipeWire backend by default. Override the defaults with `BOOTGBX_ISO`, `BOOTGBX_DATA_DISK`, `BOOTGBX_DATA_SIZE`, `BOOTGBX_RAM`, `BOOTGBX_CPUS`, `BOOTGBX_DISPLAY`, `BOOTGBX_QEMU_GPU`, or `BOOTGBX_AUDIO_BACKEND` (`pa`, `pipewire`, `alsa`, or `none`).

For USB partitioning, installing the image, and copying games, see [SETUP.md](SETUP.md).

## Persistent USB data

The boot entry passes `cow_label=BOOTGBX-DATA` to Archiso and gives each ISO build a unique overlay directory to avoid stale OverlayFS metadata when the base image changes. The USB needs an additional writable partition with the label `BOOTGBX-DATA`. Games and saves live in `bootgbx-data/` at the root of that partition, separate from the per-image system overlay, so rebuilds preserve them. This build script only creates an ISO; it does not repartition or write a USB device.

## Current image contents

- Arch Linux kernel and Archiso boot support for BIOS and UEFI.
- `cage` hosts the fullscreen `bootGBX-gui` launcher and mGBA as Wayland clients.
- A lightweight input listener sends `SIGTERM` to mGBA when Escape is pressed; it does not grab the key, and SDL turns the signal into a normal quit event.
- `mgba-sdl` (provides the `mgba` executable), libdrm, Mesa Intel/AMD graphics drivers, ALSA utilities, and NetworkManager.
- SDL uses its Wayland video backend for mGBA; ALSA handles guest audio.
- `bootGBX-gui` installed at `/usr/local/bin/bootGBX-gui`; the library shows saves and cumulative playtime per game, with LT/RT triggers for page navigation.
- A `bootgbx` live user autologged into tty1. Cage starts from that login session; if the GUI closes, tty1 autologs and starts it again.
- No game ROMs are bundled.
