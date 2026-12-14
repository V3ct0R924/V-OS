#!/bin/bash
# Arma la ISO. Se ejecuta como root dentro de Debian 13, desde la carpeta iso/.
# Necesita los paquetes de V-OS en ../dist (ver paquetes/armar.sh).
set -euo pipefail
cd "$(dirname "$0")"
aqui=$PWD

ls ../dist/vos_*.deb >/dev/null 2>&1 || { echo "Faltan los paquetes: paquetes/armar.sh"; exit 1; }

# Se arma en una copia: los archivos de V-OS entran por los paquetes, no sueltos.
trabajo=$aqui/../build/iso
rm -rf "$trabajo"
mkdir -p "$trabajo"
cp -r auto config "$trabajo/"
incluidos=$trabajo/config/includes.chroot_after_packages
rm -rf "$incluidos"
mkdir -p "$incluidos/root/vos-paquetes"
cp ../dist/*.deb "$incluidos/root/vos-paquetes/"

# Windows no guarda el permiso de ejecucion, asi que se pone aca.
chmod +x "$trabajo"/auto/config "$trabajo"/config/hooks/normal/*.hook.chroot

cd "$trabajo"
lb clean
lb config
lb build 2>&1 | tee "$aqui/build.log"
mv ./*.iso "$aqui/"
