extends CanvasLayer

## Panel de opciones gráficas: Tab para mostrar/ocultar.
## Selector de calidad SDFGI: Bajo / Medio (por defecto) / Alto / Apagado.

const QUALITY_BAJO := 0
const QUALITY_MEDIO := 1
const QUALITY_ALTO := 2
const QUALITY_APAGADO := 3

@onready var panel: Control = $Panel
@onready var selector: OptionButton = $Panel/VBox/SelectorSDFGI
@onready var ambiente: WorldEnvironment = get_node("../Ambiente")

func _ready() -> void:
	panel.visible = false
	selector.clear()
	selector.add_item("Bajo", QUALITY_BAJO)
	selector.add_item("Medio", QUALITY_MEDIO)
	selector.add_item("Alto", QUALITY_ALTO)
	selector.add_item("Apagado", QUALITY_APAGADO)
	selector.selected = QUALITY_MEDIO
	selector.item_selected.connect(_on_quality_selected)
	_apply_quality(QUALITY_MEDIO)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_options"):
		panel.visible = not panel.visible
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if panel.visible else Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()

func _on_quality_selected(index: int) -> void:
	_apply_quality(index)

func _apply_quality(quality: int) -> void:
	var env: Environment = ambiente.environment
	if env == null:
		return
	match quality:
		QUALITY_APAGADO:
			env.sdfgi_enabled = false
		QUALITY_BAJO:
			env.sdfgi_enabled = true
			env.sdfgi_cascades = 0
			env.sdfgi_min_cell_size = 0.4
			env.sdfgi_use_occlusion = false
			env.sdfgi_energy = 0.8
		QUALITY_MEDIO:
			env.sdfgi_enabled = true
			env.sdfgi_cascades = 1
			env.sdfgi_min_cell_size = 0.2
			env.sdfgi_use_occlusion = true
			env.sdfgi_energy = 1.0
		QUALITY_ALTO:
			env.sdfgi_enabled = true
			env.sdfgi_cascades = 2
			env.sdfgi_min_cell_size = 0.1
			env.sdfgi_use_occlusion = true
			env.sdfgi_energy = 1.2
