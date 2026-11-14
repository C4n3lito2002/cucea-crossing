class_name MobiliarioCampus
extends Node3D

## Mobiliario e identidad del campus, colocado desde el registro (RegistroCampus.mobiliario, data/campus_registro.json):
##  - Letras monumentales "CUCEA" en volumen sobre una base de concreto, a un lado del andador de la entrada, con iluminación
##    arquitectónica desde abajo de noche y dos estudiantes NPC que se detienen a tomarse fotos (con destello y "clic").
##  - Estaciones de reciclaje (Orgánico, Inorgánico, PET), gacetas informativas con carteles y bebederos junto a los andadores.
## Interactivo: "[E] Leer Gaceta" (noticias del día), "[E] Hidratarse" (+10 % de velocidad 90 s, acumulable), "[E] Reciclar envase" (vaso del
## café → Puntos Lince y Cultura Ambiental en el Kardex) y "[E] Tomarse foto en letras" (encuadre cinematográfico, flash y recuerdo en la
## Galería del celular).
## Todo queda FUERA de los andadores (no estorba a peatones ni a scooters) y con colisión para el jugador.

var location: Location
var letras: Node3D
var base_letras: StaticBody3D
var cuerpo_letras: StaticBody3D
var fotografos: Array[AvatarNPC] = []
var fotos_tomadas := 0
var iluminadas := false
var elementos: Array[Dictionary] = []   # {tipo, pos, cuerpos: Array[StaticBody3D]}
var _focos: Array[SpotLight3D] = []
var _franja: StandardMaterial3D
var _flash: OmniLight3D
var _t := 5.0
var _fase := 0
var _t_fase := 0.0
var _quien := 0
var _snd: AudioStreamPlayer3D
var gaceta: GacetaCampus
var zona_letras: InteractionZone
var foto_en_curso := false
var ultima_foto_letras := ""
var _cool_agua := 0.0
var _etq_fresco: Label
var _flash_ui: ColorRect

func _ready() -> void:
	gaceta = GacetaCampus.new()
	gaceta.name = "Gaceta"
	add_child(gaceta)
	var hud := CanvasLayer.new()
	hud.layer = 11
	add_child(hud)
	_etq_fresco = UiStyle.label("", 20, Color(0.6, 0.9, 1.0))
	_etq_fresco.position = Vector2(24, 108)
	_etq_fresco.visible = false
	hud.add_child(_etq_fresco)
	var cap := CanvasLayer.new()
	cap.layer = 100
	add_child(cap)
	_flash_ui = ColorRect.new()
	_flash_ui.color = Color(1, 1, 1, 0)
	_flash_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_child(_flash_ui)
	_construir_letras()
	_construir_fotografos()
	for e in RegistroCampus.mobiliario("reciclaje"):
		_reciclaje(e)
	for e in RegistroCampus.mobiliario("gacetas"):
		_gaceta(e)
	for e in RegistroCampus.mobiliario("bebederos"):
		_bebedero(e)
	for e in RegistroCampus.cafeterias():
		_cafeteria(e)

func _pos(e: Dictionary) -> Vector3:
	return Vector3(float(e["x"]), 0.0, float(e["z"]))

func _registrar(tipo: String, pos: Vector3, cuerpos: Array, zona: InteractionZone = null) -> void:
	elementos.append({"tipo": tipo, "pos": pos, "cuerpos": cuerpos, "zona": zona})

# ---------------------------------------------------------------- letras CUCEA

func _construir_letras() -> void:
	if not RegistroCampus.activo("letras_cucea"):
		return
	var d: Dictionary = RegistroCampus.mobiliario("letras_cucea")
	var ancho := float(d["ancho"])
	letras = Node3D.new()
	letras.name = "LetrasCUCEA"
	letras.position = _pos(d)
	letras.rotation_degrees.y = float(d["yaw"])
	add_child(letras)
	# base de concreto (con colisión) y una grada baja
	base_letras = _caja_local(letras, "BaseLetras", Vector3(0, 0.25, 0), Vector3(ancho + 0.8, 0.5, 1.6), Color(0.6, 0.6, 0.58), true)
	_caja_local(letras, "BaseLetrasLabio", Vector3(0, 0.05, 0.9), Vector3(ancho + 1.2, 0.1, 0.5), Color(0.5, 0.5, 0.48), false)
	# letras en volumen (TextMesh extruido)
	var tm := TextMesh.new()
	tm.text = "CUCEA"
	tm.depth = 0.55
	tm.font_size = 300
	tm.pixel_size = 0.0098
	tm.curve_step = 0.4
	var mi := MeshInstance3D.new()
	mi.name = "Letras3D"
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.26, 0.6)
	mat.metallic = 0.35
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.3, 0.7)
	mat.emission_energy_multiplier = 0.0
	mi.material_override = mat
	var aabb := tm.get_aabb()
	var esc := ancho / maxf(aabb.size.x, 0.1)
	mi.scale = Vector3(esc, esc, 1.0)
	mi.position = Vector3(-aabb.get_center().x * esc, 0.5 - aabb.position.y * esc, 0.0)
	letras.add_child(mi)
	# colisión de las letras (un bloque que las envuelve)
	var alto := aabb.size.y * esc
	cuerpo_letras = _caja_local(letras, "ColisionLetras", Vector3(0, 0.5 + alto / 2.0, 0), Vector3(ancho, alto, 0.6), Color(1, 1, 1, 0), true)
	(cuerpo_letras.get_child(0) as MeshInstance3D).visible = false
	# iluminación arquitectónica desde abajo (solo de noche) y franja emisiva de la base
	var franja := _caja_local(letras, "FranjaBase", Vector3(0, 0.2, 0.83), Vector3(ancho + 0.4, 0.06, 0.03), Color(0.4, 0.8, 1.0), false)
	_franja = (franja.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	_franja.emission_enabled = true
	_franja.emission = Color(0.4, 0.85, 1.0)
	_franja.emission_energy_multiplier = 0.0
	for k in 5:
		var f := SpotLight3D.new()
		f.visible = false
		f.name = "FocoLetras"
		f.position = Vector3(-ancho / 2.0 + 0.9 + k * (ancho - 1.8) / 4.0, 0.45, 0.7)
		f.rotation_degrees = Vector3(80.0, 0, 0)   # apunta hacia arriba (y ligeramente hacia atrás)
		f.spot_range = 5.5
		f.spot_angle = 38.0
		f.light_color = Color(1.0, 0.93, 0.78)
		f.light_energy = 0.0
		f.shadow_enabled = false
		letras.add_child(f)
		_focos.append(f)
	zona_letras = _zona(letras, Vector3(0, 1.0, 3.2), Vector3(7.0, 2.2, 3.4), "Tomarse foto en letras")
	zona_letras.interacted.connect(func(_p): tomarse_foto_letras())
	_registrar("letras", letras.position, [base_letras, cuerpo_letras])
	_flash = OmniLight3D.new()
	_flash.name = "DestelloFoto"
	_flash.light_energy = 0.0
	_flash.omni_range = 9.0
	_flash.light_color = Color(1.0, 1.0, 0.95)
	_flash.shadow_enabled = false
	_flash.visible = false
	add_child(_flash)
	_snd = AudioStreamPlayer3D.new()
	_snd.stream = SonidoProcedural.bip()
	_snd.bus = "Efectos"
	_snd.volume_db = -14.0
	_snd.pitch_scale = 1.9
	_snd.unit_size = 4.0
	add_child(_snd)

func _zona(padre: Node3D, pos: Vector3, size: Vector3, prompt: String) -> InteractionZone:
	var z := InteractionZone.new()
	z.name = "Zona" + prompt.replace(" ", "")
	z.prompt_text = prompt
	z.zone_size = size
	z.position = pos
	padre.add_child(z)
	return z

func _caja_local(padre: Node3D, nombre: String, pos: Vector3, size: Vector3, color: Color, colision: bool) -> StaticBody3D:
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
	mat.roughness = 0.8
	mi.material_override = mat
	cuerpo.add_child(mi)
	if colision:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cuerpo.add_child(cs)
	return cuerpo

# ---------------------------------------------------------------- fotógrafos NPC

func _construir_fotografos() -> void:
	if not RegistroCampus.activo("fotografos_npc"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for e in RegistroCampus.mobiliario("fotografos"):
		var npc := AvatarNPC.new()
		npc.name = "FotografoNPC"
		add_child(npc)
		npc.construir(Profile.aleatorio(rng), true, false)
		npc.position = _pos(e)
		npc.rotation_degrees.y = float(e["yaw"])
		npc.colision(true)
		fotografos.append(npc)

func _process(delta: float) -> void:
	_cool_agua = maxf(_cool_agua - delta, 0.0)
	var j = location.player
	if j != null:
		_etq_fresco.visible = j.frescura_restante > 0.0
		if _etq_fresco.visible:
			_etq_fresco.text = "💧 Fresco +10 %% velocidad · %d:%02d" % [int(j.frescura_restante) / 60, int(j.frescura_restante) % 60]
		var prompt := "Reciclar envase" if j.vaso_cafe else "Reciclaje (sin envases)"
		for el in elementos:
			if el["tipo"] == "reciclaje" and el["zona"] != null:
				(el["zona"] as InteractionZone).prompt_text = prompt
	if letras == null or _flash == null:   # letras CUCEA apagadas desde el registro: no hay focos, franja ni flash
		return
	var noche: bool = location.ciclo != null and location.ciclo.luz_artificial > 0.3
	if noche != iluminadas:
		iluminadas = noche
		for f in _focos:
			f.light_energy = 2.6 if noche else 0.0
			f.visible = noche   # una luz apagada sigue costando en el renderizador por clústeres: se oculta de día
		_franja.emission_energy_multiplier = 2.5 if noche else 0.0
		((letras.get_node("Letras3D") as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 0.35 if noche else 0.0
	_flash.light_energy = maxf(0.0, _flash.light_energy - delta * 40.0)
	_flash.visible = _flash.light_energy > 0.01
	if fotografos.is_empty():
		return
	# ciclo de fotos: uno levanta el celular, destello + clic, baja
	_t -= delta
	match _fase:
		0:
			if _t <= 0.0:
				_fase = 1
				_t_fase = 0.0
				_quien = (_quien + 1) % fotografos.size()
				fotografos[_quien].pose_foto(true)
		1:
			_t_fase += delta
			if _t_fase >= 1.0:
				_disparar()
				_fase = 2
				_t_fase = 0.0
		2:
			_t_fase += delta
			if _t_fase >= 0.8:
				fotografos[_quien].pose_foto(false)
				_fase = 0
				_t = randf_range(5.0, 9.0)

func _disparar() -> void:
	fotos_tomadas += 1
	var p := fotografos[_quien].global_position
	_flash.global_position = p + Vector3(0, 1.5, 0) + (letras.global_position - p).normalized() * 0.8
	_flash.light_energy = 6.0 if location.ciclo != null and location.ciclo.luz_artificial > 0.3 else 1.5
	_snd.global_position = p + Vector3(0, 1.4, 0)
	_snd.play()

# ---------------------------------------------------------------- reciclaje, gacetas, bebederos

func _etiqueta(padre: Node3D, texto: String, pos: Vector3, color: Color, tam := 40, px := 0.0035) -> void:
	var l := Label3D.new()
	l.text = texto
	l.font_size = tam
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 4
	l.position = pos
	padre.add_child(l)

func _reciclaje(e: Dictionary) -> void:
	var raiz := Node3D.new()
	raiz.name = "EstacionReciclaje"
	raiz.position = _pos(e)
	raiz.rotation_degrees.y = float(e["yaw"])
	add_child(raiz)
	var cuerpos: Array = []
	var contenedores := [["ORGÁNICO", Color(0.2, 0.55, 0.28), Color(0.85, 1.0, 0.85)], ["INORGÁNICO", Color(0.3, 0.32, 0.36), Color(0.9, 0.9, 0.9)], ["PET", Color(0.95, 0.78, 0.15), Color(0.2, 0.15, 0.0)]]
	for i in 3:
		var c: Array = contenedores[i]
		var x := (i - 1) * 0.66
		var b := _caja_local(raiz, "Bote" + String(c[0]), Vector3(x, 0.45, 0), Vector3(0.58, 0.9, 0.6), c[1], true)
		_caja_local(raiz, "TapaBote", Vector3(x, 0.93, 0), Vector3(0.62, 0.07, 0.64), (c[1] as Color).darkened(0.35), false)
		_caja_local(raiz, "RanuraBote", Vector3(x, 0.97, 0.12), Vector3(0.36, 0.02, 0.1), Color(0.05, 0.05, 0.06), false)
		_etiqueta(raiz, String(c[0]), Vector3(x, 0.6, 0.31), c[2], 36, 0.0032)
		cuerpos.append(b)
	_caja_local(raiz, "CartelReciclaje", Vector3(0, 1.45, -0.27), Vector3(1.9, 0.4, 0.05), Color(0.06, 0.3, 0.2), false)
	_etiqueta(raiz, "♻ Separa tus residuos", Vector3(0, 1.45, -0.23), Color(0.9, 1.0, 0.9), 44, 0.0038)
	var zr := _zona(raiz, Vector3(0, 1.0, 1.0), Vector3(2.4, 2.2, 1.6), "Reciclar envase")
	zr.interacted.connect(func(_p): reciclar_envase())
	DistanciaLOD.detalle(raiz, DistanciaLOD.MOBILIARIO)
	_registrar("reciclaje", raiz.position, cuerpos, zr)

func _gaceta(e: Dictionary) -> void:
	var raiz := Node3D.new()
	raiz.name = "GacetaInformativa"
	raiz.position = _pos(e)
	raiz.rotation_degrees.y = float(e["yaw"])
	add_child(raiz)
	var cuerpos: Array = []
	for px in [-1.1, 1.1]:
		cuerpos.append(_caja_local(raiz, "PosteGaceta", Vector3(px, 1.2, 0), Vector3(0.1, 2.4, 0.1), Color(0.25, 0.27, 0.3), true))
	cuerpos.append(_caja_local(raiz, "TableroGaceta", Vector3(0, 1.55, 0), Vector3(2.4, 1.25, 0.08), Color(0.12, 0.2, 0.4), true))
	_caja_local(raiz, "CorchoGaceta", Vector3(0, 1.55, 0.05), Vector3(2.25, 1.1, 0.02), Color(0.78, 0.7, 0.52), false)
	_caja_local(raiz, "TechoGaceta", Vector3(0, 2.3, 0.0), Vector3(2.6, 0.08, 0.35), Color(0.1, 0.16, 0.3), false)
	var carteles := [["BECAS", Color(0.95, 0.4, 0.3)], ["EVENTOS", Color(0.3, 0.6, 0.95)], ["SERVICIO\nSOCIAL", Color(0.4, 0.8, 0.5)], ["FERIA DEL\nLIBRO", Color(0.95, 0.8, 0.3)], ["CUIDA\nEL AGUA", Color(0.3, 0.8, 0.85)]]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(float(e["z"])) * 10.0)
	for i in carteles.size():
		var c: Array = carteles[(i + rng.randi() % 5) % carteles.size()]
		var cx := -0.95 + i * 0.48
		var cy := 1.7 if i % 2 == 0 else 1.35
		_caja_local(raiz, "Cartel", Vector3(cx, cy, 0.07), Vector3(0.4, 0.5, 0.01), c[1], false)
		_etiqueta(raiz, String(c[0]), Vector3(cx, cy, 0.08), Color(0.08, 0.08, 0.1), 22, 0.0028)
	_etiqueta(raiz, "GACETA UNIVERSITARIA", Vector3(0, 2.15, 0.2), Color(0.8, 0.9, 1.0), 40, 0.0035)
	var zg := _zona(raiz, Vector3(0, 1.0, 1.1), Vector3(3.0, 2.2, 1.8), "Leer Gaceta")
	zg.interacted.connect(func(_p): leer_gaceta())
	_registrar("gaceta", raiz.position, cuerpos, zg)

func _bebedero(e: Dictionary) -> void:
	var raiz := Node3D.new()
	raiz.name = "Bebedero"
	raiz.position = _pos(e)
	raiz.rotation_degrees.y = float(e["yaw"])
	add_child(raiz)
	var cuerpo := _caja_local(raiz, "BebederoPedestal", Vector3(0, 0.5, 0), Vector3(0.45, 1.0, 0.4), Color(0.72, 0.75, 0.8), true)
	_caja_local(raiz, "BebederoTaza", Vector3(0, 1.03, 0.04), Vector3(0.42, 0.08, 0.34), Color(0.85, 0.87, 0.9), false)
	_caja_local(raiz, "BebederoLlave", Vector3(0, 1.12, -0.1), Vector3(0.06, 0.12, 0.06), Color(0.55, 0.58, 0.62), false)
	_caja_local(raiz, "BebederoPlaca", Vector3(0, 0.62, 0.21), Vector3(0.36, 0.2, 0.01), Color(0.15, 0.45, 0.85), false)
	_etiqueta(raiz, "💧 Agua potable", Vector3(0, 0.62, 0.22), Color.WHITE, 30, 0.003)
	var zb := _zona(raiz, Vector3(0, 1.0, 0.8), Vector3(1.6, 2.2, 1.4), "Hidratarse")
	zb.interacted.connect(func(_p): hidratarse())
	DistanciaLOD.detalle(raiz, DistanciaLOD.MOBILIARIO)
	_registrar("bebedero", raiz.position, [cuerpo], zb)

## Puesto de cafetería marcado con icono de comida en el mapa: mostrador, toldo, rótulo luminoso, cocinero y dos mesas con bancas.
func _cafeteria(e: Dictionary) -> void:
	var raiz := Node3D.new()
	raiz.name = "Cafeteria_" + String(e["nombre"]).replace(" ", "_")
	raiz.position = _pos(e)
	raiz.rotation_degrees.y = float(e["yaw"])
	add_child(raiz)
	var cuerpo := _caja_local(raiz, "Mostrador", Vector3(0, 0.55, 0), Vector3(3.6, 1.1, 0.9), Color(0.85, 0.78, 0.62), true)
	_caja_local(raiz, "MostradorTapa", Vector3(0, 1.12, 0), Vector3(3.8, 0.05, 1.1), Color(0.2, 0.2, 0.24), false)
	_caja_local(raiz, "PostePuesto", Vector3(-1.8, 1.4, -0.5), Vector3(0.1, 2.8, 0.1), Color(0.3, 0.3, 0.33), false)
	_caja_local(raiz, "PostePuesto", Vector3(1.8, 1.4, -0.5), Vector3(0.1, 2.8, 0.1), Color(0.3, 0.3, 0.33), false)
	_caja_local(raiz, "Toldo", Vector3(0, 2.85, 0.1), Vector3(4.2, 0.1, 2.2), Color(0.8, 0.2, 0.15), false)
	_caja_local(raiz, "RotuloPuesto", Vector3(0, 2.3, 0.62), Vector3(3.2, 0.5, 0.05), Color(0.1, 0.07, 0.05), false)
	_etiqueta(raiz, "🍴 " + String(e["nombre"]), Vector3(0, 2.3, 0.66), Color(1.0, 0.9, 0.55), 46, 0.006)
	for xm in [-3.0, 3.0]:
		_caja_local(raiz, "MesaCafeteria", Vector3(xm, 0.75, 2.6), Vector3(1.6, 0.06, 0.9), Color(0.7, 0.55, 0.38), false)
		_caja_local(raiz, "PataMesaCafeteria", Vector3(xm, 0.37, 2.6), Vector3(0.14, 0.74, 0.14), Color(0.25, 0.25, 0.3), false)
		_caja_local(raiz, "BancaCafeteria", Vector3(xm, 0.25, 3.4), Vector3(1.6, 0.5, 0.35), Color(0.3, 0.3, 0.35), false)
	DistanciaLOD.detalle(raiz, DistanciaLOD.MOBILIARIO)
	_registrar("cafeteria", raiz.position, [cuerpo])

# ---------------------------------------------------------------- interacciones

func _kardex() -> Dictionary:
	return Horario.kardex_completar(Horario.kardex_global)

func leer_gaceta() -> void:
	gaceta.abrir()
	if gaceta.abierto:
		var k := _kardex()
		k["gacetas"] = int(k["gacetas"]) + 1

## Beber agua: +10 % de velocidad 90 s (acumulable hasta 270 s). Devuelve false si todavía no se puede otro sorbo.
func hidratarse() -> bool:
	var j = location.player
	if j == null or _cool_agua > 0.0:
		return false
	_cool_agua = 2.0
	j.beber()
	var k := _kardex()
	k["hidrataciones"] = int(k["hidrataciones"]) + 1
	var snd := AudioStreamPlayer.new()
	snd.stream = SonidoProcedural.agua_fresca()
	snd.bus = "Efectos"
	snd.volume_db = -8.0
	add_child(snd)
	snd.play()
	snd.finished.connect(snd.queue_free)
	GameUI.toast("💧 Hidratado · +10 %% de velocidad por %d:%02d (acumulable)" % [int(j.frescura_restante) / 60, int(j.frescura_restante) % 60], 2.8)
	return true

## Reciclar el vaso del café (cuando ya terminó su efecto): +10 Puntos Lince y +1 envase de Cultura Ambiental.
func reciclar_envase() -> bool:
	var j = location.player
	if j == null:
		return false
	if not j.vaso_cafe:
		GameUI.toast("♻ No traes envases · compra un café en el kiosco", 2.2)
		return false
	if j.boost_restante > 0.0:
		GameUI.toast("♻ Termina tu café antes de tirar el vaso (%d s)" % int(j.boost_restante), 2.2)
		return false
	j.vaso_cafe = false
	var k := _kardex()
	k["envases"] = int(k["envases"]) + 1
	k["puntos_lince"] = int(k["puntos_lince"]) + 10
	Insignias.revisar()
	var snd := AudioStreamPlayer.new()
	snd.stream = SonidoProcedural.ding()
	snd.bus = "Efectos"
	snd.volume_db = -9.0
	snd.pitch_scale = 1.3
	add_child(snd)
	snd.play()
	snd.finished.connect(snd.queue_free)
	GameUI.toast("♻ ¡Gracias por reciclar! +10 Puntos Lince · Cultura Ambiental", 3.0)
	return true

## Foto de recuerdo en las letras: la cámara se coloca en un encuadre cinematográfico frente a las letras con el avatar posando, suena
## el obturador con flash y la captura (con metadatos) queda en la Galería del celular. Devuelve la ruta del PNG.
func tomarse_foto_letras() -> String:
	var j = location.player
	if foto_en_curso or j == null or GameUI.input_locked:
		return ""
	foto_en_curso = true
	GameUI.guia_open = true
	var ocultos: Array[CanvasLayer] = []
	for nombre in ["minimapa", "horario", "guia"]:
		var n: Variant = location.get(nombre)
		if n is CanvasLayer and (n as CanvasLayer).visible:
			(n as CanvasLayer).visible = false
			ocultos.append(n)
	var previa := {"pos": j.global_position, "yaw": j.rotation.y}
	var frente := letras.global_transform.basis.z
	var p_pose := letras.global_position + frente * 3.4 + Vector3(0, 0.95, 0)
	j.global_position = p_pose
	j.velocity = Vector3.ZERO
	j.rotation.y = atan2(-frente.x, -frente.z)
	var av: Avatar = j._avatar
	av.visible = true
	av.posando = true
	var cam := Camera3D.new()
	cam.fov = 46.0
	add_child(cam)
	var destino := p_pose + frente * 4.8 + Vector3(0, 0.7, 0)
	var mira := p_pose + Vector3(0, 0.55, 0) - frente * 1.5
	cam.look_at_from_position(destino + frente * 1.8, mira)
	cam.current = true
	var tw := create_tween()
	tw.tween_property(cam, "global_position", destino, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(1.5).timeout
	# disparo: obturador, flash y captura
	_snd.global_position = cam.global_position
	_snd.play()
	_flash.global_position = cam.global_position + frente * -1.0 + Vector3(0, 0.5, 0)
	_flash.light_energy = 5.0
	var img: Image = null
	if DisplayServer.get_name() == "headless":   # sin render: imagen sintética (la prueba verifica el flujo, no los píxeles)
		img = Image.create(640, 360, false, Image.FORMAT_RGB8)
		img.fill(Color(0.1, 0.26, 0.6))
	else:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		img = get_viewport().get_texture().get_image()
	var ruta := FotoMeta.guardar(img, p_pose, {"etiqueta": "Foto en las letras CUCEA"}, "letras")
	var tf := create_tween()
	_flash_ui.color = Color(1, 1, 1, 0.85)
	tf.tween_property(_flash_ui, "color:a", 0.0, 0.35)
	await get_tree().create_timer(0.8).timeout
	# restaurar
	av.posando = false
	cam.queue_free()
	j.global_position = previa["pos"]
	j.rotation.y = previa["yaw"]
	j.velocity = Vector3.ZERO
	j._update_camera()
	for n in ocultos:
		n.visible = true
	GameUI.guia_open = false
	foto_en_curso = false
	if ruta != "":
		ultima_foto_letras = ruta
		var k := _kardex()
		k["fotos_letras"] = int(k["fotos_letras"]) + 1
		GameUI.toast("📷 Recuerdo guardado en la Galería del celular (O)", 3.0)
	return ruta
