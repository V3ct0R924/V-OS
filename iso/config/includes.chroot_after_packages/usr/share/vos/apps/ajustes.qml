// Ajustes de V-OS. Los cambios se aplican al instante.
import QtQuick
import QtQuick.Window
import org.kde.plasma.plasma5support as P5Support
import "file:///usr/share/vos/qml" as VOS

Window {
    id: ventana
    width: 1040
    height: 660
    minimumWidth: 760
    minimumHeight: 480
    visible: true
    title: "Ajustes"
    color: "#101216"

    readonly property color obsidiana: "#101216"
    readonly property color grafito: "#1B2028"
    readonly property color pizarra: "#29313D"
    readonly property color escarcha: "#DCE3EB"
    readonly property color apagado: "#8995A5"
    readonly property color acento: "#6C9DCE"
    readonly property color sobreAcento: "#001D34"
    readonly property color contenedor: "#094A76"
    readonly property color borde: "#2C3139"
    readonly property string conf: "$HOME/.config/vos/ajustes.conf"

    property int pagina: 0
    property string busqueda: ""
    property bool translucido: true
    property bool desenfoque: true
    property bool sinMovimiento: false
    property int radio: 12
    property string fondoActual: "montanas"
    property string infoSistema: ""

    readonly property var categorias: [
        { t: "Aspecto y cristal", s: "palette", k: "aspecto cristal fondo tema" },
        { t: "Pantalla", s: "desktop_windows", k: "pantalla resolucion monitor" },
        { t: "Red y Wi-Fi", s: "wifi", k: "red wifi internet" },
        { t: "Sonido y dispositivos", s: "volume_up", k: "sonido audio bluetooth" },
        { t: "Energia", s: "battery_charging_full", k: "energia bateria suspender" },
        { t: "Usuarios y seguridad", s: "shield_person", k: "usuarios seguridad contrasena" },
        { t: "Acerca de V-OS", s: "info", k: "acerca version sistema" }
    ]
    readonly property var modulosKde: ["", "kcm_kscreen", "kcm_networkmanagement", "kcm_pulseaudio", "kcm_powerdevilprofilesconfig", "kcm_users", ""]
    readonly property var fondos: [
        { id: "montanas", n: "Picos velados" }, { id: "cabana", n: "Cabana en la niebla" },
        { id: "fiordo", n: "Muelle silencioso" }, { id: "original", n: "Monolito oscuro" }
    ]

    P5Support.DataSource {
        id: ejecutar
        engine: "executable"
        onNewData: (orden, datos) => {
            if (orden.indexOf("cat /etc/os-release") === 0) ventana.infoSistema = datos["stdout"]
            if (orden.indexOf("#leer") >= 0) leer(datos["stdout"])
            disconnectSource(orden)
        }
    }
    function sh(c) { ejecutar.connectSource(c) }
    function leer(t) {
        var m = {}
        t.split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) m[l.slice(0, i)] = l.slice(i + 1) })
        if (m.translucido !== undefined) translucido = m.translucido === "1"
        if (m.desenfoque !== undefined) desenfoque = m.desenfoque === "1"
        if (m.movimiento !== undefined) sinMovimiento = m.movimiento === "1"
        if (m.radio !== undefined) radio = parseInt(m.radio)
        if (m.fondo) fondoActual = m.fondo
    }
    function guardar(clave, valor) {
        sh("mkdir -p \"$HOME/.config/vos\"; touch \"" + conf + "\"; sed -i '/^" + clave + "=/d' \"" + conf + "\"; echo '" + clave + "=" + valor + "' >> \"" + conf + "\"")
    }
    function kwin(grupo, clave, valor) {
        sh("kwriteconfig6 --file kwinrc --group " + grupo + " --key " + clave + " " + valor + "; dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure")
    }
    function aplicarMovimiento(quieto) {
        var v = quieto ? "false" : "true"
        var efectos = ["scale", "magiclamp", "slide", "slidingpopups", "fadingpopups"]
        efectos.forEach(function (e) { kwin("Plugins", e + "Enabled", v) })
        sh("kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor " + (quieto ? "0" : "1"))
    }
    function ponerFondo(id) {
        fondoActual = id
        guardar("fondo", id)
        sh("plasma-apply-wallpaperimage /usr/share/wallpapers/VOS-" + id + "/contents/images/1920x1080.png")
    }
    function restaurar() {
        translucido = true; desenfoque = true; sinMovimiento = false; radio = 12
        kwin("Plugins", "blurEnabled", "true"); aplicarMovimiento(false)
        ponerFondo("montanas")
        sh("rm -f \"" + conf + "\"")
    }
    Component.onCompleted: {
        sh("cat \"" + conf + "\" 2>/dev/null; true #leer")
        sh("cat /etc/os-release; echo kernel=$(uname -r); echo equipo=$(hostname)")
    }
    function dato(clave) {
        var r = new RegExp("^" + clave + "=\"?([^\"\\n]*)", "m").exec(infoSistema)
        return r ? r[1] : "—"
    }

    // ---------- componentes ----------
    component Pastilla: Rectangle {
        property alias texto: t.text
        property bool primario: false
        signal pulsado()
        implicitWidth: t.implicitWidth + 32
        implicitHeight: 36
        radius: 8
        color: primario ? (m.containsMouse ? "#8AB3DB" : ventana.acento) : (m.containsMouse ? ventana.pizarra : "transparent")
        border.width: primario ? 0 : 1
        border.color: ventana.borde
        Behavior on color { ColorAnimation { duration: 120 } }
        Text { id: t; anchors.centerIn: parent; color: parent.primario ? ventana.sobreAcento : ventana.escarcha
            font.family: "Instrument Sans"; font.pixelSize: 13; font.weight: Font.Medium }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.pulsado() }
    }
    component Interruptor: Rectangle {
        property bool activo
        signal cambiado(bool valor)
        width: 44; height: 24; radius: 12
        color: activo ? ventana.acento : ventana.pizarra
        Behavior on color { ColorAnimation { duration: 120 } }
        Rectangle {
            width: 18; height: 18; radius: 9; y: 3
            x: parent.activo ? 23 : 3
            color: parent.activo ? ventana.sobreAcento : ventana.apagado
            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.cambiado(!parent.activo) }
    }
    component Fila: Rectangle {
        property string titulo
        property string detalle
        default property alias derecha: lugar.data
        height: 64
        radius: 12
        color: ventana.grafito
        border.width: 1
        border.color: ventana.borde
        Column {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left; anchors.leftMargin: 18
            anchors.right: lugar.left; anchors.rightMargin: 12
            spacing: 2
            Text { text: titulo; color: ventana.escarcha; font.family: "Instrument Sans"; font.pixelSize: 14; font.weight: Font.Medium }
            Text { text: detalle; color: ventana.apagado; font.family: "Instrument Sans"; font.pixelSize: 12; width: parent.width; elide: Text.ElideRight }
        }
        Item { id: lugar; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
            width: childrenRect.width; height: childrenRect.height }
    }
    component Titulo: Column {
        property string t
        property string s
        spacing: 4
        Text { text: parent.t; color: ventana.escarcha; font.family: "Red Hat Text"; font.pixelSize: 26; font.weight: Font.DemiBold }
        Text { text: parent.s; color: ventana.apagado; font.family: "Instrument Sans"; font.pixelSize: 14 }
    }

    // ---------- barra lateral ----------
    Rectangle {
        id: lateral
        width: 240
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        color: "#171C24"
        Rectangle { width: 1; height: parent.height; anchors.right: parent.right; color: ventana.borde }

        Rectangle {
            id: caja
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 16 }
            height: 38; radius: 8
            color: ventana.obsidiana
            border.width: 1
            border.color: campo.activeFocus ? ventana.acento : ventana.borde
            VOS.Icono { nombre: "search"; tinta: ventana.apagado; anchors.verticalCenter: parent.verticalCenter; x: 12 }
            TextInput {
                id: campo
                anchors { left: parent.left; leftMargin: 36; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                color: ventana.escarcha; selectionColor: ventana.contenedor
                font.family: "Instrument Sans"; font.pixelSize: 13
                clip: true
                onTextChanged: ventana.busqueda = text.toLowerCase()
            }
            Text { visible: !campo.text && !campo.activeFocus; text: "Buscar ajustes…"; color: ventana.apagado
                anchors { left: parent.left; leftMargin: 36; verticalCenter: parent.verticalCenter }
                font.family: "Instrument Sans"; font.pixelSize: 13 }
        }

        Column {
            anchors { top: caja.bottom; topMargin: 12; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 }
            spacing: 2
            Repeater {
                model: ventana.categorias
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool coincide: ventana.busqueda === "" || (modelData.t + " " + modelData.k).toLowerCase().indexOf(ventana.busqueda) >= 0
                    visible: coincide
                    width: parent.width
                    height: coincide ? 40 : 0
                    radius: 8
                    color: ventana.pagina === index ? ventana.contenedor : (h.containsMouse ? ventana.grafito : "transparent")
                    Behavior on color { ColorAnimation { duration: 120 } }
                    VOS.Icono { nombre: modelData.s; tinta: ventana.pagina === index ? "#CFE5FF" : ventana.apagado
                        implicitWidth: 20; implicitHeight: 20; anchors.verticalCenter: parent.verticalCenter; x: 12 }
                    Text { text: modelData.t; anchors.verticalCenter: parent.verticalCenter; x: 44
                        color: ventana.pagina === index ? "#CFE5FF" : ventana.escarcha
                        font.family: "Instrument Sans"; font.pixelSize: 14; font.weight: Font.Medium }
                    MouseArea { id: h; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: ventana.pagina = index }
                }
            }
        }

        Rectangle {
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 16 }
            height: 52; radius: 12; color: ventana.obsidiana
            border.width: 1; border.color: ventana.borde
            Column {
                anchors.verticalCenter: parent.verticalCenter; x: 14; spacing: 1
                Text { text: ventana.dato("PRETTY_NAME"); color: ventana.escarcha; font.family: "Instrument Sans"; font.pixelSize: 12; font.weight: Font.Medium }
                Text { text: "Vector Core"; color: ventana.apagado; font.family: "Source Code Pro"; font.pixelSize: 11 }
            }
        }
    }

    // ---------- contenido ----------
    Item {
        id: contenido
        anchors { top: parent.top; bottom: parent.bottom; left: lateral.right; right: parent.right }
        clip: true

        // Pagina 0: aspecto
        Flickable {
            id: p0
            visible: ventana.pagina === 0
            anchors.fill: parent
            contentWidth: width
            contentHeight: c0.height + 80
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: c0
                x: 32; y: 32
                width: p0.width - 64
                spacing: 12
                Titulo { t: "Aspecto y cristal"; s: "Fondo, transparencias y movimiento del escritorio." }
                Item { width: 1; height: 8 }

                Rectangle {
                    width: parent.width; height: 120; radius: 12
                    color: ventana.grafito; border.width: 1; border.color: ventana.borde
                    Row {
                        anchors.fill: parent; anchors.margins: 14; spacing: 14
                        Rectangle {
                            width: 156; height: parent.height; radius: 8; clip: true; color: ventana.obsidiana
                            Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                source: "file:///usr/share/wallpapers/VOS-" + ventana.fondoActual + "/contents/images/1920x1080.png"
                                sourceSize.width: 320 }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter; spacing: 4; width: parent.width - 156 - 14 - 170
                            Text { text: { for (var i = 0; i < ventana.fondos.length; i++) if (ventana.fondos[i].id === ventana.fondoActual) return ventana.fondos[i].n; return "" }
                                color: ventana.escarcha; font.family: "Red Hat Text"; font.pixelSize: 17; font.weight: Font.DemiBold }
                            Text { text: "1920×1080 · Fondo activo"; color: ventana.apagado; font.family: "Instrument Sans"; font.pixelSize: 12 }
                        }
                        Pastilla { anchors.verticalCenter: parent.verticalCenter; texto: "Cambiar fondo"
                            onPulsado: ventana.ponerFondo(ventana.fondos[(ventana.fondos.findIndex(function (f) { return f.id === ventana.fondoActual }) + 1) % ventana.fondos.length].id) }
                    }
                }

                Fila { width: parent.width; titulo: "Superficies translucidas"; detalle: "Ventanas y paneles con efecto de vidrio."
                    Interruptor { activo: ventana.translucido; onCambiado: (v) => { ventana.translucido = v; ventana.guardar("translucido", v ? 1 : 0)
                        ventana.kwin("Plugins", "translucencyEnabled", v ? "true" : "false") } } }
                Fila { width: parent.width; titulo: "Desenfoque del fondo"; detalle: "Difumina lo que hay detras de las superficies. Desactivalo si va lento."
                    Interruptor { activo: ventana.desenfoque; onCambiado: (v) => { ventana.desenfoque = v; ventana.guardar("desenfoque", v ? 1 : 0)
                        ventana.kwin("Plugins", "blurEnabled", v ? "true" : "false") } } }
                Fila { width: parent.width; titulo: "Reducir movimiento"; detalle: "Quita las animaciones de ventanas y paneles."
                    Interruptor { activo: ventana.sinMovimiento; onCambiado: (v) => { ventana.sinMovimiento = v; ventana.guardar("movimiento", v ? 1 : 0)
                        ventana.aplicarMovimiento(v) } } }

                Rectangle {
                    width: parent.width; height: 92; radius: 12
                    color: ventana.grafito; border.width: 1; border.color: ventana.borde
                    Text { x: 18; y: 14; text: "Radio de las esquinas"; color: ventana.escarcha; font.family: "Instrument Sans"; font.pixelSize: 14; font.weight: Font.Medium }
                    Row {
                        x: 18; y: 44; spacing: 0
                        Repeater {
                            model: [6, 12, 16]
                            delegate: Rectangle {
                                required property int modelData
                                required property int index
                                width: 80; height: 32
                                color: ventana.radio === modelData ? ventana.contenedor : ventana.obsidiana
                                border.width: 1; border.color: ventana.borde
                                radius: 8
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Text { anchors.centerIn: parent; text: modelData + " px"
                                    color: ventana.radio === modelData ? "#CFE5FF" : ventana.apagado
                                    font.family: "Instrument Sans"; font.pixelSize: 13 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { ventana.radio = modelData; ventana.guardar("radio", modelData) } }
                            }
                        }
                    }
                }

                Fila { width: parent.width; titulo: "Color de acento"; detalle: "Azul V-OS (#6C9DCE)"
                    Rectangle { width: 28; height: 28; radius: 14; color: ventana.acento; border.width: 2; border.color: ventana.escarcha } }

                Item { width: 1; height: 4 }
                Item {
                    width: parent.width; height: 36
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Los cambios se aplican al instante."
                        color: ventana.apagado; font.family: "Instrument Sans"; font.pixelSize: 12 }
                    Pastilla { anchors.right: parent.right; texto: "Restaurar valores"; onPulsado: ventana.restaurar() }
                }
            }
        }

        // Paginas 1-5: abren el modulo de KDE correspondiente
        Item {
            visible: ventana.pagina >= 1 && ventana.pagina <= 5
            anchors.fill: parent
            Column {
                x: 32; y: 32; width: parent.width - 64; spacing: 12
                Titulo { t: ventana.categorias[ventana.pagina].t
                    s: ["", "Resolucion, escala y monitores.", "Conexiones de red y Wi-Fi.", "Salida de audio, microfono y Bluetooth.",
                        "Suspension y rendimiento.", "Cuentas y contrasenas."][ventana.pagina] }
                Item { width: 1; height: 8 }
                Fila { width: parent.width; titulo: "Abrir ajustes"; detalle: "Se abre el panel completo de esta seccion."
                    Pastilla { primario: true; texto: "Abrir"
                        onPulsado: ventana.sh("kcmshell6 " + ventana.modulosKde[ventana.pagina]) } }
            }
        }

        // Pagina 6: acerca de
        Item {
            visible: ventana.pagina === 6
            anchors.fill: parent
            Column {
                x: 32; y: 32; width: parent.width - 64; spacing: 12
                Titulo { t: "Acerca de V-OS"; s: "Informacion de tu sistema." }
                Item { width: 1; height: 8 }
                Repeater {
                    model: [["Sistema", ventana.dato("PRETTY_NAME")], ["Nucleo", ventana.dato("kernel")], ["Equipo", ventana.dato("equipo")]]
                    delegate: Fila {
                        required property var modelData
                        width: parent.width
                        titulo: modelData[0]; detalle: modelData[1]
                    }
                }
                Fila { width: parent.width; titulo: "Estado de salud"; detalle: "Chequeos de integridad, validacion y diagnostico."
                    Pastilla { texto: "Ver"; onPulsado: ventana.sh("konsole -e vos-diagnostico") } }
            }
        }
    }
}
