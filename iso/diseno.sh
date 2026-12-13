#!/bin/bash
# Aplica la guia de diseno (ideas/UI): colores, fondos y fuentes. Lo llama build.sh.
set -euo pipefail
cd "$(dirname "$0")"
raiz=config/includes.chroot_after_packages/usr/share

# Fondos. misty_mountains es el predeterminado.
origen="../ideas/V-os Wallpapers"
mkdir -p "$raiz/backgrounds/vos"
for par in v_os_wallpaper_misty_mountains:montanas v_os_wallpaper_misty_cabin:cabana \
    v_os_wallpaper_misty_fjord:fiordo v_os_wallpaper:original; do
    imagen="$origen/${par%:*}/screen.jpeg"
    nombre=${par#*:}
    destino="$raiz/wallpapers/VOS-$nombre"
    mkdir -p "$destino/contents/images"
    convert "$imagen" -resize '1920x1080^' -gravity center -extent 1920x1080 \
        "$destino/contents/images/1920x1080.png"
    printf '{"KPlugin":{"Id":"VOS-%s","Name":"V-OS %s"}}\n' "$nombre" "$nombre" >"$destino/metadata.json"
done
cp "$raiz/wallpapers/VOS-montanas/contents/images/1920x1080.png" "$raiz/backgrounds/vos/fondo.png"

# Esquema de colores de KDE.
texto=220,227,235 apagado=137,149,165 azul=108,157,206
seccion() { # nombre fondo fondo_alterno texto
    printf '[Colors:%s]\nBackgroundNormal=%s\nBackgroundAlternate=%s\n' "$1" "$2" "$3"
    printf 'ForegroundNormal=%s\nForegroundInactive=%s\n' "$4" "$apagado"
    printf 'ForegroundActive=%s\nForegroundLink=%s\nForegroundVisited=%s\n' "$azul" "$azul" 164,142,184
    printf 'ForegroundNegative=255,137,125\nForegroundNeutral=244,189,106\nForegroundPositive=110,231,183\n'
    printf 'DecorationFocus=%s\nDecorationHover=%s\n\n' "$azul" "$azul"
}
mkdir -p "$raiz/color-schemes"
{
    printf '[General]\nColorScheme=VOS\nName=V-OS\n\n'
    seccion Window 27,32,40 23,28,36 $texto
    seccion View 23,28,36 27,32,40 $texto
    seccion Button 41,49,61 55,72,91 $texto
    seccion Header 27,32,40 23,28,36 $texto
    seccion Tooltip 27,32,40 23,28,36 $texto
    seccion Complementary 16,18,22 27,32,40 $texto
    seccion Selection $azul 9,74,118 0,29,52
    printf '[WM]\nactiveBackground=27,32,40\nactiveForeground=%s\n' $texto
    printf 'inactiveBackground=23,28,36\ninactiveForeground=%s\n' $apagado
} >"$raiz/color-schemes/VOS.colors"

# Fuentes de la guia (licencia OFL), desde el repositorio de Google Fonts.
fuentes="$raiz/fonts/truetype/vos"
mkdir -p "$fuentes"
bajar() {
    curl -fsSL --retry 3 -o "$fuentes/$2" "https://raw.githubusercontent.com/google/fonts/main/ofl/$1"
}
bajar 'instrumentsans/InstrumentSans%5Bwdth%2Cwght%5D.ttf' InstrumentSans.ttf
bajar 'redhattext/RedHatText%5Bwght%5D.ttf' RedHatText.ttf
bajar 'sourcecodepro/SourceCodePro%5Bwght%5D.ttf' SourceCodePro.ttf

install -D -m 644 logo.svg "$raiz/icons/hicolor/scalable/apps/vos.svg"
