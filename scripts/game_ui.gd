extends CanvasLayer

## Autoload "GameUI": toda la interfaz de juego se construye por código.
##  - Aviso de interacción "[E] ..." (zonas InteractionZone)
##  - Caja de diálogo con efecto de máquina de escribir
##  - Panel de objetivo + temporizador, reloj del juego
##  - Avisos (toast), tarjeta de ubicación, fundido a negro
##  - Overlay con botón (fracaso/reintento, fin de capítulo)

## Se emite al guardar una captura (Modo Foto o foto de las letras CUCEA): el celular Lince refresca su Galería.
signal foto_guardada(ruta: String)
signal dialogue_finished
signal _line_done

const CHARS_PER_SECOND := 55.0

var dialogue_active := false
var overlay_active := false
var transitioning := false
var phone_open := false
## Guía del campus (B / Tab) abierta: bloquea al jugador igual que el celular.
var guia_open := false
## Modo Foto / cámara dron (P) activo: el jugador no se mueve.
var foto_open := false
## true desde que carga la escena de arranque hasta que termina el primer diálogo.
var intro_lock := false
## El tiempo de los objetivos se detiene mientras esto sea true.
var world_paused: bool:
	get:
		return dialogue_active or overlay_active or transitioning or intro_lock
## El jugador y las zonas se bloquean mientras esto sea true (incluye el celular).
var input_locked: bool:
	get:
		return world_paused or phone_open or guia_open or foto_open

var timer_prefix := "Puerta cierra en"
var _lince: CanvasLayer

var _zones: Array = []
var _active_zone: Node = null

var _typing := false
var _chars := 0.0

var _prompt_panel: PanelContainer
var _prompt_label: Label
var _dlg_panel: PanelContainer
var _dlg_name: Label
var _dlg_text: Label
var _obj_panel: PanelContainer
var _obj_label: Label
var _timer_label: Label
var _clock_label: Label
var _clock_panel: PanelContainer
var _toast_panel: PanelContainer
var _toast_label: Label
var _card_label: Label
var _fade: ColorRect
var _overlay: ColorRect
var _ov_title: Label
var _ov_message: Label
var _ov_button: Button

var _toast_tween: Tween
var _card_tween: Tween

func _ready() -> void:
	layer = 10
	_build_ui()
	_lince = preload("res://scripts/lince_app.gd").new()
	add_child(_lince)

# ---------------------------------------------------------------- construcción

func _panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.06, 0.09, 0.82)
	s.border_color = Color(1, 1, 1, 0.18)
	s.set_border_width_all(1)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(14)
	return s

func _ignore(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	_ignore(l)
	return l

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ignore(root)
	add_child(root)

	# --- Zona inferior: aviso de interacción + caja de diálogo
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_bottom", 36)
	_ignore(margin)
	root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_theme_constant_override("separation", 14)
	_ignore(vbox)
	margin.add_child(vbox)

	var prompt_center := CenterContainer.new()
	_ignore(prompt_center)
	vbox.add_child(prompt_center)
	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", _panel_style())
	_prompt_panel.visible = false
	_ignore(_prompt_panel)
	prompt_center.add_child(_prompt_panel)
	_prompt_label = _label("", 22)
	_prompt_panel.add_child(_prompt_label)

	_dlg_panel = PanelContainer.new()
	_dlg_panel.add_theme_stylebox_override("panel", _panel_style())
	_dlg_panel.custom_minimum_size = Vector2(0, 150)
	_dlg_panel.visible = false
	_ignore(_dlg_panel)
	vbox.add_child(_dlg_panel)
	var dvbox := VBoxContainer.new()
	_ignore(dvbox)
	_dlg_panel.add_child(dvbox)
	_dlg_name = _label("", 22, Color(1.0, 0.85, 0.4))
	dvbox.add_child(_dlg_name)
	_dlg_text = _label("", 22)
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dvbox.add_child(_dlg_text)
	var hint := _label("E / clic para continuar", 14, Color(1, 1, 1, 0.55))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dvbox.add_child(hint)

	# --- Objetivo + temporizador (arriba a la izquierda)
	_obj_panel = PanelContainer.new()
	_obj_panel.add_theme_stylebox_override("panel", _panel_style())
	_obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_obj_panel.offset_left = 20
	_obj_panel.offset_top = 20
	_obj_panel.visible = false
	_ignore(_obj_panel)
	root.add_child(_obj_panel)
	var ovbox := VBoxContainer.new()
	_ignore(ovbox)
	_obj_panel.add_child(ovbox)
	ovbox.add_child(_label("OBJETIVO", 13, Color(1.0, 0.85, 0.4)))
	_obj_label = _label("", 20)
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_label.custom_minimum_size = Vector2(340, 0)
	ovbox.add_child(_obj_label)
	_timer_label = _label("", 28, Color(1, 0.9, 0.5))
	_timer_label.visible = false
	ovbox.add_child(_timer_label)

	# --- Reloj (arriba a la derecha)
	_clock_panel = PanelContainer.new()
	_clock_panel.add_theme_stylebox_override("panel", _panel_style())
	_clock_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_clock_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_clock_panel.offset_right = -20
	_clock_panel.offset_top = 20
	_ignore(_clock_panel)
	root.add_child(_clock_panel)
	_clock_label = _label("", 20)
	_clock_panel.add_child(_clock_label)

	# --- Aviso breve (arriba al centro)
	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", _panel_style())
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.offset_top = 70
	_toast_panel.modulate.a = 0.0
	_ignore(_toast_panel)
	root.add_child(_toast_panel)
	_toast_label = _label("", 22)
	_toast_panel.add_child(_toast_label)

	# --- Tarjeta de ubicación (centro)
	_card_label = _label("", 44)
	_card_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card_label.add_theme_constant_override("outline_size", 8)
	_card_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_card_label.modulate.a = 0.0
	root.add_child(_card_label)

	# --- Fundido a negro
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ignore(_fade)
	root.add_child(_fade)

	# --- Overlay con botón (fracaso / fin de capítulo)
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.78)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	root.add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ignore(center)
	_overlay.add_child(center)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 18)
	ov.custom_minimum_size = Vector2(560, 0)
	_ignore(ov)
	center.add_child(ov)
	_ov_title = _label("", 46)
	_ov_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(_ov_title)
	_ov_message = _label("", 22, Color(1, 1, 1, 0.85))
	_ov_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ov_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ov.add_child(_ov_message)
	_ov_button = Button.new()
	_ov_button.custom_minimum_size = Vector2(220, 52)
	_ov_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_ov_button.add_theme_font_size_override("font_size", 22)
	ov.add_child(_ov_button)

# ---------------------------------------------------------------- zonas

func register_zone(zone: Node) -> void:
	if not _zones.has(zone):
		_zones.append(zone)

func unregister_zone(zone: Node) -> void:
	_zones.erase(zone)
	if _active_zone == zone:
		_active_zone = null

func _update_active_zone() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var best: Node = null
	var best_d := INF
	for z in _zones.duplicate():
		if not is_instance_valid(z):
			_zones.erase(z)
			continue
		var d := 0.0
		if player:
			d = z.global_position.distance_squared_to(player.global_position)
		if d < best_d:
			best_d = d
			best = z
	_active_zone = best
	var show := best != null and not input_locked
	_prompt_panel.visible = show
	if show:
		_prompt_label.text = "[E]  " + best.prompt_text

# ---------------------------------------------------------------- bucle / input

func _process(delta: float) -> void:
	_update_active_zone()
	var escena := get_tree().current_scene
	_clock_panel.visible = escena != null and escena.scene_file_path != Mission.SCENE_MENU and Mission.chapter_started
	_clock_label.text = "%s  %s" % [TimeManager.get_day_name(), TimeManager.get_time_string()]
	if _typing:
		_chars += delta * CHARS_PER_SECOND
		_dlg_text.visible_characters = int(_chars)
		if _dlg_text.visible_characters >= _dlg_text.text.length():
			_finish_typing()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("phone") and not world_paused:
		_lince.toggle()
		get_viewport().set_input_as_handled()
		return
	if phone_open:
		return
	if dialogue_active:
		var advance := event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			advance = true
		if advance:
			_advance_dialogue()
			get_viewport().set_input_as_handled()
		return
	if input_locked:
		return
	if event.is_action_pressed("interact") and _active_zone != null:
		get_viewport().set_input_as_handled()
		_active_zone.interact()

# ---------------------------------------------------------------- diálogo

## Muestra una lista de líneas y espera a que el jugador las pase todas.
## Cada línea es un String o un Dictionary {"who": "Valeria", "text": "..."}.
## Uso: await GameUI.show_dialogue([...])
func show_dialogue(lines: Array) -> void:
	if dialogue_active or lines.is_empty():
		return
	dialogue_active = true
	_dlg_panel.visible = true
	for line in lines:
		var who := ""
		var text := ""
		if line is Dictionary:
			who = str(line.get("who", ""))
			text = str(line.get("text", ""))
		else:
			text = str(line)
		_dlg_name.text = who
		_dlg_name.visible = who != ""
		_dlg_text.text = text
		_dlg_text.visible_characters = 0
		_chars = 0.0
		_typing = true
		await _line_done
	_dlg_panel.visible = false
	dialogue_active = false
	dialogue_finished.emit()

func _finish_typing() -> void:
	_typing = false
	_dlg_text.visible_characters = -1

func _advance_dialogue() -> void:
	if _typing:
		_finish_typing()
	else:
		_line_done.emit()

## Cierra el celular si está abierto.
func cerrar_celular() -> void:
	if phone_open:
		_lince.toggle()

## Limpia todo el estado de interfaz (al ir al menú, empezar o cargar una partida).
func reset_state() -> void:
	cerrar_celular()
	dialogue_active = false
	overlay_active = false
	transitioning = false
	intro_lock = false
	_typing = false
	_zones.clear()
	_active_zone = null
	_dlg_panel.visible = false
	_prompt_panel.visible = false
	_overlay.visible = false
	_toast_panel.modulate.a = 0.0
	_card_label.modulate.a = 0.0
	_fade.color.a = 0.0
	set_objective("")
	set_timer(-1.0)

# ---------------------------------------------------------------- objetivo / reloj

func set_objective(text: String) -> void:
	_obj_label.text = text
	_obj_panel.visible = text != ""

## Muestra el temporizador (segundos restantes). Negativo = ocultar.
func set_timer(seconds: float) -> void:
	if seconds < 0.0:
		_timer_label.visible = false
		return
	var s := int(ceil(seconds))
	_timer_label.text = "%s %d:%02d" % [timer_prefix, s / 60, s % 60]
	_timer_label.add_theme_color_override("font_color", Color(1, 0.35, 0.3) if seconds < 20.0 else Color(1, 0.9, 0.5))
	_timer_label.visible = true

# ---------------------------------------------------------------- avisos

func toast(text: String, seconds := 2.5) -> void:
	_toast_label.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.5)

func show_location(text: String) -> void:
	if text == "":
		return
	_card_label.text = text
	if _card_tween:
		_card_tween.kill()
	_card_tween = create_tween()
	_card_tween.tween_property(_card_label, "modulate:a", 1.0, 0.4)
	_card_tween.tween_interval(1.6)
	_card_tween.tween_property(_card_label, "modulate:a", 0.0, 0.8)

func fade_out(seconds := 0.4) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, seconds)
	await tw.finished

func fade_in(seconds := 0.5) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, seconds)
	await tw.finished

## Pantalla con título, mensaje y un botón. Espera a que se presione.
func show_overlay(title: String, message: String, button_text: String) -> void:
	if phone_open:
		_lince.toggle()
	_ov_title.text = title
	_ov_message.text = message
	_ov_button.text = button_text
	_overlay.visible = true
	overlay_active = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ov_button.grab_focus()
	await _ov_button.pressed
	_overlay.visible = false
	overlay_active = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
