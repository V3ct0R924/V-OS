import QtQuick

Rectangle {
    id: raiz
    color: "#101216"

    property var ahora: new Date()
    property int sesion: sessionModel.lastIndex
    property var idioma: Qt.locale("es_AR")

    function entrar() {
        aviso.text = ""
        sddm.login(usuario.text, clave.text, sesion)
    }

    Timer { interval: 1000; running: true; repeat: true; onTriggered: raiz.ahora = new Date() }
    Connections {
        target: sddm
        function onLoginFailed() {
            aviso.text = "Clave incorrecta"
            clave.text = ""
            sacudida.restart()
            clave.forceActiveFocus()
        }
    }
    Repeater {
        id: sesiones
        model: sessionModel
        delegate: Item { property string nombre: model.name }
    }

    Image { anchors.fill: parent; source: config.background; fillMode: Image.PreserveAspectCrop }
    Rectangle { anchors.fill: parent; color: "#73101216" }

    Text {
        x: 16; y: 9
        text: "V-OS"; color: "#dce3eb"
        font.family: "Red Hat Text"; font.pixelSize: 14; font.weight: Font.DemiBold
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
            spacing: 4
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(raiz.ahora, "HH:mm")
                color: "#dce3eb"
                font.family: "Red Hat Text"; font.pixelSize: 56; font.weight: Font.DemiBold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: raiz.ahora.toLocaleDateString(raiz.idioma, "dddd d 'de' MMMM")
                color: "#dce3eb"
                font.family: "Instrument Sans"; font.pixelSize: 15
            }
        }

        Rectangle {
            width: 340; height: tarjeta.height + 48
            radius: 16
            color: "#cc1b2028"
            border.color: "#2c3139"
            transform: Translate { id: temblor }
            SequentialAnimation {
                id: sacudida
                NumberAnimation { target: temblor; property: "x"; to: -12; duration: 50 }
                NumberAnimation { target: temblor; property: "x"; to: 10; duration: 70 }
                NumberAnimation { target: temblor; property: "x"; to: -6; duration: 70 }
                NumberAnimation { target: temblor; property: "x"; to: 0; duration: 60 }
            }

            Column {
                id: tarjeta
                x: 24; y: 24
                width: parent.width - 48
                spacing: 12

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 56; height: 56; radius: 28
                    color: "#29313d"; border.color: "#666c9dce"
                    Text {
                        anchors.centerIn: parent
                        text: usuario.text.charAt(0).toUpperCase()
                        color: "#dce3eb"; font.family: "Red Hat Text"; font.pixelSize: 20
                    }
                }

                // Se puede editar para entrar con otro usuario.
                TextInput {
                    id: usuario
                    width: parent.width
                    horizontalAlignment: TextInput.AlignHCenter
                    text: userModel.lastUser
                    color: "#dce3eb"; selectionColor: "#6c9dce"
                    font.family: "Red Hat Text"; font.pixelSize: 18; font.weight: Font.DemiBold
                    selectByMouse: true
                    KeyNavigation.tab: clave
                    onAccepted: clave.forceActiveFocus()
                }

                Row {
                    spacing: 8
                    Rectangle {
                        width: tarjeta.width - 48; height: 40; radius: 8
                        color: "#e6171c24"
                        border.color: clave.activeFocus ? "#6c9dce" : "#2c3139"
                        Text {
                            x: 12; anchors.verticalCenter: parent.verticalCenter
                            visible: clave.text === ""
                            text: "Clave"; color: "#8995a5"
                            font.family: "Instrument Sans"; font.pixelSize: 14
                        }
                        TextInput {
                            id: clave
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            clip: true; focus: true
                            color: "#dce3eb"; font.pixelSize: 14
                            KeyNavigation.tab: usuario
                            onAccepted: raiz.entrar()
                        }
                    }
                    Rectangle {
                        width: 40; height: 40; radius: 8
                        color: flecha.containsMouse ? "#dce3eb" : "#6c9dce"
                        Text { anchors.centerIn: parent; text: "→"; color: "#001d34"; font.pixelSize: 20 }
                        MouseArea { id: flecha; anchors.fill: parent; hoverEnabled: true; onClicked: raiz.entrar() }
                    }
                }

                Text {
                    id: aviso
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    visible: text !== ""
                    color: "#ff897d"; font.family: "Instrument Sans"; font.pixelSize: 12
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: sesiones.count > 0 && sesiones.itemAt(raiz.sesion)
                          ? sesiones.itemAt(raiz.sesion).nombre : ""
                    color: "#8995a5"; font.family: "Instrument Sans"; font.pixelSize: 11
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -6
                        onClicked: raiz.sesion = (raiz.sesion + 1) % sesiones.count
                    }
                }
            }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 24
        spacing: 24
        Repeater {
            model: ["Suspender", "Reiniciar", "Apagar"]
            delegate: Text {
                text: modelData
                color: boton.containsMouse ? "#dce3eb" : "#8995a5"
                font.family: "Instrument Sans"; font.pixelSize: 12
                MouseArea {
                    id: boton
                    anchors.fill: parent; anchors.margins: -8; hoverEnabled: true
                    onClicked: {
                        if (index === 0) sddm.suspend()
                        else if (index === 1) sddm.reboot()
                        else sddm.powerOff()
                    }
                }
            }
        }
    }
}
