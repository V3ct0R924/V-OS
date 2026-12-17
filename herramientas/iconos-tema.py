#!/usr/bin/env python3
"""Genera el tema de iconos 'vos' a partir de los glifos de usr/share/vos/iconos.

Un icono de aplicacion de V-OS es el mismo glifo de linea fina del diseno Nocturne,
en tinta hielo. Cada nombre de icono de freedesktop apunta a un glifo.
Uso: python3 -I herramientas/iconos-tema.py
"""
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent / "iso/config/includes.chroot_after_packages/usr/share"
GLIFOS = RAIZ / "vos/iconos"
DESTINO = RAIZ / "icons/vos/apps"
TINTA = "#e0f2fe"

MAPA = {
    "terminal": ["utilities-terminal", "org.kde.konsole", "konsole", "terminal"],
    "tune": ["preferences-system", "systemsettings", "org.kde.systemsettings", "preferences-desktop",
             "vos-ajustes", "preferences-desktop-theme"],
    "deployed_code": ["blender", "org.blender.Blender"],
    "edit_note": ["kate", "org.kde.kate", "kwrite", "org.kde.kwrite", "accessories-text-editor"],
    "code": ["code", "com.visualstudio.code", "vscode", "visual-studio-code"],
    "public": ["firefox-esr", "firefox", "web-browser", "internet-web-browser", "org.mozilla.firefox"],
    "folder": ["org.kde.dolphin", "system-file-manager", "vos-archivos", "file-manager", "folder"],
    "monitoring": ["utilities-system-monitor", "org.kde.ksysguard", "org.kde.plasma-systemmonitor", "vos-salud"],
    "download": ["system-software-install", "org.kde.discover", "calamares", "install-debian", "vos-nvidia"],
    "package_2": ["system-software-update", "package-x-generic", "org.kde.apper"],
    "lan": ["preferences-system-network", "nm-connection-editor", "network-wired"],
    "videocam": ["vlc", "org.videolan.VLC", "video-x-generic", "multimedia-video-player"],
    "calculate": ["accessories-calculator", "org.kde.kcalc", "kcalc"],
    "folder_zip": ["org.kde.ark", "ark", "utilities-file-archiver", "package-x-generic-ark"],
    "image": ["org.kde.gwenview", "gwenview", "image-x-generic", "viewimage", "org.kde.kolourpaint"],
    "photo_camera": ["org.kde.spectacle", "spectacle", "applets-screenshooter"],
    "description": ["org.kde.okular", "okular", "application-pdf", "libreoffice-writer", "libreoffice-base",
                    "x-office-document"],
    "grid_view": ["libreoffice-calc", "x-office-spreadsheet"],
    "web_asset": ["libreoffice-impress", "x-office-presentation"],
    "apps": ["libreoffice-startcenter", "libreoffice-main", "applications-other", "applications-all"],
    "hard_drive": ["org.kde.partitionmanager", "partitionmanager", "drive-harddisk", "gparted"],
    "music_note": ["audio-x-generic", "multimedia-audio-player", "juk", "org.kde.elisa"],
    "desktop_windows": ["preferences-desktop-display", "video-display", "org.kde.kscreen"],
    "graphic_eq": ["audio-card", "preferences-desktop-sound", "org.kde.plasma.pa"],
    "settings": ["applications-system", "applications-utilities", "applications-development"],
    "info": ["help-about", "org.kde.kinfocenter", "hwinfo"],
    "search": ["system-search", "krunner", "org.kde.krunner"],
    "bluetooth": ["preferences-system-bluetooth", "bluetooth", "org.kde.bluedevil"],
    "lock": ["system-lock-screen", "preferences-desktop-user-password"],
    "wifi": ["network-wireless", "preferences-system-network-wifi"],
}


def main():
    DESTINO.mkdir(parents=True, exist_ok=True)
    for viejo in DESTINO.glob("*.svg"):
        viejo.unlink()
    total = 0
    for glifo, nombres in MAPA.items():
        origen = GLIFOS / f"{glifo}.svg"
        if not origen.exists():
            raise SystemExit(f"falta el glifo {glifo}")
        trazos = re.findall(r"<path[^>]*/>", origen.read_text())
        if not trazos:
            raise SystemExit(f"{glifo}: sin trazos")
        cuerpo = "".join(trazos)
        for nombre in nombres:
            (DESTINO / f"{nombre}.svg").write_text(
                '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" '
                f'viewBox="0 -960 960 960" fill="{TINTA}">{cuerpo}</svg>\n')
            total += 1
    print(f"{total} iconos de aplicacion en {DESTINO}")


if __name__ == "__main__":
    main()
