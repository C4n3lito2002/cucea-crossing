class_name CampusReal
extends Location

## Campus completo (Fase 1, volúmenes simples) generado desde data/campus_layout.json.
## Lo comparten TODOS los días: cada día hereda de esta clase y sobreescribe _populate() / _on_entrar_*().
## Coordenadas del plan (metros): x = este (+), z = sur (+); el norte es -z. Origen = eje del andador de
## H-N en el borde del Periférico. ESTIMACIONES VISUALES (ver PLAN_CAMPUS.md).

const LAYOUT_PATH := "res://data/campus_layout.json"
## Autos en los estacionamientos: APAGADOS por ahora (Cris, 23-oct). Poner true para volver a verlos.
const MOSTRAR_AUTOS := false

static var _layout: Dictionary = {}

static func layout() -> Dictionary:
	if _layout.is_empty():
		var f := FileAccess.open(LAYOUT_PATH, FileAccess.READ)
		_layout = JSON.parse_string(f.get_as_text())
	return _layout

static func modulo(letra: String) -> Dictionary:
	for m in layout()["modulos"]:
		if m["id"] == letra:
			return m
	return {}

static func punto(id: String) -> Dictionary:
	for p in layout()["puntos"]:
		if p["id"] == id:
			return p
	return {}

static func entrada_pos() -> Vector3:
	var g: Dictionary = layout()["puertas"][0]
	return Vector3(g["x"], 0.0, g["z"])

## Punto en el andador, justo frente a la cara de un módulo de la fila oeste (para salir de su pasillo).
static func salida_modulo(letra: String) -> Vector3:
	var m := modulo(letra)
	return Vector3(m["x_max"] + 4.6, 1.0, m["z_center"])

## Puerta de la biblioteca CERI (cara poniente) y punto exterior frente a ella.
static func puerta_ceri() -> Vector3:
	var p := punto("3")
	return Vector3(p["x"] - p["tam_m"][0] / 2.0, 0.0, p["z"])

static func salida_ceri() -> Vector3:
	return puerta_ceri() + Vector3(-4.0, 1.0, 0.0)

## Posición cerca de la entrada donde esperan los NPC "de bienvenida" (Diego, Valeria).
static func cerca_entrada() -> Vector3:
	return entrada_pos() + Vector3(8.0, 0.9, -12.0)

static func palapa(id: String) -> Dictionary:
	for p in layout()["palapas"]:
		if p["id"] == id:
			return p
	return {}

## Puerta del Edificio L (siempre existe) y de la biblioteca CERI (desactivada por defecto).
var zona_edificio: InteractionZone
var zona_biblioteca: InteractionZone
var zona_smart: InteractionZone

var _rng := RandomNumberGenerator.new()
var _bloqueado: Array[Rect2] = []   # sin árboles/autos: edificios, andadores, canchas...
var _peatonal: Array[Rect2] = []
var _sin_autos: Array[Rect2] = []   # franjas verdes donde no se estaciona
## z de los pasos de la espina por fila ("oeste"/"este"), para pruebas y rutas.
var _pasos_espina: Dictionary = {}
## pid de la puerta -> {mm: MultiMeshInstance3D, i: instancia de la hoja, xf: transformación original}
var puertas_mm: Dictionary = {}
var placas_aula: PlacasAula

# Árboles puestos antes de _vegetacion() (p. ej. patios de los módulos)
var _t_troncos: Array = []
var _t_copas: Array = []
var _t_colores: Array = []

func _init() -> void:
	location_name = "CUCEA"

func _build() -> void:
	var lay := layout()
	_rng.seed = int(lay["vegetacion"]["semilla"])
	var sp: Dictionary = RegistroCampus.spawn_inicio()   # el jugador empieza afuera, en la banqueta del Periférico
	set_spawn(Vector3(float(sp["x"]), 1.0, float(sp["z"])), float(sp["yaw"]))
	_terreno(lay)
	_andadores(lay)
	_farolas(lay)
	_setos(lay)
	_modulos(lay)
	_edificios(lay)
	_palapas(lay)
	_canchas(lay)
	_estacionamientos(lay)
	_cercas_y_puertas(lay)
	_banqueta()
	_bardas_cemento()
	# zonas de la exploración libre (RegistroCampus): sin árboles encima del kiosco, los ciclopuertos y los torniquetes
	var kio := RegistroCampus.kiosco()
	_bloqueado.append(_rect(kio.x - 13.0, kio.z - 13.0, kio.x + 14.0, kio.z + 15.0))
	for cp in RegistroCampus.ciclopuertos():
		var cc: Vector3 = cp["centro"]
		_bloqueado.append(_rect(cc.x - 5.5, cc.z - 4.0, cc.x + 5.5, cc.z + 4.5))
	var tq := RegistroCampus.torniquetes()
	_bloqueado.append(_rect(tq.x - 3.0, tq.z - 4.0, tq.x + 9.0, tq.z + 3.5))
	# plaza de las letras CUCEA y mobiliario (reciclaje, gacetas, bebederos): sin árboles encima
	var let_m: Dictionary = RegistroCampus.mobiliario("letras_cucea")
	if absf(float(let_m["yaw"])) > 45.0:
		_bloqueado.append(_rect(float(let_m["x"]) - 8.0, float(let_m["z"]) - float(let_m["ancho"]) / 2.0 - 3.0, float(let_m["x"]) + 4.0, float(let_m["z"]) + float(let_m["ancho"]) / 2.0 + 3.0))
	else:   # letras de frente al sur: la plaza se abre hacia +z (donde están los fotógrafos)
		_bloqueado.append(_rect(float(let_m["x"]) - float(let_m["ancho"]) / 2.0 - 3.0, float(let_m["z"]) - 3.0, float(let_m["x"]) + float(let_m["ancho"]) / 2.0 + 3.0, float(let_m["z"]) + 9.0))
	for caf in RegistroCampus.cafeterias():
		_bloqueado.append(_rect(float(caf["x"]) - 5.0, float(caf["z"]) - 5.0, float(caf["x"]) + 5.0, float(caf["z"]) + 5.0))
	var fer: Dictionary = RegistroCampus.feria()   # la feria: sin árboles en sus dos filas de stands
	_bloqueado.append(_rect(float(fer["x_ini"]) - 4.0, float(fer["z_norte"]) - 3.0, float(fer["x_fin"]) + 4.0, float(fer["z_norte"]) + 3.0))
	_bloqueado.append(_rect(float(fer["x_ini"]) - 4.0, float(fer["z_sur"]) - 3.0, float(fer["x_fin"]) + 4.0, float(fer["z_sur"]) + 3.0))
	var tl: Dictionary = RegistroCampus.tienda_lince()   # Tienda Lince y compañeros/nodos de encargos: sin árboles encima
	_bloqueado.append(_rect(float(tl["x"]) - 4.0, float(tl["z"]) - 4.0, float(tl["x"]) + 3.0, float(tl["z"]) + 4.0))
	for c_e in RegistroCampus.encargos()["companeros"]:
		_bloqueado.append(_rect(float(c_e["x"]) - 1.8, float(c_e["z"]) - 1.8, float(c_e["x"]) + 1.8, float(c_e["z"]) + 1.8))
	for n_e in RegistroCampus.encargos()["nodos_sync"]:
		_bloqueado.append(_rect(float(n_e["x"]) - 1.8, float(n_e["z"]) - 1.8, float(n_e["x"]) + 1.8, float(n_e["z"]) + 1.8))
	for clave_m in ["reciclaje", "gacetas", "bebederos"]:
		for e_m in RegistroCampus.mobiliario(clave_m):
			_bloqueado.append(_rect(float(e_m["x"]) - 2.0, float(e_m["z"]) - 2.0, float(e_m["x"]) + 2.0, float(e_m["z"]) + 2.0))
	_vegetacion(lay)
	_registrar_superficies(lay)
	_charcos(lay)

	var ceri := puerta_ceri()
	zona_biblioteca = zone("ZonaBiblioteca", ceri + Vector3(-2.0, 1.2, 0.0), Vector3(5.0, 2.5, 6.0), "Entrar a la biblioteca (CERI)")
	zona_biblioteca.enabled = false
	zona_biblioteca.interacted.connect(func(_p): _on_entrar_biblioteca())
	_populate()

## Personas y zonas propias del día (sobreescribir).
func _populate() -> void:
	pass

func _on_entrar_edificio() -> void:
	pass

func _on_entrar_smart() -> void:
	pass

func _on_entrar_biblioteca() -> void:
	pass

# ---------------------------------------------------------------- helpers

func _rect(x0: float, z0: float, x1: float, z1: float) -> Rect2:
	return Rect2(Vector2(minf(x0, x1), minf(z0, z1)), Vector2(absf(x1 - x0), absf(z1 - z0)))

func _en_plaza_letras(x: float, z: float) -> bool:
	var l: Dictionary = RegistroCampus.mobiliario("letras_cucea")
	if absf(float(l["yaw"])) <= 45.0:
		return Rect2(Vector2(float(l["x"]) - float(l["ancho"]) / 2.0 - 4.0, float(l["z"]) - 4.0), Vector2(float(l["ancho"]) + 8.0, 14.0)).has_point(Vector2(x, z))
	return Rect2(Vector2(float(l["x"]) - 9.0, float(l["z"]) - float(l["ancho"]) / 2.0 - 4.0), Vector2(14.0, float(l["ancho"]) + 8.0)).has_point(Vector2(x, z))

func _libre(x: float, z: float, pad := 1.5) -> bool:
	var pt := Vector2(x, z)
	for r in _bloqueado:
		if r.grow(pad).has_point(pt):
			return false
	for r in _peatonal:
		if r.grow(pad).has_point(pt):
			return false
	return true

func _losa(nombre: String, x0: float, z0: float, x1: float, z1: float, color: Color, y := 0.02, grosor := 0.04, tex := "", mojable := false) -> void:
	var b := box(nombre, Vector3((x0 + x1) / 2.0, y, (z0 + z1) / 2.0), Vector3(absf(x1 - x0), grosor, absf(z1 - z0)), color, false)
	if tex != "":
		Texturas.aplicar(b, tex, mojable)

func _multimesh(nombre: String, mesh: Mesh, xforms: Array, colors: Array = []) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = nombre
	mi.multimesh = mm
	add_child(mi)
	return mi

func _mesh_caja(size: Vector3, color: Color, vertex_colors := false, tex := "") -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = vertex_colors
	if tex != "":
		Texturas.aplicar_material(mat, tex)
	bm.material = mat
	return bm

## Charcos de lluvia sobre andadores y estacionamientos (aparecen con la humedad de Clima). No hay bajo la bóveda.
func _charcos(lay: Dictionary) -> void:
	if clima_visual == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var transf: Array = []
	var circ: Array = []
	var zonas: Array = []   # [x0, z0, x1, z1, densidad m2 por charco]
	for a in lay["andadores"]:
		if a.get("techado", false):
			clima_visual.techos.append(_rect(float(a["x0"]) - 3.2, a["z0"], float(a["x1"]) + 3.2, a["z1"]))
			continue
		zonas.append([a["x0"], a["z0"], a["x1"], a["z1"], 260.0])
	for p in lay["estacionamientos"]:
		zonas.append([p["x_min"], p["z_min"], p["x_max"], p["z_max"], 650.0])
	for zn in zonas:
		var x0: float = zn[0]
		var z0: float = zn[1]
		var x1: float = zn[2]
		var z1: float = zn[3]
		var n := int(absf((x1 - x0) * (z1 - z0)) / float(zn[4]))
		for i in n:
			var r := rng.randf_range(0.9, 2.4)
			if x1 - x0 < r * 2.2 or z1 - z0 < r * 2.2:
				continue
			var x := rng.randf_range(x0 + r, x1 - r)
			var z := rng.randf_range(z0 + r, z1 - r)
			var basis := Basis.from_euler(Vector3(0, rng.randf() * PI, 0)) * Basis.from_scale(Vector3(r, 1.0, r * rng.randf_range(0.6, 1.1)))
			transf.append(Transform3D(basis, Vector3(x, 0.08, z)))
			circ.append(Vector3(x, z, r * 0.85))
	clima_visual.agregar_charcos(transf, circ)

## Qué se pisa en cada zona del campus (para el sonido de los pasos). Lo no registrado es pasto.
func superficie_defecto() -> String:
	return "pasto"

func _registrar_superficies(lay: Dictionary) -> void:
	var b: Dictionary = lay["limites_campus_m"]
	# tierra seca del noroeste (terreno sin urbanizar en las capturas)
	registrar_superficie(Rect2(Vector2(b["x_min"], b["z_min"]), Vector2(70.0, 280.0)), "tierra")
	for c in lay["canchas"]:
		var r := _rect(float(c["x"]) - float(c["w"]) / 2.0, float(c["z"]) - float(c["d"]) / 2.0, float(c["x"]) + float(c["w"]) / 2.0, float(c["z"]) + float(c["d"]) / 2.0)
		registrar_superficie(r, "pasto" if String(c["id"]).begins_with("futbol") else "concreto")
	for p in lay["estacionamientos"]:
		registrar_superficie(_rect(p["x_min"], p["z_min"], p["x_max"], p["z_max"]), "adoquin")
	for pl in lay["palapas"]:
		registrar_superficie(_rect(float(pl["x"]) - float(pl["r"]), float(pl["z"]) - float(pl["r"]), float(pl["x"]) + float(pl["r"]), float(pl["z"]) + float(pl["r"])), "madera")   # palapas: tarima de tablón
	for a in lay["andadores"]:   # andadores de loseta (se registran después: tienen prioridad sobre los estacionamientos)
		registrar_superficie(_rect(a["x0"], a["z0"], a["x1"], a["z1"]), "loseta")
	# arcada de planta baja de las espinas (loseta bajo los balcones) y balcones/escaleras (concreto)
	var t: Dictionary = lay["tipologia_modulo"]
	for m in lay["modulos"]:
		var oeste: bool = m["row"] == "oeste"
		var cara: float = m["x_max"] if oeste else m["x_min"]
		var dir := 1.0 if oeste else -1.0
		registrar_superficie(_rect(cara - dir * float(t["galeria_espina_m"]), float(m["z_center"]) - 13.0, cara, float(m["z_center"]) + 13.0), "loseta")

## Muchas cajas de colores distintos en un solo MultiMesh (sin colisión). items = [{pos,size,color}]
## Un MultiMesh por material: los items con "mat" (p. ej. "madera") van aparte con su propia textura; el resto usa `tex`.
## Un item puede girar con "rot" (Euler) o con "basis" (Basis completa, para rampas en cualquier dirección).
func _multi_cajas(nombre: String, items: Array, tex := "") -> void:
	if items.is_empty():
		return
	var grupos := {}
	for it in items:
		var k: String = it.get("mat", "")
		if it.has("rango"):   # micro-detalle (manijas, marcos, placas): se agrupa por celdas para recortarlo por distancia
			var pc: Vector3 = it["pos"]
			k = "%s|d%d_%d" % [k, floori(pc.x / DistanciaLOD.CELDA), floori(pc.z / DistanciaLOD.CELDA)]
		if not grupos.has(k):
			grupos[k] = {"xf": [], "col": [], "pid": []}
		var base: Basis = it["basis"] if it.has("basis") else Basis.from_euler(it.get("rot", Vector3.ZERO))
		grupos[k]["xf"].append(Transform3D(base * Basis.from_scale(it["size"]), it["pos"]))
		grupos[k]["col"].append(it["color"])
		grupos[k]["pid"].append(int(it.get("pid", -1)))
	for k in grupos:
		var detalle: bool = k.contains("|d")
		var mat_k: String = k.get_slice("|d", 0) if detalle else k
		var tipo: String = tex if mat_k == "" else mat_k
		var nodo := _multimesh(nombre if k == "" else nombre + "_" + k.replace("|", ""), _mesh_caja(Vector3.ONE, Color.WHITE, true, tipo), grupos[k]["xf"], grupos[k]["col"])
		if detalle:
			DistanciaLOD.detalle(nodo, DistanciaLOD.PUERTAS)
		for i in grupos[k]["pid"].size():
			if int(grupos[k]["pid"][i]) >= 0:
				puertas_mm[int(grupos[k]["pid"][i])] = {"mm": nodo, "i": i, "xf": grupos[k]["xf"][i]}

# ---------------------------------------------------------------- terreno

func _terreno(lay: Dictionary) -> void:
	var b: Dictionary = lay["limites_campus_m"]
	var x0: float = b["x_min"]
	var x1: float = b["x_max"]
	var z0: float = b["z_min"]
	Texturas.aplicar(box("Suelo", Vector3((x0 + x1) / 2.0, -0.5, (z0 + 0.0) / 2.0), Vector3(x1 - x0, 1.0, -z0), Color(0.45, 0.6, 0.38)), "pasto")
	_tierra_noroeste(lay)
	# Alrededores (solo visual): terreno, Periférico, Av. Parres Arías y Calle La Grana
	box("Alrededores", Vector3((x0 + x1) / 2.0, -0.6, z0 / 2.0 + 60.0), Vector3(1100, 0.1, 1.0 - z0 + 360.0), Color(0.5, 0.5, 0.4), false)
	_losa("Periferico", x0 - 300.0, 3.0, x1 + 300.0, 22.0, Color(0.3, 0.3, 0.32), 0.03, 0.04, "asfalto", true)
	_losa("PerifericoRaya", x0 - 300.0, 12.0, x1 + 300.0, 13.0, Color(0.9, 0.8, 0.2), 0.05, 0.02)
	_losa("AvParresArias", x1 + 4.0, z0 - 40.0, x1 + 20.0, 5.0, Color(0.3, 0.3, 0.32), 0.03, 0.04, "asfalto", true)
	_losa("CalleLaGrana", x0 - 20.0, z0 - 40.0, x0 - 4.0, 5.0, Color(0.3, 0.3, 0.32), 0.03, 0.04, "asfalto", true)
	sign_text("PERIFÉRICO MANUEL GÓMEZ MORÍN", Vector3(0.0, 0.5, 11.0), 0.0, 96, Color(1, 1, 1, 0.8)).rotation_degrees.x = -90.0
	sign_text("AV. JOSÉ PARRES ARÍAS", Vector3(x1 + 12.0, 0.5, z0 / 2.0), 90.0, 96, Color(1, 1, 1, 0.8)).rotation_degrees.x = -90.0

## Terreno sin urbanizar del noroeste: tierra/grava compactada con relieve (normal map) y borde suave hacia el pasto, y un
## sendero de grava que continúa el andador oeste hacia el norte. Es solo visual (el suelo de abajo es el de siempre).
func _tierra_noroeste(lay: Dictionary) -> void:
	var b: Dictionary = lay["limites_campus_m"]
	_parche_tierra("TierraNoroeste", Rect2(Vector2(b["x_min"], b["z_min"]), Vector2(78.0, 300.0)), 10.0)
	for a in lay["andadores"]:
		if a["id"] == "andador_oeste":
			_parche_tierra("SenderoGrava", Rect2(Vector2(float(a["x0"]) + 1.0, float(a["z0"]) - 140.0), Vector2(float(a["x1"]) - float(a["x0"]) - 2.0, 140.0)), 6.0)

func _parche_tierra(nombre: String, r: Rect2, desvanece: float) -> void:
	var pm := PlaneMesh.new()
	pm.size = r.size
	var mi := MeshInstance3D.new()
	mi.name = nombre
	mi.mesh = pm
	mi.set_meta("rect", r)
	mi.set_meta("desvanece", desvanece)
	mi.add_to_group("parche_tierra")
	mi.position = Vector3(r.position.x + r.size.x / 2.0, 0.012, r.position.y + r.size.y / 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	Texturas.preparar_parche(mi)

# ---------------------------------------------------------------- andadores

func _andadores(lay: Dictionary) -> void:
	var idx_a := 0
	for a in lay["andadores"]:
		var r := _rect(a["x0"], a["z0"], a["x1"], a["z1"])
		_peatonal.append(r)
		idx_a += 1
		var col_piso := Color(0.55, 0.46, 0.41) if a.get("techado", false) else Color(0.62, 0.62, 0.6)
		_losa("Andador_" + a["id"], a["x0"], a["z0"], a["x1"], a["z1"], col_piso, 0.03 + 0.01 * (idx_a - 1), 0.06, "adoquin" if a.get("techado", false) else "loseta", true)
		if a.get("techado", false):
			_andador_techado(a)

## Andador techado de la entrada (referencia: video Street View 2014): techo abovedado de láminas sobre
## postes tubulares verdes cada 6 m, piso de adoquín/loseta, bolardos amarillos y franjas verdes con árboles.
func _andador_techado(a: Dictionary) -> void:
	var cx: float = (a["x0"] + a["x1"]) / 2.0
	var z0: float = a["z0"]
	var z1: float = a["z1"]
	var largo: float = absf(z1 - z0)
	var zc: float = (z0 + z1) / 2.0
	var radio := 3.6
	var lim := deg_to_rad(62.0)
	var centro_y: float = 3.2 - radio * cos(lim)
	var n := 6
	for i in n:
		var a0: float = -lim + 2.0 * lim * i / n
		var a1: float = -lim + 2.0 * lim * (i + 1) / n
		var p0 := Vector2(sin(a0) * radio, cos(a0) * radio)
		var p1 := Vector2(sin(a1) * radio, cos(a1) * radio)
		var mid := (p0 + p1) / 2.0
		var seg := box("TechoBoveda%d" % i, Vector3(cx + mid.x, centro_y + mid.y, zc), Vector3(p0.distance_to(p1) + 0.05, 0.08, largo), Color(0.58, 0.6, 0.62), false)
		seg.rotation.z = -(a0 + a1) / 2.0
	var det: Array = []
	var z: float = z1 - 2.0
	while z > z0:
		for lado in [-1.0, 1.0]:
			box("PosteAndador", Vector3(cx + lado * 3.0, 1.6, z), Vector3(0.16, 3.2, 0.16), Color(0.1, 0.3, 0.24))
		# nervadura (costilla) de la bóveda en cada poste
		for i in n:
			var b0: float = -lim + 2.0 * lim * i / n
			var b1: float = -lim + 2.0 * lim * (i + 1) / n
			var q0 := Vector2(sin(b0) * radio, cos(b0) * radio)
			var q1 := Vector2(sin(b1) * radio, cos(b1) * radio)
			var md := (q0 + q1) / 2.0
			det.append({"pos": Vector3(cx + md.x, centro_y + md.y - 0.1, z), "size": Vector3(q0.distance_to(q1) + 0.05, 0.14, 0.14), "color": Color(0.28, 0.3, 0.32), "rot": Vector3(0, 0, -(b0 + b1) / 2.0)})
		z -= 6.0
	# bancas verdes (lado este), macetas de concreto (lado oeste) y franjas claras de loseta en los bordes
	var zb: float = z1 - 18.0
	while zb > z0 + 6.0:
		det.append({"pos": Vector3(cx + 2.6, 0.25, zb), "size": Vector3(0.55, 0.08, 1.8), "color": Color(0.1, 0.32, 0.26)})
		det.append({"pos": Vector3(cx + 2.85, 0.55, zb), "size": Vector3(0.08, 0.5, 1.8), "color": Color(0.1, 0.32, 0.26)})
		det.append({"pos": Vector3(cx - 2.6, 0.3, zb + 9.0), "size": Vector3(0.9, 0.6, 0.9), "color": Color(0.62, 0.6, 0.57)})
		det.append({"pos": Vector3(cx - 2.6, 0.8, zb + 9.0), "size": Vector3(0.7, 0.5, 0.7), "color": Color(0.2, 0.5, 0.25)})
		zb -= 24.0
	for lado in [-1.0, 1.0]:
		det.append({"pos": Vector3(cx + lado * 2.25, 0.07, zc), "size": Vector3(0.7, 0.02, largo), "color": Color(0.78, 0.76, 0.72)})
	_multi_cajas("AndadorDetalles", det)
	z = z1 - 8.0
	while z > z0:
		for lado in [-1.0, 1.0]:
			cylinder("Bolardo", Vector3(cx + lado * 2.4, 0.45, z), 0.08, 0.9, Color(0.95, 0.75, 0.1), false)
		z -= 12.0
	# franjas verdes a los lados (sin autos) con árboles de sombra
	var fr_w := 5.0
	for lado in [-1.0, 1.0]:
		var xf0: float = a["x0"] - fr_w if lado < 0.0 else a["x1"]
		_losa("FranjaVerde", xf0, z0, xf0 + fr_w, z1, Color(0.42, 0.6, 0.38), 0.07, 0.06, "pasto")
		var zt: float = z1 - 6.0
		while zt > z0 + 4.0:
			if not _en_plaza_letras(cx + lado * 5.6, zt):   # (la plaza de las letras CUCEA queda despejada)
				_arbol(cx + lado * 5.6, zt, _t_troncos, _t_copas, _t_colores, true)
			zt -= 9.0
	_sin_autos.append(Rect2(Vector2(a["x0"] - fr_w, z0), Vector2(a["x1"] - a["x0"] + 2.0 * fr_w, largo)))

# ---------------------------------------------------------------- módulos A-N

## Dónde empieza (metros desde la espina) la escalera de patio de cada galería de una barra de `largo` m: ronda 10, SOLO al principio (galería sur,
## junto a la espina) y al final del edificio (galería norte); antes estaban a mitad de la barra (38 % y 62 %).
static func ua_escalera(lado: float, largo: float) -> float:
	return 3.0 if lado > 0.0 else largo - 9.5

## Puertas de salón por galería de barra y piso: 4 al norte + 5 al sur = 9 salones por piso y módulo (27 por edificio). La espina no lleva puertas.
const PUERTAS_GALERIA := {-1: 4, 1: 5}

func _modulos(lay: Dictionary) -> void:
	# Tipología "peine" con SALONES AL EXTERIOR (referencia: video Street View 23-oct, módulo H):
	#  - ESPINA N-S frente al andador: núcleo de aulas + arcada de planta baja con columnas y, en los pisos 2 y 3,
	#    balcones-pasillo abiertos con barandal azul, plafón de madera con vigas y alero amplio.
	#  - BARRAS E-O (una por letra) con galerías abiertas hacia los patios (mismos balcones y barandal).
	var t: Dictionary = lay["tipologia_modulo"]
	var pisos: int = int(t["pisos"])
	var alto_piso: float = t["alto_piso_m"]
	var alto := pisos * alto_piso
	var fondo_nucleo: float = t["fondo_nucleo_m"]
	var galeria: float = t["ancho_galeria_m"]
	var espina_w: float = t["ancho_espina_m"]
	var espina_galeria: float = t["galeria_espina_m"]
	var sep_col: float = t["separacion_columnas_m"]
	var sep_puertas: float = t["separacion_puertas_m"]
	var concreto := Color(0.74, 0.72, 0.67)
	var madera := Color(0.52, 0.38, 0.27)
	var azul := Color(0.1, 0.22, 0.66)
	var block := Color(0.88, 0.87, 0.83)
	var vidrio := Color(0.18, 0.27, 0.33)
	var puerta_c := Color(0.32, 0.22, 0.14)
	var items: Array = []   # {pos,size,color[,rot]} -> un solo MultiMesh sin colisión
	var vent_luz: Array = []   # ventanas que se encienden de noche
	var vent_osc: Array = []
	var col_items: Array = []   # colisiones de balcones, escaleras y barandales: {pos,size[,rot|basis]}
	var vidrios := {"osc": [], "luz": []}   # ventanillas de las puertas: vidrio oscuro y vidrio encendido (luz cálida de salón)
	var cont_aulas := {}        # "A2" -> cuántas puertas lleva el módulo A en el piso 2 (para A-201, A-202...)
	var placas := PlacasAula.new()
	placas.name = "PlacasAula"
	add_child(placas)
	placas_aula = placas
	var zmin_f := {"oeste": 100000.0, "este": 100000.0}
	var zmax_f := {"oeste": -100000.0, "este": -100000.0}
	for m in lay["modulos"]:
		var z: float = m["z_center"]
		var ancho: float = m["face_width_z_m"]
		var oeste: bool = m["row"] == "oeste"
		var cara: float = m["x_max"] if oeste else m["x_min"]       # línea de columnas frente al andador
		var lejos: float = m["x_min"] if oeste else m["x_max"]      # extremo libre de la barra
		var dir := 1.0 if oeste else -1.0                            # hacia el andador
		var es_l: bool = m["id"] == "L"
		var color := Color(0.62, 0.72, 0.9) if es_l else concreto
		# Barra (núcleo de aulas): desde el borde de la espina hasta el extremo libre
		var x_a: float = cara - dir * espina_w
		var cx: float = (x_a + lejos) / 2.0
		var largo: float = absf(lejos - x_a)
		Texturas.aplicar(box("Barra" + m["id"], Vector3(cx, alto / 2.0, z), Vector3(largo, alto, fondo_nucleo), color), "concreto")
		_bloqueado.append(_rect(lejos, z - ancho / 2.0, cara, z + ancho / 2.0))
		box("Techo" + m["id"], Vector3(cx, alto + 0.15, z), Vector3(largo + 0.6, 0.3, ancho + 0.8), Color(0.88, 0.88, 0.85), false)
		# Galerías de las barras hacia los patios: balcones de madera con barandal azul y salones al exterior
		for lado in [-1.0, 1.0]:
			var zc: float = z + lado * (fondo_nucleo / 2.0 + galeria / 2.0)
			var z_baranda: float = z + lado * (fondo_nucleo / 2.0 + galeria - 0.05)
			# Escalera de patio (zigzag lado a lado como las torres): planta baja -> piso 2 -> piso 3. `ua` = metros desde la espina
			# donde empieza el primer tramo; el barandal de la galería se abre frente a cada descanso.
			var ua: float = ua_escalera(lado, largo)
			var huecos_bar := {1: [[ua + 5.2, ua + 7.2]], 2: [[ua - 2.0, ua]]}
			for piso in range(1, pisos):
				var y: float = piso * alto_piso
				items.append({"pos": Vector3(cx, y - 0.15, zc), "size": Vector3(largo, 0.3, galeria), "color": madera, "mat": "madera"})
				for seg_b in _segmentos(0.0, largo, huecos_bar[piso]):
					var u0: float = float(seg_b[0])
					var u1: float = float(seg_b[1])
					var xs_b: float = x_a - dir * (u0 + u1) / 2.0
					items.append({"pos": Vector3(xs_b, y + 1.0, z_baranda), "size": Vector3(u1 - u0, 0.06, 0.06), "color": azul})
					items.append({"pos": Vector3(xs_b, y + 0.5, z_baranda), "size": Vector3(u1 - u0, 0.05, 0.05), "color": azul})
					col_items.append({"pos": Vector3(xs_b, y + 0.8, z_baranda), "size": Vector3(u1 - u0, 1.6, 0.1)})
				# la galería se camina: piso y barandal en el extremo libre (se entra por el paso de la espina o por la escalera de patio)
				col_items.append({"pos": Vector3(cx, y - 0.15, zc), "size": Vector3(largo, 0.3, galeria)})
				col_items.append({"pos": Vector3(lejos - dir * 0.05, y + 0.8, zc), "size": Vector3(0.1, 1.6, galeria)})
				for h_c in [1.0, 0.5]:   # barandal visible en el extremo libre (antes solo tenía colisión y la galería se veía abierta)
					items.append({"pos": Vector3(lejos - dir * 0.05, y + h_c, zc), "size": Vector3(0.06, 0.06, galeria), "color": azul})
			_escalera_patio(items, col_items, x_a, dir, z, lado, fondo_nucleo / 2.0 + galeria, ua, alto_piso)
			for piso in range(pisos):
				var y0: float = piso * alto_piso
				var zf: float = z + lado * (fondo_nucleo / 2.0 + 0.03)
				items.append({"pos": Vector3(cx, y0 + 0.5, zf), "size": Vector3(largo - 2.0, 1.0, 0.08), "color": block})
				var bahias: Array = []
				var xp: float = x_a - dir * 6.0
				while absf(xp - lejos) > 6.0 and (xp - lejos) * dir > 0.0:
					bahias.append(xp)
					xp -= dir * sep_puertas
				var n_p: int = PUERTAS_GALERIA[int(lado)]
				var con_puerta := {}
				for j_p in n_p:   # n_p puertas repartidas parejo a lo largo de la galería
					con_puerta[int((float(j_p) + 0.5) * float(bahias.size()) / float(n_p))] = true
				for i_b in bahias.size():
					var xb: float = bahias[i_b]
					if con_puerta.has(i_b):
						_puerta(items, vidrios, placas, Vector3(xb, y0, zf), Vector3(0, 0, lado), _codigo_aula(cont_aulas, String(m["id"]), piso))
					else:
						_ventana(vent_luz, vent_osc, Vector3(xb, y0 + 1.75, zf), Vector3(1.8, 1.2, 0.08))   # sin puerta: ventana continua
					var xw: float = xb - dir * sep_puertas / 2.0
					if absf(xw - lejos) > 3.0 and (xw - lejos) * dir > 0.0:
						_ventana(vent_luz, vent_osc, Vector3(xw, y0 + 1.75, zf), Vector3(sep_puertas - 1.8, 1.2, 0.08))
		var k: String = m["row"]
		zmin_f[k] = minf(zmin_f[k], z - ancho / 2.0)
		zmax_f[k] = maxf(zmax_f[k], z + ancho / 2.0)
		# (ronda 10: sin el rótulo oscuro de la letra: queda UNA sola identificación por módulo, la placa azul de la escalera) y patio al norte de la barra
		var xx: float = x_a - dir * 9.0
		while absf(xx - lejos) > 9.0 and (xx - lejos) * dir > 0.0:
			_arbol(xx, z - 13.5, _t_troncos, _t_copas, _t_colores)
			xx -= dir * 11.0
	# Espina N-S por fila: aulas al exterior con arcada, balcones, barandal azul y columnas
	var columnas_col := StaticBody3D.new()
	columnas_col.name = "ColumnasArcada"
	add_child(columnas_col)
	for k in ["oeste", "este"]:
		if zmin_f[k] > 99999.0:
			continue
		var cara_e: float = 0.0
		for m in lay["modulos"]:
			if m["row"] == k:
				cara_e = m["x_max"] if k == "oeste" else m["x_min"]
		var dir_e := 1.0 if k == "oeste" else -1.0
		var z0: float = zmin_f[k]
		var z1: float = zmax_f[k] + 8.0   # la espina llega más allá de la primera torre de escalera (al sur de H / A)
		var largo_s: float = z1 - z0
		var zc_s: float = (z0 + z1) / 2.0
		var x_nucleo_e: float = cara_e - dir_e * espina_galeria                 # cara de los salones (detrás de la arcada)
		var x_nucleo_i: float = cara_e - dir_e * espina_w
		var cx_n: float = (x_nucleo_e + x_nucleo_i) / 2.0
		# La espina lleva PASOS de 1.8 m en los pisos 2 y 3 (uno por cada galería de barra) para ir del balcón del andador a
		# las galerías de las barras: planta baja y segmentos altos de concreto, y un piso de madera en cada paso.
		var w_esp: float = absf(x_nucleo_e - x_nucleo_i)
		var pasos_z: Array = []
		for mp in lay["modulos"]:
			if mp["row"] == k:
				for lado_p in [-1.0, 1.0]:
					pasos_z.append(float(mp["z_center"]) + lado_p * (fondo_nucleo / 2.0 + galeria / 2.0))
		var huecos_esp: Array = []
		for oz in pasos_z:
			huecos_esp.append([oz - galeria / 2.0, oz + galeria / 2.0])
			Texturas.aplicar(box("PasoEspina_" + k, Vector3(cx_n, 2.0 * alto_piso - 0.15, oz), Vector3(w_esp, 0.3, galeria), madera.darkened(0.1)), "madera")
		_pasos_espina[k] = pasos_z
		Texturas.aplicar(box("Espina_" + k, Vector3(cx_n, alto_piso / 2.0, zc_s), Vector3(w_esp, alto_piso, largo_s), concreto), "concreto")
		for seg_e in _segmentos(z0, z1, huecos_esp):
			var ll_e: float = float(seg_e[1]) - float(seg_e[0])
			if ll_e > 0.05:
				Texturas.aplicar(box("EspinaAlta_" + k, Vector3(cx_n, (alto_piso + alto) / 2.0, (float(seg_e[0]) + float(seg_e[1])) / 2.0), Vector3(w_esp, alto - alto_piso, ll_e), concreto), "concreto")
		# Alero amplio (1 m más allá de las columnas)
		box("TechoEspina_" + k, Vector3(cara_e - dir_e * espina_w / 2.0 + dir_e * 0.5, alto + 0.16, zc_s), Vector3(espina_w + 1.0, 0.3, largo_s + 0.4), Color(0.88, 0.88, 0.85), true)
		var cx_g: float = cara_e - dir_e * espina_galeria / 2.0
		# Huecos del barandal donde llegan las escaleras (piso 2: descanso al norte de la torre; piso 3: al sur)
		var huecos_piso := {}
		for piso in range(1, pisos):
			huecos_piso[piso] = []
		for m3 in lay["modulos"]:
			if m3["row"] == k:
				var ztt: float = float(m3["z_center"]) + float(m3["face_width_z_m"]) / 2.0 + 1.6
				huecos_piso[1].append([ztt - 4.6, ztt - 2.6])
				if pisos > 2:
					huecos_piso[2].append([ztt + 2.6, ztt + 4.6])
		for piso in range(1, pisos):
			var y: float = piso * alto_piso
			items.append({"pos": Vector3(cx_g, y - 0.15, zc_s), "size": Vector3(espina_galeria, 0.3, largo_s), "color": madera, "mat": "madera"})
			col_items.append({"pos": Vector3(cx_g, y - 0.15, zc_s), "size": Vector3(espina_galeria, 0.3, largo_s)})   # el balcón se camina
			for seg in _segmentos(z0, z1, huecos_piso[piso]):
				var zl: float = (float(seg[0]) + float(seg[1])) / 2.0
				var ll: float = float(seg[1]) - float(seg[0])
				items.append({"pos": Vector3(cara_e - dir_e * 0.15, y + 1.0, zl), "size": Vector3(0.06, 0.06, ll), "color": azul})
				items.append({"pos": Vector3(cara_e - dir_e * 0.15, y + 0.5, zl), "size": Vector3(0.05, 0.05, ll), "color": azul})
				col_items.append({"pos": Vector3(cara_e - dir_e * 0.15, y + 0.8, zl), "size": Vector3(0.1, 1.6, ll)})   # barandal sólido (más alto que un salto)
			# barandales de cabecera: los balcones de la espina terminaban abiertos en sus dos extremos (se podía caer por el borde)
			for z_cab in [z0 + 0.05, z1 - 0.05]:
				items.append({"pos": Vector3(cx_g, y + 1.0, z_cab), "size": Vector3(espina_galeria, 0.06, 0.06), "color": azul})
				items.append({"pos": Vector3(cx_g, y + 0.5, z_cab), "size": Vector3(espina_galeria, 0.05, 0.05), "color": azul})
				col_items.append({"pos": Vector3(cx_g, y + 0.8, z_cab), "size": Vector3(espina_galeria, 1.6, 0.1)})
			# vigas del plafón cada 4.2 m
			var zv: float = z0 + 1.0
			while zv < z1:
				items.append({"pos": Vector3(cx_g, y - 0.4, zv), "size": Vector3(espina_galeria, 0.25, 0.22), "color": madera.darkened(0.15), "mat": "madera"})
				zv += sep_col
		var torres_z: Array = []
		for m4 in lay["modulos"]:
			if m4["row"] == k:
				torres_z.append(float(m4["z_center"]) + float(m4["face_width_z_m"]) / 2.0 + 1.6)
		# Fachada de los salones (muro bajo de block, ventanas de aluminio y puertas con letrero azul de aula)
		for piso in range(pisos):
			var y0: float = piso * alto_piso
			var xf: float = x_nucleo_e + dir_e * 0.03
			var zz: float = z0 + 1.2
			while zz + sep_puertas < z1:
				var hay_paso := false
				if piso > 0:
					for oz2 in pasos_z:
						if float(oz2) + 0.9 > zz and float(oz2) - 0.9 < zz + sep_puertas:
							hay_paso = true
				var z_puerta: float = zz + sep_puertas - 0.4
				for ztt2 in torres_z:   # la torre de escalera ocupa el muro de la espina: ahí no va una puerta (quedaba tapiada)
					if absf(z_puerta - float(ztt2)) < 2.6:
						hay_paso = true
				if hay_paso:
					zz += sep_puertas
					continue
				items.append({"pos": Vector3(xf, y0 + 0.5, zz + sep_puertas / 2.0), "size": Vector3(0.08, 1.0, sep_puertas - 0.8), "color": block})
				_ventana(vent_luz, vent_osc, Vector3(xf, y0 + 1.75, zz + sep_puertas / 2.0), Vector3(0.08, 1.2, sep_puertas - 1.0))
				# (ronda 10: la espina ya no lleva puertas —los 9 salones de cada piso están en las galerías de la barra— ni los bancos de lockers que
				#  sobresalían como bloques grises en la arcada)
				zz += sep_puertas
		# Vigas de concreto aparente en el borde de cada balcón (peralte de ≈0.9 m, con huella de cimbra de madera)
		for piso in range(1, pisos + 1):
			# Parpadeo café del borde (ronda 9, hallado con tools/auditoria_zfight.gd): la viga y el piso de madera del balcón terminaban en el MISMO plano
			# (canto de 27 cm de madera contra canto de concreto, en todo el largo de la fachada) y se disputaban cada píxel. Ahora la viga va centrada
			# en la cara (su canto sobresale 25 cm) y 3 cm por debajo del piso, así que ya no comparten ni el canto ni la cara superior.
			items.append({"pos": Vector3(cara_e, piso * alto_piso - 0.48, zc_s), "size": Vector3(0.5, 0.9, largo_s), "color": concreto.darkened(0.04)})
		# Torres de escalera con la letra del módulo (una al sur de cada barra)
		for m2 in lay["modulos"]:
			if m2["row"] == k:
				_torre_escalera(items, col_items, cara_e, dir_e, x_nucleo_e, float(m2["z_center"]) + float(m2["face_width_z_m"]) / 2.0 + 1.6, alto, alto_piso, String(m2["id"]))
		# Columnas de la arcada (cada 4.2 m, de piso a techo) con colisión solo en planta baja
		var zcol: float = z0 + 0.5
		while zcol < z1:
			var col_x: float = cara_e - dir_e * 0.3
			items.append({"pos": Vector3(col_x, alto / 2.0, zcol), "size": Vector3(0.42, alto, 0.42), "color": concreto.darkened(0.08)})
			col_items.append({"pos": Vector3(col_x, alto / 2.0, zcol), "size": Vector3(0.42, alto, 0.42)})
			zcol += sep_col
	for d in col_items:
		_agregar_col(columnas_col, d)
	_multi_cajas("FachadasModulos", items, "concreto")
	var malla_vidrio := BoxMesh.new()
	malla_vidrio.size = Vector3.ONE
	var mat_vidrio := StandardMaterial3D.new()
	mat_vidrio.albedo_color = Color(0.05, 0.09, 0.12, 0.62)
	mat_vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_vidrio.roughness = 0.12
	mat_vidrio.metallic = 0.4
	malla_vidrio.material = mat_vidrio
	_multimesh("VidriosPuertas", malla_vidrio, vidrios["osc"])
	var malla_vidrio_luz := BoxMesh.new()
	malla_vidrio_luz.size = Vector3.ONE
	var mat_vidrio_luz := StandardMaterial3D.new()
	mat_vidrio_luz.albedo_color = Color(0.9, 0.75, 0.45)
	mat_vidrio_luz.emission_enabled = true
	mat_vidrio_luz.emission = Color(1.0, 0.8, 0.45)
	mat_vidrio_luz.emission_energy_multiplier = 0.0
	malla_vidrio_luz.material = mat_vidrio_luz
	_multimesh("VidriosPuertasLuz", malla_vidrio_luz, vidrios["luz"])
	if ciclo:
		ciclo.registrar_aula(mat_vidrio_luz, 2.2)
	placas.construir()
	var mesh_osc := _mesh_caja(Vector3.ONE, vidrio)
	var mesh_luz := _mesh_caja(Vector3.ONE, vidrio)
	var mat_luz := mesh_luz.material as StandardMaterial3D
	mat_luz.emission_enabled = true
	mat_luz.emission = Color(1.0, 0.82, 0.45)
	mat_luz.emission_energy_multiplier = 0.0
	_multimesh("VentanasOscuras", mesh_osc, vent_osc)
	_multimesh("VentanasLuz", mesh_luz, vent_luz)
	if ciclo:
		ciclo.registrar_aula(mat_luz, 1.4)

	# Edificio L: puerta jugable (ronda 9: se quitó el techo rojo pegado al edificio y los cubículos de baños de L y J)
	var l := modulo("L")
	var zl: float = l["z_center"]
	var xa0: float = l["x_max"]
	zona_edificio = zone("ZonaEdificioL", Vector3(xa0 - 1.2, 1.2, zl), Vector3(4.0, 2.5, 3.5), "Entrar al Edificio L")
	zona_edificio.interacted.connect(func(_p): _on_entrar_edificio())

# ---------------------------------------------------------------- edificios singulares

func _edificios(lay: Dictionary) -> void:
	var extra: Dictionary = lay["edificios_extra"]
	for p in lay["puntos"]:
		var id: String = p["id"]
		var x: float = p["x"]
		var z: float = p["z"]
		if not extra.has(id):
			if id == "5":
				_ciber_jardin(p)
			continue
		var e: Dictionary = extra[id]
		var n_hijos := get_child_count()
		var color := Color(e["color"][0], e["color"][1], e["color"][2])
		var h: float = e["h"]
		var w: float = p["tam_m"][0]
		var d: float = p["tam_m"][1]
		var forma: String = e.get("forma", "caja")
		if forma == "anillo":
			var n: int = e["n"]
			var r: float = e["radio"]
			for i in n:
				var ang := TAU * i / n
				cylinder("AulasAmplias%d" % i, Vector3(x + cos(ang) * r, h / 2.0, z + sin(ang) * r), 7.0, h, color)
			_losa("AulasAmpliasPatio", x - r + 4, z - r + 4, x + r - 4, z + r - 4, Color(0.4, 0.65, 0.4), 0.05)
			_bloqueado.append(_rect(x - r - 8, z - r - 8, x + r + 8, z + r + 8))
		elif forma == "U":
			box("Posgrados_largo", Vector3(x, h / 2.0, z + d / 2.0 - 5), Vector3(w, h, 10), color)
			box("Posgrados_alaO", Vector3(x - w / 2.0 + 5, h / 2.0, z - 5), Vector3(10, h, d - 10), color)
			box("Posgrados_alaE", Vector3(x + w / 2.0 - 5, h / 2.0, z - 5), Vector3(10, h, d - 10), color)
			_bloqueado.append(_rect(x - w / 2.0, z - d / 2.0, x + w / 2.0, z + d / 2.0))
		elif id == "6":
			_torre_smart(p, color)
		else:
			box("Edificio_" + id, Vector3(x, h / 2.0, z), Vector3(w, h, d), color)
			_bloqueado.append(_rect(x - w / 2.0, z - d / 2.0, x + w / 2.0, z + d / 2.0))
		if e.has("techo"):
			var tc := Color(e["techo"][0], e["techo"][1], e["techo"][2])
			box("Techo_" + id, Vector3(x, h + 0.2, z), Vector3(w + 1.0, 0.4, d + 1.0), tc, false)
		var nombre_rot := String(p["nombre"]).split(" /")[0].split(" —")[0].replace("Edificio de ", "").replace("Edificio ", "")   # (ronda 9: sin la palabra "Edificio")
		var rotulo := sign_text(nombre_rot, Vector3(x, h + 3.0, z), 0.0, 72, Color.WHITE, true)
		rotulo.outline_modulate = Color(0.0, 0.03, 0.12)
		_acento(Vector3(x, h + 0.2, z + d / 2.0 + 0.1), Vector3(w, 0.2, 0.2), Color(1.0, 0.82, 0.5))
		if id == "6" or id == "13":
			_girar_edificio(n_hijos, Vector3(x, 0.0, z), float(RegistroCampus.smart()["giro_deg"]), w, d)

## Gira alrededor de `centro` (yaw en grados, + = el largo se alza hacia el norte) todo lo construido desde el hijo `desde`: edificio, techo, rótulo y zona de
## entrada. Agrega un rectángulo bloqueado (sin árboles) con la caja envolvente ya girada.
func _girar_edificio(desde: int, centro: Vector3, yaw_deg: float, w: float, d: float) -> void:
	var pivote := Node3D.new()
	pivote.name = "Giro_%d" % desde
	pivote.position = centro
	pivote.rotation_degrees.y = yaw_deg
	var mover: Array[Node3D] = []
	for i in range(desde, get_child_count()):
		var c := get_child(i)
		if c is Node3D:
			mover.append(c as Node3D)
	add_child(pivote)
	for c in mover:
		remove_child(c)
		c.position -= centro
		pivote.add_child(c)
	var r := deg_to_rad(yaw_deg)
	var hx := absf(cos(r)) * w / 2.0 + absf(sin(r)) * (d / 2.0 + 7.0)
	var hz := absf(sin(r)) * w / 2.0 + absf(cos(r)) * (d / 2.0 + 7.0)
	_bloqueado.append(_rect(centro.x - hx, centro.z - hz, centro.x + hx, centro.z + hz))

## Edificio Smart (Torre Smart, punto 6): 6 niveles. Puerta de vidrio al NORTE (frente al Ciber Jardín) y, a sus espaldas (sur), un balcón por piso desde el
## Piso 1: terraza grande de 5 m de fondo en el Piso 1 (Arte y Cultura) y balcones chicos de 1.5 m en los pisos 2-5, todos con barandal.
func _torre_smart(p: Dictionary, color: Color) -> void:
	var sm := RegistroCampus.smart()
	var x: float = p["x"]
	var z: float = p["z"]
	var w: float = p["tam_m"][0]
	var d: float = p["tam_m"][1]
	var piso: float = float(sm["alto_piso"])
	var n: int = int(sm["pisos"])
	var h := piso * float(n)
	box("Edificio_6", Vector3(x, h / 2.0, z), Vector3(w, h, d), color)
	_bloqueado.append(_rect(x - w / 2.0 - 1.0, z - d / 2.0 - 1.0, x + w / 2.0 + 1.0, z + d / 2.0 + 7.0))
	var gris := Color(0.55, 0.57, 0.62)
	var vidrio := Color(0.18, 0.28, 0.38)
	var barandal := Color(0.16, 0.2, 0.3)
	for k in n:
		if k > 0:
			box("FranjaPisoSmart%d" % k, Vector3(x, float(k) * piso, z), Vector3(w + 0.3, 0.3, d + 0.3), gris, false)
		for cara in [-1.0, 1.0]:   # ventanales corridos al norte y al sur
			box("VentanalSmart", Vector3(x, float(k) * piso + 2.0, z + float(cara) * (d / 2.0 + 0.04)), Vector3(w - 3.0, 1.7, 0.08), vidrio, false)
	for k in range(1, n):   # balcones traseros (sur) desde el Piso 1
		var fondo := 5.0 if k == 1 else 1.5
		var yk := float(k) * piso
		box("BalconSmart%d" % k, Vector3(x, yk - 0.12, z + d / 2.0 + fondo / 2.0), Vector3(w - 1.0, 0.24, fondo), Color(0.72, 0.72, 0.7), false)
		box("BarandalSmart%d" % k, Vector3(x, yk + 0.55, z + d / 2.0 + fondo), Vector3(w - 1.0, 1.1, 0.08), barandal, false)
		for lado in [-1.0, 1.0]:
			box("BarandalLatSmart%d" % k, Vector3(x + float(lado) * (w - 1.0) / 2.0, yk + 0.55, z + d / 2.0 + fondo / 2.0), Vector3(0.08, 1.1, fondo), barandal, false)
	# puerta de vidrio al norte con marco, letrero y zona de entrada
	box("MarcoPuertaSmart", Vector3(x, 1.5, z - d / 2.0 - 0.06), Vector3(3.8, 3.0, 0.14), gris, false)
	box("PuertaSmart", Vector3(x, 1.4, z - d / 2.0 - 0.14), Vector3(3.2, 2.8, 0.06), Color(0.1, 0.2, 0.3), false)
	sign_text("SMART", Vector3(x, 3.6, z - d / 2.0 - 0.3), 180.0, 56, Color.WHITE)
	zona_smart = zone("ZonaSmart", Vector3(x, 1.2, z - d / 2.0 - 1.8), Vector3(3.8, 2.5, 3.0), "Entrar a la Torre Smart")
	zona_smart.interacted.connect(func(_p): _on_entrar_smart())

## Bardas bajas de concreto con remate y pilastras cada 6 m (RegistroCampus.bardas_cemento): polilíneas [x, z]; cada tramo es una caja con colisión.
func _bardas_cemento() -> void:
	var cfg: Dictionary = RegistroCampus.bardas_cemento()
	var alto: float = float(cfg["alto"])
	var grueso: float = float(cfg["grueso"])
	var gris := Color(0.7, 0.7, 0.69)
	var detalles: Array = []
	for tr in cfg["tramos"]:
		var pts: Array = tr["puntos"]
		for i in range(pts.size() - 1):
			var a := Vector2(float(pts[i][0]), float(pts[i][1]))
			var b := Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
			var largo := a.distance_to(b)
			var mid := (a + b) / 2.0
			var en_x := absf(b.x - a.x) > absf(b.y - a.y)
			var tam := Vector3(largo + grueso, alto, grueso) if en_x else Vector3(grueso, alto, largo + grueso)
			var cuerpo := box("BardaCemento_" + String(tr["id"]), Vector3(mid.x, alto / 2.0, mid.y), tam, gris)
			cuerpo.set_meta("barda", String(tr["id"]))
			Texturas.aplicar(cuerpo, "concreto")
			var tam_r := Vector3(largo + grueso + 0.1, 0.1, grueso + 0.14) if en_x else Vector3(grueso + 0.14, 0.1, largo + grueso + 0.1)
			detalles.append({"pos": Vector3(mid.x, alto + 0.05, mid.y), "size": tam_r, "color": Color(0.82, 0.82, 0.8)})   # remate
			var n := maxi(1, int(round(largo / 6.0)))
			for k in range(n + 1):
				var q := a.lerp(b, float(k) / float(n))
				detalles.append({"pos": Vector3(q.x, alto / 2.0 + 0.1, q.y), "size": Vector3(grueso + 0.2, alto + 0.2, grueso + 0.2), "color": gris.darkened(0.08)})
			_bloqueado.append(_rect(minf(a.x, b.x) - 1.5, minf(a.y, b.y) - 1.5, maxf(a.x, b.x) + 1.5, maxf(a.y, b.y) + 1.5))
	_multi_cajas("BardaDetalles", detalles)

## Banqueta exterior del Periférico (afuera de la cerca): piso para caminar y muros invisibles en la calle y los extremos.
func _banqueta() -> void:
	var b: Dictionary = RegistroCampus.banqueta()
	var x0: float = b["x_min"]
	var x1: float = b["x_max"]
	var z0: float = b["z_min"]
	var z1: float = b["z_max"]
	var piso := box("BanquetaExterior", Vector3((x0 + x1) / 2.0, -0.25, (z0 + z1) / 2.0), Vector3(x1 - x0, 0.5, z1 - z0), Color(0.66, 0.65, 0.62))
	Texturas.aplicar(piso, "adoquin")
	box("MuroCalle", Vector3((x0 + x1) / 2.0, 1.5, z1 + 0.3), Vector3(x1 - x0 + 1.0, 3.0, 0.6), Color.WHITE).visible = false
	box("MuroBanquetaO", Vector3(x0 - 0.3, 1.5, (z0 + z1) / 2.0), Vector3(0.6, 3.0, z1 - z0 + 1.0), Color.WHITE).visible = false
	box("MuroBanquetaE", Vector3(x1 + 0.3, 1.5, (z0 + z1) / 2.0), Vector3(0.6, 3.0, z1 - z0 + 1.0), Color.WHITE).visible = false

func _ciber_jardin(p: Dictionary) -> void:
	# Jardín con una sombrilla/hongo de concreto al centro (referencia de la foto oficial)
	var x: float = p["x"]
	var z: float = p["z"]
	_losa("CiberJardin", x - 11, z - 10, x + 11, z + 10, Color(0.35, 0.62, 0.35), 0.03)
	cylinder("CiberHongoTallo", Vector3(x, 1.2, z), 0.35, 2.4, Color(0.7, 0.7, 0.7))
	cylinder("CiberHongoTecho", Vector3(x, 2.6, z), 3.2, 0.4, Color(0.3, 0.55, 0.45), false)
	sign_text("CIBER JARDÍN", Vector3(x, 5.0, z), 0.0, 56, Color.WHITE, true)
	_bloqueado.append(_rect(x - 16, z - 14, x + 16, z + 14))   # incluye las 4 pérgolas del Ciberjardín (exploración libre)

func _palapas(lay: Dictionary) -> void:
	for p in lay["palapas"]:
		var x: float = p["x"]
		var z: float = p["z"]
		var r: float = p["r"]
		cylinder("Palapa_" + p["id"], Vector3(x, 1.5, z), r, 3.0, Color(0.85, 0.82, 0.75))
		var roof := CylinderMesh.new()
		roof.top_radius = 0.2
		roof.bottom_radius = r + 1.0
		roof.height = 2.0
		roof.material = Texturas.material_palapa(Color(0.72, 0.25, 0.15))   # el borde del techo ondea con el viento
		var mi := MeshInstance3D.new()
		mi.mesh = roof
		mi.position = Vector3(x, 4.0, z)
		add_child(mi)
		if p["nombre"] != "Palapa":
			sign_text(p["nombre"], Vector3(x, 6.0, z), 0.0, 56, Color.WHITE, true)
		_bloqueado.append(_rect(x - r - 1, z - r - 1, x + r + 1, z + r + 1))

func _canchas(lay: Dictionary) -> void:
	var idx_c := 0
	for c in lay["canchas"]:
		idx_c += 1
		var col := Color(c["color"][0], c["color"][1], c["color"][2])
		var x0: float = c["x"] - c["w"] / 2.0
		var x1: float = c["x"] + c["w"] / 2.0
		var z0: float = c["z"] - c["d"] / 2.0
		var z1: float = c["z"] + c["d"] / 2.0
		_losa("Cancha_" + c["id"], x0, z0, x1, z1, col, 0.03 + 0.004 * idx_c, 0.06)
		_bloqueado.append(_rect(x0, z0, x1, z1))
	var f2 := Vector3(0, 6.0, -440.0)
	for c in lay["canchas"]:
		if c["id"] == "futbol_2":
			f2 = Vector3(c["x"], 6.0, c["z"] + c["d"] / 2.0 + 8.0)
	sign_text("CANCHAS DE FÚTBOL", f2, 0.0, 96, Color.WHITE, true)

# ---------------------------------------------------------------- estacionamientos

func _estacionamientos(lay: Dictionary) -> void:
	var lineas: Array = []
	var autos: Array = []
	var colores: Array = []
	var choques: Array = []   # [pos] de autos con colisión (solo estacionamientos cercanos a la ruta)
	var n := 0
	for p in lay["estacionamientos"]:
		var r := _rect(p["x_min"], p["z_min"], p["x_max"], p["z_max"])
		_bloqueado.append(r)
		_losa("Estac_" + str(n), p["x_min"], p["z_min"], p["x_max"], p["z_max"], Color(0.42, 0.42, 0.44), 0.02, 0.04, "adoquin", true)
		var con_colision: bool = p["nombre"].begins_with("Estacionamiento SO") or p["nombre"].begins_with("Estacionamiento central")
		# Bloques de 2 filas de 5 m con pasillo de 6 m
		var z: float = p["z_min"] + 1.0
		while z + 16.0 <= p["z_max"]:
			for fila_z in [z + 2.5, z + 13.5]:
				var x: float = p["x_min"] + 2.0
				while x + 2.6 <= p["x_max"] - 1.0:
					if not _en_peatonal(x, fila_z):
						lineas.append(Transform3D(Basis(), Vector3(x - 1.3, 0.05, fila_z)))
						if MOSTRAR_AUTOS and _rng.randf() > 0.5:
							autos.append(Transform3D(Basis(), Vector3(x, 0.7, fila_z)))
							colores.append(Color.from_hsv(_rng.randf(), 0.5, 0.75))
							if con_colision:
								choques.append(Vector3(x, 0.7, fila_z))
					x += 2.6
			z += 17.0
		n += 1
	_multimesh("LineasEstacionamiento", _mesh_caja(Vector3(0.12, 0.03, 4.6), Color(0.9, 0.9, 0.9)), lineas)
	_multimesh("Autos", _mesh_caja(Vector3(1.9, 1.4, 4.2), Color.WHITE, true), autos, colores)
	if not choques.is_empty():
		var body := StaticBody3D.new()
		body.name = "AutosColision"
		add_child(body)
		for pos in choques:
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(1.9, 1.4, 4.2)
			cs.shape = bs
			cs.position = pos
			body.add_child(cs)

func _ventana(luz: Array, osc: Array, pos: Vector3, size: Vector3) -> void:
	var t := Transform3D(Basis.from_scale(size), pos)
	if _rng.randf() < 0.75:
		luz.append(t)
	else:
		osc.append(t)

## Farolas a lo largo de los andadores: postes con cabeza emisiva (se encienden de noche) y algunas luces reales.
func _farolas(lay: Dictionary) -> void:
	var postes: Array = []
	var cabezas: Array = []
	var luces: Array = []
	for a in lay["andadores"]:
		var x0: float = a["x0"]
		var x1: float = a["x1"]
		var z0: float = a["z0"]
		var z1: float = a["z1"]
		var techado: bool = a.get("techado", false)
		var ns: bool = (x1 - x0) <= (z1 - z0)   # franja norte-sur
		var largo: float = (z1 - z0) if ns else (x1 - x0)
		var paso: float = 14.0 if techado else 24.0
		var n := int(largo / paso)
		for i in n:
			var u: float = (i + 0.5) * paso
			var pos: Vector3
			if techado:
				pos = Vector3((x0 + x1) / 2.0, 3.05, z1 - u)   # colgada bajo la bóveda, sin poste
			elif ns:
				var lado_este: bool = a["id"] != "andador_este"
				pos = Vector3(x1 + 0.25 if lado_este else x0 - 0.25, 4.6, z1 - u)
				postes.append({"pos": Vector3(pos.x, 2.3, pos.z), "size": Vector3(0.14, 4.6, 0.14), "color": Color(0.22, 0.23, 0.25)})
			else:
				pos = Vector3(x0 + u, 4.6, z1 + 0.25)
				postes.append({"pos": Vector3(pos.x, 2.3, pos.z), "size": Vector3(0.14, 4.6, 0.14), "color": Color(0.22, 0.23, 0.25)})
			cabezas.append(Transform3D(Basis.from_scale(Vector3(0.6, 0.35, 0.6)), pos))
			if i % 2 == 0 and luces.size() < 30:
				luces.append(pos + Vector3(0, -0.2, 0))
	_multi_cajas("FarolasPostes", postes)
	var cabeza := SphereMesh.new()
	cabeza.radius = 0.5
	cabeza.height = 1.0
	cabeza.radial_segments = 8
	cabeza.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.92, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.55)
	mat.emission_energy_multiplier = 0.0
	cabeza.material = mat
	_multimesh("FarolasCabezas", cabeza, cabezas)
	for p in luces:
		var o := OmniLight3D.new()
		o.position = p
		o.omni_range = 24.0
		o.light_color = Color(1.0, 0.86, 0.6)
		o.light_energy = 0.0
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		if ciclo:
			ciclo.farolas.append(o)
	if ciclo:
		ciclo.registrar_emisivo(mat, 3.5)

## Franja luminosa de acento arquitectónico: emite por la noche (como las farolas) y de día se ve como un detalle claro.
func _acento(pos: Vector3, size: Vector3, color: Color) -> void:
	var b := box("Acento", pos, size, color, false)
	for h in b.get_children():
		if h is MeshInstance3D:
			var mat := (h as MeshInstance3D).material_override as StandardMaterial3D
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = 0.0
			if ciclo:
				ciclo.registrar_emisivo(mat, 2.6)

## Escalera exterior de módulo (video Street View), SIN torre: ronda 10. Antes la caja de concreto («torre») cerraba la arcada y los balcones y,
## con el marco de la ronda 9, parecía una puerta falsa de cemento. Quedan dos tramos de escalera en zigzag con barandal azul hacia el andador,
## los descansos de cada piso (con barandal completo, también en las cabeceras), el único letrero de la letra del módulo (placa azul con la letra,
## completa y por delante de la viga) y los botes de reciclaje. Los tramos se VEN como escalera (peldaños de ≈15 cm); la colisión es una losa
## inclinada continua e invisible para que se suba sin tropezar. Se quitó también la jardinera verde que quedaba bajo la escalera.
func _torre_escalera(items: Array, col_items: Array, cara: float, dir: float, _x_nucleo_e: float, zt: float, alto: float, alto_piso: float, letra: String) -> void:
	var concreto := Color(0.7, 0.69, 0.65)
	var azul := Color(0.1, 0.22, 0.66)
	var corrida := 5.2
	var subida := alto_piso
	var largo := sqrt(corrida * corrida + subida * subida)
	var ang := atan2(subida, corrida)
	# Dos tramos en zigzag LADO A LADO (si no, el de arriba choca con la cabeza en el de abajo): planta baja -> piso 2 hacia
	# el norte y piso 2 -> piso 3 hacia el sur (1.5 m más afuera). CAMINABLES.
	for tramo in 2:
		var sube_al_norte := tramo == 0
		var xs: float = cara + dir * (0.8 + 1.5 * tramo)
		var rot := Vector3(ang if sube_al_norte else -ang, 0, 0)
		var yc: float = subida * (tramo + 0.5)
		var basis_t := Basis.from_euler(rot)
		var pos_t := Vector3(xs, yc, zt)
		var s_t: Vector3 = basis_t * Vector3(0, 0, 1)
		if s_t.y < 0.0:
			s_t = -s_t
		_peldanos(items, pos_t, s_t, basis_t * Vector3(0, 1, 0), largo, 1.4, concreto.darkened(0.06))
		# la colisión se alarga 0.8 m por debajo del extremo bajo (queda enterrada) para que el jugador "suba" sin tropezar con el canto
		var arriba := Vector3(0.0, sin(ang), -cos(ang) if sube_al_norte else cos(ang))
		col_items.append({"pos": pos_t - arriba * 0.4, "size": Vector3(1.4, 0.3, largo + 0.8), "rot": rot})
		for h in [1.0, 0.5]:
			items.append({"pos": Vector3(xs + dir * 0.7, yc + h, zt), "size": Vector3(0.06, 0.06, largo), "color": azul, "rot": rot})
		col_items.append({"pos": Vector3(xs + dir * 0.72, yc + 0.8, zt), "size": Vector3(0.08, 1.6, largo), "rot": rot})   # barandal exterior sólido
	# Descansos de 3.1 m de ancho: piso 2 al norte (y=3.6) y piso 3 al sur (y=7.2); se unen con el balcón por un hueco del barandal.
	# Barandal completo: lado exterior y cabecera (antes la cabecera solo tenía colisión y se veía cortado).
	for d in [{"y": alto_piso, "z": zt - 3.6, "fin": zt - 4.6}, {"y": alto_piso * 2.0, "z": zt + 3.6, "fin": zt + 4.6}]:
		var pos := Vector3(cara + dir * 1.55, float(d["y"]) - 0.15, float(d["z"]))
		items.append({"pos": pos, "size": Vector3(3.1, 0.3, 2.0), "color": concreto.darkened(0.06)})
		col_items.append({"pos": pos, "size": Vector3(3.1, 0.3, 2.0)})
		col_items.append({"pos": Vector3(cara + dir * 3.12, float(d["y"]) + 0.8, float(d["z"])), "size": Vector3(0.08, 1.6, 2.0)})
		col_items.append({"pos": Vector3(cara + dir * 1.55, float(d["y"]) + 0.8, float(d["fin"])), "size": Vector3(3.1, 1.6, 0.08)})
		for h in [1.0, 0.5]:
			items.append({"pos": Vector3(cara + dir * 3.05, float(d["y"]) + h, float(d["z"])), "size": Vector3(0.06, 0.06, 2.0), "color": azul})
			items.append({"pos": Vector3(cara + dir * 1.55, float(d["y"]) + h, float(d["fin"])), "size": Vector3(3.1, 0.06, 0.06), "color": azul})
	# única identificación del módulo: placa azul con la letra, por delante de la viga del borde (la viga la tapaba y cortaba la letra)
	items.append({"pos": Vector3(cara + dir * 0.34, alto - 0.9, zt), "size": Vector3(0.1, 1.3, 1.3), "color": azul})
	sign_text(letra, Vector3(cara + dir * 0.41, alto - 0.9, zt), 90.0 * dir, 90, Color.WHITE)
	# botes de reciclaje (naranja, azul, verde)
	var colores := [Color(0.95, 0.55, 0.1), Color(0.15, 0.35, 0.8), Color(0.2, 0.6, 0.3)]
	for i in 3:
		items.append({"pos": Vector3(cara + dir * 1.1, 0.5, zt - 2.6 - i * 0.5), "size": Vector3(0.45, 1.0, 0.4), "color": colores[i]})

## Peldaños de ≈15 cm sobre una losa inclinada. `centro` = centro de la losa (grosor 0.3), `s` = dirección unitaria de subida a lo largo de la
## losa, `ey` = normal de la losa, `largo` = largo de la losa, `ancho` = ancho. Cada peldaño es una caja sólida con la huella a la altura de la
## losa en su centro (±7 cm); la colisión sigue siendo la losa.
func _peldanos(items: Array, centro: Vector3, s: Vector3, ey: Vector3, largo: float, ancho: float, color: Color) -> void:
	var subida := largo * s.y
	var n := maxi(4, roundi(subida / 0.15))
	var h := Vector3(s.x, 0.0, s.z).normalized()
	var base := Basis(Vector3.UP.cross(h), Vector3.UP, h)
	var huella := largo * sqrt(maxf(1.0 - s.y * s.y, 0.0)) / float(n)
	var tope := centro + ey * 0.15
	for i in n:
		var q: Vector3 = tope + s * ((float(i) + 0.5) / float(n) - 0.5) * largo
		items.append({"pos": Vector3(q.x, q.y - 0.225, q.z), "size": Vector3(ancho, 0.45, huella + 0.01), "color": color.darkened(0.035 * float(i % 2)), "basis": base})

func _codigo_aula(cont: Dictionary, letra: String, piso: int) -> String:
	var k := "%s%d" % [letra, piso + 1]
	cont[k] = int(cont.get(k, 0)) + 1
	return "%s-%d%02d" % [letra, piso + 1, int(cont[k])]

func _modulo_cercano(lay: Dictionary, fila: String, z: float) -> String:
	var mejor := ""
	var dmin := 1.0e9
	for m in lay["modulos"]:
		if m["row"] == fila and absf(float(m["z_center"]) - z) < dmin:
			dmin = absf(float(m["z_center"]) - z)
			mejor = String(m["id"])
	return mejor

## Puerta de salón con volumen: hoja de madera, marco que sobresale del muro (la hoja queda hundida), manija, ventanilla vertical de
## vidrio oscuro y placa azul con el código del aula (el texto lo pone PlacasAula solo cerca del jugador). `n` = normal hacia afuera.
func _puerta(items: Array, vidrios: Dictionary, placas: PlacasAula, base: Vector3, n: Vector3, codigo: String) -> void:
	var pid := placas.total()
	var lit := _rng.randf() < 0.75   # ≈75 % de los salones con luz en el turno nocturno
	var u := Vector3(0, 0, 1) if absf(n.x) > 0.5 else Vector3(1, 0, 0)
	var madera_p := Color(0.34, 0.23, 0.14)
	var marco := Color(0.26, 0.24, 0.22)
	var acero := Color(0.72, 0.74, 0.77)
	var azul := Color(0.1, 0.22, 0.66)
	var caja := func(off_n: float, off_u: float, y: float, w: float, h: float, d: float) -> Dictionary:
		var tam := Vector3(d, h, w) if absf(n.x) > 0.5 else Vector3(w, h, d)
		return {"pos": base + n * off_n + u * off_u + Vector3(0, y, 0), "size": tam}
	var it: Dictionary = caja.call(0.01, 0.0, 1.05, 0.95, 2.1, 0.07)
	it["color"] = madera_p
	it["pid"] = pid   # índice de la puerta: permite abrirla (ControladorSalones)
	items.append(it)
	for lado_m in [-0.55, 0.55]:
		it = caja.call(0.05, lado_m, 1.1, 0.1, 2.2, 0.12)
		it["color"] = marco
		it["rango"] = DistanciaLOD.PUERTAS
		items.append(it)
	it = caja.call(0.05, 0.0, 2.15, 1.2, 0.1, 0.12)
	it["color"] = marco
	it["rango"] = DistanciaLOD.PUERTAS
	items.append(it)
	it = caja.call(0.08, 0.32, 1.0, 0.14, 0.04, 0.05)
	it["color"] = acero
	it["rango"] = DistanciaLOD.PUERTAS
	items.append(it)
	it = caja.call(0.055, -0.18, 1.45, 0.24, 0.9, 0.03)
	vidrios["luz" if lit else "osc"].append(Transform3D(Basis.from_scale(it["size"]), it["pos"]))
	it = caja.call(0.03, 0.95, 1.65, 0.5, 0.26, 0.04)
	it["color"] = azul
	it["rango"] = DistanciaLOD.PUERTAS
	items.append(it)
	placas.agregar(base + n * 0.06 + u * 0.95 + Vector3(0, 1.65, 0), rad_to_deg(atan2(n.x, n.z)), codigo, lit, base, n, u)

## Escalera exterior de patio (planta baja -> piso 2 -> piso 3) para una galería de barra, en zigzag con los dos tramos lado a lado
## (si no, el de arriba choca con la cabeza en el de abajo). Coordenadas locales: u = metros desde la espina a lo largo de la barra,
## v = metros hacia el patio desde el eje de la barra. Tramo A (suelo -> piso 2) sube alejándose de la espina hasta el descanso 1;
## tramo B (piso 2 -> 3) vuelve hacia la espina hasta el descanso 2, que da a la galería del piso 3.
func _escalera_patio(items: Array, col_items: Array, x_a: float, dir: float, z: float, lado: float, v0: float, ua: float, alto_piso: float) -> void:
	var concreto := Color(0.7, 0.69, 0.65)
	var azul := Color(0.1, 0.22, 0.66)
	var corrida := 5.2
	var largo_f := sqrt(corrida * corrida + alto_piso * alto_piso)
	var ang := atan2(alto_piso, corrida)
	var w_u := Vector3(-dir, 0, 0)
	var arriba := Vector3.UP
	var pos_uv := func(u: float, v: float, y: float) -> Vector3:
		return Vector3(x_a - dir * u, y, z + lado * v)
	for tramo in 2:
		var hacia_fuera := tramo == 0
		var ex: Vector3 = (w_u * cos(ang) + arriba * sin(ang)) if hacia_fuera else (-w_u * cos(ang) + arriba * sin(ang))
		var ey: Vector3 = (arriba * cos(ang) - w_u * sin(ang)) if hacia_fuera else (arriba * cos(ang) + w_u * sin(ang))
		var ez := ex.cross(ey)
		var base := Basis(ex, ey, ez)
		var v_c: float = v0 + (0.9 if hacia_fuera else 2.4)
		var y_c: float = alto_piso * (0.5 if hacia_fuera else 1.5)
		var centro: Vector3 = pos_uv.call(ua + corrida / 2.0, v_c, y_c) - ey * 0.15
		_peldanos(items, centro, ex, ey, largo_f, 1.4, concreto.darkened(0.06))
		# colisión alargada 0.8 m por debajo del extremo bajo para subir sin tropezar con el canto
		col_items.append({"pos": centro - ex * 0.4, "size": Vector3(largo_f + 0.8, 0.3, 1.4), "basis": base})
		var sup: Vector3 = pos_uv.call(ua + corrida / 2.0, v_c, y_c)   # punto sobre la superficie, a mitad del tramo
		# barandales: exterior (v mayor) en B, interior (hacia la galería) en A, y uno central entre ambos tramos
		var rieles: Array = [-0.7, 0.7]
		for off in rieles:
			var posr: Vector3 = sup + Vector3(0, 0, lado) * float(off)
			# más corto que el tramo: la esquina alta inclinada no debe invadir los descansos (bloqueaba la entrada al otro tramo)
			col_items.append({"pos": posr + ey * 0.8, "size": Vector3(largo_f - 1.6, 1.6, 0.08), "basis": base})
			for h in [1.0, 0.5]:
				items.append({"pos": posr + ey * h, "size": Vector3(largo_f, 0.06, 0.06), "color": azul, "basis": base})
	# descansos de 3.1 m de ancho (v0..v0+3.1), de 2 m a lo largo de la barra
	var descansos := [{"u": ua + corrida + 1.0, "y": alto_piso, "fin_u": ua + corrida + 2.0, "cerca_u": ua + corrida},
		{"u": ua - 1.0, "y": alto_piso * 2.0, "fin_u": ua - 2.0, "cerca_u": ua}]
	for i in 2:
		var d: Dictionary = descansos[i]
		var yy: float = d["y"]
		var pc: Vector3 = pos_uv.call(d["u"], v0 + 1.55, yy - 0.15)
		items.append({"pos": pc, "size": Vector3(2.0, 0.3, 3.1), "color": concreto.darkened(0.06)})
		col_items.append({"pos": pc, "size": Vector3(2.0, 0.3, 3.1)})
		# barandal exterior (v0 + 3.1) y de cabecera
		var pe: Vector3 = pos_uv.call(d["u"], v0 + 3.1, yy + 0.8)
		col_items.append({"pos": pe, "size": Vector3(2.0, 1.6, 0.08)})
		var pf: Vector3 = pos_uv.call(d["fin_u"], v0 + 1.55, yy + 0.8)
		col_items.append({"pos": pf, "size": Vector3(0.08, 1.6, 3.1)})
		for h in [1.0, 0.5]:
			items.append({"pos": pos_uv.call(d["u"], v0 + 3.1, yy + h), "size": Vector3(2.0, 0.06, 0.06), "color": azul})
			items.append({"pos": pos_uv.call(d["fin_u"], v0 + 1.55, yy + h), "size": Vector3(0.06, 0.06, 3.1), "color": azul})
		if i == 1:   # el descanso 2 cae sobre el arranque del tramo A: cierra ese lado
			col_items.append({"pos": pos_uv.call(d["cerca_u"], v0 + 0.85, yy + 0.8), "size": Vector3(0.08, 1.6, 1.7)})

## Divide el tramo [a, b] en segmentos sin los huecos [[h0, h1], ...] (para barandales con aberturas).
func _segmentos(a: float, b: float, huecos: Array) -> Array:
	var hs := huecos.duplicate()
	hs.sort_custom(func(x, y): return x[0] < y[0])
	var res: Array = []
	var cur := a
	for h in hs:
		if float(h[0]) > cur:
			res.append([cur, minf(float(h[0]), b)])
		cur = maxf(cur, float(h[1]))
	if cur < b:
		res.append([cur, b])
	return res

func _agregar_col(body: StaticBody3D, d: Dictionary) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = d["size"]
	cs.shape = bs
	var base: Basis = d["basis"] if d.has("basis") else Basis.from_euler(d.get("rot", Vector3.ZERO))
	cs.transform = Transform3D(base, d["pos"])
	body.add_child(cs)

## Seto recortado en el borde este del andador de H-N (en el video se ve junto a los árboles de ficus). Deja huecos de
## 8 m cada ≈40 m y frente a las palapas para poder cruzar al jardín central.
## Seto continuo a lo largo de todo el andador oeste (H-N), un poco hacia el este para dejar el mobiliario (gacetas, bebederos, reciclaje)
## entre el andador y el seto. Solo se abre donde hay que cruzar: las dos palapas, el ciclopuerto del edificio K y el camino K-F.
func _setos(lay: Dictionary) -> void:
	var andador: Dictionary = {}
	for a in lay["andadores"]:
		if a["id"] == "andador_oeste":
			andador = a
	if andador.is_empty():
		return
	var x: float = float(andador["x1"]) + 2.2
	var ini: float = float(andador["z1"]) - 6.0
	var fin: float = float(andador["z0"])
	var aberturas: Array = []   # [z_a, z_b] con z_a < z_b
	for p in lay["palapas"]:
		if float(p["x"]) < 20.0:
			aberturas.append([float(p["z"]) - 3.5, float(p["z"]) + 3.5])
	for cp in RegistroCampus.ciclopuertos():
		var cc: Vector3 = cp["centro"]
		if cc.x < 20.0:
			aberturas.append([cc.z - 4.0, cc.z + 4.0])
	for a2 in lay["andadores"]:
		if a2["id"] == "camino_k_f":
			aberturas.append([float(a2["z0"]) - 1.2, float(a2["z1"]) + 1.2])
	aberturas.sort_custom(func(p1, p2): return float(p1[0]) < float(p2[0]))
	var cursor := fin
	var tramos: Array = []
	for ab in aberturas:
		if float(ab[0]) > cursor:
			tramos.append([cursor, minf(float(ab[0]), ini)])
		cursor = maxf(cursor, float(ab[1]))
	if cursor < ini:
		tramos.append([cursor, ini])
	for t in tramos:
		var largo: float = float(t[1]) - float(t[0])
		if largo < 1.0:
			continue
		var seto := box("Seto", Vector3(x, 0.45, (float(t[0]) + float(t[1])) / 2.0), Vector3(0.9, 0.9, largo), Color(0.16, 0.38, 0.2))
		seto.set_meta("seto", true)
		for hijo in seto.get_children():
			if hijo is MeshInstance3D:
				(hijo as MeshInstance3D).material_override = Texturas.material_seto(Color(0.16, 0.38, 0.2))

func _en_peatonal(x: float, z: float) -> bool:
	for r in _peatonal:
		if r.grow(1.2).has_point(Vector2(x, z)):
			return true
	for r in _sin_autos:
		if r.has_point(Vector2(x, z)):
			return true
	return false

# ---------------------------------------------------------------- cercas y accesos

func _cercas_y_puertas(lay: Dictionary) -> void:
	var b: Dictionary = lay["limites_campus_m"]
	var x0: float = b["x_min"]
	var x1: float = b["x_max"]
	var z0: float = b["z_min"]
	var z1 := 0.0
	# Accesos proyectados al borde más cercano: [borde, posición a lo largo]
	var huecos := {"sur": [], "norte": [], "oeste": [], "este": []}
	for g in lay["puertas"]:
		var gx: float = g["x"]
		var gz: float = g["z"]
		var dist := {"sur": absf(gz - z1), "norte": absf(gz - z0), "oeste": absf(gx - x0), "este": absf(gx - x1)}
		var borde := "sur"
		for k in dist:
			if dist[k] < dist[borde]:
				borde = k
		var pos: float = clampf(gx, x0 + 8.0, x1 - 8.0) if borde in ["sur", "norte"] else clampf(gz, z0 + 8.0, z1 - 8.0)
		huecos[borde].append(pos)
		# Por ahora no se puede salir del campus: el hueco de cada acceso se cierra con un muro invisible
		var tapon_size := Vector3(12.0, 3.0, 0.6) if borde in ["sur", "norte"] else Vector3(0.6, 3.0, 12.0)
		var tapon_pos := Vector3(pos, 1.5, z1) if borde == "sur" else Vector3(pos, 1.5, z0) if borde == "norte" else Vector3(x0, 1.5, pos) if borde == "oeste" else Vector3(x1, 1.5, pos)
		if not g["nombre"].begins_with("ENTRADA"):   # el acceso principal ya no lleva tapón: lo cierran los 6 torniquetes (hay que escanear la credencial)
			box("TaponAcceso", tapon_pos, tapon_size, Color.WHITE).visible = false
		var gp := Vector3(pos, 0.0, z1) if borde == "sur" else Vector3(pos, 0.0, z0) if borde == "norte" else Vector3(x0, 0.0, pos) if borde == "oeste" else Vector3(x1, 0.0, pos)
		if g["nombre"].begins_with("ENTRADA"):
			_portico(gp, "ENTRADA PRINCIPAL\nCUCEA · PERIFÉRICO")
		else:
			sign_text(String(g["nombre"]).split(" (")[0], gp + Vector3(0, 4.0, 0), 0.0, 40, Color.WHITE, true)
	var fence := Color(0.9, 0.9, 0.92)
	for k in huecos:
		var gaps: Array = huecos[k]
		gaps.sort()
		var ini: float = x0 if k in ["sur", "norte"] else z0
		var fin: float = x1 if k in ["sur", "norte"] else z1
		var cursor := ini
		for gpos in gaps + [fin + 1000.0]:
			var seg_fin: float = minf(gpos - 6.0, fin)
			if seg_fin > cursor:
				_tramo_cerca(k, cursor, seg_fin, x0, x1, z0, z1, fence)
			cursor = gpos + 6.0

func _tramo_cerca(borde: String, a: float, b: float, x0: float, x1: float, z0: float, z1: float, color: Color) -> void:
	var largo := b - a
	var c := (a + b) / 2.0
	match borde:
		"sur": box("CercaS", Vector3(c, 1.1, z1), Vector3(largo, 2.2, 0.4), color)
		"norte": box("CercaN", Vector3(c, 1.1, z0), Vector3(largo, 2.2, 0.4), color)
		"oeste": box("CercaO", Vector3(x0, 1.1, c), Vector3(0.4, 2.2, largo), color)
		"este": box("CercaE", Vector3(x1, 1.1, c), Vector3(0.4, 2.2, largo), color)

## Pórtico de la entrada principal (referencia: video Street View 2014): muro de concreto gris con paneles,
## letrero grande "CENTRO UNIVERSITARIO DE CIENCIAS ECONÓMICO ADMINISTRATIVAS", abertura central con
## torniquetes y caseta; reja blanca a los lados.
func _portico(pos: Vector3, _texto: String) -> void:
	var concreto := Color(0.66, 0.66, 0.67)
	var abertura := 8.0
	var lado := 14.0
	var zp := pos.z - 1.5
	box("PorticoBloqueO", Vector3(pos.x - abertura / 2.0 - lado / 2.0, 3.5, zp), Vector3(lado, 7.0, 1.2), concreto)
	box("PorticoBloqueE", Vector3(pos.x + abertura / 2.0 + lado / 2.0, 3.5, zp), Vector3(lado, 7.0, 1.2), concreto)
	box("PorticoDintel", Vector3(pos.x, 5.75, zp), Vector3(abertura, 2.5, 1.2), concreto)
	sign_text("CENTRO UNIVERSITARIO DE CIENCIAS\nECONÓMICO ADMINISTRATIVAS", Vector3(pos.x, 5.6, zp + 0.65), 0.0, 88, Color(0.16, 0.16, 0.18))
	sign_text("UNIVERSIDAD DE GUADALAJARA", Vector3(pos.x - 14.0, 3.0, zp + 0.65), 0.0, 36, Color(0.16, 0.16, 0.18))
	for i in 3:
		box("Torniquete%d" % i, Vector3(pos.x - 1.6 + i * 1.6, 0.55, pos.z - 5.0), Vector3(0.12, 1.1, 1.1), Color(0.45, 0.47, 0.5), false)
	box("CasetaEntrada", Vector3(pos.x + 6.5, 1.3, pos.z - 7.0), Vector3(3.0, 2.6, 3.0), Color(0.85, 0.82, 0.75))
	box("MiBici", pos + Vector3(-22.0, 0.6, -3.0), Vector3(5, 1.2, 1.5), Color(0.2, 0.55, 0.85), false)
	sign_text("Mi Bici", pos + Vector3(-22.0, 2.0, -3.0), 0, 48)

# ---------------------------------------------------------------- vegetación

func _vegetacion(lay: Dictionary) -> void:
	var v: Dictionary = lay["vegetacion"]
	var troncos: Array = _t_troncos
	var copas: Array = _t_copas
	var colores: Array = _t_colores
	for h in v["hileras"]:
		var a := Vector2(h["x0"], h["z0"])
		var b := Vector2(h["x1"], h["z1"])
		var largo := a.distance_to(b)
		var pasos := maxi(1, int(largo / float(h["paso"])))
		for i in pasos + 1:
			var pt := a.lerp(b, float(i) / pasos)
			_arbol(pt.x + _rng.randf_range(-0.8, 0.8), pt.y + _rng.randf_range(-0.8, 0.8), troncos, copas, colores)
	for bq in v["bosquetes"]:
		var puestos := 0
		var intentos := 0
		while puestos < int(bq["n"]) and intentos < int(bq["n"]) * 8:
			intentos += 1
			var x := _rng.randf_range(bq["x0"], bq["x1"])
			var z := _rng.randf_range(bq["z0"], bq["z1"])
			if _arbol(x, z, troncos, copas, colores):
				puestos += 1
	var malla_tronco := BoxMesh.new()
	malla_tronco.size = Vector3(0.5, 3.0, 0.5)
	malla_tronco.material = Texturas.material_arbol(Color(0.35, 0.25, 0.15))
	_multimesh("ArbolesTroncos", malla_tronco, troncos)
	var copa := SphereMesh.new()
	copa.radius = 2.2
	copa.height = 4.4
	copa.radial_segments = 8
	copa.rings = 4
	copa.material = Texturas.material_arbol(Color.WHITE)   # se mece con el viento (más con tormenta)
	var nodo_copas := _multimesh("ArbolesCopas", copa, copas, colores)
	if nodo_copas:
		nodo_copas.add_to_group("sombras_detalle")   # sin sombras de follaje en tormenta (cielo cubierto)

func _arbol(x: float, z: float, troncos: Array, copas: Array, colores: Array, forzar := false) -> bool:
	if not forzar and not _libre(x, z, 1.8):
		return false
	var s := _rng.randf_range(0.8, 1.5)
	troncos.append(Transform3D(Basis.from_scale(Vector3(1, s, 1)), Vector3(x, 1.5 * s, z)))
	copas.append(Transform3D(Basis.from_scale(Vector3(s, s * 1.1, s)), Vector3(x, 3.6 * s, z)))
	colores.append(Color(0.12, 0.3 + _rng.randf() * 0.15, 0.14))
	return true
