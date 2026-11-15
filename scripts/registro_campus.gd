class_name RegistroCampus
extends RefCounted

## Registro semántico del campus: ÚNICA fuente de las posiciones de los puntos importantes (entrada, torniquetes, kiosco, ciclopuertos,
## Ciberjardín, CERI, Edificio L / Aula Magna, módulos y torres, jardín abierto, puntos de prueba por superficie). Lo leen los sistemas de
## juego (acceso, scooters, kiosco, guía, horario, estudiantes) y la suite E2E, así que al reubicar o remodelar edificios con las fotos
## reales solo hay que editar `data/campus_layout.json` y `data/campus_registro.json`; nada tiene coordenadas (x, y, z) sueltas.
## Todas las posiciones devueltas están a nivel del piso (y = 0) salvo que se indique.

const RUTA := "res://data/campus_registro.json"
static var _d: Dictionary = {}

static func datos() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open(RUTA, FileAccess.READ)
		_d = JSON.parse_string(f.get_as_text())
	return _d

static func _v(o: Dictionary) -> Vector3:
	return Vector3(float(o["x"]), 0.0, float(o["z"]))

# ---------------------------------------------------------------- acceso, kiosco, ciclopuertos

static func entrada() -> Vector3:
	var p := CampusReal.entrada_pos()
	return Vector3(p.x, 0.0, p.z)

## Donde aparece el jugador al empezar (a 4 m al norte del pórtico, a la altura de la cápsula).
static func spawn_inicial() -> Vector3:
	return entrada() + Vector3(0, 0.9, -4.0)

static func torniquetes() -> Vector3:
	return _v(datos()["torniquetes"])

static func kiosco() -> Vector3:
	return _v(datos()["kiosco"])

static func ciclopuertos() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for c in datos()["ciclopuertos"]:
		res.append({"id": String(c["id"]), "nombre": String(c["nombre"]), "centro": _v(c)})
	return res

static func ciclopuerto(id: String) -> Dictionary:
	for c in ciclopuertos():
		if c["id"] == id:
			return c
	return {}

# ---------------------------------------------------------------- edificios y zonas del layout

static func ciberjardin() -> Vector3:
	var p := CampusReal.punto("5")
	return Vector3(float(p["x"]), 0.0, float(p["z"]))

static func ceri_puerta() -> Vector3:
	return CampusReal.puerta_ceri()

## Punto en el exterior, a 3 m frente a la puerta del CERI.
static func ceri_exterior() -> Vector3:
	return CampusReal.puerta_ceri() + Vector3(-3.0, 0.0, 0.0)

## Punto frente a la puerta del Edificio L (donde está su zona de entrada), a nivel del piso.
static func edificio_l_acceso() -> Vector3:
	var p := CampusReal.salida_modulo("L")
	return Vector3(p.x, 0.0, p.z)

static func jardin_central() -> Vector3:
	return _v(datos()["jardin_central"])

## Punto de prueba para cada superficie: "adoquin", "pasto", "concreto", "tierra" o "agua".
static func punto_superficie(tipo: String) -> Vector3:
	return _v(datos()["puntos_superficie"][tipo])

# ---------------------------------------------------------------- módulos, torres, galerías

static func modulo(letra: String) -> Dictionary:
	return CampusReal.modulo(letra)

## Línea de columnas de la fachada del módulo (x) y hacia dónde queda el andador (+1 oeste → este, −1 este → oeste).
static func cara_modulo(letra: String) -> float:
	var m := CampusReal.modulo(letra)
	return float(m["x_max"]) if m["row"] == "oeste" else float(m["x_min"])

static func direccion_modulo(letra: String) -> float:
	return 1.0 if CampusReal.modulo(letra)["row"] == "oeste" else -1.0

## Datos de la torre de escalera al sur del módulo: {cara, dir, zt}.
static func torre(letra: String) -> Dictionary:
	var m := CampusReal.modulo(letra)
	return {"cara": cara_modulo(letra), "dir": direccion_modulo(letra), "zt": float(m["z_center"]) + float(m["face_width_z_m"]) / 2.0 + 1.6}

## Punto dentro de la arcada de planta baja frente a la mitad del módulo (zona peatonal).
static func arcada(letra: String) -> Vector3:
	var m := CampusReal.modulo(letra)
	return Vector3(cara_modulo(letra) - 1.5 * direccion_modulo(letra), 0.0, float(m["z_center"]) + 5.0)

## Punto en el piso `y_piso` del balcón de la espina (peatonal) frente al módulo.
static func balcon(letra: String, y_piso: float) -> Vector3:
	var m := CampusReal.modulo(letra)
	return Vector3(cara_modulo(letra) - 1.5 * direccion_modulo(letra), y_piso, float(m["z_center"]) + 5.0)

## Punto de la galería de la barra del módulo en coordenadas locales: u metros desde la espina, v metros hacia el patio desde el
## eje de la barra (lado −1 norte / +1 sur), a la altura y.
static func galeria(letra: String, lado: float, u: float, v: float, y: float) -> Vector3:
	var m := CampusReal.modulo(letra)
	var dir := direccion_modulo(letra)
	return Vector3(cara_modulo(letra) - dir * 10.0 - dir * u, y, float(m["z_center"]) + lado * v)

## Punto sobre el andador de la entrada, a `z` m (negativa hacia el norte), libre de obstáculos.
static func andador_entrada(z: float) -> Vector3:
	return Vector3(entrada().x, 0.95, z)

# ---------------------------------------------------------------- mapa (minimapa y mapa completo) y mobiliario

static var _mapa: Dictionary = {}

static func _rect_pts(x0: float, z0: float, x1: float, z1: float) -> Rect2:
	return Rect2(Vector2(minf(x0, x1), minf(z0, z1)), Vector2(absf(x1 - x0), absf(z1 - z0)))

## Geometría del campus para dibujar el minimapa y el mapa completo, leída de los datos (layout + registro), nunca de texturas:
## {limites: Rect2, modulos, edificios, andadores, palapas, canchas, estacionamientos, ciclopuertos, torniquetes, kiosco, entrada}.
## Coordenadas (x, z) en metros del juego; los Rect2 usan (x, z) como (x, y).
static func mapa() -> Dictionary:
	if not _mapa.is_empty():
		return _mapa
	var lay := CampusReal.layout()
	var b: Dictionary = lay["limites_campus_m"]
	var m := {"limites": _rect_pts(b["x_min"], b["z_min"], b["x_max"], b["z_max"])}
	var modulos: Array[Dictionary] = []
	for mo in lay["modulos"]:
		var hw := float(mo["face_width_z_m"]) / 2.0
		modulos.append({"id": String(mo["id"]), "rect": _rect_pts(mo["x_min"], float(mo["z_center"]) - hw, mo["x_max"], float(mo["z_center"]) + hw)})
	m["modulos"] = modulos
	var edificios: Array[Dictionary] = []
	for p in lay["puntos"]:
		var tam: Array = p["tam_m"]
		var c := Vector2(float(p["x"]), float(p["z"]))
		edificios.append({"id": String(p["id"]), "nombre": String(p["nombre"]), "tipo": String(p["tipo"]), "centro": c, "rect": Rect2(c - Vector2(float(tam[0]), float(tam[1])) / 2.0, Vector2(float(tam[0]), float(tam[1])))})
	m["edificios"] = edificios
	var andadores: Array[Dictionary] = []
	for a in lay["andadores"]:
		andadores.append({"id": String(a["id"]), "rect": _rect_pts(a["x0"], a["z0"], a["x1"], a["z1"]), "techado": bool(a.get("techado", false))})
	m["andadores"] = andadores
	var palapas: Array[Dictionary] = []
	for pl in lay["palapas"]:
		palapas.append({"id": String(pl["id"]), "nombre": String(pl["nombre"]), "centro": Vector2(float(pl["x"]), float(pl["z"])), "r": float(pl["r"])})
	m["palapas"] = palapas
	var canchas: Array[Dictionary] = []
	for c in lay["canchas"]:
		var col: Array = c["color"]
		canchas.append({"id": String(c["id"]), "rect": Rect2(Vector2(float(c["x"]) - float(c["w"]) / 2.0, float(c["z"]) - float(c["d"]) / 2.0), Vector2(float(c["w"]), float(c["d"]))), "color": Color(col[0], col[1], col[2])})
	m["canchas"] = canchas
	var est: Array[Rect2] = []
	for e in lay["estacionamientos"]:
		est.append(_rect_pts(e["x_min"], e["z_min"], e["x_max"], e["z_max"]))
	m["estacionamientos"] = est
	m["ciclopuertos"] = ciclopuertos()
	var t := torniquetes()
	var k := kiosco()
	var en := entrada()
	var tl: Dictionary = tienda_lince()
	m["tienda"] = Vector2(float(tl["x"]), float(tl["z"]))
	var pt: Dictionary = parada_transporte()
	m["parada"] = Vector2(float(pt["x"]), float(pt["z"]))
	var cd: Dictionary = cancha_deportiva()
	m["cancha_tiro"] = Vector2(float(cd["x"]), float(cd["z"]))
	var pcarta: Dictionary = palapa_cartas()
	m["cartas"] = Vector2(float(pcarta["x"]), float(pcarta["z"]))
	m["torniquetes"] = Vector2(t.x, t.z)
	m["kiosco"] = Vector2(k.x, k.z)
	m["entrada"] = Vector2(en.x, en.z)
	_mapa = m
	return m

## Qué hay bajo un punto (x, z) del mapa para elegirlo como destino con un clic: ciclopuerto, kiosco, módulo, edificio, palapa o andador.
## Devuelve {} si no hay nada, o un destino listo para la guía: {texto, detalle, pos (Vector3), clave, tipo}.
static func destino_en(p: Vector2, margen := 0.0) -> Dictionary:
	var m := mapa()
	for c in m["ciclopuertos"]:
		var cc: Vector3 = c["centro"]
		if Vector2(cc.x, cc.z).distance_to(p) < 6.0 + margen:
			return {"texto": String(c["nombre"]), "detalle": "Ciclopuerto de scooters", "pos": Vector3(cc.x, 0, cc.z + 3.0), "clave": "CICLOPUERTO" + String(c["id"]).to_upper(), "tipo": "lugar"}
	if activo("autobus") and (m["parada"] as Vector2).distance_to(p) < 5.0 + margen:
		var pp: Vector2 = m["parada"]
		return {"texto": "Parada de transporte", "detalle": "Autobús de la Ruta 380", "pos": Vector3(pp.x, 0, pp.y), "clave": "PARADATRANSPORTE", "tipo": "lugar"}
	if activo("cancha") and (m["cancha_tiro"] as Vector2).distance_to(p) < 8.0 + margen:
		var cc2: Vector2 = m["cancha_tiro"]
		return {"texto": "Cancha de tiro a la canasta", "detalle": "Basquetbol / voleibol", "pos": Vector3(cc2.x, 0, cc2.y), "clave": "CANCHATIRO", "tipo": "lugar"}
	if (m["tienda"] as Vector2).distance_to(p) < 4.5 + margen:
		var tp: Vector2 = m["tienda"]
		return {"texto": "Tienda Lince", "detalle": "Canje de Puntos Lince", "pos": Vector3(tp.x - 3.0, 0, tp.y), "clave": "TIENDALINCE", "tipo": "lugar"}
	if (m["kiosco"] as Vector2).distance_to(p) < 6.0 + margen:
		var k: Vector2 = m["kiosco"]
		return {"texto": "Kiosco", "detalle": "Lugar del campus", "pos": Vector3(k.x, 0, k.y), "clave": "KIOSCO", "tipo": "lugar"}
	for mo in m["modulos"]:
		if (mo["rect"] as Rect2).grow(margen).has_point(p):
			var a := arcada(String(mo["id"]))
			return {"texto": "Módulo %s" % mo["id"], "detalle": "Módulo de aulas · arcada de planta baja", "pos": Vector3(a.x, 0, a.z), "clave": "MODULO" + String(mo["id"]), "tipo": "lugar"}
	for e in m["edificios"]:
		if (e["rect"] as Rect2).grow(margen).has_point(p) and e["tipo"] != "cancha":
			var c: Vector2 = e["centro"]
			return {"texto": String(e["nombre"]), "detalle": "Lugar del campus", "pos": Vector3(c.x, 0, c.y), "clave": String(e["nombre"]).to_upper().replace(" ", ""), "tipo": "lugar"}
	for pl in m["palapas"]:
		if (pl["centro"] as Vector2).distance_to(p) < float(pl["r"]) + margen:
			var cp: Vector2 = pl["centro"]
			return {"texto": String(pl["nombre"]), "detalle": "Lugar del campus", "pos": Vector3(cp.x + float(pl["r"]) + 2.0, 0, cp.y), "clave": String(pl["nombre"]).to_upper().replace(" ", ""), "tipo": "lugar"}
	for e2 in m["edificios"]:   # canchas (puntos de tipo cancha)
		if (e2["rect"] as Rect2).grow(margen).has_point(p):
			var c2: Vector2 = e2["centro"]
			return {"texto": String(e2["nombre"]), "detalle": "Lugar del campus", "pos": Vector3(c2.x, 0, c2.y), "clave": String(e2["nombre"]).to_upper().replace(" ", ""), "tipo": "lugar"}
	for a2 in m["andadores"]:
		if (a2["rect"] as Rect2).grow(margen).has_point(p):
			return {"texto": "Andador", "detalle": "Andador del campus", "pos": Vector3(p.x, 0, p.y), "clave": "ANDADOR", "tipo": "lugar"}
	return {}

## Entradas de mobiliario del registro: "letras_cucea" (dict) o listas "reciclaje", "gacetas", "bebederos", "fotografos".
static func mobiliario(clave: String) -> Variant:
	return datos()["mobiliario"][clave]

## Nombre de la zona del campus más cercana a un punto del mundo (para el pie de foto): dentro de un módulo, edificio o palapa da su
## nombre; en otro lugar, "Cerca de X" con el sitio más próximo (módulos, edificios, palapas, ciclopuertos, kiosco, letras).
static func zona_cercana(pos: Vector3) -> String:
	var p := Vector2(pos.x, pos.z)
	var fer := feria()
	if evento_activo(fer, TimeManager.day_of_week, TimeManager.hour) and Rect2(Vector2(float(fer["x_ini"]) - 6.0, float(fer["z_norte"]) - 6.0), Vector2(float(fer["x_fin"]) - float(fer["x_ini"]) + 12.0, float(fer["z_sur"]) - float(fer["z_norte"]) + 12.0)).has_point(p):
		return "la Feria Estudiantil"
	if activo("cartas") and (mapa()["cartas"] as Vector2).distance_to(p) < 4.0:
		return "la mesa de Cartas Lince"
	var d := destino_en(p)
	if not d.is_empty() and d["texto"] != "Andador":
		return String(d["texto"]).split(" / ")[0]
	var m := mapa()
	var mejor := ""
	var dmin := 1.0e9
	var candidatos: Array = []
	for mo in m["modulos"]:
		candidatos.append(["Módulo %s" % mo["id"], (mo["rect"] as Rect2).get_center()])
	for e in m["edificios"]:
		candidatos.append([String(e["nombre"]).split(" / ")[0], e["centro"]])
	for pl in m["palapas"]:
		candidatos.append([String(pl["nombre"]), pl["centro"]])
	for c in m["ciclopuertos"]:
		candidatos.append([String(c["nombre"]), Vector2((c["centro"] as Vector3).x, (c["centro"] as Vector3).z)])
	candidatos.append(["Kiosco", m["kiosco"]])
	candidatos.append(["las Letras CUCEA", Vector2(float(datos()["mobiliario"]["letras_cucea"]["x"]), float(datos()["mobiliario"]["letras_cucea"]["z"]))])
	candidatos.append(["la Entrada principal", m["entrada"]])
	for c in candidatos:
		var dd := p.distance_to(c[1])
		if dd < dmin:
			dmin = dd
			mejor = String(c[0])
	return ("Cerca de %s" % mejor) if dmin < 90.0 else "CUCEA"

## Feria universitaria y ensayo de cuerdas (horarios y posiciones en campus_registro.json).
static func feria() -> Dictionary:
	return datos()["feria"]

static func ensayo() -> Dictionary:
	return datos()["ensayo"]

## ¿El evento (feria o ensayo) está activo a esa hora y día? (`dias` ausente = todos los días; lunes = 0)
static func evento_activo(ev: Dictionary, dia: int, hora: float) -> bool:
	if ev.has("dias"):
		var ok := false
		for d in ev["dias"]:
			if int(d) == dia:
				ok = true
		if not ok:
			return false
	return hora >= float(ev["hora_ini"]) and hora < float(ev["hora_fin"])

static func tienda_lince() -> Dictionary:
	return datos()["tienda_lince"]

static func encargos() -> Dictionary:
	return datos()["encargos"]

## Rumbo de la cuadrícula del campus respecto al norte verdadero (grados al este): del GPS del video de Street View. «Arriba» del mapa oficial y del
## juego (−z) apunta ese ángulo al este del norte real, igual que la brújula del mapa oficial (su «N» está inclinada a la izquierda).
static func rumbo_cuadricula() -> float:
	return float(CampusReal.layout()["gps_street_view"]["rumbo_cuadricula_grados"])

## Convierte una dirección geográfica (x = este, z = sur, norte verdadero = −z) a coordenadas del juego (cuadrícula girada).
static func dir_geo_a_juego(v: Vector3) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(rumbo_cuadricula())) * v

## ¿Está encendido este elemento decorativo/evento? (`campus_registro.json › elementos`; lo que no esté listado está encendido)
static func activo(clave: String) -> bool:
	var el: Dictionary = datos().get("elementos", {})
	return bool(el.get(clave, true))

## Inicio del jugador (banqueta del Periférico, afuera del campus).
static func spawn_inicio() -> Dictionary:
	return datos()["spawn_inicio"]

static func banqueta() -> Dictionary:
	return datos()["banqueta"]

static func acceso() -> Dictionary:
	return datos()["acceso"]

static func cafeterias() -> Array:
	return datos()["cafeterias"]

static func bardas_cemento() -> Dictionary:
	return datos()["bardas_cemento"]

static func smart() -> Dictionary:
	return datos()["smart"]

static func parada_transporte() -> Dictionary:
	return datos()["parada_transporte"]

static func cancha_deportiva() -> Dictionary:
	return datos()["cancha_deportiva"]

static func palapa_cartas() -> Dictionary:
	return datos()["palapa_cartas"]
