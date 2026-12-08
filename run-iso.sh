#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ISO_DIR="$ROOT_DIR/iso/build/out"
DATA_DISK="${BOOTGBX_DATA_DISK:-$ROOT_DIR/iso/cache/bootgbx-data.img}"
DATA_LABEL="BOOTGBX-DATA"

command -v qemu-system-x86_64 >/dev/null || {
    echo "qemu-system-x86_64 is required to run BootGBX." >&2
    exit 1
}
command -v qemu-img >/dev/null || {
    echo "qemu-img is required to create the persistence disk." >&2
    exit 1
}
command -v blkid >/dev/null || {
    echo "blkid is required to verify the persistence disk label." >&2
    exit 1
}

ISO_PATH="${BOOTGBX_ISO:-}"
if [[ -z "$ISO_PATH" ]]; then
    ISO_PATH="$(find "$ISO_DIR" -maxdepth 1 -type f -name 'bootgbx-*-x86_64.iso' \
        -printf '%T@ %p\n' 2>/dev/null | sort -nr | sed -n '1s/^[^ ]* //p')"
fi
[[ -n "$ISO_PATH" && -f "$ISO_PATH" ]] || {
    echo "No BootGBX ISO found in $ISO_DIR. Build it first or set BOOTGBX_ISO." >&2
    exit 1
}

mkdir -p "$(dirname -- "$DATA_DISK")"
if [[ ! -e "$DATA_DISK" ]]; then
    command -v mkfs.ext4 >/dev/null || {
        echo "mkfs.ext4 is required to initialize the persistence disk." >&2
        exit 1
    }
    TEMP_DISK="$DATA_DISK.tmp.$$"
    trap 'rm -f -- "$TEMP_DISK"' EXIT
    qemu-img create -f raw "$TEMP_DISK" "${BOOTGBX_DATA_SIZE:-1G}"
    mkfs.ext4 -F -L "$DATA_LABEL" "$TEMP_DISK"
    mv -- "$TEMP_DISK" "$DATA_DISK"
    trap - EXIT
fi

FOUND_LABEL="$(blkid -s LABEL -o value "$DATA_DISK" 2>/dev/null || true)"
if [[ "$FOUND_LABEL" != "$DATA_LABEL" ]]; then
    echo "Persistence disk $DATA_DISK has label '${FOUND_LABEL:-none}', expected '$DATA_LABEL'." >&2
    echo "Set BOOTGBX_DATA_DISK to a raw ext4 disk labeled $DATA_LABEL." >&2
    exit 1
fi

if [[ -r /dev/kvm && -w /dev/kvm ]]; then
    ACCEL=kvm
    CPU=host
else
    ACCEL=tcg
    CPU=max
fi

AUDIO_BACKEND="${BOOTGBX_AUDIO_BACKEND:-pipewire}"
AUDIO_ARGS=(
    -audiodev "$AUDIO_BACKEND,id=bootgbx-audio"
    -device intel-hda
    -device hda-duplex,audiodev=bootgbx-audio
)
QEMU_GPU="${BOOTGBX_QEMU_GPU:-virtio-vga}"

echo "BootGBX ISO: $ISO_PATH"
echo "Persistence disk: $DATA_DISK ($DATA_LABEL)"
echo "Audio backend: $AUDIO_BACKEND"
echo "QEMU GPU: $QEMU_GPU"
exec qemu-system-x86_64 \
    -name BootGBX \
    -machine "q35,accel=$ACCEL" \
    -cpu "$CPU" \
    -m "${BOOTGBX_RAM:-4096}" \
    -smp "${BOOTGBX_CPUS:-4}" \
    -cdrom "$ISO_PATH" \
    -drive "file=$DATA_DISK,format=raw,if=virtio" \
    -boot order=d \
    -device "$QEMU_GPU" \
    -display "${BOOTGBX_DISPLAY:-gtk,gl=off}" \
    -nic user,model=virtio-net-pci \
    "${AUDIO_ARGS[@]}" \
    "$@"
