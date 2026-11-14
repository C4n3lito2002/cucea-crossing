extends Location

## Escena 1 del Lunes: la casa. Agarrar la mochila y salir hacia la parada.

func _init() -> void:
	location_name = "Casa · Lunes 7:15"
	indoor = true

func _build() -> void:
	# Cámara y movimiento bloqueados desde el primer frame hasta que termine el primer diálogo
	if not Mission.has_flag("intro_casa"):
		GameUI.intro_lock = true
	set_spawn(Vector3(-3.5, 1.0, 0.0), -90.0)
	room("Casa", Vector3.ZERO, Vector3(10, 3, 8), Color(0.85, 0.82, 0.75), Color(0.45, 0.35, 0.28))
	add_light(Vector3(0, 2.6, 0), 1.4, 14.0)

	# Cama
	box("Cama", Vector3(-4.0, 0.3, -2.8), Vector3(1.8, 0.6, 2.4), Color(0.4, 0.5, 0.75))
	sign_text("CAMA", Vector3(-4.0, 1.0, -2.8), 0, 32, Color(1, 1, 1, 0.8))
	# Escritorio con la mochila encima
	box("Escritorio", Vector3(3.5, 0.4, -3.3), Vector3(2.4, 0.8, 1.0), Color(0.5, 0.38, 0.25))
	var mochila := box("Mochila", Vector3(3.5, 1.05, -3.3), Vector3(0.45, 0.5, 0.3), Color(0.95, 0.5, 0.15), false)
	sign_text("MOCHILA", Vector3(3.5, 1.6, -3.3), 0, 32)
	# Puerta de salida (pared este)
	box("Puerta", Vector3(4.85, 1.1, 0.0), Vector3(0.12, 2.2, 1.1), Color(0.35, 0.22, 0.12), false)
	sign_text("PUERTA\n(salida)", Vector3(4.7, 2.5, 0.0), -90.0, 40)

	var z_cama := zone("ZonaCama", Vector3(-3.2, 1.0, -2.0), Vector3(3.0, 2.5, 3.0), "Revisar el celular")
	z_cama.interacted.connect(_on_cama)
	var z_mochila := zone("ZonaMochila", Vector3(3.5, 1.0, -2.4), Vector3(2.6, 2.5, 2.2), "Agarrar la mochila")
	z_mochila.one_shot = true
	z_mochila.interacted.connect(_on_mochila.bind(mochila))
	var z_puerta := zone("ZonaPuerta", Vector3(4.0, 1.0, 0.0), Vector3(2.0, 2.5, 2.6), "Salir de la casa")
	z_puerta.interacted.connect(_on_puerta)
	if Mission.has_flag("mochila"):   # partida cargada: la mochila ya se recogió
		mochila.visible = false
		z_mochila.enabled = false

func _start() -> void:
	if not Mission.chapter_started:
		Mission.reset_chapter()
	if not Mission.has_flag("intro_casa"):
		Mission.set_flag("intro_casa")
		await GameUI.show_dialogue([
			"Lunes, 7:15 a.m. Primer día en el CUCEA.",
			"El Macro Periférico pasa como a las 7:30. Mochila... y a la parada.",
		])
	GameUI.intro_lock = false
	if Mission.has_flag("mochila"):
		Mission.set_objective("Sal de la casa y ve a la parada del camión")
	else:
		Mission.set_objective("Agarra tu mochila y sal a la parada del camión")

func _on_cama(_p) -> void:
	await GameUI.show_dialogue([
		"7:15. Si me quedo un rato más, pierdo el camión.",
	])

func _on_mochila(_p, mochila: Node3D) -> void:
	mochila.visible = false
	Mission.set_flag("mochila")
	Mission.backpack = true
	player.equip_backpack()
	Mission.set_objective("Sal de la casa y ve a la parada del camión")
	GameUI.toast("Mochila recogida")

func _on_puerta(_p) -> void:
	if not Mission.has_flag("mochila"):
		await GameUI.show_dialogue(["No me puedo ir sin mi mochila."])
		return
	Mission.travel(Mission.SCENE_PARADA)
