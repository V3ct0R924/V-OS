#!/bin/bash
# Arranca la ISO en QEMU, saca capturas durante el arranque y avisa si la
# pantalla quedo negra o congelada.
#   probar.sh ISO CARPETA_DE_CAPTURAS
# Sale con 1 si el escritorio no parece haber arrancado.
set -euo pipefail
iso="$1"
salida="$2"
mkdir -p "$salida"
kvm=()
[ -w /dev/kvm ] && kvm=(-enable-kvm -cpu host)
sock=/tmp/qemu.sock

qemu-system-x86_64 "${kvm[@]}" -m 4096 -smp 2 -cdrom "$iso" -boot d \
    -vga std -display none -monitor "unix:$sock,server,nowait" &
qemu=$!
trap 'kill "$qemu" 2>/dev/null || true' EXIT

orden() { echo "$1" | socat - "unix-connect:$sock" >/dev/null; }
captura() { # nombre
    orden "screendump /tmp/pantalla.ppm"
    sleep 2
    convert /tmp/pantalla.ppm "$salida/$1.png"
}
medida() { convert "$salida/$1.png" -format '%[fx:mean] %[fx:standard_deviation]' info:; }

sleep 20
captura 00-menu
orden "sendkey ret"

# Una captura por minuto: se ve como va el arranque.
for minuto in 1 2; do
    sleep 60
    captura "0$minuto-arranque"
done

# Super abre el menu de aplicaciones (si el escritorio esta vivo, cambia la pantalla).
orden "sendkey meta_l"
sleep 8
captura 03-menu-abierto
orden "sendkey esc"

# Cuatro minutos mas: sirve para ver si se bloquea o se congela.
for minuto in 4 5 6 7; do
    sleep 60
    captura "0$minuto-despues"
done

# Abre cada aplicacion propia con Alt+F2 y saca una captura (para ver si se rompe algo sin probar a mano).
escribir() { # texto
    local i c
    for ((i = 0; i < ${#1}; i++)); do
        c="${1:i:1}"
        case "$c" in
            -) c=minus ;;
            " ") c=spc ;;
        esac
        orden "sendkey $c"
        sleep 0.15
    done
}
for app in vos-ajustes-app vos-archivos vos-juegos vos-tareas vos-bienvenida; do
    orden "sendkey alt-f2"
    sleep 3
    escribir "$app"
    sleep 1
    orden "sendkey ret"
    sleep 14
    captura "app-$app"
    orden "sendkey alt-f4"
    sleep 3
done

{
    echo "KVM: ${kvm[*]:-no (emulacion lenta, el arranque puede tardar mas que en una PC)}"
    for f in "$salida"/*.png; do
        n=$(basename "$f" .png)
        echo "$n: brillo/contraste $(medida "$n")"
    done
} | tee "$salida/resumen.txt"

read -r brillo contraste <<<"$(medida 07-despues)"
if awk -v b="$brillo" -v c="$contraste" 'BEGIN { exit !(b < 0.02 || c < 0.02) }'; then
    echo "FALLO: la pantalla final esta negra o vacia." | tee -a "$salida/resumen.txt"
    exit 1
fi
cambio=$(compare -metric AE -fuzz 5% "$salida/02-arranque.png" "$salida/03-menu-abierto.png" null: 2>&1 || true)
echo "Pixeles distintos al abrir el menu: $cambio" | tee -a "$salida/resumen.txt"
if [ "${cambio:-0}" -lt 1000 ] 2>/dev/null; then
    echo "AVISO: el menu no cambio la pantalla; el escritorio puede no haber arrancado." | tee -a "$salida/resumen.txt"
    exit 1
fi
