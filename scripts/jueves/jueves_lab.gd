extends Location

## Jueves, escena 2: laboratorio de cómputo. El jugador elige CUALQUIER computadora libre; al sentarse
## queda de frente al profesor y arranca la práctica. (Provisional)

const FILAS := 2
const COLUMNAS := 3
## [fila, columna] de estaciones ya ocupadas por otros alumnos.
const OCUPADAS := [[0, 0], [1, 2]]

var _sentado := false

func _init() -> void:
	location_name = "Laboratorio de cómputo"
	indoor = true

func _build() -> void:
	set_spawn(Vector3(0, 1.0, 3.5), 0.0)
	room("Lab", Vector3.ZERO, Vector3(12, 3.5, 10), Color(0.8, 0.84, 0.9), Color(0.4, 0.42, 0.48))
	add_light(Vector3(-3, 3.0, 0), 1.3, 12.0)
	add_light(Vector3(3, 3.0, 0), 1.3, 12.0)
	box("PuertaLab", Vector3(0, 1.1, 4.85), Vector3(1.2, 2.2, 0.12), Color(0.4, 0.28, 0.16), false)
	# Pizarrón y profesor al frente (pared norte): todos los alumnos miran hacia -Z
	box("Pizarron", Vector3(0, 1.9, -4.8), Vector3(7, 1.5, 0.1), Color(0.95, 0.95, 0.95), false)
	sign_text("Práctica: Hola mundo", Vector3(0, 1.9, -4.7), 0, 40, Color.BLACK)
	npc("Prof. Ramírez", Vector3(0, 0.9, -4.0), Color(0.35, 0.55, 0.4))

	for fila in FILAS:
		for col in COLUMNAS:
			_estacion(fila, col)

func _estacion(fila: int, col: int) -> void:
	var x := -3.5 + col * 3.5
	var z := -2.6 + fila * 2.4   # z de la mesa
	var asiento := Vector3(x, 0.9, z + 0.95)
	box("Mesa_%d_%d" % [fila, col], Vector3(x, 0.4, z), Vector3(2.2, 0.8, 0.9), Color(0.6, 0.6, 0.62))
	box("Monitor_%d_%d" % [fila, col], Vector3(x, 1.1, z - 0.2), Vector3(0.8, 0.5, 0.08), Color(0.1, 0.15, 0.25), false)
	box("Silla_%d_%d" % [fila, col], Vector3(x, 0.25, z + 0.95), Vector3(0.5, 0.5, 0.5), Color(0.25, 0.25, 0.3), false)
	if [fila, col] in OCUPADAS:
		var nombre := "Valeria" if fila == 0 else "Alumno"
		npc(nombre, asiento + Vector3(0, 0.0, 0.1), Color(0.9, 0.45, 0.65) if fila == 0 else Color(0.5, 0.5, 0.55))
		return
	var zn := zone("ZonaCompu_%d_%d" % [fila, col], asiento + Vector3(0, 0.3, 0), Vector3(2.0, 2.5, 1.6), "Sentarte en esta computadora")
	zn.interacted.connect(_on_sentarse.bind(asiento))

func _start() -> void:
	Mission.finish_timed_objective()
	Academics.register_class("jue_pro", "pro", 9.0)
	Mission.set_objective("Elige una computadora libre y siéntate")

func _on_sentarse(_p, asiento: Vector3) -> void:
	if _sentado:
		return
	_sentado = true
	# Sentarse: ponerse en el asiento, de frente al profesor (-Z) y con la vista al frente.
	player.global_position = asiento
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.get_node("CameraPivot").rotation = Vector3.ZERO
	for z in get_children():
		if z is InteractionZone:
			z.enabled = false
	await GameUI.show_dialogue([
		{"who": "Prof. Ramírez", "text": "Bienvenidos al laboratorio. La práctica de hoy: que la computadora diga 'Hola mundo'."},
		"Escribes tu primer programa. Compila a la primera.",
		{"who": "Valeria", "text": "¿Ya te salió? ¡A mí se me olvidó un punto y coma!"},
	])
	Academics.complete_task("pro", "practica_lab")
	Mission.finish_chapter()
