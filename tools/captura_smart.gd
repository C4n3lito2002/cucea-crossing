extends Node

## Capturas del Edificio Smart y del acceso por el Periférico (NO es parte del juego; se inyecta con tools/run_captura.sh). Guarda en docs/.

const DOCS := "/Users/cris/Desktop/cucea-crossing-claude/docs/"

func foto(nombre: String) -> void:
	for i in 6:
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(DOCS + nombre + ".png")
	print("SHOT ", nombre, " ", img.get_size())

func camara(pos: Vector3, mira: Vector3, fov := 70.0) -> Camera3D:
	var c := Camera3D.new()
	add_child(c)
	c.fov = fov
	c.global_position = pos
	c.look_at(mira, Vector3.UP)
	c.current = true
	return c

func _ready() -> void:
	PortadaCinematica.mostrada = true
	await get_tree().create_timer(1.0).timeout
	Profile.reset()
	Profile.nombre = "Valeria"
	Profile.carrera = "Tecnologías de la Información"
	Mission.iniciar_exploracion()
	Settings.calidad = 2
	await Mission.travel(Mission.SCENE_CAMPUS_LIBRE)
	await get_tree().create_timer(2.0).timeout
	var loc := get_tree().current_scene
	TimeManager.time_scale = 0.0
	TimeManager.day_of_week = 2
	TimeManager.hour = 16.8
	Clima.set_modo("despejado")
	Clima.forzar("despejado")
	loc.ciclo.actualizar()
	await get_tree().create_timer(1.0).timeout
	var pj: CharacterBody3D = loc.player
	# 1) inicio en la banqueta del Periférico, mirando al acceso
	await foto("periferico_inicio")
	# 2) los 6 torniquetes: la Credencial Lince en el lector
	var acc: AccesoCampus = loc.acceso
	var tq := RegistroCampus.torniquetes()
	var offs := AccesoCampus.pasos_offsets()
	pj.global_position = Vector3(tq.x + offs[2], 0.95, tq.z + 2.2)
	pj.velocity = Vector3.ZERO
	pj.rotation.y = 0.0
	await get_tree().create_timer(0.8).timeout
	acc.escanear_con_app(2)
	await get_tree().create_timer(0.9).timeout
	await foto("periferico_torniquetes_credencial")
	await get_tree().create_timer(2.0).timeout
	if GameUI._lince._panel.visible:
		GameUI._lince.toggle()
	GameUI.visible = false
	loc.minimapa.visible = false
	# 3) exterior del Smart (girado ≈20° como en el mapa oficial): atrás (balcones), de frente y la cafetería «The Coffee»
	var sm := CampusReal.punto("6")
	var d := float(RegistroCampus.smart()["fondo"])
	pj.global_position = Vector3(float(sm["x"]), 0.95, float(sm["z"]) + 30.0)
	await get_tree().create_timer(1.0).timeout
	camara(Vector3(float(sm["x"]) + 22.0, 12.0, float(sm["z"]) + d / 2.0 + 26.0), Vector3(float(sm["x"]), 8.0, float(sm["z"]) + d / 2.0), 60.0)
	await foto("smart_exterior_balcones")
	camara(Vector3(float(sm["x"]) - 10.0, 3.0, float(sm["z"]) - d / 2.0 - 24.0), Vector3(float(sm["x"]), 8.0, float(sm["z"])), 62.0)
	await foto("smart_exterior_frente")
	camara(Vector3(float(sm["x"]) + 70.0, 90.0, float(sm["z"]) + 55.0), Vector3(float(sm["x"]) + 20.0, 0.0, float(sm["z"]) - 5.0), 55.0)
	await foto("smart_restaurante_bloque_aereo")
	camara(Vector3(61.0, 3.2, -96.0), Vector3(61.0, 1.5, -105.0), 70.0)
	await foto("cafeteria_the_coffee")
	# 4) interior
	pj.global_position = Vector3(float(sm["x"]), 0.95, float(sm["z"]) + 14.0)
	await get_tree().create_timer(0.8).timeout
	await loc.salones.entrar_lugar("smart")
	var it: InteriorSmart = loc.salones.interior
	var pdy := 0.0
	camara(it.to_global(Vector3(2.5, 2.3, 8.8)), it.to_global(Vector3(-10.0, 0.9, -1.0)), 75.0)
	await foto("smart_pb_comedor")
	camara(it.to_global(Vector3(0.0, 2.2, 8.8)), it.to_global(Vector3(7.0, 1.3, -4.0)), 75.0)
	await foto("smart_pb_recepcion")
	await it.ir_a_piso(1)
	var y1 := InteriorSmart.PISO
	camara(it.to_global(Vector3(-1.0, y1 + 2.4, 9.0)), it.to_global(Vector3(-4.0, y1 + 0.8, -3.0)), 80.0)
	await foto("smart_piso1_arte_orquesta")
	camara(it.to_global(Vector3(2.0, y1 + 2.0, -1.0)), it.to_global(Vector3(-9.0, y1 + 1.0, -8.0)), 75.0)
	await foto("smart_piso1_piano")
	camara(it.to_global(Vector3(1.0, y1 + 2.0, 2.0)), it.to_global(Vector3(14.0, y1 + 1.0, -8.0)), 75.0)
	await foto("smart_piso1_salon_vacio")
	camara(it.to_global(Vector3(0.0, y1 + 2.0, -8.0)), it.to_global(Vector3(0.0, y1 + 1.0, -17.0)), 75.0)
	await foto("smart_piso1_terraza")
	await it.ir_a_piso(3)
	TimeManager.hour = 10.0
	TimeManager.day_of_week = 1
	it._actualizar_coordinadores()
	var y3 := 3.0 * InteriorSmart.PISO
	camara(it.to_global(Vector3(-12.0, y3 + 1.8, 0.0)), it.to_global(Vector3(8.0, y3 + 1.3, -0.3)), 62.0)
	await foto("smart_piso3_coordinadores")
	camara(it.to_global(Vector3(-7.1, y3 + 1.7, 0.6)), it.to_global(Vector3(-7.1, y3 + 1.2, -9.0)), 62.0)
	await foto("smart_piso3_oficina_coordinacion")
	await it.ir_a_piso(2)
	var y2 := 2.0 * InteriorSmart.PISO
	camara(it.to_global(Vector3(0.0, y2 + 1.7, 0.0)), it.to_global(Vector3(0.0, y2 + 1.4, -12.0)), 70.0)
	await foto("smart_piso2_pasillo_al_balcon")
	camara(it.to_global(Vector3(0.0, y2 + 1.8, -9.6)), it.to_global(Vector3(0.0, y2 + 0.9, -20.0)), 80.0)
	await foto("smart_piso2_balcon")
	get_tree().quit()
