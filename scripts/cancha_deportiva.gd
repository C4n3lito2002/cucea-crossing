class_name CanchaDeportiva
extends Node3D

## Cancha multiusos de basquetbol/voleibol (registro: campus_registro.json › cancha_deportiva, sobre la cancha «Basquetbol» del layout): líneas
## pintadas, tableros con aro y red en los dos extremos, red de voleibol, postes con luz de noche y un balón junto a la banca.
## [E] Practicar tiro: cámara detrás del balón, trayectoria en parábola visible; A/D giran, W/S cambian el ángulo y ESPACIO (mantener) carga
## la fuerza. Se tira al soltar. Tres encestes dan Puntos Lince y suman actividad deportiva al Kardex.

const G := 9.8
const ALTURA_ARO := 3.05
const RADIO_ARO := 0.23
const TOLERANCIA := 0.05
const ANG_MIN := 25.0
const ANG_MAX := 72.0

var location: Location
var cfg: Dictionary
var centro := Vector3.ZERO
var balon: MeshInstance3D
var zona: InteractionZone
var aros: Array[Vector3] = []           # centro de cada aro (mundo)
var apuntando := false
var encestados := 0
var intentos := 0
var series_premiadas := 0
var ultimo_resultado := ""              # "enceste" | "fallo"
var yaw := 0.0
var angulo := 52.0
var fuerza := 0.0
var cargando := false
var volando := false
var _spot := Vector3.ZERO
var _origen := Vector3.ZERO
var _puntos: Array[Vector3] = []
var _t_vuelo := 0.0
var _anim: Array[Vector3] = []
var _anim_res := false
var _cam: Camera3D
var _ui: CanvasLayer
var _etq: Label
var _barra: ProgressBar
var _marcas: Array[MeshInstance3D] = []
var _luces: Array[StandardMaterial3D] = []

func _ready() -> void:
	if not RegistroCampus.activo("cancha"):
		set_process(false)
		set_process_input(false)
		return
	cfg = RegistroCampus.cancha_deportiva()
	centro = Vector3(float(cfg["x"]), 0.0, float(cfg["z"]))
	position = Vector3.ZERO
	for nom in ["tiro_izq", "tiro_der", "tiro_arriba", "tiro_abajo", "tiro_fuerza"]:
		if not InputMap.has_action(nom):
			InputMap.add_action(nom)
	var teclas := {"tiro_izq": [KEY_A, KEY_LEFT], "tiro_der": [KEY_D, KEY_RIGHT], "tiro_arriba": [KEY_W, KEY_UP], "tiro_abajo": [KEY_S, KEY_DOWN], "tiro_fuerza": [KEY_SPACE]}
	for nom in teclas:
		for kc in teclas[nom]:
			var ev := InputEventKey.new()
			ev.physical_keycode = kc
			if not InputMap.action_has_event(nom, ev):
				InputMap.action_add_event(nom, ev)
	var raiz := Node3D.new()
	raiz.name = "Cancha"
	add_child(raiz)
	_construir(raiz)
	DistanciaLOD.detalle(raiz, DistanciaLOD.MOBILIARIO)
	_spot = centro + Vector3(float(cfg["balon"]["dx"]), 0.0, float(cfg["balon"]["dz"]))
	_origen = _spot + Vector3(0, 1.75, 0)
	yaw = _yaw_hacia(_aro_cercano())
	balon = _esfera(self, "Balon", _spot + Vector3(0, 0.13, 0), 0.12, Color(0.92, 0.45, 0.12))
	zona = InteractionZone.new()
	zona.name = "ZonaTiro"
	zona.prompt_text = "Practicar tiro"
	zona.zone_size = Vector3(2.4, 2.2, 2.4)
	zona.position = _spot + Vector3(0, 1.0, 0)
	add_child(zona)
	zona.interacted.connect(func(_p): entrar_tiro())
	_construir_ui()

func _caja(padre: Node3D, nombre: String, pos: Vector3, size: Vector3, color: Color, emision := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nombre
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	if emision > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emision
		_luces.append(mat)
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)
	return mi

func _esfera(padre: Node3D, nombre: String, pos: Vector3, r: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nombre
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.55
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	padre.add_child(mi)
	return mi

func _construir(raiz: Node3D) -> void:
	var w := float(cfg["ancho"])
	var l := float(cfg["largo"])
	var y := 0.075
	var blanco := Color(0.96, 0.96, 0.94)
	var cx := centro.x
	var cz := centro.z
	# superficie y líneas pintadas
	_caja(raiz, "Pintura", Vector3(cx, 0.062, cz), Vector3(w - 0.6, 0.012, l - 0.6), Color(0.78, 0.36, 0.22))
	for lado in [-1.0, 1.0]:
		_caja(raiz, "LineaLarga", Vector3(cx + lado * (w / 2.0 - 0.6), y, cz), Vector3(0.1, 0.012, l - 0.6), blanco)
		_caja(raiz, "LineaFondo", Vector3(cx, y, cz + lado * (l / 2.0 - 0.6)), Vector3(w - 0.5, 0.012, 0.1), blanco)
		# zona restringida (pintura) y línea de tiros libres
		_caja(raiz, "Pintada", Vector3(cx, 0.068, cz + lado * (l / 2.0 - 0.6 - 2.9)), Vector3(4.9, 0.012, 5.8), Color(0.2, 0.4, 0.72))
		_caja(raiz, "TiroLibre", Vector3(cx, y, cz + lado * (l / 2.0 - 0.6 - 5.8)), Vector3(4.9, 0.012, 0.1), blanco)
	_caja(raiz, "LineaMedia", Vector3(cx, y, cz), Vector3(w - 0.5, 0.012, 0.1), blanco)
	var anillo := MeshInstance3D.new()
	anillo.name = "CirculoCentral"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.75
	tm.outer_radius = 1.85
	tm.rings = 24
	tm.ring_segments = 4
	var matc := StandardMaterial3D.new()
	matc.albedo_color = blanco
	tm.material = matc
	anillo.mesh = tm
	anillo.scale = Vector3(1.0, 0.05, 1.0)
	anillo.position = Vector3(cx, y, cz)
	anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(anillo)
	# red de voleibol (poste y malla a lo ancho, bajo la línea media: multiusos)
	for lado in [-1.0, 1.0]:
		_caja(raiz, "PosteVoley", Vector3(cx + lado * (w / 2.0 - 0.2), 1.1, cz), Vector3(0.07, 2.2, 0.07), Color(0.6, 0.62, 0.66))
	var malla := _caja(raiz, "MallaVoley", Vector3(cx, 2.0, cz), Vector3(w - 0.5, 0.9, 0.02), Color(0.92, 0.92, 0.95))
	(malla.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	(malla.material_override as StandardMaterial3D).albedo_color.a = 0.28
	_caja(raiz, "CintaVoley", Vector3(cx, 2.46, cz), Vector3(w - 0.5, 0.07, 0.03), blanco)
	# tableros y aros
	for lado in [-1.0, 1.0]:
		var zt: float = cz + lado * (l / 2.0 - 1.0)
		_caja(raiz, "PosteTablero", Vector3(cx, 1.75, zt + lado * 0.5), Vector3(0.16, 3.5, 0.16), Color(0.3, 0.32, 0.36))
		_caja(raiz, "BrazoTablero", Vector3(cx, 3.0, zt + lado * 0.25), Vector3(0.12, 0.12, 0.6), Color(0.3, 0.32, 0.36))
		var tab := _caja(raiz, "Tablero", Vector3(cx, 3.35, zt), Vector3(1.8, 1.05, 0.06), Color(0.95, 0.97, 1.0))
		(tab.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		(tab.material_override as StandardMaterial3D).albedo_color.a = 0.78
		_caja(raiz, "RecuadroTablero", Vector3(cx, 3.2, zt - lado * 0.04), Vector3(0.6, 0.45, 0.02), Color(0.9, 0.3, 0.2))
		var hz: float = zt - lado * 0.42     # el aro sale 0.42 m del tablero hacia la cancha
		var aro := MeshInstance3D.new()
		aro.name = "Aro"
		var ta := TorusMesh.new()
		ta.inner_radius = RADIO_ARO - 0.02
		ta.outer_radius = RADIO_ARO + 0.02
		ta.rings = 20
		ta.ring_segments = 6
		var mata := StandardMaterial3D.new()
		mata.albedo_color = Color(0.95, 0.35, 0.1)
		ta.material = mata
		aro.mesh = ta
		aro.position = Vector3(cx, ALTURA_ARO, hz)
		aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(aro)
		var red := MeshInstance3D.new()
		red.name = "Red"
		var cm := CylinderMesh.new()
		cm.top_radius = RADIO_ARO
		cm.bottom_radius = RADIO_ARO * 0.55
		cm.height = 0.42
		cm.radial_segments = 10
		cm.rings = 2
		cm.cap_top = false
		cm.cap_bottom = false
		var matr := StandardMaterial3D.new()
		matr.albedo_color = Color(1, 1, 1, 0.35)
		matr.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		matr.cull_mode = BaseMaterial3D.CULL_DISABLED
		cm.material = matr
		red.mesh = cm
		red.position = Vector3(cx, ALTURA_ARO - 0.22, hz)
		red.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(red)
		aros.append(Vector3(cx, ALTURA_ARO, hz))
	# postes de luz en las esquinas (encienden de noche)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = cx + sx * (w / 2.0 + 0.8)
			var pz: float = cz + sz * (l / 2.0 - 3.0)
			_caja(raiz, "PosteLuz", Vector3(px, 3.5, pz), Vector3(0.14, 7.0, 0.14), Color(0.35, 0.37, 0.4))
			_caja(raiz, "FocoLuz", Vector3(px - sx * 0.35, 7.0, pz), Vector3(0.7, 0.12, 0.4), Color(1.0, 0.95, 0.8), 2.0)
			var luz := OmniLight3D.new()
			luz.position = Vector3(px - sx * 0.5, 6.6, pz)
			luz.light_color = Color(1.0, 0.95, 0.85)
			luz.omni_range = 16.0
			luz.light_energy = 0.0
			luz.visible = false
			raiz.add_child(luz)
			if location.ciclo:
				location.ciclo.farolas.append(luz)
	# banca junto al balón
	_caja(raiz, "BancaCancha", Vector3(cx + float(cfg["balon"]["dx"]) + 1.6, 0.25, cz + float(cfg["balon"]["dz"]) + 1.0), Vector3(1.8, 0.5, 0.4), Color(0.45, 0.32, 0.2))
	if location.ciclo:
		for m in _luces:
			location.ciclo.registrar_emisivo(m, 2.0)
	_luces.clear()

# ---------------------------------------------------------------- UI y cámara

func _construir_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 44
	_ui.visible = false
	add_child(_ui)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.position = Vector2(-300, 20)
	panel.add_theme_stylebox_override("panel", UiStyle.panel())
	_ui.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	_etq = UiStyle.label("", 19, Color(1.0, 0.9, 0.6))
	_etq.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_etq)
	_barra = ProgressBar.new()
	_barra.custom_minimum_size = Vector2(560, 22)
	_barra.max_value = 1.0
	vb.add_child(_barra)
	vb.add_child(UiStyle.label("A / D girar · W / S ángulo · ESPACIO (mantén) fuerza y suelta para tirar · Esc salir", 14, Color(1, 1, 1, 0.6)))

func _actualizar_ui() -> void:
	_etq.text = "🏀 Encestados %d/%d · intentos %d · ángulo %d° · fuerza %d %%" % [encestados, int(cfg["tiros_para_premio"]), intentos, roundi(angulo), roundi(fuerza * 100.0)]
	_barra.value = fuerza

func _aro_cercano() -> Vector3:
	var mejor := aros[0]
	for a in aros:
		if a.distance_to(_spot) < mejor.distance_to(_spot):
			mejor = a
	return mejor

func _yaw_hacia(aro: Vector3) -> float:
	return atan2(aro.x - _spot.x, aro.z - _spot.z)

## [E] Practicar tiro: el jugador se coloca junto al balón y la cámara lo encuadra con el aro más cercano.
func entrar_tiro() -> bool:
	if apuntando or location.player == null or GameUI.input_locked:
		return false
	apuntando = true
	GameUI.guia_open = true
	var j = location.player
	j.global_position = _spot + Vector3(0, 0.95, 0)
	j.velocity = Vector3.ZERO
	var aro := _aro_cercano()
	yaw = _yaw_hacia(aro)
	j.rotation.y = yaw + PI
	_origen = _spot + Vector3(0, 1.75, 0)
	angulo = 52.0
	fuerza = 0.0
	cargando = false
	volando = false
	balon.position = _spot + Vector3(0, 0.13, 0)
	_cam = Camera3D.new()
	_cam.name = "CamaraTiro"
	_cam.fov = 58.0
	location.add_child(_cam)
	var h := Vector3(sin(yaw), 0, cos(yaw))
	var lado := Vector3(h.z, 0, -h.x)
	_cam.global_position = _origen - h * 3.4 + lado * 0.9 + Vector3(0, 1.3, 0)
	_cam.look_at(Vector3(aro.x, aro.y - 0.6, aro.z), Vector3.UP)
	_cam.current = true
	_ui.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_actualizar_ui()
	_actualizar_trayectoria()
	return true

func salir_tiro() -> void:
	if not apuntando:
		return
	apuntando = false
	volando = false
	cargando = false
	_ui.visible = false
	for m in _marcas:
		m.visible = false
	if _cam != null and is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	var j = location.player
	if j != null:
		j._update_camera()
	balon.position = _spot + Vector3(0, 0.13, 0)
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- física del tiro

## Fuerza (velocidad inicial en m/s) para que el tiro con ese ángulo caiga justo en el centro del aro más cercano.
func velocidad_ideal(ang_deg: float) -> float:
	var aro := _aro_cercano()
	var d := Vector2(aro.x - _origen.x, aro.z - _origen.z).length()
	var th := deg_to_rad(ang_deg)
	var dh := aro.y - _origen.y
	var den := 2.0 * cos(th) * cos(th) * (d * tan(th) - dh)
	return sqrt(G * d * d / den) if den > 0.01 else 0.0

const V_MAX := 14.0

func _vel_de_fuerza(f: float) -> float:
	return f * V_MAX

## Trayectoria (puntos cada 0.02 s) y si encesta: cruza la altura del aro descendiendo a ≤ RADIO_ARO − TOLERANCIA del centro.
func simular(yaw_r: float, ang_deg: float, v: float) -> Dictionary:
	var th := deg_to_rad(ang_deg)
	var h := Vector3(sin(yaw_r), 0, cos(yaw_r))
	var vel := h * (v * cos(th)) + Vector3.UP * (v * sin(th))
	var p := _origen
	var pts: Array[Vector3] = [p]
	var aro := _aro_cercano()
	var enc := false
	var t := 0.0
	while t < 4.0 and p.y > 0.12:
		var prev := p
		vel.y -= G * 0.02
		p += vel * 0.02
		t += 0.02
		pts.append(p)
		if vel.y < 0.0 and prev.y >= aro.y and p.y < aro.y and not enc:
			var f := (prev.y - aro.y) / maxf(prev.y - p.y, 0.0001)
			var cruce := prev.lerp(p, f)
			if Vector2(cruce.x - aro.x, cruce.z - aro.z).length() <= RADIO_ARO - TOLERANCIA:
				enc = true
	return {"puntos": pts, "enceste": enc}

func _actualizar_trayectoria() -> void:
	var r := simular(yaw, angulo, _vel_de_fuerza(maxf(fuerza, 0.05)) if cargando else _vel_de_fuerza(maxf(fuerza, 0.0)))
	_puntos = r["puntos"]
	while _marcas.size() < 28:
		var m := _esfera(self, "MarcaTiro", Vector3.ZERO, 0.045, Color(1.0, 0.9, 0.3))
		((m.mesh as SphereMesh).material as StandardMaterial3D).emission_enabled = true
		((m.mesh as SphereMesh).material as StandardMaterial3D).emission = Color(1.0, 0.85, 0.2)
		((m.mesh as SphereMesh).material as StandardMaterial3D).emission_energy_multiplier = 1.5
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_marcas.append(m)
	var paso := maxi(_puntos.size() / 28, 1)
	for i in _marcas.size():
		var idx := i * paso
		_marcas[i].visible = apuntando and not volando and idx < _puntos.size() and fuerza > 0.02
		if idx < _puntos.size():
			_marcas[i].global_position = _puntos[idx]

## Lanza el balón con yaw/ángulo/velocidad dados (la tecla ESPACIO llama a esto con la fuerza cargada). Devuelve true si encesta.
func tirar(yaw_r: float, ang_deg: float, v: float) -> bool:
	if volando:
		return false
	var r := simular(yaw_r, ang_deg, v)
	intentos += 1
	_anim = r["puntos"]
	_anim_res = bool(r["enceste"])
	_t_vuelo = 0.0
	volando = true
	for m in _marcas:
		m.visible = false
	return _anim_res

func _fin_tiro() -> void:
	volando = false
	ultimo_resultado = "enceste" if _anim_res else "fallo"
	if _anim_res:
		encestados += 1
		GameUI.toast("🏀 ¡Canasta! %d/%d" % [encestados, int(cfg["tiros_para_premio"])], 1.8)
		if encestados >= int(cfg["tiros_para_premio"]):
			encestados = 0
			series_premiadas += 1
			var k := Horario.kardex_completar(Horario.kardex_global)
			var pts := int(cfg["puntos"])
			k["puntos_lince"] = int(k["puntos_lince"]) + pts
			k["deporte"] = int(k["deporte"]) + 1
			k["extracurricular"] = int(k["extracurricular"]) + 1
			GameUI.toast("🏀 ¡3 canastas! +%d Puntos Lince · actividad deportiva" % pts, 3.5)
			Insignias.revisar()
	else:
		GameUI.toast("🏀 Fallaste: ajusta el ángulo o la fuerza", 1.6)
	balon.position = _spot + Vector3(0, 0.13, 0)
	fuerza = 0.0
	if apuntando:
		_actualizar_ui()

func _process(delta: float) -> void:
	if volando:
		_t_vuelo += delta
		var idx := int(_t_vuelo / 0.02)
		if idx >= _anim.size() - 1:
			_fin_tiro()
		else:
			balon.global_position = _anim[idx]
		return
	if not apuntando:
		return
	var cambio := false
	var girar := Input.get_axis("tiro_izq", "tiro_der")
	if girar != 0.0:
		yaw -= girar * 0.6 * delta
		cambio = true
	var inclinar := Input.get_axis("tiro_abajo", "tiro_arriba")
	if inclinar != 0.0:
		angulo = clampf(angulo + inclinar * 30.0 * delta, ANG_MIN, ANG_MAX)
		cambio = true
	if Input.is_action_pressed("tiro_fuerza"):
		cargando = true
		fuerza = minf(fuerza + delta / 1.6, 1.0)
		cambio = true
	elif cargando:
		cargando = false
		tirar(yaw, angulo, _vel_de_fuerza(fuerza))
		return
	if cambio:
		var j = location.player
		if j != null:
			j.rotation.y = yaw + PI
		_actualizar_ui()
		_actualizar_trayectoria()

func _input(event: InputEvent) -> void:
	if apuntando and event.is_action_pressed("ui_cancel"):
		salir_tiro()
		get_viewport().set_input_as_handled()
