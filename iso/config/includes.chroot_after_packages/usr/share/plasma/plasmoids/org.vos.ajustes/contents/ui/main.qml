// Indicadores de la derecha y panel de ajustes rapidos con notificaciones.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.volume as Audio
import org.kde.plasma.private.sessions as Sessions
import org.kde.plasma.networkmanagement as Red
import org.kde.notificationmanager as Avisos
import "file:///usr/share/vos/qml" as VOS

PlasmoidItem {
    id: raiz
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    readonly property var salida: Audio.PreferredDevice.sink
    readonly property real volumen: salida ? salida.volume / Audio.PulseAudio.NormalVolume : 0
    readonly property bool sinSonido: !salida || salida.muted
    readonly property bool noMolestar: {
        var hasta = ajustes.notificationsInhibitedUntil
        return !isNaN(hasta.getTime()) && hasta.getTime() > Date.now()
    }

    Red.NetworkStatus { id: estadoRed }
    Red.Handler { id: red }
    Red.EnabledConnections { id: conexiones }
    Avisos.Settings { id: ajustes }
    Avisos.Notifications {
        id: avisos
        showExpired: true; showDismissed: true; showJobs: false
        sortMode: Avisos.Notifications.SortByDate
    }
    Sessions.SessionManagement { id: sesion }
    P5Support.DataSource {
        id: ejecutar
        engine: "executable"
        onNewData: (orden) => disconnectSource(orden)
    }
    function abrir(orden) { panel.visible = false; ejecutar.connectSource(orden) }

    function alternar() {
        if (panel.visible) { panel.visible = false; return }
        var g = Plasmoid.containment.screenGeometry
        panel.x = g.x + g.width - 390 - 24
        panel.y = g.y + 36 + 16
        llegada.restart()
        panel.visible = true
        panel.requestActivate()
    }

    component Titulo: Text { color: "#dce3eb"; font.family: "Red Hat Text"; font.pixelSize: 14; font.weight: Font.Medium }
    component Tarjeta: Rectangle { width: 390; radius: 16; color: "#f2101216"; border.color: "#2c3139" }
    component Mosaico: Rectangle {
        property string icono
        property string titulo
        property string detalle
        property bool encendido: false
        signal pulsado()
        width: 174; height: 62; radius: 12
        scale: toque.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: 120 } }
        Behavior on color { ColorAnimation { duration: 180 } }
        color: encendido ? "#80094a76" : "#171c24"
        border.color: encendido ? "#806c9dce" : "#2c3139"
        VOS.Icono { nombre: parent.icono; width: 20; height: 20; x: 12; anchors.verticalCenter: parent.verticalCenter; tinta: parent.encendido ? "#6c9dce" : "#8995a5" }
        Column {
            x: 42; width: parent.width - 50; anchors.verticalCenter: parent.verticalCenter
            Text { text: titulo; color: "#dce3eb"; font.family: "Instrument Sans"; font.pixelSize: 13; font.weight: Font.Medium }
            Text { width: parent.width; elide: Text.ElideRight; text: detalle; color: "#8995a5"; font.family: "Instrument Sans"; font.pixelSize: 12 }
        }
        MouseArea { id: toque; anchors.fill: parent; onClicked: parent.pulsado() }
    }

    PlasmaCore.Dialog {
        id: panel
        location: PlasmaCore.Types.Floating
        flags: Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true
        backgroundHints: PlasmaCore.Dialog.NoBackground

        mainItem: Column {
            id: tarjetas
            transform: Translate { id: corrimiento }
            ParallelAnimation {
                id: llegada
                NumberAnimation { target: tarjetas; property: "opacity"; from: 0; to: 1; duration: 180 }
                NumberAnimation { target: corrimiento; property: "x"; from: 40; to: 0; duration: 280; easing.type: Easing.OutExpo }
            }
            width: 390
            spacing: 12
            Keys.onEscapePressed: panel.visible = false

            Tarjeta {
                height: 266
                Titulo { x: 17; y: 21; text: "Ajustes rápidos" }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 14; y: 16; spacing: 6
                    Repeater {
                        model: ["lock", "tune", "power_settings_new"]
                        delegate: Rectangle {
                            width: 28; height: 28; radius: 6
                            color: b.containsMouse ? "#29313d" : "transparent"
                            VOS.Icono { nombre: modelData; anchors.centerIn: parent; tinta: "#8995a5" }
                            MouseArea {
                                id: b; anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    if (index === 0) { panel.visible = false; sesion.lock() }
                                    else if (index === 1) raiz.abrir("systemsettings")
                                    else { panel.visible = false; sesion.requestShutdown() }
                                }
                            }
                        }
                    }
                }
                Grid {
                    x: 17; y: 56; columns: 2; spacing: 8
                    Mosaico {
                        icono: conexiones.wirelessHwEnabled ? "wifi" : "lan"
                        titulo: "Red"
                        detalle: estadoRed.activeConnections || "Sin conexión"
                        encendido: detalle !== "Sin conexión"
                        onPulsado: raiz.abrir("kcmshell6 kcm_networkmanagement")
                    }
                    Mosaico {
                        icono: "bluetooth"; titulo: "Bluetooth"; detalle: "Configurar"
                        onPulsado: raiz.abrir("kcmshell6 kcm_bluetooth")
                    }
                    Mosaico {
                        icono: "nightlight"; titulo: "Luz nocturna"; detalle: "Configurar"
                        onPulsado: raiz.abrir("kcmshell6 kcm_nightlight")
                    }
                    Mosaico {
                        icono: "do_not_disturb_on"; titulo: "No molestar"
                        detalle: raiz.noMolestar ? "Activado" : "Desactivado"
                        encendido: raiz.noMolestar
                        onPulsado: {
                            var hasta = new Date()
                            if (!raiz.noMolestar) hasta.setFullYear(hasta.getFullYear() + 1)
                            ajustes.notificationsInhibitedUntil = hasta
                            ajustes.save()
                        }
                    }
                }
                // Volumen
                VOS.Icono {
                    nombre: raiz.sinSonido ? "volume_off" : "volume_up"; x: 17; y: 220; width: 18; height: 18; tinta: "#8995a5"
                    MouseArea { anchors.fill: parent; onClicked: if (raiz.salida) raiz.salida.muted = !raiz.salida.muted }
                }
                Item {
                    x: 47; y: 218; width: 278; height: 22
                    Rectangle {
                        width: parent.width; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter
                        color: "#101216"; border.color: "#2c3139"
                        Rectangle {
                            width: parent.width * Math.min(1, raiz.volumen); height: 8; radius: 4; color: "#6c9dce"
                            Behavior on width { NumberAnimation { duration: 90 } }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        function poner(px) {
                            if (raiz.salida) raiz.salida.volume = Math.round(Math.max(0, Math.min(1, px / width)) * Audio.PulseAudio.NormalVolume)
                        }
                        onPressed: (m) => poner(m.x)
                        onPositionChanged: (m) => poner(m.x)
                    }
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 17; y: 222
                    text: Math.round(raiz.volumen * 100) + "%"; color: "#8995a5"
                    font.family: "Source Code Pro"; font.pixelSize: 11
                }
            }

            Tarjeta {
                height: 56 + (lista.count > 0 ? Math.min(lista.contentHeight, 270) + 8 : 40)
                Titulo { x: 17; y: 21; text: "Notificaciones" }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 17; y: 23
                    visible: lista.count > 0
                    text: "Borrar todo"; color: "#8995a5"; font.family: "Instrument Sans"; font.pixelSize: 11
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: avisos.clear(Avisos.Notifications.ClearExpired) }
                }
                Text {
                    x: 17; y: 58; visible: lista.count === 0
                    text: "No hay notificaciones"; color: "#8995a5"; font.family: "Instrument Sans"; font.pixelSize: 12
                }
                ListView {
                    id: lista
                    x: 17; y: 56; width: 356; height: Math.min(contentHeight, 270)
                    spacing: 8; clip: true
                    model: avisos
                    delegate: Rectangle {
                        width: 356; height: textos.implicitHeight + 24; radius: 12
                        color: "#171c24"; border.color: "#2c3139"
                        Column {
                            id: textos; x: 12; y: 12; width: parent.width - 24; spacing: 4
                            Text { width: parent.width; elide: Text.ElideRight; text: model.summary || model.applicationName; color: "#dce3eb"; font.family: "Instrument Sans"; font.pixelSize: 13; font.weight: Font.Medium }
                            Text { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; visible: text !== ""; text: model.body || ""; textFormat: Text.StyledText; color: "#8995a5"; font.family: "Instrument Sans"; font.pixelSize: 12 }
                        }
                    }
                }
            }
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: fila.implicitWidth + 28
        Layout.preferredWidth: Layout.minimumWidth
        Rectangle {
            anchors.centerIn: parent
            width: fila.implicitWidth + 16; height: 26; radius: 6
            color: panel.visible || zona.containsMouse ? "#b329313d" : "transparent"
            Row {
                id: fila; anchors.centerIn: parent; spacing: 10
                VOS.Icono { nombre: conexiones.wirelessHwEnabled ? "wifi" : "lan" }
                VOS.Icono { nombre: raiz.sinSonido ? "volume_off" : "volume_up" }
                VOS.Icono { nombre: "notifications" }
            }
            MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; onClicked: raiz.alternar() }
        }
    }
}
