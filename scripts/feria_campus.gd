class_name FeriaCampus
extends Node3D

## Feria / exposición universitaria en el cruce central del andador (registro: campus_registro.json › feria): dos filas de stands
## estilizados (carpas de colores, mesa con mantel, cartel del proyecto, laptop encendida) a los lados del andador —nunca encima de él—
## con estudiantes visitándolos. Solo existe de martes a jueves de 10:00 a 17:00 (fuera de ese horario se oculta, sin colisión ni zonas).
## "[E] Ver proyecto" muestra una tarjeta del proyecto y suma participación extracurricular al Kardex (una vez por proyecto y día).

var location: Location
var activa := false
var stands: Array[Dictionary] = []     # {raiz, zona, proyecto, cuerpos, idx}
var visitantes: Array[AvatarNPC] = []
var visitados: Dictionary = {}          # "dia_idx" -> true
var proyectos_vistos := 0
var _raiz: Node3D
var _tarjeta: PanelContainer
var _t_tarjeta: Label
var _t_equipo: Label
var _t_texto: Label
var _t_nota: Label
var tarjeta_abierta := false
var _t := 0.0
const COLORES := [Color(0.9, 0.35, 0.3), Color(0.25, 0.6, 0.9), Color(0.95, 0.75, 0.2), Color(0.35, 0.75, 0.45), Color(0.7, 0.4, 0.85)]

func _ready() -> void:
	if not RegistroCampus.activo("feria"):
		set_process(false)
		set_process_input(false)
		return
	var cfg := RegistroCampus.feria()
	_raiz = Node3D.new()
	_raiz.name = "Feria"
	add_child(_raiz)
	var n := int(cfg["stands_por_lado"])
	var proyectos: Array = cfg["proyectos"]
	var x0 := float(cfg["x_ini"])
	var x1 := float(cfg["x_fin"])
	var paso := (x1 - x0) / maxf(float(n - 1), 1.0)
	var idx := 0
	for lado in [0, 1]:
		var z := float(cfg["z_norte"]) if lado == 0 else float(cfg["z_sur"])
		var yaw := 0.0 if lado == 0 else 180.0      # el frente (+z local) mira hacia el andador
		for i in n:
			_stand(Vector3(x0 + i * paso, 0.0, z), yaw, proyectos[idx % proyectos.size()], idx)
			idx += 1
	_visitantes(cfg, paso)
	_construir_tarjeta()
	_actualizar(true)

func _caja(padre: Node3D, nombre: String, pos: Vector3, size: Vector3, color: Color, colision := false) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = nombre
	cuerpo.position = pos
	padre.add_child(cuerpo)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mi.material_override = mat
	cuerpo.add_child(mi)
	if colision:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cuerpo.add_child(cs)
	else:
		cuerpo.collision_layer = 0
	return cuerpo

func _stand(pos: Vector3, yaw: float, proyecto: Dictionary, idx: int) -> void:
	var raiz := Node3D.new()
	raiz.name = "Stand%d" % idx
	raiz.position = pos
	raiz.rotation_degrees.y = yaw
	_raiz.add_child(raiz)
	var col: Color = COLORES[idx % COLORES.size()]
	var cuerpos: Array = []
	for px in [-1.4, 1.4]:
		for pz in [-1.1, 1.1]:
			cuerpos.append(_caja(raiz, "PosteCarpa", Vector3(px, 1.2, pz), Vector3(0.08, 2.4, 0.08), Color(0.8, 0.8, 0.82), true))
	# techo a dos aguas con franjas de color y blanco
	for k in 4:
		var rojo := k % 2 == 0
		var techo := _caja(raiz, "TechoCarpa", Vector3(-1.05 + k * 0.7, 2.55, 0), Vector3(0.7, 0.06, 2.6), col if rojo else Color(0.96, 0.96, 0.94))
		techo.rotation_degrees.z = 0.0
	_caja(raiz, "FaldonCarpa", Vector3(0, 2.3, 1.25), Vector3(3.0, 0.3, 0.05), col)
	# mesa con mantel, laptop y cajas del proyecto
	cuerpos.append(_caja(raiz, "MesaStand", Vector3(0, 0.45, 0.55), Vector3(2.2, 0.9, 0.8), col.lightened(0.55), true))
	_caja(raiz, "Laptop", Vector3(-0.5, 0.98, 0.5), Vector3(0.38, 0.03, 0.26), Color(0.15, 0.15, 0.18))
	var pantalla := _caja(raiz, "LaptopPantalla", Vector3(-0.5, 1.1, 0.38), Vector3(0.38, 0.26, 0.02), Color(0.3, 0.8, 1.0))
	var mat := (pantalla.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.8, 1.0)
	mat.emission_energy_multiplier = 1.4
	_caja(raiz, "CajaProyecto", Vector3(0.45, 1.0, 0.55), Vector3(0.32, 0.22, 0.28), col.darkened(0.1))
	_caja(raiz, "CajaProyecto2", Vector3(0.85, 0.98, 0.5), Vector3(0.2, 0.18, 0.2), Color(0.95, 0.95, 0.9))
	# folletos sobre el mantel (3 hojitas)
	for k in 3:
		var fol := _caja(raiz, "Folleto", Vector3(0.05 + k * 0.17, 0.915, 0.78 - k * 0.04), Vector3(0.14, 0.012, 0.2), Color.from_hsv(float(idx * 3 + k) * 0.13, 0.35, 0.97))
		fol.name = "Folleto_%d" % k
		fol.rotation_degrees.y = -14.0 + k * 11.0
		DistanciaLOD.detalle(fol, DistanciaLOD.FOLLETOS)
	for nom in ["Laptop", "LaptopPantalla", "CajaProyecto", "CajaProyecto2"]:
		DistanciaLOD.detalle(raiz.get_node(nom), DistanciaLOD.DETALLE_MENUDO)
	# cartel del proyecto (al fondo del stand)
	_caja(raiz, "CartelFondo", Vector3(0, 1.55, -1.05), Vector3(2.5, 1.2, 0.05), Color(0.97, 0.97, 0.95))
	_caja(raiz, "CartelBanda", Vector3(0, 2.05, -1.02), Vector3(2.5, 0.2, 0.03), col)
	var et := Label3D.new()
	et.text = String(proyecto["titulo"])
	et.font_size = 46
	et.pixel_size = 0.0042
	et.modulate = Color(0.1, 0.1, 0.14)
	et.outline_size = 2
	et.position = Vector3(0, 1.5, -1.0)
	et.rotation_degrees.y = 0.0
	et.rotation.y = 0.0
	raiz.add_child(et)
	var eq := Label3D.new()
	eq.text = String(proyecto["equipo"])
	eq.font_size = 30
	eq.pixel_size = 0.0035
	eq.modulate = Color(0.3, 0.3, 0.38)
	eq.outline_size = 0
	eq.position = Vector3(0, 1.12, -1.0)
	raiz.add_child(eq)
	var z := InteractionZone.new()
	z.name = "ZonaVerProyecto"
	z.prompt_text = "Ver proyecto"
	z.zone_size = Vector3(2.8, 2.2, 3.6)    # llega hasta el borde del andador
	z.position = Vector3(0, 1.0, 2.6)
	raiz.add_child(z)
	z.interacted.connect(func(_p): ver_proyecto(idx))
	stands.append({"raiz": raiz, "zona": z, "proyecto": proyecto, "cuerpos": cuerpos, "idx": idx, "yaw": yaw})

func _visitantes(cfg: Dictionary, paso: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010
	for s in stands:
		if rng.randf() < 0.65:
			var raiz: Node3D = s["raiz"]
			for k in rng.randi_range(1, 2):
				var npc := AvatarNPC.new()
				npc.name = "Visitante"
				_raiz.add_child(npc)
				npc.construir(Profile.aleatorio(rng), rng.randf() < 0.7, false)
				var frente := raiz.global_transform.basis.z
				npc.position = raiz.position + frente * (2.5 + k * 0.4) + raiz.global_transform.basis.x * (-0.6 + k * 1.1 + rng.randf_range(-0.2, 0.2))
				npc.rotation.y = atan2(frente.x, frente.z)   # mira al stand (hacia -frente)
				npc.colision(true)
				visitantes.append(npc)

func _construir_tarjeta() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 40
	add_child(cl)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(centro)
	_tarjeta = PanelContainer.new()
	var sb := UiStyle.panel()
	sb.bg_color = Color(0.97, 0.96, 0.92)
	sb.border_color = Color(0.9, 0.55, 0.2)
	sb.set_border_width_all(3)
	_tarjeta.add_theme_stylebox_override("panel", sb)
	_tarjeta.visible = false
	centro.add_child(_tarjeta)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.custom_minimum_size = Vector2(460, 0)
	_tarjeta.add_child(vb)
	vb.add_child(UiStyle.label("FERIA UNIVERSITARIA", 14, Color(0.7, 0.35, 0.1)))
	_t_tarjeta = UiStyle.label("", 26, Color(0.1, 0.1, 0.16))
	_t_tarjeta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_t_tarjeta)
	_t_equipo = UiStyle.label("", 16, Color(0.3, 0.3, 0.4))
	vb.add_child(_t_equipo)
	_t_texto = UiStyle.label("", 18, Color(0.15, 0.15, 0.2))
	_t_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_t_texto)
	_t_nota = UiStyle.label("", 15, Color(0.2, 0.5, 0.25))
	vb.add_child(_t_nota)
	var b := UiStyle.button("Cerrar (E / Esc)", 200)
	b.pressed.connect(cerrar_tarjeta)
	vb.add_child(b)

## Muestra la tarjeta del proyecto del stand `idx` y suma participación extracurricular (una vez por proyecto y día). Devuelve false si la feria no está activa.
func ver_proyecto(idx: int) -> bool:
	if not activa or tarjeta_abierta or GameUI.input_locked:
		return false
	var p: Dictionary = stands[idx]["proyecto"]
	_t_tarjeta.text = String(p["titulo"])
	_t_equipo.text = "👥 " + String(p["equipo"])
	_t_texto.text = String(p["resumen"])
	var clave := "%d_%d" % [TimeManager.day_of_week, idx]
	if not visitados.has(clave):
		visitados[clave] = true
		proyectos_vistos += 1
		var k := Horario.kardex_completar(Horario.kardex_global)
		k["extracurricular"] = int(k["extracurricular"]) + 1
		k["puntos_lince"] = int(k["puntos_lince"]) + 3
		_t_nota.text = "✔ Participación extracurricular registrada · +3 Puntos Lince"
	else:
		_t_nota.text = "Ya registraste este proyecto hoy."
	_tarjeta.visible = true
	tarjeta_abierta = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return true

func cerrar_tarjeta() -> void:
	if not tarjeta_abierta:
		return
	tarjeta_abierta = false
	_tarjeta.visible = false
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if tarjeta_abierta and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
		cerrar_tarjeta()
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- horario

func esta_en_horario() -> bool:
	return RegistroCampus.evento_activo(RegistroCampus.feria(), TimeManager.day_of_week, TimeManager.hour)

func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 1.0
		_actualizar(false)

func _actualizar(forzar: bool) -> void:
	var debe := esta_en_horario()
	if debe == activa and not forzar:
		return
	activa = debe
	_raiz.visible = activa
	for s in stands:
		(s["zona"] as InteractionZone).enabled = activa
		for c in s["cuerpos"]:
			(c as StaticBody3D).collision_layer = 1 if activa else 0
	for v in visitantes:
		v.colision(activa)
		v.visible = activa
	if not activa and tarjeta_abierta:
		cerrar_tarjeta()
