# BootGBX ISO

Arch-based bootable USB image for the `bootGBX-tui` launcher. This first ISO prototype customizes Archiso's official `baseline` profile, boots on x86-64 BIOS/UEFI systems, autologs into a raw TTY, and launches the SDL mGBA frontend directly through KMS/DRM.

## Build

The build uses Docker so the host does not need Archiso or root-level package changes. Docker is only the ISO build environment: the emulator itself runs on the booted host system and accesses its DRM/KMS devices directly. The script recompiles the sibling TUI with the host Rust toolchain, assembles the ISO in an Arch container, and writes output to `iso/build/out/`. It retains downloaded packages in `iso/cache/pacman/` for later rebuilds.

```sh
./iso/build-iso.sh
```

To point at a different checkout of the TUI:

```sh
BOOTGBX_TUI_DIR=/path/to/bootGBX-tui ./iso/build-iso.sh
```

Requirements: Docker with permission to run privileged containers, network access to Arch package mirrors, and enough free space for the package cache and ISO build. The Arch image tracks current repositories, so rebuilding later may include newer packages.

## Run in QEMU

```sh
./run-iso.sh
```

The script boots the newest ISO and attaches `iso/cache/bootgbx-data.img`, a sparse 1 GiB ext4 disk labeled `BOOTGBX-DATA`. It creates that disk on first run. QEMU needs KVM access for acceleration; it falls back to TCG when KVM is unavailable. Override the defaults with `BOOTGBX_ISO`, `BOOTGBX_DATA_DISK`, `BOOTGBX_DATA_SIZE`, `BOOTGBX_RAM`, `BOOTGBX_CPUS`, or `BOOTGBX_DISPLAY`.

## Persistent USB data

The boot entry passes `cow_label=BOOTGBX-DATA` to Archiso. To preserve the live overlay, game library, saves, and settings between boots, the USB needs an additional writable partition with the label `BOOTGBX-DATA`. Without that partition, changes are temporary. This build script only creates an ISO; it does not repartition or write a USB device.

## Current image contents

- Arch Linux kernel and Archiso boot support for BIOS and UEFI.
- `mgba-sdl` (provides the `mgba` executable), libdrm, Mesa Intel/AMD graphics drivers, ALSA utilities, and NetworkManager.
- SDL selects its KMSDRM video backend when the launcher starts a game.
- `bootGBX-tui` installed at `/usr/local/bin/bootGBX-tui`.
- A `bootgbx` live user autologged into tty1. The launcher starts from that login shell; quitting returns to the shell.
- No game ROMs are bundled.
