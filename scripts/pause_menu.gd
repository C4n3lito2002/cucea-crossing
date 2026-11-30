extends CanvasLayer

## Autoload "PauseMenu": Esc pausa el juego (solo en partida). Reanudar, guardar (ranuras), opciones, menú principal, salir.

var paused := false

var _fondo: ColorRect
var _principal: PanelContainer
var _opciones: OptionsPanel
var _ranuras: SlotPicker
var _mensaje: Label
var _confirma := ""

func _ready() -> void:
	layer = 70   # por encima del HUD (Lince 60, Horario 58) para que el aviso de clase no se encime al panel de pausa; debajo de las insignias (90)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fondo = ColorRect.new()
	_fondo.color = Color(0, 0, 0, 0.6)
	_fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fondo.add_child(centro)

	_principal = PanelContainer.new()
	_principal.add_theme_stylebox_override("panel", UiStyle.panel())
	centro.add_child(_principal)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_principal.add_child(vb)
	vb.add_child(UiStyle.label("Pausa", 40, Color(1.0, 0.85, 0.4)))
	_boton(vb, "Reanudar", "Reanudar", resume)
	_boton(vb, "Guardar", "Guardar partida", _abrir_guardar)
	_boton(vb, "Camara", "Cámara: tercera persona", _alternar_camara)
	var clima_b := _boton(vb, "Clima", "Clima: Automático", _alternar_clima)
	clima_b.visible = not Mission.historia_activa
	var avanzar := _boton(vb, "AvanzarHora", "Avanzar el reloj 3 horas", _avanzar_hora)
	avanzar.visible = not Mission.historia_activa   # solo en exploración libre (para ver amanecer, tarde y noche)
	_boton(vb, "Opciones", "Opciones", _abrir_opciones)
	_boton(vb, "MenuPrincipal", "Menú principal", _al_menu)
	_boton(vb, "Salir", "Salir del juego", _salir)
	_mensaje = UiStyle.label("", 16, Color(0.7, 1.0, 0.7))
	vb.add_child(_mensaje)

	_opciones = OptionsPanel.new()
	_opciones.visible = false
	_opciones.cerrar.connect(_volver_principal)
	centro.add_child(_opciones)
	_ranuras = SlotPicker.new()
	_ranuras.modo = "save"
	_ranuras.visible = false
	_ranuras.elegido.connect(_guardar_en)
	_ranuras.cancelado.connect(_volver_principal)
	centro.add_child(_ranuras)
	_fondo.visible = false

func _boton(vb: VBoxContainer, nombre: String, texto: String, accion: Callable) -> Button:
	var b := UiStyle.button(texto, 300)
	b.name = nombre
	b.pressed.connect(accion)
	vb.add_child(b)
	return b

func puede_pausar() -> bool:
	return SaveGame.en_juego() and not GameUI.transitioning and not GameUI.overlay_active

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if paused:
		if _principal.visible:
			resume()
		else:
			_volver_principal()
		get_viewport().set_input_as_handled()
	elif GameUI.phone_open:
		GameUI.cerrar_celular()
		get_viewport().set_input_as_handled()
	elif puede_pausar():
		pause()
		get_viewport().set_input_as_handled()

func pause() -> void:
	if paused or not puede_pausar():
		return
	paused = true
	var btn_hora := _principal.find_child("AvanzarHora", true, false) as Button
	if btn_hora:
		btn_hora.visible = not Mission.historia_activa
	var btn_clima := _principal.find_child("Clima", true, false) as Button
	if btn_clima:
		btn_clima.visible = not Mission.historia_activa
	_texto_clima()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mensaje.text = ""
	_confirma = ""
	_volver_principal()
	_fondo.visible = true

func resume() -> void:
	if not paused:
		return
	paused = false
	get_tree().paused = false
	_fondo.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _alternar_clima() -> void:
	var i := Clima.MODOS.find(Clima.modo)
	Clima.set_modo(Clima.MODOS[(i + 1) % Clima.MODOS.size()])
	_texto_clima()

func _texto_clima() -> void:
	var b := _principal.find_child("Clima", true, false) as Button
	if b:
		b.text = "Clima: " + String(Clima.NOMBRES[Clima.modo])

func _avanzar_hora() -> void:
	TimeManager.hour += 3.0
	if TimeManager.hour >= 24.0:
		TimeManager.hour = fmod(TimeManager.hour, 24.0)
		TimeManager.day_of_week = (TimeManager.day_of_week + 1) % 7
	_mensaje.text = "Reloj: %s" % TimeManager.get_time_string()

func _alternar_camara() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("toggle_camera"):
		p.toggle_camera()
	_texto_camara()

func _texto_camara() -> void:
	var b := _principal.find_child("Camara", true, false) as Button
	if b:
		b.text = "Cámara: primera persona" if Settings.camara_primera else "Cámara: tercera persona"

func _volver_principal() -> void:
	_texto_camara()
	_opciones.visible = false
	_ranuras.visible = false
	_principal.visible = true

func _abrir_opciones() -> void:
	_principal.visible = false
	_opciones.visible = true

func _abrir_guardar() -> void:
	if not SaveGame.puede_guardar():
		_mensaje.text = "No se puede guardar durante un diálogo."
		return
	_principal.visible = false
	_ranuras.visible = true
	_ranuras.refrescar()

func _guardar_en(slot: int) -> void:
	if SaveGame.save(slot):
		_mensaje.text = "Partida guardada en la ranura %d." % slot
	else:
		_mensaje.text = "No se pudo guardar ahora."
	_volver_principal()

func _al_menu() -> void:
	if _confirma != "menu":
		_confirma = "menu"
		(_principal.find_child("MenuPrincipal", true, false) as Button).text = "¿Seguro? (se autoguarda)"
		return
	_confirma = ""
	if SaveGame.current_slot > 0 and SaveGame.puede_guardar():
		SaveGame.save(SaveGame.current_slot)
	resume()
	Mission.go_to_menu()

func _salir() -> void:
	if _confirma != "salir":
		_confirma = "salir"
		(_principal.find_child("Salir", true, false) as Button).text = "¿Seguro?"
		return
	if SaveGame.current_slot > 0 and SaveGame.puede_guardar():
		SaveGame.save(SaveGame.current_slot)
	get_tree().quit()
