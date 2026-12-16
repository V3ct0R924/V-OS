// Reloj central (Nocturne): "mar 15 dic · 14:30" en monoespaciada.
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
            text: parent.ahora.toLocaleDateString(Qt.locale("es_AR"), "ddd d MMM").replace(/\./g, "").toLowerCase()
                  + " · " + Qt.formatTime(parent.ahora, "HH:mm")
            color: "#e6e0f2fe"; font.family: "JetBrains Mono"; font.pixelSize: 12; font.weight: Font.Light
            font.letterSpacing: 0.4
        }
    }
}
