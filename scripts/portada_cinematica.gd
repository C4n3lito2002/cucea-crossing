class_name PortadaCinematica
extends CanvasLayer

## Portada cinematográfica 3D «Stylized Premium»: al iniciar el juego normalmente el campus ya vive de fondo (la partida más reciente, con tu avatar,
## la hora y el clima reales) y una cámara orbita despacio alrededor del avatar con profundidad de campo suave (el fondo se desenfoca).
## Encima, un menú limpio: Continuar en el Campus · Reiniciar Semestre · Opciones. «Continuar» hace una transición suave de la cámara hacia la
## cámara del jugador (y apaga el desenfoque) y devuelve el control. Se desactiva sola en headless/E2E (0 segundos de más) y con SIN_PORTADA=1.

## El arranque (menú principal) pide la portada al cargar el campus.
static var pendiente := false
static var mostrada := false

signal transicion_terminada

const RADIO := 40.0
const ALTURA := 21.0
const VELOCIDAD_ORBITA := 0.06           # rad/s
const DURACION_TRANSICION := 1.9         # mínimo; el viaje largo hasta el avatar dura hasta 3.6 s (≈ 60 m/s)

var location: Location
var activa := false
var en_transicion := false
var camara: Camera3D
var atributos: CameraAttributesPractical
var _t := 0.0
var _dur := DURACION_TRANSICION
var _centro := Vector3.ZERO
var _angulo := 0.0
var _p := 0.0
var _desde_pos := Vector3.ZERO
var _desde_quat := Quaternion.IDENTITY
var _desde_fov := 70.0
var _ocultos: Array = []                 # [Control/CanvasLayer, visible_previo]
var _raiz: Control
var _menu: VBoxContainer
var _opciones: OptionsPanel
var _confirmar: VBoxContainer
var confirmando := false
var _etq_estado: Label
var _boton_continuar: Button

static func disponible() -> bool:
	return DisplayServer.get_name() != "headless" and OS.get_environment("SIN_PORTADA") == ""

## ¿Debe mostrarse al cargar el campus ahora?
static func debe_mostrarse() -> bool:
	return pendiente and not mostrada and disponible()

## Monta la portada sobre `loc` (ya con el jugador creado). `forzar` ignora headless (pruebas).
static func montar(loc: Location, forzar := false) -> PortadaCinematica:
	if loc == null or loc.player == null or (not forzar and not disponible()):
		return null
	var p := PortadaCinematica.new()
	p.name = "PortadaCinematica"
	p.location = loc
	loc.add_child(p)
	return p

func _ready() -> void:
	layer = 120
	# plano general: la cámara se mece sobre el jardín central (campus abierto y despejado) mirando hacia el centro del campus; el avatar
	# queda fuera de cuadro y la transición de «Continuar» viaja hasta él
	_centro = RegistroCampus.jardin_central() + Vector3(0, 3.5, 0)
	_angulo = PI * 0.12
	camara = Camera3D.new()
	camara.name = "CamaraPortada"
	camara.fov = 52.0
	camara.near = 0.1
	atributos = CameraAttributesPractical.new()
	atributos.dof_blur_far_enabled = true
	atributos.dof_blur_far_distance = RADIO + 30.0
	atributos.dof_blur_far_transition = 90.0
	atributos.dof_blur_near_enabled = true
	atributos.dof_blur_near_distance = 12.0
	atributos.dof_blur_near_transition = 14.0
	atributos.dof_blur_amount = 0.07
	camara.attributes = atributos
	location.add_child(camara)
	_colocar_camara(_centro, 0.0)
	camara.current = true
	_ocultar_interfaz()
	GameUI.guia_open = true        # bloquea al jugador mientras la portada está activa
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_construir_ui()
	activa = true

static func _pos_orbita(centro: Vector3, a: float, r: float, h: float) -> Vector3:
	return centro + Vector3(sin(a) * r, h, cos(a) * r)

func _colocar_camara(centro: Vector3, t: float) -> void:
	var r := RADIO + 1.0 * sin(t * 0.15)
	var h := ALTURA + 0.45 * sin(t * 0.23)
	var a := _angulo + 0.5 * sin(t * VELOCIDAD_ORBITA * 2.0)
	camara.global_position = _pos_orbita(centro, a, r, h)
	camara.look_at(centro + Vector3(0, 0.15, 0), Vector3.UP)

## Oculta la interfaz del juego (reloj, minimapa, avisos...) mientras dura la portada; se restaura al continuar.
func _ocultar_interfaz() -> void:
	_ocultos.clear()
	for nombre in ["_clock_panel", "_obj_panel", "_prompt_panel", "_toast_panel", "_dlg_panel", "_timer_label"]:
		var h := GameUI.get(nombre) as Control
		if h != null and h.visible:
			_ocultos.append([h, true])
			h.visible = false
	for h in location.get_children():
		if h is CanvasLayer and h != self and (h as CanvasLayer).visible:
			_ocultos.append([h, true])
			(h as CanvasLayer).visible = false

func _restaurar_interfaz() -> void:
	for par in _ocultos:
		if is_instance_valid(par[0]):
			par[0].visible = bool(par[1])
	_ocultos.clear()

func _construir_ui() -> void:
	_raiz = Control.new()
	_raiz.name = "Raiz"
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_raiz)
	# velo lateral: el menú se lee sin tapar el campus (degradado horizontal que se desvanece hacia la derecha)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.02, 0.04, 0.09, 0.82), Color(0.02, 0.04, 0.09, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var velo := TextureRect.new()
	velo.name = "Velo"
	velo.texture = tex
	velo.stretch_mode = TextureRect.STRETCH_SCALE
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.anchor_right = 0.55
	velo.offset_right = 0.0
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(velo)
	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	margen.add_theme_constant_override("margin_left", 64)
	margen.add_theme_constant_override("margin_top", 48)
	margen.add_theme_constant_override("margin_bottom", 48)
	margen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(margen)
	var vb := VBoxContainer.new()
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_theme_constant_override("separation", 12)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margen.add_child(vb)
	_menu = vb
	vb.add_child(UiStyle.label("CUCEA Crossing", 64))
	_etq_estado = UiStyle.label("", 20, Color(1.0, 0.86, 0.5))
	vb.add_child(_etq_estado)
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 14)
	vb.add_child(sep)
	_boton_continuar = _boton("Continuar", _texto_continuar(), continuar)
	_boton("Reiniciar", "Reiniciar Semestre", _abrir_reinicio)
	_boton("Opciones", "Opciones", _abrir_opciones)
	_opciones = OptionsPanel.new()
	_opciones.visible = false
	_opciones.cerrar.connect(_mostrar_menu)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(centro)
	centro.add_child(_opciones)
	# confirmación breve de «Reiniciar Semestre»
	_confirmar = VBoxContainer.new()
	_confirmar.name = "Confirmar"
	_confirmar.visible = false
	_confirmar.add_theme_constant_override("separation", 10)
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", UiStyle.panel())
	centro.add_child(cp)
	cp.add_child(_confirmar)
	cp.visible = false
	_confirmar.set_meta("panel", cp)
	_confirmar.add_child(UiStyle.label("¿Reiniciar el semestre?", 26, Color(1.0, 0.9, 0.6)))
	var aviso := UiStyle.label("Se borra el progreso de esta partida (Kardex, Puntos Lince, insignias y prendas) y vuelves al Lunes 07:30.", 17, Color.WHITE)
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aviso.custom_minimum_size = Vector2(460, 0)
	_confirmar.add_child(aviso)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	_confirmar.add_child(fila)
	var si := UiStyle.button("Sí, reiniciar", 210)
	si.name = "ConfirmarSi"
	si.pressed.connect(_reiniciar)
	fila.add_child(si)
	var no := UiStyle.button("Cancelar", 210)
	no.name = "ConfirmarNo"
	no.pressed.connect(_mostrar_menu)
	fila.add_child(no)
	_actualizar_estado()

func _boton(nombre: String, texto: String, accion: Callable) -> Button:
	var b := UiStyle.button(texto, 340)
	b.name = nombre
	b.pressed.connect(accion)
	_menu.add_child(b)
	return b

func _texto_continuar() -> String:
	if SaveGame.most_recent_slot() < 1:
		return "Empezar en el Campus"
	var dia: String = Horario.DIAS[TimeManager.day_of_week] if TimeManager.day_of_week < 5 else ["Sábado", "Domingo"][clampi(TimeManager.day_of_week - 5, 0, 1)]
	return "Continuar en el Campus (%s · %02d:%02d)" % [dia, int(TimeManager.hour), int((TimeManager.hour - int(TimeManager.hour)) * 60.0)]

func _actualizar_estado() -> void:
	if _boton_continuar != null and not en_transicion:
		_boton_continuar.text = _texto_continuar()
	var dia: String = Horario.DIAS[TimeManager.day_of_week] if TimeManager.day_of_week < 5 else ["Sábado", "Domingo"][clampi(TimeManager.day_of_week - 5, 0, 1)]
	_etq_estado.text = "%s · %02d:%02d · %s" % [dia, int(TimeManager.hour), int((TimeManager.hour - int(TimeManager.hour)) * 60.0), String(Clima.NOMBRES.get(Clima.estado, Clima.estado))]

func _mostrar_menu() -> void:
	confirmando = false
	_menu.visible = true
	_opciones.visible = false
	(_confirmar.get_meta("panel") as Control).visible = false
	_confirmar.visible = false

func _abrir_opciones() -> void:
	_menu.visible = false
	_opciones.visible = true

func _abrir_reinicio() -> void:
	confirmando = true
	_menu.visible = false
	(_confirmar.get_meta("panel") as Control).visible = true
	_confirmar.visible = true

## «Reiniciar Semestre» confirmado: restablece el progreso a Lunes 07:30 y recarga el campus limpio.
func _reiniciar() -> void:
	if not confirmando:
		return
	_restaurar_interfaz()
	GameUI.guia_open = false
	activa = false
	mostrada = true
	pendiente = false
	if camara != null and is_instance_valid(camara):
		camara.queue_free()
	camara = null
	SaveGame.reiniciar_semestre()
	queue_free()

func _process(delta: float) -> void:
	if not activa or location == null or location.player == null:
		return
	_t += delta
	for par in _ocultos:   # el HUD se vuelve a mostrar solo (reloj, avisos): se mantiene oculto mientras dura la portada
		if is_instance_valid(par[0]) and par[0].visible:
			par[0].visible = false
	var j = location.player
	if not en_transicion:
		_colocar_camara(_centro, _t)
		if _etq_estado != null and int(_t * 2.0) != int((_t - delta) * 2.0):
			_actualizar_estado()
		return
	# transición: la cámara viaja hasta la del jugador (posición, orientación y campo de visión) y el desenfoque se apaga
	_p = minf(_p + delta / _dur, 1.0)
	var s := smoothstep(0.0, 1.0, _p)
	var destino: Camera3D = j.camera_1st if j.first_person else j.camera_3rd
	var q_dest := destino.global_transform.basis.get_rotation_quaternion()
	camara.global_position = _desde_pos.lerp(destino.global_position, s)
	camara.quaternion = _desde_quat.slerp(q_dest, s)
	camara.fov = lerpf(_desde_fov, destino.fov, s)
	atributos.dof_blur_amount = lerpf(0.07, 0.0, s)
	_raiz.modulate.a = 1.0 - clampf(_p * 3.0, 0.0, 1.0)
	if _p >= 1.0:
		_terminar_transicion(destino)

## «Continuar en el Campus»: inicia la transición suave de la cámara hacia el avatar.
func continuar() -> bool:
	if not activa or en_transicion:
		return false
	en_transicion = true
	_p = 0.0
	_desde_pos = camara.global_position
	_desde_quat = camara.global_transform.basis.get_rotation_quaternion()
	_desde_fov = camara.fov
	_dur = clampf(camara.global_position.distance_to(location.player.global_position) / 60.0, DURACION_TRANSICION, 3.6)
	for b in _menu.get_children():
		if b is Button:
			(b as Button).disabled = true
	return true

func _terminar_transicion(destino: Camera3D) -> void:
	activa = false
	en_transicion = false
	destino.current = true
	if camara != null and is_instance_valid(camara):
		camara.attributes = null
		camara.queue_free()
		camara = null
	atributos = null
	_restaurar_interfaz()
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	mostrada = true
	pendiente = false
	GameUI.toast("Explora el campus · Esc: pausa · O: celular · B: guía · J: horario · M: minimapa · P: modo foto", 5.0)
	transicion_terminada.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if activa and event.is_action_pressed("ui_cancel") and not _menu.visible:
		_mostrar_menu()
		get_viewport().set_input_as_handled()
	elif activa and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()   # Esc no abre la pausa durante la portada
