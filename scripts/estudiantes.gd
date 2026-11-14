class_name Estudiantes
extends Node3D

## Puebla el campus con estudiantes (grupos de 1 a 3) que caminan por los andadores. Usa un grafo de rutas sacado de
## data/campus_layout.json, una reserva fija de grupos (se activan/desactivan según la hora y el clima) y pasos 3D
## con el sonido de la superficie que pisan. Solo los grupos cercanos al jugador se animan y suenan.

const MAX_GRUPOS := 26
const DIST_VISIBLE := 120.0
const DIST_PASOS := 24.0
const DIST_REAPARECE := 170.0
const DIST_MIN_APARICION := 45.0
const VOCES_PASOS := 8

var location: Location
var player: Node3D
var llueve := false

var grafo: GrafoCampus
var _nodos: Dictionary = {}    # id -> Vector3 (x, y, z); y = altura del piso (0, 3.6, 7.2) (del grafo compartido)
var _vecinos: Dictionary = {}  # id -> Array[{a, b, ancho, patio, cubierta}]
var _grupos: Array[Dictionary] = []
var _bajas: Array[Dictionary] = []   # aristas a nivel de calle
var _altas: Array[Dictionary] = []   # aristas planas en balcones y galerías de los pisos 2 y 3
var _voces: Array[AudioStreamPlayer3D] = []
var _voz_i := 0
var _rng := RandomNumberGenerator.new()
var _t_ajuste := 0.0
var _sentados: Array[AvatarNPC] = []
var _campana: AudioStreamPlayer
var _murmullo: AudioStreamPlayer
var _hora_prev := 0.0
var _pulso := 0.0        # segundos de bullicio tras la campana

func _ready() -> void:
	_rng.randomize()
	_enlazar_grafo()
	for i in VOCES_PASOS:
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 4.0
		v.max_distance = DIST_PASOS + 6.0
		v.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
		v.bus = "Efectos"
		add_child(v)
		_voces.append(v)
	for i in MAX_GRUPOS:
		_grupos.append(_crear_grupo())
	_banquitas_y_sentados()
	_campana = AudioStreamPlayer.new()
	_campana.stream = SonidoProcedural.campana()
	_campana.bus = "Exterior"
	_campana.volume_db = -20.0
	add_child(_campana)
	_murmullo = AudioStreamPlayer.new()
	_murmullo.stream = SonidoProcedural.murmullo()
	_murmullo.bus = "Exterior"
	_murmullo.volume_db = -80.0
	add_child(_murmullo)
	_murmullo.play()
	_hora_prev = TimeManager.hour
	_ajustar_poblacion(true)

func _enlazar_grafo() -> void:
	grafo = GrafoCampus.compartido()
	_nodos = grafo.nodos
	_vecinos = grafo.vecinos
	_bajas = grafo.bajas
	_altas = grafo.altas

# ---------------------------------------------------------------- grupos

func _crear_grupo() -> Dictionary:
	var n: int = [1, 1, 2, 2, 3][_rng.randi() % 5]
	var g := {"activo": false, "miembros": [], "pos": Vector3.ZERO, "dir": Vector3(0, 0, -1), "yaw": 0.0,
		"desde": "", "hasta": "", "recorrido": 0.0, "largo": 1.0, "carril": 0.0, "vel": 1.4, "pausa": 0.0,
		"vel_actual": 0.0, "visible": false, "estrecha": false, "cubierta": false, "sin_col": 0.0, "ancho": 4.0, "lim": 0.5, "paraguas": false}
	var lleva_paraguas := _rng.randf() < 0.65
	g["paraguas"] = lleva_paraguas
	for i in n:
		var m := AvatarNPC.new()
		m.name = "Estudiante"
		add_child(m)
		m.construir(Profile.aleatorio(_rng), _rng.randf() < 0.8, lleva_paraguas or _rng.randf() < 0.15)
		m.visible = false
		m.paso.connect(_on_paso.bind(m))
		g["miembros"].append(m)
	return g

## Coloca el grupo en un punto de una ruta (de preferencia a 45-150 m del jugador) y lo pone a caminar. En horario de clases
## una parte aparece en los balcones y galerías de los pisos 2 y 3 (más tras la campana o con lluvia).
func _activar(g: Dictionary, cerca_de: Vector3) -> void:
	var h := TimeManager.hour
	var p_alto := 0.0
	if h >= 7.0 and h < 21.0:
		p_alto = 0.6 if _pulso > 0.0 else 0.35
		if llueve:
			p_alto = minf(p_alto * 1.5, 0.8)
	var lista: Array[Dictionary] = _altas if (not _altas.is_empty() and _rng.randf() < p_alto) else _bajas
	var elegida: Dictionary = {}
	var elegida_s := 0.0
	for intento in 12:
		var e: Dictionary = lista[_rng.randi() % lista.size()]
		if bool(e["cubierta"]) and lista == _bajas and not elegida.is_empty() and _rng.randf() > 0.3:
			continue   # la arcada y el andador techado son muchas aristas cortas: no deben acaparar a los que aparecen
		var pa: Vector3 = _nodos[e["a"]]
		var pb: Vector3 = _nodos[e["b"]]
		var s := _rng.randf() * pa.distance_to(pb)
		var d := (pa + (pb - pa).normalized() * s).distance_to(cerca_de)
		var bueno := player == null or (d >= DIST_MIN_APARICION and d < 150.0)
		if elegida.is_empty() or bueno:
			elegida = e
			elegida_s = s
		if bueno:
			break
	g["desde"] = elegida["a"]
	g["hasta"] = elegida["b"]
	_preparar_tramo(g, elegida, elegida_s)
	g["vel"] = _rng.randf_range(1.2, 1.6) if _rng.randf() > 0.06 else _rng.randf_range(2.4, 3.0)
	g["pausa"] = 0.0
	g["activo"] = true
	g["vel_actual"] = g["vel"]
	_colocar(g, 1.0)
	g["visible"] = false
	for m in g["miembros"]:
		m.visible = false

func _preparar_tramo(g: Dictionary, e: Dictionary, s: float) -> void:
	var pa: Vector3 = _nodos[e["a"]]
	var pb: Vector3 = _nodos[e["b"]]
	g["largo"] = pa.distance_to(pb)
	g["recorrido"] = s
	var dir := (pb - pa).normalized()
	g["dir"] = dir
	var lim := clampf(float(e["ancho"]) / 2.0 - 1.4, 0.4, 1.6)
	g["carril"] = _rng.randf_range(-lim, lim)
	g["yaw"] = atan2(-dir.x, -dir.z)
	g["ancho"] = float(e["ancho"])
	g["lim"] = lim
	# por el andador de la entrada pasan en fila india por alguno de los pasos de los torniquetes
	g["fila"] = String(e["a"]) == "entrada" or String(e["b"]) == "entrada"
	if g["fila"]:
		var pasos_x := AccesoCampus.pasos_offsets()
		var paso: float = float(pasos_x[_rng.randi() % pasos_x.size()]) + _rng.randf_range(-0.1, 0.1)
		g["carril"] = paso * (1.0 if dir.z < 0.0 else -1.0)
	# zonas angostas (escaleras, pasos de la espina, balcones, galerías, arcada): nunca se detienen ni estorban con colisión
	g["estrecha"] = float(e["ancho"]) < 5.0 or absf(dir.y) > 0.05 or pa.y > 0.5 or pb.y > 0.5
	g["cubierta"] = bool(e.get("cubierta", false)) or pa.y > 2.2 or pb.y > 2.2
	if g["estrecha"]:
		g["pausa"] = 0.0

func _desactivar(g: Dictionary) -> void:
	g["activo"] = false
	g["visible"] = false
	for m in g["miembros"]:
		m.visible = false

## Posiciona a los miembros del grupo; `suavidad` 1 = de golpe, menor = interpolado.
func _colocar(g: Dictionary, suavidad: float) -> void:
	var pa: Vector3 = _nodos[g["desde"]]
	var dir: Vector3 = g["dir"]
	var perp := Vector3(-dir.z, 0, dir.x).normalized()
	g["pos"] = pa + dir * float(g["recorrido"]) + perp * float(g["carril"])
	var n: int = g["miembros"].size()
	var sep := minf(0.75, float(g.get("ancho", 4.0)) * 0.3)   # en escaleras y pasos angostos caminan más pegados
	for i in n:
		var m: AvatarNPC = g["miembros"][i]
		var lado := (float(i) - float(n - 1) / 2.0) * sep
		var atras := 0.35 if (n == 3 and i == 1) else 0.0
		if g.get("fila", false):
			lado = 0.0
			atras = float(i) * 0.9
		var destino: Vector3 = g["pos"] + perp * lado - dir * atras
		m.position = destino if (suavidad >= 1.0 or m.position.distance_to(destino) > 3.0) else m.position.lerp(destino, suavidad)
		m.rotation.y = g["yaw"] if suavidad >= 1.0 else lerp_angle(m.rotation.y, g["yaw"], suavidad)

## Bancas alrededor de cada palapa/cafetería con parejas de estudiantes sentados (de día y sin lluvia).
func _banquitas_y_sentados() -> void:
	for pal in CampusReal.layout()["palapas"]:
		var c := Vector2(float(pal["x"]), float(pal["z"]))
		var rb := float(pal["r"]) + 2.4
		for i in 4:
			var a := deg_to_rad(45.0 + 90.0 * i)
			var n := Vector2(cos(a), sin(a))
			var tg := Vector2(-n.y, n.x)
			var centro := c + n * rb
			var banca := location.box("Banca_%s_%d" % [pal["id"], i], Vector3(centro.x, 0.225, centro.y), Vector3(2.2, 0.45, 0.5), Color(0.45, 0.32, 0.2))
			banca.rotation.y = atan2(-n.x, -n.y)
			if i % 2 == 1:
				# banca libre: dos asientos para el jugador ("[E] Sentarse")
				if location.get("asientos") != null:
					for lado_l in [-0.5, 0.5]:
						var pl: Vector2 = centro + tg * float(lado_l)
						(location.get("asientos") as Asientos).registrar(location, Vector3(pl.x, 0.47, pl.y), atan2(-n.x, -n.y), "palapa")
				continue
			# mesa al frente (hacia afuera) con laptops y cuadernos
			var cm: Vector2 = centro + n * 1.0
			var mesa := location.box("Mesa_%s_%d" % [pal["id"], i], Vector3(cm.x, 0.72, cm.y), Vector3(0.75, 0.05, 1.5), Color(0.62, 0.5, 0.38))
			mesa.rotation.y = atan2(-n.x, -n.y)
			for pata in [-0.6, 0.6]:
				var pp: Vector2 = cm + tg * float(pata)
				location.box("PataMesa", Vector3(pp.x, 0.36, pp.y), Vector3(0.6, 0.72, 0.05), Color(0.35, 0.3, 0.26), false).rotation.y = atan2(-n.x, -n.y) + PI / 2.0
			for lado in [-0.5, 0.5]:
				var cp: Vector2 = cm + tg * (float(lado) * 0.9)
				var yaw := atan2(-n.x, -n.y)
				if _rng.randf() < 0.6:   # laptop: base + pantalla inclinada hacia quien la usa
					var base := location.box("Laptop", Vector3(cp.x, 0.765, cp.y), Vector3(0.32, 0.02, 0.22), Color(0.7, 0.72, 0.75), false)
					base.rotation.y = yaw
					var pant := location.box("LaptopPantalla", Vector3(cp.x + n.x * 0.1, 0.87, cp.y + n.y * 0.1), Vector3(0.32, 0.2, 0.015), Color(0.12, 0.2, 0.32), false)
					pant.rotation.y = yaw
					pant.rotation_degrees.x = -12.0
					Estudiantes.sin_sombra(base)
					Estudiantes.sin_sombra(pant)
				else:                    # cuaderno de color
					var cu := location.box("Cuaderno", Vector3(cp.x, 0.755, cp.y), Vector3(0.2, 0.02, 0.28), Color.from_hsv(_rng.randf(), 0.55, 0.85), false)
					cu.rotation.y = yaw + _rng.randf_range(-0.3, 0.3)
					Estudiantes.sin_sombra(cu)
			for lado in [-0.5, 0.5]:
				var m := AvatarNPC.new()
				m.name = "Sentado"
				add_child(m)
				m.construir(Profile.aleatorio(_rng), _rng.randf() < 0.8, false)
				var p2: Vector2 = centro + tg * lado
				m.position = Vector3(p2.x, 0.47 - 0.82 * m.escala_y(), p2.y)
				m.rotation.y = atan2(-n.x, -n.y)
				m.sentar()
				m.visible = false
				m.colision(true)
				_sentados.append(m)

# ---------------------------------------------------------------- simulación

func _process(delta: float) -> void:
	if Clima.interior:
		return   # el jugador está dentro de un salón: la calle se congela
	if player == null and location:
		player = location.player
	var pj := player.global_position if player else Vector3.ZERO
	llueve = Clima.estado == "lluvia" or Clima.estado == "tormenta"
	_t_ajuste -= delta
	if _t_ajuste <= 0.0:
		_t_ajuste = 1.5
		_ajustar_poblacion(false)
	_campana_y_bullicio(delta)
	_actualizar_sentados(pj)
	var cerca_n := 0
	for g in _grupos:
		if not g["activo"]:
			continue
		_mover(g, delta, pj)
		var d := (g["pos"] as Vector3).distance_to(pj) if player else 0.0
		var vis := d < DIST_VISIBLE
		if vis != g["visible"]:
			g["visible"] = vis
			if vis:
				_colocar(g, 1.0)
			for m in g["miembros"]:
				m.visible = vis
		if vis:
			var cerca := d < 12.0
			var con_sombra := d < 40.0
			for m in g["miembros"]:
				m.set_sombra_dist(con_sombra)
				m.animar(delta, g["vel_actual"])
				m.mostrar_paraguas(llueve and not g["cubierta"])
				m.colision(cerca and not g["estrecha"] and g["sin_col"] <= 0.0)
			if d < 25.0:
				cerca_n += g["miembros"].size()
		elif d > DIST_REAPARECE and player:
			_activar(g, pj)
	for m in _sentados:
		if m.visible and m.global_position.distance_to(pj) < 25.0:
			cerca_n += 1
	var volumen := -80.0 if cerca_n == 0 else lerpf(-44.0, -27.0, clampf(float(cerca_n) / 14.0, 0.0, 1.0))
	if (location and location.indoor) or Clima.interior:
		volumen = -80.0
	_murmullo.volume_db = lerpf(_murmullo.volume_db, volumen, clampf(delta * 1.5, 0.0, 1.0))

func _campana_y_bullicio(delta: float) -> void:
	var h := TimeManager.hour
	if floori(h) != floori(_hora_prev) and floori(h) >= 7 and floori(h) <= 20 and absf(h - roundf(h)) < 0.25:
		_campana.volume_db = -26.0 if (Clima.estado == "lluvia" or Clima.estado == "tormenta") else -20.0
		_campana.play()
		_pulso = 40.0
	_hora_prev = h
	_pulso = maxf(_pulso - delta, 0.0)

func _actualizar_sentados(pj: Vector3) -> void:
	var h := TimeManager.hour
	var hay := h >= 7.0 and h < 21.0 and not llueve
	for m in _sentados:
		var vis := hay and (m.global_position.distance_to(pj) < DIST_VISIBLE or player == null)
		if m.visible != vis:
			m.visible = vis
			m.colision(vis)

func _mover(g: Dictionary, delta: float, pj: Vector3) -> void:
	var rapido := 1.0
	if llueve:
		rapido = 1.25 if g["paraguas"] else 1.6   # sin paraguas corren buscando techo
	var objetivo: float = g["vel"] * rapido * (1.15 if _pulso > 0.0 else 1.0)
	g["sin_col"] = maxf(g["sin_col"] - delta, 0.0)
	if g["pausa"] > 0.0 and not g["estrecha"]:
		g["pausa"] -= delta
		objetivo = 0.0
	elif g["estrecha"]:
		g["pausa"] = 0.0
	elif player:
		# en zona amplia se hacen a un lado (y frenan) cuando el jugador viene de frente; si lo tienen casi encima
		# apagan su colisión un momento: imposible quedar atorado
		var al_j: Vector3 = pj - (g["pos"] as Vector3)
		al_j.y = 0.0
		var d_j := al_j.length()
		if d_j < 2.2 and d_j > 0.01 and al_j.normalized().dot(g["dir"]) > 0.3:
			var dir_g: Vector3 = g["dir"]
			var perp := Vector3(-dir_g.z, 0, dir_g.x).normalized()
			var lado_j := signf(al_j.dot(perp))
			var lim_g: float = g["lim"]
			g["carril"] = move_toward(g["carril"], -lado_j * lim_g, delta * 1.5)
			objetivo *= 0.45
			if d_j < 0.9:
				g["sin_col"] = 2.5
	g["vel_actual"] = lerpf(g["vel_actual"], objetivo, clampf(delta * 5.0, 0.0, 1.0))
	g["recorrido"] += g["vel_actual"] * delta
	if g["recorrido"] >= g["largo"]:
		_siguiente_tramo(g)
	_colocar(g, clampf(delta * 8.0, 0.0, 1.0))

func _siguiente_tramo(g: Dictionary) -> void:
	var anterior: String = g["desde"]
	var aqui: String = g["hasta"]
	var opciones: Array = []
	for e in _vecinos[aqui]:
		if e["b"] != anterior:
			opciones.append(e)
	if opciones.is_empty():   # callejón sin salida: da la vuelta
		opciones = _vecinos[aqui]
	# subir por una escalera es menos probable que seguir recto (así no se vacía la calle)
	var pesos: Array[float] = []
	var total := 0.0
	for o in opciones:
		var w := 0.45 if (_nodos[o["b"]] as Vector3).y > (_nodos[o["a"]] as Vector3).y + 0.5 else 1.0
		if o.get("patio", false):
			w *= 0.3    # los patios casi no se ven desde la calle
		if llueve and bool(o.get("cubierta", false)):
			w *= 3.5 if not g["paraguas"] else 1.4   # con lluvia buscan techo: arcada de las espinas y andador techado
		pesos.append(w)
		total += w
	var r := _rng.randf() * total
	var e: Dictionary = opciones[opciones.size() - 1]
	for i in opciones.size():
		r -= pesos[i]
		if r <= 0.0:
			e = opciones[i]
			break
	g["desde"] = e["a"]
	g["hasta"] = e["b"]
	_preparar_tramo(g, e, 0.0)
	if not g["estrecha"] and _rng.randf() < 0.15:
		g["pausa"] = _rng.randf_range(2.0, 6.0)   # se paran a platicar (nunca en escaleras ni pasos)

func _ajustar_poblacion(inicial: bool) -> void:
	var meta := mini(MAX_GRUPOS, roundi(MAX_GRUPOS * _densidad(TimeManager.hour) * (0.55 if llueve else 1.0) * (1.3 if _pulso > 0.0 else 1.0)))
	var activos_n := activos()
	var pj := player.global_position if player else Vector3.ZERO
	if activos_n < meta:
		var faltan := (meta - activos_n) if inicial else mini(meta - activos_n, 2)
		for g in _grupos:
			if faltan <= 0:
				break
			if not g["activo"]:
				_activar(g, pj)
				faltan -= 1
	elif activos_n > meta:
		var lejano: Dictionary = {}
		var dmax := -1.0
		for g in _grupos:
			if g["activo"]:
				var d := (g["pos"] as Vector3).distance_to(pj)
				if d > dmax:
					dmax = d
					lejano = g
		_desactivar(lejano)

## Fracción (0..1) de grupos activos según la hora: picos entre clases y a la hora de comer, nadie de madrugada.
static func _densidad(h: float) -> float:
	if h < 6.5 or h >= 22.5:
		return 0.0
	var tabla := [[6.5, 0.1], [7.0, 0.5], [8.0, 0.95], [9.5, 0.6], [11.5, 0.7], [13.0, 1.0], [14.5, 0.65], [17.0, 0.5], [19.0, 0.3], [21.0, 0.12], [22.5, 0.0]]
	for i in range(tabla.size() - 1):
		if h >= tabla[i][0] and h < tabla[i + 1][0]:
			var t: float = (h - tabla[i][0]) / (tabla[i + 1][0] - tabla[i][0])
			return lerpf(tabla[i][1], tabla[i + 1][1], t)
	return 0.0

## Accesorios pequeños (laptops, cuadernos, tazas...) no entran al pase de sombras.
static func sin_sombra(n: Node) -> void:
	DistanciaLOD.detalle(n, DistanciaLOD.DETALLE_MENUDO)
	for h in n.find_children("*", "MeshInstance3D", true, false):
		(h as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is MeshInstance3D:
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## ¿Hay camino por el grafo de `a` a `b`? (pruebas)
func alcanza(a: String, b: String) -> bool:
	if not _nodos.has(a) or not _nodos.has(b):
		return false
	var vistos := {a: true}
	var cola: Array = [a]
	while not cola.is_empty():
		var n: String = cola.pop_front()
		if n == b:
			return true
		for e in _vecinos[n]:
			if not vistos.has(e["b"]):
				vistos[e["b"]] = true
				cola.append(e["b"])
	return false

func activos() -> int:
	var n := 0
	for g in _grupos:
		if g["activo"]:
			n += 1
	return n

# ---------------------------------------------------------------- pasos 3D

func _on_paso(m: AvatarNPC) -> void:
	if player == null or location == null or not m.visible:
		return
	var pos := m.global_position
	if pos.distance_to(player.global_position) > DIST_PASOS:
		return
	var sup := "concreto" if pos.y > 2.2 else location.superficie_en(pos)
	var variantes: Array = SonidoProcedural.pasos(sup)
	var v := _voces[_voz_i]
	_voz_i = (_voz_i + 1) % _voces.size()
	v.global_position = pos
	v.stream = variantes[_rng.randi() % variantes.size()]
	v.pitch_scale = _rng.randf_range(0.9, 1.1)
	v.volume_db = -18.0 + float(SonidoProcedural.GANANCIA_DB.get(sup, 0.0))
	v.play()
