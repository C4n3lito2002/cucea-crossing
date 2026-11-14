extends Location

## Escena 2 del Lunes: parada del Macro Periférico. Esperar el camión y subirse.

var _bus: StaticBody3D
var _bus_zone: InteractionZone

func _init() -> void:
	location_name = "Parada · Macro Periférico"

func _build() -> void:
	set_spawn(Vector3(0, 1.0, -9.0), 180.0)
	outdoor_ground(Vector2(80, 50), Color(0.35, 0.5, 0.3))
	# Banqueta y calle (decorativas, sin colisión)
	box("Banqueta", Vector3(0, 0.02, 2.5), Vector3(80, 0.04, 3.0), Color(0.7, 0.7, 0.7), false)
	box("Calle", Vector3(0, 0.02, 8.0), Vector3(80, 0.04, 8.0), Color(0.18, 0.18, 0.2), false)

	# Fachada de la casa (de dónde sales)
	box("Casa", Vector3(0, 2.0, -14.0), Vector3(12, 4.0, 1.0), Color(0.85, 0.82, 0.75))
	sign_text("TU CASA", Vector3(0, 4.6, -13.4), 0, 64)

	# Parada: poste, letrero y banca
	box("PostParada", Vector3(6.0, 1.5, 2.2), Vector3(0.15, 3.0, 0.15), Color(0.3, 0.3, 0.3))
	box("LetreroParada", Vector3(6.0, 3.2, 2.2), Vector3(1.8, 0.8, 0.1), Color(0.1, 0.3, 0.7), false)
	sign_text("PARADA\nMacro Periférico", Vector3(6.0, 3.2, 2.3), 0, 28)
	box("Banca", Vector3(3.5, 0.25, 2.0), Vector3(2.2, 0.5, 0.6), Color(0.5, 0.35, 0.2))

	# Camión (empieza fuera de la vista)
	_bus = box("Camion", Vector3(-60.0, 1.6, 7.0), Vector3(12, 3.2, 2.8), Color(0.85, 0.2, 0.2))
	var l := sign_text("MACRO PERIFÉRICO", Vector3(0, 1.8, -1.45), 180.0, 56)
	l.reparent(_bus, false)
	l.position = Vector3(0, 0.2, -1.45)

	var z_espera := zone("ZonaEsperar", Vector3(5.0, 1.0, 1.5), Vector3(5.0, 2.5, 3.0), "Esperar el camión")
	z_espera.one_shot = true
	z_espera.interacted.connect(_on_esperar)
	_bus_zone = zone("ZonaCamion", Vector3(6.0, 1.0, 4.6), Vector3(3.0, 2.5, 2.4), "Subir al Macro Periférico")
	_bus_zone.enabled = false
	_bus_zone.interacted.connect(_on_subir)
	if Mission.has_flag("bus_llego"):   # partida cargada: el camión ya llegó
		_bus.position.x = 6.0
		_bus_zone.enabled = true
		z_espera.enabled = false

func _start() -> void:
	Mission.set_objective("Toma el Macro Periférico en la parada")

func _on_esperar(_p) -> void:
	await GameUI.show_dialogue(["Ya casi es hora... el Macro Periférico no debería tardar."])
	TimeManager.hour = maxf(TimeManager.hour, 7.5)
	GameUI.transitioning = true
	var tw := create_tween()
	tw.tween_property(_bus, "position:x", 6.0, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished
	GameUI.transitioning = false
	Mission.set_flag("bus_llego")
	GameUI.toast("Llegó el Macro Periférico")
	_bus_zone.enabled = true

func _on_subir(_p) -> void:
	await GameUI.show_dialogue([
		"El camión va hasta el tope, pero logro encontrar dónde agarrarme.",
		"Media hora después...",
	])
	TimeManager.hour = 7.9
	Mission.travel(Mission.SCENE_CAMPUS)
