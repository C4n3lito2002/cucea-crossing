extends PlazaCampus

## Jueves, escena 1: plaza. Hay que llegar al laboratorio (Edificio L) antes de que cierre el registro. (Provisional)

const TIME_LIMIT_SECONDS := 140.0

func _init() -> void:
	location_name = "CUCEA · Plaza · Jueves"

func _populate() -> void:
	var pos := cerca_entrada()
	npc("Diego", pos, Color(0.95, 0.65, 0.2))
	var zd := zone("ZonaDiego", pos + Vector3(0, 0.3, 0), Vector3(3.0, 2.5, 3.0), "Hablar con Diego")
	zd.interacted.connect(_on_diego)
	zona_edificio.enabled = true

func _start() -> void:
	if Mission.timer_active:
		return  # saliste del edificio con el tiempo corriendo: no reinicies el reloj
	if not Mission.has_flag("intro_jueves"):
		Mission.set_flag("intro_jueves")
		await GameUI.show_dialogue([
			"Jueves. Hoy hay práctica en el laboratorio de cómputo, aula L-106 del Edificio L.",
			{"who": "Diego", "text": "¡Apúrate! Cierran el registro de asistencia 10 minutos después de las 9:00."},
		])
	Mission.start_timed_objective(
		"Llega al laboratorio L-106 (Edificio L) antes de que cierren el registro",
		TIME_LIMIT_SECONDS, 10.0, 9.0,
		"Llegaste tarde: ya cerraron el registro y te marcan falta en la práctica.",
		"Registro cierra en")

func _on_diego(_p) -> void:
	await GameUI.show_dialogue([{"who": "Diego", "text": "El Edificio L es el quinto módulo del andador, después de H, I, J y K: sube por el andador techado y sigue recto. El laboratorio es el L-106. ¡Corre!"}])

func _on_entrar_edificio() -> void:
	Mission.set_pasillo("L", "L-106", Mission.SCENE_JUEVES_LAB, Mission.SCENE_JUEVES_CAMPUS, salida_modulo("L"))
	Mission.travel(Mission.SCENE_PASILLO)
