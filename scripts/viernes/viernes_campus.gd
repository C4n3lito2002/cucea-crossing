extends PlazaCampus

## Viernes: formar equipo para el proyecto hablando con Valeria, Diego y Andrés. (Provisional)

const EQUIPO := {
	"Valeria": [Color(0.9, 0.45, 0.65), "¡Yo me apunto! Podemos juntarnos en la biblioteca los martes."],
	"Diego": [Color(0.95, 0.65, 0.2), "¡Claro! Yo me encargo de conseguir el espacio y la comida. Lo importante es convivir."],
	"Andrés": [Color(0.3, 0.35, 0.45), "Mmm... está bien, pero yo dirijo el código. No pienso sacar menos de 100."],
}

## Posiciones sobre la ruta (se calculan con el layout del campus).
func _pos_equipo(nombre: String) -> Vector3:
	var xa: float = modulo("J")["x_max"] + 6.0
	match nombre:
		"Valeria": return cerca_entrada()
		"Diego": return Vector3(xa, 0.9, modulo("J")["z_center"])
		_: return Vector3(xa, 0.9, modulo("L")["z_center"] + 12.0)

var _reclutados := 0

func _init() -> void:
	location_name = "CUCEA · Plaza · Viernes"

func _populate() -> void:
	zona_edificio.enabled = false  # el viernes no hay clases
	for nombre in EQUIPO:
		var datos: Array = EQUIPO[nombre]
		var pos := _pos_equipo(nombre)
		npc(nombre, pos, datos[0])
		var z := zone("Zona" + nombre, pos + Vector3(0, 0.3, 0), Vector3(3.0, 2.5, 3.0), "Invitar a %s al equipo" % nombre)
		z.one_shot = true
		z.interacted.connect(_on_invitar.bind(nombre))
		if Mission.has_flag("equipo_" + nombre):   # partida cargada
			_reclutados += 1
			z.enabled = false

func _start() -> void:
	if not Mission.has_flag("intro_viernes"):
		Mission.set_flag("intro_viernes")
		await GameUI.show_dialogue([
			"Viernes. No hay clases, pero hay que formar el equipo para el proyecto final de Tecnologías de la Información.",
			"Necesito tres compañeros. Ya conozco a algunos.",
		])
	_actualizar_objetivo()

func _actualizar_objetivo() -> void:
	Mission.set_objective("Forma tu equipo hablando con Valeria, Diego y Andrés (%d/3)" % _reclutados)

func _on_invitar(_p, nombre: String) -> void:
	_reclutados += 1
	Mission.set_flag("equipo_" + nombre)
	await GameUI.show_dialogue([{"who": nombre, "text": EQUIPO[nombre][1]}])
	_actualizar_objetivo()
	if _reclutados == 3:
		await GameUI.show_dialogue(["Equipo completo. Esto va a estar interesante."])
		Mission.finish_chapter()
