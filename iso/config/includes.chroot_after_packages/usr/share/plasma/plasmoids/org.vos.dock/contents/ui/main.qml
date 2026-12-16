// Dock flotante (Nocturne): cinco iconos finos; las apps abiertas llevan un punto cian.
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

    // Aplicaciones con simbolo propio; las demas muestran su icono.
    readonly property var simbolos: ({
        "org.kde.dolphin": "folder", "vos-archivos": "folder", "vos-ajustes": "tune",
        "org.kde.konsole": "terminal", "org.kde.kate": "code", "com.visualstudio.code": "code",
        "firefox-esr": "public", "org.blender.Blender": "deployed_code", "systemsettings": "tune"
    })

    TaskManager.TasksModel {
        id: tareas
        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        separateLaunchers: false
        launchInPlace: true
        launcherList: [
            "applications:org.kde.konsole.desktop", "applications:vos-archivos.desktop",
            "applications:firefox-esr.desktop", "applications:com.visualstudio.code.desktop",
            "applications:vos-ajustes.desktop"
        ]
    }

    component Boton: Rectangle {
        id: boton
        property bool activo: false
        property bool iniciando: false
        width: 36; height: 36; radius: 6
        y: area.containsMouse ? -2 : 0
        Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 120 } }
        scale: area.pressed ? 0.94 : 1
        Behavior on scale { NumberAnimation { duration: 100 } }
        SequentialAnimation on opacity {
            running: boton.iniciando
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { to: 0.45; duration: 450; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 450; easing.type: Easing.InOutSine }
        }
        color: activo || area.containsMouse ? "#1ae0f2fe" : "transparent"
        signal pulsado()
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: parent.pulsado() }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: fila.implicitWidth + 20
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Row {
            id: fila
            anchors.centerIn: parent
            spacing: 8
            Repeater {
                model: tareas
                delegate: Item {
                    id: celda
                    width: 36; height: 36
                    property string app: String(model.AppId || "").replace(/\.desktop$/, "")
                    property string simbolo: raiz.simbolos[app] || ""
                    Boton {
                        id: tarea
                        activo: model.IsActive === true
                        iniciando: model.IsStartup === true
                        onPulsado: {
                            var i = tareas.makeModelIndex(index)
                            if (model.IsLauncher) tareas.requestNewInstance(i)
                            else if (model.IsActive) tareas.requestToggleMinimized(i)
                            else tareas.requestActivate(i)
                        }
                        VOS.Icono {
                            visible: celda.simbolo !== ""; nombre: celda.simbolo || "web_asset"
                            width: 20; height: 20; anchors.centerIn: parent
                            tinta: tarea.activo || false ? "#e0f2fe" : "#ccE0F2FE"
                        }
                        Kirigami.Icon { visible: celda.simbolo === ""; width: 22; height: 22; anchors.centerIn: parent; source: model.decoration }
                    }
                    // Punto cian con brillo: el programa esta abierto.
                    Rectangle {
                        visible: !model.IsLauncher
                        width: 4; height: 4; radius: 2; color: "#7dd3fc"
                        anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 1
                        Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: "#7dd3fc"; opacity: 0.25; z: -1 }
                    }
                }
            }
        }
    }
}
