// Cambio de escritorio en 3D (falso): el escritorio que sale se achica de lado, se aleja y se desvanece hacia
// un lado, y el nuevo entra desde el lado contrario. Respeta "Reducir movimiento" (duracion 0).
"use strict";

var vos3d = {
    ESCALA: 0.88,      // alto de la ventana lejana
    ANCHO: 0.62,       // ancho de la ventana lejana (da la impresion de giro de ~36 grados)
    DESPLAZ: 0.24,     // fraccion del ancho de la pantalla
    OPACIDAD: 0.12,
    cargar: function () {
        var factor = effect.readConfig("Duracion", 340) / 340;
        vos3d.salida = animationTime(Math.round(190 * factor));
        vos3d.entrada = animationTime(Math.round(340 * factor));
    },
    anima: function (w, sale, dir) {
        // sentido: dir=1 es "hacia el escritorio siguiente" (el que sale se va a la izquierda).
        var signo = sale ? -dir : dir;
        var ancho = effects.virtualScreenSize.width * vos3d.DESPLAZ;
        return animate({
            window: w,
            duration: sale ? vos3d.salida : vos3d.entrada,
            curve: sale ? QEasingCurve.InCubic : QEasingCurve.OutQuint,
            fullScreen: true,
            keepAlive: false,
            animations: [
                { type: Effect.Opacity, from: sale ? 1.0 : vos3d.OPACIDAD, to: sale ? vos3d.OPACIDAD : 1.0 },
                // El giro se imita achicando mas el ancho que el alto (el giro real de KWin recorta la ventana).
                { type: Effect.Scale,
                  from: sale ? { value1: 1.0, value2: 1.0 } : { value1: vos3d.ANCHO, value2: vos3d.ESCALA },
                  to: sale ? { value1: vos3d.ANCHO, value2: vos3d.ESCALA } : { value1: 1.0, value2: 1.0 } },
                { type: Effect.Translation,
                  from: { value1: sale ? 0 : signo * ancho, value2: 0 },
                  to: { value1: sale ? signo * ancho : 0, value2: 0 } }
            ]
        });
    },
    cambio: function (viejo, nuevo, moviendo) {
        if (effects.hasActiveFullScreenEffect && !effect.isActiveFullScreenEffect) return;
        var dir = nuevo.x11DesktopNumber > viejo.x11DesktopNumber ? 1 : -1;
        var orden = effects.stackingOrder;
        for (var i = 0; i < orden.length; ++i) {
            var w = orden[i];
            if (w == moviendo) continue;
            var enViejo = w.isOnDesktop(viejo), enNuevo = w.isOnDesktop(nuevo);
            if (enViejo == enNuevo) continue;
            vos3d.anima(w, enViejo, dir);
        }
    },
    init: function () {
        effect.configChanged.connect(vos3d.cargar);
        effects.desktopChanged.connect(vos3d.cambio);
        vos3d.cargar();
    }
};
vos3d.init();
