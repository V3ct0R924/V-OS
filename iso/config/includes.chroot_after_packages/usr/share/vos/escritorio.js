// Arma el escritorio de V-OS segun ideas/UI, con sus piezas propias.
var viejos = panels();
for (var i = 0; i < viejos.length; i++) {
    viejos[i].remove();
}

var barra = new Panel;
barra.location = "top";
barra.height = 32;
barra.floating = true;
barra.opacity = "translucent";
barra.addWidget("org.vos.inicio");
barra.addWidget("org.kde.plasma.panelspacer");
barra.addWidget("org.vos.reloj");
barra.addWidget("org.kde.plasma.panelspacer");
// La bandeja sigue para los programas que la usan y para los avisos emergentes.
var bandeja = barra.addWidget("org.kde.plasma.systemtray");
barra.addWidget("org.vos.ajustes");

var interior = desktopById(bandeja.readConfig("SystrayContainmentId"));
if (interior) {
    interior.currentConfigGroup = ["General"];
    interior.writeConfig("hiddenItems", [
        "org.kde.plasma.networkmanagement", "org.kde.plasma.volume", "org.kde.plasma.notifications",
        "org.kde.plasma.bluetooth", "org.kde.plasma.brightness", "org.kde.plasma.clipboard"
    ]);
}

var dock = new Panel;
dock.location = "bottom";
dock.height = 44;
dock.floating = true;
dock.alignment = "center";
dock.lengthMode = "fit";
dock.opacity = "translucent";
dock.addWidget("org.vos.dock");

var escritorios = desktops();
for (var j = 0; j < escritorios.length; j++) {
    var e = escritorios[j];
    e.wallpaperPlugin = "org.kde.image";
    e.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    e.writeConfig("Image", "file:///usr/share/backgrounds/vos/fondo.png");
}

// Reproductor abajo a la derecha, como en el diseno. Las coordenadas del
// escritorio empiezan debajo de la barra flotante, de ahi el descuento.
for (var k = 0; k < escritorios.length; k++) {
    var pantalla = escritorios[k];
    var g = screenGeometry(pantalla.screen);
    pantalla.addWidget("org.vos.musica", g.width - 460 - 16, g.height - 236 - 16 - (barra.height + 18), 460, 236);
}
