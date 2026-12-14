// Reloj central: "dom 13 dic · 14:28".
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

PlasmoidItem {
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    fullRepresentation: Item {
        property var ahora: new Date()
        Layout.minimumWidth: hora.implicitWidth + 24
        Layout.preferredWidth: Layout.minimumWidth
        Timer { interval: 1000; running: true; repeat: true; onTriggered: parent.ahora = new Date() }
        Text {
            id: hora
            anchors.centerIn: parent
            text: parent.ahora.toLocaleDateString(Qt.locale("es_AR"), "ddd d MMM").replace(/\./g, "")
                  + " · " + Qt.formatTime(parent.ahora, "HH:mm")
            color: "#dce3eb"; font.family: "Instrument Sans"; font.pixelSize: 13; font.weight: Font.Medium
        }
    }
}
