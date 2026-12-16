#!/bin/bash
# Aplica la guia de diseno (ideas/UI): colores, fondos y fuentes. Lo llama build.sh.
set -euo pipefail
cd "$(dirname "$0")"
raiz=config/includes.chroot_after_packages/usr/share

# Iconos de escritorio de versiones anteriores: ahora estan en el menu.
rm -f config/includes.chroot_after_packages/etc/skel/Desktop/vos-*.desktop

# Fondos. Arctic_Observatory (Nocturne) es el predeterminado.
origen="../ideas/V-os Wallpapers"
mkdir -p "$raiz/backgrounds/vos"
for par in Arctic_Observatory:observatorio Veiled_Peaks:montanas Misty_Cabin:cabana Silent_Pier:fiordo Dark_Monolith:original; do
    imagen="$origen/Wallpaper_${par%:*}.png"
    nombre=${par#*:}
    [ -f "$imagen" ] || { echo "Falta el fondo $imagen"; exit 1; }
    destino="$raiz/wallpapers/VOS-$nombre"
    mkdir -p "$destino/contents/images"
    convert "$imagen" -resize '1920x1080^' -gravity center -extent 1920x1080 \
        "$destino/contents/images/1920x1080.png"
    printf '{"KPlugin":{"Id":"VOS-%s","Name":"V-OS %s"}}\n' "$nombre" "$nombre" >"$destino/metadata.json"
done
cp "$raiz/wallpapers/VOS-observatorio/contents/images/1920x1080.png" "$raiz/backgrounds/vos/fondo.png"

# Esquema de colores de KDE (Nocturne).
texto=224,242,254 apagado=150,190,210 azul=125,211,252
seccion() { # nombre fondo fondo_alterno texto
    printf '[Colors:%s]\nBackgroundNormal=%s\nBackgroundAlternate=%s\n' "$1" "$2" "$3"
    printf 'ForegroundNormal=%s\nForegroundInactive=%s\n' "$4" "$apagado"
    printf 'ForegroundActive=%s\nForegroundLink=%s\nForegroundVisited=%s\n' "$azul" "$azul" 190,170,240
    printf 'ForegroundNegative=255,137,125\nForegroundNeutral=244,189,106\nForegroundPositive=110,231,183\n'
    printf 'DecorationFocus=%s\nDecorationHover=%s\n\n' "$azul" "$azul"
}
mkdir -p "$raiz/color-schemes"
{
    printf '[General]\nColorScheme=VOS\nName=V-OS Nocturne\n\n'
    seccion Window 10,29,38 8,24,32 $texto
    seccion View 5,15,20 10,29,38 $texto
    seccion Button 18,45,58 25,60,76 $texto
    seccion Header 10,29,38 8,24,32 $texto
    seccion Tooltip 10,29,38 8,24,32 $texto
    seccion Complementary 5,15,20 10,29,38 $texto
    seccion Selection $azul 18,60,84 4,32,46
    printf '[WM]\nactiveBackground=10,29,38\nactiveForeground=%s\n' $texto
    printf 'inactiveBackground=8,24,32\ninactiveForeground=%s\n' $apagado
} >"$raiz/color-schemes/VOS.colors"

# Fuentes: Inter y JetBrains Mono vienen de los paquetes fonts-inter y fonts-jetbrains-mono.

install -D -m 644 logo.svg "$raiz/icons/hicolor/scalable/apps/vos.svg"
