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

    location: PlasmaCore.Types.Floating
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true
    backgroundHints: PlasmaCore.Dialog.NoBackground

    function alternar() {
        if (visible) { visible = false; return }
        campo.text = ""
        categoria = 0
        x = pantalla.x + (pantalla.width - 780) / 2
        y = pantalla.y + (pantalla.height - 596) / 2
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
        { nombre: "Terminal", simbolo: "terminal", app: "org.kde.konsole" },
        { nombre: "Archivos", simbolo: "folder_open", app: "org.kde.dolphin" },
        { nombre: "Kate", simbolo: "code", app: "org.kde.kate" },
        { nombre: "Navegador", simbolo: "public", app: "firefox-esr" }
    ]

    function abrir(modeloApps, fila) {
        if (modeloApps) modeloApps.trigger(fila, "", null)
        visible = false
    }

    mainItem: Rectangle {
        id: hoja
        width: 780; height: 596
        radius: 16
        transform: Translate { id: subida }
        ParallelAnimation {
            id: entrada
            NumberAnimation { target: hoja; property: "opacity"; from: 0; to: 1; duration: 180 }
            NumberAnimation { target: hoja; property: "scale"; from: 0.95; to: 1; duration: 260; easing.type: Easing.OutExpo }
            NumberAnimation { target: subida; property: "y"; from: 18; to: 0; duration: 260; easing.type: Easing.OutExpo }
        }
        color: "#f5151a21"
        border.color: "#37485b"
        Keys.onEscapePressed: menu.visible = false

        Rectangle {
            x: 17; y: 17; width: parent.width - 34; height: 46
            radius: 12; color: "#101216"; border.color: campo.activeFocus ? "#4d6c9dce" : "#2c3139"
            Icono { nombre: "search"; tinta: "#6c9dce"; x: 14; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20 }
            Text {
                x: 44; anchors.verticalCenter: parent.verticalCenter
                visible: campo.text === ""
                text: "Buscar aplicaciones…"; color: "#8995a5"
                font.family: "Instrument Sans"; font.pixelSize: 14
            }
            TextInput {
                id: campo
                anchors.fill: parent; anchors.leftMargin: 44; anchors.rightMargin: 14
                verticalAlignment: TextInput.AlignVCenter
                color: "#dce3eb"; font.family: "Instrument Sans"; font.pixelSize: 14
                clip: true
                Keys.onEscapePressed: menu.visible = false
                onAccepted: if (menu.modelo && menu.modelo.count > 0) menu.abrir(menu.modelo, 0)
            }
        }
        Rectangle { y: 79; width: parent.width; height: 1; color: "#2c3139" }

        // Favoritos y usados hace poco
        Item {
            y: 80; width: parent.width; height: 110
            visible: !menu.buscando
            component Encabezado: Text {
                color: "#8995a5"; font.family: "Instrument Sans"; font.pixelSize: 11
                font.weight: Font.Medium; font.capitalization: Font.AllUppercase
            }
            Encabezado { x: 17; y: 13; text: "Favoritos" }
            Row {
                x: 17; y: 34; spacing: 8
                Repeater {
                    model: menu.favoritos
                    delegate: Rectangle {
                        width: 85; height: 60; radius: 8
                        scale: fav.pressed ? 0.95 : fav.containsMouse ? 1.05 : 1
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 120 } }
                        color: fav.containsMouse ? "#29313d" : "#161b23"
                        border.color: "#2c3139"
                        Icono { nombre: modelData.simbolo; width: 20; height: 20; anchors.horizontalCenter: parent.horizontalCenter; y: 10; tinta: index === 0 ? "#6c9dce" : "#dce3eb" }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter; y: 37
                            text: modelData.nombre; color: "#dce3eb"
                            font.family: "Instrument Sans"; font.pixelSize: 11; font.weight: Font.Medium
                        }
                        MouseArea {
                            id: fav; anchors.fill: parent; hoverEnabled: true
                            onClicked: { menu.visible = false; menu.ejecutar.connectSource("kstart --application " + modelData.app) }
                        }
                    }
                }
            }
            Encabezado { x: 398; y: 13; text: "Usados hace poco" }
            Text {
                x: 398; y: 42; visible: menu.recientes.count === 0
                text: "Todavía no usaste ninguna"; color: "#8995a5"
                font.family: "Instrument Sans"; font.pixelSize: 12
            }
            Column {
                x: 398; y: 32; spacing: 2
                Repeater {
                    model: menu.recientes
                    delegate: Rectangle {
                        width: 365; height: visible ? 32 : 0; radius: 6
                        visible: index < 2
                        color: uso.containsMouse ? "#29313d" : "transparent"
                        Kirigami.Icon { x: 8; width: 18; height: 18; anchors.verticalCenter: parent.verticalCenter; source: model.decoration }
                        Text {
                            x: 36; anchors.verticalCenter: parent.verticalCenter
                            text: model.display; color: "#dce3eb"
                            font.family: "Instrument Sans"; font.pixelSize: 13
                        }
                        MouseArea { id: uso; anchors.fill: parent; hoverEnabled: true; onClicked: menu.abrir(menu.recientes, index) }
                    }
                }
            }
            Rectangle { y: 109; width: parent.width; height: 1; color: "#2c3139" }
        }

        // Categorias
        ListView {
            id: categorias
            x: 17; y: menu.buscando ? 92 : 204; width: parent.width - 110; height: 26
            orientation: ListView.Horizontal; spacing: 4; clip: true
            visible: !menu.buscando
            model: menu.raiz
            delegate: Rectangle {
                width: etiqueta.implicitWidth + 24; height: 24; radius: 12
                color: menu.categoria === index ? "#29313d" : "transparent"
                border.color: menu.categoria === index ? "#4d6c9dce" : "transparent"
                Text {
                    id: etiqueta; anchors.centerIn: parent
                    text: model.display
                    color: menu.categoria === index ? "#dce3eb" : "#8995a5"
                    font.family: "Instrument Sans"; font.pixelSize: 11; font.weight: Font.Medium
                }
                MouseArea { anchors.fill: parent; onClicked: menu.categoria = index }
            }
        }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 17; y: menu.buscando ? 98 : 210
            text: (grilla.count) + " apps"; color: "#8995a5"
            font.family: "Source Code Pro"; font.pixelSize: 11
        }

        GridView {
            id: grilla
            x: 17; y: menu.buscando ? 128 : 240; width: 754; height: 550 - y - 4
            cellWidth: 151; cellHeight: 100; clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: menu.modelo
            // Las apps entran una tras otra al abrir o cambiar de categoria.
            populate: Transition {
                id: llegada
                SequentialAnimation {
                    PropertyAction { property: "opacity"; value: 0 }
                    PauseAnimation { duration: Math.min(llegada.ViewTransition.index, 19) * 14 }
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; to: 1; duration: 180 }
                        NumberAnimation { property: "scale"; from: 0.88; to: 1; duration: 220; easing.type: Easing.OutCubic }
                    }
                }
            }
            delegate: Item {
                width: grilla.cellWidth; height: grilla.cellHeight
                Rectangle {
                    width: 143; height: 92; radius: 12
                    color: zona.containsMouse ? "#29313d" : "#141921"
                    scale: zona.pressed ? 0.95 : zona.containsMouse ? 1.04 : 1
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 12
                        width: 40; height: 40; radius: 8; color: "#101216"; border.color: "#2c3139"
                        Kirigami.Icon { anchors.centerIn: parent; width: 26; height: 26; source: model.decoration }
                    }
                    Text {
                        x: 6; width: parent.width - 12; y: 62
                        horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                        text: model.display; color: "#dce3eb"
                        font.family: "Instrument Sans"; font.pixelSize: 13; font.weight: Font.Medium
                    }
                    MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; onClicked: menu.abrir(grilla.model, index) }
                }
            }
        }

        Rectangle { y: 550; width: parent.width; height: 1; color: "#2c3139" }
        Text {
            x: 17; y: 564
            text: "V-OS"; color: "#dce3eb"; font.family: "Instrument Sans"; font.pixelSize: 13; font.weight: Font.Medium
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 17; y: 560; spacing: 8
            Repeater {
                model: ["lock", "bedtime", "power_settings_new"]
                delegate: Rectangle {
                    width: 26; height: 26; radius: 6
                    color: boton.containsMouse ? "#29313d" : "transparent"
                    Icono { nombre: modelData; tinta: "#8995a5"; anchors.centerIn: parent }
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
    }
}
