class_name ModoFoto
extends CanvasLayer

## Modo Foto / Inspector de campus (tecla P): la cámara se desacopla del jugador y vuela suave (WASD, Q/E bajan y suben, Shift rápido,
## rueda del mouse = zoom/FOV, arrastrar con el botón derecho = mirar; con la interfaz oculta el mouse queda capturado para mirar).
## Profundidad de campo (CameraAttributesPractical): enfoque automático al centro de la pantalla o manual, e intensidad del bokeh.
## Mini-panel para cambiar en vivo la hora del día y el clima. H oculta la interfaz; Espacio / Enter guardan una captura limpia
## (user://fotos/, y docs/ si se juega desde el editor); P o Esc salen y se restaura todo (cámara, hora, clima, entrada del jugador).

var location: Location
var activo := false
var camara: Camera3D
var atributos: CameraAttributesPractical
var ui_visible := true
var enfoque_auto := true
var distancia_enfoque := 10.0
var intensidad := 0.5
var ultima_foto := ""

## Onion Skin (calco): R carga la siguiente imagen de referencia (mapas de `mapas cucea/` y fotos/fotogramas de `referencias_cucea/`) superpuesta a la
## vista con opacidad regulable (10-90 %) y las coordenadas de la cámara; se oculta sola al tomar la foto (Espacio/Enter) y con H.
## Shift+R = imagen anterior; [ y ] bajan/suben la opacidad. Para alinear el 3D con una foto o mapa real.
const CARPETAS_REF := ["res://mapas cucea", "res://referencias_cucea"]
const EXT_REF := ["png", "jpg", "jpeg", "webp"]
const MAX_REF := 600
static var carpetas_extra: Array[String] = []     # (pruebas) carpetas absolutas adicionales
var onion_lista: Array[String] = []
var onion_idx := -1                                # -1 = apagado
var onion_opacidad := 0.5
var onion_nombre := ""
var _onion_rect: TextureRect
var _etq_coord: Label
var _o_onion: OptionButton
var _s_onion: HSlider
var _onion_cache: Dictionary = {}

var _panel: PanelContainer
var _etq_ayuda: Label
var _s_hora: HSlider
var _o_clima: OptionButton
var _s_dof: HSlider
var _c_auto: CheckButton
var _s_dist: HSlider
var _previo := {}
var _yaw := 0.0
var _pitch := 0.0
var _vel := Vector3.ZERO
var _t_enfoque := 0.0

func _ready() -> void:
	layer = 70
	if not InputMap.has_action("modo_foto"):
		InputMap.add_action("modo_foto")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_P
		InputMap.action_add_event("modo_foto", ev)
	_construir_ui()
	_panel.visible = false
	_etq_ayuda.visible = false

# ---------------------------------------------------------------- Onion Skin (calco de mapas y fotos de referencia)

func _poblar_onion() -> void:
	if _o_onion == null or _o_onion.item_count > 1:
		return
	for r in listar_referencias():
		_o_onion.add_item(r.get_file())
	_o_onion.select(onion_idx + 1)

## Imágenes de referencia disponibles (rutas absolutas): primero los mapas oficiales y capturas, luego las fotos y fotogramas.
func listar_referencias(forzar := false) -> Array[String]:
	if not onion_lista.is_empty() and not forzar:
		return onion_lista
	var res: Array[String] = []
	var carpetas: Array[String] = []
	for c in CARPETAS_REF:
		carpetas.append(ProjectSettings.globalize_path(c))
	carpetas.append_array(carpetas_extra)
	for c in carpetas:
		_recoger(c, res, 0)
	res.sort_custom(func(a: String, b: String) -> bool:
		var fa := a.get_file().to_lower()
		var fb := b.get_file().to_lower()
		var ma := 0 if (fa.contains("mapa") or fa.contains("nombres") or fa.contains("ubicacion")) else 1
		var mb := 0 if (fb.contains("mapa") or fb.contains("nombres") or fb.contains("ubicacion")) else 1
		return ma < mb if ma != mb else a < b)
	onion_lista = res.slice(0, MAX_REF)
	return onion_lista

func _recoger(dir: String, res: Array[String], prof: int) -> void:
	var da := DirAccess.open(dir)
	if da == null or prof > 4:
		return
	for f in da.get_files():
		if EXT_REF.has(f.get_extension().to_lower()):
			res.append(dir.path_join(f))
	for d in da.get_directories():
		if not d.begins_with("."):
			_recoger(dir.path_join(d), res, prof + 1)

## Carga la imagen `i` de la lista como calco (−1 = apagar). Las imágenes enormes se reducen a 2048 px para no gastar memoria de video.
func onion_cargar(i: int) -> bool:
	var lista := listar_referencias()
	if i < 0 or i >= lista.size():
		onion_idx = -1
		onion_nombre = ""
		_onion_rect.texture = null
		_onion_rect.visible = false
		if _o_onion != null:
			_o_onion.select(0)
		return false
	var ruta := lista[i]
	var tex: Texture2D = _onion_cache.get(ruta)
	if tex == null:
		var img := Image.load_from_file(ruta)
		if img == null or img.is_empty():
			return false
		var m := maxi(img.get_width(), img.get_height())
		if m > 2048:
			var f := 2048.0 / float(m)
			img.resize(maxi(int(img.get_width() * f), 1), maxi(int(img.get_height() * f), 1), Image.INTERPOLATE_BILINEAR)
		tex = ImageTexture.create_from_image(img)
		if _onion_cache.size() > 6:
			_onion_cache.clear()
		_onion_cache[ruta] = tex
	onion_idx = i
	onion_nombre = ruta.get_file()
	_onion_rect.texture = tex
	_actualizar_onion_visible()
	if _o_onion != null:
		_o_onion.select(i + 1)
	return true

## R: siguiente imagen (la última pasa a «apagado»); Shift+R: anterior.
func onion_siguiente(paso := 1) -> void:
	var n := listar_referencias().size()
	if n == 0:
		GameUI.toast("No hay imágenes en mapas cucea/ ni referencias_cucea/", 2.5)
		return
	var nuevo := onion_idx + paso
	if nuevo >= n:
		nuevo = -1
	elif nuevo < -1:
		nuevo = n - 1
	onion_cargar(nuevo)
	if onion_idx >= 0:
		GameUI.toast("🧅 Calco %d/%d: %s · [ ] opacidad" % [onion_idx + 1, n, onion_nombre], 2.0)

func onion_set_opacidad(v: float) -> void:
	onion_opacidad = clampf(v, 0.1, 0.9)
	_onion_rect.modulate.a = onion_opacidad
	if _s_onion != null:
		_s_onion.set_value_no_signal(onion_opacidad * 100.0)

func onion_visible() -> bool:
	return _onion_rect != null and _onion_rect.visible

func _actualizar_onion_visible() -> void:
	_onion_rect.visible = activo and ui_visible and onion_idx >= 0 and _onion_rect.texture != null
	_onion_rect.modulate.a = onion_opacidad

## Texto de la cámara: posición (x, y, z), rotación (guiñada/cabeceo en grados, rumbo respecto al norte real) y campo de visión.
func texto_camara() -> String:
	if camara == null:
		return ""
	var p := camara.global_position
	var yaw := rad_to_deg(camara.global_rotation.y)
	var pitch := rad_to_deg(camara.global_rotation.x)
	var rumbo := fposmod(-yaw + RegistroCampus.rumbo_cuadricula(), 360.0)   # 0° = norte real, 90° = este
	return "x %.1f  y %.1f  z %.1f   ·   rot %.0f° / %.0f°  (rumbo %.0f°)   ·   FOV %.0f°" % [p.x, p.y, p.z, yaw, pitch, rumbo, camara.fov]

# ---------------------------------------------------------------- activar / salir

func activar() -> bool:
	if activo or location == null or location.player == null or GameUI.input_locked:
		return false
	var cam_prev := get_viewport().get_camera_3d()
	_previo = {"hora": TimeManager.hour, "modo": Clima.modo, "estado": Clima.estado, "camara": cam_prev, "escala": TimeManager.time_scale}
	camara = Camera3D.new()
	camara.name = "CamaraDron"
	camara.fov = 70.0
	camara.far = 1200.0
	if cam_prev != null:
		camara.global_transform = cam_prev.global_transform
		camara.fov = cam_prev.fov
		camara.environment = cam_prev.environment
		_yaw = cam_prev.global_rotation.y
		_pitch = cam_prev.global_rotation.x
	location.add_child(camara)
	if cam_prev != null:
		camara.global_transform = cam_prev.global_transform
	atributos = CameraAttributesPractical.new()
	camara.attributes = atributos
	_aplicar_dof()
	camara.current = true
	activo = true
	GameUI.foto_open = true
	ui_visible = true
	_vel = Vector3.ZERO
	_s_hora.set_value_no_signal(TimeManager.hour)
	_o_clima.select(maxi(["despejado", "nublado", "lluvia", "tormenta"].find(Clima.estado), 0))
	_s_dof.set_value_no_signal(intensidad)
	_c_auto.set_pressed_no_signal(enfoque_auto)
	_s_dist.set_value_no_signal(distancia_enfoque)
	_s_dist.editable = not enfoque_auto
	_poblar_onion()
	_mostrar_ui(true)
	return true

func salir() -> void:
	if not activo:
		return
	activo = false
	GameUI.foto_open = false
	var j = location.player
	var vuelve: Camera3D = j.camera_1st if j.first_person else j.camera_3rd
	if vuelve != null:
		vuelve.current = true
	if camara:
		camara.queue_free()
		camara = null
	atributos = null
	TimeManager.hour = float(_previo["hora"])
	Clima.forzar(String(_previo["estado"]))
	Clima.set_modo(String(_previo["modo"]))
	_panel.visible = false
	_etq_ayuda.visible = false
	_onion_rect.visible = false
	_etq_coord.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _mostrar_ui(v: bool) -> void:
	ui_visible = v
	_panel.visible = v
	_etq_ayuda.visible = v
	_etq_coord.visible = v and activo
	_actualizar_onion_visible()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if v else Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- profundidad de campo

func _aplicar_dof() -> void:
	if atributos == null:
		return
	var d := maxf(distancia_enfoque, 0.5)
	atributos.dof_blur_far_enabled = true
	atributos.dof_blur_far_distance = d * 1.15
	atributos.dof_blur_far_transition = maxf(d * 1.6, 5.0)
	atributos.dof_blur_near_enabled = true
	atributos.dof_blur_near_distance = maxf(d * 0.7, 0.4)
	atributos.dof_blur_near_transition = maxf(d * 0.6, 0.8)
	atributos.dof_blur_amount = intensidad * 0.25

## Enfoque automático: rayo al centro de la pantalla.
func _enfocar_centro() -> void:
	var desde := camara.global_position
	var hasta := desde - camara.global_transform.basis.z * 400.0
	var q := PhysicsRayQueryParameters3D.create(desde, hasta)
	q.exclude = [location.player.get_rid()]
	var r := camara.get_world_3d().direct_space_state.intersect_ray(q)
	var d: float = desde.distance_to(r["position"]) if not r.is_empty() else 120.0
	distancia_enfoque = lerpf(distancia_enfoque, clampf(d, 0.8, 200.0), 0.6)
	_aplicar_dof()

# ---------------------------------------------------------------- entrada

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("modo_foto"):
		if activo:
			salir()
		else:
			activar()
		get_viewport().set_input_as_handled()
		return
	if not activo:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_H:
			_mostrar_ui(not ui_visible)
			get_viewport().set_input_as_handled()
		elif k.physical_keycode == KEY_R:
			onion_siguiente(-1 if k.shift_pressed else 1)
			get_viewport().set_input_as_handled()
		elif k.physical_keycode == KEY_BRACKETLEFT or k.physical_keycode == KEY_BRACKETRIGHT:
			onion_set_opacidad(onion_opacidad + (0.1 if k.physical_keycode == KEY_BRACKETRIGHT else -0.1))
			get_viewport().set_input_as_handled()
		elif k.physical_keycode == KEY_SPACE or k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER:
			capturar()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			camara.fov = clampf(camara.fov - 4.0, 15.0, 100.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camara.fov = clampf(camara.fov + 4.0, 15.0, 100.0)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			var sens := 0.0028 * (camara.fov / 70.0)
			_yaw -= mm.relative.x * sens
			_pitch = clampf(_pitch - mm.relative.y * sens, -1.5, 1.5)

func _input(event: InputEvent) -> void:
	if activo and event.is_action_pressed("ui_cancel"):
		salir()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not activo or camara == null:
		return
	camara.rotation = Vector3(_pitch, _yaw, 0.0)
	if _etq_coord.visible:
		_etq_coord.text = texto_camara()
	var entrada := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var vertical := 0.0
	if Input.is_physical_key_pressed(KEY_E):
		vertical += 1.0
	if Input.is_physical_key_pressed(KEY_Q):
		vertical -= 1.0
	var rapido := 3.2 if Input.is_action_pressed("run") else 1.0
	var obj := (camara.global_transform.basis * Vector3(entrada.x, 0.0, entrada.y) + Vector3(0, vertical, 0)) * 7.0 * rapido
	_vel = _vel.lerp(obj, clampf(delta * 5.0, 0.0, 1.0))   # vuelo suave
	camara.global_position += _vel * delta
	_t_enfoque -= delta
	if _t_enfoque <= 0.0:
		_t_enfoque = 0.1
		if enfoque_auto:
			_enfocar_centro()
			_s_dist.set_value_no_signal(distancia_enfoque)

# ---------------------------------------------------------------- captura

## Guarda una captura limpia (sin interfaz). Devuelve la ruta ("" si no se pudo: p. ej. sin render en modo headless).
## La foto sale limpia: oculta el panel, la ayuda, el calco Onion Skin y las coordenadas (devuelve lo que estaba visible para restaurarlo).
func _ocultar_para_foto() -> Dictionary:
	var estado := {"ui": ui_visible, "onion": _onion_rect.visible}
	_panel.visible = false
	_etq_ayuda.visible = false
	_onion_rect.visible = false
	_etq_coord.visible = false
	return estado

func _restaurar_tras_foto(estado: Dictionary) -> void:
	if not activo:
		return
	_panel.visible = bool(estado["ui"])
	_etq_ayuda.visible = bool(estado["ui"])
	_etq_coord.visible = bool(estado["ui"])
	_onion_rect.visible = bool(estado["onion"])

func capturar() -> String:
	if DisplayServer.get_name() == "headless":   # sin render no hay imagen que guardar (y frame_post_draw nunca se emite)
		ultima_foto = ""
		return ""
	var estado_ui := _ocultar_para_foto()
	var estaba: bool = estado_ui["ui"]
	var ocultos: Array[CanvasLayer] = []   # captura limpia: sin minimapa ni avisos del campus
	for nombre in ["minimapa", "horario", "guia"]:
		var n: Variant = location.get(nombre)
		if n is CanvasLayer and (n as CanvasLayer).visible:
			(n as CanvasLayer).visible = false
			ocultos.append(n)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	for n in ocultos:
		n.visible = true
	var ruta := FotoMeta.guardar(img, camara.global_position if camara != null else location.player.global_position)
	_restaurar_tras_foto(estado_ui)
	ultima_foto = ruta
	GameUI.toast("📷 Foto guardada: %s" % ruta.get_file() if ruta != "" else "No se pudo guardar la foto", 2.5)
	return ruta

# ---------------------------------------------------------------- panel

func _construir_ui() -> void:
	_panel = PanelContainer.new()
	var sb := UiStyle.panel()
	sb.bg_color = Color(0.04, 0.06, 0.09, 0.85)
	sb.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.position = Vector2(-20, 70)
	add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.custom_minimum_size = Vector2(330, 0)
	_panel.add_child(vb)
	vb.add_child(UiStyle.label("📷 Modo foto", 22, Color(0.55, 0.9, 1.0)))
	vb.add_child(UiStyle.label("Hora del día", 15, Color(1, 1, 1, 0.75)))
	_s_hora = HSlider.new()
	_s_hora.min_value = 0.0
	_s_hora.max_value = 24.0
	_s_hora.step = 0.25
	_s_hora.value_changed.connect(func(v): TimeManager.hour = clampf(v, 0.0, 23.99))
	vb.add_child(_s_hora)
	vb.add_child(UiStyle.label("Clima", 15, Color(1, 1, 1, 0.75)))
	_o_clima = OptionButton.new()
	for n in ["Despejado", "Nublado", "Lluvia", "Tormenta"]:
		_o_clima.add_item(n)
	_o_clima.item_selected.connect(func(i): Clima.forzar(["despejado", "nublado", "lluvia", "tormenta"][i]))
	vb.add_child(_o_clima)
	vb.add_child(UiStyle.label("Profundidad de campo (bokeh)", 15, Color(1, 1, 1, 0.75)))
	_s_dof = HSlider.new()
	_s_dof.min_value = 0.0
	_s_dof.max_value = 1.0
	_s_dof.step = 0.05
	_s_dof.value_changed.connect(func(v):
		intensidad = v
		_aplicar_dof())
	vb.add_child(_s_dof)
	_c_auto = CheckButton.new()
	_c_auto.text = "Enfoque automático (centro)"
	_c_auto.toggled.connect(func(p):
		enfoque_auto = p
		_s_dist.editable = not p)
	vb.add_child(_c_auto)
	vb.add_child(UiStyle.label("Distancia de enfoque (manual)", 15, Color(1, 1, 1, 0.75)))
	_s_dist = HSlider.new()
	_s_dist.min_value = 1.0
	_s_dist.max_value = 120.0
	_s_dist.step = 0.5
	_s_dist.value_changed.connect(func(v):
		distancia_enfoque = v
		_aplicar_dof())
	vb.add_child(_s_dist)
	vb.add_child(UiStyle.label("Calco Onion Skin (R) · opacidad", 15, Color(1, 1, 1, 0.75)))
	_o_onion = OptionButton.new()
	_o_onion.name = "OnionSelector"
	_o_onion.add_item("Apagado")
	_o_onion.fit_to_longest_item = false
	_o_onion.custom_minimum_size = Vector2(300, 32)
	_o_onion.clip_text = true
	_o_onion.item_selected.connect(func(i): onion_cargar(i - 1))
	vb.add_child(_o_onion)
	_s_onion = HSlider.new()
	_s_onion.name = "OnionOpacidad"
	_s_onion.min_value = 10.0
	_s_onion.max_value = 90.0
	_s_onion.step = 5.0
	_s_onion.value = onion_opacidad * 100.0
	_s_onion.value_changed.connect(func(v): onion_set_opacidad(v / 100.0))
	vb.add_child(_s_onion)
	_onion_rect = TextureRect.new()
	_onion_rect.name = "OnionCalco"
	_onion_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_onion_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_onion_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_onion_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_onion_rect.visible = false
	add_child(_onion_rect)
	move_child(_onion_rect, 0)
	_etq_coord = UiStyle.label("", 16, Color(1.0, 0.95, 0.6))
	_etq_coord.name = "CoordCamara"
	_etq_coord.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_etq_coord.position = Vector2(20, 14)
	_etq_coord.visible = false
	add_child(_etq_coord)
	_etq_ayuda = UiStyle.label("WASD mover · Q/E bajar/subir · Shift rápido · rueda: zoom · clic derecho: mirar\nR: calco (Shift+R anterior) · [ ] opacidad · H: ocultar interfaz · Espacio/Enter: guardar foto · P/Esc: salir", 15, Color(1, 1, 1, 0.8))
	_etq_ayuda.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_etq_ayuda.position = Vector2(20, -64)
	_etq_ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_etq_ayuda)
