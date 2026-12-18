// Ajustes de V-OS. Los cambios se aplican al instante.
import QtQuick
import QtQuick.Window
import org.kde.plasma.plasma5support as P5Support
import "file:///usr/share/vos/qml" as VOS

Window {
    id: ventana
    width: 800
    height: 560
    minimumWidth: 640
    minimumHeight: 420
    visible: true
    title: "ajustes del sistema"
    color: "#050f14"

    readonly property color obsidiana: "#050f14"
    readonly property color grafito: "#0a1d26"
    readonly property color pizarra: "#1ae0f2fe"
    readonly property color escarcha: "#e0f2fe"
    readonly property color apagado: "#a6e0f2fe"
    readonly property color acento: "#7dd3fc"
    readonly property color sobreAcento: "#04202e"
    readonly property color contenedor: "#267dd3fc"
    readonly property color borde: "#26e0f2fe"
    readonly property string conf: "$HOME/.config/vos/ajustes.conf"

    property int pagina: 0
    property string busqueda: ""
    property bool translucido: true
    property bool desenfoque: true
    property bool sinMovimiento: false
    property int radio: 12
    property string fondoActual: "observatorio"
    property string infoSistema: ""
    property bool modoJuego: false

    readonly property var categorias: [
        { t: "atmósfera", s: "palette", k: "aspecto cristal fondo tema atmosfera" },
        { t: "pantalla", s: "desktop_windows", k: "pantalla resolucion monitor" },
        { t: "red", s: "wifi", k: "red wifi internet" },
        { t: "sonido", s: "volume_up", k: "sonido audio bluetooth" },
        { t: "energía", s: "battery_charging_full", k: "energia bateria suspender" },
        { t: "usuarios", s: "shield_person", k: "usuarios seguridad contrasena" },
        { t: "juegos", s: "monitoring", k: "juegos steam rendimiento fps proton" },
        { t: "sistema", s: "info", k: "acerca version sistema" }
    ]
    readonly property var modulosKde: ["", "kcm_kscreen", "kcm_networkmanagement", "kcm_pulseaudio", "kcm_powerdevilprofilesconfig", "kcm_users", "", ""]
    readonly property var fondos: [
        { id: "observatorio", n: "observatorio nocturno" }, { id: "montanas", n: "picos velados" },
        { id: "cabana", n: "cabaña en la niebla" }, { id: "fiordo", n: "muelle silencioso" },
        { id: "original", n: "monolito oscuro" }
    ]

    P5Support.DataSource {
        id: ejecutar
        engine: "executable"
        onNewData: (orden, datos) => {
            if (orden.indexOf("cat /etc/os-release") === 0) ventana.infoSistema = datos["stdout"]
            if (orden.indexOf("#leer") >= 0) leer(datos["stdout"])
            if (orden.indexOf("#juego") >= 0) ventana.modoJuego = datos["stdout"].indexOf("juego=1") >= 0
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
        var efectos = ["scale", "magiclamp", "vos3d", "slidingpopups", "fadingpopups"]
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
        ponerFondo("observatorio")
        sh("rm -f \"" + conf + "\"")
    }
    Component.onCompleted: {
        sh("cat \"" + conf + "\" 2>/dev/null; true #leer")
        sh("/usr/bin/vos-juego estado #juego")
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
        implicitWidth: t.implicitWidth + 24
        implicitHeight: 30
        radius: 6
        color: primario ? (m.containsMouse ? "#e0f2fe" : ventana.acento) : (m.containsMouse ? ventana.pizarra : "transparent")
        border.width: primario ? 0 : 1
        border.color: ventana.borde
        Behavior on color { ColorAnimation { duration: 120 } }
        Text { id: t; anchors.centerIn: parent; color: parent.primario ? ventana.sobreAcento : ventana.escarcha
            font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Light }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.pulsado() }
    }
    component Interruptor: Rectangle {
        property bool activo
        signal cambiado(bool valor)
        width: 36; height: 20; radius: 10
        color: activo ? ventana.contenedor : ventana.pizarra
        border.width: 1; border.color: activo ? "#807dd3fc" : ventana.borde
        Behavior on color { ColorAnimation { duration: 120 } }
        Rectangle {
            width: 12; height: 12; radius: 6; y: 3
            x: parent.activo ? 20 : 4
            color: parent.activo ? ventana.acento : ventana.apagado
            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.cambiado(!parent.activo) }
    }
    component Fila: Rectangle {
        property string titulo
        property string detalle
        default property alias derecha: lugar.data
        height: 52
        radius: 8
        color: ventana.grafito
        border.width: 1
        border.color: ventana.borde
        Column {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left; anchors.leftMargin: 16
            anchors.right: lugar.left; anchors.rightMargin: 12
            spacing: 1
            Text { text: titulo; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light }
            Text { text: detalle; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 11; width: parent.width; elide: Text.ElideRight }
        }
        Item { id: lugar; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
            width: childrenRect.width; height: childrenRect.height }
    }
    component Titulo: Column {
        property string t
        property string s
        spacing: 4
        Text { text: parent.t; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 20; font.weight: Font.Light }
        Text { text: parent.s; color: ventana.apagado; font.family: "Inter"; font.pixelSize: 11 }
        Rectangle { width: 1; height: 6; color: "transparent" }
    }

    // ---------- barra lateral ----------
    Rectangle {
        id: lateral
        width: 200
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        color: "#660a1d26"
        Rectangle { width: 1; height: parent.height; anchors.right: parent.right; color: ventana.borde }

        Rectangle {
            id: caja
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
            height: 32; radius: 6
            color: ventana.obsidiana
            border.width: 1
            border.color: campo.activeFocus ? ventana.acento : ventana.borde
            VOS.Icono { nombre: "search"; tinta: ventana.apagado; anchors.verticalCenter: parent.verticalCenter; x: 12 }
            TextInput {
                id: campo
                anchors { left: parent.left; leftMargin: 36; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                color: ventana.escarcha; selectionColor: ventana.contenedor
                font.family: "Inter"; font.pixelSize: 13
                clip: true
                onTextChanged: ventana.busqueda = text.toLowerCase()
            }
            Text { visible: !campo.text && !campo.activeFocus; text: "buscar…"; color: ventana.apagado
                anchors { left: parent.left; leftMargin: 36; verticalCenter: parent.verticalCenter }
                font.family: "Inter"; font.pixelSize: 13 }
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
                    height: coincide ? 34 : 0
                    radius: 6
                    border.width: ventana.pagina === index ? 1 : 0
                    border.color: "#407dd3fc"
                    color: ventana.pagina === index ? "#267dd3fc" : (h.containsMouse ? ventana.grafito : "transparent")
                    Behavior on color { ColorAnimation { duration: 120 } }
                    VOS.Icono { nombre: modelData.s; tinta: ventana.pagina === index ? "#e0f2fe" : ventana.apagado
                        implicitWidth: 16; implicitHeight: 16; anchors.verticalCenter: parent.verticalCenter; x: 12 }
                    Text { text: modelData.t; anchors.verticalCenter: parent.verticalCenter; x: 38
                        color: ventana.pagina === index ? "#e0f2fe" : ventana.escarcha
                        font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light }
                    MouseArea { id: h; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: ventana.pagina = index }
                }
            }
        }

        Rectangle {
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 12 }
            height: 46; radius: 8; color: ventana.obsidiana
            border.width: 1; border.color: ventana.borde
            Column {
                anchors.verticalCenter: parent.verticalCenter; x: 14; spacing: 1
                Text { text: "v-os · wayland"; color: ventana.escarcha; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                Text { text: "vector core"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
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
                x: 24; y: 22
                width: p0.width - 48
                spacing: 10
                Titulo { t: "atmósfera y vidrio"; s: "superficies esmeriladas, escena activa y geometría de ventanas." }

                Rectangle {
                    width: parent.width; height: 76; radius: 8
                    color: ventana.grafito; border.width: 1; border.color: ventana.borde
                    Row {
                        anchors.fill: parent; anchors.margins: 10; spacing: 12
                        Rectangle {
                            width: 108; height: parent.height; radius: 6; clip: true; color: ventana.obsidiana
                            Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                source: "file:///usr/share/wallpapers/VOS-" + ventana.fondoActual + "/contents/images/1920x1080.png"
                                sourceSize.width: 320 }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter; spacing: 2; width: parent.width - 108 - 12 - 130
                            Text { text: { for (var i = 0; i < ventana.fondos.length; i++) if (ventana.fondos[i].id === ventana.fondoActual) return ventana.fondos[i].n; return "" }
                                color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light }
                            Text { text: "16:9 · escena activa"; color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                        }
                        Pastilla { anchors.verticalCenter: parent.verticalCenter; texto: "cambiar fondo"
                            onPulsado: ventana.ponerFondo(ventana.fondos[(ventana.fondos.findIndex(function (f) { return f.id === ventana.fondoActual }) + 1) % ventana.fondos.length].id) }
                    }
                }

                Fila { width: parent.width; titulo: "Superficies translúcidas"; detalle: "ventanas y paneles con efecto de vidrio."
                    Interruptor { activo: ventana.translucido; onCambiado: (v) => { ventana.translucido = v; ventana.guardar("translucido", v ? 1 : 0)
                        ventana.kwin("Plugins", "translucencyEnabled", v ? "true" : "false") } } }
                Fila { width: parent.width; titulo: "Desenfoque esmerilado"; detalle: "difumina lo que hay detrás de los paneles. desactivalo si va lento."
                    Interruptor { activo: ventana.desenfoque; onCambiado: (v) => { ventana.desenfoque = v; ventana.guardar("desenfoque", v ? 1 : 0)
                        ventana.kwin("Plugins", "blurEnabled", v ? "true" : "false") } } }
                Fila { width: parent.width; titulo: "Reducir movimiento"; detalle: "quita las animaciones de ventanas y paneles."
                    Interruptor { activo: ventana.sinMovimiento; onCambiado: (v) => { ventana.sinMovimiento = v; ventana.guardar("movimiento", v ? 1 : 0)
                        ventana.aplicarMovimiento(v) } } }

                Rectangle {
                    width: parent.width; height: 52; radius: 8
                    color: ventana.grafito; border.width: 1; border.color: ventana.borde
                    Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "Radio de las esquinas"; color: ventana.escarcha; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Light }
                    Row {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        Repeater {
                            model: [6, 12, 16]
                            delegate: Rectangle {
                                required property int modelData
                                required property int index
                                width: 52; height: 28
                                color: ventana.radio === modelData ? ventana.contenedor : "transparent"
                                border.width: 1; border.color: ventana.radio === modelData ? "#407dd3fc" : "transparent"
                                radius: 6
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Text { anchors.centerIn: parent; text: modelData + "px"
                                    color: ventana.radio === modelData ? "#e0f2fe" : ventana.apagado
                                    font.family: "JetBrains Mono"; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { ventana.radio = modelData; ventana.guardar("radio", modelData) } }
                            }
                        }
                    }
                }

                Fila { width: parent.width; titulo: "Color de acento"; detalle: "cian v-os · #7dd3fc"
                    Rectangle { width: 20; height: 20; radius: 10; color: ventana.acento; border.width: 2; border.color: ventana.escarcha } }

                Item {
                    width: parent.width; height: 30
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "los cambios se aplican al instante."
                        color: ventana.apagado; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                    Pastilla { anchors.right: parent.right; texto: "restaurar valores"; onPulsado: ventana.restaurar() }
                }
            }
        }

        // Paginas 1-5: abren el modulo de KDE correspondiente
        Item {
            visible: ventana.pagina >= 1 && ventana.pagina <= 5
            anchors.fill: parent
            Column {
                x: 24; y: 22; width: parent.width - 48; spacing: 10
                Titulo { t: ventana.categorias[ventana.pagina].t
                    s: ["", "resolución, escala y monitores.", "conexiones de red y wi-fi.", "salida de audio, micrófono y bluetooth.",
                        "suspensión y rendimiento.", "cuentas y contraseñas.", "", ""][ventana.pagina] }
                Fila { width: parent.width; titulo: "Abrir ajustes"; detalle: "se abre el panel completo de esta sección."
                    Pastilla { primario: true; texto: "abrir"
                        onPulsado: ventana.sh("kcmshell6 " + ventana.modulosKde[ventana.pagina]) } }
            }
        }

        // Pagina 6: juegos
        Item {
            visible: ventana.pagina === 6
            anchors.fill: parent
            Column {
                x: 24; y: 22; width: parent.width - 48; spacing: 10
                Titulo { t: "juegos"; s: "para sacarle el máximo al equipo." }
                Fila { width: parent.width; titulo: "Modo juego"; detalle: "apaga el compositor (solo en X11) y sube el procesador a rendimiento máximo."
                    Interruptor { activo: ventana.modoJuego; onCambiado: (v) => { ventana.modoJuego = v
                        ventana.sh("/usr/bin/vos-juego " + (v ? "on" : "off") + " #juego" + Date.now()) } } }
                Fila { width: parent.width; titulo: "Centro de juegos"; detalle: "rendimiento, perfiles, biblioteca, overlay y diagnóstico."
                    Pastilla { texto: "abrir"; onPulsado: ventana.sh("/usr/bin/vos-juegos #cj" + Date.now()) } }
                Fila { width: parent.width; titulo: "Steam"; detalle: "se instala solo con internet. con proton para juegos de windows."
                    Pastilla { texto: "abrir"; onPulsado: ventana.sh("flatpak run com.valvesoftware.Steam #s" + Date.now()) } }
                Fila { width: parent.width; titulo: "Proton-GE"; detalle: "versiones de proton con más arreglos. se instalan desde protonup-qt."
                    Pastilla { texto: "abrir"; onPulsado: ventana.sh("flatpak run net.davidotek.pupgg #p" + Date.now()) } }
                Fila { width: parent.width; titulo: "Mejor rendimiento por juego"; detalle: "en steam › propiedades › opciones de lanzamiento: gamemoderun %command%" }
            }
        }

        // Pagina 7: acerca de
        Item {
            visible: ventana.pagina === 7
            anchors.fill: parent
            Column {
                x: 24; y: 22; width: parent.width - 48; spacing: 10
                Titulo { t: "sistema"; s: "información de tu equipo." }
                Repeater {
                    model: [["Sistema", ventana.dato("PRETTY_NAME")], ["Nucleo", ventana.dato("kernel")], ["Equipo", ventana.dato("equipo")]]
                    delegate: Fila {
                        required property var modelData
                        width: parent.width
                        titulo: modelData[0]; detalle: modelData[1]
                    }
                }
                Fila { width: parent.width; titulo: "Estado de salud"; detalle: "chequeos de integridad, validación y diagnóstico."
                    Pastilla { texto: "ver"; onPulsado: ventana.sh("konsole -e vos-diagnostico") } }
                Fila { width: parent.width; titulo: "Reportar un problema"; detalle: "arma un archivo con logs y estado para encontrar qué falló."
                    Pastilla { texto: "generar"; onPulsado: ventana.sh("konsole -e /usr/bin/vos-reportar #r" + Date.now()) } }
            }
        }
    }
}
