// Izquierda de la barra: logo V-OS, espacios de trabajo y ventana activa.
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
    TaskManager.TasksModel {
        id: tareas
        groupMode: TaskManager.TasksModel.GroupDisabled
        property string activa: ""
        function actualizar() {
            activa = activeTask.valid ? String(data(activeTask, TaskManager.AbstractTasksModel.AppName) || "") : ""
        }
        onActiveTaskChanged: actualizar()
        onDataChanged: actualizar()
    }
    VOS.Lanzador { id: menu; applet: raiz; pantalla: Plasmoid.containment.screenGeometry }

    fullRepresentation: Item {
        Layout.minimumWidth: fila.implicitWidth + 24
        Layout.preferredWidth: Layout.minimumWidth
        Row {
            id: fila
            x: 12; anchors.verticalCenter: parent.verticalCenter
            spacing: 12
            Rectangle {
                width: marca.implicitWidth + 16; height: 26; radius: 6
                color: menu.visible || zona.containsMouse ? "#b329313d" : "transparent"
                Row {
                    id: marca; anchors.centerIn: parent; spacing: 8
                    Image { source: "file:///usr/share/icons/hicolor/scalable/apps/vos.svg"; sourceSize: Qt.size(16, 16); anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "V-OS"; color: "#dce3eb"; font.family: "Red Hat Text"; font.pixelSize: 13; font.weight: Font.Medium }
                }
                MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; onClicked: menu.alternar() }
            }
            Rectangle { width: 1; height: 14; color: "#2c3139"; anchors.verticalCenter: parent.verticalCenter }
            Row {
                spacing: 4; anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: escritorios.desktopIds
                    delegate: Rectangle {
                        property bool actual: modelData === escritorios.currentDesktop
                        width: actual ? 34 : 24; height: 22; radius: 6
                        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 160 } }
                        color: actual ? "#29313d" : "transparent"
                        border.color: actual ? "#666c9dce" : "transparent"
                        Text {
                            anchors.centerIn: parent; text: index + 1
                            color: parent.actual ? "#dce3eb" : "#8995a5"
                            font.family: "Source Code Pro"; font.pixelSize: 11; font.weight: Font.Medium
                        }
                        MouseArea { anchors.fill: parent; onClicked: ejecutar.connectSource("dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.setCurrentDesktop int32:" + (index + 1)) }
                    }
                }
            }
            Rectangle { width: 1; height: 14; color: "#2c3139"; anchors.verticalCenter: parent.verticalCenter }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: tareas.activa !== "" ? tareas.activa : "Escritorio"
                color: "#8995a5"; font.family: "Instrument Sans"; font.pixelSize: 12
            }
        }
    }
}
