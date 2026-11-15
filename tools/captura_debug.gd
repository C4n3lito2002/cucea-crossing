extends Node

## Capturas de depuración de geometría (NO es parte del juego; se inyecta con tools/run_captura.sh). Las vistas se leen de DEBUG_VISTAS:
## "nombre:px,py,pz>ox,oy,oz[:fov];..." y se guardan en docs/depuracion_<nombre>.png

func _ready() -> void:
	PortadaCinematica.mostrada = true
	await get_tree().create_timer(1.0).timeout
	Profile.reset()
	Mission.iniciar_exploracion()
	Settings.calidad = 1
	await Mission.travel(Mission.SCENE_CAMPUS_LIBRE)
	await get_tree().create_timer(2.0).timeout
	var loc := get_tree().current_scene
	TimeManager.time_scale = 0.0
	TimeManager.hour = 12.0
	var clima_dbg := OS.get_environment("DEBUG_CLIMA") if OS.get_environment("DEBUG_CLIMA") != "" else "despejado"   # p. ej. DEBUG_CLIMA=lluvia
	Clima.set_modo(clima_dbg)
	Clima.forzar(clima_dbg)
	loc.ciclo.actualizar()
	GameUI.visible = false
	loc.minimapa.visible = false
	var est := loc.get_node("Estudiantes") as Estudiantes
	for g in est._grupos:
		est._desactivar(g)
	est.set_process(false)
	for v in OS.get_environment("DEBUG_VISTAS").split(";", false):
		var partes := v.split(":")
		var a := partes[1].split(">")
		var p := a[0].split(",")
		var o := a[1].split(",")
		loc.player.global_position = Vector3(float(p[0]), 0.95, float(p[2]))
		await get_tree().create_timer(3.0 if clima_dbg != "despejado" else 1.2).timeout
		var c := Camera3D.new()
		add_child(c)
		c.fov = float(partes[2]) if partes.size() > 2 else 70.0
		c.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		c.look_at(Vector3(float(o[0]), float(o[1]), float(o[2])), Vector3.UP)
		c.current = true
		for i in 6:
			await get_tree().process_frame
		get_tree().paused = false   # (si la ventana pierde el foco el juego abre el menú de pausa)
		PauseMenu.visible = false
		await get_tree().create_timer(0.5).timeout
		get_viewport().get_texture().get_image().save_png("/Users/cris/Desktop/cucea-crossing-claude/docs/depuracion_%s.png" % partes[0])
		print("SHOT ", partes[0])
		c.queue_free()
	get_tree().quit()
