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
        "org.kde.dolphin": "folder_open", "vos-archivos": "folder_open", "vos-ajustes": "tune", "org.kde.konsole": "terminal", "org.kde.kate": "code",
        "firefox-esr": "public", "blender": "deployed_code", "org.blender.Blender": "deployed_code", "com.visualstudio.code": "code", "systemsettings": "tune"
    })

    TaskManager.TasksModel {
        id: tareas
        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        separateLaunchers: false
        launchInPlace: true
        launcherList: [
            "applications:vos-archivos.desktop", "applications:org.kde.konsole.desktop",
            "applications:org.kde.kate.desktop", "applications:firefox-esr.desktop",
            "applications:org.blender.Blender.desktop", "applications:vos-ajustes.desktop"
        ]
    }
    VOS.Lanzador { id: menu; applet: raiz; pantalla: Plasmoid.containment.screenGeometry }

    // Posicion del puntero sobre el dock (-1 fuera): los botones cercanos crecen.
    property real puntero: -1

    component Boton: Rectangle {
        id: boton
        property bool activo: false
        property bool iniciando: false
        readonly property real cercania: raiz.puntero < 0 ? 0
            : Math.max(0, 1 - Math.abs(raiz.puntero - (x + width / 2)) / 90)
        width: 44; height: 44; radius: 8
        transformOrigin: Item.Bottom
        scale: area.pressed ? 0.92 : 1 + 0.2 * cercania
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }
        // Mientras un programa arranca, su boton late.
        SequentialAnimation on opacity {
            running: boton.iniciando
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { to: 0.45; duration: 450; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 450; easing.type: Easing.InOutSine }
        }
        color: activo ? "#e629313d" : (area.containsMouse ? "#29313d" : "#7329313d")
        border.color: activo ? "#666c9dce" : "#802c3139"
        signal pulsado()
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: parent.pulsado() }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: fila.implicitWidth + 16
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        // Solo mira el puntero: los clics siguen llegando a cada boton.
        HoverHandler {
            onPointChanged: raiz.puntero = hovered ? point.position.x - fila.x : -1
            onHoveredChanged: if (!hovered) raiz.puntero = -1
        }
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
                    iniciando: model.IsStartup === true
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
                        width: tarea.activo ? 14 : 6; height: 6; radius: 3
                        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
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
