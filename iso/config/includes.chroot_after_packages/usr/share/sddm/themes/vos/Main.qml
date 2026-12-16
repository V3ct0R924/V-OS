import QtQuick

Rectangle {
    id: raiz
    color: "#050f14"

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
            aviso.text = "clave incorrecta"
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
    Rectangle { anchors.fill: parent; color: "#8c050f14" }

    // Halo cian detras del reloj
    Image {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 - height / 2 - 20
        width: 1000; height: 1000
        source: "halo.png"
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
                text: Qt.formatTime(raiz.ahora, "HH:mm")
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
            anchors.horizontalCenter: parent.horizontalCenter
            width: 320; height: tarjeta.height + 40
            radius: 16
            color: "#d90a1d26"
            border.color: "#26e0f2fe"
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
                x: 20; y: 20
                width: parent.width - 40
                spacing: 14

                Row {
                    spacing: 12
                    Rectangle {
                        width: 36; height: 36; radius: 18
                        color: "#0a000000"; border.color: "#26e0f2fe"
                        Text {
                            anchors.centerIn: parent
                            text: usuario.text.charAt(0).toLowerCase()
                            color: "#7dd3fc"; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Light
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        // Se puede editar para entrar con otro usuario.
                        TextInput {
                            id: usuario
                            width: tarjeta.width - 48
                            text: userModel.lastUser
                            color: "#e0f2fe"; selectionColor: "#7dd3fc"; selectedTextColor: "#04202e"
                            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light
                            selectByMouse: true
                            KeyNavigation.tab: clave
                            onAccepted: clave.forceActiveFocus()
                        }
                        Text {
                            text: "wayland · iniciar sesión"
                            color: "#a6e0f2fe"
                            font.family: "JetBrains Mono"; font.pixelSize: 11
                        }
                    }
                }

                Row {
                    spacing: 8
                    Rectangle {
                        width: tarjeta.width - 44; height: 36; radius: 8
                        color: "#e6050f14"
                        border.width: clave.activeFocus ? 1.5 : 1
                        border.color: clave.activeFocus ? "#7dd3fc" : "#26e0f2fe"
                        Behavior on border.color { ColorAnimation { duration: 120 } }
                        Text {
                            x: 12; anchors.verticalCenter: parent.verticalCenter
                            visible: clave.text === ""
                            text: "contraseña"; color: "#59e0f2fe"
                            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light
                        }
                        TextInput {
                            id: clave
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            clip: true; focus: true
                            color: "#e0f2fe"; selectionColor: "#7dd3fc"; selectedTextColor: "#04202e"
                            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light
                            KeyNavigation.tab: usuario
                            onAccepted: raiz.entrar()
                        }
                    }
                    Rectangle {
                        width: 36; height: 36; radius: 8
                        color: flecha.containsMouse ? "#3d7dd3fc" : "#267dd3fc"
                        border.color: "#4d7dd3fc"
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Text { anchors.centerIn: parent; text: "→"; color: "#7dd3fc"; font.family: "JetBrains Mono"; font.pixelSize: 16 }
                        MouseArea { id: flecha; anchors.fill: parent; hoverEnabled: true; onClicked: raiz.entrar() }
                    }
                }

                Item {
                    width: parent.width; height: pista.implicitHeight
                    Text {
                        id: pista
                        width: parent.width - 50
                        elide: Text.ElideRight
                        text: aviso.text !== "" ? aviso.text : (sesiones.count > 0 && sesiones.itemAt(raiz.sesion)
                              ? sesiones.itemAt(raiz.sesion).nombre.toLowerCase() : "escribí tu contraseña")
                        color: aviso.text !== "" ? "#ff897d" : "#a6e0f2fe"
                        font.family: "JetBrains Mono"; font.pixelSize: 11
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -6
                            onClicked: if (sesiones.count > 0) raiz.sesion = (raiz.sesion + 1) % sesiones.count
                        }
                    }
                    Text {
                        anchors.right: parent.right
                        text: "entrar"; color: "#7dd3fc"
                        font.family: "JetBrains Mono"; font.pixelSize: 11
                        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: raiz.entrar() }
                    }
                }
            }
        }
    }
    // Texto de avisos (invisible; la pista de la tarjeta lo muestra)
    Text { id: aviso; visible: false }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 24
        spacing: 24
        Repeater {
            model: ["suspender", "reiniciar", "apagar"]
            delegate: Text {
                text: modelData
                color: boton.containsMouse ? "#e0f2fe" : "#a6e0f2fe"
                font.family: "JetBrains Mono"; font.pixelSize: 11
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
