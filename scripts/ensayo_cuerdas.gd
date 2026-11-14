class_name EnsayoCuerdas
extends Node3D

## Ensayo de cuerdas en el escenario del Aula Magna (Edificio L), de 16:00 a 18:30 cuando no hay conferencia (registro: campus_registro.json › ensayo).
## Un pequeño ensamble estilizado (2 violines, 2 violas, violonchelo y contrabajo) toca frases lentas con cuerdas procedurales cálidas.
##  - Desde afuera: el sonido sale del edificio (AudioStreamPlayer3D con atenuación real) por el bus "EnsayoExt" (pasa-bajos, suave).
##  - Dentro del Aula Magna: los músicos están en el escenario (cada nota sale de su atril, en 3D) por el bus "EnsayoSala" (reverb de sala).
## Hay que estar a menos de 70 m del edificio para que se oiga.

const PROGRESION := [[50, 57, 62, 65], [46, 53, 58, 62], [43, 50, 55, 58], [45, 52, 57, 61]]   # Re menor · Si♭ · Sol menor · La
const CUERDAS := {"violin": [74, 69, 65], "viola": [62, 57, 65], "violonchelo": [50, 45, 53], "contrabajo": [38, 33]}

var location: Location
var controlador: ControladorSalones
var horario: Horario
var asientos: Asientos
var activo := false
var notas_tocadas := 0
var musicos: Array[AvatarNPC] = []
var interior: InteriorBase
var emisor_ext: Node3D                   # posición del edificio L en el campus
var voces_ext: Array[AudioStreamPlayer3D] = []
var voces_int: Array[AudioStreamPlayer3D] = []
var _insts: Array[String] = []
var _t_nota := 1.0
var _paso := 0
var _t_arco := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
## Músicos: el arco se mueve con `energia` (sube con cada frase y baja despacio).
var energia := 0.0
## Pasaje interactivo (violín del jugador): se elige entre 2 piezas; cada pulso de la partitura pide una nota concreta (4 notas de la escala de
## La menor en las teclas 1-4 o A-S-D-F). Tecla correcta dentro de ±0.28 s del pulso = acierto; otra nota en la ventana = fallo; fuera de las
## ventanas se puede tocar libremente (sin penalizar).
const NOTAS_TECLAS := [69, 72, 74, 76]           # La4, Do5, Re5, Mi5 (teclas 1/A, 2/S, 3/D, 4/F)
const NOMBRES_NOTAS := ["La", "Do", "Re", "Mi"]
const TECLAS_NOTAS := ["1 / A", "2 / S", "3 / D", "4 / F"]
const PIEZAS := [
	{"nombre": "Preludio Universitario", "bpm": 70.0, "notas": [0, 1, 3, 1, 2, 2, 1, 0]},
	{"nombre": "Allegro de Cuerdas", "bpm": 95.0, "notas": [0, 2, 1, 3, 3, 2, 1, 0, 1, 3]},
]
const VENTANA := 0.28
const PREPARACION := 1.5
const ACIERTOS_COMPLETAR := 5
const ACIERTOS_INSIGNIA := 6
var solo_activo := false
var selector_abierto := false
var pieza_actual := 0
var bpm := 70.0
var secuencia: Array = []
var n_pulsos := 8
var pulso_estado: Array[int] = []        # 0 pendiente, 1 acierto, 2 fallo
var aciertos := 0
var notas_libres := 0
var ultima_nota := -1
var ultimo_resultado := 0                # 0 libre, 1 acierto, 2 nota equivocada
var ensayos_completados := 0
var ultimo_completado := false
var _t_solo := 0.0
var _t_fin := 0.0
var _arco_dir := 1.0
var _arco_prog := 1.0
var _arco_amp := 0.0
var _voz_solo: AudioStreamPlayer
var _cam_solo: Camera3D
var _ui_solo: CanvasLayer
var _partitura: Control
var _titulo_ui: Label
var _selector_ui: CanvasLayer
var zona_violin: InteractionZone

func _ready() -> void:
	_rng.randomize()
	for i in 4:
		var accion := "nota_violin_%d" % i
		if not InputMap.has_action(accion):
			InputMap.add_action(accion)
	var teclas := [[KEY_1, KEY_A], [KEY_2, KEY_S], [KEY_3, KEY_D], [KEY_4, KEY_F]]
	for i in 4:
		for kc in teclas[i]:
			var ev := InputEventKey.new()
			ev.physical_keycode = kc
			if not InputMap.action_has_event("nota_violin_%d" % i, ev):
				InputMap.action_add_event("nota_violin_%d" % i, ev)
	var sm := CampusReal.punto("6")      # Edificio Smart: el sonido del Piso 1 sale del edificio
	emisor_ext = Node3D.new()
	emisor_ext.name = "EmisorEnsayo"
	add_child(emisor_ext)
	emisor_ext.global_position = Vector3(float(sm["x"]), float(RegistroCampus.smart()["alto_piso"]) * 1.5, float(sm["z"]))
	var cuerdas := SonidoProcedural.cuerdas_suaves()
	_voz_solo = AudioStreamPlayer.new()
	_voz_solo.name = "VozSolista"
	_voz_solo.stream = SonidoProcedural.violin_solista()
	_voz_solo.bus = "Musica"
	add_child(_voz_solo)
	for m in RegistroCampus.ensayo()["musicos"]:
		_insts.append(String(m["inst"]))
	for i in _insts.size():
		var p := AudioStreamPlayer3D.new()
		p.name = "VozExterior%d" % i
		p.stream = cuerdas
		p.bus = "EnsayoExt"
		p.unit_size = 12.0
		p.max_distance = 70.0
		p.volume_db = -80.0
		emisor_ext.add_child(p)
		voces_ext.append(p)

## ¿Está en el horario del ensayo? (Piso 1 del Edificio Smart: ya no comparte el Aula Magna, así que una conferencia no lo cancela.)
func en_horario() -> bool:
	if not RegistroCampus.activo("ensayo_musicos"):
		return false
	return RegistroCampus.evento_activo(RegistroCampus.ensayo(), TimeManager.day_of_week, TimeManager.hour)

## Gira un vector (dx hacia atrás del escenario, dz a lo largo de la fila) al marco del interior según `giro_deg` del registro.
func _rot(dx: float, dz: float) -> Vector3:
	var g := deg_to_rad(float(RegistroCampus.ensayo().get("giro_deg", 0.0)))
	return Vector3(dx * cos(g) + dz * sin(g), 0.0, -dx * sin(g) + dz * cos(g))

func _yaw_musicos() -> float:
	return PI / 2.0 + deg_to_rad(float(RegistroCampus.ensayo().get("giro_deg", 0.0)))

## Lo llama el Edificio L al construirse: coloca a los músicos en el escenario y crea las voces de sala (si hay ensayo).
func montar_interior(it: InteriorBase, y_escenario: float) -> bool:
	interior = it
	musicos.clear()
	voces_int.clear()
	zona_violin = null
	if not en_horario():
		return false
	var cfg: Dictionary = RegistroCampus.ensayo()
	var cen: Dictionary = cfg["escenario_local"]
	var n0_hijos := it.get_child_count()
	var cuerdas := SonidoProcedural.cuerdas_suaves()
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var i := 0
	for m in cfg["musicos"]:
		var pos := Vector3(float(cen["x"]), y_escenario, float(cen["z"])) + _rot(float(m["dx"]), float(m["dz"]))
		var npc := AvatarNPC.new()
		npc.name = "Musico_" + String(m["inst"])
		it.add_child(npc)
		npc.construir(Profile.aleatorio(rng), false, false)
		npc.position = pos
		npc.rotation.y = _yaw_musicos()      # de cara al público (el frente de AvatarNPC es −z; con giro 0 mira a −x y con giro 90° a +z)
		npc.sentar()
		npc.position.y = y_escenario - 0.82 * npc.escala_y() + 0.45
		npc.colision(true)
		npc.pose_tocar(true, String(m["inst"]))
		musicos.append(npc)
		# atril y silla
		it.call("_caja", "AtrilMusico", pos + _rot(-0.55, 0.0) + Vector3(0, 0.55, 0), Vector3(0.05, 1.1, 0.5), Color(0.15, 0.15, 0.18), false, 0.0, 0.9, _giro())
		it.call("_caja", "PartituraMusico", pos + _rot(-0.55, 0.0) + Vector3(0, 1.12, 0), Vector3(0.04, 0.3, 0.45), Color(0.95, 0.95, 0.9), false, 0.0, 0.9, _giro())
		it.call("_caja", "SillaMusico", pos + Vector3(0, 0.22, 0), Vector3(0.45, 0.06, 0.45), Color(0.15, 0.15, 0.18), false)
		_instrumento(it, npc, String(m["inst"]))
		DistanciaLOD.detalle(npc, DistanciaLOD.MOBILIARIO)
		var p := AudioStreamPlayer3D.new()
		p.name = "VozSala%d" % i
		p.stream = cuerdas
		p.bus = "EnsayoSala"
		p.unit_size = 5.0
		p.max_distance = 40.0
		p.volume_db = -80.0
		it.add_child(p)
		p.position = pos + Vector3(0, 1.0, 0)
		voces_int.append(p)
		i += 1
	it.call("_luz", Vector3(cen["x"], y_escenario + 2.6, cen["z"]), Color(1.0, 0.9, 0.7), 1.2, 7.0)
	# silla y atril con partitura al frente del ensamble: "[E] Ensayar con la orquesta - Violín"
	var base := Vector3(float(cen["x"]), y_escenario, float(cen["z"]))
	var ps := base + _rot(-1.0, 0.4)
	it.call("_caja", "SillaSolista", ps + Vector3(0, 0.22, 0), Vector3(0.45, 0.06, 0.45), Color(0.55, 0.12, 0.16), false)
	it.call("_caja", "RespaldoSolista", ps + _rot(0.24, 0.0) + Vector3(0, 0.5, 0), Vector3(0.06, 0.5, 0.45), Color(0.5, 0.1, 0.14), false, 0.0, 0.9, _giro())
	it.call("_caja", "AtrilSolista", ps + _rot(-0.65, 0.0) + Vector3(0, 0.55, 0), Vector3(0.05, 1.1, 0.5), Color(0.15, 0.15, 0.18), false, 0.0, 0.9, _giro())
	it.call("_caja", "PartituraSolista", ps + _rot(-0.65, 0.0) + Vector3(0, 1.12, 0), Vector3(0.04, 0.3, 0.45), Color(0.97, 0.97, 0.92), false, 0.0, 0.9, _giro())
	zona_violin = null
	if asientos != null:
		zona_violin = asientos.registrar(it, ps + Vector3(0, 0.25, 0), _yaw_musicos(), "ENSAYO_VIOLIN", "Ensayar con la orquesta - Violín")
	for i_c in range(n0_hijos, it.get_child_count()):   # atriles, sillas y partituras del escenario
		DistanciaLOD.detalle(it.get_child(i_c), DistanciaLOD.MOBILIARIO)
	return true

func _giro() -> float:
	return deg_to_rad(float(RegistroCampus.ensayo().get("giro_deg", 0.0)))

func _instrumento(it: InteriorBase, npc: AvatarNPC, inst: String) -> void:
	var color := Color(0.62, 0.32, 0.12)
	var size := Vector3(0.12, 0.5, 0.2)
	var pos := Vector3(-0.1, 1.15, -0.32)
	match inst:
		"viola":
			size = Vector3(0.13, 0.55, 0.22)
		"violonchelo":
			size = Vector3(0.28, 0.9, 0.2)
			pos = Vector3(0.0, 0.55, -0.35)
		"contrabajo":
			size = Vector3(0.36, 1.3, 0.22)
			pos = Vector3(0.0, 0.7, -0.4)
	var mi := MeshInstance3D.new()
	mi.name = "Instrumento_" + inst
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.45
	mi.material_override = mat
	mi.position = pos
	npc.add_child(mi)

func _process(delta: float) -> void:
	_t -= delta
	if interior != null and not is_instance_valid(interior):   # el interior se destruyó al salir
		interior = null
		musicos.clear()
		voces_int.clear()
	if _t <= 0.0:
		_t = 1.0
		activo = en_horario()
		if not activo:
			for p in voces_ext:
				p.stop()
			for p in voces_int:
				if is_instance_valid(p):
					p.stop()
	# arco: los brazos de los músicos mueven el arco al compás mientras suena el ensamble
	energia = maxf(energia * exp(-0.45 * delta), 0.3 if activo else 0.0)
	_t_arco += delta
	for i in musicos.size():
		if is_instance_valid(musicos[i]):
			if activo:
				if not musicos[i].tocando:
					musicos[i].pose_tocar(true, _insts[i % _insts.size()])
				musicos[i].animar_arco(_t_arco * 5.0 + i * 0.9, energia)
				musicos[i].rotation.z = sin(_t_arco * 1.6 + i) * 0.015
			elif musicos[i].tocando:
				musicos[i].pose_tocar(false)
	if solo_activo:
		_proceso_solo(delta)
	if not activo:
		return
	_t_nota -= delta
	if _t_nota <= 0.0:
		_t_nota = _rng.randf_range(1.8, 3.2)
		_frase()

## ¿El jugador está en el Piso 1 del Edificio Smart (donde ensaya la orquesta)?
func dentro_aula() -> bool:
	if interior == null or not is_instance_valid(interior) or controlador == null or not controlador.dentro or controlador.lugar_actual != "smart":
		return false
	return interior is InteriorSmart and (interior as InteriorSmart).piso_actual() == int(RegistroCampus.ensayo().get("piso", 1))

func _frase() -> void:
	energia = 1.0
	var acorde: Array = PROGRESION[_paso % PROGRESION.size()]
	_paso += 1
	var dentro := dentro_aula()
	var jugador: Node3D = location.player
	if not dentro and jugador != null and jugador.global_position.distance_to(emisor_ext.global_position) > 80.0:
		return      # muy lejos: no se sintetiza (ahorra voces)
	for i in _insts.size():
		var rango: Array = CUERDAS[_insts[i]]
		var nota := int(acorde[i % acorde.size()])
		if _insts[i] == "violin" and _rng.randf() < 0.5:
			nota = int(rango[_rng.randi() % rango.size()]) + (2 if _rng.randf() < 0.3 else 0)
		_tocar(i, nota, dentro, _rng.randf_range(0.0, 0.6))

func _tocar(i: int, midi: int, dentro: bool, retraso: float) -> void:
	await get_tree().create_timer(retraso).timeout
	var p: AudioStreamPlayer3D = null
	if dentro:
		if i < voces_int.size() and is_instance_valid(voces_int[i]):
			p = voces_int[i]
	else:
		p = voces_ext[i]
	if p == null:
		return
	p.pitch_scale = pow(2.0, float(midi - 60) / 12.0)
	p.volume_db = -17.0 if dentro else -10.0
	p.play()
	notas_tocadas += 1

# ---------------------------------------------------------------- pasaje interactivo (violín del jugador)

## Se sienta el jugador en la silla del solista (Asientos.sentado_en "ENSAYO_VIOLIN"): primero elige la pieza.
func _on_sentado(clave: String) -> void:
	if clave == "ENSAYO_VIOLIN":
		abrir_selector()

## Selector rápido de pieza (1 / 2 o clic): Preludio Universitario (70 BPM) y Allegro de Cuerdas (95 BPM).
func abrir_selector() -> bool:
	if solo_activo or selector_abierto or location.player == null:
		return false
	selector_abierto = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _selector_ui == null:
		_selector_ui = CanvasLayer.new()
		_selector_ui.layer = 46
		add_child(_selector_ui)
		var cont := CenterContainer.new()
		cont.set_anchors_preset(Control.PRESET_FULL_RECT)
		cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_selector_ui.add_child(cont)
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UiStyle.panel())
		cont.add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 10)
		panel.add_child(vb)
		vb.add_child(UiStyle.label("🎻 ¿Qué pieza ensayas con la orquesta?", 24, Color(1.0, 0.9, 0.6)))
		for i in PIEZAS.size():
			var b := UiStyle.button("%d · %s (%d BPM, %d notas)" % [i + 1, PIEZAS[i]["nombre"], int(PIEZAS[i]["bpm"]), (PIEZAS[i]["notas"] as Array).size()], 440)
			b.name = "Pieza%d" % i
			b.pressed.connect(elegir_pieza.bind(i))
			vb.add_child(b)
		var cancelar := UiStyle.button("Levantarme (Esc)", 440)
		cancelar.pressed.connect(cancelar_selector)
		vb.add_child(cancelar)
		vb.add_child(UiStyle.label("Teclas 1-4 / A-S-D-F = La · Do · Re · Mi. Cada círculo de la partitura pide una nota.", 14, Color(1, 1, 1, 0.6)))
	_selector_ui.visible = true
	return true

func elegir_pieza(i: int) -> bool:
	if not selector_abierto or i < 0 or i >= PIEZAS.size():
		return false
	selector_abierto = false
	_selector_ui.visible = false
	return iniciar_pasaje(i)

func cancelar_selector() -> void:
	if not selector_abierto:
		return
	selector_abierto = false
	_selector_ui.visible = false
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if asientos != null and asientos.sentado:
		asientos.levantar()

func iniciar_pasaje(pieza := 0) -> bool:
	if solo_activo or location.player == null or interior == null or not is_instance_valid(interior):
		return false
	pieza_actual = clampi(pieza, 0, PIEZAS.size() - 1)
	bpm = float(PIEZAS[pieza_actual]["bpm"])
	secuencia = (PIEZAS[pieza_actual]["notas"] as Array).duplicate()
	n_pulsos = secuencia.size()
	solo_activo = true
	aciertos = 0
	notas_libres = 0
	ultima_nota = -1
	ultimo_resultado = 0
	pulso_estado.clear()
	for i in n_pulsos:
		pulso_estado.append(0)
	_t_solo = -PREPARACION
	_t_fin = 0.0
	_arco_dir = 1.0
	_arco_prog = 1.0
	_arco_amp = 0.0
	GameUI.guia_open = true
	var j = location.player
	j._avatar.tocando_violin = true
	j._avatar.visible = true
	_cam_solo = Camera3D.new()
	_cam_solo.name = "CamaraEscenario"
	_cam_solo.fov = 52.0
	_cam_solo.environment = interior.entorno
	interior.add_child(_cam_solo)
	var y: float = interior.to_local(j.global_position).y - 0.9
	var cen: Dictionary = RegistroCampus.ensayo()["escenario_local"]
	var base_c := Vector3(float(cen["x"]), y, float(cen["z"]))
	_cam_solo.position = base_c + _rot(-4.5, 3.4) + Vector3(0, 1.1 + 0.9, 0)
	_cam_solo.look_at(interior.to_global(base_c + _rot(-0.3, -0.2) + Vector3(0, 1.0, 0)))
	_cam_solo.current = true
	_construir_ui()
	_ui_solo.visible = true
	_actualizar_ui()
	GameUI.toast("🎻 %s · toca la nota de cada círculo (1-4 o A S D F)" % PIEZAS[pieza_actual]["nombre"], 3.0)
	return true

func _construir_ui() -> void:
	if _ui_solo != null:
		return
	_ui_solo = CanvasLayer.new()
	_ui_solo.layer = 45
	add_child(_ui_solo)
	var cont := CenterContainer.new()
	cont.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	cont.offset_top = -270.0
	cont.offset_bottom = -16.0
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_solo.add_child(cont)
	var panel := PanelContainer.new()
	var sb := UiStyle.panel()
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	cont.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	_titulo_ui = UiStyle.label("", 20, Color(1.0, 0.9, 0.6))
	_titulo_ui.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_titulo_ui)
	_partitura = Control.new()
	_partitura.name = "Partitura"
	_partitura.custom_minimum_size = Vector2(640, 168)
	_partitura.draw.connect(_dibujar_partitura)
	vb.add_child(_partitura)

func _x_pulso(k: int) -> float:
	var x0 := 112.0
	var x1 := _partitura.size.x - 30.0
	return x0 + (x1 - x0) * float(k) / maxf(float(n_pulsos - 1), 1.0)

func _y_nota(idx: int) -> float:
	var h := _partitura.size.y
	return 20.0 + (3 - idx) * (h - 40.0) / 3.0   # Mi arriba, La abajo

## Partitura de 4 líneas (una por nota): cada pulso es un círculo en la altura de su nota con el número de tecla; la línea dorada es el compás.
func _dibujar_partitura() -> void:
	var c := _partitura
	var fuente := ThemeDB.fallback_font
	var w := c.size.x
	for idx in 4:
		var y := _y_nota(idx)
		c.draw_line(Vector2(104.0, y), Vector2(w - 12.0, y), Color(1, 1, 1, 0.26), 2.0)
		c.draw_string(fuente, Vector2(4.0, y + 6.0), "%s  %s" % [NOMBRES_NOTAS[idx], TECLAS_NOTAS[idx]], HORIZONTAL_ALIGNMENT_LEFT, 96.0, 16, Color(1.0, 0.92, 0.7, 0.95) if idx == ultima_nota else Color(0.8, 0.88, 1.0, 0.85))
	for k in n_pulsos:
		var idx := int(secuencia[k])
		var p := Vector2(_x_pulso(k), _y_nota(idx))
		var col := Color(1, 1, 1, 0.9)
		var relleno := false
		if pulso_estado[k] == 1:
			col = Color(0.4, 1.0, 0.5)
			relleno = true
		elif pulso_estado[k] == 2:
			col = Color(1.0, 0.4, 0.35)
			relleno = true
		elif absf(_t_solo - _tiempo_pulso(k)) < 0.45:
			col = Color(1.0, 0.9, 0.4)
		if relleno:
			c.draw_circle(p, 14.0, col)
		else:
			c.draw_arc(p, 14.0, 0.0, TAU, 28, col, 3.0)
		c.draw_string(fuente, p + Vector2(-5.0, 6.0), str(idx + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.05, 0.05, 0.08) if relleno else col)
	# cursor del compás
	var t_total := _tiempo_pulso(n_pulsos - 1)
	if _t_solo > -0.6 and t_total > 0.0:
		var f := clampf(_t_solo / t_total, 0.0, 1.0)
		var cx := _x_pulso(0) + (_x_pulso(n_pulsos - 1) - _x_pulso(0)) * f
		c.draw_line(Vector2(cx, 6.0), Vector2(cx, c.size.y - 6.0), Color(1.0, 0.8, 0.3, 0.7), 2.0)

func _actualizar_ui() -> void:
	_titulo_ui.text = "🎻 %s · %d BPM · %d/%d aciertos" % [PIEZAS[pieza_actual]["nombre"], int(bpm), aciertos, n_pulsos]
	_partitura.queue_redraw()

func _tiempo_pulso(k: int) -> float:
	return float(k) * 60.0 / bpm

## Segundos hasta el siguiente pulso sin resolver (999 si ya no hay).
func tiempo_hasta_pulso() -> float:
	for k in n_pulsos:
		if pulso_estado.size() > k and pulso_estado[k] == 0:
			return _tiempo_pulso(k) - _t_solo
	return 999.0

## Nota (0-3) que pide el siguiente pulso sin resolver (-1 si ya no hay).
func nota_pedida() -> int:
	for k in n_pulsos:
		if pulso_estado.size() > k and pulso_estado[k] == 0:
			return int(secuencia[k])
	return -1

## Pulso pendiente dentro de la ventana de acierto (-1 si no hay).
func _pulso_en_ventana() -> int:
	for k in n_pulsos:
		if pulso_estado[k] != 0:
			continue
		var d := _tiempo_pulso(k) - _t_solo
		if absf(d) <= VENTANA:
			return k
		if d > VENTANA:
			return -1
	return -1

## Tecla de nota (0-3): suena esa nota del violín solista con su arco. Dentro de la ventana de un pulso es acierto si coincide con la
## nota pedida y fallo si no; fuera de las ventanas es tocar libremente. Devuelve 1 acierto · 2 nota equivocada · 0 libre · -1 inactivo.
func tocar_nota(idx: int) -> int:
	if not solo_activo or idx < 0 or idx > 3:
		return -1
	var k := _pulso_en_ventana()
	var res := 0
	if k >= 0:
		if int(secuencia[k]) == idx:
			pulso_estado[k] = 1
			aciertos += 1
			res = 1
		else:
			pulso_estado[k] = 2
			res = 2
	else:
		notas_libres += 1
	ultima_nota = idx
	ultimo_resultado = res
	_nota_solo(int(NOTAS_TECLAS[idx]) - (1 if res == 2 else 0), -8.0 if res != 2 else -24.0)
	# arco acorde a la nota: golpe alternado (arriba/abajo); las graves llevan arco largo y las agudas, corto
	_arco_dir = -_arco_dir
	_arco_prog = 0.0
	_arco_amp = lerpf(1.1, 0.6, float(idx) / 3.0)
	energia = 1.0
	_actualizar_ui()
	return res

func _nota_solo(midi: int, db: float) -> void:
	_voz_solo.pitch_scale = pow(2.0, float(midi - 60) / 12.0)
	_voz_solo.volume_db = db
	_voz_solo.play()

func _proceso_solo(delta: float) -> void:
	_t_solo += delta
	_arco_prog = minf(_arco_prog + delta * 1.7, 1.0)
	_arco_amp = maxf(_arco_amp - delta * 0.35, 0.0)
	var j = location.player
	if j != null:
		j._avatar.arco_fase = _arco_dir * (_arco_prog * PI - PI / 2.0)
		j._avatar.arco_energia = _arco_amp
	var pendientes := 0
	for k in n_pulsos:
		if pulso_estado[k] == 0:
			if _t_solo > _tiempo_pulso(k) + VENTANA:
				pulso_estado[k] = 2
				_nota_solo(int(NOTAS_TECLAS[int(secuencia[k])]) - 1, -28.0)   # nota apagada y desafinada
			else:
				pendientes += 1
	_actualizar_ui()
	if pendientes == 0:
		_t_fin += delta
		if _t_fin > 0.8:
			terminar_pasaje()

func terminar_pasaje() -> void:
	if not solo_activo:
		return
	solo_activo = false
	ultimo_completado = aciertos >= ACIERTOS_COMPLETAR
	var k := Horario.kardex_completar(Horario.kardex_global)
	if ultimo_completado:
		ensayos_completados += 1
		k["puntos_lince"] = int(k["puntos_lince"]) + 15
		k["cultura"] = int(k["cultura"]) + 1
		GameUI.toast("🎻 ¡Ensayo completado! %d/%d · +15 Puntos Lince · participación cultural" % [aciertos, n_pulsos], 4.0)
	else:
		k["puntos_lince"] = int(k["puntos_lince"]) + 3
		GameUI.toast("🎻 %d/%d: sigue practicando · +3 Puntos Lince" % [aciertos, n_pulsos], 3.5)
	if aciertos >= ACIERTOS_INSIGNIA:
		k["violin_6"] = int(k["violin_6"]) + 1
	Insignias.revisar()
	var j = location.player
	if j != null:
		j._avatar.tocando_violin = false
		j._avatar.arco_energia = 0.0
	if _cam_solo != null and is_instance_valid(_cam_solo):
		_cam_solo.queue_free()
	if j != null:
		j._update_camera()
	if _ui_solo != null:
		_ui_solo.visible = false
	GameUI.guia_open = false
	if asientos != null and asientos.sentado:
		asientos.levantar()

func _input(event: InputEvent) -> void:
	if not (solo_activo or selector_abierto) or (event is InputEventKey and (event as InputEventKey).echo):
		return
	if selector_abierto and event.is_action_pressed("ui_cancel"):
		cancelar_selector()
		get_viewport().set_input_as_handled()
		return
	for i in 4:
		if event.is_action_pressed("nota_violin_%d" % i):
			if selector_abierto:
				if i < PIEZAS.size():
					elegir_pieza(i)
			else:
				tocar_nota(i)
			get_viewport().set_input_as_handled()
			return
