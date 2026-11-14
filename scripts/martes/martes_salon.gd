extends Salon

## Martes, escena 2: clase con la Profa. Carmen. Pasa lista, habla con Valeria y termina el día.

const CARMEN_LISTA := {
	"asistencia": "Veo que llegó a tiempo. Presente. Tome asiento.",
	"retardo": "Llega tarde. Le pongo retardo. Tome asiento y que no se repita.",
	"falta": "Ya cerré la lista. Le pongo falta, pero puede quedarse a la clase.",
}

func _populate() -> void:
	npc("Profa. Carmen", Vector3(0, 0.9, -2.6), Color(0.55, 0.3, 0.55))
	var zc := zone("ZonaCarmen", Vector3(0, 1.2, -2.4), Vector3(3.5, 2.5, 3.0), "Hablar con la Profa. Carmen")
	zc.one_shot = true
	zc.interacted.connect(_on_carmen)
	npc("Andrés", Vector3(2.6, 0.9, -2.6), Color(0.3, 0.35, 0.45))
	npc("Valeria", Vector3(-5.2, 0.9, 0.5), Color(0.9, 0.45, 0.65))
	var zv := zone("ZonaValeria", Vector3(-4.6, 1.2, 0.8), Vector3(3.2, 2.5, 3.0), "Sentarte con Valeria")
	zv.enabled = false
	zv.one_shot = true
	zv.interacted.connect(_on_valeria_martes)
	if Mission.has_flag("lista"):   # partida cargada: ya pasó lista
		zc.enabled = false
		zv.enabled = true

func _start() -> void:
	Academics.register_class("mar_alg", "alg", 8.0)
	if Mission.has_flag("lista"):
		Mission.set_objective("Siéntate con Valeria")
	else:
		Mission.set_objective("Preséntate con la Profa. Carmen")

func _on_carmen(_p) -> void:
	await GameUI.show_dialogue([
		{"who": "Profa. Carmen", "text": "Buenos días. Voy a pasar lista, y la puntualidad cuenta."},
		{"who": "Profa. Carmen", "text": CARMEN_LISTA[Academics.last_status]},
	])
	Academics.complete_task("alg", "participacion")
	Mission.set_flag("lista")
	Mission.set_objective("Siéntate con Valeria")
	(get_node("ZonaValeria") as InteractionZone).enabled = true

func _on_valeria_martes(_p) -> void:
	await GameUI.show_dialogue([
		{"who": "Valeria", "text": "¡Qué bueno que llegaste! La Carmen es estricta, pero explica bien."},
		{"who": "Valeria", "text": "Ya viste que Andrés se sentó hasta adelante. Siempre quiere ser el primero."},
		{"who": "Valeria", "text": "Luego nos juntamos en la biblioteca para la tarea, ¿va?"},
	])
	Mission.finish_chapter()
