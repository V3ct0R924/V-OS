// Pantalla de bloqueo segun ideas/UI/v_os_lock_screen.
// Reemplaza a la de Plasma (dpkg-divert); si fallara, KDE usa su bloqueo de respaldo.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.private.sessions
import org.kde.plasma.workspace.components as PW
import org.kde.plasma.private.keyboardindicator as Teclado
import org.kde.breeze.components as Breeze
import "file:///usr/share/vos/qml"

Item {
    id: root
    property bool debug: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()

    // Propiedades y senales que busca el bloqueo de KDE.
    property bool viewVisible: false
    property bool suspendToRamSupported: false
    property bool suspendToDiskSupported: false
    signal suspendToDisk()
    signal suspendToRam()

    implicitWidth: 800
    implicitHeight: 600

    property var ahora: new Date()
    readonly property var idioma: Qt.locale("es_AR")
    property bool verClave: false
    property string aviso: ""
    readonly property string usuario: kscreenlocker_userName

    function desbloquear() {
        if (espera.running)
            return
        authenticator.startAuthenticating()
        authenticator.respond(clave.text)
    }

    onClearPassword: clave.text = ""
    Component.onCompleted: {
        authenticator.startAuthenticating()
        clave.forceActiveFocus()
    }

    Connections {
        target: authenticator
        function onSucceeded() { Qt.quit() }
        function onFailed(kind) {
            if (kind !== 0)
                return
            root.aviso = "Clave incorrecta"
            sacudida.restart()
            espera.restart()
        }
        function onInfoMessageChanged() { root.aviso = authenticator.infoMessage }
        function onErrorMessageChanged() { root.aviso = authenticator.errorMessage }
    }
    // Tras un fallo se espera un momento antes de aceptar otro intento.
    Timer {
        id: espera
        interval: 3000
        onTriggered: {
            clave.text = ""
            authenticator.startAuthenticating()
            clave.forceActiveFocus()
        }
    }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.ahora = new Date() }

    SessionManagement { id: sesion }
    Teclado.KeyState { id: mayusculas; key: Qt.Key_CapsLock }
    PW.KeyboardLayoutSwitcher { id: distribucion; visible: false }

    Rectangle { anchors.fill: parent; color: "#8c050f14" }

    // Halo cian detras del reloj
    Image {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 - height / 2 - 20
        width: 1000; height: 1000
        source: "file:///usr/share/vos/qml/halo.png"
        opacity: 0
        NumberAnimation on opacity { from: 0; to: 1; duration: 900; easing.type: Easing.OutExpo }
    }

    Column {
        id: centro
        anchors.centerIn: parent
        spacing: 22
        transform: Translate { id: subida }
        ParallelAnimation {
            running: true
            NumberAnimation { target: centro; property: "opacity"; from: 0; to: 1; duration: 450 }
            NumberAnimation { target: subida; property: "y"; from: 24; to: 0; duration: 600; easing.type: Easing.OutExpo }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(root.ahora, "HH:mm")
                color: "#e0f2fe"
                font.family: "JetBrains Mono"; font.pixelSize: 64; font.weight: Font.Light
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "v - o s"
                color: "#a6e0f2fe"
                font.family: "JetBrains Mono"; font.pixelSize: 11; font.letterSpacing: 8
            }
        }

        Rectangle {
            id: tarjeta
            anchors.horizontalCenter: parent.horizontalCenter
            width: 320; height: cuerpo.implicitHeight + 40
            radius: 16
            color: "#d90a1d26"
            border.color: "#26e0f2fe"
            // La tarjeta niega con la cabeza cuando la clave no es.
            transform: Translate { id: temblor }
            SequentialAnimation {
                id: sacudida
                NumberAnimation { target: temblor; property: "x"; to: -12; duration: 50 }
                NumberAnimation { target: temblor; property: "x"; to: 10; duration: 70 }
                NumberAnimation { target: temblor; property: "x"; to: -6; duration: 70 }
                NumberAnimation { target: temblor; property: "x"; to: 0; duration: 60 }
            }

            ColumnLayout {
                id: cuerpo
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                spacing: 14

                RowLayout {
                    spacing: 12
                    Rectangle {
                        implicitWidth: 36; implicitHeight: 36; radius: 18
                        color: "#0a000000"; border.color: "#26e0f2fe"
                        Text {
                            anchors.centerIn: parent
                            text: root.usuario.charAt(0).toLowerCase()
                            color: "#7dd3fc"; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Light
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: root.usuario
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: "#e0f2fe"
                            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light
                        }
                        Text {
                            text: "wayland · bloqueado"
                            color: "#a6e0f2fe"
                            font.family: "JetBrains Mono"; font.pixelSize: 11
                        }
                    }
                }

                RowLayout {
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 36; radius: 8
                        color: "#e6050f14"
                        border.width: clave.activeFocus ? 1.5 : 1
                        border.color: clave.activeFocus ? "#7dd3fc" : "#26e0f2fe"
                        Behavior on border.color { ColorAnimation { duration: 120 } }
                        TextInput {
                            id: clave
                            anchors { fill: parent; leftMargin: 12; rightMargin: 38 }
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            focus: true
                            readOnly: espera.running
                            echoMode: root.verClave ? TextInput.Normal : TextInput.Password
                            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                            color: "#e0f2fe"; selectionColor: "#7dd3fc"; selectedTextColor: "#04202e"
                            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light
                            onTextEdited: if (!espera.running) root.aviso = ""
                            onAccepted: root.desbloquear()
                            Keys.onEscapePressed: text = ""
                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: parent.text === ""
                                text: "contraseña"
                                color: "#59e0f2fe"
                                font: parent.font
                            }
                        }
                        Icono {
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            nombre: root.verClave ? "visibility_off" : "visibility"
                            tinta: "#a6e0f2fe"; width: 16; height: 16
                            MouseArea {
                                anchors.fill: parent; anchors.margins: -6
                                onClicked: { root.verClave = !root.verClave; clave.forceActiveFocus() }
                            }
                        }
                    }
                    Rectangle {
                        implicitWidth: 36; implicitHeight: 36; radius: 8
                        color: flecha.containsMouse ? "#3d7dd3fc" : "#267dd3fc"
                        border.color: "#4d7dd3fc"
                        scale: flecha.pressed ? 0.92 : 1
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on scale { NumberAnimation { duration: 100 } }
                        opacity: espera.running ? 0.5 : 1
                        Accessible.role: Accessible.Button
                        Accessible.name: "Desbloquear"
                        Icono { anchors.centerIn: parent; nombre: "arrow_forward"; tinta: "#7dd3fc"; width: 17; height: 17 }
                        MouseArea { id: flecha; anchors.fill: parent; hoverEnabled: true; onClicked: root.desbloquear() }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: {
                            var t = [mayusculas.locked ? "bloq mayús activado" : "", root.aviso.toLowerCase()].filter(x => x).join(" · ")
                            return t !== "" ? t : "escribí tu contraseña"
                        }
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: (root.aviso !== "" || mayusculas.locked) ? "#f4bd6a" : "#a6e0f2fe"
                        font.family: "JetBrains Mono"; font.pixelSize: 11
                    }
                    Text {
                        text: "entrar"
                        color: "#7dd3fc"
                        font.family: "JetBrains Mono"; font.pixelSize: 11
                        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.desbloquear() }
                    }
                }
            }
        }
    }

    // Controles inferiores
    Rectangle {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 }
        visible: sesion.canSwitchUser || root.suspendToRamSupported
        width: botones.implicitWidth + 24; height: 36; radius: 18
        color: "#b31b2028"; border.color: "#26e0f2fe"

        component Boton: Rectangle {
            id: boton
            property alias icono: dibujo.nombre
            property alias texto: letras.text
            signal pulsado()
            implicitWidth: fila.implicitWidth + 16
            implicitHeight: 28; radius: 14
            color: zona.containsMouse ? "#9929313d" : "transparent"
            Row {
                id: fila
                anchors.centerIn: parent; spacing: 6
                Icono { id: dibujo; anchors.verticalCenter: parent.verticalCenter; tinta: letras.color; width: 16; height: 16 }
                Text {
                    id: letras
                    anchors.verticalCenter: parent.verticalCenter
                    color: zona.containsMouse ? "#e0f2fe" : "#a6e0f2fe"
                    font.family: "Inter"; font.pixelSize: 11; font.weight: Font.Light
                }
            }
            MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; onClicked: boton.pulsado() }
        }

        Row {
            id: botones
            anchors.centerIn: parent; spacing: 8
            Boton {
                visible: sesion.canSwitchUser
                icono: "switch_account"; texto: "Cambiar usuario"
                onPulsado: sesion.switchUser()
            }
            Boton {
                visible: root.suspendToRamSupported
                icono: "bedtime"; texto: "Suspender"
                onPulsado: root.suspendToRam()
            }
        }
    }
}
