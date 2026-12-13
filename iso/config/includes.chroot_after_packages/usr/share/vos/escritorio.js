// Arma el escritorio de V-OS: fondo, barra superior, dock y reloj.
var viejos = panels();
for (var i = 0; i < viejos.length; i++) {
    viejos[i].remove();
}

var barra = new Panel;
barra.location = "top";
barra.height = 34;
barra.floating = true;
barra.opacity = "translucent";
barra.addWidget("org.kde.plasma.kickoff");
barra.addWidget("org.kde.plasma.appmenu");
barra.addWidget("org.kde.plasma.panelspacer");
barra.addWidget("org.kde.plasma.systemtray");
barra.addWidget("org.kde.plasma.digitalclock");

var dock = new Panel;
dock.location = "bottom";
dock.height = 62;
dock.floating = true;
dock.alignment = "center";
dock.lengthMode = "fit";
dock.opacity = "translucent";
var tareas = dock.addWidget("org.kde.plasma.icontasks");
tareas.currentConfigGroup = ["General"];
tareas.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:firefox-esr.desktop",
    "applications:org.kde.konsole.desktop",
    "applications:org.kde.kate.desktop",
    "applications:blender.desktop",
    "applications:systemsettings.desktop"
]);

var escritorios = desktops();
for (var j = 0; j < escritorios.length; j++) {
    var e = escritorios[j];
    e.wallpaperPlugin = "org.kde.image";
    e.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    e.writeConfig("Image", "file:///usr/share/backgrounds/vos/fondo.png");
}

var pantalla = screenGeometry(0);
var reloj = desktops()[0].addWidget("org.kde.plasma.digitalclock",
    pantalla.width / 2 - 200, 90, 400, 180);
reloj.currentConfigGroup = [];
reloj.writeConfig("UserBackgroundHints", "ShadowBackground");
reloj.currentConfigGroup = ["Appearance"];
reloj.writeConfig("showDate", true);
