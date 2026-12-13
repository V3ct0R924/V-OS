// Arma el escritorio de V-OS segun ideas/UI: barra superior y dock flotante.
var viejos = panels();
for (var i = 0; i < viejos.length; i++) {
    viejos[i].remove();
}

var barra = new Panel;
barra.location = "top";
barra.height = 36;
barra.floating = false;
barra.opacity = "translucent";
var menu = barra.addWidget("org.kde.plasma.kickoff");
menu.currentConfigGroup = ["General"];
menu.writeConfig("icon", "vos");
barra.addWidget("org.kde.plasma.pager");
barra.addWidget("org.kde.plasma.appmenu");
barra.addWidget("org.kde.plasma.panelspacer");
var reloj = barra.addWidget("org.kde.plasma.digitalclock");
reloj.currentConfigGroup = ["Appearance"];
reloj.writeConfig("showDate", true);
reloj.writeConfig("dateDisplayFormat", "BesideTime");
reloj.writeConfig("dateFormat", "custom");
reloj.writeConfig("customDateFormat", "ddd d MMM");
barra.addWidget("org.kde.plasma.panelspacer");
barra.addWidget("org.kde.plasma.systemtray");

var dock = new Panel;
dock.location = "bottom";
dock.height = 56;
dock.floating = true;
dock.alignment = "center";
dock.lengthMode = "fit";
dock.opacity = "translucent";
var tareas = dock.addWidget("org.kde.plasma.icontasks");
tareas.currentConfigGroup = ["General"];
tareas.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:org.kde.konsole.desktop",
    "applications:org.kde.kate.desktop",
    "applications:firefox-esr.desktop",
    "applications:blender.desktop",
    "applications:systemsettings.desktop"
]);
dock.addWidget("org.kde.plasma.marginsseparator");
dock.addWidget("org.kde.plasma.trash");

var escritorios = desktops();
for (var j = 0; j < escritorios.length; j++) {
    var e = escritorios[j];
    e.wallpaperPlugin = "org.kde.image";
    e.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    e.writeConfig("Image", "file:///usr/share/backgrounds/vos/fondo.png");
}
