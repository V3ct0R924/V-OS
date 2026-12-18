// Primeros pasos de V-OS: muestra que esta preparando el sistema solo.
import QtQuick
import QtQuick.Window
import org.kde.plasma.plasma5support as P5Support
import "file:///usr/share/vos/qml" as VOS

Window {
    id: ventana
    width: 640
    height: 560
    minimumWidth: 520
    minimumHeight: 480
    visible: true
    title: "primeros pasos"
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

    property var est: ({ red: "no", nvidia: "pendiente", programas: "pendiente", rust: "pendiente", pantalla: "no" })
    property int vuelta: 0
    readonly property bool hayReinicio: est.nvidia === "reiniciar"

    // [texto, color]
    function textoNvidia(n) {
        switch (n) {
        case "sin-placa": return ["no hace falta", apagado]
        case "en-curso": return ["instalando…", acento]
        case "reiniciar": return ["instalado, falta reiniciar", aviso]
        case "listo": return ["funcionando", exito]
        case "secureboot": return ["desactivá secure boot en la bios", error]
        case "fallo": return ["falló, probá vos-nvidia en la terminal", error]
        default: return [est.red === "ok" ? "arranca en un momento" : "esperando internet", aviso]
        }
    }
    function textoGeneral(v, listo, curso, espera) {
        if (v === "listos" || v === "listo") return [listo, exito]
        if (v === "instalando") return [curso, acento]
        return [espera, aviso]
    }
    readonly property var filas: [
        { s: "wifi", t: "internet", d: est.red === "ok" ? ["conectado", exito] : ["sin conexión, conectate a una red", aviso] },
        { s: "deployed_code", t: "driver de video nvidia", d: textoNvidia(est.nvidia) },
        { s: "package_2", t: "blender, vs code y steam", d: textoGeneral(est.programas, "al día", "descargando…", "en espera de internet") },
        { s: "terminal", t: "rust", d: textoGeneral(est.rust, "listo", "instalando…", "se instala solo en unos minutos") },
        { s: "desktop_windows", t: "resolución de la pantalla", d: est.pantalla === "si" ? ["resolución propia activa", exito] : ["estándar", apagado] }
    ]

    P5Support.DataSource {
        id: ejecutar
        engine: "executable"
        onNewData: (orden, datos) => {
            if (orden.indexOf("#estado") >= 0) {
                var m = {}
                datos["stdout"].split("\n").forEach(function (l) {
                    var i = l.indexOf("="); if (i > 0) m[l.slice(0, i)] = l.slice(i + 1)
                })
                if (m.red) ventana.est = m
            }
            disconnectSource(orden)
        }
    }
    function sh(c) { ejecutar.connectSource(c) }
    function leer() { vuelta++; sh("/usr/lib/vos/bienvenida-estado #estado" + vuelta) }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: ventana.leer() }

    Column {
        anchors.fill: parent
        anchors.margins: 32
        spacing: 22

        Column {
            spacing: 6
            Text {
                text: "primeros pasos"
                color: ventana.escarcha
                font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 30
            }
            Text {
                text: "v - o s está dejando todo listo. no hace falta que hagas nada."
                color: ventana.apagado
                font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 14
            }
        }

        Column {
            width: parent.width
            spacing: 10
            Repeater {
                model: ventana.filas
                delegate: Rectangle {
                    width: parent.width
                    height: 56
                    radius: 12
                    color: ventana.grafito
                    border.color: ventana.borde
                    border.width: 1
                    VOS.Icono {
                        id: ico
                        nombre: modelData.s
                        tinta: ventana.acento
                        anchors.left: parent.left; anchors.leftMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: 20; implicitHeight: 20
                    }
                    Text {
                        anchors.left: ico.right; anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.t
                        color: ventana.escarcha
                        font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 15
                    }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Text {
                            text: modelData.d[0]
                            color: modelData.d[1]
                            font.family: "JetBrains Mono"; font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Rectangle { width: 8; height: 8; radius: 4; color: modelData.d[1]; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }

        Row {
            spacing: 12
            Rectangle {
                visible: ventana.est.pantalla !== "si"
                width: 190; height: 40; radius: 12
                color: "transparent"; border.color: ventana.borde; border.width: 1
                Text { anchors.centerIn: parent; text: "ajustar la pantalla"; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 14 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: ventana.sh("konsole --hold -e /usr/bin/vos-pantalla activar #p" + (++ventana.vuelta)) }
            }
            Rectangle {
                visible: ventana.hayReinicio
                width: 150; height: 40; radius: 12
                color: ventana.acento
                Text { anchors.centerIn: parent; text: "reiniciar ahora"; color: ventana.sobreAcento; font.family: "Inter"; font.pixelSize: 14 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: ventana.sh("systemctl reboot #r" + (++ventana.vuelta)) }
            }
            Rectangle {
                width: 110; height: 40; radius: 12
                color: "transparent"; border.color: ventana.borde; border.width: 1
                Text { anchors.centerIn: parent; text: "cerrar"; color: ventana.escarcha; font.family: "Inter"; font.weight: Font.Light; font.pixelSize: 14 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
            }
        }
    }
}
