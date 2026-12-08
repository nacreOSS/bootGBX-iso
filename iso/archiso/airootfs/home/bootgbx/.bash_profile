if [[ "$(tty 2>/dev/null)" == "/dev/tty1" ]]; then
    export BOOTGBX_DATA_DIR="/run/archiso/cowspace/bootgbx-data"
    export BOOTGBX_EMULATOR="mgba"
    export SDL_AUDIODRIVER="alsa"
    exec cage -- /usr/local/bin/bootGBX-gui
fi
