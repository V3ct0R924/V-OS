// Reproductor (Nocturne): cubierta a la izquierda, cola a la derecha.
// Reproduce lo que haya en ~/Musica o ~/Música; no depende de otro programa.
import QtQuick
import QtQuick.Layouts
import QtMultimedia
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.mpris as Mpris
import "file:///usr/share/vos/qml" as VOS

PlasmoidItem {
    id: raiz
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    // ---- estado ----
    property var pistas: []          // [{ruta, titulo, artista, ext}]
    property int actual: -1
    property var duraciones: ({})    // ruta -> ms, se llena al reproducir cada tema
    readonly property bool suena: reproductor.playbackState === MediaPlayer.PlayingState

    // ---- lo que suena en otros programas (navegador, Spotify...) por MPRIS ----
    Mpris.Mpris2Model { id: mpris }
    readonly property var ext: mpris.currentPlayer
    readonly property bool usaExterno: !suena && ext !== null && ext !== undefined && ext.playbackStatus > Mpris.PlaybackStatus.Stopped
    readonly property bool extSuena: usaExterno && ext.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool reproduciendo: suena || extSuena
    Timer { interval: 1000; running: raiz.extSuena; repeat: true; onTriggered: raiz.ext.updatePosition() }

    function nombreLindo(ruta) {
        var f = ruta.split("/").pop().replace(/\.[^.]+$/, "")
        f = f.replace(/^\s*\d+\s*[-._)]\s*/, "").replace(/_/g, " ")
        return f.toLowerCase()
    }
    function carpetaDe(ruta) {
        var p = ruta.split("/")
        var c = p.length > 1 ? p[p.length - 2] : ""
        return (c === "Música" || c === "Musica" || c === "Music" || c === "") ? "" : c.toLowerCase()
    }
    function cargar(texto) {
        var lineas = texto.split("\n").filter(function (l) { return l.length > 0 })
        var nuevas = lineas.map(function (r) {
            return { ruta: r, titulo: nombreLindo(r), artista: carpetaDe(r), ext: r.split(".").pop().toLowerCase() }
        })
        var rutaActual = actual >= 0 && actual < pistas.length ? pistas[actual].ruta : ""
        var igual = nuevas.length === pistas.length && nuevas.every(function (p, i) { return p.ruta === pistas[i].ruta })
        if (igual) return
        pistas = nuevas
        var i = nuevas.findIndex(function (p) { return p.ruta === rutaActual })
        actual = i
    }
    function tocar(i) {
        if (i < 0 || i >= pistas.length) return
        if (ext && ext.playbackStatus === Mpris.PlaybackStatus.Playing) ext.Pause()   // no dos sonidos a la vez
        actual = i
        reproductor.source = "file://" + pistas[i].ruta
        reproductor.play()
    }
    function alternar() {
        if (usaExterno) { if (extSuena) ext.Pause(); else ext.Play(); return }
        if (pistas.length === 0) return
        if (actual < 0) { tocar(0); return }
        if (suena) reproductor.pause(); else reproductor.play()
    }
    function siguiente() { if (usaExterno) { ext.Next(); return }
        if (pistas.length) tocar((actual + 1) % pistas.length) }
    function anterior() {
        if (usaExterno) { ext.Previous(); return }
        if (!pistas.length) return
        if (reproductor.position > 4000) { reproductor.position = 0; return }
        tocar(actual <= 0 ? pistas.length - 1 : actual - 1)
    }
    function mmss(ms) {
        if (!(ms > 0)) return "--:--"
        var s = Math.floor(ms / 1000)
        return ("0" + Math.floor(s / 60)).slice(-2) + ":" + ("0" + (s % 60)).slice(-2)
    }

    MediaPlayer {
        id: reproductor
        audioOutput: AudioOutput { volume: 1.0 }
        onDurationChanged: () => {
            if (reproductor.duration > 0 && raiz.actual >= 0) {
                var d = raiz.duraciones; d[raiz.pistas[raiz.actual].ruta] = reproductor.duration; raiz.duraciones = d
            }
        }
        onMediaStatusChanged: () => { if (reproductor.mediaStatus === MediaPlayer.EndOfMedia) raiz.siguiente() }
    }

    P5Support.DataSource {
        id: buscador
        engine: "executable"
        onNewData: (orden, datos) => { raiz.cargar(datos["stdout"]); disconnectSource(orden) }
    }
    P5Support.DataSource {
        id: lanzador
        engine: "executable"
        onNewData: (orden, datos) => disconnectSource(orden)
    }
    function buscar() {
        buscador.connectSource("find -L \"$HOME/Música\" \"$HOME/Musica\" \"$HOME/Music\" -type f \\( -iname '*.mp3' -o -iname '*.flac' -o -iname '*.ogg' -o -iname '*.opus' -o -iname '*.wav' -o -iname '*.m4a' -o -iname '*.aac' \\) 2>/dev/null | sort -u #" + Date.now())
    }
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: raiz.buscar() }

    fullRepresentation: Item {
        id: tarjeta
        Layout.minimumWidth: 460; Layout.preferredWidth: 460; Layout.maximumWidth: 460
        Layout.minimumHeight: 236; Layout.preferredHeight: 236; Layout.maximumHeight: 236
        readonly property var pista: raiz.actual >= 0 ? raiz.pistas[raiz.actual] : null
        readonly property real avance: raiz.usaExterno ? (raiz.ext.length > 0 ? Math.min(1, raiz.ext.position / raiz.ext.length) : 0)
            : (reproductor.duration > 0 ? reproductor.position / reproductor.duration : 0)

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: "#d90a1d26"
            border.width: 1; border.color: "#26e0f2fe"
        }

        // ---------- cubierta ----------
        Rectangle {
            id: cubierta
            x: 12; y: 12; width: 168; height: parent.height - 24
            radius: 12
            border.width: 1; border.color: "#1ae0f2fe"
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0e3442" }
                GradientStop { position: 1.0; color: "#050f14" }
            }
            clip: true

            // portada de lo que suena afuera (por ejemplo la miniatura de un video)
            Image {
                id: portada
                anchors.fill: parent
                source: raiz.usaExterno && raiz.ext.artUrl ? raiz.ext.artUrl : ""
                fillMode: Image.PreserveAspectCrop
                visible: false
                asynchronous: true
            }
            Rectangle { id: mascara; anchors.fill: parent; radius: 11; visible: false; layer.enabled: true }
            MultiEffect {
                anchors.fill: parent
                source: portada
                visible: portada.status === Image.Ready
                opacity: 0.5
                maskEnabled: true
                maskSource: mascara
            }
            Rectangle {
                anchors.fill: parent; radius: 11; visible: portada.status === Image.Ready
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#59050f14" }
                    GradientStop { position: 0.5; color: "#a6050f14" }
                    GradientStop { position: 1.0; color: "#f2050f14" }
                }
            }

            // ondas
            Row {
                x: 14; y: 16; spacing: 3
                Repeater {
                    model: 5
                    Rectangle {
                        id: barra
                        width: 2; radius: 1; color: "#7dd3fc"
                        anchors.bottom: parent.bottom
                        height: raiz.reproduciendo ? alto : 3
                        property real alto: 3
                        Behavior on height { NumberAnimation { duration: 140 } }
                        Timer {
                            interval: 150 + index * 25; running: raiz.reproduciendo; repeat: true
                            onTriggered: barra.alto = 4 + Math.random() * 12
                        }
                    }
                }
                height: 16
            }
            Rectangle {
                visible: tarjeta.pista !== null || raiz.usaExterno
                anchors { top: parent.top; right: parent.right; margins: 12 }
                width: fmt.implicitWidth + 12; height: 18; radius: 4
                color: "transparent"; border.width: 1; border.color: "#59e0f2fe"
                Text {
                    id: fmt; anchors.centerIn: parent
                    text: raiz.usaExterno ? String(raiz.ext.identity).toLowerCase() : (tarjeta.pista ? tarjeta.pista.ext : "")
                    color: "#e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 10
                }
            }

            Column {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
                spacing: 2
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: raiz.usaExterno ? (raiz.ext.track || "sin título") : (tarjeta.pista ? tarjeta.pista.titulo : (raiz.pistas.length > 0 ? "listo para tocar" : "sin música"))
                    color: "#e0f2fe"; font.family: "Inter"; font.pixelSize: 16; font.weight: Font.Light
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: raiz.usaExterno ? (raiz.ext.artist || String(raiz.ext.identity).toLowerCase()) : tarjeta.pista ? (tarjeta.pista.artista !== "" ? tarjeta.pista.artista : "local") : (raiz.pistas.length > 0 ? "elegí una canción" : "~/música")
                    color: "#a6e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11
                }
                Item { width: 1; height: 8 }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14
                    Rectangle {
                        width: 28; height: 28; radius: 14; color: pa.containsMouse ? "#1ae0f2fe" : "transparent"
                        border.width: 1; border.color: "#26e0f2fe"
                        VOS.Icono { anchors.centerIn: parent; nombre: "skip_previous"; tinta: "#e0f2fe"; width: 14; height: 14 }
                        MouseArea { id: pa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: raiz.anterior() }
                    }
                    Rectangle {
                        width: 36; height: 36; radius: 18
                        color: pp.containsMouse ? "#4d7dd3fc" : "#337dd3fc"
                        border.width: 1; border.color: "#807dd3fc"
                        scale: pp.pressed ? 0.94 : 1
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on scale { NumberAnimation { duration: 100 } }
                        VOS.Icono { anchors.centerIn: parent; nombre: raiz.reproduciendo ? "pause" : "play_arrow"; tinta: "#e0f2fe"; width: 18; height: 18 }
                        MouseArea { id: pp; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: raiz.alternar() }
                    }
                    Rectangle {
                        width: 28; height: 28; radius: 14; color: pn.containsMouse ? "#1ae0f2fe" : "transparent"
                        border.width: 1; border.color: "#26e0f2fe"
                        VOS.Icono { anchors.centerIn: parent; nombre: "skip_next"; tinta: "#e0f2fe"; width: 14; height: 14 }
                        MouseArea { id: pn; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: raiz.siguiente() }
                    }
                }
            }
        }

        // ---------- cola ----------
        Item {
            id: derecha
            anchors { left: cubierta.right; leftMargin: 14; right: parent.right; rightMargin: 14; top: parent.top; topMargin: 14; bottom: parent.bottom; bottomMargin: 14 }

            Text {
                id: cab
                text: raiz.usaExterno ? "en otro programa" : "cola · " + ("0" + raiz.pistas.length).slice(-2)
                color: "#a6e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11
            }
            Text {
                anchors.right: parent.right
                text: raiz.usaExterno ? raiz.mmss(raiz.ext.position / 1000) + " / " + raiz.mmss(raiz.ext.length / 1000) : raiz.mmss(reproductor.position) + " / " + raiz.mmss(reproductor.duration)
                color: "#a6e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11
            }

            ListView {
                id: cola
                anchors { top: cab.bottom; topMargin: 10; left: parent.left; right: parent.right; bottom: barraTiempo.top; bottomMargin: 12 }
                visible: raiz.pistas.length > 0 && !raiz.usaExterno
                clip: true
                model: raiz.pistas
                boundsBehavior: Flickable.StopAtBounds
                currentIndex: raiz.actual
                onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: cola.width; height: 35
                    readonly property bool esta: index === raiz.actual
                    color: esta ? "#147dd3fc" : (fila.containsMouse ? "#0fe0f2fe" : "transparent")
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Rectangle { width: 2; height: parent.height; color: "#7dd3fc"; visible: parent.esta }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#0fe0f2fe" }
                    Text {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        text: ("0" + (index + 1)).slice(-2)
                        color: esta ? "#7dd3fc" : "#8ce0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11
                    }
                    Text {
                        x: 34; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 34 - 56; elide: Text.ElideRight
                        text: modelData.titulo
                        color: esta ? "#e0f2fe" : "#cce0f2fe"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Light
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: raiz.duraciones[modelData.ruta] ? raiz.mmss(raiz.duraciones[modelData.ruta]) : modelData.ext
                        color: esta ? "#7dd3fc" : "#8ce0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11
                    }
                    MouseArea { id: fila; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: raiz.tocar(index) }
                }
            }

            // lo que suena en otro programa
            Column {
                visible: raiz.usaExterno
                anchors { top: cab.bottom; topMargin: 22; left: parent.left; right: parent.right }
                spacing: 8
                VOS.Icono { anchors.horizontalCenter: parent.horizontalCenter; nombre: "music_note"; tinta: "#7dd3fc"; width: 24; height: 24 }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
                    text: raiz.usaExterno ? (raiz.ext.track || "sin título") : ""
                    color: "#e0f2fe"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light
                }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: raiz.usaExterno ? "desde " + String(raiz.ext.identity).toLowerCase() : ""
                    color: "#a6e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11
                }
                Rectangle {
                    visible: raiz.usaExterno && raiz.ext.canRaise
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: irT.implicitWidth + 24; height: 28; radius: 6
                    color: ir.containsMouse ? "#4d7dd3fc" : "#267dd3fc"; border.width: 1; border.color: "#4d7dd3fc"
                    Text { id: irT; anchors.centerIn: parent; text: "ir a la ventana"; color: "#7dd3fc"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Light }
                    MouseArea { id: ir; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: raiz.ext.Raise() }
                }
            }

            // sin musica
            Column {
                visible: raiz.pistas.length === 0 && !raiz.usaExterno
                anchors { top: cab.bottom; topMargin: 26; left: parent.left; right: parent.right }
                spacing: 8
                VOS.Icono { anchors.horizontalCenter: parent.horizontalCenter; nombre: "queue_music"; tinta: "#8ce0f2fe"; width: 24; height: 24 }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "no encontré música"
                    color: "#e0f2fe"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "copiá archivos a ~/Música"
                    color: "#a6e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: abrirT.implicitWidth + 24; height: 28; radius: 6
                    color: ab.containsMouse ? "#4d7dd3fc" : "#267dd3fc"; border.width: 1; border.color: "#4d7dd3fc"
                    Text { id: abrirT; anchors.centerIn: parent; text: "abrir carpeta"; color: "#7dd3fc"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Light }
                    MouseArea {
                        id: ab; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { lanzador.connectSource("mkdir -p \"$HOME/Música\"; xdg-open \"$HOME/Música\" #" + Date.now()); raiz.buscar() }
                    }
                }
            }

            // barra de tiempo
            Rectangle {
                id: barraTiempo
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 4; radius: 2; color: "#1ae0f2fe"
                Rectangle {
                    width: parent.width * tarjeta.avance; height: parent.height; radius: 2; color: "#7dd3fc"
                    Behavior on width { NumberAnimation { duration: 200 } }
                }
                MouseArea {
                    anchors { fill: parent; topMargin: -8; bottomMargin: -8 }
                    cursorShape: Qt.PointingHandCursor
                    enabled: raiz.usaExterno ? raiz.ext.canSeek : reproductor.seekable
                    onClicked: (m) => {
                        var f = Math.max(0, Math.min(1, m.x / width))
                        if (raiz.usaExterno) raiz.ext.position = raiz.ext.length * f
                        else reproductor.position = reproductor.duration * f
                    }
                }
            }
        }
    }
}
