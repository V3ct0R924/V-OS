import QtQuick 2.0
import calamares.slideshow 1.0

Presentation {
    id: presentation

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#101219"
        }
        Text {
            anchors.centerIn: parent
            color: "#e8e9ee"
            font.pointSize: 18
            text: "Instalando V-OS..."
        }
    }
}
