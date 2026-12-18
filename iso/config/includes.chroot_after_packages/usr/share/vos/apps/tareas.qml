// Administrador de tareas de V-OS: uso de CPU, memoria y GPU, y los procesos que mas consumen.
import QtQuick
import QtQuick.Window
import org.kde.plasma.plasma5support as P5Support
import "file:///usr/share/vos/qml" as VOS

Window {
    id: ventana
    width: 760
    height: 600
    minimumWidth: 620
    minimumHeight: 480
    visible: true
    title: "administrador de tareas"
    color: "#050f14"

    readonly property color grafito: "#0a1d26"
    readonly property color escarcha: "#e0f2fe"
    readonly property color apagado: "#a6e0f2fe"
    readonly property color acento: "#7dd3fc"
    readonly property color borde: "#26e0f2fe"
    readonly property color exito: "#6ee7b7"
    readonly property color aviso: "#f4bd6a"
    readonly property color error: "#ff897d"

    property var est: ({})
    property var procesos: []
    property int vuelta: 0
    // Procesos de los que depende la sesion: se muestran pero no se pueden finalizar desde aca.
    readonly property var protegidos: ["plasmashell", "kwin_x11", "kwin_wayland", "Xorg", "Xwayland", "systemd", "dbus-daemon", "sddm", "vos-tareas", "kded6", "kglobalacceld", "qml6"]
    function puedo(m) { return m.propio && protegidos.indexOf(m.nombre) < 0 }
    function num(k) { return est[k] === undefined ? -1 : parseFloat(est[k]) }
    function color(p) { return p > 85 ? error : (p > 60 ? aviso : acento) }

    P5Support.DataSource {
        id: ejecutar
        engine: "executable"
        onNewData: (orden, datos) => {
            if (orden.indexOf("#estado") >= 0) {
                var m = {}, p = []
                datos["stdout"].split("\n").forEach(function (l) {
                    var i = l.indexOf("="); if (i <= 0) return
                    var k = l.slice(0, i), v = l.slice(i + 1)
                    if (k === "proc") { var c = v.split("|"); p.push({ pid: c[0], nombre: c[1], cpu: parseFloat(c[2]), ram: parseInt(c[3]), propio: c[4] === "1" }) }
                    else m[k] = v
                })
                if (m.cpu !== undefined) { ventana.est = m; ventana.procesos = p }
            }
            disconnectSource(orden)
        }
    }
    function sh(c) { ejecutar.connectSource(c) }
    function leer() { vuelta++; sh("/usr/lib/vos/tareas-estado #estado" + vuelta) }
    function finalizar(pid) { sh("kill -TERM " + parseInt(pid) + " #k" + (++vuelta)); refresco.restart() }
    Timer { id: refresco; interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: ventana.leer() }

    component Tarjeta: Rectangle {
        property string titulo
        property string valor
        property string detalle
        property real fraccion: 0
        property color tinta: ventana.acento
        height: 92; radius: 12
        color: ventana.grafito; border.color: ventana.borde; border.width: 1
        Text { x: 16; y: 12; text: titulo; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
        Text { x: 16; y: 30; text: valor; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 26 }
        Text { x: 16; y: 64; text: detalle; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 10 }
        Rectangle { x: 16; y: parent.height - 12; width: parent.width - 32; height: 3; radius: 2; color: "#1ae0f2fe"
            Rectangle { width: parent.width * Math.max(0, Math.min(1, fraccion)); height: parent.height; radius: 2; color: tinta
                Behavior on width { NumberAnimation { duration: 300 } } } }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 28
        spacing: 18

        Text { text: "administrador de tareas"; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 28 }

        Row {
            width: parent.width
            spacing: 12
            readonly property real ancho: (width - 24) / 3
            Tarjeta {
                width: parent.ancho
                titulo: "cpu"
                valor: ventana.num("cpu") < 0 ? "—" : Math.round(ventana.num("cpu")) + "%"
                detalle: ventana.num("cputemp") < 0 ? "sin sensor de temperatura" : ventana.num("cputemp") + "°c"
                fraccion: ventana.num("cpu") / 100
                tinta: ventana.color(ventana.num("cpu"))
            }
            Tarjeta {
                width: parent.ancho
                titulo: "memoria"
                valor: ventana.num("ramusada") < 0 ? "—" : (ventana.num("ramusada") / 1024).toFixed(1) + " gb"
                detalle: ventana.num("ramtotal") < 0 ? "" : "de " + (ventana.num("ramtotal") / 1024).toFixed(1) + " gb"
                fraccion: ventana.num("ramusada") / Math.max(1, ventana.num("ramtotal"))
                tinta: ventana.color(100 * ventana.num("ramusada") / Math.max(1, ventana.num("ramtotal")))
            }
            Tarjeta {
                width: parent.ancho
                titulo: "gpu"
                valor: ventana.num("gpu") < 0 ? "—" : Math.round(ventana.num("gpu")) + "%"
                detalle: ventana.num("gpu") < 0 ? "sin driver nvidia activo"
                    : ventana.num("gputemp") + "°c · vram " + (ventana.num("vramusada") / 1024).toFixed(1) + "/" + (ventana.num("vramtotal") / 1024).toFixed(1) + " gb"
                fraccion: ventana.num("gpu") / 100
                tinta: ventana.color(ventana.num("gpu"))
            }
        }

        Rectangle {
            width: parent.width
            height: parent.height - y
            radius: 12
            color: ventana.grafito; border.color: ventana.borde; border.width: 1
            clip: true

            Row {
                id: cabecera
                x: 18; y: 12; height: 20
                Text { width: 70; text: "pid"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                Text { width: Math.max(120, ventana.width - 56 - 18 * 2 - 70 - 70 - 90 - 120); text: "proceso"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                Text { width: 70; text: "cpu"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                Text { width: 90; text: "ram"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
            }
            Rectangle { x: 0; y: 38; width: parent.width; height: 1; color: ventana.borde }

            Column {
                x: 18; y: 44; width: parent.width - 36
                Repeater {
                    model: ventana.procesos
                    delegate: Item {
                        required property var modelData
                        width: parent.width; height: 34
                        Text { x: 0; width: 70; anchors.verticalCenter: parent.verticalCenter; text: modelData.pid
                            color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                        Text { x: 70; width: Math.max(120, ventana.width - 56 - 18 * 2 - 70 - 70 - 90 - 120); anchors.verticalCenter: parent.verticalCenter
                            text: modelData.nombre; elide: Text.ElideRight; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 14 }
                        Text { x: parent.width - 120 - 90 - 70; width: 70; anchors.verticalCenter: parent.verticalCenter; text: modelData.cpu.toFixed(1) + "%"
                            color: ventana.color(modelData.cpu * 4); font.family: "JetBrains Mono"; font.pixelSize: 12 }
                        Text { x: parent.width - 120 - 90; width: 90; anchors.verticalCenter: parent.verticalCenter; text: modelData.ram + " mb"
                            color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                        Rectangle {
                            x: parent.width - 100; anchors.verticalCenter: parent.verticalCenter
                            width: 100; height: 26; radius: 8
                            color: "transparent"; border.color: ventana.puedo(modelData) ? ventana.borde : "transparent"; border.width: 1
                            Text { anchors.centerIn: parent; text: ventana.puedo(modelData) ? "finalizar" : "sistema"
                                color: ventana.puedo(modelData) ? ventana.escarcha : ventana.apagado; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 12 }
                            MouseArea { anchors.fill: parent; enabled: ventana.puedo(modelData); cursorShape: Qt.PointingHandCursor
                                onClicked: ventana.finalizar(modelData.pid) }
                        }
                        Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: "#12e0f2fe" }
                    }
                }
            }
        }
    }
}
