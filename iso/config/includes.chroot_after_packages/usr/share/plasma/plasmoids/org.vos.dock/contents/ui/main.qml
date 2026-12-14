// Dock flotante (ideas/UI): aplicaciones, fijadas y abiertas, y papelera.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.taskmanager as TaskManager
import org.kde.kirigami as Kirigami
import "file:///usr/share/vos/qml" as VOS

PlasmoidItem {
    id: raiz
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    // Aplicaciones que usan los simbolos del diseno; las demas muestran su icono.
    readonly property var simbolos: ({
        "org.kde.dolphin": "folder_open", "org.kde.konsole": "terminal", "org.kde.kate": "code",
        "firefox-esr": "public", "blender": "deployed_code", "systemsettings": "tune"
    })

    TaskManager.TasksModel {
        id: tareas
        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        separateLaunchers: false
        launchInPlace: true
        launcherList: [
            "applications:org.kde.dolphin.desktop", "applications:org.kde.konsole.desktop",
            "applications:org.kde.kate.desktop", "applications:firefox-esr.desktop",
            "applications:blender.desktop", "applications:systemsettings.desktop"
        ]
    }
    VOS.Lanzador { id: menu; applet: raiz; pantalla: Plasmoid.containment.screenGeometry }

    component Boton: Rectangle {
        property bool activo: false
        width: 44; height: 44; radius: 8
        color: activo ? "#e629313d" : (area.containsMouse ? "#29313d" : "#7329313d")
        border.color: activo ? "#666c9dce" : "#802c3139"
        signal pulsado()
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: parent.pulsado() }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: fila.implicitWidth + 16
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Row {
            id: fila
            anchors.centerIn: parent
            spacing: 8
            Boton {
                activo: menu.visible
                onPulsado: menu.alternar()
                VOS.Icono { nombre: "apps"; width: 22; height: 22; anchors.centerIn: parent; tinta: menu.visible ? "#6c9dce" : "#dce3eb" }
            }
            Repeater {
                model: tareas
                delegate: Boton {
                    id: tarea
                    property string app: String(model.AppId || "").replace(/\.desktop$/, "")
                    property string simbolo: raiz.simbolos[app] || ""
                    activo: model.IsActive === true
                    onPulsado: {
                        var i = tareas.makeModelIndex(index)
                        if (model.IsLauncher) tareas.requestNewInstance(i)
                        else if (model.IsActive) tareas.requestToggleMinimized(i)
                        else tareas.requestActivate(i)
                    }
                    VOS.Icono {
                        visible: tarea.simbolo !== ""; nombre: tarea.simbolo || "web_asset"
                        width: 22; height: 22; anchors.centerIn: parent
                        tinta: tarea.activo ? "#6c9dce" : "#dce3eb"
                    }
                    Kirigami.Icon { visible: tarea.simbolo === ""; width: 24; height: 24; anchors.centerIn: parent; source: model.decoration }
                    Rectangle {
                        visible: !model.IsLauncher
                        width: 6; height: 6; radius: 3
                        anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 2
                        color: tarea.activo ? "#6c9dce" : "#8995a5"
                    }
                }
            }
            Item {
                width: 9; height: 44
                Rectangle { width: 1; height: 28; anchors.centerIn: parent; color: "#2c3139" }
            }
            Boton {
                color: "transparent"; border.color: "transparent"
                onPulsado: Qt.openUrlExternally("trash:/")
                VOS.Icono { nombre: "delete"; width: 21; height: 21; anchors.centerIn: parent; tinta: "#8995a5" }
            }
        }
    }
}
