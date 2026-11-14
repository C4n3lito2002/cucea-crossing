class_name Salon
extends Location

## Escena 5 del Lunes: el salón L-104, con Valeria dentro. Al hablar con ella termina el capítulo.

const DIALOGO_VALERIA := [
	{"who": "Valeria", "text": "¡Uf! Pensé que no llegabas, casi cierran la puerta."},
	{"who": "Valeria", "text": "Soy Valeria. ¿También eres de Tecnologías de la Información?"},
	{"who": "", "text": "Asientes con la cabeza."},
	{"who": "Valeria", "text": "¡Genial! Siéntate aquí, te guardé un lugar. Este semestre va a estar intenso."},
	{"who": "Valeria", "text": "Por cierto, ¿ya viste tu horario en la app Lince? Luego te enseño."},
]

func _init() -> void:
	location_name = "Aula L-104"
	indoor = true

func _build() -> void:
	set_spawn(Vector3(4.0, 1.0, 3.5), 0.0)
	room("Salon", Vector3.ZERO, Vector3(12, 3.5, 10), Color(0.88, 0.86, 0.8), Color(0.5, 0.5, 0.52))
	add_light(Vector3(-3, 3.0, 0), 1.2, 12.0)
	add_light(Vector3(3, 3.0, 0), 1.2, 12.0)

	box("Pizarron", Vector3(0, 1.9, -4.8), Vector3(6, 1.5, 0.1), Color(0.95, 0.95, 0.95), false)
	sign_text("L-104 · Tecnologías de la Información", Vector3(0, 1.9, -4.7), 0, 36, Color.BLACK)
	box("EscritorioProfe", Vector3(0, 0.4, -3.8), Vector3(2.5, 0.8, 1.0), Color(0.5, 0.38, 0.25))
	box("PuertaSalon", Vector3(4.0, 1.1, 4.85), Vector3(1.1, 2.2, 0.12), Color(0.4, 0.28, 0.16), false)

	# Pupitres (3 filas x 4 columnas)
	for row in 3:
		for col in 4:
			var px := -4.0 + col * 2.5
			var pz := -1.5 + row * 2.0
			box("Pupitre_%d_%d" % [row, col], Vector3(px, 0.4, pz), Vector3(1.2, 0.8, 0.6), Color(0.6, 0.5, 0.35))

	_populate()

## Personas y zonas dentro del salón (cada día lo sobreescribe).
func _populate() -> void:
	npc("Valeria", Vector3(-5.2, 0.9, 0.5), Color(0.9, 0.45, 0.65))
	var z := zone("ZonaValeria", Vector3(-4.6, 1.2, 0.8), Vector3(3.2, 2.5, 3.0), "Hablar con Valeria")
	z.one_shot = true
	z.interacted.connect(_on_valeria)

func _start() -> void:
	Mission.finish_timed_objective()
	Academics.register_class("lun_alg", "alg", 8.0)
	Mission.set_objective("Habla con la chica que te saludó")

func _on_valeria(_p) -> void:
	await GameUI.show_dialogue(DIALOGO_VALERIA)
	Mission.finish_chapter()
