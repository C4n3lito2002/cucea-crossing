extends Location

## Miércoles, escena 2: biblioteca. Juntar 3 libros, entregar la tarea a Valeria y salir a la plaza. (Provisional)

const LIBROS := {
	"libro_algoritmos": "Algoritmos básicos",
	"libro_programacion": "Introducción a la programación",
	"libro_logica": "Lógica para computación",
}

var _libros := 0
var _zona_valeria: InteractionZone
var _zona_salida: InteractionZone

func _init() -> void:
	location_name = "Biblioteca CERI"
	indoor = true

func _build() -> void:
	set_spawn(Vector3(0, 1.0, 5.0), 0.0)
	room("Biblio", Vector3.ZERO, Vector3(14, 3.5, 12), Color(0.85, 0.82, 0.75), Color(0.45, 0.35, 0.28))
	add_light(Vector3(-4, 3.0, 0), 1.2, 12.0)
	add_light(Vector3(4, 3.0, 0), 1.2, 12.0)
	box("PuertaBiblio", Vector3(0, 1.1, 5.85), Vector3(1.2, 2.2, 0.12), Color(0.4, 0.28, 0.16), false)
	# Estantes
	for i in 3:
		box("Estante%d" % i, Vector3(-5.5, 1.1, -4.0 + i * 3.0), Vector3(1.0, 2.2, 2.2), Color(0.5, 0.35, 0.2))
		box("EstanteE%d" % i, Vector3(5.5, 1.1, -4.0 + i * 3.0), Vector3(1.0, 2.2, 2.2), Color(0.5, 0.35, 0.2))
	# Mesa de trabajo con Valeria
	box("Mesa", Vector3(0, 0.4, -2.0), Vector3(3.0, 0.8, 1.4), Color(0.6, 0.5, 0.35))
	npc("Valeria", Vector3(0, 0.9, -3.6), Color(0.9, 0.45, 0.65))
	_zona_valeria = zone("ZonaValeria", Vector3(0, 1.2, -1.2), Vector3(4.0, 2.5, 2.5), "Entregar los libros a Valeria")
	_zona_valeria.enabled = false
	_zona_valeria.interacted.connect(_on_valeria)
	# Libros (uno por estante)
	var idx := 0
	for id in LIBROS:
		var pos := Vector3(-4.7, 1.2, -4.0 + idx * 3.0)
		var libro := box(id, pos, Vector3(0.3, 0.4, 0.25), Color(0.8, 0.2, 0.2), false)
		var z := zone("Zona_" + id, pos + Vector3(1.0, 0, 0), Vector3(2.5, 2.5, 2.5), "Tomar «%s»" % LIBROS[id])
		z.one_shot = true
		z.interacted.connect(_on_libro.bind(libro))
		idx += 1
	_zona_salida = zone("ZonaSalida", Vector3(0, 1.2, 4.6), Vector3(3.0, 2.5, 2.0), "Salir de la biblioteca")
	_zona_salida.enabled = false
	_zona_salida.interacted.connect(func(_p): Mission.travel_to(Mission.SCENE_MIERCOLES_CAMPUS, CampusReal.salida_ceri(), 90.0))
	# partida cargada: restaura libros ya tomados y el avance de la tarea
	for id in LIBROS:
		if Mission.has_flag("libro_" + id):
			_libros += 1
			(get_node("Zona_" + id) as InteractionZone).enabled = false
			(get_node(id) as Node3D).visible = false
	if Mission.has_flag("tarea_lista"):
		_zona_salida.enabled = true

func _start() -> void:
	_actualizar_objetivo()

func _actualizar_objetivo() -> void:
	if Mission.has_flag("tarea_lista"):
		Mission.set_objective("Sal de la biblioteca, ve al Edificio L y busca el aula L-104")
		_zona_valeria.enabled = false
	elif _libros < 3:
		Mission.set_objective("Junta los 3 libros de la tarea (%d/3)" % _libros)
	else:
		Mission.set_objective("Entrega los libros a Valeria")
		_zona_valeria.enabled = true

func _on_libro(_p, libro: Node3D) -> void:
	libro.visible = false
	_libros += 1
	Mission.set_flag("libro_" + libro.name)
	GameUI.toast("Libro %d/3" % _libros)
	_actualizar_objetivo()

func _on_valeria(_p) -> void:
	await GameUI.show_dialogue([
		{"who": "Valeria", "text": "¡Perfecto, ya tenemos todo! Yo armo el resumen, tú revisa los ejercicios."},
		{"who": "Valeria", "text": "Se hace tarde, vámonos a clase del Prof. Ramírez."},
	])
	Mission.set_flag("tarea_lista")
	Mission.set_objective("Sal de la biblioteca, ve al Edificio L y busca el aula L-104")
	_zona_salida.enabled = true
