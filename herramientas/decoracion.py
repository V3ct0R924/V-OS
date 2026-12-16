#!/usr/bin/env python3
"""Genera la decoracion de ventanas de V-OS (tema Aurorae) segun ideas/UI."""
from pathlib import Path

destino = Path(__file__).resolve().parent.parent / (
    "iso/config/includes.chroot_after_packages/usr/share/aurorae/themes/VOS"
)
destino.mkdir(parents=True, exist_ok=True)

S = 24        # sombra alrededor de la ventana
R = 12        # radio de las esquinas de arriba
T = 44        # alto de la barra de titulo
A = S + R     # ancho de las columnas laterales
FRAME = 120   # tramo que se estira

ESTADOS = {
    "decoration": dict(fondo="#0a1d26", op=0.95, borde="#e0f2fe", bop=0.15, sombra=0.45),
    "decoration-inactive": dict(fondo="#081820", op=0.93, borde="#e0f2fe", bop=0.08, sombra=0.26),
}

defs, grupos = [], []


LINEA = ("#e0f2fe", 0.10)


def rect(x, y, w, h, color, op=1.0):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{color}" fill-opacity="{op}"/>'


def grad(nombre, alfa, **forma):
    tipo = "radialGradient" if "r" in forma else "linearGradient"
    attrs = " ".join(f'{k}="{v}"' for k, v in forma.items())
    inicio = forma["r"] and (forma["r"] - S) / forma["r"] if "r" in forma else 0
    paradas = "".join(
        f'<stop offset="{inicio + (1 - inicio) * o:.4f}" stop-color="#000" stop-opacity="{alfa * m:.4f}"/>'
        for o, m in ((0, 1), (0.25, 0.55), (0.55, 0.2), (1, 0))
    )
    defs.append(f'<{tipo} id="{nombre}" gradientUnits="userSpaceOnUse" {attrs}>{paradas}</{tipo}>')
    return f"url(#{nombre})"


for fila, (estado, c) in enumerate(ESTADOS.items()):
    f, b, a, bop = c["fondo"], c["borde"], c["sombra"], c["bop"]
    op = c["op"]

    def pieza(nombre, col, y, w, h, dibujo):
        x = col
        oy = fila * 400 + y
        grupos.append(
            f'<g id="{estado}-{nombre}" transform="translate({x},{oy})">'
            f'{rect(0, 0, w, h, "#000", 0)}{dibujo}</g>'
        )

    i = f"g{fila}"
    # --- arriba: toda la barra de titulo, con su linea inferior ---
    alto = S + T
    sep = rect(0, alto - 1, FRAME, 1, *LINEA)
    pieza("top", 100, 0, FRAME, alto,
          rect(0, 0, FRAME, S, grad(f"{i}t", a, x1=0, y1=S, x2=0, y2=0))
          + rect(0, S, FRAME, T - 1, f, op) + rect(0, S, FRAME, 1, b, bop) + sep)

    # esquinas de arriba (redondeadas)
    def esquina_sup(izq):
        cx = A if izq else 0
        g = grad(f"{i}c{'i' if izq else 'd'}", a, cx=cx, cy=A, r=A)
        sombra = rect(0, 0, A, A, g)
        # debajo del arco, la sombra sigue recta por el costado
        lado = grad(f"{i}l{'i' if izq else 'd'}", a,
                    x1=S if izq else R, y1=0, x2=0 if izq else A, y2=0)
        sombra += rect(0 if izq else R, A, S, alto - A, lado)
        if izq:
            forma = f"M{S},{alto} L{S},{A} A{R},{R} 0 0 1 {A},{S} L{A},{alto} Z"
            linea = (f"M{S},{alto} L{S},{A} A{R},{R} 0 0 1 {A},{S} L{A},{S + 1} "
                     f"A{R - 1},{R - 1} 0 0 0 {S + 1},{A} L{S + 1},{alto} Z")
        else:
            forma = f"M0,{alto} L0,{S} A{R},{R} 0 0 1 {R},{A} L{R},{alto} Z"
            linea = (f"M0,{S} A{R},{R} 0 0 1 {R},{A} L{R},{alto} L{R - 1},{alto} "
                     f"L{R - 1},{A} A{R - 1},{R - 1} 0 0 0 0,{S + 1} Z")
        return (
            sombra
            + f'<path d="{forma}" fill="{f}" fill-opacity="{op}"/>'
            + rect(S if izq else 0, alto - 1, R, 1, *LINEA)
            # Relleno y no trazo: un trazo agranda la pieza y deja una costura.
            + f'<path d="{linea}" fill="{b}" fill-opacity="{bop}"/>'
        )

    pieza("topleft", 0, 0, A, alto, esquina_sup(True))
    pieza("topright", 240, 0, A, alto, esquina_sup(False))

    # --- costados y centro ---
    pieza("left", 0, 100, A, FRAME,
          rect(0, 0, S, FRAME, grad(f"{i}el", a, x1=S, y1=0, x2=0, y2=0))
          + rect(S, 0, R, FRAME, f, op) + rect(S, 0, 1, FRAME, b, bop))
    pieza("right", 240, 100, A, FRAME,
          rect(R, 0, S, FRAME, grad(f"{i}er", a, x1=R, y1=0, x2=A, y2=0))
          + rect(0, 0, R, FRAME, f, op) + rect(R - 1, 0, 1, FRAME, b, bop))
    pieza("center", 100, 100, FRAME, FRAME, rect(0, 0, FRAME, FRAME, f, op))

    # --- abajo ---
    bajo = S + 1
    pieza("bottom", 100, 250, FRAME, bajo,
          rect(0, 0, FRAME, 1, b, bop)
          + rect(0, 1, FRAME, S, grad(f"{i}b", a, x1=0, y1=1, x2=0, y2=bajo)))
    pieza("bottomleft", 0, 250, A, bajo,
          rect(0, 0, S, bajo, grad(f"{i}bi", a, cx=S, cy=1, r=S))
          + rect(S, 1, R, S, grad(f"{i}bi2", a, x1=0, y1=1, x2=0, y2=bajo))
          + rect(S, 0, R, 1, b, bop))
    pieza("bottomright", 240, 250, A, bajo,
          rect(R, 0, S, bajo, grad(f"{i}bd", a, cx=R, cy=1, r=S))
          + rect(0, 1, R, S, grad(f"{i}bd2", a, x1=0, y1=1, x2=0, y2=bajo))
          + rect(0, 0, R, 1, b, bop))

    maxi = "decoration-maximized" if fila == 0 else "decoration-maximized-inactive"
    grupos.append(
        f'<g id="{maxi}-center" transform="translate(320,{fila * 400})">'
        f'{rect(0, 0, FRAME, T, f)}{rect(0, T - 1, FRAME, 1, *LINEA)}</g>'
    )


def svg(ancho, alto, cuerpo, definiciones=""):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{ancho}" height="{alto}" '
        f'viewBox="0 0 {ancho} {alto}"><defs>{definiciones}</defs>{cuerpo}</svg>\n'
    )


grupos.append('<rect id="hint-stretch-borders" x="460" y="780" width="1" height="1" fill-opacity="0"/>')
(destino / "decoration.svg").write_text(svg(480, 800, "".join(grupos), "".join(defs)))


def trazo(d, color):
    return (f'<path d="{d}" fill="none" stroke="{color}" stroke-width="1.3" '
            'stroke-linecap="round" stroke-linejoin="round"/>')


GLIFOS = {
    "minimize": "M9,14 H19",
    "maximize": "M9.5,9.5 H18.5 V18.5 H9.5 Z",
    "restore": "M9.5,11.5 H16.5 V18.5 H9.5 Z M11.5,11.5 V9.5 H18.5 V16.5 H16.5",
    "close": "M9.5,9.5 L18.5,18.5 M18.5,9.5 L9.5,18.5",
}
for nombre, d in GLIFOS.items():
    cerrar = nombre == "close"
    estados = {
        "active": ("#a9c7d8", None),
        "hover": ("#ff897d" if cerrar else "#e0f2fe", ("#ff897d", 0.18) if cerrar else ("#e0f2fe", 0.10)),
        "pressed": ("#e0f2fe", ("#ff897d", 0.32) if cerrar else ("#7dd3fc", 0.20)),
        "inactive": ("#5b7a8a", None),
        "deactivated": ("#3a505c", None),
    }
    cuerpo = ""
    for n, (estado, (color, caja)) in enumerate(estados.items()):
        fondo = (f'<rect x="1" y="1" width="26" height="26" rx="6" fill="{caja[0]}" '
                 f'fill-opacity="{caja[1]}"/>') if caja else ""
        cuerpo += (f'<g id="{estado}-center" transform="translate({n * 32},0)">'
                   f'{rect(0, 0, 28, 28, "#000", 0)}{fondo}{trazo(d, color)}</g>')
    (destino / f"{nombre}.svg").write_text(svg(160, 28, cuerpo))

(destino / "VOSrc").write_text(f"""[General]
ActiveTextColor=224,242,254,255
InactiveTextColor=120,150,166,255
TitleAlignment=Left
TitleVerticalAlignment=Center
UseTextShadow=false
Animation=120

[Layout]
BorderLeft=1
BorderRight=1
BorderBottom=1
TitleEdgeTop=8
TitleEdgeBottom=8
TitleEdgeLeft=12
TitleEdgeRight=8
TitleEdgeTopMaximized=8
TitleEdgeBottomMaximized=8
TitleEdgeLeftMaximized=12
TitleEdgeRightMaximized=8
TitleBorderLeft=8
TitleBorderRight=8
TitleHeight=28
ButtonWidth=28
ButtonWidthMenu=18
ButtonHeight=28
ButtonSpacing=4
ButtonMarginTop=0
PaddingTop={S}
PaddingBottom={S}
PaddingLeft={S}
PaddingRight={S}
""")
(destino / "metadata.desktop").write_text("""[Desktop Entry]
Name=V-OS
X-KDE-PluginInfo-Author=V-OS
X-KDE-PluginInfo-Name=VOS
X-KDE-PluginInfo-Version=1.0
X-KDE-PluginInfo-License=GPL-2.0+
""")
