extends Salon

## Miércoles, escena 3: clase con el Prof. Ramírez (relajado). Entregar la tarea y terminar el día. (Provisional)

func _populate() -> void:
	npc("Prof. Ramírez", Vector3(0, 0.9, -2.6), Color(0.35, 0.55, 0.4))
	var zr := zone("ZonaRamirez", Vector3(0, 1.2, -2.4), Vector3(3.5, 2.5, 3.0), "Entregar la tarea al Prof. Ramírez")
	zr.one_shot = true
	zr.interacted.connect(_on_ramirez)
	npc("Valeria", Vector3(-5.2, 0.9, 0.5), Color(0.9, 0.45, 0.65))

func _start() -> void:
	Academics.register_class("mie_pro", "pro", 10.0)
	Mission.set_objective("Entrega la tarea al Prof. Ramírez")

func _on_ramirez(_p) -> void:
	await GameUI.show_dialogue([
		{"who": "Prof. Ramírez", "text": "Tranquilos, tranquilos. Dejen la tarea aquí en el escritorio."},
		{"who": "Prof. Ramírez", "text": "Con calma se aprende mejor. Hoy veremos qué es un algoritmo, sin presión."},
		{"who": "Valeria", "text": "Qué diferencia con la Profa. Carmen, ¿no?"},
	])
	Academics.complete_task("pro", "tarea_entregada")
	Mission.finish_chapter()
