#!/usr/bin/env python3
"""Auditoría del layout contra el mapa oficial (mapas cucea/mapa-cucea-optimizado.png, 1494x2000 px a 0.80 m/px, origen px (662,1648) = (0,0), arriba = -z).
Lee data/campus_layout.json, compara con lecturas INDEPENDIENTES de píxeles hechas a mano sobre el mapa (centros de los círculos numerados, centros de las
barras A-N, recintos de estacionamientos, canchas y palapas) y escribe docs/AUDITORIA_LAYOUT.md con las diferencias en metros.
Uso: python3 tools/auditar_layout.py"""
import json, os, math

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
lay = json.load(open(os.path.join(RAIZ, "data", "campus_layout.json")))
E = lay["escala_m_por_px"]
OX, OY = lay["origen_px_mapa_oficial"]

def m(px, py):
    return ((px - OX) * E, (py - OY) * E)

# lecturas manuales sobre el mapa oficial (px del mapa mostrado a 1494x2000)
PUNTOS = {"1": (762, 1250), "2": (715, 1329), "3": (836, 1308), "4": (855, 1198), "5": (700, 1390), "6": (678, 1466), "7": (948, 1125), "8": (475, 1585),
          "9": (672, 1250), "10": (917, 930), "11": (984, 1000), "12": (780, 1106), "13": (724, 1461), "14": (782, 988), "15": (700, 1133)}
BARRAS_Y = {"N": 1302, "M": 1333, "L": 1372, "K": 1405, "J": 1440, "I": 1475, "H": 1510, "G": 1375, "F": 1409, "E": 1444, "D": 1478, "C": 1513, "B": 1548, "A": 1583}
BARRAS_X = {"oeste": (540, 640), "este": (790, 888)}      # extremos de los íconos blancos de las barras en el mapa
PALAPAS = {"de_chefs": (668, 1495), "caffe_o_le": (670, 1425), "palapa_e": (757, 1426), "palapa_f": (757, 1494)}
ESTAC = {"Estacionamiento SO (frente a H)": (515, 1540, 640, 1625), "Estacionamiento central": (655, 1555, 765, 1625),
         "Estacionamiento NO (junto a canchas)": (535, 940, 605, 1150), "Estacionamiento NE (junto a G-F)": (905, 1245, 1040, 1495),
         "Estacionamiento SE": (935, 1500, 1050, 1610)}

filas = []
umbral = 6.0
def fila(nombre, mapa, juego, nota=""):
    d = math.hypot(mapa[0] - juego[0], mapa[1] - juego[1])
    filas.append((nombre, mapa, juego, d, nota))

for p in lay["puntos"]:
    if p["id"] == "14":
        continue   # el círculo 14 solo señala las 3 canchas de fútbol (se comparan abajo con sus centros)
    px = PUNTOS[p["id"]]
    if p["id"] == "15":
        px = (688, 1148)   # centro del conjunto de canchas de tenis y basquetbol
    fila("Punto %s · %s" % (p["id"], p["nombre"].split(" — ")[0][:34]), m(*px), (p["x"], p["z"]),
         "el círculo del mapa está junto al edificio, no encima" if p["id"] in ("14",) else "")
CANCHAS_PX = {"futbol_1": (620, 885), "futbol_2": (666, 1006), "futbol_3": (751, 984)}
for c in lay["canchas"]:
    if c["id"] in CANCHAS_PX:
        fila("Cancha %s" % c["id"], m(*CANCHAS_PX[c["id"]]), (c["x"], c["z"]), "en el mapa está girada ≈15°")
for mo in lay["modulos"]:
    y = BARRAS_Y[mo["id"]]
    cz = (y - OY) * E
    fila("Módulo %s (z del centro)" % mo["id"], (0, cz), (0, mo["z_center"]))
for pa in lay["palapas"]:
    fila("Palapa %s" % pa["id"], m(*PALAPAS[pa["id"]]), (pa["x"], pa["z"]))
for e in lay["estacionamientos"]:
    r = ESTAC.get(e["nombre"])
    if r:
        c_map = m((r[0] + r[2]) / 2, (r[1] + r[3]) / 2)
        c_jue = ((e["x_min"] + e["x_max"]) / 2, (e["z_min"] + e["z_max"]) / 2)
        fila("Centro de %s" % e["nombre"], c_map, c_jue)

malos = [f for f in filas if f[3] > umbral]
out = ["# Auditoría del layout contra el mapa oficial\n",
       "Generado por `tools/auditar_layout.py` (lecturas manuales de píxeles sobre `mapas cucea/mapa-cucea-optimizado.png`, escala 0.80 m/px, origen px (%d,%d), arriba = −z). Umbral de aviso: %.0f m (≈ %d px de lectura).\n" % (OX, OY, umbral, round(umbral / E)),
       "| Elemento | Mapa (x, z) m | Juego (x, z) m | Δ m | Nota |", "|---|---|---|---|---|"]
for n, a, b, d, nota in filas:
    marca = " ⚠" if d > umbral else ""
    out.append("| %s | (%.0f, %.0f) | (%.0f, %.0f) | %.1f%s | %s |" % (n, a[0], a[1], b[0], b[1], d, marca, nota))
prom = sum(f[3] for f in filas) / len(filas)
out.append("\n**%d elementos comparados · Δ promedio %.1f m · %d sobre el umbral.**\n" % (len(filas), prom, len(malos)))
# longitud de las barras: ícono del mapa vs medida con barra de escala en las capturas de Apple Maps
out.append("## Longitud de las barras de módulos\n")
for fila_n, (x0, x1) in BARRAS_X.items():
    lm = (x1 - x0) * E
    xs = [mo for mo in lay["modulos"] if mo["row"] == ("oeste" if fila_n == "oeste" else "este")]
    lj = xs[0]["x_max"] - xs[0]["x_min"]
    out.append("- Fila %s: ícono del mapa ≈ %.0f m; en el juego %.0f m (medidas con la barra de escala de las capturas de Apple Maps 3D: 105-117 m). "
               "Los íconos del mapa oficial son esquemáticos y más cortos; se conserva la medida directa." % (fila_n, lm, lj))
out.append("\n## Orientación\n")
out.append("- La brújula del mapa oficial tiene la «N» inclinada ≈ 15-20° a la izquierda de «arriba»; el GPS del video de Street View da `rumbo_cuadricula_grados = %.0f°` (la cuadrícula del campus está girada ese ángulo al este del norte real). "
           "Desde esta versión el sol, la luna, el arcoíris y la «N» de la brújula del minimapa usan ese rumbo (`RegistroCampus.dir_geo_a_juego`)." % lay["gps_street_view"]["rumbo_cuadricula_grados"])
out.append("\n## Módulos\n")
out.append("- El campus real tiene módulos **A a N** (14 barras: A-G al este, H-N al oeste); no existen módulos O-Z (el «Módulo O» del mapa es Rectoría/Sala de Gobierno, punto 1).")
out.append("\n## Correcciones de esta auditoría\n")
out.append("- Estacionamiento NO: terminaba en x = +14.5 m (se metía bajo la cancha de fútbol 2); el mapa lo limita a x ≈ −22 m. Corregido.")
out.append("- Estacionamiento SO y central se solapaban 28 m (SO llegaba a x = +22.5 m; en el mapa termina en x ≈ −18 m y el central empieza en x ≈ −6 m): corregidos. La frontera entre los estacionamientos NE y SE estaba en z = −166 m y el mapa la pone en z ≈ −121 m: corregida.")
out.append("- Sobre el umbral quedan los estacionamientos NE/NO y las canchas de fútbol giradas: se debe a que sus bordes en el mapa son irregulares/girados y a que las barras largas (110 m medidos) recortan el estacionamiento NE por el oeste; Δ ≤ 12 m.")
out.append("- Las canchas de fútbol 1 y 3 aparecen giradas ≈ ±15° en el mapa; el juego las deja alineadas con la cuadrícula (sin diferencia práctica para el jugador).")
open(os.path.join(RAIZ, "docs", "AUDITORIA_LAYOUT.md"), "w").write("\n".join(out) + "\n")
print("\n".join(out[:4 + len(filas)]))
print("OK: %d elementos, Δ promedio %.1f m, %d sobre el umbral" % (len(filas), prom, len(malos)))
