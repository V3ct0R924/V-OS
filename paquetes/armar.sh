#!/bin/bash
# Arma los paquetes .deb de V-OS en dist/. Lo llama GitHub despues de compilar.
# Los archivos salen de iso/config/includes.chroot_after_packages.
# VOS_CLAVE_GPG (opcional): clave privada para publicar actualizaciones.
set -euo pipefail
cd "$(dirname "$0")/.."

version="${VOS_VERSION:-0.1.$(date -u +%Y%m%d%H%M)}"
origen=iso/config/includes.chroot_after_packages
binarios=target/release

for p in vector-core v-guard v-validator v-diagnostics v-corecheck; do
    [ -f "$binarios/$p" ] || { echo "Falta compilar $p: cargo build --release"; exit 1; }
done

# Aspecto: colores, fuentes, fondos e imagenes.
bash iso/diseno.sh
tema=$origen/usr/share/plymouth/themes/vos
marca=$origen/etc/calamares/branding/vos
mkdir -p "$tema" "$marca"
cp "$origen/usr/share/backgrounds/vos/fondo.png" "$tema/fondo.png"
rsvg-convert -o "$tema/logo.png" iso/logo.svg
rsvg-convert -o "$tema/punto.png" iso/punto.svg
rsvg-convert -o "$tema/campo.png" iso/campo.svg
cp "$tema/logo.png" "$marca/logo.png"

trabajo=$(mktemp -d)
trap 'rm -rf "$trabajo"' EXIT
resto=$trabajo/resto
cp -r "$origen" "$resto"
rm -rf dist
mkdir -p dist

# mover PAQUETE ORIGEN [DESTINO]
mover() {
    local destino="$trabajo/$1/${3:-$2}"
    mkdir -p "$(dirname "$destino")"
    mv "$resto/$2" "$destino"
}
poner() { install -D -m 644 "$3" "$trabajo/$1/$2"; }

# --- vector-core: se puede actualizar sin tocar lo demas ---
for p in vector-core v-corecheck; do poner vector-core "usr/bin/$p" "$binarios/$p"; done
for c in vector-core.toml corecheck.conf; do poner vector-core "etc/v-os/$c" "config/$c"; done
mover vector-core etc/systemd/system/vector-core.service usr/lib/systemd/system/vector-core.service
for u in service timer; do mover vector-core "usr/lib/systemd/system/v-corecheck.$u"; done

# --- vos-modulos ---
for p in v-guard v-validator v-diagnostics; do
    poner vos-modulos "usr/bin/$p" "$binarios/$p"
    for u in service timer; do mover vos-modulos "usr/lib/systemd/system/$p.$u"; done
done
for u in vos-vigia vos-semanal; do
    for t in service timer; do mover vos-modulos "usr/lib/systemd/system/$u.$t"; done
done
mover vos-modulos usr/lib/systemd/system/smartmontools.service.d/vos.conf
for c in guard.conf validator.conf diagnostics.conf; do poner vos-modulos "etc/v-os/$c" "config/$c"; done
for p in vos-salud vos-avisos vos-diagnostico vos-programas; do mover vos-modulos "usr/bin/$p"; done
mover vos-modulos etc/v-os/programas.conf
for u in vos-programas.service vos-programas-actualizar.service vos-programas-actualizar.timer; do mover vos-modulos "usr/lib/systemd/system/$u"; done
for u in service timer path; do mover vos-modulos "usr/lib/systemd/user/vos-avisos.$u"; done
for a in vos-salud vos-diagnostico; do mover vos-modulos "usr/share/applications/$a.desktop"; done
mover vos-modulos etc/apt/apt.conf.d/90vos-validator

# --- vos-escritorio: todo lo demas ---
# Los ajustes van en una carpeta propia para no pisar archivos de otros paquetes.
for c in kdeglobals konsolerc kscreenlockerrc kwinrc plasma-welcomerc plasmarc; do
    mover vos-escritorio "etc/xdg/$c" "usr/share/vos/xdg/$c"
done
mover vos-escritorio etc/v-os/pantalla.conf
mover vos-escritorio etc/v-os/juegos.conf
# Las actualizaciones automaticas las configura el paquete "vos".
# /etc/v-os: copias que dejaban versiones anteriores; ya van en los otros paquetes.
rm "$resto/etc/apt/apt.conf.d/20auto-upgrades"
rm -rf "${resto:?}/etc/v-os"
find "$resto" -type d -empty -delete
cp -r "$resto/." "$trabajo/vos-escritorio/"
mkdir -p "$trabajo/vos-escritorio/etc/xdg/plasma-workspace/env"
cat > "$trabajo/vos-escritorio/etc/xdg/plasma-workspace/env/vos.sh" <<'FIN'
# Los ajustes de V-OS van antes que los de Debian; los tuyos siguen mandando.
export XDG_CONFIG_DIRS="/usr/share/vos/xdg:${XDG_CONFIG_DIRS:-/etc/xdg}"
FIN

# --- vos: junta todo y conecta las actualizaciones ---
mkdir -p "$trabajo/vos/etc/apt/apt.conf.d"
cat > "$trabajo/vos/etc/apt/apt.conf.d/52vos-actualizaciones" <<'FIN'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
// Ademas de la seguridad de Debian, instalar solo lo nuevo de V-OS.
Unattended-Upgrade::Origins-Pattern:: "origin=V-OS";
FIN
if [ -n "${VOS_CLAVE_GPG:-}" ]; then
    : "${VOS_REPO_URL:?falta la direccion del repositorio}"
    GNUPGHOME=$(mktemp -d "$trabajo/gpg.XXXXXX")
    export GNUPGHOME
    gpg --batch --quiet --import <<<"$VOS_CLAVE_GPG"
    mkdir -p "$trabajo/vos/usr/share/keyrings" "$trabajo/vos/etc/apt/sources.list.d"
    gpg --batch --export >"$trabajo/vos/usr/share/keyrings/vos.gpg"
    gpgconf --kill all
    printf 'Types: deb\nURIs: %s\nSuites: ./\nSigned-By: /usr/share/keyrings/vos.gpg\n' \
        "$VOS_REPO_URL" >"$trabajo/vos/etc/apt/sources.list.d/vos.sources"
else
    echo "AVISO: sin VOS_CLAVE_GPG; los paquetes no quedan conectados a actualizaciones."
fi

# empaquetar NOMBRE ARQUITECTURA DEPENDENCIAS DESCRIPCION
empaquetar() {
    local dir="$trabajo/$1"
    mkdir -p "$dir/DEBIAN"
    cat >"$dir/DEBIAN/control" <<FIN
Package: $1
Version: $version
Architecture: $2
Maintainer: V-OS <vos@localhost>
Depends: $3
Section: admin
Priority: optional
Description: $4
FIN
    for guion in preinst postinst prerm postrm triggers; do
        [ -f "paquetes/$1.$guion" ] && cp "paquetes/$1.$guion" "$dir/DEBIAN/$guion"
    done
    find "$dir" -type d -exec chmod 755 {} +
    find "$dir" -type f -exec chmod 644 {} +
    [ -d "$dir/usr/bin" ] && chmod 755 "$dir"/usr/bin/*
    [ -d "$dir/usr/lib/vos" ] && chmod 755 "$dir"/usr/lib/vos/*
    [ -f "$dir/usr/share/vos/sddm-xsetup" ] && chmod 755 "$dir/usr/share/vos/sddm-xsetup"
    for guion in preinst postinst prerm postrm; do
        [ -f "$dir/DEBIAN/$guion" ] && chmod 755 "$dir/DEBIAN/$guion"
    done
    # Lo que esta en /etc respeta tus cambios al actualizar.
    if [ -d "$dir/etc" ]; then
        (cd "$dir" && find etc -type f -printf '/%p\n' | sort) >"$dir/DEBIAN/conffiles"
    fi
    dpkg-deb --root-owner-group --build "$dir" "dist/$1_${version}_$2.deb" >/dev/null
}

empaquetar vector-core amd64 "libc6, libgcc-s1, systemd" "Vector Core y su chequeo"
empaquetar vos-modulos amd64 "libc6, libgcc-s1, systemd, pciutils, libnotify-bin, sudo, konsole, smartmontools, flatpak" \
    "Modulos de V-OS: integridad, validacion y diagnostico"
empaquetar vos-escritorio all \
    "plasma-desktop, plasma-workspace, sddm, plymouth, plymouth-themes, konsole, fontconfig, fonts-inter, fonts-jetbrains-mono, initramfs-tools, rustup, qml-qt6, qml6-module-qtquick-window, qml6-module-qt-labs-folderlistmodel, qml6-module-qtmultimedia, libqt6multimedia6, qml6-module-org-kde-plasma-plasma5support, qml6-module-org-kde-kirigami, libglib2.0-bin, x11-xserver-utils, python3, xdg-utils, gamemode, mangohud, systemd-zram-generator, power-profiles-daemon" \
    "Aspecto y escritorio de V-OS"
empaquetar vos amd64 \
    "vector-core (= $version), vos-modulos (= $version), vos-escritorio (= $version), unattended-upgrades" \
    "V-OS completo"

echo "Paquetes $version listos:"
ls -l dist
