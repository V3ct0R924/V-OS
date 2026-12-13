#!/bin/bash
# Arranca la ISO en QEMU y saca una captura de pantalla.
set -euo pipefail
iso="$1"
captura="$2"
kvm=()
[ -w /dev/kvm ] && kvm=(-enable-kvm -cpu host)

qemu-system-x86_64 "${kvm[@]}" -m 4096 -smp 2 -cdrom "$iso" -boot d \
    -vga std -display none -monitor unix:/tmp/qemu.sock,server,nowait &
qemu=$!
trap 'kill "$qemu" 2>/dev/null || true' EXIT

orden() { echo "$1" | socat - unix-connect:/tmp/qemu.sock >/dev/null; }

sleep 15
orden "sendkey ret"
sleep 240
orden "screendump /tmp/pantalla.ppm"
sleep 5
convert /tmp/pantalla.ppm "$captura"
