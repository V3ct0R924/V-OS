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
    property bool desenfoque: true
    property bool luzNocturna: false
    property bool modoJuego: false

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
        onNewData: (orden, datos) => {
            if (orden.indexOf("#nocturna") >= 0) raiz.luzNocturna = datos["stdout"].trim() === "true"
            if (orden.indexOf("#juego") >= 0) raiz.modoJuego = datos["stdout"].indexOf("juego=1") >= 0
            disconnectSource(orden)
        }
    }
    function abrir(orden) { panel.visible = false; ejecutar.connectSource(orden) }

    function recargarEstados() {
        ejecutar.connectSource("kreadconfig6 --file kwinrc --group NightColor --key Active --default false #nocturna" + Date.now())
        ejecutar.connectSource("/usr/bin/vos-juego estado #juego" + Date.now())
    }
    function ponerLuzNocturna(activa) {
        luzNocturna = activa
        ejecutar.connectSource("kwriteconfig6 --file kwinrc --group NightColor --key Active " + (activa ? "true" : "false") +
            (activa ? "; kwriteconfig6 --file kwinrc --group NightColor --key Mode Constant; kwriteconfig6 --file kwinrc --group NightColor --key NightTemperature 4000" : "") +
            "; dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure #n" + Date.now())
    }
    function ponerModoJuego(activo) {
        modoJuego = activo
        ejecutar.connectSource("/usr/bin/vos-juego " + (activo ? "on" : "off") + " #j" + Date.now())
    }

    function alternar() {
        if (panel.visible) { panel.visible = false; return }
        recargarEstados()
        var g = Plasmoid.containment.screenGeometry
        panel.x = g.x + g.width - 328 - 16
        panel.y = g.y + 56
        llegada.restart()
        panel.visible = true
        panel.requestActivate()
    }
    function kwinBlur(activo) {
        desenfoque = activo
        ejecutar.connectSource("kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled " + (activo ? "true" : "false") +
            "; dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure")
    }

    component Etiqueta: Text { color: "#a6e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11; font.weight: Font.Light; font.letterSpacing: 1; font.capitalization: Font.AllUppercase }
    component Interruptor: Item {
        property string texto
        property bool activo
        signal cambiado()
        width: 296; height: 26
        Text { text: parent.texto; anchors.verticalCenter: parent.verticalCenter; color: "#e0f2fe"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Light }
        Rectangle {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 20; radius: 10
            color: parent.activo ? "#4d7dd3fc" : "#1ae0f2fe"
            border.width: 1; border.color: parent.activo ? "#997dd3fc" : "#26e0f2fe"
            Behavior on color { ColorAnimation { duration: 120 } }
            Rectangle {
                width: 14; height: 14; radius: 7; y: 3
                x: parent.parent.activo ? 19 : 3
                color: parent.parent.activo ? "#7dd3fc" : "#8ce0f2fe"
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.cambiado() }
    }

    PlasmaCore.Dialog {
        id: panel
        location: PlasmaCore.Types.Floating
        flags: Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true
        backgroundHints: PlasmaCore.Dialog.NoBackground

        mainItem: Rectangle {
            id: tarjeta
            width: 328
            height: Plasmoid.containment.screenGeometry.height - 56 - 16
            radius: 16; color: "#d90a1d26"; border.color: "#26e0f2fe"
            transform: Translate { id: corrimiento }
            Keys.onEscapePressed: panel.visible = false
            ParallelAnimation {
                id: llegada
                NumberAnimation { target: tarjeta; property: "opacity"; from: 0; to: 1; duration: 240 }
                NumberAnimation { target: corrimiento; property: "x"; from: 24; to: 0; duration: 320; easing.type: Easing.OutCubic }
            }

            Etiqueta { x: 16; y: 18; text: "control" }
            Text { anchors.right: parent.right; anchors.rightMargin: 16; y: 17; text: "v-core"; color: "#7dd3fc"; font.family: "JetBrains Mono"; font.pixelSize: 11; font.weight: Font.Light }

            // Volumen
            Item {
                x: 16; y: 48; width: 296; height: 36
                VOS.Icono { id: iconoVol; nombre: raiz.sinSonido ? "volume_off" : "volume_up"; width: 16; height: 16; tinta: "#a6e0f2fe"
                    MouseArea { anchors.fill: parent; onClicked: if (raiz.salida) raiz.salida.muted = !raiz.salida.muted } }
                Text { x: 24; text: "volumen"; color: "#e0f2fe"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Light }
                Text { anchors.right: parent.right; text: Math.round(raiz.volumen * 100) + "%"; color: "#a6e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 11; font.weight: Font.Light }
                Rectangle {
                    y: 24; width: parent.width; height: 3; radius: 2; color: "#80050f14"
                    Rectangle { width: parent.width * Math.min(1, raiz.volumen); height: 3; radius: 2; color: "#7dd3fc"
                        Behavior on width { NumberAnimation { duration: 90 } } }
                }
                MouseArea {
                    y: 16; width: parent.width; height: 20
                    function poner(px) { if (raiz.salida) raiz.salida.volume = Math.round(Math.max(0, Math.min(1, px / width)) * Audio.PulseAudio.NormalVolume) }
                    onPressed: (m) => poner(m.x)
                    onPositionChanged: (m) => poner(m.x)
                }
            }

            Column {
                x: 16; y: 100; spacing: 6
                Interruptor { texto: "luz nocturna"; activo: raiz.luzNocturna; onCambiado: raiz.ponerLuzNocturna(!raiz.luzNocturna) }
                Interruptor { texto: "modo juego"; activo: raiz.modoJuego; onCambiado: raiz.ponerModoJuego(!raiz.modoJuego) }
                Interruptor { texto: "desenfoque"; activo: raiz.desenfoque; onCambiado: raiz.kwinBlur(!raiz.desenfoque) }
                Interruptor {
                    texto: "no molestar"; activo: raiz.noMolestar
                    onCambiado: {
                        var hasta = new Date()
                        if (!raiz.noMolestar) hasta.setFullYear(hasta.getFullYear() + 1)
                        ajustes.notificationsInhibitedUntil = hasta
                        ajustes.save()
                    }
                }
            }
            Row {
                x: 16; y: 100 + 4 * 32 + 4; spacing: 8
                Repeater {
                    model: [ { t: "administrador de tareas", c: "/usr/bin/vos-tareas" }, { t: "ajustes", c: "/usr/bin/vos-ajustes-app" } ]
                    delegate: Rectangle {
                        required property var modelData
                        width: modelData.t.length > 9 ? 188 : 100; height: 28; radius: 8
                        color: bt.containsMouse ? "#1ae0f2fe" : "transparent"; border.width: 1; border.color: "#26e0f2fe"
                        Text { anchors.centerIn: parent; text: modelData.t; color: "#e0f2fe"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Light }
                        MouseArea { id: bt; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: raiz.abrir(modelData.c) }
                    }
                }
            }
            Rectangle { x: 16; y: 232 + 32 + 8; width: 296; height: 1; color: "#26e0f2fe" }

            Text { x: 16; y: 212 + 76; text: "notificaciones"; color: "#e0f2fe"; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Light }
            Rectangle {
                x: 112; y: 213 + 76; width: 20; height: 18; radius: 9; visible: lista.count > 0
                color: "#267dd3fc"; border.color: "#667dd3fc"
                Text { anchors.centerIn: parent; text: lista.count; color: "#7dd3fc"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 16; y: 215 + 76; visible: lista.count > 0
                text: "limpiar"; color: "#a6e0f2fe"; font.family: "Inter"; font.pixelSize: 11; font.weight: Font.Light
                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: avisos.clear(Avisos.Notifications.ClearExpired) }
            }
            Text { x: 16; y: 248 + 76; visible: lista.count === 0; text: "no hay notificaciones"; color: "#a6e0f2fe"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Light }
            ListView {
                id: lista
                x: 16; y: 244 + 76; width: 296; height: parent.height - 244 - 76 - 16
                spacing: 8; clip: true
                model: avisos
                delegate: Rectangle {
                    width: 296; height: textos.implicitHeight + 24; radius: 8
                    color: "#66050f14"; border.color: "#1ae0f2fe"
                    Column {
                        id: textos; x: 12; y: 12; width: parent.width - 24; spacing: 4
                        Text { width: parent.width; elide: Text.ElideRight; text: String(model.summary || model.applicationName).toLowerCase(); color: "#e0f2fe"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Light }
                        Text { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; visible: text !== ""; text: model.body || ""; textFormat: Text.StyledText; color: "#a6e0f2fe"; font.family: "Inter"; font.pixelSize: 11; font.weight: Font.Light }
                    }
                }
            }
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: fila.implicitWidth + 24
        Layout.preferredWidth: Layout.minimumWidth
        Row {
            id: fila; anchors.centerIn: parent; spacing: 8
            Rectangle {
                width: grupo.implicitWidth + 16; height: 22; radius: 6
                anchors.verticalCenter: parent.verticalCenter
                color: panel.visible || zona.containsMouse ? "#1ae0f2fe" : "transparent"
                Behavior on color { ColorAnimation { duration: 120 } }
                Row {
                    id: grupo; anchors.centerIn: parent; spacing: 10
                    VOS.Icono { nombre: conexiones.wirelessHwEnabled ? "wifi" : "lan"; implicitWidth: 15; implicitHeight: 15; tinta: "#ccE0F2FE"; anchors.verticalCenter: parent.verticalCenter }
                    VOS.Icono { nombre: raiz.sinSonido ? "volume_off" : "volume_up"; implicitWidth: 15; implicitHeight: 15; tinta: "#ccE0F2FE"; anchors.verticalCenter: parent.verticalCenter }
                    Rectangle {
                        width: 8; height: 8; radius: 4; color: "#7dd3fc"; anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.centerIn: parent; width: 14; height: 14; radius: 7; color: "#7dd3fc"; opacity: 0.3; z: -1 }
                    }
                }
                MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; onClicked: raiz.alternar() }
            }
            Rectangle {
                width: 24; height: 24; radius: 6; anchors.verticalCenter: parent.verticalCenter
                color: bloq.containsMouse ? "#1ae0f2fe" : "transparent"
                VOS.Icono { nombre: "lock"; implicitWidth: 14; implicitHeight: 14; anchors.centerIn: parent; tinta: bloq.containsMouse ? "#7dd3fc" : "#b3e0f2fe" }
                MouseArea { id: bloq; anchors.fill: parent; hoverEnabled: true; onClicked: sesion.lock() }
            }
        }
    }
}
