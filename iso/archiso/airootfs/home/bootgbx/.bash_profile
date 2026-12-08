if [[ "$(tty 2>/dev/null)" == "/dev/tty1" ]]; then
    export BOOTGBX_DATA_DIR="/var/lib/bootgbx"
    export BOOTGBX_EMULATOR="mgba"
    /usr/local/bin/bootGBX-tui
fi
