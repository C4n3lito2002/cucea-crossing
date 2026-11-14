class_name ScootersCampus
extends Node3D

## Ciclopuertos estilizados con scooters eléctricos: uno cerca de la entrada y otro junto al Ciberjardín / CERI, cada uno con 6 espacios
## (4 scooters y 2 libres). "[E] Subir al scooter", "[E] Bajar del scooter" y "[E] Estacionar Scooter" (en un espacio libre del
## ciclopuerto: sonido de anclaje e indicador verde de carga). Sobre el scooter el jugador acelera con suavidad (W/S), gira con A/D y el
## mouse, se inclina al virar, tiene el faro de noche y va más rápido que caminando. Regla de campus: en las arcadas/galerías techadas de
## las barras, en escaleras y balcones, al sentarse o al entrar a un interior se baja solo ("Zona peatonal"). Un scooter abandonado fuera
## del ciclopuerto (más de TIEMPO_ABANDONO s o al cambiar de día) vuelve solo a su ciclopuerto. Dos estudiantes NPC circulan en scooter
## por los andadores principales (nunca por arcadas, escaleras ni el acceso con torniquetes), rodeando al jugador.

const TIEMPO_ABANDONO := 120.0
const N_SLOTS := 6
const N_RIDERS := 2

var location: Location
var scooters: Array[Node3D] = []
var ciclos: Array[Dictionary] = []     # {nombre, centro, slots: [{pos, ocupado, zona}]}
var montado := false
var actual: Node3D
var peatonales: Array[Rect2] = []     # arcadas y galerías techadas de las barras (planta baja)
var tiempo_abandono := TIEMPO_ABANDONO
var riders: Array[Dictionary] = []
var _t_montado := 0.0
var _zumbido: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _aristas_rider: Array[Dictionary] = []
var _grafo: GrafoCampus

func _ready() -> void:
	_rng.randomize()
	var lay := CampusReal.layout()
	var espina_galeria: float = lay["tipologia_modulo"]["galeria_espina_m"]
	for fila in ["oeste", "este"]:
		var z0 := 1.0e9
		var z1 := -1.0e9
		var cara := 0.0
		for m in lay["modulos"]:
			if m["row"] == fila:
				z0 = minf(z0, float(m["z_center"]) - float(m["face_width_z_m"]) / 2.0)
				z1 = maxf(z1, float(m["z_center"]) + float(m["face_width_z_m"]) / 2.0 + 8.0)
				cara = float(m["x_max"]) if fila == "oeste" else float(m["x_min"])
		if fila == "oeste":
			peatonales.append(Rect2(Vector2(cara - espina_galeria - 0.3, z0), Vector2(espina_galeria + 0.9, z1 - z0)))
		else:
			peatonales.append(Rect2(Vector2(cara - 0.6, z0), Vector2(espina_galeria + 0.9, z1 - z0)))
	for c in RegistroCampus.ciclopuertos():
		_ciclopuerto(c["centro"], c["nombre"], ciclos.size())
	_zumbido = AudioStreamPlayer.new()
	_zumbido.stream = SonidoProcedural.zumbido()
	_zumbido.bus = "Efectos"
	_zumbido.volume_db = -80.0
	add_child(_zumbido)
	_zumbido.play()
	TimeManager.day_changed.connect(func(_d): devolver_abandonados(true))
	_grafo = GrafoCampus.compartido()
	for e in _grafo.bajas:
		var a := String(e["a"])
		var b := String(e["b"])
		var vetado := false
		for id in [a, b]:
			if id.begins_with("ar_") or id.begins_with("F_") or id == "entrada":
				vetado = true
		if not vetado:
			_aristas_rider.append(e)
	for i in N_RIDERS:
		if RegistroCampus.activo("repartidores_scooter"):
			_crear_rider()

func _emisiva(nombre: String, pos: Vector3, size: Vector3, color: Color, energia: float) -> Node3D:
	var b := location.box(nombre, pos, size, color, false)
	for h in b.get_children():
		if h is MeshInstance3D:
			var mat := (h as MeshInstance3D).material_override as StandardMaterial3D
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = energia
	return b

func _ciclopuerto(c: Vector3, titulo: String, idx: int) -> void:
	var teal := Color(0.1, 0.5, 0.52)
	for px in [-3.4, 3.4]:
		for pz in [-1.5, 1.5]:
			location.box("CicloPoste", c + Vector3(px, 1.5, pz), Vector3(0.14, 3.0, 0.14), Color(0.28, 0.3, 0.33), true)
	location.box("CicloTecho", c + Vector3(0, 3.05, 0), Vector3(7.4, 0.12, 3.6), teal, true)
	location.box("CicloLosa", c + Vector3(0, 0.03, 0), Vector3(7.2, 0.06, 3.2), Color(0.55, 0.57, 0.6), false)
	_emisiva("CicloFranja", c + Vector3(0, 2.95, 1.82), Vector3(7.4, 0.1, 0.06), Color(0.4, 0.95, 1.0), 2.0)
	var l := location.sign_text(titulo, c + Vector3(0, 2.5, 1.84), 0.0, 52, Color.WHITE)
	l.outline_modulate = Color(0.0, 0.1, 0.15)
	var ciclo := {"nombre": titulo, "centro": c, "slots": []}
	for k in N_SLOTS:
		var px := -3.0 + k * 1.2
		var pos := c + Vector3(px, 0.0, 0.1)
		location.box("CicloBarra", c + Vector3(px - 0.4, 0.35, -1.1), Vector3(0.04, 0.7, 0.04), Color(0.7, 0.72, 0.75), false)
		var slot := {"pos": pos, "ocupado": null, "zona": null}
		# zona "Estacionar Scooter": solo activa con un scooter montado y el espacio libre
		var z := InteractionZone.new()
		z.name = "ZonaEstacionar"
		z.prompt_text = "Estacionar Scooter"
		z.zone_size = Vector3(1.3, 2.0, 2.0)
		z.position = pos + Vector3(0, 0.9, 0.3)
		z.enabled = false
		location.add_child(z)
		z.interacted.connect(func(_p): estacionar(slot))
		slot["zona"] = z
		ciclo["slots"].append(slot)
		if k < 4:
			var s := _crear_scooter(pos, 0.0)
			s.set_meta("ciclo", idx)
			s.set_meta("slot_casa", k)
			_anclar(s, slot, false)
	ciclos.append(ciclo)

## Construye las piezas del scooter en `s` (origen en el piso, el frente apunta a -z).
func _construir_modelo(s: Node3D) -> void:
	var oscuro := Color(0.14, 0.15, 0.19)
	_parte(s, "Plataforma", Vector3(0, 0.16, 0.05), Vector3(0.26, 0.06, 0.95), oscuro)
	_parte(s, "Bateria", Vector3(0, 0.1, 0.1), Vector3(0.2, 0.08, 0.4), Color(0.1, 0.5, 0.55))
	_parte(s, "Columna", Vector3(0, 0.62, -0.4), Vector3(0.05, 0.95, 0.05), Color(0.72, 0.74, 0.78))
	_parte(s, "Manubrio", Vector3(0, 1.08, -0.4), Vector3(0.52, 0.04, 0.04), oscuro)
	_parte(s, "FaroModelo", Vector3(0, 1.0, -0.45), Vector3(0.14, 0.09, 0.04), Color(1.0, 0.95, 0.8), 2.0)
	_parte(s, "LuzTrasera", Vector3(0, 0.22, 0.54), Vector3(0.12, 0.04, 0.03), Color(1.0, 0.2, 0.2), 2.0)
	_parte(s, "FranjaLateral", Vector3(0.14, 0.17, 0.05), Vector3(0.015, 0.04, 0.8), Color(0.3, 0.9, 1.0), 1.5)
	_parte(s, "FranjaLateral2", Vector3(-0.14, 0.17, 0.05), Vector3(0.015, 0.04, 0.8), Color(0.3, 0.9, 1.0), 1.5)
	_parte(s, "IndicadorCarga", Vector3(0, 0.5, -0.36), Vector3(0.05, 0.1, 0.02), Color(0.2, 1.0, 0.4), 0.0)
	for wz in [-0.4, 0.52]:
		var rueda := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.13
		cm.bottom_radius = 0.13
		cm.height = 0.07
		cm.radial_segments = 14
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.06, 0.06, 0.07)
		cm.material = mat
		rueda.mesh = cm
		rueda.position = Vector3(0, 0.13, wz)
		rueda.rotation_degrees.z = 90.0
		s.add_child(rueda)
	var faro := SpotLight3D.new()
	faro.name = "Faro"
	faro.position = Vector3(0, 1.0, -0.5)
	faro.rotation_degrees.x = -4.0
	faro.spot_range = 28.0
	faro.spot_angle = 38.0
	faro.light_energy = 4.0
	faro.light_color = Color(1.0, 0.95, 0.85)
	faro.visible = false
	s.add_child(faro)

## Espacio del ciclopuerto donde está anclado el scooter (null si está libre o en uso). (set_meta(…, null) borra la clave.)
func slot_de(s: Node3D) -> Variant:
	return s.get_meta("slot_actual") if s.has_meta("slot_actual") else null

func _crear_scooter(pos: Vector3, yaw: float) -> Node3D:
	var s := Node3D.new()
	s.name = "Scooter"
	s.position = pos
	s.rotation.y = yaw
	location.add_child(s)
	_construir_modelo(s)
	var z := InteractionZone.new()
	z.name = "ZonaScooter"
	z.prompt_text = "Subir al scooter"
	z.zone_size = Vector3(1.4, 2.0, 1.8)
	z.position = Vector3(0, 0.9, 0)
	s.add_child(z)
	z.interacted.connect(func(_p): montar(s))
	s.set_meta("zona", z)
	s.remove_meta("slot_actual")
	s.set_meta("abandono", 0.0)
	scooters.append(s)
	return s

func _parte(padre: Node3D, nombre: String, pos: Vector3, size: Vector3, color: Color, emision := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nombre
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.45
	if emision > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emision
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if size.length() < 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	padre.add_child(mi)

func _indicador(s: Node3D, carga: bool) -> void:
	var mi := s.get_node("IndicadorCarga") as MeshInstance3D
	var mat := (mi.mesh as BoxMesh).material as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission_energy_multiplier = 2.5 if carga else 0.0
	mat.albedo_color = Color(0.2, 1.0, 0.4) if carga else Color(0.25, 0.27, 0.3)

# ---------------------------------------------------------------- subir, bajar y estacionar

## Deja el scooter en el espacio `slot` (de pie, mirando al norte) con el indicador verde de carga.
func _anclar(s: Node3D, slot: Dictionary, con_sonido := true) -> void:
	if s.get_parent() != location:
		s.get_parent().remove_child(s)
		location.add_child(s)
	s.global_position = slot["pos"]
	s.rotation = Vector3.ZERO
	slot["ocupado"] = s
	s.set_meta("slot_actual", slot)
	s.set_meta("abandono", 0.0)
	(s.get_node("Faro") as SpotLight3D).visible = false
	_indicador(s, true)
	if con_sonido:
		var snd := AudioStreamPlayer3D.new()
		snd.stream = SonidoProcedural.bip()
		snd.bus = "Efectos"
		snd.volume_db = -12.0
		snd.unit_size = 4.0
		location.add_child(snd)
		snd.global_position = slot["pos"] + Vector3(0, 0.5, 0)
		snd.pitch_scale = 0.7        # "clac" de anclaje más grave que el bip del lector
		snd.play()
		snd.finished.connect(snd.queue_free)

func montar(s: Node3D) -> bool:
	var j = location.player
	if montado or j == null or j.sentado or Clima.interior:
		return false
	var slot = slot_de(s)
	if slot != null:
		slot["ocupado"] = null
	s.remove_meta("slot_actual")
	s.set_meta("abandono", 0.0)
	_indicador(s, false)
	actual = s
	montado = true
	_t_montado = 0.0
	for sc in scooters:
		(sc.get_meta("zona") as InteractionZone).enabled = false
	s.get_parent().remove_child(s)
	j.add_child(s)
	s.position = Vector3(0, -0.9, 0)
	s.rotation = Vector3.ZERO
	j.montado = true
	j.reiniciar_scooter()
	_actualizar_zonas_slots()
	GameUI.toast("🛴 Scooter: W/S aceleran · A/D giran · E baja · en un ciclopuerto: [E] Estacionar", 4.0)
	return true

func _soltar(pos: Vector3, yaw: float) -> void:
	var j = location.player
	j.remove_child(actual)
	location.add_child(actual)
	actual.global_position = pos
	actual.rotation = Vector3(0, yaw, 0)
	(actual.get_node("Faro") as SpotLight3D).visible = false
	actual.set_meta("abandono", 0.0)
	j.montado = false
	j.reiniciar_scooter()
	if j._avatar:
		j._avatar.rotation.z = 0.0
	montado = false
	for sc in scooters:
		(sc.get_meta("zona") as InteractionZone).enabled = true
	_zumbido.volume_db = -80.0
	_actualizar_zonas_slots()

func bajar(aviso := "") -> void:
	if not montado or actual == null:
		return
	var j = location.player
	var pos: Vector3 = j.global_position - Vector3(0, 0.9, 0)
	var yaw: float = j.rotation.y
	var lado := Vector3(cos(yaw), 0, -sin(yaw)) * 0.9
	_soltar(pos + lado, yaw)
	actual = null
	if aviso != "":
		GameUI.toast(aviso, 2.5)

## [E] Estacionar Scooter: el scooter se ancla en el espacio libre y el jugador se queda a su lado.
func estacionar(slot: Dictionary) -> bool:
	if not montado or actual == null or slot["ocupado"] != null:
		return false
	var j = location.player
	var s := actual
	var pos: Vector3 = slot["pos"]
	_soltar(pos, 0.0)
	actual = null
	j.global_position = pos + Vector3(0.0, 0.95, 1.2)
	j.velocity = Vector3.ZERO
	_anclar(s, slot)
	GameUI.toast("🔌 Scooter anclado · batería cargando", 2.5)
	return true

func _actualizar_zonas_slots() -> void:
	for c in ciclos:
		for sl in c["slots"]:
			(sl["zona"] as InteractionZone).enabled = montado and sl["ocupado"] == null

func ciclopuerto_cercano(pos: Vector3) -> int:
	for i in ciclos.size():
		var c: Vector3 = ciclos[i]["centro"]
		if Vector2(pos.x - c.x, pos.z - c.z).length() < 5.0:
			return i
	return -1

## Regresa un scooter abandonado a un espacio libre de su ciclopuerto (o de cualquiera si el suyo está lleno).
func devolver(s: Node3D) -> bool:
	if s == actual or slot_de(s) != null:
		return false
	var idx := int(s.get_meta("ciclo", 0))
	var orden: Array[int] = [idx]
	for i in ciclos.size():
		if i != idx:
			orden.append(i)
	for ci in orden:
		for sl in ciclos[ci]["slots"]:
			if sl["ocupado"] == null:
				_anclar(s, sl, false)
				return true
	return false

func devolver_abandonados(todos := false) -> int:
	var n := 0
	for s in scooters:
		if s != actual and slot_de(s) == null:
			if todos or float(s.get_meta("abandono", 0.0)) >= tiempo_abandono:
				if devolver(s):
					n += 1
	_actualizar_zonas_slots()
	return n

func en_zona_peatonal(pos: Vector3) -> bool:
	if pos.y > 2.2:          # escaleras y balcones
		return true
	var p := Vector2(pos.x, pos.z)
	for r in peatonales:
		if r.has_point(p):
			return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if montado and _t_montado > 0.4 and event.is_action_pressed("interact") and not GameUI.input_locked:
		var j = location.player
		# junto a un espacio libre del ciclopuerto, E estaciona (lo hace la zona); en otro lugar, baja
		var libre := false
		for c in ciclos:
			for sl in c["slots"]:
				if sl["ocupado"] == null and Vector2((sl["pos"] as Vector3).x - j.global_position.x, (sl["pos"] as Vector3).z - j.global_position.z).length() < 1.6:
					libre = true
		if not libre:
			bajar()
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	# scooters abandonados: cuentan el tiempo y regresan solos a su ciclopuerto
	var hubo := false
	for s in scooters:
		if s != actual and slot_de(s) == null:
			s.set_meta("abandono", float(s.get_meta("abandono", 0.0)) + delta)
			if float(s.get_meta("abandono", 0.0)) >= tiempo_abandono:
				hubo = true
	if hubo:
		devolver_abandonados()
	_mover_riders(delta)
	if not montado:
		return
	_t_montado += delta
	var j = location.player
	if j == null:
		return
	if Clima.interior or j.sentado:
		bajar()
		return
	if en_zona_peatonal(j.global_position):
		bajar("Zona peatonal: bájate del scooter")
		return
	actual.rotation.z = j.scooter_lean
	var v := absf(float(j.velocidad_scooter()))
	_zumbido.volume_db = -30.0 + minf(v, 11.0) * 0.9 if v > 0.2 else -80.0
	_zumbido.pitch_scale = 0.8 + v * 0.07
	var noche: bool = location.ciclo != null and (location.ciclo.luz_artificial > 0.3 or Clima.lluvia > 0.6)
	(actual.get_node("Faro") as SpotLight3D).visible = noche

# ---------------------------------------------------------------- estudiantes NPC en scooter

func _crear_rider() -> void:
	var raiz := Node3D.new()
	raiz.name = "ScooterNPC"
	add_child(raiz)
	var modelo := Node3D.new()
	raiz.add_child(modelo)
	_construir_modelo(modelo)
	_indicador(modelo, false)
	var npc := AvatarNPC.new()
	raiz.add_child(npc)
	npc.construir(Profile.aleatorio(_rng), _rng.randf() < 0.7, false)
	npc.position = Vector3(0, 0.2, 0.05)
	npc.pose_scooter()
	npc.colision(false)
	var r := {"raiz": raiz, "modelo": modelo, "npc": npc, "desde": "", "hasta": "", "recorrido": 0.0, "largo": 1.0, "dir": Vector3(0, 0, -1),
		"carril": 0.0, "lim": 1.0, "vel": 4.5, "vel_actual": 0.0, "yaw": 0.0, "activo": false, "lean": 0.0}
	riders.append(r)
	raiz.visible = false

func _activar_rider(r: Dictionary, cerca_de: Vector3) -> void:
	if _aristas_rider.is_empty():
		return
	var elegida: Dictionary = {}
	var s_el := 0.0
	for intento in 14:
		var e: Dictionary = _aristas_rider[_rng.randi() % _aristas_rider.size()]
		var pa: Vector3 = _grafo.nodos[e["a"]]
		var pb: Vector3 = _grafo.nodos[e["b"]]
		if pa.distance_to(pb) < 8.0:
			continue
		var s := _rng.randf() * pa.distance_to(pb)
		var d := (pa + (pb - pa).normalized() * s).distance_to(cerca_de)
		if elegida.is_empty() or (d > 40.0 and d < 150.0):
			elegida = e
			s_el = s
		if d > 40.0 and d < 150.0:
			break
	if elegida.is_empty():
		return
	r["desde"] = elegida["a"]
	r["hasta"] = elegida["b"]
	_tramo_rider(r, elegida, s_el)
	r["vel"] = _rng.randf_range(4.0, 5.2)
	r["activo"] = true
	r["vel_actual"] = r["vel"]
	_colocar_rider(r, 1.0)

func _tramo_rider(r: Dictionary, e: Dictionary, s: float) -> void:
	var pa: Vector3 = _grafo.nodos[e["a"]]
	var pb: Vector3 = _grafo.nodos[e["b"]]
	r["largo"] = pa.distance_to(pb)
	r["recorrido"] = s
	var dir := (pb - pa).normalized()
	r["dir"] = dir
	r["lim"] = clampf(float(e["ancho"]) / 2.0 - 1.6, 0.3, 3.2)
	r["carril"] = _rng.randf_range(-float(r["lim"]), float(r["lim"]))
	r["yaw"] = atan2(-dir.x, -dir.z)

func _colocar_rider(r: Dictionary, suavidad: float) -> void:
	var pa: Vector3 = _grafo.nodos[r["desde"]]
	var dir: Vector3 = r["dir"]
	var perp := Vector3(-dir.z, 0, dir.x).normalized()
	var pos: Vector3 = pa + dir * float(r["recorrido"]) + perp * float(r["carril"])
	var raiz := r["raiz"] as Node3D
	raiz.global_position = pos if suavidad >= 1.0 else raiz.global_position.lerp(pos, clampf(suavidad, 0.0, 1.0))
	var yaw: float = r["yaw"]
	raiz.rotation.y = yaw if suavidad >= 1.0 else lerp_angle(raiz.rotation.y, yaw, clampf(suavidad, 0.0, 1.0))
	(r["modelo"] as Node3D).rotation.z = r["lean"]
	(r["npc"] as AvatarNPC).rotation.z = r["lean"]

func _mover_riders(delta: float) -> void:
	if location.player == null or Clima.interior:
		return
	var h := TimeManager.hour
	var lluvia := Clima.estado == "lluvia" or Clima.estado == "tormenta"
	var activos := h >= 7.0 and h < 21.0 and not lluvia
	var pj: Vector3 = location.player.global_position
	for r in riders:
		(r["raiz"] as Node3D).visible = activos and r["activo"]
		if not activos:
			continue
		if not r["activo"]:
			_activar_rider(r, pj)
			continue
		var pos: Vector3 = (r["raiz"] as Node3D).global_position
		if pos.distance_to(pj) > 230.0:
			_activar_rider(r, pj)
			continue
		mover_rider(r, delta, pj)

## Avanza un estudiante en scooter; rodea al jugador que está adelante (se corre de carril y frena) y gira con inclinación.
func mover_rider(r: Dictionary, delta: float, pj: Vector3) -> void:
	var dir: Vector3 = r["dir"]
	var pos: Vector3 = (r["raiz"] as Node3D).global_position
	var al_j := pj - pos
	al_j.y = 0.0
	var objetivo: float = r["vel"]
	var perp := Vector3(-dir.z, 0, dir.x).normalized()
	var adelante := al_j.dot(dir)
	if adelante > 0.0 and adelante < 9.0 and absf(al_j.dot(perp)) < 2.2:
		var lat := al_j.dot(perp)
		var lim: float = r["lim"]
		var meta := -signf(lat) * lim if absf(lat) > 0.05 else lim
		r["carril"] = move_toward(float(r["carril"]), meta, delta * 3.0)
		objetivo = minf(objetivo, 1.5 + adelante * 0.35)
	r["vel_actual"] = lerpf(float(r["vel_actual"]), objetivo, clampf(delta * 3.0, 0.0, 1.0))
	r["recorrido"] += float(r["vel_actual"]) * delta
	var yaw_antes: float = r["yaw"]
	if float(r["recorrido"]) >= float(r["largo"]):
		_siguiente_rider(r)
	var giro := wrapf(float(r["yaw"]) - yaw_antes, -PI, PI) / maxf(delta, 0.0001)
	r["lean"] = lerpf(float(r["lean"]), clampf(-giro * 0.1, -0.3, 0.3), clampf(delta * 5.0, 0.0, 1.0))
	_colocar_rider(r, clampf(delta * 8.0, 0.0, 1.0))

func _siguiente_rider(r: Dictionary) -> void:
	var anterior: String = r["desde"]
	var aqui: String = r["hasta"]
	var opciones: Array = []
	for e in _grafo.vecinos[aqui]:
		var ok := false
		for v in _aristas_rider:
			if (v["a"] == e["a"] and v["b"] == e["b"]) or (v["a"] == e["b"] and v["b"] == e["a"]):
				ok = true
		if ok and e["b"] != anterior:
			opciones.append(e)
	if opciones.is_empty():
		for e in _grafo.vecinos[aqui]:
			for v in _aristas_rider:
				if (v["a"] == e["a"] and v["b"] == e["b"]) or (v["a"] == e["b"] and v["b"] == e["a"]):
					opciones.append(e)
					break
	if opciones.is_empty():
		r["activo"] = false
		return
	var e: Dictionary = opciones[_rng.randi() % opciones.size()]
	r["desde"] = e["a"]
	r["hasta"] = e["b"]
	_tramo_rider(r, e, 0.0)
