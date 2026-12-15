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

    Rectangle { anchors.fill: parent; color: "#4d101216" }

    // Franja superior
    Rectangle {
        width: parent.width; height: 36
        color: "#b31b2028"
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#2c3139" }
        Row {
            x: 16; height: parent.height; spacing: 12
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "V-OS"; color: "#dce3eb"
                font.family: "Red Hat Text"; font.pixelSize: 13; font.weight: Font.DemiBold
            }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 14; color: "#2c3139" }
            Icono {
                anchors.verticalCenter: parent.verticalCenter
                nombre: "lock"; tinta: "#6c9dce"; width: 14; height: 14
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Sesión bloqueada"; color: "#8995a5"
                font.family: "Source Code Pro"; font.pixelSize: 11
            }
        }
        Row {
            anchors { right: parent.right; rightMargin: 16 }
            height: parent.height; spacing: 12
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String(distribucion.layoutNames.shortName).toUpperCase()
                color: "#8995a5"
                font.family: "Source Code Pro"; font.pixelSize: 11
            }
            Breeze.Battery { anchors.verticalCenter: parent.verticalCenter }
        }
    }

    Column {
        id: centro
        anchors.centerIn: parent
        spacing: 24
        transform: Translate { id: subida }
        ParallelAnimation {
            running: true
            NumberAnimation { target: centro; property: "opacity"; from: 0; to: 1; duration: 450 }
            NumberAnimation { target: subida; property: "y"; from: 30; to: 0; duration: 600; easing.type: Easing.OutExpo }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(root.ahora, "HH:mm")
                color: "#dce3eb"
                font.family: "Red Hat Text"; font.pixelSize: 56; font.weight: Font.DemiBold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.ahora.toLocaleDateString(root.idioma, "dddd d 'de' MMMM")
                color: "#dce3eb"
                font.family: "Instrument Sans"; font.pixelSize: 15
            }
        }

        Rectangle {
            id: tarjeta
            anchors.horizontalCenter: parent.horizontalCenter
            width: 360; height: cuerpo.implicitHeight + 32
            radius: 16
            color: "#e61b2028"
            border.color: "#2c3139"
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
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                spacing: 12

                RowLayout {
                    spacing: 12
                    Rectangle {
                        implicitWidth: 40; implicitHeight: 40; radius: 20
                        color: "#29313d"; border.color: "#736c9dce"
                        Text {
                            anchors.centerIn: parent
                            text: root.usuario.charAt(0).toUpperCase()
                            color: "#dce3eb"; font.family: "Red Hat Text"; font.pixelSize: 16
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.usuario
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: "#dce3eb"
                        font.family: "Red Hat Text"; font.pixelSize: 14; font.weight: Font.Medium
                    }
                }

                RowLayout {
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 40; radius: 8
                        color: "#e6171c24"
                        border.color: clave.activeFocus ? "#6c9dce" : "#2c3139"
                        Icono { x: 12; anchors.verticalCenter: parent.verticalCenter; nombre: "lock"; tinta: "#8995a5"; width: 17; height: 17 }
                        TextInput {
                            id: clave
                            anchors { fill: parent; leftMargin: 40; rightMargin: 40 }
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            focus: true
                            readOnly: espera.running
                            echoMode: root.verClave ? TextInput.Normal : TextInput.Password
                            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                            color: "#dce3eb"; selectionColor: "#6c9dce"
                            font.family: "Instrument Sans"; font.pixelSize: 14
                            onTextEdited: if (!espera.running) root.aviso = ""
                            onAccepted: root.desbloquear()
                            Keys.onEscapePressed: text = ""
                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: parent.text === ""
                                text: "Escribí tu clave"
                                color: "#8995a5"
                                font: parent.font
                            }
                        }
                        Icono {
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            nombre: root.verClave ? "visibility_off" : "visibility"
                            tinta: "#8995a5"; width: 17; height: 17
                            MouseArea {
                                anchors.fill: parent; anchors.margins: -6
                                onClicked: { root.verClave = !root.verClave; clave.forceActiveFocus() }
                            }
                        }
                    }
                    Rectangle {
                        implicitWidth: 40; implicitHeight: 40; radius: 8
                        color: flecha.containsMouse ? "#dce3eb" : "#6c9dce"
                        scale: flecha.pressed ? 0.92 : 1
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on scale { NumberAnimation { duration: 100 } }
                        opacity: espera.running ? 0.5 : 1
                        Accessible.role: Accessible.Button
                        Accessible.name: "Desbloquear"
                        Icono { anchors.centerIn: parent; nombre: "arrow_forward"; tinta: "#001d34"; width: 20; height: 20 }
                        MouseArea { id: flecha; anchors.fill: parent; hoverEnabled: true; onClicked: root.desbloquear() }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: [mayusculas.locked ? "Bloq Mayús activado" : "", root.aviso].filter(t => t).join(" · ")
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: "#f4bd6a"
                    font.family: "Instrument Sans"; font.pixelSize: 12
                }
            }
        }
    }

    // Controles inferiores
    Rectangle {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 }
        visible: sesion.canSwitchUser || root.suspendToRamSupported
        width: botones.implicitWidth + 24; height: 36; radius: 18
        color: "#b31b2028"; border.color: "#2c3139"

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
                    color: zona.containsMouse ? "#dce3eb" : "#8995a5"
                    font.family: "Instrument Sans"; font.pixelSize: 11; font.weight: Font.Medium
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
