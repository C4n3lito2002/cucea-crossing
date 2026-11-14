#!/usr/bin/env python3
"""Convierte coordenadas GPS (lat, lon) de Google Maps/Street View a metros del plan del campus.

Uso:  python3 tools/gps_a_metros.py 20.7396107,-103.3818104 20.7403278,-103.381592 ...
      (copia "lat,lon" de la barra de direcciones: .../maps/place/CUCEA/@20.7396107,-103.3818104,...)
Imprime para cada punto: metros al norte/este verdaderos respecto al origen, distancia y rumbo, y las
coordenadas (x, z) del campus (x = este de la cuadrícula del campus, z = sur; el norte del campus es -z).
La cuadrícula del campus está GIRADA ≈15° respecto al norte verdadero (el andador de la entrada sube con rumbo ≈15°),
así que se rota con RUMBO_CUADRICULA. El origen (primer punto del video de la entrada) es el pórtico.
"""
import json, math, sys, os

AQUI = os.path.dirname(os.path.abspath(__file__))
LAYOUT = os.path.join(AQUI, "..", "data", "campus_layout.json")
try:
    d = json.load(open(LAYOUT))
    ORIGEN_LAT, ORIGEN_LON = d["gps_street_view"]["origen_lat_lon"]
    RUMBO_CUADRICULA = d["gps_street_view"]["rumbo_cuadricula_grados"]
    ORIGEN_X, ORIGEN_Z = d["puertas"][0]["x"], d["puertas"][0]["z"]
except Exception:
    ORIGEN_LAT, ORIGEN_LON, RUMBO_CUADRICULA, ORIGEN_X, ORIGEN_Z = 20.7396107, -103.3818104, 15.0, -11.1, 0.0

M_LAT = 110900.0                                         # m por grado de latitud (≈20.7° N)
M_LON = 111320.0 * math.cos(math.radians(ORIGEN_LAT))    # m por grado de longitud

def a_metros(lat, lon):
    norte = (lat - ORIGEN_LAT) * M_LAT
    este = (lon - ORIGEN_LON) * M_LON
    # rotar a la cuadrícula del campus (su "norte" apunta RUMBO_CUADRICULA° al este del norte verdadero)
    r = math.radians(RUMBO_CUADRICULA)
    adelante = norte * math.cos(r) + este * math.sin(r)    # a lo largo del campus (hacia su norte)
    lateral = -norte * math.sin(r) + este * math.cos(r)    # hacia su este
    return norte, este, ORIGEN_X + lateral, ORIGEN_Z - adelante

if __name__ == "__main__":
    for arg in sys.argv[1:]:
        lat, lon = [float(v) for v in arg.split(",")[:2]]
        n, e, x, z = a_metros(lat, lon)
        print(f"{arg}: norte {n:7.1f} m  este {e:6.1f} m  dist {math.hypot(n, e):6.1f} m  rumbo {math.degrees(math.atan2(e, n)):5.1f}°  ->  campus x={x:7.1f} z={z:7.1f}")
