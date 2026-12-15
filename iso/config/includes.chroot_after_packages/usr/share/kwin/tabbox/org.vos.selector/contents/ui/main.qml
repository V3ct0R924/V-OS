// Selector de ventanas (Alt+Tab) segun ideas/UI/v_os_task_switcher.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin 3.0 as KWin
import org.kde.kirigami as Kirigami

KWin.TabBoxSwitcher {
    id: selector

    Instantiator {
        active: selector.visible
        delegate: PlasmaCore.Dialog {
            id: dialogo
            location: PlasmaCore.Types.Floating
            backgroundHints: PlasmaCore.Types.NoBackground
            visible: true
            flags: Qt.Popup | Qt.X11BypassWindowManagerHint
            x: selector.screenGeometry.x + (selector.screenGeometry.width - width) / 2
            y: selector.screenGeometry.y + (selector.screenGeometry.height - height) / 2

            mainItem: FocusScope {
                id: raiz
                focus: true

                readonly property int anchoTarjeta: 208
                readonly property int altoTarjeta: 184
                readonly property int paso: 12
                readonly property int columnas: Math.max(1, Math.min(rejilla.count, 4,
                    Math.floor(selector.screenGeometry.width * 0.9 / (anchoTarjeta + paso))))
                readonly property int filas: Math.max(1, Math.min(
                    Math.ceil(rejilla.count / columnas),
                    Math.floor((selector.screenGeometry.height - 260) / (altoTarjeta + paso))))

                width: Math.max(560, columnas * (anchoTarjeta + paso) - paso + 48)
                height: contenido.implicitHeight + 48

                transform: Translate { id: subida }
                ParallelAnimation {
                    running: true
                    NumberAnimation { target: raiz; property: "opacity"; from: 0; to: 1; duration: 160 }
                    NumberAnimation { target: raiz; property: "scale"; from: 0.95; to: 1; duration: 240; easing.type: Easing.OutExpo }
                    NumberAnimation { target: subida; property: "y"; from: 14; to: 0; duration: 240; easing.type: Easing.OutExpo }
                }

                component Etiqueta: Rectangle {
                    property alias texto: letras.text
                    property bool activa: false
                    implicitWidth: letras.implicitWidth + 16
                    implicitHeight: letras.implicitHeight + 6
                    radius: 6
                    color: activa ? "#29313d" : "#99101216"
                    border.color: activa ? "#666c9dce" : "#2c3139"
                    Text {
                        id: letras
                        anchors.centerIn: parent
                        color: parent.activa ? "#dce3eb" : "#8995a5"
                        font.family: "Source Code Pro"; font.pixelSize: 11
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: "#f01b2028"
                    border.color: "#596c9dce"
                }

                ColumnLayout {
                    id: contenido
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
                    spacing: 16

                    RowLayout {
                        spacing: 8
                        Text {
                            text: "Cambiar ventana"
                            color: "#dce3eb"
                            font.family: "Red Hat Text"; font.pixelSize: 14; font.weight: Font.Medium
                        }
                        Etiqueta {
                            texto: rejilla.count + (rejilla.count === 1 ? " abierta" : " abiertas")
                        }
                        Item { Layout.fillWidth: true }
                        Etiqueta { texto: "Alt+Tab" }
                        Etiqueta { texto: "Esc" }
                    }

                    GridView {
                        id: rejilla
                        Layout.preferredWidth: raiz.columnas * cellWidth
                        // El alto y el ancho incluyen el espacio sobrante de la ultima
                        // fila y columna; si no, la lista se desplaza y corta las tarjetas.
                        Layout.preferredHeight: raiz.filas * cellHeight
                        Layout.bottomMargin: -raiz.paso
                        Layout.alignment: Qt.AlignHCenter
                        cellWidth: raiz.anchoTarjeta + raiz.paso
                        cellHeight: raiz.altoTarjeta + raiz.paso
                        Layout.rightMargin: -raiz.paso
                        // Sin recorte para que la tarjeta elegida pueda crecer.
                        clip: rejilla.count > raiz.columnas * raiz.filas
                        focus: true
                        keyNavigationWraps: true
                        highlightMoveDuration: 0
                        model: selector.model
                        currentIndex: selector.currentIndex
                        onCurrentIndexChanged: selector.currentIndex = currentIndex

                        delegate: Item {
                            id: celda
                            width: rejilla.cellWidth
                            height: rejilla.cellHeight
                            readonly property bool elegida: GridView.isCurrentItem
                            // "documento — Programa" se muestra en dos lineas.
                            readonly property var partes: String(model.caption).split(/ [—–] /)
                            readonly property string programa: partes[partes.length - 1]
                            readonly property string detalle: partes.slice(0, -1).join(" — ")
                            Accessible.name: model.caption
                            Accessible.role: Accessible.ListItem

                            Rectangle {
                                id: tarjeta
                                width: raiz.anchoTarjeta
                                height: raiz.altoTarjeta
                                radius: 12
                                scale: celda.elegida ? 1.035 : 1
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                Behavior on border.color { ColorAnimation { duration: 120 } }
                                // Las tarjetas aparecen una tras otra.
                                opacity: 0
                                SequentialAnimation {
                                    running: true
                                    PauseAnimation { duration: Math.min(index, 7) * 35 }
                                    NumberAnimation { target: tarjeta; property: "opacity"; to: 1; duration: 180 }
                                }
                                color: celda.elegida ? "#f029313d" : raton.containsMouse ? "#a629313d" : "#bf171c24"
                                border.color: celda.elegida ? "#996c9dce" : "#2c3139"
                                Behavior on color { ColorAnimation { duration: 120 } }

                                MouseArea {
                                    id: raton
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.MiddleButton)
                                            selector.model.close(index)
                                        else
                                            selector.model.activate(index)
                                    }
                                }

                                Rectangle {
                                    x: 12; y: 12
                                    width: parent.width - 24
                                    height: 112
                                    radius: 6
                                    color: "#b3101216"
                                    border.color: "#2c3139"
                                    KWin.WindowThumbnail {
                                        anchors.fill: parent
                                        anchors.margins: 3
                                        wId: windowId
                                    }
                                }

                                Kirigami.Icon {
                                    x: 12; y: 140
                                    width: 28; height: 28
                                    source: model.icon
                                }
                                Column {
                                    x: 48; y: celda.detalle ? 137 : 145
                                    width: parent.width - 60
                                    Text {
                                        width: parent.width
                                        text: celda.programa
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        color: "#dce3eb"
                                        font.family: "Instrument Sans"; font.pixelSize: 13; font.weight: Font.Medium
                                    }
                                    Text {
                                        visible: text !== ""
                                        width: parent.width
                                        text: celda.detalle
                                        textFormat: Text.PlainText
                                        elide: Text.ElideMiddle
                                        color: "#8995a5"
                                        font.family: "Source Code Pro"; font.pixelSize: 11
                                    }
                                }

                                Rectangle {
                                    visible: model.closeable && (raton.containsMouse || equis.containsMouse)
                                    anchors { right: parent.right; top: parent.top; margins: 8 }
                                    width: 24; height: 24; radius: 6
                                    color: equis.containsMouse ? "#66ff897d" : "#e6101216"
                                    Text { anchors.centerIn: parent; text: "✕"; color: "#dce3eb"; font.pixelSize: 11 }
                                    MouseArea {
                                        id: equis
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: selector.model.close(index)
                                    }
                                }
                            }
                        }

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Left)
                                moveCurrentIndexLeft()
                            else if (event.key === Qt.Key_Right)
                                moveCurrentIndexRight()
                            else if (event.key === Qt.Key_Up)
                                moveCurrentIndexUp()
                            else if (event.key === Qt.Key_Down)
                                moveCurrentIndexDown()
                        }
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#2c3139" }

                    RowLayout {
                        spacing: 4
                        Repeater {
                            model: KWin.Workspace.desktops
                            Etiqueta {
                                required property var modelData
                                required property int index
                                activa: modelData === KWin.Workspace.currentDesktop
                                texto: {
                                    const n = KWin.Workspace.stackingOrder.filter(v =>
                                        v.normalWindow && !v.skipSwitcher && v.desktops.indexOf(modelData) >= 0).length
                                    return "Escritorio " + (index + 1) + " · " +
                                        (n === 0 ? "vacío" : n + (n === 1 ? " ventana" : " ventanas"))
                                }
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            visible: raiz.width > 720
                            text: "Clic del medio: cerrar"
                            color: "#8995a5"
                            font.family: "Source Code Pro"; font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}
