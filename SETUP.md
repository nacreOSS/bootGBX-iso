# BootGBX USB setup

This guide writes the BootGBX ISO to a USB drive and creates a separate writable partition for games and saves. Writing the ISO erases the USB, so identify the whole USB device carefully before running the write command.

## 1. Build the ISO

From the repository directory, build the latest image:

```sh
./iso/build-iso.sh
```

The ISO is written to `iso/build/out/`. It is about 1.5 GiB, so an 8 GiB or larger USB drive leaves room for games and saves.

## 2. Identify the USB drive

Plug in the USB drive and list devices:

```sh
lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS
```

Set `USB` to the whole device, such as `/dev/sdX` or `/dev/nvme1n1`. Do not use a partition name such as `/dev/sdX1`. Check the size and model, then unmount any mounted partitions on that USB before continuing.

Set the ISO and device paths in your shell. The first command finds the newest image; replace `/dev/sdX` with the whole device you identified:

```sh
ISO=$(find "$PWD/iso/build/out" -maxdepth 1 -type f -name 'bootgbx-*-x86_64.iso' -printf '%T@ %p\n' | sort -nr | sed -n '1s/^[^ ]* //p')
USB=/dev/sdX
```

## 3. Write the ISO

This writes the image to the whole USB device and erases its existing contents:

```sh
sudo dd if="$ISO" of="$USB" bs=4M status=progress conv=fsync
```

Wait for `dd` to finish before removing the drive.

## 4. Create the writable data partition

The ISO contains the boot partitions at the beginning of the USB. Create a new partition in the remaining space. These commands start it one MiB after the end of the ISO image and use the rest of the drive:

```sh
ISO_BYTES=$(stat -c '%s' "$ISO")
DATA_START_MIB=$(( (ISO_BYTES + 1048575) / 1048576 + 1 ))
sudo partprobe "$USB"
sudo parted --script --align optimal "$USB" mkpart primary ext4 "${DATA_START_MIB}MiB" 100%
sudo partprobe "$USB"
```

Find the new partition in the device list:

```sh
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS "$USB"
```

It will usually be partition 3, for example `/dev/sdX3` or `/dev/nvme1n1p3`. Set `DATA_PART` to the new partition, not the USB device:

```sh
DATA_PART=/dev/sdX3
```

## 5. Format and add games

Format the new partition as ext4 with the label BootGBX uses to find persistent storage:

```sh
sudo mkfs.ext4 -F -L BOOTGBX-DATA "$DATA_PART"
sudo mkdir -p /mnt/bootgbx-data
sudo mount "$DATA_PART" /mnt/bootgbx-data
sudo mkdir -p /mnt/bootgbx-data/bootgbx-data/games
sudo mkdir -p /mnt/bootgbx-data/bootgbx-data/saves
sudo chown -R 1000:1000 /mnt/bootgbx-data/bootgbx-data
```

Copy GBA files you have the right to use into the `games` directory. For example:

```sh
cp -av "$HOME/Games/roms/gba/." /mnt/bootgbx-data/bootgbx-data/games/
```

Then flush writes and unmount the data partition:

```sh
sync
sudo umount /mnt/bootgbx-data
```

## 6. Boot BootGBX

Use your computer's boot menu to select the USB drive. BootGBX starts the controller, mouse, and keyboard friendly GUI automatically inside Cage on tty1. The library scans `bootgbx-data/games/`; saves and per-game playtime are stored under `bootgbx-data/saves/` and persist on the USB between boots. Playtime is checkpointed while a game runs and saved again when it closes.

Use the controller's left/right triggers to move between library pages; Page Up/Down does the same on a keyboard.

When a game is running, press Escape or hold the controller’s Start + Select buttons to close mGBA and return to the launcher.

## Add games later

Mount the `BOOTGBX-DATA` partition from another Linux system and copy `.gba` files into `bootgbx-data/games/`. Keep the directory structure and label intact so BootGBX can find the library and saves at startup.
