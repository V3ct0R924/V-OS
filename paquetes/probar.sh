#!/bin/bash
# Instala los paquetes en un Debian 13 limpio, antes de publicarlos.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends ./dist/*.deb
dpkg --audit
vector-core -c /etc/v-os/vector-core.toml status
v-validator --version
v-diagnostics --version
v-guard --version
v-corecheck --version
for u in vector-core.service v-guard.timer v-validator.timer v-diagnostics.timer v-corecheck.timer; do
    systemctl is-enabled "$u"
done
grep -q '^NAME="V-OS"' /etc/os-release
[ "$(plymouth-set-default-theme)" = vos ]
echo "Instalacion correcta."
