class_name SlotPicker
extends PanelContainer

## Selector de las 3 ranuras de guardado. modo: "new" (nueva partida), "load" (cargar) o "save" (guardar).

signal elegido(slot: int)
signal cancelado

var modo := "load"

var _filas: Array = []   # [{info: Label, accion: Button, borrar: Button}]
var _confirmando := {}   # "accion_N"/"borrar_N" -> true (primer clic dado)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", UiStyle.panel())
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(640, 0)
	add_child(vb)
	var titulos := {"new": "Nueva partida: elige una ranura", "load": "Cargar partida", "save": "Guardar partida"}
	vb.add_child(UiStyle.label(titulos.get(modo, "Partidas"), 32, Color(1.0, 0.85, 0.4)))
	for slot in range(1, SaveGame.SLOTS + 1):
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 10)
		var info := UiStyle.label("", 18)
		info.custom_minimum_size = Vector2(360, 0)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fila.add_child(info)
		var accion := UiStyle.button("", 130)
		accion.name = "Accion%d" % slot
		accion.pressed.connect(_on_accion.bind(slot))
		fila.add_child(accion)
		var borrar := UiStyle.button("Borrar", 90)
		borrar.name = "Borrar%d" % slot
		borrar.pressed.connect(_on_borrar.bind(slot))
		fila.add_child(borrar)
		vb.add_child(fila)
		_filas.append({"info": info, "accion": accion, "borrar": borrar})
	var volver := UiStyle.button("Volver", 200)
	volver.name = "Volver"
	volver.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	volver.pressed.connect(func(): cancelado.emit())
	vb.add_child(volver)
	visibility_changed.connect(refrescar)
	refrescar()

func refrescar() -> void:
	_confirmando.clear()
	for i in _filas.size():
		var slot := i + 1
		var info := SaveGame.slot_info(slot)
		var f: Dictionary = _filas[i]
		if info.is_empty():
			f["info"].text = "Ranura %d — vacía" % slot
		else:
			f["info"].text = "Ranura %d — %s · %s %s · %s\n%d min jugados · %s" % [slot, info["nombre"], info["dia"], info["hora"], info["lugar"], info["minutos"], info["fecha"]]
		f["borrar"].visible = not info.is_empty()
		f["borrar"].text = "Borrar"
		match modo:
			"load":
				f["accion"].text = "Cargar"
				f["accion"].disabled = info.is_empty()
			"new":
				f["accion"].text = "Empezar" if info.is_empty() else "Sobrescribir"
				f["accion"].disabled = false
			_:
				f["accion"].text = "Guardar" if info.is_empty() else "Sobrescribir"
				f["accion"].disabled = false

func _on_accion(slot: int) -> void:
	var existe := SaveGame.slot_existe(slot)
	if modo != "load" and existe and not _confirmando.has("a%d" % slot):
		_confirmando["a%d" % slot] = true
		_filas[slot - 1]["accion"].text = "¿Seguro?"
		return
	elegido.emit(slot)

func _on_borrar(slot: int) -> void:
	if not _confirmando.has("b%d" % slot):
		_confirmando["b%d" % slot] = true
		_filas[slot - 1]["borrar"].text = "¿Seguro?"
		return
	SaveGame.delete_slot(slot)
	refrescar()
