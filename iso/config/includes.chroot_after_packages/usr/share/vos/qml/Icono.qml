// Icono monocromo de Material Symbols (Apache 2.0), tinta segun el diseno.
import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.Icon {
    property string nombre
    property color tinta: "#dce3eb"
    source: Qt.resolvedUrl("../iconos/" + nombre + ".svg")
    isMask: true
    color: tinta
    implicitWidth: 16
    implicitHeight: 16
}
