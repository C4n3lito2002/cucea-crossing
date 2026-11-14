extends Control

## Menú principal: Continuar, Nueva partida, Cargar partida, Opciones, Salir.

var _menu: VBoxContainer
var _ranuras_nueva: SlotPicker
var _ranuras_cargar: SlotPicker
var _opciones: OptionsPanel
var _continuar: Button

func _ready() -> void:
	if PortadaCinematica.disponible() and not PortadaCinematica.mostrada and not PortadaCinematica.pendiente:
		_iniciar_portada()   # arranque normal: campus 3D en vivo con el menú encima (en headless/E2E se usa este menú de siempre)
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Settings.apply_graphics()
	GameUI.reset_state()
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.06, 0.1, 0.2), Color(0.12, 0.3, 0.35)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	var fondo := TextureRect.new()
	fondo.texture = tex
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(fondo)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 14)
	centro.add_child(_menu)
	_menu.add_child(UiStyle.label("CUCEA Crossing", 72))
	_menu.add_child(UiStyle.label("Capítulo 1 · Semana 1 (prototipo)" if Mission.historia_activa else "Exploración del campus (versión de desarrollo)", 22, Color(1, 1, 1, 0.7)))
	_menu.add_child(Control.new())
	_continuar = _boton("Continuar", "Continuar", _on_continuar)
	_boton("NuevaPartida", "Nueva partida", func(): _mostrar(_ranuras_nueva))
	_boton("CargarPartida", "Cargar partida", func(): _mostrar(_ranuras_cargar))
	_boton("Opciones", "Opciones", func(): _mostrar(_opciones))
	_boton("Salir", "Salir", func(): get_tree().quit())

	_ranuras_nueva = SlotPicker.new()
	_ranuras_nueva.modo = "new"
	_ranuras_nueva.elegido.connect(func(slot):
		SaveGame.slot_pendiente = slot
		Mission.travel(Mission.SCENE_CREADOR))
	_ranuras_nueva.cancelado.connect(_mostrar_menu)
	_ranuras_cargar = SlotPicker.new()
	_ranuras_cargar.modo = "load"
	_ranuras_cargar.elegido.connect(func(slot): SaveGame.load_slot(slot))
	_ranuras_cargar.cancelado.connect(_mostrar_menu)
	_opciones = OptionsPanel.new()
	_opciones.cerrar.connect(_mostrar_menu)
	for p in [_ranuras_nueva, _ranuras_cargar, _opciones]:
		p.visible = false
		centro.add_child(p)
	_actualizar_continuar()

func _boton(nombre: String, texto: String, accion: Callable) -> Button:
	var b := UiStyle.button(texto, 320)
	b.name = nombre
	b.pressed.connect(accion)
	_menu.add_child(b)
	return b

func _actualizar_continuar() -> void:
	_continuar.disabled = SaveGame.most_recent_slot() < 1

func _mostrar(panel: Control) -> void:
	_menu.visible = false
	for p in [_ranuras_nueva, _ranuras_cargar, _opciones]:
		p.visible = p == panel

func _mostrar_menu() -> void:
	for p in [_ranuras_nueva, _ranuras_cargar, _opciones]:
		p.visible = false
	_menu.visible = true
	_actualizar_continuar()

func _on_continuar() -> void:
	var slot := SaveGame.most_recent_slot()
	if slot > 0:
		SaveGame.load_slot(slot)

## Arranque normal: carga la partida más reciente (o una exploración nueva) y el campus muestra la portada cinematográfica.
func _iniciar_portada() -> void:
	PortadaCinematica.pendiente = true
	var ranura := SaveGame.most_recent_slot()
	if ranura >= 1 and String(SaveGame._read(ranura).get("scene", "")) == Mission.SCENE_CAMPUS_LIBRE:
		if await SaveGame.load_slot(ranura):
			return
	Profile.reset()
	Mission.iniciar_exploracion()
	await Mission.travel(Mission.SCENE_CAMPUS_LIBRE)
