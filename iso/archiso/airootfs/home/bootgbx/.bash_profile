if [[ "$(tty 2>/dev/null)" == "/dev/tty1" ]]; then
    export BOOTGBX_DATA_DIR="/run/archiso/cowspace/bootgbx-data"
    export BOOTGBX_EMULATOR="mgba"
    export BOOTGBX_COMPOSITOR="cage"
    export SDL_AUDIODRIVER="alsa"
    /usr/local/bin/bootGBX-tui
fi
