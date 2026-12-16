// Menu de aplicaciones de V-OS (ideas/UI/v_os_application_launcher).
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmaCore.Dialog {
    id: menu
    property var applet
    property rect pantalla
    property int categoria: 0
    property bool buscando: campo.text !== ""
    property bool todas: false

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    backgroundHints: PlasmaCore.Dialog.NoBackground

    function alternar() {
        if (visible) { visible = false; return }
        campo.text = ""
        categoria = 0
        todas = false
        x = pantalla.x + (pantalla.width - 580) / 2
        y = pantalla.y + pantalla.height / 2 - 130
        entrada.restart()
        visible = true
        requestActivate()
        campo.forceActiveFocus()
    }

    property Kicker.RootModel raiz: Kicker.RootModel {
        appletInterface: menu.applet
        autoPopulate: true
        flat: true
        showAllApps: true
        showAllAppsCategorized: false
        showSeparators: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
    }
    property Kicker.RunnerModel busqueda: Kicker.RunnerModel {
        appletInterface: menu.applet
        mergeResults: true
        runners: ["krunner_services"]
        query: campo.text
    }
    property var modelo: buscando
        ? (busqueda.count > 0 ? busqueda.modelForRow(0) : null)
        : (raiz.count > categoria ? raiz.modelForRow(categoria) : null)
    property var sesion: Sessions.SessionManagement {}
    property Kicker.RecentUsageModel recientes: Kicker.RecentUsageModel {
        shownItems: Kicker.RecentUsageModel.OnlyApps
    }
    property P5Support.DataSource ejecutar: P5Support.DataSource {
        engine: "executable"
        onNewData: (orden) => disconnectSource(orden)
    }
    readonly property var favoritos: [
        { nombre: "terminal", simbolo: "terminal", app: "org.kde.konsole" },
        { nombre: "archivos", simbolo: "folder", app: "vos-archivos" },
        { nombre: "navegador", simbolo: "public", app: "firefox-esr" },
        { nombre: "v-code", simbolo: "code", app: "com.visualstudio.code" },
        { nombre: "ajustes", simbolo: "tune", app: "vos-ajustes" }
    ]

    function abrir(modeloApps, fila) {
        if (modeloApps) modeloApps.trigger(fila, "", null)
        visible = false
    }

    mainItem: Rectangle {
        id: hoja
        width: 580
        height: menu.buscando || menu.todas ? 470 : 178
        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        radius: 16
        transform: Translate { id: subida }
        ParallelAnimation {
            id: entrada
            NumberAnimation { target: hoja; property: "opacity"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
            NumberAnimation { target: hoja; property: "scale"; from: 0.965; to: 1; duration: 320; easing.type: Easing.OutCubic }
            NumberAnimation { target: subida; property: "y"; from: 10; to: 0; duration: 320; easing.type: Easing.OutCubic }
        }
        color: "#e60a1d26"
        border.color: "#26e0f2fe"
        clip: true
        Keys.onEscapePressed: menu.visible = false

        // Busqueda
        Item {
            width: parent.width; height: 47
            Icono { nombre: "search"; tinta: "#99e0f2fe"; x: 18; anchors.verticalCenter: parent.verticalCenter; implicitWidth: 16; implicitHeight: 16 }
            Text {
                x: 46; anchors.verticalCenter: parent.verticalCenter
                visible: campo.text === ""
                text: "buscar aplicación…"; color: "#80e0f2fe"
                font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Light
            }
            TextInput {
                id: campo
                anchors.fill: parent; anchors.leftMargin: 46; anchors.rightMargin: 70
                verticalAlignment: TextInput.AlignVCenter
                color: "#e0f2fe"; selectionColor: "#4d7dd3fc"; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Light
                clip: true
                Keys.onEscapePressed: menu.visible = false
                onAccepted: if (menu.modelo && menu.modelo.count > 0) menu.abrir(menu.modelo, 0)
            }
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                width: 38; height: 20; radius: 6; color: "transparent"; border.color: "#26e0f2fe"
                Text { anchors.centerIn: parent; text: "esc"; color: "#a6e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 10; font.weight: Font.Light }
            }
        }
        Rectangle { y: 47; width: parent.width; height: 1; color: "#26e0f2fe" }

        // Favoritos
        Row {
            x: 16; y: 63; spacing: 8
            visible: !menu.buscando
            Repeater {
                model: menu.favoritos
                delegate: Rectangle {
                    width: 102; height: 66; radius: 8
                    scale: fav.pressed ? 0.96 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 120 } }
                    color: fav.containsMouse ? "#1ae0f2fe" : "#66050f14"
                    border.color: fav.containsMouse ? "#4d7dd3fc" : "#1ae0f2fe"
                    Icono { nombre: modelData.simbolo; implicitWidth: 18; implicitHeight: 18; anchors.horizontalCenter: parent.horizontalCenter; y: 13; tinta: fav.containsMouse ? "#7dd3fc" : "#e0f2fe" }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 40
                        text: modelData.nombre; color: "#e0f2fe"
                        font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Light
                    }
                    MouseArea {
                        id: fav; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { menu.visible = false; menu.ejecutar.connectSource("gtk-launch " + modelData.app + ".desktop || kstart --application " + modelData.app) }
                    }
                }
            }
        }

        // Todas las aplicaciones (se despliegan) y resultados de busqueda
        Item {
            y: 145; width: parent.width; height: 28
            visible: !menu.buscando
            Text {
                x: 18; anchors.verticalCenter: parent.verticalCenter
                text: (menu.todas ? "ocultar" : "todas las aplicaciones") + (menu.todas ? "" : "  ·  " + (menu.raiz.count > 0 ? menu.raiz.modelForRow(0).count : 0))
                color: zt.containsMouse ? "#7dd3fc" : "#a6e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11; font.weight: Font.Light
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Repeater {
                    model: ["lock", "bedtime", "power_settings_new"]
                    delegate: Rectangle {
                        width: 24; height: 24; radius: 6
                        color: boton.containsMouse ? "#1ae0f2fe" : "transparent"
                        Icono { nombre: modelData; implicitWidth: 14; implicitHeight: 14; tinta: "#a6e0f2fe"; anchors.centerIn: parent }
                        MouseArea {
                            id: boton; anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                menu.visible = false
                                if (index === 0) menu.sesion.lock()
                                else if (index === 1) menu.sesion.suspend()
                                else menu.sesion.requestShutdown()
                            }
                        }
                    }
                }
            }
            MouseArea { id: zt; width: 220; height: parent.height; hoverEnabled: true; onClicked: menu.todas = !menu.todas }
        }
        Rectangle { y: 145; width: parent.width; height: 1; color: "#1ae0f2fe"; visible: menu.todas }

        ListView {
            id: lista
            x: 8; y: menu.buscando ? 55 : 178; width: parent.width - 16; height: parent.height - y - 8
            visible: menu.buscando || menu.todas
            clip: true; spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: menu.modelo
            highlightFollowsCurrentItem: false
            delegate: Rectangle {
                width: lista.width; height: 36; radius: 6
                color: zona.containsMouse || (menu.buscando && index === 0) ? "#1ae0f2fe" : "transparent"
                Behavior on color { ColorAnimation { duration: 100 } }
                Kirigami.Icon { x: 12; width: 20; height: 20; anchors.verticalCenter: parent.verticalCenter; source: model.decoration }
                Text {
                    x: 44; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; elide: Text.ElideRight
                    text: String(model.display).toLowerCase(); color: "#e0f2fe"
                    font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light
                }
                MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; onClicked: menu.abrir(lista.model, index) }
            }
        }
    }
}
