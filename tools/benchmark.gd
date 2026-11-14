extends Node

## Benchmark de rendimiento (NO es parte del juego): se inyecta como autoload con tools/run_benchmark.sh.
## Desactiva el vsync y mide, por punto del campus, el tiempo real por cuadro (ms, promedio y p95), el tiempo de CPU
## (Performance.TIME_PROCESS / TIME_PHYSICS_PROCESS), el tiempo de render de CPU y GPU del viewport (ms) y los draw calls.
## Calidad por variable de entorno QUAL (0 Baja, 1 Media, 2 Alta).

## ms REALES por cuadro (CPU + GPU) sin depender del vsync ni de que macOS presente la ventana: dibuja N cuadros síncronos con `force_draw` + `force_sync`
## y mide el tiempo de pared de cada uno. (La API `viewport_get_measured_render_time_gpu` devuelve 0 en Metal: Godot 4.7 no lee marcas de tiempo de GPU allí.)
func ms_reales(n := 40) -> Dictionary:
	var ts: Array[float] = []
	for i in n:
		var t0 := Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		ts.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	ts.sort()
	return {"mediana": ts[n / 2], "p90": ts[mini(n - 1, int(n * 0.9))], "min": ts[0]}

func medir(etq: String, seg := 3.0) -> void:
	await get_tree().create_timer(1.0).timeout
	var tiempos: Array[float] = []
	var cpu_p := 0.0
	var cpu_f := 0.0
	var rcpu := 0.0
	var rgpu := 0.0
	var n := 0
	var vp := get_viewport().get_viewport_rid()
	var t := 0.0
	while t < seg:
		await get_tree().process_frame
		var d := get_process_delta_time()
		t += d
		tiempos.append(d * 1000.0)
		cpu_p += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		cpu_f += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		rcpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		rgpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		n += 1
	tiempos.sort()
	var media := 0.0
	for x in tiempos:
		media += x
	media /= float(n)
	var p95: float = tiempos[mini(n - 1, int(n * 0.95))]
	var real := ms_reales()
	var gpu_aprox := maxf(float(real["mediana"]) - rcpu / n, 0.0)
	print("BENCH q=%d %-26s REAL=%.2f ms (p90 %.2f · %.0f fps eq) cpu=%.2f gpu≈%.2f | vsync: frame=%.2f ms (%.0f fps) p95=%.2f | proceso=%.2f fisica=%.2f | render cpu=%.2f gpu(API)=%.2f | draw=%d prims=%dk | guardia ssr=%s niebla=%s" % [
		Settings.calidad, etq, real["mediana"], real["p90"], 1000.0 / float(real["mediana"]), rcpu / n, gpu_aprox, media, 1000.0 / media, p95, cpu_p / n, cpu_f / n, rcpu / n, rgpu / n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, "ahorro" if Settings.ahorro_ssr else "on", "ahorro" if Settings.ahorro_niebla else "on"])

## Margen térmico: repite la medición con 2.25x píxeles (la GPU "más lenta" de un equipo caliente); si aún da ≥ 60 fps hay holgura.
func medir_margen(etq: String) -> void:
	if OS.get_environment("MARGEN") == "":
		return
	for esc in [1.5, 2.0]:
		get_viewport().scaling_3d_scale = esc
		await medir("%s [x%.1f px]" % [etq, esc * esc])
	get_viewport().scaling_3d_scale = 1.0 if Settings.calidad > 0 else 0.75

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().create_timer(1.0).timeout
	Profile.reset()
	Settings.calidad = int(OS.get_environment("QUAL"))
	Mission.iniciar_exploracion()
	await Mission.travel(Mission.SCENE_CAMPUS_LIBRE)
	await get_tree().create_timer(1.5).timeout
	var loc := get_tree().current_scene
	var p: CharacterBody3D = loc.player
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	TimeManager.time_scale = 0.0
	TimeManager.hour = 13.0
	Clima.forzar("despejado")
	if OS.get_environment("SIN_MINIMAPA") != "":   # diagnóstico: descarta el costo del minimapa
		loc.minimapa.visible = false
	if OS.get_environment("SIN_LUCES") != "":
		for l in loc.find_children("*", "Light3D", true, false):
			if l != loc.ciclo.sun:
				(l as Light3D).visible = false
	var pts := {"entrada": [Vector3(-11.1, 1, -5), 0.0], "andador oeste": [Vector3(-11.1, 1, -150), 0.0], "cruce central": [Vector3(40, 1, -93), 90.0], "jardin": [Vector3(40, 1, -170), 0.0], "ceri": [Vector3(63, 1, -260), 0.0], "balcon piso 3": [Vector3(-19.0, 8.1, -150.0), 0.0]}
	if OS.get_environment("BENCH_MODO") == "estres":   # alta resolución real (la ventana la fija run_benchmark.sh), con y sin FSR 2.2
		if OS.get_environment("FSR") != "":
			Settings.fsr = OS.get_environment("FSR")
			if OS.get_environment("FSR_ESC") != "":
				Settings.fsr_escala = float(OS.get_environment("FSR_ESC"))
			Settings.apply_graphics()
		var ws := get_window().size
		var etq_e := "%dx%d %s" % [ws.x, ws.y, ("FSR2.2@%.2f" % Settings.fsr_escala) if Settings.fsr_activo() else "nativo"]
		for k3 in ["entrada", "balcon piso 3"]:
			p.global_position = pts[k3][0]
			p.rotation.y = deg_to_rad(pts[k3][1])
			await medir("%s %s" % [k3, etq_e])
		get_tree().quit()
		return
	# Máquina tibia: CALENTAR=<segundos> carga la GPU (4x píxeles) antes de medir, para reproducir el estado térmico de una sesión larga
	if OS.get_environment("CALENTAR") != "":
		p.global_position = pts["entrada"][0]
		get_viewport().scaling_3d_scale = 2.0
		await get_tree().create_timer(float(OS.get_environment("CALENTAR"))).timeout
		get_viewport().scaling_3d_scale = 1.0 if Settings.calidad > 0 else 0.75
		print("BENCH calentamiento de %s s terminado" % OS.get_environment("CALENTAR"))
	if OS.get_environment("SOLO_CLIMA") == "":
		for k in pts:
			p.global_position = pts[k][0]
			p.rotation.y = deg_to_rad(pts[k][1])
			await medir(k)
	# Margen de GPU: en macOS el vsync lo impone el sistema (los cuadros nunca bajan de 16.67 ms aunque sobre tiempo), así que se
	# sube la carga a 2.25x y 4x píxeles (escala 3D 1.5 y 2.0); donde los FPS caen bajo 60 se acabó el margen.
	for k2 in ([] if OS.get_environment("SOLO_CLIMA") != "" else ["entrada", "balcon piso 3"]):
		p.global_position = pts[k2][0]
		p.rotation.y = deg_to_rad(pts[k2][1])
		for esc in [1.5, 2.0]:
			get_viewport().scaling_3d_scale = esc
			await medir("%s x%.1f px" % [k2, esc * esc])
		get_viewport().scaling_3d_scale = 1.0 if Settings.calidad > 0 else 0.75
	Clima.forzar("despejado")
	TimeManager.hour = 7.5
	p.global_position = pts["jardin"][0]
	p.rotation.y = deg_to_rad(pts["jardin"][1])
	await get_tree().create_timer(2.0).timeout
	await medir("07:30 niebla matutina (volumétrica en Alta)")
	await medir_margen("07:30 niebla")
	TimeManager.hour = 18.2
	await get_tree().create_timer(2.0).timeout
	await medir("18:12 contraluz del follaje + hojas")
	TimeManager.hour = 20.0
	p.global_position = pts["andador oeste"][0]
	p.rotation.y = 0
	await medir("noche (salones con luz)")
	TimeManager.hour = 15.0
	Clima.forzar("despejado")
	await medir("15:00 despejado")
	Clima.forzar("nublado")
	await get_tree().create_timer(14.0).timeout
	await medir("15:00 nublado")
	Clima.forzar("tormenta")
	await get_tree().create_timer(14.0).timeout
	await medir("tormenta (SSR en Alta)")
	await medir_margen("tormenta")
	if OS.get_environment("SOLO_CLIMA") != "":
		get_tree().quit()
		return
	# diagnóstico del costo de la tormenta: con el SSR encendido se apagan por separado glow, SSAO y se bajan los pasos del SSR
	var cv: ClimaVisual = loc.clima_visual
	var env := (get_tree().get_first_node_in_group("mundo_env") as WorldEnvironment).environment
	cv.set_process(false)
	env.ssr_enabled = true
	env.glow_enabled = false
	await medir("tormenta SSR, sin glow")
	env.glow_enabled = true
	env.ssao_enabled = false
	await medir("tormenta SSR, sin SSAO")
	env.ssao_enabled = true
	env.ssr_max_steps = 20
	await medir("tormenta SSR 20 pasos (valor anterior)")
	env.ssr_enabled = false
	await medir("tormenta sin SSR")
	get_tree().quit()
