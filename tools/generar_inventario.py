#!/usr/bin/env python3
"""Arma docs/INVENTARIO_CAMPUS.md con datos de data/campus_layout.json, data/campus_registro.json y las cifras contadas en el campus vivo
(tools/captura_inventario.gd → JSON). Uso: INV=/ruta/inventario.json python3 tools/generar_inventario.py"""
import json, os, math, sys
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
lay = json.load(open(os.path.join(RAIZ, "data", "campus_layout.json")))
reg = json.load(open(os.path.join(RAIZ, "data", "campus_registro.json")))
inv = json.load(open(os.environ.get("INV", "/tmp/inventario.json")))
tip = lay["tipologia_modulo"]
def dias_txt(ev):
    d = ["lun", "mar", "mié", "jue", "vie", "sáb", "dom"]
    return ", ".join(d[i] for i in ev["dias"]) if "dias" in ev else "todos los días"
def h(x): return "%02d:%02d" % (int(x), int(round((x - int(x)) * 60)))
dias = ["lun", "mar", "mié", "jue", "vie", "sáb", "dom"]
def dias_txt(ev):
    return ", ".join(dias[i] for i in ev["dias"]) if "dias" in ev else "todos los días"
o = []
o.append("# Inventario del juego CUCEA Crossing (modo exploración libre)\n")
o.append("Generado con `tools/generar_inventario.py` a partir de `data/campus_layout.json`, `data/campus_registro.json` y las cifras contadas en el campus vivo "
         "(`tools/captura_inventario.gd`, martes 12:00, despejado, calidad Alta). Coordenadas en metros: x = este, z = sur (−z = «arriba» del mapa oficial); origen en el eje del andador de H-N junto al Periférico.\n")
o.append("**Cómo apagar o mover cualquier cosa:** `data/campus_registro.json › elementos` tiene un interruptor por evento/decoración (`autobus`, `feria`, `ensayo_musicos`, `cancha`, `cartas`, `encargos`, `tienda_lince`, `globos_charla`, `fotografos_npc`, `repartidores_scooter`, `letras_cucea`): pon `false` y el campus se arma sin él. "
         "Para moverlo, edita sus coordenadas `x`, `z`, `yaw` en su propia sección (todas leen de ahí a través de `RegistroCampus`).\n")
# 1
o.append("## 1. Edificios, módulos y zonas\n")
o.append("### Módulos de aulas A-N (3 pisos, alto de piso %.1f m)\n" % tip["alto_piso_m"])
o.append("Solo existen los módulos **A a N** (14 barras, como en el campus real): A-G al este, H-N al oeste. No hay módulos O-Z (el «Módulo O» del mapa es Rectoría, punto 1). Todos tienen **3 pisos** (planta baja + 2), arcada en la espina, balcones-pasillo abiertos y escalera de patio. **%d puertas de salón** en total.\n" % inv["puertas_salon"])
o.append("| Módulo | Fila | x (m) | z centro (m) | Largo × fondo (m) | Pisos | Alto (m) |\n|---|---|---|---|---|---|---|")
for m in lay["modulos"]:
    o.append("| %s | %s | %.0f a %.0f | %.0f | %.0f × %.0f | 3 | %.1f |" % (m["id"], m["row"], m["x_min"], m["x_max"], m["z_center"], m["x_max"] - m["x_min"], m["face_width_z_m"], m["height_m"]))
o.append("\n### Edificios y puntos del mapa oficial\n")
o.append("| # | Edificio / zona | x, z (m) | Huella (m) | Alto (m) | Forma / nota |\n|---|---|---|---|---|---|")
ex = lay["edificios_extra"]
for p in lay["puntos"]:
    e = ex.get(p["id"], {})
    tam = p.get("tam_m")
    ht = "%.0f × %.0f" % (tam[0], tam[1]) if tam else "—"
    o.append("| %s | %s | %.0f, %.0f | %s | %s | %s |" % (p["id"], p["nombre"], p["x"], p["z"], ht, e.get("h", "—"), e.get("forma", "caja" if e else "zona abierta / pista")))
o.append("\n### Palapas, canchas, estacionamientos y accesos\n")
o.append("**Palapas / cafeterías (%d):** " % len(lay["palapas"]) + "; ".join("%s (%.0f, %.0f) r=%.0f m" % (p["nombre"], p["x"], p["z"], p["r"]) for p in lay["palapas"]) + ".\n")
o.append("**Canchas (%d):** " % len(lay["canchas"]) + "; ".join("%s (%.0f, %.0f) %.0f×%.0f m" % (c["nombre"], c["x"], c["z"], c["w"], c["d"]) for c in lay["canchas"]) + ". La cancha de basquetbol «tenis_2» lleva la cancha interactiva de tiro (sección 2).\n")
o.append("**Estacionamientos (%d):** " % len(lay["estacionamientos"]) + "; ".join("%s (x %.0f a %.0f, z %.0f a %.0f)" % (e["nombre"], e["x_min"], e["x_max"], e["z_min"], e["z_max"]) for e in lay["estacionamientos"]) + ". Autos estacionados dibujados: %d (`MOSTRAR_AUTOS` apagado por rendimiento).\n" % inv["autos_estacionados"])
o.append("**Accesos:** " + "; ".join("%s (%s) en (%.0f, %.0f)" % (a["nombre"].split(" (")[0], a["tipo"], a["x"], a["z"]) for a in lay["puertas"]) + ".\n")
o.append("**Interiores accesibles:** CERI/Biblioteca (24 × 18 m, 1 nivel: lobby, sala de cómputo de 20 estaciones, centro de datos, Zona de Silencio con 5 libreros, ~1,190 libros y 4 cubículos), Edificio L / Aula Magna (30 × 14 m: lobby, aula magna inclinada con butacas, escenario) y cualquier salón de los módulos (10 × 8 m, 16 mesabancos, pizarrón, proyector).\n")
o.append("**Vegetación y calles:** %d árboles (MultiMesh), Periférico (z 3 a 22), Av. Parres Arías (este), calle La Grana (oeste), terreno de tierra al noroeste. Farolas: %d.\n" % (inv["arboles"], inv["farolas"]))
# 2
o.append("## 2. Mobiliario y props\n")
mob = reg["mobiliario"]
o.append("| Elemento | Cant. | Ubicación (x, z) | Notas |\n|---|---|---|---|")
t = reg["torniquetes"]
o.append("| Torniquetes + caseta | 3 pasos (2 con barrera + 1 accesible) y 1 caseta con guardia | (%.1f, %.1f) | Acceso con credencial, 5 m al norte del pórtico |" % (t["x"], t["z"]))
o.append("| Pórtico y andador techado | 1 | (%.1f, 0) → módulo H | Bóveda de ≈100 m |" % lay["puertas"][0]["x"])
cp = reg["ciclopuertos"]
o.append("| Ciclopuertos | %d con %d slots | %s | %d scooters eléctricos (+ %d repartidores NPC) |" % (inv["ciclopuertos"], inv["slots_ciclopuerto"], "; ".join("%s (%.0f, %.0f)" % (c["nombre"], c["x"], c["z"]) for c in cp), inv["scooters"], inv["repartidores_scooter"]))
l = mob["letras_cucea"]
o.append("| Letras CUCEA | 1 (letras 3D de %.0f m) + %d fotógrafos NPC | (%.1f, %.1f) | `[E] Tomarse foto en letras` |" % (l["ancho"], len(mob["fotografos"]), l["x"], l["z"]))
k = reg["kiosco"]
o.append("| Kiosco de café | 1 mostrador + 2 máquinas expendedoras + mesas | (%.0f, %.0f) | Café +25 %% velocidad 60 s (120 s con Termo) |" % (k["x"], k["z"]))
o.append("| Palapas | %d | ver arriba | Bancas y mesas con laptops; %d estudiantes sentados |" % (len(lay["palapas"]), inv["estudiantes_sentados_palapas"]))
o.append("| Pérgolas del Ciberjardín | %d | Ciber Jardín (%.0f, %.0f) | %d estudiantes sentados de día, %d refugiados con lluvia, %d asientos libres |" % (inv["pergolas_ciberjardin"], lay["puntos"][4]["x"], lay["puntos"][4]["z"], inv["estudiantes_sentados_ciberjardin"], inv["refugiados_lluvia_ciberjardin"], inv["asientos_libres_ciberjardin"]))
o.append("| Canchas | %d en el layout + 1 cancha interactiva | tenis_2 (%.1f, %.1f) | 2 tableros, voleibol, 4 postes de luz |" % (len(lay["canchas"]), reg["cancha_deportiva"]["x"], reg["cancha_deportiva"]["z"]))
o.append("| Bebederos | %d | %s | `[E] Hidratarse` +10 %% velocidad 90 s |" % (len(mob["bebederos"]), "; ".join("(%.0f, %.0f)" % (b["x"], b["z"]) for b in mob["bebederos"])))
o.append("| Estaciones de reciclaje | %d | %s | Orgánico / Inorgánico / PET; reciclar vaso +10 Puntos Lince |" % (len(mob["reciclaje"]), "; ".join("(%.0f, %.0f)" % (b["x"], b["z"]) for b in mob["reciclaje"])))
o.append("| Gacetas informativas | %d | %s | `[E] Leer Gaceta` |" % (len(mob["gacetas"]), "; ".join("(%.0f, %.0f)" % (b["x"], b["z"]) for b in mob["gacetas"])))
pt = reg["parada_transporte"]
o.append("| Parada de transporte | 1 parabús + 1 autobús (%s) | (%.1f, %.1f), carril z %.1f | Cada %.0f s, %s-%s |" % (pt["ruta"], pt["x"], pt["z"], pt["carril_z"], pt["periodo_s"], h(pt["hora_ini"]), h(pt["hora_fin"])))
tl = reg["tienda_lince"]
o.append("| Tienda Lince | 1 stand | (%.0f, %.0f) | 8 artículos |" % (tl["x"], tl["z"]))
pc = reg["palapa_cartas"]
o.append("| Mesa de Cartas Lince | 1 mesa, 2 compañeros sentados | (%.0f, %.0f) junto a %s | %s-%s |" % (pc["x"], pc["z"], pc["palapa"], h(pc["hora_ini"]), h(pc["hora_fin"])))
o.append("| Mesa del Proyecto Integrador | 1 en el CERI y 1 en el Aula Magna (interior) | CERI (-9.6, 5.5) · Aula Magna (-12.6, 3.2) locales | Solo viernes con 3+ asistencias |")
o.append("\nZonas interactivas en el campus (conteo de `InteractionZone` por mensaje `[E]`):\n")
o.append("| Mensaje | Cant. |\n|---|---|")
for kz, v in sorted(inv["zonas_por_prompt"].items(), key=lambda kv: -kv[1]):
    o.append("| %s | %d |" % (kz, v))
# 3
o.append("\n## 3. NPCs, eventos y vehículos\n")
o.append("| Quién / qué | Cantidad | Dónde | Cuándo |\n|---|---|---|---|")
o.append("| Estudiantes caminando | %d grupos (%d personas) a las 12:00; máximo %d grupos | Andadores, arcadas, balcones y escaleras (grafo del campus) | 06:30-22:30; picos 08:00 y 13:00; ×0.55 con lluvia, ×1.3 tras la campana |" % (inv["grupos_caminando"], inv["estudiantes_caminando"], inv["grupos_caminando"]))
o.append("| Estudiantes sentados en palapas | %d | Bancas y mesas de las 4 palapas | De día, sin lluvia |" % inv["estudiantes_sentados_palapas"])
o.append("| Estudiantes en el Ciberjardín | %d sentados + %d refugiados | Pérgolas | 07:00-21:00 (refugiados solo con lluvia) |" % (inv["estudiantes_sentados_ciberjardin"], inv["refugiados_lluvia_ciberjardin"]))
o.append("| Repartidores en scooter | %d | Aristas del grafo (sin escaleras ni entrada) | De día sin lluvia |" % inv["repartidores_scooter"])
o.append("| Guardia de la caseta | 1 | Caseta (%.1f+4.2, %.1f) | Siempre |" % (t["x"], t["z"]))
o.append("| Autobús + pasajeros | 1 autobús; %d bajan y %d suben por parada; %d esperan | Parada afuera de los torniquetes (carril del Periférico) | Cada %.0f s, %s-%s |" % (pt["bajan"], pt["suben"], pt["suben"], pt["periodo_s"], h(pt["hora_ini"]), h(pt["hora_fin"])))
ens = reg["ensayo"]
o.append("| Músicos del ensayo | %d (2 violines, 2 violas, violonchelo, contrabajo) + 1 silla/atril del solista | Escenario del Aula Magna (Edificio L), interior | %s-%s, %s; no si hay conferencia |" % (len(ens["musicos"]), h(ens["hora_ini"]), h(ens["hora_fin"]), dias_txt(ens)))
fe = reg["feria"]
o.append("| Stands de la Feria | %d (%d por lado) + %d visitantes máx. | Cruce central del andador, x %.0f a %.0f | %s, %s-%s |" % (inv["stands_feria"], fe["stands_por_lado"], inv["stands_feria"] * 2, fe["x_ini"], fe["x_fin"], dias_txt(fe), h(fe["hora_ini"]), h(fe["hora_fin"])))
en = reg["encargos"]
o.append("| Compañeros de encargos | %d (%s) + %d nodos de sincronización | %s | Siempre; un encargo a la vez, una vez por día cada uno |" % (inv["companeros_encargos"], ", ".join(c["nombre"] for c in en["companeros"]), inv["nodos_sync"], "; ".join("%s (%.0f, %.0f)" % (c["id"], c["x"], c["z"]) for c in en["companeros"])))
o.append("| Fotógrafos NPC | %d | Frente a las Letras CUCEA | Siempre (flash cada ~12 s) |" % inv["fotografos_npc"])
o.append("| Profesor y alumnos de salón | 1 profesor + hasta 16 alumnos | Interior de salones con clase | Según el horario del día |")
o.append("| Compañeros de la mesa de cartas | 2 | Mesa junto a la palapa E | %s-%s |" % (h(pc["hora_ini"]), h(pc["hora_fin"])))
o.append("| NPC totales en escena | %d registrados, %d visibles ahora | — | — |" % (inv["npc_total_en_grupo_npc_vida"], inv["npc_visibles_ahora"]))
o.append("\n**Clima y cielo:** despejado / nublado / lluvia / tormenta (automático por día y hora; octubre llueve más por la tarde), niebla matutina 06:30-08:30, arcoíris tras la lluvia (15 min de juego), sol y luna según el rumbo real de la cuadrícula (%.0f°), estrellas 19:30-06:00.\n" % lay["gps_street_view"]["rumbo_cuadricula_grados"])
# 4
o.append("## 4. Mecánicas, minijuegos e interfaz\n")
o.append("### Teclas\n")
o.append("| Tecla | Acción |\n|---|---|")
for a, b in [("W A S D / ratón", "Mover / mirar"), ("Shift", "Correr"), ("Espacio", "Saltar"), ("E", "Interactuar ([E] en pantalla)"), ("V", "Cámara 1.ª / 3.ª persona (transición suave)"),
             ("Esc", "Pausa / opciones (clima, avanzar reloj)"), ("O", "Celular Lince: Horario, Académico, Mapa, Galería, Música, Estilo, Insignias"), ("M / N", "Minimapa: tamaño / rotar o norte fijo"),
             ("B o Tab", "Guía del campus (buscar destino y trazar ruta con migas)"), ("J", "Horario y Kardex (botón de Resumen semanal el viernes)"), ("K", "Trazar ruta a la próxima clase"),
             ("R", "Reto rápido de la materia / tarea del CERI"), ("T", "Estudiar o esperar hasta la siguiente clase"), ("1 / 2 / 3", "Responder retos; elegir decisiones del Proyecto Integrador"),
             ("P", "Modo Foto / Inspector (WASD vuela, Q/E bajan y suben, rueda = FOV, clic derecho mira, Espacio/Enter foto, H oculta interfaz)"),
             ("R (en el Inspector)", "Onion Skin: siguiente mapa/foto de `mapas cucea/` y `referencias_cucea/` (Shift+R anterior; `[` `]` opacidad 10-90 %)"),
             ("1-4 o A S D F (violín)", "Notas La, Do, Re, Mi"), ("A/D, W/S, Espacio (cancha)", "Girar, ángulo, fuerza del tiro"), ("Ratón (cartas)", "Marcar cartas, cambiar, plantarse")]:
    o.append("| %s | %s |" % (a, b))
o.append("\n### Sistemas jugables\n")
for s in ["**Horario y Kardex:** 9 materias en el horario de lunes a viernes (incluye clase nocturna 19:00 y conferencia del viernes en el Aula Magna); asistencia puntual, racha, retos, tareas del CERI, calificación por materia, promedio y Puntos Lince.",
          "**Salones, CERI y Aula Magna** como interiores con entorno de luz propio; Zona de Silencio con bono de estudio ×1.5.",
          "**Scooters eléctricos** (ciclopuertos, devolución, Pase Scooter Pro), **café** (kiosco, Termo Lince), **hidratación** (bebederos), **reciclaje**.",
          "**Tienda Lince y estilo del avatar:** lentes, sudadera CUCEA, chamarra, mochilas, Termo, Pase Scooter.",
          "**Encargos:** foto para la Gaceta, apuntes a un salón (K-101 / H-201 / B-301 según el día, 75-95 s, con scooter y escaleras), nodos del CERI.",
          "**Ensayo de cuerdas y violín** (2 piezas, 4 notas por tecla), **feria** (10 proyectos), **cancha** (tiro a la canasta), **Cartas Lince** (manos de 3 o 5 cartas: Tercia > Corrida > Color > Par > Carta alta, descarte de hasta 2), **Proyecto Integrador** (3 decisiones encadenadas).",
          "**Insignias Lince (7):** Primer Violín, Lince Sustentable, Reportero Oficial, Entrega Multimodal, Proyecto Sobresaliente, Cazador de Arcoíris, Excelencia CUCEA (+20 Puntos Lince cada una).",
          "**Resumen de la Semana** del viernes con la mejor foto; **portada 3D** con Continuar / Reiniciar Semestre / Opciones.",
          "**Modo Foto** con metadatos (zona, día, hora, clima, arcoíris), Galería en el celular, **Onion Skin** de mapas y fotos reales.",
          "**Guardado:** 3 ranuras + autoguardado; posición inválida → reaparece en la entrada.",
          "**Opciones:** calidad Baja/Media/Alta, FSR 2.2 (Nunca por defecto), volumen, sensibilidad, minimapa."]:
    o.append("- " + s)
o.append("\n### Interfaz\n")
o.append("Reloj y día, avisos, tarjeta de ubicación, recordatorio de la próxima clase, minimapa rotatorio con brújula (norte real), celular Lince, guía con flecha y migas luminosas, panel del Kardex (con insignias), HUD de encargos, indicador de hidratación/café, globos de charla sobre estudiantes, notificación dorada de insignias.\n")
open(os.path.join(RAIZ, "docs", "INVENTARIO_CAMPUS.md"), "w").write("\n".join(o) + "\n")
print("OK docs/INVENTARIO_CAMPUS.md (%d líneas)" % len(o))
