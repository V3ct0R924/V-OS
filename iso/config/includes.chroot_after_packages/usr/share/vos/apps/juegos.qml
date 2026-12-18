// Centro de juegos de V-OS: rendimiento en vivo, perfiles, biblioteca de Steam, overlay y diagnostico.
import QtQuick
import QtQuick.Window
import org.kde.plasma.plasma5support as P5Support
import "file:///usr/share/vos/qml" as VOS

Window {
    id: ventana
    width: 940
    height: 640
    minimumWidth: 800
    minimumHeight: 560
    visible: true
    title: "centro de juegos"
    color: "#050f14"

    readonly property color grafito: "#0a1d26"
    readonly property color escarcha: "#e0f2fe"
    readonly property color apagado: "#a6e0f2fe"
    readonly property color acento: "#7dd3fc"
    readonly property color sobreAcento: "#04202e"
    readonly property color borde: "#26e0f2fe"
    readonly property color exito: "#6ee7b7"
    readonly property color aviso: "#f4bd6a"
    readonly property color error: "#ff897d"

    property int pagina: 0
    property var est: ({})
    property var juegos: []
    property int vuelta: 0
    property string overlay: "apagado"
    readonly property var paginas: [
        { t: "panel", s: "monitoring" }, { t: "perfiles", s: "tune" }, { t: "biblioteca", s: "grid_view" },
        { t: "overlay", s: "visibility" }, { t: "diagnóstico", s: "check" }
    ]

    function num(k) { return est[k] === undefined || est[k] === "" ? -1 : parseFloat(est[k]) }
    function color(p) { return p > 85 ? error : (p > 60 ? aviso : acento) }
    readonly property bool extremo: est.perfil === "performance" && est.juego === "1"

    P5Support.DataSource {
        id: ejecutar
        engine: "executable"
        onNewData: (orden, datos) => {
            if (orden.indexOf("#estado") >= 0) {
                var m = {}, j = []
                datos["stdout"].split("\n").forEach(function (l) {
                    var i = l.indexOf("="); if (i <= 0) return
                    var k = l.slice(0, i), v = l.slice(i + 1)
                    if (k === "steamjuego") { var c = v.split("|"); j.push({ id: c[0], nombre: c[1], mb: parseInt(c[2]) }) }
                    else m[k] = v
                })
                if (m.perfil !== undefined) { ventana.est = m; ventana.juegos = j }
            }
            if (orden.indexOf("#overlay") >= 0) ventana.overlay = datos["stdout"].trim() || "apagado"
            disconnectSource(orden)
        }
    }
    function sh(c) { ejecutar.connectSource(c + " #x" + (++vuelta)) }
    function leer() { ejecutar.connectSource("/usr/lib/vos/juegos-estado #estado" + (++vuelta)) }
    function leerOverlay() {
        ejecutar.connectSource("f=\"$HOME/.config/MangoHud/MangoHud.conf\"; if [ ! -s \"$f\" ]; then echo apagado; elif grep -q '^fps_only' \"$f\"; then echo fps; elif grep -q '^cpu_temp' \"$f\"; then echo completo; else echo personalizado; fi #overlay" + (++vuelta))
    }
    function aplicar(cmd) { sh(cmd); pronto.restart() }
    Timer { id: pronto; interval: 700; onTriggered: ventana.leer() }
    Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: ventana.leer() }
    Component.onCompleted: leerOverlay()

    function ponerOverlay(modo) {
        var cfg = "mkdir -p \"$HOME/.config/MangoHud\"; f=\"$HOME/.config/MangoHud/MangoHud.conf\"; "
        if (modo === "apagado") cfg += ": > \"$f\""
        else if (modo === "fps") cfg += "printf 'fps_only\\nposition=top-left\\nbackground_alpha=0.3\\nfont_size=20\\n' > \"$f\""
        else cfg += "printf 'fps\\nframetime\\ncpu_stats\\ncpu_temp\\ngpu_stats\\ngpu_temp\\nvram\\nram\\nposition=top-left\\nbackground_alpha=0.4\\nfont_size=18\\n' > \"$f\""
        sh(cfg); overlay = modo
    }

    // ---------- componentes ----------
    component Boton: Rectangle {
        id: b
        property string texto
        property bool principal: false
        property bool marcado: false
        signal pulsado()
        width: t.implicitWidth + 32; height: 36; radius: 12
        color: principal ? (m.containsMouse ? "#9be0ff" : ventana.acento) : (marcado ? "#267dd3fc" : (m.containsMouse ? "#1ae0f2fe" : "transparent"))
        border.width: principal ? 0 : 1; border.color: marcado ? "#997dd3fc" : ventana.borde
        Text { id: t; anchors.centerIn: parent; text: b.texto; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light
            color: b.principal ? ventana.sobreAcento : ventana.escarcha }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.pulsado() }
    }
    component Tarjeta: Rectangle {
        property string titulo; property string valor; property string detalle
        property real fraccion: -1
        property color tinta: ventana.acento
        height: 98; radius: 12
        color: ventana.grafito; border.color: ventana.borde; border.width: 1
        Text { x: 16; y: 12; text: titulo; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
        Text { x: 16; y: 30; text: valor; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 26 }
        Text { x: 16; y: 66; width: parent.width - 32; elide: Text.ElideRight; text: detalle; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 10 }
        Rectangle { visible: fraccion >= 0; x: 16; y: parent.height - 12; width: parent.width - 32; height: 3; radius: 2; color: "#1ae0f2fe"
            Rectangle { width: parent.width * Math.max(0, Math.min(1, fraccion)); height: parent.height; radius: 2; color: tinta
                Behavior on width { NumberAnimation { duration: 300 } } } }
    }
    component Titulo: Column {
        property string t; property string s
        spacing: 4
        Text { text: parent.t; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 26 }
        Text { text: parent.s; color: ventana.apagado; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 13 }
    }

    // ---------- barra lateral ----------
    Rectangle {
        id: lateral
        width: 200; height: parent.height
        color: "#0a0a1d26"
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: ventana.borde }
        Text { x: 24; y: 26; text: "juegos"; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 20 }
        Text { x: 24; y: 54; text: "v - o s"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 10 }
        Column {
            x: 12; y: 96; width: parent.width - 24; spacing: 4
            Repeater {
                model: ventana.paginas
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: parent.width; height: 40; radius: 10
                    color: ventana.pagina === index ? "#1f7dd3fc" : (ma.containsMouse ? "#0fe0f2fe" : "transparent")
                    border.width: ventana.pagina === index ? 1 : 0; border.color: "#4d7dd3fc"
                    VOS.Icono { id: ic; nombre: modelData.s; tinta: ventana.pagina === index ? ventana.acento : ventana.apagado
                        x: 14; anchors.verticalCenter: parent.verticalCenter; implicitWidth: 18; implicitHeight: 18 }
                    Text { x: 44; anchors.verticalCenter: parent.verticalCenter; text: modelData.t
                        color: ventana.pagina === index ? ventana.escarcha : ventana.apagado; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 14 }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ventana.pagina = index }
                }
            }
        }
        Row {
            x: 24; anchors.bottom: parent.bottom; anchors.bottomMargin: 24; spacing: 8
            Rectangle { width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter
                color: ventana.est.juego === "1" ? ventana.exito : "#4de0f2fe" }
            Text { anchors.verticalCenter: parent.verticalCenter; text: ventana.est.juego === "1" ? "modo juego activo" : "modo juego apagado"
                color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 10 }
        }
    }

    // ---------- contenido ----------
    Item {
        anchors { left: lateral.right; right: parent.right; top: parent.top; bottom: parent.bottom; margins: 32 }

        // 0: panel
        Column {
            visible: ventana.pagina === 0
            width: parent.width; spacing: 18
            Titulo { t: "panel"; s: (ventana.est.cpumodelo || "equipo") + " · " + (ventana.est.nucleos || "?") + " núcleos" }
            Row {
                width: parent.width; spacing: 12
                readonly property real ancho: (width - 24) / 3
                Tarjeta { width: parent.ancho; titulo: "cpu"; valor: ventana.num("cpu") < 0 ? "—" : Math.round(ventana.num("cpu")) + "%"
                    detalle: (ventana.num("cputemp") < 0 ? "sin sensor" : ventana.num("cputemp") + "°c") + (ventana.num("mhz") > 0 ? " · " + ventana.num("mhz") + " mhz" : "")
                    fraccion: ventana.num("cpu") / 100; tinta: ventana.color(ventana.num("cpu")) }
                Tarjeta { width: parent.ancho; titulo: "gpu"; valor: ventana.num("gpu") < 0 ? "—" : Math.round(ventana.num("gpu")) + "%"
                    detalle: ventana.num("gpu") < 0 ? (ventana.est.gpumodelo || "sin driver nvidia activo")
                        : ventana.num("gputemp") + "°c · vram " + (ventana.num("vramusada") / 1024).toFixed(1) + "/" + (ventana.num("vramtotal") / 1024).toFixed(1) + " gb"
                    fraccion: ventana.num("gpu") / 100; tinta: ventana.color(ventana.num("gpu")) }
                Tarjeta { width: parent.ancho; titulo: "memoria"; valor: ventana.num("ramusada") < 0 ? "—" : (ventana.num("ramusada") / 1024).toFixed(1) + " gb"
                    detalle: ventana.num("ramtotal") < 0 ? "" : "de " + (ventana.num("ramtotal") / 1024).toFixed(1) + " gb"
                    fraccion: ventana.num("ramusada") / Math.max(1, ventana.num("ramtotal"))
                    tinta: ventana.color(100 * ventana.num("ramusada") / Math.max(1, ventana.num("ramtotal"))) }
            }
            Row {
                width: parent.width; spacing: 12
                readonly property real ancho: (width - 24) / 3
                Tarjeta { width: parent.ancho; titulo: "perfil"; valor: ventana.extremo ? "extremo" : ({ "power-saver": "silencioso", "balanced": "equilibrado", "performance": "rendimiento" }[ventana.est.perfil] || "—")
                    detalle: "gobernador " + (ventana.est.gobernador || "?") }
                Tarjeta { width: parent.ancho; titulo: "sesión"; valor: ventana.est.sesion === "x11" ? "x11" : (ventana.est.sesion || "—")
                    detalle: ventana.est.sesion === "x11" ? "compositor se puede apagar" : "el modo juego no apaga el compositor" }
                Tarjeta { width: parent.ancho; titulo: "driver de video"; valor: ventana.est.nvidia ? ventana.est.nvidia : "—"
                    detalle: ventana.est.nvidia ? "nvidia propietario" : "todavía no instalado" }
            }
            Row {
                spacing: 12
                Boton { texto: ventana.est.juego === "1" ? "apagar modo juego" : "encender modo juego"; principal: true
                    onPulsado: ventana.aplicar("/usr/bin/vos-juego " + (ventana.est.juego === "1" ? "off" : "on")) }
                Boton { texto: "administrador de tareas"; onPulsado: ventana.sh("/usr/bin/vos-tareas") }
            }
        }

        // 1: perfiles
        Column {
            visible: ventana.pagina === 1
            width: parent.width; spacing: 18
            Titulo { t: "perfiles"; s: "cómo se reparte la energía del equipo." }
            Grid {
                columns: 2; spacing: 12; width: parent.width
                readonly property real ancho: (width - 12) / 2
                Repeater {
                    model: [
                        { n: "silencioso", d: "baja el consumo y el ruido. para navegar o ver videos.", c: "powerprofilesctl set power-saver; /usr/bin/vos-juego off", a: ventana.est.perfil === "power-saver" },
                        { n: "equilibrado", d: "lo de todos los días. sube cuando hace falta.", c: "powerprofilesctl set balanced; /usr/bin/vos-juego off", a: ventana.est.perfil === "balanced" && ventana.est.juego !== "1" },
                        { n: "rendimiento", d: "procesador a máxima frecuencia para jugar.", c: "powerprofilesctl set performance; /usr/bin/vos-juego off", a: ventana.est.perfil === "performance" && ventana.est.juego !== "1" },
                        { n: "extremo", d: "rendimiento más modo juego (sin compositor en x11).", c: "powerprofilesctl set performance; /usr/bin/vos-juego on", a: ventana.extremo }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: parent.ancho; height: 110; radius: 12
                        color: modelData.a ? "#1f7dd3fc" : (pm.containsMouse ? "#120ae0f2fe" : ventana.grafito)
                        border.width: 1; border.color: modelData.a ? "#997dd3fc" : ventana.borde
                        Text { x: 18; y: 16; text: modelData.n; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 18 }
                        Text { x: 18; y: 48; width: parent.width - 36; wrapMode: Text.WordWrap; text: modelData.d; color: ventana.apagado; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 12 }
                        Text { visible: modelData.a; anchors { right: parent.right; rightMargin: 16; top: parent.top; topMargin: 18 } text: "activo"; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ventana.aplicar(modelData.c) }
                    }
                }
            }
            Text { width: parent.width; wrapMode: Text.WordWrap; visible: ventana.est.ok_perfiles === "0"
                text: "no encuentro power-profiles-daemon: los perfiles no se pueden cambiar."; color: ventana.aviso; font.family: "Inter"; font.pixelSize: 12 }
        }

        // 2: biblioteca
        Column {
            visible: ventana.pagina === 2
            width: parent.width; height: parent.height; spacing: 14
            Titulo { t: "biblioteca"; s: ventana.juegos.length > 0 ? ventana.juegos.length + " juegos de steam instalados" : "los juegos de steam instalados aparecen acá." }
            Row {
                spacing: 12
                Boton { texto: "abrir steam"; principal: true; onPulsado: ventana.sh("flatpak run com.valvesoftware.Steam || steam") }
                Boton { texto: "proton-ge"; onPulsado: ventana.sh("flatpak run net.davidotek.pupgg") }
            }
            Rectangle {
                visible: ventana.juegos.length === 0
                width: parent.width; height: 120; radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                Column { anchors.centerIn: parent; spacing: 6
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: ventana.est.ok_steam === "1" ? "todavía no hay juegos instalados" : "steam se instala solo cuando hay internet"
                        color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 14 }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "instalalos desde steam y volvé acá"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                }
            }
            ListView {
                visible: ventana.juegos.length > 0
                width: parent.width; height: parent.height - 170
                clip: true; spacing: 8
                model: ventana.juegos
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; height: 56; radius: 12
                    color: ventana.grafito; border.width: 1; border.color: ventana.borde
                    Text { x: 18; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 260; elide: Text.ElideRight
                        text: modelData.nombre; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 15 }
                    Text { anchors { right: parent.right; rightMargin: 130; verticalCenter: parent.verticalCenter } text: (modelData.mb / 1024).toFixed(1) + " gb"
                        color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                    Boton { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } height: 32; texto: "jugar"
                        onPulsado: ventana.sh("flatpak run com.valvesoftware.Steam steam://rungameid/" + modelData.id + " || steam steam://rungameid/" + modelData.id) }
                }
            }
        }

        // 3: overlay
        Column {
            visible: ventana.pagina === 3
            width: parent.width; spacing: 18
            Titulo { t: "overlay"; s: "fps y temperaturas encima del juego, con mangohud." }
            Row {
                spacing: 12
                Boton { texto: "apagado"; marcado: ventana.overlay === "apagado"; onPulsado: ventana.ponerOverlay("apagado") }
                Boton { texto: "solo fps"; marcado: ventana.overlay === "fps"; onPulsado: ventana.ponerOverlay("fps") }
                Boton { texto: "completo"; marcado: ventana.overlay === "completo"; onPulsado: ventana.ponerOverlay("completo") }
            }
            Rectangle {
                width: parent.width; height: 150; radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                Column { x: 18; y: 16; width: parent.width - 36; spacing: 8
                    Text { text: "cómo usarlo"; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 15 }
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: ventana.apagado; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 12
                        text: "en steam, abrí las propiedades del juego y en opciones de lanzamiento poné:" }
                    Rectangle { width: parent.width; height: 32; radius: 8; color: "#66050f14"; border.width: 1; border.color: "#1ae0f2fe"
                        Text { anchors.centerIn: parent; text: "mangohud gamemoderun %command%"; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: ventana.apagado; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 11
                        text: "el overlay solo funciona en programas que no vienen de flatpak sin la extensión de mangohud. con la versión flatpak de steam usá solo gamemoderun %command%." }
                }
            }
        }

        // 4: diagnostico
        Column {
            visible: ventana.pagina === 4
            width: parent.width; spacing: 10
            Titulo { t: "diagnóstico"; s: "lo que hace falta para jugar bien, y qué falta." }
            Repeater {
                model: [
                    { k: "ok_driver", t: "driver de nvidia cargado", si: "funcionando", no: "sin driver: instalá con vos-nvidia" },
                    { k: "ok_x11", t: "sesión x11", si: "activa", no: "estás en wayland (la resolución propia necesita x11)" },
                    { k: "ok_steam", t: "steam", si: "instalado", no: "se instala solo con internet" },
                    { k: "ok_gamemode", t: "gamemode", si: "instalado", no: "falta el paquete gamemode" },
                    { k: "ok_mangohud", t: "mangohud", si: "instalado", no: "falta el paquete mangohud" },
                    { k: "ok_zram", t: "memoria comprimida (zram)", si: "activa", no: "no activa: reiniciá o revisá zram-generator" },
                    { k: "ok_mapcount", t: "límite de memoria mapeada", si: "alto (steamos)", no: "bajo: algunos juegos pueden cerrarse" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool bien: ventana.est[modelData.k] === "1"
                    readonly property bool sabido: ventana.est[modelData.k] !== undefined
                    width: parent.width; height: 40; radius: 10; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                    Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4
                        color: !sabido ? "#4de0f2fe" : (bien ? ventana.exito : ventana.aviso) }
                    Text { x: 36; anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 13 }
                    Text { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } text: !sabido ? "…" : (bien ? modelData.si : modelData.no)
                        color: bien ? ventana.exito : ventana.aviso; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                }
            }
            Text { text: "kernel " + (ventana.est.kernel || "?") + "  ·  disco " + (ventana.est.disco || "?"); color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
            Row {
                spacing: 12
                Boton { texto: "actualizar programas"; principal: true
                    onPulsado: ventana.sh("konsole --hold -e sh -c 'sudo /usr/bin/vos-programas actualizar'") }
                Boton { texto: "instalar driver nvidia"; visible: ventana.est.ok_driver === "0"
                    onPulsado: ventana.sh("konsole --hold -e /usr/bin/vos-nvidia") }
            }
        }
    }
}
