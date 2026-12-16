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
