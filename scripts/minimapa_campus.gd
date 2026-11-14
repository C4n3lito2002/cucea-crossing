class_name MinimapaCampus
extends CanvasLayer

## Minimapa en la esquina inferior derecha (tecla M: pequeño → grande → oculto; N: rotar con el jugador / norte fijo). Es un MapaCampus en modo "mini": dibuja el campus
## desde los datos (RegistroCampus), sigue al jugador con su cono de visión, muestra los ciclopuertos, la ruta activa de la guía
## (migas luminosas) y el marcador de la siguiente clase. Se oculta dentro de interiores, en modo foto y en diálogos (con el celular o la guía abiertos sigue visible).

const TAMANOS := [0.0, 190.0, 330.0]

var location: Location
var estado := 1                    # índice en TAMANOS
var mapa: MapaCampus
var marco: Panel

func _ready() -> void:
	layer = 12
	if not InputMap.has_action("minimapa"):
		InputMap.add_action("minimapa")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_M
		InputMap.action_add_event("minimapa", ev)
	if not InputMap.has_action("minimapa_modo"):
		InputMap.add_action("minimapa_modo")
		var ev2 := InputEventKey.new()
		ev2.physical_keycode = KEY_N
		InputMap.action_add_event("minimapa_modo", ev2)
	marco = Panel.new()
	marco.name = "MarcoMinimapa"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.12)
	sb.border_color = Color(0.45, 0.85, 1.0, 0.75)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 8
	marco.add_theme_stylebox_override("panel", sb)
	marco.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(marco)
	mapa = MapaCampus.new()
	mapa.name = "MapaMini"
	mapa.modo = "mini"
	mapa.jugador = location.player
	mapa.guia = location.get("guia")
	mapa.horario = location.get("horario")
	mapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	marco.add_child(mapa)
	_aplicar_tamano()

func _aplicar_tamano() -> void:
	var t: float = TAMANOS[estado]
	marco.visible = t > 0.0
	if t <= 0.0:
		return
	marco.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	marco.offset_left = -t - 16.0
	marco.offset_top = -t - 16.0
	marco.offset_right = -16.0
	marco.offset_bottom = -16.0
	mapa.ancho_m = 150.0 if estado == 1 else 230.0

## Alterna: pequeño → grande → oculto → pequeño.
func alternar() -> void:
	estado = (estado + 1) % TAMANOS.size()
	_aplicar_tamano()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("minimapa") and not GameUI.input_locked:
		alternar()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("minimapa_modo") and not GameUI.input_locked:
		alternar_rotacion()
		get_viewport().set_input_as_handled()

## "Rotar con jugador" ↔ "Norte fijo arriba" (también en Opciones). Tecla N.
func alternar_rotacion() -> void:
	Settings.set_value("minimapa_rotar", not Settings.minimapa_rotar)
	GameUI.toast("🧭 Minimapa: " + ("rota con el jugador" if Settings.minimapa_rotar else "norte fijo arriba"), 1.8)

func _process(_delta: float) -> void:
	mapa.rotar = Settings.minimapa_rotar
	if mapa.jugador == null or not is_instance_valid(mapa.jugador):
		mapa.jugador = location.player   # el jugador aparece después de _populate()
	# se oculta temporalmente en interiores, modo foto y menús
	var tapar := Clima.interior or GameUI.foto_open or GameUI.dialogue_active
	marco.modulate.a = 0.0 if tapar else 1.0
