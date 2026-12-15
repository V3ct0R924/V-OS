// Archivos de V-OS: explorador simple con el aspecto del sistema.
import QtQuick
import QtQuick.Window
import Qt.labs.folderlistmodel
import org.kde.plasma.plasma5support as P5Support
import "file:///usr/share/vos/qml" as VOS

Window {
    id: ventana
    width: 1040
    height: 660
    minimumWidth: 640
    minimumHeight: 420
    visible: true
    color: "#101216"
    title: "Archivos — " + nombreDe(carpeta)

    readonly property color obsidiana: "#101216"
    readonly property color grafito: "#1B2028"
    readonly property color pizarra: "#29313D"
    readonly property color escarcha: "#DCE3EB"
    readonly property color apagado: "#8995A5"
    readonly property color acento: "#6C9DCE"
    readonly property color sobreAcento: "#001D34"
    readonly property color contenedor: "#094A76"
    readonly property color borde: "#2C3139"
    readonly property color peligro: "#FF897D"

    property string casa: "/root"
    property string carpeta: ""
    property var historial: []
    property bool cuadricula: true
    property bool ocultos: false
    property string seleccion: ""
    property bool seleccionEsCarpeta: false
    property string modo: ""          // "", "nueva", "renombrar"
    property string aviso: ""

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
            } else if (orden.indexOf("#fin") >= 0) {
                ventana.aviso = datos["exit code"] === 0 ? "" : "No se pudo completar la accion."
                lista.forceLayout && lista.forceLayout()
                var c = ventana.carpeta; ventana.carpeta = ""; ventana.carpeta = c
            }
            disconnectSource(orden)
        }
    }
    Component.onCompleted: sh("echo $HOME #casa")

    function accion(cmd) { sh(cmd + " #fin" + Date.now()) }
    function crear(nombre) { if (nombre) accion("mkdir -p " + q(carpeta + "/" + nombre)); modo = "" }
    function renombrar(nombre) { if (nombre && seleccion) accion("mv -n " + q(seleccion) + " " + q(carpeta + "/" + nombre)); modo = ""; seleccion = "" }
    function aPapelera() { if (seleccion) { accion("gio trash " + q(seleccion)); seleccion = "" } }

    component Boton: Rectangle {
        property string simbolo
        property bool activo: true
        property color tinta: ventana.escarcha
        signal pulsado()
        width: 36; height: 36; radius: 8
        opacity: activo ? 1 : 0.35
        color: m.containsMouse && activo ? ventana.pizarra : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        VOS.Icono { nombre: parent.simbolo; tinta: parent.tinta; implicitWidth: 20; implicitHeight: 20; anchors.centerIn: parent }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (parent.activo) parent.pulsado() }
    }

    // ---------- lateral ----------
    Rectangle {
        id: lateral
        width: 220
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        color: "#171C24"
        Rectangle { width: 1; height: parent.height; anchors.right: parent.right; color: ventana.borde }
        Text { x: 22; y: 20; text: "LUGARES"; color: ventana.apagado; font.family: "Instrument Sans"; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1 }
        Column {
            anchors { top: parent.top; topMargin: 44; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 }
            spacing: 2
            Repeater {
                model: [
                    { t: "Inicio", s: "home", r: "" }, { t: "Escritorio", s: "web_asset", r: "/Escritorio" },
                    { t: "Documentos", s: "description", r: "/Documentos" }, { t: "Descargas", s: "download", r: "/Descargas" },
                    { t: "Imagenes", s: "image", r: "/Imagenes" }, { t: "Musica", s: "music_note", r: "/Musica" },
                    { t: "Videos", s: "videocam", r: "/Videos" }, { t: "Sistema", s: "hard_drive", r: "SIS" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property string destino: modelData.r === "SIS" ? "/" : ventana.casa + modelData.r
                    width: parent.width; height: 38; radius: 8
                    color: ventana.carpeta === destino ? ventana.contenedor : (h.containsMouse ? ventana.grafito : "transparent")
                    Behavior on color { ColorAnimation { duration: 120 } }
                    VOS.Icono { nombre: modelData.s; implicitWidth: 20; implicitHeight: 20; anchors.verticalCenter: parent.verticalCenter; x: 12
                        tinta: ventana.carpeta === destino ? "#CFE5FF" : ventana.apagado }
                    Text { x: 44; anchors.verticalCenter: parent.verticalCenter; text: modelData.t
                        color: ventana.carpeta === destino ? "#CFE5FF" : ventana.escarcha
                        font.family: "Instrument Sans"; font.pixelSize: 14; font.weight: Font.Medium }
                    MouseArea { id: h; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ventana.ir(destino) }
                }
            }
        }
        Rectangle {
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 12 }
            height: 38; radius: 8
            color: hp.containsMouse ? ventana.grafito : "transparent"
            VOS.Icono { nombre: "delete"; tinta: ventana.apagado; implicitWidth: 20; implicitHeight: 20; anchors.verticalCenter: parent.verticalCenter; x: 12 }
            Text { x: 44; anchors.verticalCenter: parent.verticalCenter; text: "Papelera"; color: ventana.escarcha; font.family: "Instrument Sans"; font.pixelSize: 14; font.weight: Font.Medium }
            MouseArea { id: hp; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ventana.ir(ventana.casa + "/.local/share/Trash/files") }
        }
    }

    // ---------- barra superior ----------
    Rectangle {
        id: barra
        anchors { top: parent.top; left: lateral.right; right: parent.right }
        height: 56
        color: "transparent"
        Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: ventana.borde }
        Row {
            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
            spacing: 2
            Boton { simbolo: "arrow_back"; activo: ventana.historial.length > 0; onPulsado: ventana.atras() }
            Boton { simbolo: "arrow_upward"; activo: ventana.carpeta !== "/"; onPulsado: ventana.ir(ventana.padre(ventana.carpeta)) }
        }
        Rectangle {
            id: ruta
            anchors { left: parent.left; leftMargin: 100; right: acciones.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            height: 36; radius: 8; color: ventana.grafito
            border.width: 1; border.color: ventana.borde
            Text { anchors { left: parent.left; leftMargin: 14; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                text: ventana.carpeta.replace(ventana.casa, "~"); elide: Text.ElideLeft
                color: ventana.escarcha; font.family: "Source Code Pro"; font.pixelSize: 12 }
        }
        Row {
            id: acciones
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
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
        width: 360; height: 112; radius: 12
        color: ventana.grafito; border.width: 1; border.color: ventana.borde
        onVisibleChanged: if (visible) { nombreCampo.text = ventana.modo === "renombrar" ? ventana.nombreDe(ventana.seleccion) : ""; nombreCampo.forceActiveFocus(); nombreCampo.selectAll() }
        Text { x: 18; y: 14; text: ventana.modo === "nueva" ? "Nueva carpeta" : "Renombrar"; color: ventana.escarcha; font.family: "Instrument Sans"; font.pixelSize: 14; font.weight: Font.Medium }
        Rectangle { x: 18; y: 42; width: parent.width - 36; height: 34; radius: 8; color: ventana.obsidiana; border.width: 1; border.color: ventana.acento
            TextInput { id: nombreCampo; anchors { fill: parent; margins: 10 } color: ventana.escarcha; selectionColor: ventana.contenedor
                font.family: "Instrument Sans"; font.pixelSize: 13; clip: true
                onAccepted: ventana.modo === "nueva" ? ventana.crear(text.trim()) : ventana.renombrar(text.trim())
                Keys.onEscapePressed: ventana.modo = "" } }
        Text { x: 18; y: 86; text: "Enter para aceptar, Esc para cancelar"; color: ventana.apagado; font.family: "Instrument Sans"; font.pixelSize: 11 }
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
        anchors { top: barra.bottom; left: lateral.right; right: parent.right; bottom: pie.top; margins: 16 }
        cellWidth: 120; cellHeight: 112
        clip: true
        model: ventana.cuadricula ? modelo : null
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: celda
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            width: 120; height: 112
            readonly property bool elegido: ventana.seleccion === filePath
            Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 12
                color: celda.elegido ? ventana.contenedor : (hc.containsMouse ? ventana.grafito : "transparent")
                Behavior on color { ColorAnimation { duration: 120 } } }
            VOS.Icono { nombre: ventana.iconoDe(celda.fileName, celda.fileIsDir); implicitWidth: 40; implicitHeight: 40
                tinta: celda.fileIsDir ? ventana.acento : (celda.elegido ? "#CFE5FF" : ventana.apagado)
                anchors.horizontalCenter: parent.horizontalCenter; y: 16 }
            Text { anchors { left: parent.left; right: parent.right; margins: 10; top: parent.top; topMargin: 66 }
                text: celda.fileName; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                maximumLineCount: 2; wrapMode: Text.Wrap
                color: celda.elegido ? "#CFE5FF" : ventana.escarcha; font.family: "Instrument Sans"; font.pixelSize: 12 }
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
            width: ListView.view.width; height: 40; radius: 8
            readonly property bool elegido: ventana.seleccion === filePath
            color: elegido ? ventana.contenedor : (hf.containsMouse ? ventana.grafito : "transparent")
            Behavior on color { ColorAnimation { duration: 120 } }
            VOS.Icono { nombre: ventana.iconoDe(fila.fileName, fila.fileIsDir); implicitWidth: 20; implicitHeight: 20
                tinta: fila.fileIsDir ? ventana.acento : ventana.apagado; anchors.verticalCenter: parent.verticalCenter; x: 14 }
            Text { x: 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 260; elide: Text.ElideRight
                text: fila.fileName; color: fila.elegido ? "#CFE5FF" : ventana.escarcha; font.family: "Instrument Sans"; font.pixelSize: 13 }
            Text { anchors { right: parent.right; rightMargin: 150; verticalCenter: parent.verticalCenter }
                text: fila.fileIsDir ? "" : (fila.fileSize > 1048576 ? (fila.fileSize / 1048576).toFixed(1) + " MB" : Math.max(1, Math.round(fila.fileSize / 1024)) + " KB")
                color: ventana.apagado; font.family: "Source Code Pro"; font.pixelSize: 11 }
            Text { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                text: Qt.formatDate(fila.fileModified, "dd/MM/yyyy"); color: ventana.apagado; font.family: "Source Code Pro"; font.pixelSize: 11 }
            MouseArea { id: hf; anchors.fill: parent; hoverEnabled: true
                onClicked: { ventana.seleccion = fila.filePath; ventana.seleccionEsCarpeta = fila.fileIsDir }
                onDoubleClicked: ventana.abrirItem(fila.filePath, fila.fileIsDir) }
        }
    }
    Text {
        visible: modelo.count === 0 && modelo.status === FolderListModel.Ready
        anchors.centerIn: lista
        text: "Esta carpeta esta vacia"; color: ventana.apagado; font.family: "Instrument Sans"; font.pixelSize: 14
    }

    Rectangle {
        id: pie
        anchors { bottom: parent.bottom; left: lateral.right; right: parent.right }
        height: 32; color: "transparent"
        Rectangle { width: parent.width; height: 1; color: ventana.borde }
        Text { anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
            text: ventana.aviso !== "" ? ventana.aviso : modelo.count + (modelo.count === 1 ? " elemento" : " elementos")
            color: ventana.aviso !== "" ? ventana.peligro : ventana.apagado; font.family: "Instrument Sans"; font.pixelSize: 12 }
    }
}
