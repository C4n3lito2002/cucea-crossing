extends PlazaCampus

## Miércoles, escena 1: plaza. Primero a la biblioteca con Valeria; ya con la tarea, caminar al Edificio L,
## buscar el aula L-104 en el pasillo y entrar. (Contenido provisional)

func _init() -> void:
	location_name = "CUCEA · Plaza · Miércoles"

func _populate() -> void:
	if Mission.has_flag("tarea_lista"):
		zona_edificio.enabled = true
		return
	zona_edificio.enabled = false
	var pos := cerca_entrada()
	npc("Valeria", pos, Color(0.9, 0.45, 0.65))
	var zv := zone("ZonaValeria", pos + Vector3(0, 0.3, 0), Vector3(3.0, 2.5, 3.0), "Hablar con Valeria")
	zv.interacted.connect(_on_valeria)
	zona_biblioteca.enabled = true

func _start() -> void:
	if Mission.has_flag("tarea_lista"):
		Mission.set_objective("Ve al Edificio L y busca el aula L-104 (clase a las 10:00)")
		return
	if not Mission.has_flag("intro_miercoles"):
		Mission.set_flag("intro_miercoles")
		await GameUI.show_dialogue([
			"Miércoles, 8:30. Hoy hay que entregar la tarea de la clase del Prof. Ramírez.",
			{"who": "Valeria", "text": "¡Ey! No olvides que quedamos en la biblioteca para juntar los libros de la tarea."},
		])
	Mission.set_objective("Ve a la biblioteca a hacer la tarea con Valeria")

func _on_valeria(_p) -> void:
	await GameUI.show_dialogue([{"who": "Valeria", "text": "La biblioteca CERI está al fondo, al noreste del campus: sube por el andador, cruza el jardín central y sigue hacia el norte. Te alcanzo allá."}])

func _on_entrar_biblioteca() -> void:
	Mission.travel(Mission.SCENE_MIERCOLES_BIBLIOTECA)

func _on_entrar_edificio() -> void:
	Mission.set_pasillo("L", "L-104", Mission.SCENE_MIERCOLES_SALON, Mission.SCENE_MIERCOLES_CAMPUS, salida_modulo("L"))
	Mission.travel(Mission.SCENE_PASILLO)
