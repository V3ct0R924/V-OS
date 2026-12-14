# Deja cada peso fijo con nombre propio, para que Qt no confunda Regular con SemiBold.
import sys
from fontTools.ttLib import TTFont

ruta, familia, peso = sys.argv[1], sys.argv[2], int(sys.argv[3])
estilo = {400: "Regular", 500: "Medium", 600: "SemiBold"}[peso]
fuente = TTFont(ruta)
nombres = fuente["name"]
for numero in (1, 2, 4, 6, 16, 17, 21, 22):
    nombres.removeNames(nameID=numero)
compacto = familia.replace(" ", "") + "-" + estilo
for numero, valor in ((1, familia), (2, estilo), (4, f"{familia} {estilo}"), (6, compacto)):
    nombres.setName(valor, numero, 3, 1, 0x409)
fuente["OS/2"].usWeightClass = peso
fuente["OS/2"].fsSelection = (fuente["OS/2"].fsSelection & ~0x61) | (0x40 if peso == 400 else 0)
fuente["head"].macStyle &= ~1
fuente.save(ruta)
