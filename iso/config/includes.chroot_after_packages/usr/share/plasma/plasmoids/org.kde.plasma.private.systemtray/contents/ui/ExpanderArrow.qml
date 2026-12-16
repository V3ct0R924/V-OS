// V-OS: la bandeja no muestra la flecha de "iconos ocultos" (ver ideas/V-OS Nocturne).
// Reemplaza a la de plasma-workspace y no ocupa lugar en la barra.
import QtQuick

Item {
    property bool vertical: false
    property int iconSize: 0
    implicitWidth: 0
    implicitHeight: 0
    visible: false
}
