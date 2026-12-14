#!/bin/bash
# Arma en sitio/ el repositorio APT firmado con los paquetes de dist/.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${VOS_CLAVE_GPG:?falta la clave}"

GNUPGHOME=$(mktemp -d)
export GNUPGHOME
trap 'gpgconf --kill all; rm -rf "$GNUPGHOME"' EXIT
gpg --batch --quiet --import <<<"$VOS_CLAVE_GPG"

rm -rf sitio
mkdir -p sitio/pool
cp dist/*.deb sitio/pool/
cd sitio
apt-ftparchive packages pool >Packages
gzip -kf Packages
apt-ftparchive -o APT::FTPArchive::Release::Origin=V-OS \
    -o APT::FTPArchive::Release::Label=V-OS \
    -o APT::FTPArchive::Release::Suite=estable \
    release . >"$GNUPGHOME/Release"
mv "$GNUPGHOME/Release" Release
gpg --batch --clearsign -o InRelease Release
echo '<!doctype html><meta charset="utf-8"><title>V-OS</title><p>Repositorio de paquetes de V-OS.</p>' >index.html
