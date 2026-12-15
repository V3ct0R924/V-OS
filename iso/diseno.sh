#!/bin/bash
# Aplica la guia de diseno (ideas/UI): colores, fondos y fuentes. Lo llama build.sh.
set -euo pipefail
cd "$(dirname "$0")"
raiz=config/includes.chroot_after_packages/usr/share

# Para generar las fuentes. Corre como root dentro del contenedor de la ISO.
python3 -c 'import fontTools' 2>/dev/null || apt-get install -y python3-fonttools

# Iconos de escritorio de versiones anteriores: ahora estan en el menu.
rm -f config/includes.chroot_after_packages/etc/skel/Desktop/vos-*.desktop

# Fondos. Veiled_Peaks es el predeterminado.
origen="../ideas/V-os Wallpapers"
mkdir -p "$raiz/backgrounds/vos"
for par in Veiled_Peaks:montanas Misty_Cabin:cabana Silent_Pier:fiordo Dark_Monolith:original; do
    imagen="$origen/Wallpaper_${par%:*}.png"
    nombre=${par#*:}
    [ -f "$imagen" ] || { echo "Falta el fondo $imagen"; exit 1; }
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
# Son variables; Qt las muestra mal, asi que se generan pesos fijos.
fuentes="$raiz/fonts/truetype/vos"
mkdir -p "$fuentes"
temporal=$(mktemp -d)
bajar() {
    curl -fsSL --retry 3 -o "$temporal/$2" "https://raw.githubusercontent.com/google/fonts/main/ofl/$1"
}
fijar() { # archivo peso nombre [ejes]
    python3 -m fontTools.varLib.instancer "$temporal/$1" "wght=$2" ${4:+"$4"} \
        --update-name-table -q -o "$fuentes/$3.ttf"
}
bajar 'instrumentsans/InstrumentSans%5Bwdth%2Cwght%5D.ttf' instrument.ttf
bajar 'redhattext/RedHatText%5Bwght%5D.ttf' redhat.ttf
bajar 'sourcecodepro/SourceCodePro%5Bwght%5D.ttf' source.ttf
for peso in 400 500 600; do
    fijar instrument.ttf $peso InstrumentSans-$peso wdth=100
    fijar redhat.ttf $peso RedHatText-$peso
    fijar source.ttf $peso SourceCodePro-$peso
    python3 nombres.py "$fuentes/InstrumentSans-$peso.ttf" "Instrument Sans" $peso
    python3 nombres.py "$fuentes/RedHatText-$peso.ttf" "Red Hat Text" $peso
    python3 nombres.py "$fuentes/SourceCodePro-$peso.ttf" "Source Code Pro" $peso
done
rm -rf "$temporal"

install -D -m 644 logo.svg "$raiz/icons/hicolor/scalable/apps/vos.svg"
