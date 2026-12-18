// Centro de juegos de V-OS: telemetria, rendimiento, biblioteca, perfiles por juego, overlay, benchmark, ajustes del sistema,
// drivers, diagnostico y actualizaciones. Los datos salen de /usr/lib/vos/juegos-estado y las acciones de /usr/lib/vos/juegos-accion.
import QtQuick
import QtQuick.Window
import org.kde.plasma.plasma5support as P5Support
import "file:///usr/share/vos/qml" as VOS

Window {
    id: ventana
    width: 1100
    height: 720
    minimumWidth: 980
    minimumHeight: 640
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
    readonly property color teal: "#0d7a72"

    property int pagina: 0
    property var est: ({})
    property var juegos: []
    property var lento: ({})
    property var discos: []
    property int vuelta: 0
    property var cbs: ({})
    property var histCpu: []
    property var histGpu: []
    property int intervalo: 3000

    readonly property var paginas: [
        { t: "Dashboard", s: "apps", h: "Dashboard", d: "Resumen general del hardware y telemetría en tiempo real" },
        { t: "Performance", s: "monitoring", h: "Performance Center", d: "Perfiles de rendimiento, CPU governor, prioridades y memoria" },
        { t: "Game Library", s: "deployed_code", h: "Game Library", d: "Biblioteca de Steam y juegos manuales en un solo lugar" },
        { t: "Game Profiles", s: "tune", h: "Game Profiles", d: "Perfiles automáticos por juego al iniciar y cerrar" },
        { t: "Hardware Monitor", s: "desktop_windows", h: "Hardware Monitor", d: "Sensores reales, almacenamiento y métricas detalladas" },
        { t: "Overlay", s: "visibility", h: "FPS & Performance Overlay", d: "Posición y métricas visibles en pantalla (MangoHud)" },
        { t: "Benchmarks", s: "equalizer", h: "Benchmark Center", d: "Pruebas de rendimiento y comparación de perfiles" },
        { t: "System Tweaks", s: "terminal", h: "System Tweaks", d: "Parámetros de kernel, servicios y memoria virtual" },
        { t: "Drivers", s: "package_2", h: "Driver Manager", d: "Estado del driver NVIDIA, OpenGL, Vulkan y CUDA" },
        { t: "Diagnostics", s: "shield_person", h: "Diagnostics Center", d: "Detección de cuellos de botella e informes" },
        { t: "Updates", s: "download", h: "Update Manager", d: "Paquetes de Debian 13, Vector Core y V-OS" },
        { t: "Settings", s: "settings", h: "Settings", d: "Intervalo de muestreo e inicio automático" }
    ]
    readonly property var nombresPerfil: ["Silencioso", "Equilibrado", "Rendimiento"]
    readonly property var clavesPerfil: ["power-saver", "balanced", "performance"]

    function num(k) { return est[k] === undefined || est[k] === "" ? -1 : parseFloat(est[k]) }
    function color(p) { return p > 85 ? error : (p > 60 ? aviso : acento) }
    function gb(mb) { return (mb / 1024).toFixed(1) }
    readonly property bool juegoActivo: est.juego === "1"
    readonly property var jugando: est.jugando ? { id: est.jugando.split("|")[0], seg: parseInt(est.jugando.split("|")[1]) } : null
    property bool hayGpu: num("gpu") >= 0

    // ---------- datos y acciones ----------
    P5Support.DataSource {
        id: ejecutar
        engine: "executable"
        onNewData: (orden, datos) => {
            var cb = ventana.cbs[orden]
            if (cb) { cb(datos["stdout"]); delete ventana.cbs[orden] }
            disconnectSource(orden)
        }
    }
    function correr(cmd, cb) {
        var c = cmd + " #x" + (++vuelta)
        if (cb) cbs[c] = cb
        ejecutar.connectSource(c)
    }
    function sh(cmd) { correr(cmd, null) }
    function accion(args) { sh("/usr/lib/vos/juegos-accion " + args) }
    function comilla(t) { return "'" + String(t).replace(/'/g, "’") + "'" }

    function leer() {
        correr("/usr/lib/vos/juegos-estado", function (txt) {
            var m = {}, j = []
            txt.split("\n").forEach(function (l) {
                var i = l.indexOf("="); if (i <= 0) return
                var k = l.slice(0, i), v = l.slice(i + 1)
                if (k === "steamjuego") { var c = v.split("|"); j.push({ origen: "Steam", clave: c[0], id: c[0], nombre: c[1], mb: parseInt(c[2]) }) }
                else m[k] = v
            })
            if (m.perfil === undefined) return
            var h1 = histCpu.slice(-39), h2 = histGpu.slice(-39)
            h1.push(Math.max(0, parseFloat(m.cpu || 0))); h2.push(m.gpu !== undefined ? parseFloat(m.gpu) : 0)
            histCpu = h1; histGpu = h2
            ventana.juegos = j
            ventana.est = m
            if (m.intervalo && !intervaloLeido) { intervaloLeido = true; var ms = parseInt(m.intervalo); if (ms > 0) intervalo = ms }
            alCambiarEstado()
        })
    }
    property bool intervaloLeido: false
    function leerLento() {
        correr("/usr/lib/vos/juegos-estado lento", function (txt) {
            var m = {}, d = []
            txt.split("\n").forEach(function (l) {
                var i = l.indexOf("="); if (i <= 0) return
                var k = l.slice(0, i), v = l.slice(i + 1)
                if (k === "disco") { var c = v.split("|"); d.push({ n: c[0], tam: c[1], modelo: c[2], tipo: c[3] }) } else m[k] = v
            })
            ventana.lento = m; ventana.discos = d
        })
    }
    Timer { id: pronto; interval: 700; onTriggered: ventana.leer() }
    Timer { interval: ventana.intervalo; running: true; repeat: true; triggeredOnStart: true; onTriggered: ventana.leer() }
    function aplicar(cmd) { sh(cmd); pronto.restart() }

    // ---------- modo juego, perfiles por juego ----------
    property bool visto: false
    property bool esperando: false
    property string previoPerfil: ""
    property bool previoJuego: false
    property bool restaurarAlSalir: true

    property var perfiles: []
    property var manuales: []
    property bool cargado: false
    readonly property var todos: juegos.concat(manuales.map(function (m) { return { origen: "Manual", clave: "m:" + m.nombre, nombre: m.nombre, cmd: m.cmd, mb: 0 } }))
    function perfilDe(clave) { for (var i = 0; i < perfiles.length; i++) if (perfiles[i].clave === clave) return perfiles[i]; return null }
    function nombreDe(id) { for (var i = 0; i < juegos.length; i++) if (juegos[i].id === id) return juegos[i].nombre; return "juego de steam" }
    function guardarPerfiles(lista) { perfiles = lista; accion("perfiles " + comilla(JSON.stringify(lista))) }
    function guardarManuales(lista) { manuales = lista; accion("manuales " + comilla(JSON.stringify(lista))) }

    function lanzar(j) {
        var p = perfilDe(j.clave)
        if (p && p.activo) {
            previoPerfil = est.perfil || "balanced"; previoJuego = juegoActivo; restaurarAlSalir = p.restaurar
            esperando = j.origen === "Steam" && p.restaurar; visto = false
            sh("powerprofilesctl set " + p.perfil + "; /usr/bin/vos-juego " + (p.juego ? "on" : "off"))
        }
        if (j.origen === "Steam") sh("flatpak run com.valvesoftware.Steam steam://rungameid/" + j.id + " || steam steam://rungameid/" + j.id)
        else sh(j.cmd)
        pronto.restart()
    }
    function alCambiarEstado() {
        if (!cargado) {
            cargado = true
            try { perfiles = est.perfilesjson ? JSON.parse(est.perfilesjson) : [] } catch (e) { perfiles = [] }
            try { manuales = est.manualesjson ? JSON.parse(est.manualesjson) : [] } catch (e) { manuales = [] }
            cargarOverlay(); sincronizar(true); leerLento()
        }
        if (jugando) visto = true
        else if (visto && esperando) {
            visto = false; esperando = false
            sh("powerprofilesctl set " + previoPerfil + "; /usr/bin/vos-juego " + (previoJuego ? "on" : "off"))
            pronto.restart()
        }
        sincronizar(false)
    }

    // ---------- pagina Performance (cambios pendientes) ----------
    property string pPerfil: "balanced"
    property bool pJuego: false
    property string pGob: ""
    property int pRenice: 0
    property bool pBaloo: false
    property bool manual: false
    property bool sucio: false
    readonly property var valoresRenice: [-1, 5, 10, 15]
    readonly property var etiquetasRenice: ["Predeterminada de gamemode", "Alta (nice -5)", "Alta (nice -10)", "Máxima (nice -15)"]
    readonly property var gobernadores: est.gobernadores ? est.gobernadores.trim().split(" ") : []
    function sincronizar(fuerza) {
        if (sucio && !fuerza) return
        pPerfil = est.perfil && est.perfil !== "?" ? est.perfil : "balanced"
        pJuego = juegoActivo
        pGob = est.gobernador || ""
        var r = est.renice ? parseInt(est.renice) : -1
        pRenice = Math.max(0, valoresRenice.indexOf(r))
        pBaloo = est.baloo !== undefined && est.baloo.indexOf("suspend") < 0 && est.baloo !== ""
        manual = false
    }
    function aplicarPerfiles() {
        var c = "powerprofilesctl set " + pPerfil + "; /usr/bin/vos-juego " + (pJuego ? "on" : "off")
        if (valoresRenice[pRenice] > 0) c += "; /usr/lib/vos/juegos-accion renice " + valoresRenice[pRenice]
        if (pGob && pGob !== est.gobernador && manual) c += "; /usr/lib/vos/juegos-accion governor " + pGob
        c += "; /usr/lib/vos/juegos-accion baloo " + (pBaloo ? "on" : "off")
        sh(c); sucio = false; pronto.restart()
    }
    function revertir() { sucio = false; sincronizar(true) }
    readonly property int tarjetaPerfil: manual ? 4 : (pJuego && pPerfil === "performance" ? 3 : Math.max(0, clavesPerfil.indexOf(pPerfil)))

    // ---------- overlay (MangoHud) ----------
    property bool oActivo: false
    property string oPos: "top-left"
    property bool oFps: true
    property bool oGpu: true
    property bool oCpu: true
    property bool oRam: true
    property bool oVram: false
    function cargarOverlay() {
        var t = ";" + (est.mango || "")
        oActivo = (est.mango || "").length > 3
        function tiene(x) { return t.indexOf(";" + x + ";") >= 0 }
        if (oActivo) { oFps = tiene("fps") || tiene("fps_only"); oGpu = tiene("gpu_stats"); oCpu = tiene("cpu_stats"); oRam = tiene("ram"); oVram = tiene("vram") }
        var m = t.match(/position=([a-z-]+)/); if (m) oPos = m[1]
    }
    function escribirOverlay() {
        var l = []
        if (oActivo) {
            if (oFps) { l.push("fps"); l.push("frametime") } else l.push("fps_only=0")
            if (oGpu) { l.push("gpu_stats"); l.push("gpu_temp") }
            if (oCpu) { l.push("cpu_stats"); l.push("cpu_temp") }
            if (oRam) l.push("ram")
            if (oVram) l.push("vram")
            l.push("position=" + oPos); l.push("background_alpha=0.4"); l.push("font_size=18")
        }
        accion("overlay " + comilla(l.join(";")))
    }

    // ---------- benchmark, actualizaciones, informe ----------
    property bool midiendo: false
    property var bench: ({})
    property var historial: []
    property var actualizaciones: []
    property bool buscandoAct: false
    property string informe: ""
    function leerHistorial() {
        correr("tail -n 8 \"$HOME/.config/vos/benchmarks.csv\" 2>/dev/null | grep -v '^fecha'", function (t) {
            var h = []
            t.split("\n").forEach(function (l) { var c = l.split(","); if (c.length >= 5) h.push({ f: c[0], p: c[1], h: c[2], u: parseInt(c[3]), t: parseInt(c[4]) }) })
            ventana.historial = h.reverse()
        })
    }
    function correrBench() {
        midiendo = true
        correr("/usr/lib/vos/benchmark", function (t) {
            var m = {}
            t.split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) m[l.slice(0, i)] = l.slice(i + 1) })
            ventana.bench = m; ventana.midiendo = false; ventana.leerHistorial()
        })
    }
    function buscarActualizaciones() {
        buscandoAct = true
        correr("apt list --upgradable 2>/dev/null | tail -n +2 | head -30", function (t) {
            var a = []
            t.split("\n").forEach(function (l) {
                var m = l.match(/^([^\/]+)\/\S+ (\S+) \S+ \[upgradable from: ([^\]]+)\]/)
                if (m) a.push({ n: m[1], nuevo: m[2], viejo: m[3] })
            })
            ventana.actualizaciones = a; ventana.buscandoAct = false
        })
    }
    onPaginaChanged: {
        if (pagina === 4 || pagina === 8) leerLento()
        if (pagina === 6) leerHistorial()
        if (pagina === 10) buscarActualizaciones()
    }

    // ---------- componentes ----------
    component Boton: Rectangle {
        id: b
        property string texto
        property bool principal: false
        property bool marcado: false
        signal pulsado()
        width: t.implicitWidth + 32; height: 36; radius: 8
        color: principal ? (m.containsMouse ? "#9be0ff" : ventana.acento) : (marcado ? "#267dd3fc" : (m.containsMouse ? "#1ae0f2fe" : "#33050f14"))
        border.width: principal ? 0 : 1; border.color: marcado ? "#997dd3fc" : ventana.borde
        Text { id: t; anchors.centerIn: parent; text: b.texto; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light
            color: b.principal ? ventana.sobreAcento : (b.marcado ? ventana.acento : ventana.escarcha) }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.pulsado() }
    }
    component Chk: Rectangle {
        id: c
        property bool activo: false
        signal cambiado(bool v)
        width: 20; height: 20; radius: 5
        color: activo ? ventana.teal : "transparent"; border.width: 1; border.color: activo ? "#2dd4bf" : ventana.borde
        VOS.Icono { visible: c.activo; anchors.centerIn: parent; nombre: "check"; tinta: "#ffffff"; implicitWidth: 14; implicitHeight: 14 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: c.cambiado(!c.activo) }
    }
    component Selector: Item {
        id: sel
        property var modelo: []
        property int indice: 0
        property bool abierto: false
        signal elegido(int i)
        height: 38
        z: abierto ? 100 : 0
        Rectangle {
            anchors.fill: parent; radius: 8; color: "#66050f14"; border.width: 1; border.color: sel.abierto ? "#997dd3fc" : ventana.borde
            Text { x: 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 44; elide: Text.ElideRight
                text: sel.modelo[sel.indice] !== undefined ? sel.modelo[sel.indice] : ""; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13 }
            VOS.Icono { nombre: "chevron_right"; rotation: 90; tinta: ventana.apagado; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } implicitWidth: 16; implicitHeight: 16 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sel.abierto = !sel.abierto }
        }
        Rectangle {
            visible: sel.abierto; y: parent.height + 4; width: parent.width; height: sel.modelo.length * 34 + 8; radius: 8
            color: "#0d2833"; border.width: 1; border.color: ventana.borde
            Column {
                x: 4; y: 4; width: parent.width - 8
                Repeater {
                    model: sel.modelo
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: parent.width; height: 34; radius: 6
                        color: sel.indice === index ? "#267dd3fc" : (mo.containsMouse ? "#1ae0f2fe" : "transparent")
                        Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13 }
                        MouseArea { id: mo; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { sel.abierto = false; sel.elegido(index) } }
                    }
                }
            }
        }
    }
    component Caja: Rectangle {
        id: caja
        property string titulo
        property string lateral
        property color tintaLateral: ventana.acento
        default property alias contenido: cuerpo.data
        implicitHeight: cuerpo.implicitHeight + (titulo ? 62 : 36)
        radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
        Text { visible: caja.titulo !== ""; x: 20; y: 16; text: caja.titulo; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 17 }
        Text { visible: caja.lateral !== ""; anchors { right: parent.right; rightMargin: 20; top: parent.top; topMargin: 19 } text: caja.lateral
            color: caja.tintaLateral; font.family: "JetBrains Mono"; font.pixelSize: 12 }
        Column { id: cuerpo; x: 20; y: caja.titulo ? 52 : 18; width: parent.width - 40; spacing: 10 }
    }
    component Dato: Item {
        property string k; property string v; property color tinta: ventana.escarcha
        width: parent ? parent.width : 100; height: 26
        Text { text: k; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
        Text { x: parent.width * 0.42; width: parent.width * 0.58; elide: Text.ElideRight; text: v; color: tinta; font.family: "JetBrains Mono"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
    }
    component Medidor: Rectangle {
        id: med
        property string titulo; property string valor; property string detalle; property real fraccion: -1
        property color tinta: ventana.acento
        height: 128; radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
        Text { x: 18; y: 16; width: parent.width - 36; elide: Text.ElideRight; text: med.titulo; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 14 }
        Text { x: 18; y: 52; text: med.valor; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 30 }
        Text { anchors { right: parent.right; rightMargin: 18; top: parent.top; topMargin: 64 } text: med.detalle; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
        Rectangle { visible: med.fraccion >= 0; x: 18; y: parent.height - 24; width: parent.width - 36; height: 5; radius: 3; color: "#1ae0f2fe"
            Rectangle { width: parent.width * Math.max(0, Math.min(1, med.fraccion)); height: parent.height; radius: 3; color: med.tinta
                Behavior on width { NumberAnimation { duration: 300 } } } }
    }

    // ---------- encabezado ----------
    Rectangle {
        id: encabezado
        width: parent.width; height: 52; color: "#0a0a1d26"
        Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 8; color: "#1f7dd3fc"; border.width: 1; border.color: "#667dd3fc"
            Text { anchors.centerIn: parent; text: "V"; color: ventana.acento; font.family: "Inter"; font.pixelSize: 16 } }
        Text { id: tit; x: 58; anchors.verticalCenter: parent.verticalCenter; text: "V-OS Control"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 16 }
        Rectangle { id: insignia; x: tit.x + tit.width + 14; anchors.verticalCenter: parent.verticalCenter; width: ti.implicitWidth + 24; height: 26; radius: 6; color: "#1a7dd3fc"; border.width: 1; border.color: "#667dd3fc"
            Text { id: ti; anchors.centerIn: parent; text: "Debian 13 · Vector Core"; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 11 } }
        Rectangle { x: insignia.x + insignia.width + 18; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: ventana.borde }
        Text { x: insignia.x + insignia.width + 36; anchors.verticalCenter: parent.verticalCenter; text: ventana.paginas[ventana.pagina].h; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 14 }
        Rectangle {
            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
            width: gm.implicitWidth + 44; height: 34; radius: 8
            color: ventana.juegoActivo ? "#267dd3fc" : (gma.containsMouse ? "#1ae0f2fe" : "transparent"); border.width: 1; border.color: ventana.juegoActivo ? "#997dd3fc" : ventana.borde
            VOS.Icono { nombre: "play_arrow"; tinta: ventana.juegoActivo ? ventana.acento : ventana.apagado; x: 12; anchors.verticalCenter: parent.verticalCenter; implicitWidth: 16; implicitHeight: 16 }
            Text { id: gm; x: 34; anchors.verticalCenter: parent.verticalCenter; text: "Gaming Mode: " + (ventana.juegoActivo ? "Activo" : "Apagado")
                color: ventana.juegoActivo ? ventana.acento : ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 }
            MouseArea { id: gma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: ventana.aplicar("/usr/bin/vos-juego " + (ventana.juegoActivo ? "off" : "on")) }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: ventana.borde }
    }

    // ---------- barra de telemetria ----------
    Rectangle {
        id: telemetria
        y: encabezado.height; width: parent.width; height: 42; color: "#08050f14"
        Row {
            x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 22
            Row { spacing: 8; anchors.verticalCenter: parent.verticalCenter
                Rectangle { width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter; color: ventana.jugando ? ventana.exito : "#4de0f2fe" }
                Text { text: ventana.jugando ? ventana.nombreDe(ventana.jugando.id) : "sin juego"; color: ventana.jugando ? ventana.acento : ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
            Row { spacing: 6; anchors.verticalCenter: parent.verticalCenter
                Text { text: "CPU"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                Text { text: ventana.num("cpu") < 0 ? "—" : Math.round(ventana.num("cpu")) + "%"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12; font.bold: true }
                Text { visible: ventana.num("cputemp") >= 0; text: ventana.num("cputemp") + "°C"; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
            Row { spacing: 6; anchors.verticalCenter: parent.verticalCenter
                Text { text: "GPU"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                Text { text: ventana.hayGpu ? Math.round(ventana.num("gpu")) + "%" : "—"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12; font.bold: true }
                Text { visible: ventana.hayGpu; text: ventana.num("gputemp") + "°C"; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
            Row { spacing: 6; anchors.verticalCenter: parent.verticalCenter
                Text { text: "RAM"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                Text { text: ventana.num("ramusada") < 0 ? "—" : ventana.gb(ventana.num("ramusada")) + "/" + Math.round(ventana.num("ramtotal") / 1024) + "G"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12; font.bold: true }
                Text { visible: ventana.hayGpu; text: "· VRAM " + ventana.gb(ventana.num("vramusada")) + "G"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
            Row { spacing: 6; anchors.verticalCenter: parent.verticalCenter; visible: ventana.num("gpuw") >= 0
                Text { text: "PWR"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                Text { text: ventana.num("gpuw") + " W"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12; font.bold: true } }
        }
        Row {
            anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
            spacing: 6
            Text { text: "Perfil:"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
            Text { text: ventana.juegoActivo && ventana.est.perfil === "performance" ? "Extreme" : ({ "power-saver": "Silent", "balanced": "Balanced", "performance": "Performance" }[ventana.est.perfil] || "—")
                color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 11 }
            Text { text: "· Vector Core" + (ventana.est.vcore ? " v" + ventana.est.vcore : ""); color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: ventana.borde }
    }

    // ---------- barra lateral ----------
    Rectangle {
        id: lateral
        y: telemetria.y + telemetria.height; width: 232; height: parent.height - y
        color: "#0a0a1d26"
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: ventana.borde }
        Column {
            x: 12; y: 14; width: parent.width - 24; spacing: 2
            Repeater {
                model: ventana.paginas
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: parent.width; height: 38; radius: 8
                    color: ventana.pagina === index ? "#1f7dd3fc" : (ma.containsMouse ? "#0fe0f2fe" : "transparent")
                    border.width: ventana.pagina === index ? 1 : 0; border.color: "#667dd3fc"
                    VOS.Icono { nombre: modelData.s; tinta: ventana.pagina === index ? ventana.acento : ventana.apagado
                        x: 14; anchors.verticalCenter: parent.verticalCenter; implicitWidth: 18; implicitHeight: 18 }
                    Text { x: 46; anchors.verticalCenter: parent.verticalCenter; text: modelData.t
                        color: ventana.pagina === index ? ventana.escarcha : ventana.apagado; font.family: "Inter"; font.pixelSize: 14 }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ventana.pagina = index }
                }
            }
        }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: pie.top; bottomMargin: 10 } height: 1; color: ventana.borde }
        Column {
            id: pie
            x: 18; width: parent.width - 36; anchors.bottom: parent.bottom; anchors.bottomMargin: 18; spacing: 8
            Item { width: parent.width; height: 16
                Text { text: "Perfil activo"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                Text { anchors.right: parent.right; text: ventana.juegoActivo && ventana.est.perfil === "performance" ? "Extreme" : ({ "power-saver": "Silent", "balanced": "Balanced", "performance": "Performance" }[ventana.est.perfil] || "—")
                    color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
            Item { width: parent.width; height: 16
                Text { text: "Vector Core"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                Text { anchors.right: parent.right; text: ventana.est.vcore ? "v" + ventana.est.vcore + " · OK" : "no instalado"; color: ventana.est.vcore ? ventana.exito : ventana.aviso; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
        }
    }

    // ---------- contenido ----------
    Item {
        id: contenido
        anchors { left: lateral.right; right: parent.right; top: lateral.top; bottom: parent.bottom; margins: 26 }

        Column {
            id: cabecera
            width: parent.width; spacing: 4
            Text { text: ventana.paginas[ventana.pagina].h; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 21 }
            Text { text: ventana.paginas[ventana.pagina].d; color: ventana.apagado; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 14 }
        }
        Rectangle { id: linea; y: cabecera.height + 12; width: parent.width; height: 1; color: ventana.borde }
        Item {
            id: cuerpoPaginas
            y: linea.y + 20; width: parent.width; height: parent.height - y

            // 0: Dashboard
            Item {
                visible: ventana.pagina === 0
                anchors.fill: parent
                Row {
                    id: filaSuperior
                    width: parent.width; spacing: 16
                    Rectangle {
                        width: parent.width * 0.64 - 8; height: 168; radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                        Rectangle { x: 20; y: 20; width: 56; height: 56; radius: 12; color: "#1f7dd3fc"; border.width: 1; border.color: "#667dd3fc"
                            VOS.Icono { anchors.centerIn: parent; nombre: "play_arrow"; tinta: ventana.acento; implicitWidth: 28; implicitHeight: 28 } }
                        Row { x: 92; y: 20; spacing: 10
                            Text { text: ventana.jugando ? ventana.nombreDe(ventana.jugando.id) : "Ningún juego en ejecución"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 21 }
                            Rectangle { visible: ventana.jugando !== null; width: ej.implicitWidth + 20; height: 24; radius: 6; color: "#1a6ee7b7"; border.width: 1; border.color: "#666ee7b7"; anchors.verticalCenter: parent.verticalCenter
                                Text { id: ej; anchors.centerIn: parent; text: "En ejecución"; color: ventana.exito; font.family: "JetBrains Mono"; font.pixelSize: 11 } }
                            Rectangle { visible: ventana.juegoActivo; width: gm2.implicitWidth + 20; height: 24; radius: 6; color: "#1a7dd3fc"; border.width: 1; border.color: "#667dd3fc"; anchors.verticalCenter: parent.verticalCenter
                                Text { id: gm2; anchors.centerIn: parent; text: "Gaming Mode · Activo"; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 11 } }
                        }
                        Text { x: 92; y: 54; text: (ventana.est.sesion === "x11" ? "KDE Plasma X11" : "KDE Plasma " + (ventana.est.sesion || "")) + " · Vector Core · Perfil: " +
                            ({ "power-saver": "Silent", "balanced": "Balanced", "performance": "Performance" }[ventana.est.perfil] || "—")
                            color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                        Row { x: 20; y: 100; spacing: 48
                            Column { spacing: 4
                                Text { text: "Tiempo jugando"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                                Text { text: ventana.jugando ? Math.floor(ventana.jugando.seg / 3600) + " h " + Math.floor(ventana.jugando.seg % 3600 / 60) + " min" : "—"
                                    color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 26 } }
                            Column { spacing: 4
                                Text { text: "Frecuencia CPU"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                                Text { text: ventana.num("mhz") > 0 ? (ventana.num("mhz") / 1000).toFixed(2) + " GHz" : "—"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 26 } }
                        }
                    }
                    Rectangle {
                        width: parent.width * 0.36 - 8; height: 168; radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                        readonly property int fallos: ["ok_driver", "ok_gamemode", "ok_mangohud", "ok_zram", "ok_mapcount", "ok_perfiles"].filter(function (k) { return ventana.est[k] === "0" }).length
                        Text { x: 20; y: 18; text: "Estado del sistema"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 15 }
                        Row { anchors { right: parent.right; rightMargin: 20; top: parent.top; topMargin: 20 } spacing: 6
                            Rectangle { width: 7; height: 7; radius: 4; anchors.verticalCenter: parent.verticalCenter; color: parent.parent.fallos === 0 ? ventana.exito : ventana.aviso }
                            Text { text: parent.parent.fallos === 0 ? "Óptimo" : parent.parent.fallos + " por revisar"; color: parent.parent.fallos === 0 ? ventana.exito : ventana.aviso; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
                        Grid { x: 20; y: 80; columns: 2; columnSpacing: 22; rowSpacing: 10
                            Row { spacing: 8; Text { text: "Base:"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 } Text { text: "Debian 13"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
                            Row { spacing: 8; Text { text: "Kernel:"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 } Text { text: (ventana.est.kernel || "?").split("-")[0]; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
                            Row { spacing: 8; Text { text: "Driver:"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 } Text { text: ventana.est.nvidia || "—"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
                            Row { spacing: 8; Text { text: "Sesión:"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 } Text { text: ventana.est.sesion || "?"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
                        }
                    }
                }
                Row {
                    id: filaMedidores
                    y: filaSuperior.height + 16; width: parent.width; spacing: 14
                    readonly property real ancho: (width - 42) / 4
                    Medidor { width: parent.ancho; titulo: "CPU · " + (ventana.est.cpumodelo || "").replace(/\(R\)|\(TM\)|Processor|CPU/g, "").replace(/\s+/g, " ").trim()
                        valor: ventana.num("cpu") < 0 ? "—" : Math.round(ventana.num("cpu")) + "%"
                        detalle: (ventana.num("mhz") > 0 ? (ventana.num("mhz") / 1000).toFixed(2) + " GHz" : "") + (ventana.num("cputemp") >= 0 ? " · " + ventana.num("cputemp") + "°C" : "")
                        fraccion: ventana.num("cpu") / 100; tinta: ventana.color(ventana.num("cpu")) }
                    Medidor { width: parent.ancho; titulo: "GPU · " + (ventana.est.gpumodelo || "sin datos").replace(/NVIDIA Corporation|\[|\]/g, "").trim()
                        valor: ventana.hayGpu ? Math.round(ventana.num("gpu")) + "%" : "—"
                        detalle: ventana.hayGpu ? (ventana.num("gpumhz") > 0 ? ventana.num("gpumhz") + " MHz · " : "") + ventana.num("gputemp") + "°C" : "sin driver"
                        fraccion: ventana.hayGpu ? ventana.num("gpu") / 100 : -1; tinta: ventana.color(ventana.num("gpu")) }
                    Medidor { width: parent.ancho; titulo: "RAM & VRAM"
                        valor: ventana.num("ramusada") < 0 ? "—" : ventana.gb(ventana.num("ramusada")) + " GB"
                        detalle: ventana.hayGpu ? "VRAM " + ventana.gb(ventana.num("vramusada")) + "/" + Math.round(ventana.num("vramtotal") / 1024) + " GB" : "de " + ventana.gb(ventana.num("ramtotal")) + " GB"
                        fraccion: ventana.num("ramusada") / Math.max(1, ventana.num("ramtotal")); tinta: ventana.exito }
                    Medidor { width: parent.ancho; titulo: "Consumo energético"
                        valor: ventana.num("gpuw") >= 0 ? ventana.num("gpuw") + " W" : "—"
                        detalle: ventana.num("gpuw") >= 0 ? "Sensor GPU" : "sin sensor"
                        fraccion: ventana.num("gpuw") >= 0 ? ventana.num("gpuw") / Math.max(1, ventana.num("gpulimite")) : -1; tinta: ventana.aviso }
                }
                Rectangle {
                    y: filaSuperior.height + 16 + 128 + 16; width: parent.width; height: parent.height - y; radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                    Text { x: 20; y: 14; text: "Gráfico de rendimiento en tiempo real"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 16 }
                    Text { x: 20; y: 38; text: "Muestreo cada " + (ventana.intervalo / 1000) + " s — CPU y GPU"; color: ventana.apagado; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 12 }
                    Row { anchors { right: parent.right; rightMargin: 20; top: parent.top; topMargin: 18 } spacing: 18
                        Row { spacing: 6; Rectangle { width: 12; height: 2; color: ventana.acento; anchors.verticalCenter: parent.verticalCenter } Text { text: "GPU %"; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 11 } }
                        Row { spacing: 6; Rectangle { width: 12; height: 2; color: ventana.exito; anchors.verticalCenter: parent.verticalCenter } Text { text: "CPU %"; color: ventana.exito; font.family: "JetBrains Mono"; font.pixelSize: 11 } }
                    }
                    Canvas {
                        id: grafico
                        x: 20; y: 66; width: parent.width - 40; height: parent.height - 66 - 16
                        Connections { target: ventana; function onHistCpuChanged() { grafico.requestPaint() } }
                        onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
                        onPaint: {
                            var c = getContext("2d"); c.reset()
                            c.strokeStyle = "#1ae0f2fe"; c.lineWidth = 1; c.setLineDash([4, 4])
                            for (var g = 1; g < 4; g++) { var yy = Math.round(height * g / 4) + 0.5; c.beginPath(); c.moveTo(0, yy); c.lineTo(width, yy); c.stroke() }
                            c.setLineDash([])
                            function linea(datos, col) {
                                if (datos.length < 2) return
                                c.strokeStyle = col; c.lineWidth = 2; c.beginPath()
                                for (var i = 0; i < datos.length; i++) {
                                    var x = width * i / 39, y = height - 6 - (height - 12) * Math.min(100, datos[i]) / 100
                                    if (i === 0) c.moveTo(x, y); else c.lineTo(x, y)
                                }
                                c.stroke()
                            }
                            if (ventana.hayGpu) linea(ventana.histGpu, "#7dd3fc")
                            linea(ventana.histCpu, "#6ee7b7")
                        }
                    }
                }
            }

            // 1: Performance
            Item {
                visible: ventana.pagina === 1
                anchors.fill: parent
                Row {
                    id: tarjetasPerfil
                    width: parent.width; spacing: 12
                    readonly property real ancho: (width - 48) / 5
                    Repeater {
                        model: [
                            { n: "Silent", d: "Mínimo ruido y consumo", ic: "volume_off", p: "power-saver", j: false },
                            { n: "Balanced", d: "Uso mixto · lo de todos los días", ic: "tune", p: "balanced", j: false },
                            { n: "Performance", d: "Gaming estable · CPU a tope", ic: "monitoring", p: "performance", j: false },
                            { n: "Extreme", d: "Rendimiento + sin compositor (X11)", ic: "power_settings_new", p: "performance", j: true },
                            { n: "Custom", d: "Ajuste manual", ic: "edit_note", p: "", j: false }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            width: tarjetasPerfil.ancho; height: 118; radius: 12
                            color: ventana.tarjetaPerfil === index ? "#1a7dd3fc" : (pm.containsMouse ? "#120ae0f2fe" : "#33050f14")
                            border.width: 1; border.color: ventana.tarjetaPerfil === index ? "#997dd3fc" : ventana.borde
                            VOS.Icono { nombre: modelData.ic; tinta: ventana.tarjetaPerfil === index ? ventana.acento : ventana.escarcha; x: 16; y: 16; implicitWidth: 20; implicitHeight: 20 }
                            Text { x: 16; y: 48; text: modelData.n; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 15 }
                            Text { x: 16; y: 72; width: parent.width - 28; wrapMode: Text.WordWrap; text: modelData.d; color: ventana.tarjetaPerfil === index ? ventana.acento : ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ventana.sucio = true
                                    if (modelData.p === "") { ventana.manual = true; return }
                                    ventana.manual = false; ventana.pPerfil = modelData.p; ventana.pJuego = modelData.j
                                } }
                        }
                    }
                }
                Row {
                    y: tarjetasPerfil.height + 18; width: parent.width; spacing: 16
                    Caja {
                        width: parent.width * 0.52 - 8; z: 5
                        titulo: "CPU Governor & Prioridades"
                        Text { text: "CPU Governor"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                        Selector { width: parent.width; z: 30
                            modelo: ventana.gobernadores.length ? ventana.gobernadores : ["no disponible"]
                            indice: Math.max(0, ventana.gobernadores.indexOf(ventana.pGob))
                            onElegido: (i) => { ventana.pGob = ventana.gobernadores[i]; ventana.manual = true; ventana.sucio = true } }
                        Text { text: "Prioridad de procesos del juego (gamemode)"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                        Selector { width: parent.width; z: 20; modelo: ventana.etiquetasRenice; indice: ventana.pRenice
                            onElegido: (i) => { ventana.pRenice = i; ventana.sucio = true } }
                        Text { text: "Gestión de energía"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                        Selector { width: parent.width; z: 10; modelo: ventana.nombresPerfil; indice: Math.max(0, ventana.clavesPerfil.indexOf(ventana.pPerfil))
                            onElegido: (i) => { ventana.pPerfil = ventana.clavesPerfil[i]; ventana.sucio = true } }
                    }
                    Caja {
                        width: parent.width * 0.48 - 8
                        titulo: "Memoria, segundo plano y compositor"
                        Item { width: parent.width; height: 52
                            Column { spacing: 3; Text { text: "ZRAM (memoria comprimida)"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 14 }
                                Text { text: ventana.est.ok_zram === "1" ? "Activa: más margen de RAM al jugar" : "Inactiva: se activa al reiniciar"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 12 } }
                            Chk { anchors.right: parent.right; activo: ventana.est.ok_zram === "1"; opacity: 0.6 } }
                        Item { width: parent.width; height: 52
                            Column { spacing: 3; Text { text: "Suspender indexador (Baloo)"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 14 }
                                Text { text: "Pausa el indexado de archivos mientras jugás"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 12 } }
                            Chk { anchors.right: parent.right; activo: !ventana.pBaloo; onCambiado: (v) => { ventana.pBaloo = !v; ventana.sucio = true } } }
                        Item { width: parent.width; height: 52
                            Column { spacing: 3; Text { text: "Modo juego (sin compositor)"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 14 }
                                Text { text: ventana.est.sesion === "x11" ? "Apaga los efectos del escritorio al jugar" : "Solo apaga el compositor en la sesión X11"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 12 } }
                            Chk { anchors.right: parent.right; activo: ventana.pJuego; onCambiado: (v) => { ventana.pJuego = v; ventana.sucio = true } } }
                    }
                }
                Row {
                    anchors { right: parent.right; bottom: parent.bottom } spacing: 12
                    Boton { texto: "Revertir cambios"; onPulsado: ventana.revertir() }
                    Boton { texto: "Aplicar configuración"; principal: true; onPulsado: ventana.aplicarPerfiles() }
                }
            }

            // 2: Game Library
            Item {
                id: bib
                visible: ventana.pagina === 2
                anchors.fill: parent
                property string filtro: "Todos"
                property bool agregando: false
                readonly property var lista: ventana.todos.filter(function (j) { return filtro === "Todos" || j.origen === filtro })
                Row {
                    id: filtros
                    spacing: 10
                    Repeater {
                        model: ["Todos", "Steam", "Manual"]
                        delegate: Boton { required property string modelData; texto: modelData === "Todos" ? "Todos (" + ventana.todos.length + ")" : modelData
                            marcado: bib.filtro === modelData; onPulsado: bib.filtro = modelData }
                    }
                }
                Row {
                    anchors.right: parent.right; spacing: 10
                    Boton { texto: "Detectar juegos"; onPulsado: ventana.leer() }
                    Boton { texto: "+ Agregar manual"; marcado: true; onPulsado: bib.agregando = !bib.agregando }
                }
                Rectangle {
                    id: formManual
                    visible: bib.agregando
                    y: 48; width: parent.width; height: 56; radius: 10; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                    Rectangle { x: 14; y: 11; width: 220; height: 34; radius: 8; color: "#66050f14"; border.width: 1; border.color: ventana.borde
                        TextInput { id: campoNombre; anchors.fill: parent; anchors.margins: 9; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13; clip: true
                            Text { visible: campoNombre.text === ""; text: "Nombre del juego"; color: ventana.apagado; font: campoNombre.font } } }
                    Rectangle { x: 246; y: 11; width: parent.width - 246 - 140; height: 34; radius: 8; color: "#66050f14"; border.width: 1; border.color: ventana.borde
                        TextInput { id: campoCmd; anchors.fill: parent; anchors.margins: 9; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12; clip: true
                            Text { visible: campoCmd.text === ""; text: "Comando (ej: /opt/juego/run.sh)"; color: ventana.apagado; font: campoCmd.font } } }
                    Boton { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } texto: "Guardar"; principal: true
                        onPulsado: {
                            if (campoNombre.text.trim() === "" || campoCmd.text.trim() === "") return
                            var l = ventana.manuales.slice(); l.push({ nombre: campoNombre.text.trim(), cmd: campoCmd.text.trim() })
                            ventana.guardarManuales(l); campoNombre.text = ""; campoCmd.text = ""; bib.agregando = false
                        } }
                }
                Flickable {
                    y: bib.agregando ? 118 : 56; width: parent.width; height: parent.height - y
                    contentHeight: rejilla.height; clip: true
                    Grid {
                        id: rejilla
                        width: parent.width
                        columns: Math.max(1, Math.floor((width + 14) / 244)); spacing: 14
                        readonly property real ancho: (width - spacing * (columns - 1)) / columns
                        Repeater {
                            model: bib.lista
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool corriendo: ventana.jugando !== null && modelData.id === ventana.jugando.id
                                width: rejilla.ancho; height: 176; radius: 12; color: ventana.grafito; border.width: 1; border.color: corriendo ? "#996ee7b7" : ventana.borde
                                Rectangle { width: parent.width; height: 56; radius: 12; color: "#0e2a37"
                                    Rectangle { y: 40; width: parent.width; height: 16; color: "#0e2a37" } }
                                Rectangle { x: 14; y: 18; width: ins.implicitWidth + 18; height: 24; radius: 6; color: "#66050f14"
                                    Text { id: ins; anchors.centerIn: parent; text: modelData.origen; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 11 } }
                                Text { anchors { right: parent.right; rightMargin: 14; top: parent.top; topMargin: 23 } text: modelData.mb > 0 ? ventana.gb(modelData.mb) + " GB" : ""
                                    color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                                Text { x: 14; y: 68; width: parent.width - 28; elide: Text.ElideRight; text: modelData.nombre; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 16 }
                                Text { x: 14; y: 96; width: parent.width - 28; elide: Text.ElideRight
                                    text: ventana.perfilDe(modelData.clave) ? "perfil: " + ventana.nombresPerfil[Math.max(0, ventana.clavesPerfil.indexOf(ventana.perfilDe(modelData.clave).perfil))].toLowerCase() + (ventana.perfilDe(modelData.clave).juego ? " + modo juego" : "") : "sin perfil propio"
                                    color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                                Boton { x: 14; y: 126; width: parent.width - 28; texto: corriendo ? "En ejecución" : "Iniciar juego"; marcado: corriendo
                                    onPulsado: ventana.lanzar(modelData) }
                            }
                        }
                    }
                    Text {
                        visible: bib.lista.length === 0; y: 40; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                        text: ventana.est.ok_steam === "1" ? "Todavía no hay juegos. Instalalos desde Steam o agregá uno manual." : "Steam se instala solo cuando hay internet. Mientras, podés agregar juegos manuales."
                        color: ventana.apagado; font.family: "Inter"; font.pixelSize: 14
                    }
                }
            }

            // 3: Game Profiles
            Item {
                id: paginaPerfiles
                visible: ventana.pagina === 3
                anchors.fill: parent
                property int sel: 0
                readonly property var juego: ventana.todos.length > 0 ? ventana.todos[Math.min(sel, ventana.todos.length - 1)] : null
                property var borrador: ({ perfil: "performance", juego: false, opciones: "", restaurar: true, activo: true })
                function cargar() {
                    var p = juego ? ventana.perfilDe(juego.clave) : null
                    borrador = p ? { perfil: p.perfil, juego: p.juego, opciones: p.opciones || "", restaurar: p.restaurar, activo: p.activo }
                        : { perfil: "performance", juego: false, opciones: "", restaurar: true, activo: true }
                }
                onJuegoChanged: cargar()
                onVisibleChanged: if (visible) cargar()
                Caja {
                    id: listaPerfiles
                    width: parent.width * 0.32 - 8; height: parent.height - 8
                    titulo: "Juegos"; lateral: ventana.perfiles.length + " con perfil"
                    Flickable {
                        width: parent.width; height: listaPerfiles.height - 90; contentHeight: colJ.height; clip: true
                        Column { id: colJ; width: parent.width; spacing: 6
                            Repeater {
                                model: ventana.todos
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    width: parent.width; height: 42; radius: 8
                                    color: paginaPerfiles.sel === index ? "#267dd3fc" : (jm.containsMouse ? "#1ae0f2fe" : "transparent")
                                    border.width: paginaPerfiles.sel === index ? 1 : 0; border.color: "#997dd3fc"
                                    Text { x: 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 44; elide: Text.ElideRight; text: modelData.nombre; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 14 }
                                    Rectangle { visible: ventana.perfilDe(modelData.clave) !== null; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } width: 7; height: 7; radius: 4; color: ventana.exito }
                                    MouseArea { id: jm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: paginaPerfiles.sel = index }
                                }
                            }
                        }
                    }
                }
                Caja {
                    x: parent.width * 0.32 + 8; width: parent.width * 0.68 - 8
                    visible: paginaPerfiles.juego !== null
                    titulo: paginaPerfiles.juego ? "Perfil: " + paginaPerfiles.juego.nombre : ""
                    lateral: paginaPerfiles.borrador.activo ? "Auto-activación habilitada" : "Auto-activación apagada"
                    tintaLateral: paginaPerfiles.borrador.activo ? ventana.exito : ventana.apagado
                    Row { width: parent.width; spacing: 16
                        Column { width: (parent.width - 16) / 2; spacing: 8; z: 20
                            Text { text: "Perfil de energía"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                            Selector { width: parent.width; modelo: ventana.nombresPerfil; indice: Math.max(0, ventana.clavesPerfil.indexOf(paginaPerfiles.borrador.perfil))
                                onElegido: (i) => { var b = paginaPerfiles.borrador; b.perfil = ventana.clavesPerfil[i]; paginaPerfiles.borrador = b } } }
                        Column { width: (parent.width - 16) / 2; spacing: 8; z: 10
                            Text { text: "Modo juego (sin compositor en X11)"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                            Selector { width: parent.width; modelo: ["No", "Sí"]; indice: paginaPerfiles.borrador.juego ? 1 : 0
                                onElegido: (i) => { var b = paginaPerfiles.borrador; b.juego = i === 1; paginaPerfiles.borrador = b } } }
                    }
                    Text { text: "Opciones de lanzamiento (para pegar en Steam)"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                    Rectangle { width: parent.width; height: 38; radius: 8; color: "#66050f14"; border.width: 1; border.color: ventana.borde
                        TextInput { id: campoOpc; anchors.fill: parent; anchors.margins: 11; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12; clip: true
                            text: paginaPerfiles.borrador.opciones
                            onTextEdited: { var b = paginaPerfiles.borrador; b.opciones = text; paginaPerfiles.borrador = b }
                            Text { visible: campoOpc.text === ""; text: "gamemoderun mangohud %command%"; color: ventana.apagado; font: campoOpc.font } } }
                    Item { width: parent.width; height: 30
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Restaurar el perfil del escritorio al cerrar el juego (solo Steam)"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13 }
                        Chk { anchors.right: parent.right; activo: paginaPerfiles.borrador.restaurar
                            onCambiado: (v) => { var b = paginaPerfiles.borrador; b.restaurar = v; paginaPerfiles.borrador = b } } }
                    Item { width: parent.width; height: 30
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Aplicar este perfil al tocar «Iniciar juego»"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13 }
                        Chk { anchors.right: parent.right; activo: paginaPerfiles.borrador.activo
                            onCambiado: (v) => { var b = paginaPerfiles.borrador; b.activo = v; paginaPerfiles.borrador = b } } }
                    Row { spacing: 12
                        Boton { texto: "Guardar perfil"; principal: true
                            onPulsado: {
                                var j = paginaPerfiles.juego, b = paginaPerfiles.borrador
                                var l = ventana.perfiles.filter(function (p) { return p.clave !== j.clave })
                                l.push({ clave: j.clave, perfil: b.perfil, juego: b.juego, opciones: b.opciones, restaurar: b.restaurar, activo: b.activo })
                                ventana.guardarPerfiles(l)
                            } }
                        Boton { texto: "Borrar perfil"; visible: paginaPerfiles.juego && ventana.perfilDe(paginaPerfiles.juego.clave) !== null
                            onPulsado: { var j = paginaPerfiles.juego; ventana.guardarPerfiles(ventana.perfiles.filter(function (p) { return p.clave !== j.clave })) } }
                    }
                }
                Text { visible: paginaPerfiles.juego === null; x: parent.width * 0.32 + 30; y: 30; width: parent.width * 0.6; wrapMode: Text.WordWrap
                    text: "Todavía no hay juegos. Agregá alguno en Game Library para poder darle un perfil."; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 14 }
            }

            // 4: Hardware Monitor
            Item {
                visible: ventana.pagina === 4
                anchors.fill: parent
                Row {
                    width: parent.width; spacing: 16
                    Caja { width: parent.width / 2 - 8; titulo: "Procesador y memoria"
                        Dato { k: "Modelo"; v: (ventana.est.cpumodelo || "?").replace(/\(R\)|\(TM\)/g, "") }
                        Dato { k: "Núcleos / hilos"; v: (ventana.est.nucleos || "?") + "C / " + (ventana.est.hilos || "?") + "T" }
                        Dato { k: "Reloj actual / máx"; v: (ventana.num("mhz") > 0 ? (ventana.num("mhz") / 1000).toFixed(2) : "—") + " / " + (ventana.num("mhzmax") > 0 ? (ventana.num("mhzmax") / 1000).toFixed(2) : (ventana.lento.mhzmax > 0 ? (ventana.lento.mhzmax / 1000).toFixed(2) : "—")) + " GHz" }
                        Dato { k: "Temperatura"; v: ventana.num("cputemp") >= 0 ? ventana.num("cputemp") + " °C" : "sin sensor"; tinta: ventana.num("cputemp") >= 0 ? ventana.escarcha : ventana.aviso }
                        Dato { k: "RAM"; v: ventana.gb(ventana.num("ramtotal")) + " GB" + (ventana.lento.ramtipo ? " " + ventana.lento.ramtipo : "") }
                        Dato { k: "Swap (zram)"; v: ventana.est.ok_zram === "1" ? "activo" : "inactivo" }
                    }
                    Caja { width: parent.width / 2 - 8; titulo: "Gráficos y almacenamiento"
                        Dato { k: "GPU"; v: (ventana.est.gpumodelo || "?").replace(/NVIDIA Corporation|Corporation/g, "").trim() }
                        Dato { k: "VRAM"; v: ventana.hayGpu ? ventana.gb(ventana.num("vramusada")) + " / " + ventana.gb(ventana.num("vramtotal")) + " GB" : "sin driver"; tinta: ventana.hayGpu ? ventana.escarcha : ventana.aviso }
                        Dato { k: "Reloj GPU"; v: ventana.num("gpumhz") > 0 ? ventana.num("gpumhz") + " MHz" : "—" }
                        Dato { k: "Temperatura GPU"; v: ventana.hayGpu ? ventana.num("gputemp") + " °C" : "—" }
                        Repeater { model: ventana.discos
                            delegate: Dato { required property var modelData; k: modelData.n + " (" + modelData.tipo + ")"; v: modelData.tam + (modelData.modelo ? " · " + modelData.modelo : "") } }
                    }
                }
            }

            // 5: Overlay
            Item {
                visible: ventana.pagina === 5
                anchors.fill: parent
                Row {
                    width: parent.width; spacing: 16
                    Caja {
                        width: parent.width * 0.46 - 8; titulo: "Configuración del overlay"
                        Item { width: parent.width; height: 30
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "Mostrar overlay en los juegos"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 14 }
                            Row { anchors.right: parent.right; spacing: 8; anchors.verticalCenter: parent.verticalCenter
                                Chk { activo: ventana.oActivo; onCambiado: (v) => { ventana.oActivo = v; ventana.escribirOverlay() } }
                                Text { text: "Activo"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter } } }
                        Text { text: "Posición"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                        Flow { width: parent.width; spacing: 8
                            Repeater {
                                model: [["top-left", "Superior izquierda"], ["top-right", "Superior derecha"], ["bottom-left", "Inferior izquierda"], ["bottom-right", "Inferior derecha"]]
                                delegate: Boton { required property var modelData; texto: modelData[1]; marcado: ventana.oPos === modelData[0]
                                    onPulsado: { ventana.oPos = modelData[0]; ventana.escribirOverlay() } }
                            }
                        }
                        Text { text: "Métricas"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                        Flow { width: parent.width; spacing: 8
                            Boton { texto: "FPS"; marcado: ventana.oFps; onPulsado: { ventana.oFps = !ventana.oFps; ventana.escribirOverlay() } }
                            Boton { texto: "GPU"; marcado: ventana.oGpu; onPulsado: { ventana.oGpu = !ventana.oGpu; ventana.escribirOverlay() } }
                            Boton { texto: "CPU"; marcado: ventana.oCpu; onPulsado: { ventana.oCpu = !ventana.oCpu; ventana.escribirOverlay() } }
                            Boton { texto: "RAM"; marcado: ventana.oRam; onPulsado: { ventana.oRam = !ventana.oRam; ventana.escribirOverlay() } }
                            Boton { texto: "VRAM"; marcado: ventana.oVram; onPulsado: { ventana.oVram = !ventana.oVram; ventana.escribirOverlay() } }
                        }
                        Text { width: parent.width; wrapMode: Text.WordWrap; color: ventana.apagado; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 12
                            text: "En Steam, opciones de lanzamiento: mangohud %command%. Con la versión Flatpak de Steam hace falta la extensión de MangoHud." }
                    }
                    Rectangle {
                        width: parent.width * 0.54 - 8; height: 330; radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                        Text { x: 20; y: 16; text: "Vista previa"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 17 }
                        Rectangle {
                            id: prev
                            visible: ventana.oActivo
                            x: ventana.oPos.indexOf("left") >= 0 ? 20 : parent.width - width - 20
                            y: ventana.oPos.indexOf("top") >= 0 ? 60 : parent.height - height - 20
                            width: pc.implicitWidth + 28; height: pc.implicitHeight + 24; radius: 8; color: "#99050f14"; border.width: 1; border.color: "#667dd3fc"
                            Column { id: pc; x: 14; y: 12; spacing: 4
                                Text { visible: ventana.oFps; text: "— FPS · — ms"; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 13 }
                                Text { visible: ventana.oGpu; text: "GPU " + (ventana.hayGpu ? Math.round(ventana.num("gpu")) + "% · " + ventana.num("gputemp") + "°C" : "—"); color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 13 }
                                Text { visible: ventana.oCpu; text: "CPU " + Math.round(ventana.num("cpu")) + "%" + (ventana.num("cputemp") >= 0 ? " · " + ventana.num("cputemp") + "°C" : ""); color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 13 }
                                Text { visible: ventana.oRam; text: "RAM " + ventana.gb(ventana.num("ramusada")) + " GB"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 13 }
                                Text { visible: ventana.oVram; text: "VRAM " + (ventana.hayGpu ? ventana.gb(ventana.num("vramusada")) + " GB" : "—"); color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 13 }
                            }
                        }
                        Text { visible: !ventana.oActivo; anchors.centerIn: parent; text: "overlay apagado"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 13 }
                    }
                }
            }

            // 6: Benchmarks
            Item {
                visible: ventana.pagina === 6
                anchors.fill: parent
                Rectangle {
                    id: bcab
                    width: parent.width; height: 80; radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                    Text { x: 20; y: 16; text: "Vector Core Benchmark Suite"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 17 }
                    Text { x: 20; y: 44; text: "Prueba de CPU (SHA-256, ~8 s) para comparar tus perfiles de energía"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                    Row { anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } spacing: 10
                        Boton { texto: ventana.midiendo ? "Midiendo…" : "Ejecutar benchmark"; marcado: true; onPulsado: if (!ventana.midiendo) ventana.correrBench() }
                        Boton { texto: "Exportar CSV"; onPulsado: ventana.sh("cp \"$HOME/.config/vos/benchmarks.csv\" \"$HOME/benchmarks-vos.csv\"") } }
                }
                Row {
                    y: bcab.height + 16; id: bfila; width: parent.width; spacing: 16
                    readonly property real ancho: (width - 32) / 3
                    Repeater {
                        model: [
                            { t: "Un hilo (MB/s)", v: ventana.bench.uno || "—", c: ventana.acento },
                            { t: "Todos los hilos (MB/s)", v: ventana.bench.todos || "—", c: ventana.exito },
                            { t: "Perfil medido", v: ({ "power-saver": "Silent", "balanced": "Balanced", "performance": "Performance" }[ventana.bench.perfil] || ventana.bench.perfil || "—"), c: ventana.escarcha }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: bfila.ancho; height: 110; radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                            Text { x: 20; y: 18; text: modelData.t; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                            Text { x: 20; y: 44; text: modelData.v; color: modelData.c; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 38 }
                        }
                    }
                }
                Caja {
                    y: bcab.height + 16 + 110 + 16; width: parent.width; titulo: "Historial"; lateral: "últimas " + ventana.historial.length
                    Text { visible: ventana.historial.length === 0; text: "Todavía no corriste ninguna prueba. Cambiá de perfil y repetila para comparar."; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                    Repeater { model: ventana.historial
                        delegate: Item { required property var modelData; width: parent.width; height: 24
                            Text { text: modelData.f; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                            Text { x: parent.width * 0.25; text: modelData.p; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                            Text { x: parent.width * 0.5; text: modelData.u + " MB/s (1 hilo)"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                            Text { x: parent.width * 0.75; text: modelData.t + " MB/s (" + modelData.h + " hilos)"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 } }
                    }
                }
            }

            // 7: System Tweaks
            Item {
                visible: ventana.pagina === 7
                anchors.fill: parent
                Caja {
                    width: parent.width; titulo: "Kernel, scheduler y optimizaciones"
                    Grid {
                        width: parent.width; columns: 2; spacing: 12
                        readonly property real ancho: (width - 12) / 2
                        Repeater {
                            model: [
                                { t: "vm.swappiness = " + (ventana.est.swappiness || "?"), ok: ventana.est.swappiness === "100", r: "recomendado 100 (con zram)" },
                                { t: "split_lock_mitigate = " + (ventana.est.splitlock || "?"), ok: ventana.est.splitlock === "0", r: "recomendado 0" },
                                { t: "vm.max_map_count = " + (ventana.est.mapcount || "?"), ok: ventana.est.ok_mapcount === "1", r: "recomendado 2147483642" },
                                { t: "Transparent HugePages: " + (ventana.est.thp || "?"), ok: ventana.est.thp === "madvise" || ventana.est.thp === "always", r: "recomendado madvise" },
                                { t: "I/O scheduler: " + ((ventana.est.disco || "").split(" ")[1] || "?"), ok: ["kyber", "bfq", "none", "mq-deadline"].indexOf((ventana.est.disco || "").split(" ")[1]) >= 0, r: "kyber (SSD) / bfq (HDD)" },
                                { t: "gamemoded.service", ok: ventana.est.gamemoded === "active", r: ventana.est.gamemoded ? ventana.est.gamemoded : "se inicia al abrir un juego" },
                                { t: "zram (memoria comprimida)", ok: ventana.est.ok_zram === "1", r: "inactiva hasta reiniciar" },
                                { t: "MangoHud / GameMode", ok: ventana.est.ok_mangohud === "1" && ventana.est.ok_gamemode === "1", r: "falta instalar alguno" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                width: parent.ancho; height: 52; radius: 8; color: "#33050f14"; border.width: 1; border.color: ventana.borde
                                Text { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 150; elide: Text.ElideRight; text: modelData.t; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                                Text { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } text: modelData.ok ? "óptimo" : modelData.r
                                    color: modelData.ok ? ventana.exito : ventana.aviso; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                            }
                        }
                    }
                    Row { spacing: 12
                        Boton { texto: "Aplicar optimizaciones ahora"; principal: true; onPulsado: ventana.aplicar("pkexec sysctl --system") }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Se aplican solos en cada arranque; esto las recarga sin reiniciar."; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 12 } }
                }
            }

            // 8: Drivers
            Item {
                visible: ventana.pagina === 8
                anchors.fill: parent
                Caja {
                    width: parent.width; titulo: "Gráficos"
                    Grid {
                        width: parent.width; columns: 2; spacing: 12
                        readonly property real ancho: (width - 12) / 2
                        Repeater {
                            model: [
                                { t: "Driver NVIDIA (propietario)", v: ventana.est.nvidia ? ventana.est.nvidia + " · OK" : "no instalado", c: ventana.est.nvidia ? ventana.exito : ventana.aviso },
                                { t: "nvidia-drm modeset", v: ventana.lento.modeset === "Y" ? "activo" : (ventana.lento.modeset === "?" || !ventana.lento.modeset ? "sin módulo" : "apagado"), c: ventana.lento.modeset === "Y" ? ventana.exito : ventana.aviso },
                                { t: "OpenGL", v: ventana.lento.opengl || "—", c: ventana.acento },
                                { t: "Vulkan API", v: ventana.lento.vulkan || "—", c: ventana.acento },
                                { t: "CUDA", v: ventana.lento.cuda || "—", c: ventana.acento },
                                { t: "GPU detectada", v: (ventana.est.gpumodelo || "?").replace(/NVIDIA Corporation|Corporation/g, "").trim(), c: ventana.escarcha }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                width: parent.ancho; height: 52; radius: 8; color: "#33050f14"; border.width: 1; border.color: ventana.borde
                                Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                                Text { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } width: parent.width * 0.5; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
                                    text: modelData.v; color: modelData.c; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                            }
                        }
                    }
                    Row { spacing: 12
                        Boton { texto: ventana.est.nvidia ? "Reinstalar driver NVIDIA" : "Instalar driver NVIDIA"; principal: true; onPulsado: ventana.sh("konsole --hold -e /usr/bin/vos-nvidia") }
                        Boton { texto: "Actualizar datos"; onPulsado: ventana.leerLento() } }
                }
            }

            // 9: Diagnostics
            Item {
                visible: ventana.pagina === 9
                anchors.fill: parent
                readonly property var chequeos: [
                    { k: "ok_driver", t: "Driver de NVIDIA cargado", si: "funcionando", no: "sin driver: instalalo en Drivers" },
                    { k: "ok_x11", t: "Sesión X11", si: "activa", no: "estás en Wayland (la resolución propia necesita X11)" },
                    { k: "ok_steam", t: "Steam", si: "instalado", no: "se instala solo con internet" },
                    { k: "ok_gamemode", t: "GameMode", si: "instalado", no: "falta el paquete gamemode" },
                    { k: "ok_mangohud", t: "MangoHud", si: "instalado", no: "falta el paquete mangohud" },
                    { k: "ok_zram", t: "Memoria comprimida (zram)", si: "activa", no: "no activa: reiniciá" },
                    { k: "ok_mapcount", t: "Límite de memoria mapeada", si: "alto (como SteamOS)", no: "bajo: algunos juegos pueden cerrarse" }
                ]
                readonly property int fallos: chequeos.filter(function (c) { return ventana.est[c.k] === "0" }).length
                readonly property string cuello: {
                    if (!ventana.jugando) return "Abrí un juego para detectar cuellos de botella en vivo."
                    var c = ventana.num("cpu"), g = ventana.num("gpu")
                    if (c > 90) return "La CPU está al límite mientras jugás: es el cuello de botella."
                    if (g >= 0 && g < 60 && c > 70) return "La GPU no se aprovecha (" + Math.round(g) + "%) y la CPU está alta: posible cuello de botella de CPU."
                    if (g > 95) return "La GPU está al 100%: bajá la calidad gráfica si querés más fluidez."
                    return "Sin cuellos de botella evidentes."
                }
                Rectangle {
                    id: dcab
                    width: parent.width; height: 80; radius: 12; color: ventana.grafito; border.width: 1; border.color: ventana.borde
                    Text { x: 20; y: 16; text: "Diagnóstico del sistema"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 17 }
                    Text { x: 20; y: 44; width: parent.width - 220; elide: Text.ElideRight; text: parent.parent.cuello + (parent.parent.fallos > 0 ? "  ·  " + parent.parent.fallos + " cosas por revisar" : ""); color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                    Boton { anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } texto: "Generar informe"; marcado: true
                        onPulsado: ventana.correr("/usr/lib/vos/juegos-accion informe", function (t) { ventana.informe = t.trim() }) }
                }
                Text { visible: ventana.informe !== ""; y: dcab.height + 8; text: "Informe guardado en " + ventana.informe; color: ventana.exito; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                Column {
                    y: dcab.height + 30; width: parent.width; spacing: 8
                    Repeater {
                        model: parent.parent.chequeos
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool bien: ventana.est[modelData.k] === "1"
                            readonly property bool sabido: ventana.est[modelData.k] !== undefined
                            width: parent.width; height: 38; radius: 8; color: "#33050f14"; border.width: 1; border.color: ventana.borde
                            Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: !sabido ? "#4de0f2fe" : (bien ? ventana.exito : ventana.aviso) }
                            Text { x: 38; anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13 }
                            Text { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } text: !sabido ? "…" : (bien ? modelData.si : modelData.no)
                                color: bien ? ventana.exito : ventana.aviso; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                        }
                    }
                }
            }

            // 10: Updates
            Item {
                visible: ventana.pagina === 10
                anchors.fill: parent
                Caja {
                    width: parent.width; height: parent.height - 56
                    titulo: "Actualizaciones disponibles"
                    lateral: ventana.buscandoAct ? "buscando…" : ventana.actualizaciones.length + " paquetes"
                    Flickable {
                        width: parent.width; height: parent.parent.height - 90; contentHeight: colA.height; clip: true
                        Column { id: colA; width: parent.width; spacing: 8
                            Text { visible: !ventana.buscandoAct && ventana.actualizaciones.length === 0; text: "Todo al día (según la última lista de paquetes)."; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                            Repeater { model: ventana.actualizaciones
                                delegate: Rectangle { required property var modelData
                                    width: parent.width; height: 46; radius: 8; color: "#33050f14"; border.width: 1; border.color: ventana.borde
                                    Text { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 120; elide: Text.ElideRight; text: modelData.n + " " + modelData.viejo + " → " + modelData.nuevo
                                        color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                                    Text { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } text: "Lista"; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 12 } } }
                        }
                    }
                }
                Row {
                    anchors { right: parent.right; bottom: parent.bottom } spacing: 12
                    Boton { texto: "Buscar actualizaciones"; onPulsado: ventana.sh("konsole --hold -e sh -c 'sudo apt update'") }
                    Boton { texto: "Actualizar programas"; onPulsado: ventana.sh("konsole --hold -e sh -c 'sudo /usr/bin/vos-programas actualizar'") }
                    Boton { texto: "Actualizar todo"; principal: true; onPulsado: ventana.sh("konsole --hold -e sh -c 'sudo apt full-upgrade'") }
                }
            }

            // 11: Settings
            Item {
                visible: ventana.pagina === 11
                anchors.fill: parent
                Caja {
                    width: parent.width; titulo: "Preferencias del Centro de juegos"
                    Row { width: parent.width; spacing: 16
                        Column { width: (parent.width - 16) / 2; spacing: 8; z: 20
                            Text { text: "Intervalo de muestreo"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                            Selector { width: parent.width; modelo: ["1,5 segundos", "3 segundos", "5 segundos"]
                                indice: ventana.intervalo <= 1500 ? 0 : (ventana.intervalo >= 5000 ? 2 : 1)
                                onElegido: (i) => { ventana.intervalo = [1500, 3000, 5000][i]; ventana.accion("intervalo " + ventana.intervalo) } } }
                        Column { width: (parent.width - 16) / 2; spacing: 8; z: 10
                            Text { text: "Inicio automático"; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 13 }
                            Selector { width: parent.width; modelo: ["No abrir al iniciar sesión", "Abrir al iniciar sesión"]
                                indice: ventana.est.autoinicio === "1" ? 1 : 0
                                onElegido: (i) => { ventana.accion("autoinicio " + (i === 1 ? "on" : "off")); pronto.restart() } } }
                    }
                    Text { width: parent.width; wrapMode: Text.WordWrap; color: ventana.apagado; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 12
                        text: "Idioma: español. Los perfiles por juego se guardan en ~/.config/vos/juegos-perfiles.json." }
                }
            }
        }
    }
}
