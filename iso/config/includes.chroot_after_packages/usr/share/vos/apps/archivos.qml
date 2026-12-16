// Archivos de V-OS: explorador simple con el aspecto del sistema.
import QtQuick
import QtQuick.Window
import Qt.labs.folderlistmodel
import org.kde.plasma.plasma5support as P5Support
import "file:///usr/share/vos/qml" as VOS

Window {
    id: ventana
    width: 800
    height: 480
    minimumWidth: 640
    minimumHeight: 420
    visible: true
    color: "#050f14"
    title: "archivos — " + nombreDe(carpeta)

    readonly property color obsidiana: "#050f14"
    readonly property color grafito: "#0a1d26"
    readonly property color pizarra: "#1ae0f2fe"
    readonly property color escarcha: "#e0f2fe"
    readonly property color apagado: "#a6e0f2fe"
    readonly property color acento: "#7dd3fc"
    readonly property color sobreAcento: "#04202e"
    readonly property color contenedor: "#267dd3fc"
    readonly property color borde: "#26e0f2fe"
    readonly property color peligro: "#ff897d"

    property string casa: "/root"
    property string carpeta: ""
    property var historial: []
    property bool cuadricula: true
    property bool ocultos: false
    property string seleccion: ""
    property bool seleccionEsCarpeta: false
    property string modo: ""          // "", "nueva", "renombrar"
    property string aviso: ""
    property string discoNombre: "—"
    property string discoFs: ""
    property real discoUsado: 0
    property real discoTotal: 1

    function nombreDe(r) { var p = r.split("/").filter(function (x) { return x }); return p.length ? p[p.length - 1] : "/" }
    function padre(r) { var i = r.lastIndexOf("/"); return i <= 0 ? "/" : r.slice(0, i) }
    function ir(r, sinHistorial) {
        if (!sinHistorial && carpeta) historial = historial.concat([carpeta])
        carpeta = r; seleccion = ""; modo = ""
    }
    function atras() { if (historial.length) { var h = historial.slice(); var r = h.pop(); historial = h; ir(r, true) } }
    function abrirItem(ruta, esCarpeta) {
        if (esCarpeta) ir(ruta); else sh("xdg-open " + q(ruta))
    }
    function q(s) { return "'" + s.replace(/'/g, "'\\''") + "'" }
    function sh(c) { ejecutar.connectSource(c) }
    function iconoDe(nombre, esCarpeta) {
        if (esCarpeta) return "folder"
        var e = nombre.split(".").pop().toLowerCase()
        if (["png", "jpg", "jpeg", "webp", "gif", "svg", "bmp"].indexOf(e) >= 0) return "image"
        if (["mp3", "ogg", "flac", "wav", "m4a"].indexOf(e) >= 0) return "music_note"
        if (["mp4", "mkv", "webm", "avi", "mov"].indexOf(e) >= 0) return "videocam"
        if (["zip", "tar", "gz", "xz", "7z", "rar", "deb"].indexOf(e) >= 0) return "folder_zip"
        if (["py", "rs", "js", "qml", "sh", "c", "cpp", "h", "json", "toml", "html", "css"].indexOf(e) >= 0) return "code"
        if (["blend"].indexOf(e) >= 0) return "deployed_code"
        return "description"
    }

    P5Support.DataSource {
        id: ejecutar
        engine: "executable"
        onNewData: (orden, datos) => {
            if (orden.indexOf("#casa") >= 0) {
                var h = datos["stdout"].trim()
                if (h) { ventana.casa = h; if (!ventana.carpeta) ventana.ir(Qt.application.arguments.length > 2 && Qt.application.arguments[2].charAt(0) === "/" ? Qt.application.arguments[2] : h, true) }
            } else if (orden.indexOf("#disco") >= 0) {
                var d = datos["stdout"].trim().split(/\s+/)
                if (d.length >= 5) { ventana.discoNombre = d[0].split("/").pop(); ventana.discoFs = d[1]; ventana.discoTotal = parseFloat(d[2]); ventana.discoUsado = parseFloat(d[3]) }
            } else if (orden.indexOf("#fin") >= 0) {
                ventana.aviso = datos["exit code"] === 0 ? "" : "no se pudo completar la acción."
                lista.forceLayout && lista.forceLayout()
                var c = ventana.carpeta; ventana.carpeta = ""; ventana.carpeta = c
            }
            disconnectSource(orden)
        }
    }
    Component.onCompleted: { sh("echo $HOME #casa"); sh("df -T -B1 / | tail -1 #disco") }

    function accion(cmd) { sh(cmd + " #fin" + Date.now()) }
    function crear(nombre) { if (nombre) accion("mkdir -p " + q(carpeta + "/" + nombre)); modo = "" }
    function renombrar(nombre) { if (nombre && seleccion) accion("mv -n " + q(seleccion) + " " + q(carpeta + "/" + nombre)); modo = ""; seleccion = "" }
    function aPapelera() { if (seleccion) { accion("gio trash " + q(seleccion)); seleccion = "" } }

    component Boton: Rectangle {
        property string simbolo
        property bool activo: true
        property color tinta: ventana.escarcha
        signal pulsado()
        width: 30; height: 30; radius: 6
        opacity: activo ? 1 : 0.35
        color: m.containsMouse && activo ? ventana.pizarra : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        VOS.Icono { nombre: parent.simbolo; tinta: parent.tinta; implicitWidth: 16; implicitHeight: 16; anchors.centerIn: parent }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (parent.activo) parent.pulsado() }
    }

    // ---------- lateral ----------
    Rectangle {
        id: lateral
        width: 190
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        color: "#660a1d26"
        Rectangle { width: 1; height: parent.height; anchors.right: parent.right; color: ventana.borde }
        Text { x: 20; y: 16; text: "lugares"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
        Column {
            anchors { top: parent.top; topMargin: 38; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10 }
            spacing: 2
            Repeater {
                model: [
                    { t: "inicio", s: "home", r: "" }, { t: "escritorio", s: "web_asset", r: "/Escritorio" },
                    { t: "documentos", s: "description", r: "/Documentos" }, { t: "descargas", s: "download", r: "/Descargas" },
                    { t: "imágenes", s: "image", r: "/Imagenes" }, { t: "música", s: "music_note", r: "/Musica" },
                    { t: "videos", s: "videocam", r: "/Videos" }, { t: "sistema", s: "hard_drive", r: "SIS" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property string destino: modelData.r === "SIS" ? "/" : ventana.casa + modelData.r
                    width: parent.width; height: 32; radius: 6
                    border.width: ventana.carpeta === destino ? 1 : 0
                    border.color: "#407dd3fc"
                    color: ventana.carpeta === destino ? "#267dd3fc" : (h.containsMouse ? ventana.grafito : "transparent")
                    Behavior on color { ColorAnimation { duration: 120 } }
                    VOS.Icono { nombre: modelData.s; implicitWidth: 16; implicitHeight: 16; anchors.verticalCenter: parent.verticalCenter; x: 12
                        tinta: ventana.carpeta === destino ? "#e0f2fe" : ventana.apagado }
                    Text { x: 38; anchors.verticalCenter: parent.verticalCenter; text: modelData.t
                        color: ventana.carpeta === destino ? "#e0f2fe" : ventana.escarcha
                        font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light }
                    MouseArea { id: h; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ventana.ir(destino) }
                }
            }
        }
        Rectangle {
            id: disco
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 10 }
            height: 44; radius: 8; color: ventana.obsidiana
            border.width: 1; border.color: ventana.borde
            Text { x: 12; y: 8; text: ventana.discoNombre; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 11 }
            Text { anchors.right: parent.right; anchors.rightMargin: 12; y: 8
                text: (ventana.discoUsado / 1073741824).toFixed(1) + " gb"; color: ventana.acento; font.family: "JetBrains Mono"; font.pixelSize: 11 }
            Rectangle { x: 12; y: 28; width: parent.width - 24; height: 3; radius: 1.5; color: ventana.pizarra
                Rectangle { width: parent.width * Math.min(1, ventana.discoUsado / Math.max(1, ventana.discoTotal)); height: parent.height; radius: 1.5; color: ventana.acento } }
        }
        Rectangle {
            anchors { bottom: disco.top; bottomMargin: 6; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10 }
            height: 32; radius: 6
            color: hp.containsMouse ? ventana.grafito : "transparent"
            VOS.Icono { nombre: "delete"; tinta: ventana.apagado; implicitWidth: 16; implicitHeight: 16; anchors.verticalCenter: parent.verticalCenter; x: 12 }
            Text { x: 38; anchors.verticalCenter: parent.verticalCenter; text: "papelera"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light }
            MouseArea { id: hp; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ventana.ir(ventana.casa + "/.local/share/Trash/files") }
        }
    }

    // ---------- barra superior ----------
    Rectangle {
        id: barra
        anchors { top: parent.top; left: lateral.right; right: parent.right }
        height: 44
        color: "transparent"
        Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: ventana.borde }
        Row {
            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 2
            Boton { simbolo: "arrow_back"; activo: ventana.historial.length > 0; onPulsado: ventana.atras() }
            Boton { simbolo: "arrow_upward"; activo: ventana.carpeta !== "/"; onPulsado: ventana.ir(ventana.padre(ventana.carpeta)) }
        }
        Rectangle {
            id: ruta
            anchors { left: parent.left; leftMargin: 76; right: acciones.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            height: 30; radius: 6; color: ventana.grafito
            border.width: 1; border.color: ventana.borde
            Text { anchors { left: parent.left; leftMargin: 14; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                text: ventana.carpeta.replace(ventana.casa, "~"); elide: Text.ElideLeft
                color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 11 }
        }
        Row {
            id: acciones
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 2
            Boton { simbolo: "create_new_folder"; onPulsado: ventana.modo = "nueva" }
            Boton { simbolo: "edit_note"; activo: ventana.seleccion !== ""; onPulsado: ventana.modo = "renombrar" }
            Boton { simbolo: "delete"; activo: ventana.seleccion !== ""; tinta: ventana.seleccion !== "" ? ventana.peligro : ventana.escarcha; onPulsado: ventana.aPapelera() }
            Boton { simbolo: ventana.ocultos ? "visibility" : "visibility_off"; onPulsado: ventana.ocultos = !ventana.ocultos }
            Boton { simbolo: ventana.cuadricula ? "view_list" : "grid_view"; onPulsado: ventana.cuadricula = !ventana.cuadricula }
        }
    }

    // campo de nombre (nueva carpeta / renombrar)
    Rectangle {
        visible: ventana.modo !== ""
        z: 5
        anchors { top: barra.bottom; topMargin: 10; horizontalCenter: lista.horizontalCenter }
        width: 340; height: 112; radius: 8
        color: ventana.grafito; border.width: 1; border.color: ventana.borde
        onVisibleChanged: if (visible) { nombreCampo.text = ventana.modo === "renombrar" ? ventana.nombreDe(ventana.seleccion) : ""; nombreCampo.forceActiveFocus(); nombreCampo.selectAll() }
        Text { x: 18; y: 14; text: ventana.modo === "nueva" ? "nueva carpeta" : "renombrar"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Light }
        Rectangle { x: 18; y: 42; width: parent.width - 36; height: 34; radius: 8; color: ventana.obsidiana; border.width: 1; border.color: ventana.acento
            TextInput { id: nombreCampo; anchors { fill: parent; margins: 10 } color: ventana.escarcha; selectionColor: ventana.contenedor
                font.family: "Inter"; font.pixelSize: 13; clip: true
                onAccepted: ventana.modo === "nueva" ? ventana.crear(text.trim()) : ventana.renombrar(text.trim())
                Keys.onEscapePressed: ventana.modo = "" } }
        Text { x: 18; y: 86; text: "enter para aceptar · esc para cancelar"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
    }

    // ---------- lista ----------
    FolderListModel {
        id: modelo
        folder: ventana.carpeta ? "file://" + ventana.carpeta : ""
        showDirsFirst: true
        showHidden: ventana.ocultos
        showDotAndDotDot: false
        sortField: FolderListModel.Name
        caseSensitive: false
    }
    GridView {
        id: lista
        visible: ventana.cuadricula
        anchors { top: barra.bottom; left: lateral.right; right: parent.right; bottom: pie.top; margins: 12 }
        readonly property int columnas: Math.max(1, Math.floor(width / 176))
        cellWidth: Math.floor(width / columnas); cellHeight: 64
        clip: true
        model: ventana.cuadricula ? modelo : null
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: celda
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            width: lista.cellWidth; height: lista.cellHeight
            required property var fileSize
            readonly property bool elegido: ventana.seleccion === filePath
            Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 8
                color: celda.elegido ? "#267dd3fc" : (hc.containsMouse ? "#1ae0f2fe" : "#800a1d26")
                border.width: 1; border.color: celda.elegido ? "#997dd3fc" : (hc.containsMouse ? "#40e0f2fe" : ventana.borde)
                Behavior on color { ColorAnimation { duration: 120 } }
                Behavior on border.color { ColorAnimation { duration: 120 } } }
            VOS.Icono { nombre: ventana.iconoDe(celda.fileName, celda.fileIsDir); implicitWidth: 18; implicitHeight: 18
                tinta: celda.fileIsDir ? ventana.acento : (celda.elegido ? "#e0f2fe" : ventana.apagado)
                x: 18; anchors.verticalCenter: parent.verticalCenter }
            Column {
                x: 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 62; spacing: 1
                Text { width: parent.width; text: celda.fileName; elide: Text.ElideMiddle
                    color: celda.elegido ? "#e0f2fe" : ventana.escarcha; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light }
                Text { width: parent.width; elide: Text.ElideRight
                    text: celda.fileIsDir ? (celda.fileName.charAt(0) === "." ? "oculta" : "carpeta")
                          : (celda.fileSize > 1048576 ? (celda.fileSize / 1048576).toFixed(1) + " mb" : Math.max(1, Math.round(celda.fileSize / 1024)) + " kb")
                    color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
            }
            MouseArea { id: hc; anchors.fill: parent; hoverEnabled: true
                onClicked: { ventana.seleccion = celda.filePath; ventana.seleccionEsCarpeta = celda.fileIsDir }
                onDoubleClicked: ventana.abrirItem(celda.filePath, celda.fileIsDir) }
        }
    }
    ListView {
        visible: !ventana.cuadricula
        anchors.fill: lista
        clip: true
        model: !ventana.cuadricula ? modelo : null
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: fila
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            required property var fileSize
            required property date fileModified
            width: ListView.view.width; height: 36; radius: 6
            readonly property bool elegido: ventana.seleccion === filePath
            color: elegido ? ventana.contenedor : (hf.containsMouse ? ventana.grafito : "transparent")
            Behavior on color { ColorAnimation { duration: 120 } }
            VOS.Icono { nombre: ventana.iconoDe(fila.fileName, fila.fileIsDir); implicitWidth: 20; implicitHeight: 20
                tinta: fila.fileIsDir ? ventana.acento : ventana.apagado; anchors.verticalCenter: parent.verticalCenter; x: 14 }
            Text { x: 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 260; elide: Text.ElideRight
                text: fila.fileName; color: fila.elegido ? "#e0f2fe" : ventana.escarcha; font.family: "Inter"; font.pixelSize: 13 }
            Text { anchors { right: parent.right; rightMargin: 150; verticalCenter: parent.verticalCenter }
                text: fila.fileIsDir ? "" : (fila.fileSize > 1048576 ? (fila.fileSize / 1048576).toFixed(1) + " MB" : Math.max(1, Math.round(fila.fileSize / 1024)) + " KB")
                color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
            Text { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                text: Qt.formatDate(fila.fileModified, "dd/MM/yyyy"); color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
            MouseArea { id: hf; anchors.fill: parent; hoverEnabled: true
                onClicked: { ventana.seleccion = fila.filePath; ventana.seleccionEsCarpeta = fila.fileIsDir }
                onDoubleClicked: ventana.abrirItem(fila.filePath, fila.fileIsDir) }
        }
    }
    Text {
        visible: modelo.count === 0 && modelo.status === FolderListModel.Ready
        anchors.centerIn: lista
        text: "esta carpeta está vacía"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12
    }

    Rectangle {
        id: pie
        anchors { bottom: parent.bottom; left: lateral.right; right: parent.right }
        height: 30; color: "transparent"
        Rectangle { width: parent.width - 24; x: 12; height: 1; color: ventana.borde }
        Text { anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
            text: ventana.aviso !== "" ? ventana.aviso : modelo.count + (modelo.count === 1 ? " elemento" : " elementos")
            color: ventana.aviso !== "" ? ventana.peligro : ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
        Text { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            text: ventana.discoFs; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
    }
}
