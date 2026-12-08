#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
GUI_DIR="${BOOTGBX_GUI_DIR:-$ROOT_DIR/../../rust/bootGBX-gui}"
BUILDER_IMAGE="${BOOTGBX_BUILDER_IMAGE:-bootgbx-archiso-builder:latest}"
mkdir -p "$ROOT_DIR/iso/cache/pacman"

command -v docker >/dev/null || {
    echo "Docker is required to build the ISO." >&2
    exit 1
}
[[ -f "$GUI_DIR/Cargo.toml" ]] || {
    echo "GUI source not found at $GUI_DIR. Set BOOTGBX_GUI_DIR to its checkout." >&2
    exit 1
}

# Recompile the launcher package for every ISO build while retaining dependency
# artifacts. The build container only needs archiso, not a second Rust toolchain.
cargo clean --manifest-path "$GUI_DIR/Cargo.toml" -p bootgbx-gui
cargo build --release --locked --manifest-path "$GUI_DIR/Cargo.toml"
GUI_BIN="$GUI_DIR/target/release/bootGBX-gui"
[[ -x "$GUI_BIN" ]] || {
    echo "Expected launcher binary not found at $GUI_BIN." >&2
    exit 1
}

# Cache Archiso and GRUB in a builder image instead of reinstalling them for
# every ISO build. The small Docker context excludes the build and package caches.
docker build \
    --tag "$BUILDER_IMAGE" \
    --file "$ROOT_DIR/iso/Dockerfile.builder" \
    "$ROOT_DIR/iso"

docker run --rm --privileged \
    -e HOST_UID="$(id -u)" \
    -e HOST_GID="$(id -g)" \
    -v "$ROOT_DIR:/work" \
    -v "$ROOT_DIR/iso/cache/pacman:/var/cache/pacman/pkg" \
    -v "$GUI_BIN:/tmp/bootGBX-gui:ro" \
    "$BUILDER_IMAGE" \
    bash -euo pipefail -c '
        profile=/work/iso/build/profile
        rm -rf "$profile"
        mkdir -p "$profile"
        cp -a /usr/share/archiso/configs/baseline/. "$profile/"
        cp -a /work/iso/archiso/airootfs/. "$profile/airootfs/"
        cp /work/iso/archiso/packages.x86_64 "$profile/packages.x86_64"
        for boot_config in \
            "$profile/grub/grub.cfg" \
            "$profile/grub/loopback.cfg" \
            "$profile/efiboot/loader/entries/01-archiso-linux.conf" \
            "$profile/syslinux/syslinux-linux.cfg"; do
            if [[ -f "$boot_config" ]]; then
                sed -i "s|archisobasedir=%INSTALL_DIR%|archisobasedir=%INSTALL_DIR% cow_label=BOOTGBX-DATA cow_directory=bootgbx-%ARCHISO_UUID%/%ARCH%|g" "$boot_config"
            fi
        done
        install -D -m 0755 /tmp/bootGBX-gui \
            "$profile/airootfs/usr/local/bin/bootGBX-gui"
        gcc -O2 -Wall -Wextra -Werror \
            "$profile/airootfs/usr/local/src/bootgbx-escape-listener.c" \
            -o "$profile/airootfs/usr/local/bin/bootgbx-escape-listener"
        mkdir -p "$profile/airootfs/etc/systemd/system/multi-user.target.wants"
        ln -sf ../bootgbx-escape-listener.service \
            "$profile/airootfs/etc/systemd/system/multi-user.target.wants/bootgbx-escape-listener.service"

        profiledef="$profile/profiledef.sh"
        sed -i \
            -e "s|^iso_name=.*|iso_name=\"bootgbx\"|" \
            -e "s|^iso_label=.*|iso_label=\"BOOTGBX\"|" \
            -e "s|^iso_publisher=.*|iso_publisher=\"BootGBX\"|" \
            -e "s|^iso_application=.*|iso_application=\"BootGBX live GBA system\"|" \
            -e "s|^iso_version=.*|iso_version=\"$(date -u +%Y%m%d)\"|" \
            -e "s|^airootfs_image_tool_options=.*|airootfs_image_tool_options=(-zlz4 -E ztailpacking)|" \
            "$profiledef"

        if grep -q "^kernel_params_x86_64=" "$profiledef"; then
            sed -i "s|^kernel_params_x86_64=.*|kernel_params_x86_64=\"cow_label=BOOTGBX-DATA\"|" "$profiledef"
        else
            sed -i "2i kernel_params_x86_64=\"cow_label=BOOTGBX-DATA\"" "$profiledef"
        fi

        # Archiso normalizes custom rootfs file modes unless they are listed here.
        sed -i "/^file_permissions=(/a\\  [\\\"/usr/local/bin/bootGBX-gui\\\"]=\\\"0:0:755\\\"\\n  [\\\"/usr/local/bin/bootgbx-escape-listener\\\"]=\\\"0:0:755\\\"" "$profiledef"

        rm -rf /work/iso/build/out /work/iso/build/work
        mkdir -p /work/iso/build/out /work/iso/build/work
        mkarchiso -w /work/iso/build/work -o /work/iso/build/out "$profile"
        chown "$HOST_UID:$HOST_GID" /work/iso/build/out/*.iso
        echo "BootGBX ISO created under /work/iso/build/out/"
    '
