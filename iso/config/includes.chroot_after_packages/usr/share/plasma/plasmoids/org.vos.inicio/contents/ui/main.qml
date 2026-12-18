// Izquierda de la barra (Nocturne): logo que abre el lanzador, escritorios y selector de ventanas.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as P5Support
import "file:///usr/share/vos/qml" as VOS

PlasmoidItem {
    id: raiz
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.onActivated: menu.alternar()

    TaskManager.VirtualDesktopInfo { id: escritorios }
    P5Support.DataSource {
        id: ejecutar
        engine: "executable"
        onNewData: (orden) => disconnectSource(orden)
    }
    // Etiqueta que aparece un momento al cambiar de escritorio ("escritorio 2 · desarrollo").
    readonly property var nombresBase: ["ambient", "desarrollo", "gaming", "media"]
    property bool iniciado: false
    property string etiqueta: ""
    function nombreEscritorio(id) {
        var ids = escritorios.desktopIds, i = -1
        for (var k = 0; k < ids.length; k++) if (ids[k] === id) i = k
        if (i < 0) return ""
        var propio = String(escritorios.desktopNames[i] || "")
        var generico = /^(desktop|escritorio)\s*\d+$/i.test(propio) || propio === ""
        var nombre = generico ? (i < nombresBase.length ? nombresBase[i] : "") : propio.toLowerCase()
        return "escritorio " + (i + 1) + (nombre !== "" ? " · " + nombre : "")
    }
    Connections {
        target: escritorios
        function onCurrentDesktopChanged() {
            if (!raiz.iniciado) return
            raiz.etiqueta = raiz.nombreEscritorio(escritorios.currentDesktop)
            if (raiz.etiqueta === "") return
            var g = Plasmoid.containment.screenGeometry
            etiquetaVentana.x = g.x + (g.width - 260) / 2
            etiquetaVentana.y = g.y + 52
            etiquetaVentana.visible = true
            ocultar.restart()
        }
    }
    Component.onCompleted: iniciado = true
    Timer { id: ocultar; interval: 1150; onTriggered: etiquetaVentana.visible = false }
    PlasmaCore.Dialog {
        id: etiquetaVentana
        location: PlasmaCore.Types.Floating
        flags: Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
        backgroundHints: PlasmaCore.Dialog.NoBackground
        mainItem: Item {
            width: 260; height: 34
            Rectangle {
                anchors.centerIn: parent
                width: texto.implicitWidth + 52; height: 30; radius: 15
                color: "#d9050f14"; border.width: 1; border.color: "#667dd3fc"
                Row {
                    anchors.centerIn: parent; spacing: 8
                    VOS.Icono { nombre: "deployed_code"; implicitWidth: 14; implicitHeight: 14; tinta: "#7dd3fc"; anchors.verticalCenter: parent.verticalCenter }
                    Text { id: texto; text: raiz.etiqueta; color: "#e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11; font.weight: Font.Light; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }
    VOS.Lanzador { id: menu; applet: raiz; pantalla: Plasmoid.containment.screenGeometry }

    fullRepresentation: Item {
        Layout.minimumWidth: fila.implicitWidth + 24
        Layout.preferredWidth: Layout.minimumWidth
        Row {
            id: fila
            x: 8; anchors.verticalCenter: parent.verticalCenter
            spacing: 12
            Rectangle {
                width: 26; height: 22; radius: 6
                color: menu.visible || zona.containsMouse ? "#1ae0f2fe" : "transparent"
                Behavior on color { ColorAnimation { duration: 120 } }
                Image { anchors.centerIn: parent; source: "file:///usr/share/icons/hicolor/scalable/apps/vos.svg"; sourceSize: Qt.size(14, 14) }
                MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; onClicked: menu.alternar() }
            }
            Rectangle { width: 1; height: 12; color: "#26e0f2fe"; anchors.verticalCenter: parent.verticalCenter }
            Row {
                spacing: 6; anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: escritorios.desktopIds
                    delegate: Rectangle {
                        property bool actual: modelData === escritorios.currentDesktop
                        width: actual ? 16 : 6; height: 6; radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 120 } }
                        color: actual ? "#7dd3fc" : (punto.containsMouse ? "#99e0f2fe" : "#4de0f2fe")
                        MouseArea {
                            id: punto; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true
                            onClicked: ejecutar.connectSource("dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.setCurrentDesktop int32:" + (index + 1))
                        }
                    }
                }
            }
            Rectangle { width: 1; height: 12; color: "#26e0f2fe"; anchors.verticalCenter: parent.verticalCenter }
            Rectangle {
                width: tab.implicitWidth + 16; height: 20; radius: 6
                anchors.verticalCenter: parent.verticalCenter
                color: ztab.containsMouse ? "#1ae0f2fe" : "transparent"
                Behavior on color { ColorAnimation { duration: 120 } }
                Text {
                    id: tab; anchors.centerIn: parent; text: "alt+tab"
                    color: ztab.containsMouse ? "#e0f2fe" : "#bfe0f2fe"
                    font.family: "JetBrains Mono"; font.pixelSize: 11; font.weight: Font.Light
                }
                MouseArea {
                    id: ztab; anchors.fill: parent; hoverEnabled: true
                    onClicked: ejecutar.connectSource("qdbus6 org.kde.kglobalaccel /component/kwin invokeShortcut 'Walk Through Windows' || dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut string:'Walk Through Windows'")
                }
            }
        }
    }
}
