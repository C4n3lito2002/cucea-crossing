extends CampusReal

## Escena 3 del Lunes: entrada del campus por el Periférico y recorrido hasta el Edificio L
## (la geometría vive en scripts/dias/campus_real.gd). Aquí arranca el objetivo con temporizador.

## Segundos reales para encontrar el salón (equivalen a 15 min de reloj de juego).
const TIME_LIMIT_SECONDS := 130.0

func _init() -> void:
	location_name = "CUCEA · Entrada del Periférico"

func _populate() -> void:
	# Diego (NPC opcional) cerca de la entrada: da la pista de la ruta
	var pos := cerca_entrada()
	npc("Diego", pos, Color(0.95, 0.65, 0.2))
	var zd := zone("ZonaDiego", pos + Vector3(0, 0.3, 0), Vector3(3.0, 2.5, 3.0), "Hablar con Diego")
	zd.interacted.connect(_on_diego)

func _start() -> void:
	if Mission.timer_active:
		return  # volviste a salir del edificio con el tiempo corriendo: no reinicies el reloj
	if not Mission.has_flag("intro_campus"):
		Mission.set_flag("intro_campus")
		await GameUI.show_dialogue([
			"Llegué por la entrada del Periférico. Casi las 8:00.",
			"Mi horario dice: Aula L-104, Edificio L. Dicen que cierran la puerta 15 minutos después de que empieza la clase.",
			"Hay que subir por el andador techado y seguir recto junto a los módulos H, I, J y K hasta llegar al L. Mejor me apuro.",
		])
	Mission.start_timed_objective("Encuentra tu salón (Aula L-104, Edificio L) antes de que cierren la puerta", TIME_LIMIT_SECONDS)

func _on_entrar_edificio() -> void:
	Mission.set_pasillo("L", "L-104", Mission.SCENE_SALON, Mission.SCENE_CAMPUS, salida_modulo("L"))
	Mission.travel(Mission.SCENE_PASILLO)

func _on_diego(_p) -> void:
	await GameUI.show_dialogue([
		{"who": "Diego", "text": "¡Eh, eres nuevo! Yo soy Diego, de tercero. Aquí todo mundo se pierde el primer día."},
		{"who": "Diego", "text": "¿L-104? El Edificio L está al fondo: sube por el andador techado y sigue recto, pasando H, I, J y K."},
		{"who": "Diego", "text": "Lo reconoces por el pasillo con techo rojo. Corre, que la puerta cierra a los quince minutos. ¡Luego te enseño el campus!"},
	])
