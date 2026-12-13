#!/bin/bash
# Arma la ISO. Se ejecuta como root dentro de Debian 13, desde la carpeta iso/.
set -euo pipefail
cd "$(dirname "$0")"

binario=../target/release/vector-core
[ -f "$binario" ] || { echo "Falta compilar vector-core: cargo build --release"; exit 1; }

install -D -m 755 "$binario" config/includes.chroot_after_packages/usr/bin/vector-core
install -D -m 644 ../config/vector-core.toml config/includes.chroot_after_packages/etc/v-os/vector-core.toml

fondos=config/includes.chroot_after_packages/usr/share/backgrounds/vos
mkdir -p "$fondos"
bash diseno.sh

tema=config/includes.chroot_after_packages/usr/share/plymouth/themes/vos
marca=config/includes.chroot_after_packages/etc/calamares/branding/vos
mkdir -p "$tema" "$marca"
cp "$fondos/fondo.png" "$tema/fondo.png"
rsvg-convert -o "$tema/logo.png" logo.svg
rsvg-convert -o "$tema/punto.png" punto.svg
rsvg-convert -o "$tema/campo.png" campo.svg
cp "$tema/logo.png" "$marca/logo.png"

# Windows no guarda el permiso de ejecucion, asi que se pone aca.
chmod +x auto/config config/hooks/normal/*.hook.chroot \
    config/includes.chroot_after_packages/usr/bin/* config/includes.chroot_after_packages/etc/skel/Desktop/*.desktop

lb clean
lb config
lb build 2>&1 | tee build.log
