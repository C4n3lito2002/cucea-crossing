class_name ParadaTransporte
extends Node3D

## Parada de transporte universitario afuera de los torniquetes (registro: campus_registro.json › parada_transporte): parabús con techo, banca,
## letrero de ruta y panel iluminado de noche, y un autobús estilizado que llega periódicamente por el carril del Periférico, se detiene unos
## segundos y sigue su recorrido. Al detenerse bajan estudiantes NPC (caminan por la banqueta hacia los torniquetes y entran al campus) y suben
## los que esperaban en la parada. Todo el detalle pequeño se apaga a 45 m (`DistanciaLOD`).

var location: Location
var cfg: Dictionary
var estado := "espera"                # espera · llega · parada · sale
var autobus: Node3D
var puerta: Node3D
var pasajeros: Array[Dictionary] = []   # {npc, ruta: Array[Vector3], tipo: "baja"|"sube"|"espera", hecho}
var paradas_completadas := 0
var bajaron := 0
var entraron := 0
var subieron := 0
var x_parada := 0.0
var _t_prox := 6.0
var _t_parada := 0.0
var _v := 0.0
var _rng := RandomNumberGenerator.new()
var _luces: Array[StandardMaterial3D] = []
## Audio 3D del autobús (bus "Exterior": se amortigua dentro de los edificios): motor grave en bucle que sube de tono con la velocidad, freno neumático al
## detenerse y sonido de puerta al abrir y cerrar.
var snd_motor: AudioStreamPlayer3D
var snd_freno: AudioStreamPlayer3D
var snd_puerta: AudioStreamPlayer3D
var frenadas := 0
var sonidos_puerta := 0

func _ready() -> void:
	if not RegistroCampus.activo("autobus"):
		set_process(false)
		set_process_input(false)
		return
	cfg = RegistroCampus.parada_transporte()
	_rng.seed = 9090
	x_parada = float(cfg["x"])
	position = Vector3.ZERO
	_construir_parabus()
	_construir_autobus()
	_esperando()
	DistanciaLOD.detalle(get_node("Parabus"), DistanciaLOD.MOBILIARIO)

func _caja(padre: Node3D, nombre: String, pos: Vector3, size: Vector3, color: Color, emision := 0.0, colision := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nombre
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6
	if emision > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emision
		_luces.append(mat)
	mi.material_override = mat
	mi.position = pos
	padre.add_child(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if size.length() < 0.6 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if colision:
		var cuerpo := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cuerpo.add_child(cs)
		mi.add_child(cuerpo)
	return mi

func _texto(padre: Node3D, t: String, pos: Vector3, tam: int, color: Color, yaw := 0.0, px := 0.005) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = tam
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 4
	l.position = pos
	l.rotation_degrees.y = yaw
	padre.add_child(l)
	return l

## Parabús: techo, panel trasero de vidrio con el mapa de la ruta, banca, poste con el letrero y bahía pintada.
func _construir_parabus() -> void:
	var raiz := Node3D.new()
	raiz.name = "Parabus"
	raiz.position = Vector3(float(cfg["x"]), 0.0, float(cfg["z"]))
	raiz.rotation_degrees.y = float(cfg["yaw"])
	add_child(raiz)
	var azul := Color(0.1, 0.22, 0.6)
	_caja(raiz, "Bahia", Vector3(0, 0.025, 0.4), Vector3(14.0, 0.05, 2.4), Color(0.78, 0.76, 0.7))
	_caja(raiz, "RayaBahia", Vector3(0, 0.06, 1.55), Vector3(14.0, 0.02, 0.12), Color(0.95, 0.85, 0.2))
	for px in [-2.0, 2.0]:
		_caja(raiz, "PostePara", Vector3(px, 1.2, -0.7), Vector3(0.1, 2.4, 0.1), Color(0.55, 0.57, 0.6), 0.0, true)
	_caja(raiz, "TechoPara", Vector3(0, 2.45, -0.15), Vector3(4.6, 0.12, 1.9), azul)
	_caja(raiz, "TechoParaBorde", Vector3(0, 2.55, 0.8), Vector3(4.6, 0.08, 0.12), Color(0.95, 0.85, 0.2))
	_caja(raiz, "PanelTrasero", Vector3(0, 1.4, -0.85), Vector3(3.9, 1.7, 0.06), Color(0.55, 0.78, 1.0), 0.0)
	_caja(raiz, "PanelRuta", Vector3(1.4, 1.5, -0.8), Vector3(1.0, 1.3, 0.05), Color(0.95, 0.97, 1.0), 1.1)   # panel luminoso con el mapa de la ruta
	_texto(raiz, "RUTA 380", Vector3(1.4, 1.95, -0.76), 36, Color(0.1, 0.22, 0.6), 0.0, 0.0045)
	_texto(raiz, "CUCEA ↔ Centro", Vector3(1.4, 1.65, -0.76), 24, Color(0.2, 0.2, 0.25), 0.0, 0.0042)
	for k in 4:
		_caja(raiz, "ParadaRuta", Vector3(1.1 + (k % 2) * 0.55, 1.28 - (k / 2) * 0.28, -0.76), Vector3(0.16, 0.1, 0.01), Color(0.2, 0.6, 0.4))
	_caja(raiz, "BancaPara", Vector3(-0.6, 0.45, -0.35), Vector3(2.0, 0.06, 0.45), Color(0.5, 0.36, 0.22), 0.0, true)
	_caja(raiz, "BancaParaPata", Vector3(-1.4, 0.22, -0.35), Vector3(0.08, 0.42, 0.4), Color(0.3, 0.3, 0.33))
	_caja(raiz, "BancaParaPataB", Vector3(0.2, 0.22, -0.35), Vector3(0.08, 0.42, 0.4), Color(0.3, 0.3, 0.33))
	_caja(raiz, "PosteLetrero", Vector3(-3.6, 1.5, 0.9), Vector3(0.08, 3.0, 0.08), Color(0.4, 0.42, 0.46), 0.0, true)
	_caja(raiz, "Letrero", Vector3(-3.6, 3.0, 0.9), Vector3(1.3, 0.5, 0.06), azul, 0.4)
	_texto(raiz, String(cfg["ruta"]), Vector3(-3.6, 3.0, 0.95), 28, Color.WHITE, 0.0, 0.0045)
	_texto(raiz, "PARADA", Vector3(-3.6, 2.68, 0.95), 24, Color(1.0, 0.9, 0.4), 0.0, 0.0045)
	var luz := OmniLight3D.new()
	luz.position = Vector3(0, 2.2, 0.1)
	luz.light_color = Color(0.9, 0.95, 1.0)
	luz.omni_range = 6.0
	luz.light_energy = 0.0
	luz.visible = false
	raiz.add_child(luz)
	if location.ciclo:
		location.ciclo.farolas.append(luz)
		for m in _luces:
			location.ciclo.registrar_emisivo(m, 1.2)
		_luces.clear()

## Autobús estilizado (10 × 2.6 × 3 m): carrocería azul y blanca, ventanas, faros, ruedas, letrero de ruta y puerta delantera que se abre.
func _construir_autobus() -> void:
	autobus = Node3D.new()
	autobus.name = "Autobus"
	autobus.visible = false
	add_child(autobus)
	var azul := Color(0.1, 0.25, 0.65)
	_caja(autobus, "Carroceria", Vector3(0, 1.1, 0), Vector3(10.0, 1.9, 2.6), azul)
	_caja(autobus, "Franja", Vector3(0, 0.55, 0), Vector3(10.02, 0.45, 2.62), Color(0.95, 0.95, 0.97))
	_caja(autobus, "Techo", Vector3(0, 2.2, 0), Vector3(9.8, 0.2, 2.5), Color(0.92, 0.93, 0.96))
	for lado in [-1.0, 1.0]:
		_caja(autobus, "Ventanas", Vector3(-0.4, 1.55, lado * 1.31), Vector3(7.8, 0.75, 0.04), Color(0.2, 0.3, 0.42), 0.0)
		for x in [-3.6, -1.2, 1.2, 3.6]:
			_caja(autobus, "Montante", Vector3(x, 1.55, lado * 1.32), Vector3(0.08, 0.78, 0.05), azul)
	for sx in [-1.0, 1.0]:
		_caja(autobus, "Faro", Vector3(5.02, 0.9, sx * 0.9), Vector3(0.06, 0.22, 0.4), Color(1.0, 0.95, 0.75), 2.0)
		_caja(autobus, "Calavera", Vector3(-5.02, 0.9, sx * 0.9), Vector3(0.06, 0.2, 0.4), Color(1.0, 0.15, 0.1), 1.2)
	_caja(autobus, "Parabrisas", Vector3(5.02, 1.55, 0), Vector3(0.05, 0.8, 2.2), Color(0.45, 0.65, 0.85))
	for x in [-3.2, 3.2]:
		for lado in [-1.0, 1.0]:
			var rueda := MeshInstance3D.new()
			rueda.name = "Rueda"
			var cm := CylinderMesh.new()
			cm.top_radius = 0.48
			cm.bottom_radius = 0.48
			cm.height = 0.34
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.08, 0.08, 0.09)
			cm.material = mat
			rueda.mesh = cm
			rueda.rotation_degrees.x = 90.0
			rueda.position = Vector3(x, 0.48, lado * 1.2)
			autobus.add_child(rueda)
	var letrero := _caja(autobus, "LetreroRuta", Vector3(5.03, 2.0, 0), Vector3(0.05, 0.26, 1.6), Color(1.0, 0.7, 0.1), 1.6)
	_texto(autobus, "380 CUCEA", Vector3(5.07, 2.0, 0), 22, Color(0.1, 0.05, 0.0), 90.0, 0.0042)
	_texto(autobus, "RUTA 380 · CUCEA", Vector3(0, 1.0, -1.34), 40, Color.WHITE, 180.0, 0.0055)
	puerta = _caja(autobus, "PuertaDelantera", Vector3(3.4, 1.1, -1.32), Vector3(1.0, 1.7, 0.05), Color(0.4, 0.65, 0.9))
	var luz := OmniLight3D.new()
	luz.position = Vector3(0, 1.7, 0)
	luz.light_color = Color(1.0, 0.9, 0.7)
	luz.omni_range = 5.0
	luz.light_energy = 0.0
	luz.visible = false
	autobus.add_child(luz)
	if location.ciclo:
		location.ciclo.farolas.append(luz)
		for m in _luces:
			location.ciclo.registrar_emisivo(m, 1.4)
		_luces.clear()
	DistanciaLOD.detalle(autobus, 120.0)
	snd_motor = _audio3d("SonidoMotor", SonidoProcedural.motor_bus(), 14.0, 90.0, -80.0)
	snd_freno = _audio3d("SonidoFreno", SonidoProcedural.freno_neumatico(), 10.0, 60.0, -6.0)
	snd_puerta = _audio3d("SonidoPuerta", SonidoProcedural.puerta_bus(), 6.0, 40.0, -5.0)
	snd_freno.position = Vector3(3.4, 0.5, -1.3)
	snd_puerta.position = Vector3(3.4, 1.0, -1.3)

func _audio3d(nombre: String, stream: AudioStream, unidad: float, max_dist: float, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = nombre
	p.stream = stream
	p.bus = "Exterior"
	p.unit_size = unidad
	p.max_distance = max_dist
	p.volume_db = db
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	autobus.add_child(p)
	return p

func _sonido_puerta() -> void:
	sonidos_puerta += 1
	if snd_puerta != null:
		snd_puerta.play()

## Motor: tono y volumen según la velocidad (ralentí cuando está parado en la parada).
func _actualizar_motor(v: float) -> void:
	if snd_motor == null:
		return
	var vmax := float(cfg["velocidad"])
	var f := clampf(v / vmax, 0.0, 1.0)
	snd_motor.pitch_scale = 0.75 + 0.55 * f
	snd_motor.volume_db = lerpf(-20.0, -6.0, f)
	if autobus.visible and not snd_motor.playing:
		snd_motor.play()
	elif not autobus.visible and snd_motor.playing:
		snd_motor.stop()

func _activa() -> bool:
	return TimeManager.hour >= float(cfg["hora_ini"]) and TimeManager.hour < float(cfg["hora_fin"])

func _pos_puerta() -> Vector3:
	return Vector3(autobus.position.x + 3.4, 0.0, float(cfg["carril_z"]) - 1.9)

func _nuevo_npc(pos: Vector3) -> AvatarNPC:
	var npc := AvatarNPC.new()
	npc.name = "Pasajero"
	add_child(npc)
	npc.construir(Profile.aleatorio(_rng), _rng.randf() < 0.7, false)
	npc.position = pos
	npc.colision(false)
	return npc

## Estudiantes que esperan el autobús en la banca y la banqueta (solo mientras el servicio está activo).
func _esperando() -> void:
	for i in int(cfg["suben"]):
		var pos := Vector3(x_parada + 0.5 + i * 0.9, 0.0, float(cfg["z"]) + 0.2)
		var npc := _nuevo_npc(pos)
		npc.rotation.y = 0.0     # miran hacia el Periférico (+z)
		pasajeros.append({"npc": npc, "ruta": [] as Array[Vector3], "tipo": "espera", "hecho": false})
	_actualizar_espera()

func _actualizar_espera() -> void:
	for p in pasajeros:
		if p["tipo"] == "espera" and not p["hecho"]:
			(p["npc"] as Node3D).visible = _activa()

## Empieza una llegada del autobús (el ciclo normal la dispara solo; las pruebas la llaman).
func forzar_llegada(desde_cerca := false) -> void:
	autobus.visible = true
	autobus.position = Vector3(x_parada - (14.0 if desde_cerca else 60.0), 0.0, float(cfg["carril_z"]))
	_v = float(cfg["velocidad"])
	estado = "llega"

func _soltar_pasajeros() -> void:
	var puerta_p := _pos_puerta()
	var torn := RegistroCampus.torniquetes()
	for i in int(cfg["bajan"]):
		var npc := _nuevo_npc(puerta_p + Vector3(float(i) * 0.5 - 0.5, 0.0, -0.4))
		var ruta: Array[Vector3] = [Vector3(puerta_p.x + 0.2 * float(i), 0.0, float(cfg["z"]) + 0.8), Vector3(torn.x + (float(i) - 1.0) * 1.1, 0.0, float(cfg["z"]) + 0.8), Vector3(torn.x + (float(i) - 1.0) * 0.9, 0.0, torn.z - 1.5)]
		pasajeros.append({"npc": npc, "ruta": ruta, "tipo": "baja", "hecho": false})
		bajaron += 1
	for p in pasajeros:   # los que esperaban se suben por la puerta
		if p["tipo"] == "espera" and not p["hecho"] and (p["npc"] as Node3D).visible:
			var ruta2: Array[Vector3] = [Vector3(_pos_puerta().x, 0.0, float(cfg["z"]) + 0.8), puerta_p]
			p["ruta"] = ruta2
			p["tipo"] = "sube"

func _mover_pasajeros(delta: float) -> void:
	for p in pasajeros:
		if p["hecho"] or p["tipo"] == "espera":
			continue
		var npc: AvatarNPC = p["npc"]
		var ruta: Array = p["ruta"]
		if ruta.is_empty():
			continue
		var meta: Vector3 = ruta[0]
		var d := Vector3(meta.x - npc.position.x, 0.0, meta.z - npc.position.z)
		if d.length() < 0.25:
			ruta.pop_front()
			if ruta.is_empty():
				p["hecho"] = true
				npc.visible = false
				if p["tipo"] == "baja":
					entraron += 1
				else:
					subieron += 1
			continue
		npc.position += d.normalized() * 1.5 * delta
		npc.rotation.y = lerp_angle(npc.rotation.y, atan2(-d.x, -d.z), clampf(delta * 8.0, 0.0, 1.0))
		npc.animar(delta, 1.5)

func _process(delta: float) -> void:
	if location.player == null:
		return
	_mover_pasajeros(delta)
	var carril := float(cfg["carril_z"])
	match estado:
		"espera":
			if autobus.visible:
				autobus.visible = false
				_actualizar_motor(0.0)
			_t_prox -= delta
			if _t_prox <= 0.0:
				if _activa() and absf(location.player.global_position.x - x_parada) < 300.0:
					forzar_llegada()
				else:
					_t_prox = 5.0
		"llega":
			var falta := x_parada - autobus.position.x
			_v = clampf(falta * 0.55, 1.2, float(cfg["velocidad"]))
			autobus.position.x += _v * delta
			_actualizar_motor(_v)
			if autobus.position.x >= x_parada - 0.05:
				autobus.position.x = x_parada
				estado = "parada"
				_t_parada = float(cfg["parada_s"])
				frenadas += 1
				snd_freno.play()                 # «psssh» al detenerse
				_sonido_puerta()                 # la puerta se abre
				_soltar_pasajeros()
		"parada":
			_t_parada -= delta
			_actualizar_motor(0.0)
			puerta.position.z = lerpf(puerta.position.z, -1.32 - 0.55, clampf(delta * 5.0, 0.0, 1.0))   # la puerta se desliza
			if _t_parada <= 0.0:
				estado = "sale"
				_v = 0.5
				_sonido_puerta()                 # la puerta se cierra
		"sale":
			_v = minf(_v + 3.2 * delta, float(cfg["velocidad"]))
			autobus.position.x += _v * delta
			_actualizar_motor(_v)
			puerta.position.z = lerpf(puerta.position.z, -1.32, clampf(delta * 5.0, 0.0, 1.0))
			if autobus.position.x > float(cfg["x_fin"]):
				estado = "espera"
				_t_prox = float(cfg["periodo_s"])
				paradas_completadas += 1
				autobus.visible = false
				_actualizar_motor(0.0)
				for p in pasajeros.duplicate():    # los que ya subieron o entraron desaparecen; llegan nuevos a esperar
					if p["hecho"]:
						(p["npc"] as Node).queue_free()
						pasajeros.erase(p)
				_esperando()
	autobus.position.z = carril
	_actualizar_espera()
