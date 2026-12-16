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
for u in vector-core.service v-guard.timer v-validator.timer v-diagnostics.timer v-corecheck.timer \
    vos-vigia.timer vos-semanal.timer smartmontools.service vos-programas-actualizar.timer; do
    systemctl is-enabled "$u"
done
systemctl --global is-enabled vos-avisos.path
grep -q '^NAME="V-OS"' /etc/os-release
[ "$(plymouth-set-default-theme)" = vos ]
bloqueo=/usr/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/LockScreen.qml
grep -q 'V-OS\|ideas/UI' "$bloqueo"
[ -f "$bloqueo.debian" ]
[ -f /usr/share/plasma/plasmoids/org.kde.plasma.private.systemtray/contents/ui/ExpanderArrow.qml.debian ]
echo "Instalacion correcta."
