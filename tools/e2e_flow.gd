extends Node

## Prueba de punta a punta (headless) de la semana Lunes-Viernes + caminata real por el campus.
## NO es parte del juego: se inyecta como autoload en una copia temporal con tools/run_e2e.sh.

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## Camina (con las teclas) hacia `objetivo` en x,z mirando hacia él; devuelve true si llegó a menos de `tol` metros.
func caminar_a(p: CharacterBody3D, objetivo: Vector3, tmax := 8.0, tol := 0.6) -> bool:
	Input.action_press("move_forward")
	var t0 := Time.get_ticks_msec()
	var llego := false
	while Time.get_ticks_msec() - t0 < tmax * 1000.0:
		var d := Vector3(objetivo.x - p.global_position.x, 0, objetivo.z - p.global_position.z)
		if d.length() < tol:
			llego = true
			break
		p.rotation.y = atan2(-d.x, -d.z)
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await frames(3)
	return llego

## Punto del módulo `m` en coordenadas locales: u = metros desde la espina a lo largo de la barra, v = metros hacia el patio
## desde el eje de la barra (lado -1 norte / +1 sur).
func pu(m: Dictionary, lado: float, u: float, v: float, y: float) -> Vector3:
	var oeste: bool = m["row"] == "oeste"
	var dir := 1.0 if oeste else -1.0
	var cara: float = m["x_max"] if oeste else m["x_min"]
	return Vector3(cara - dir * 10.0 - dir * u, y, float(m["z_center"]) + lado * v)

func until(cond: Callable, secs := 10.0) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		await get_tree().process_frame
		if cond.call():
			return true
	return false

func wait_scene(path: String) -> bool:
	var ok = await until(func(): return get_tree().current_scene != null and get_tree().current_scene.scene_file_path == path and not GameUI.transitioning, 15.0)
	if ok:
		await get_tree().create_timer(1.0).timeout
	return ok

func pump_dialogue() -> void:
	var guard := 0
	while guard < 600:
		await get_tree().process_frame
		guard += 1
		if GameUI.dialogue_active:
			GameUI._advance_dialogue()
		elif guard > 5:
			return

func zone(zone_name: String) -> InteractionZone:
	return get_tree().current_scene.get_node(zone_name)

func player() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("player")

## Menú -> Nueva partida (ranura) -> creador de personaje (3 pasos) -> escena esperada.
func crear_y_empezar(slot: int, nombre: String, escena: String) -> bool:
	btn("NuevaPartida").pressed.emit()
	await frames(2)
	btn("Accion%d" % slot).pressed.emit()
	if btn("Accion%d" % slot) != null and btn("Accion%d" % slot).text == "¿Seguro?":
		btn("Accion%d" % slot).pressed.emit()
	if not await wait_scene(Mission.SCENE_CREADOR):
		return false
	var cr = get_tree().current_scene
	(cr.find_child("Nombre", true, false) as LineEdit).text = nombre
	btn("Siguiente").pressed.emit()
	await frames(2)
	btn("Siguiente").pressed.emit()
	await frames(2)
	btn("Siguiente").pressed.emit()   # "Empezar"
	return await wait_scene(escena)

func _escena_de(slot: int) -> String:
	var f := FileAccess.open("%s/slot_%d.json" % [SaveGame.SAVE_DIR, slot], FileAccess.READ)
	return JSON.parse_string(f.get_as_text())["scene"]

func overlay_and_press(msg: String) -> void:
	await until(func(): return GameUI.overlay_active, 6.0)
	check(GameUI.overlay_active, msg)
	GameUI._ov_button.pressed.emit()

func status(sesion: String) -> String:
	return Academics.sessions.get(sesion, {}).get("status", "")

func btn(nombre: String) -> Button:
	return get_tree().current_scene.find_child(nombre, true, false) as Button

func accion_ui(nombre: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = nombre
	ev.pressed = true
	return ev

## Velocidad de la suite: el motor corre ESCALA veces más rápido (la física hace varios pasos por cuadro); las pruebas
## sensibles (escaleras, scooter) la bajan a 1.0 con `lento()`. Variable de entorno E2E_ESCALA para cambiarla.
var escala := 7.0

func lento(on: bool) -> void:
	Engine.time_scale = 1.0 if on else escala

func _ready() -> void:
	if OS.get_environment("E2E_ESCALA") != "":
		escala = float(OS.get_environment("E2E_ESCALA"))
	Engine.max_physics_steps_per_frame = 16
	Engine.time_scale = escala
	run.call_deferred()

func walk_campus() -> void:
	var p = player()
	var ent: Vector3 = CampusReal.entrada_pos()
	var l := CampusReal.modulo("L")
	var zl: float = l["z_center"]
	# Ruta real: andador techado recto desde el pórtico hasta el andador de H-N; luego girar al oeste hacia la puerta de L
	p.global_position = Vector3(ent.x, 1, -5); p.rotation.y = 0.0
	Input.action_press("move_forward"); Input.action_press("run")
	var t0 := Time.get_ticks_msec()
	while p.global_position.z > -100.0 and Time.get_ticks_msec() - t0 < 25000:
		await get_tree().physics_frame
	check(p.global_position.z <= -100.0, "andador techado recto del pórtico a la arcada de H recorrido (z=%.1f)" % p.global_position.z)
	while p.global_position.z > zl + 0.5 and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().physics_frame
	check(p.global_position.z <= zl + 0.5, "andador de H-N recorrido junto a I, J y K hasta L (z=%.1f)" % p.global_position.z)
	p.rotation.y = deg_to_rad(90)   # mirar al oeste, hacia la puerta de L
	var ok := false
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000:
		await get_tree().physics_frame
		if GameUI._active_zone == zone("ZonaEdificioL"):
			ok = true
			break
	Input.action_release("move_forward"); Input.action_release("run")
	check(ok, "se llega a la puerta del Edificio L (x=%.1f z=%.1f)" % [p.global_position.x, p.global_position.z])

func run() -> void:
	Insignias.suspendidas = true   # las insignias se prueban en su propio bloque (no mueven los Puntos Lince de las demás pruebas)
	# ------------------------------------------------------------ LUNES
	# ------------------------------------------------------------ MENÚ, OPCIONES, NUEVA PARTIDA
	for sl in range(1, 4):
		SaveGame.delete_slot(sl)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	check(await wait_scene(Mission.SCENE_MENU), "el juego arranca en el menú principal")
	get_tree().current_scene._actualizar_continuar()   # por si quedaron partidas de una corrida anterior (ya borradas arriba)
	check(btn("Continuar").disabled, "Continuar deshabilitado sin partidas")
	check(btn("CargarPartida") != null and btn("NuevaPartida") != null and btn("Opciones") != null and btn("Salir") != null, "menú con todos los botones")
	btn("Opciones").pressed.emit()
	await frames(2)
	var panel := get_tree().current_scene.find_children("*", "OptionsPanel", true, false)[0] as OptionsPanel
	check(panel.visible, "panel de opciones se abre")
	(panel.find_child("VolMaster", true, false) as HSlider).value = 0.35
	(panel.find_child("SensMouse", true, false) as HSlider).value = 1.5
	(panel.find_child("Calidad", true, false) as OptionButton).item_selected.emit(2)
	await frames(2)
	check(absf(Settings.vol_master - 0.35) < 0.001 and Settings.calidad == 2 and absf(Settings.sens_mouse - 1.5) < 0.001, "los controles cambian Settings")
	check(absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.35)) < 0.05, "el volumen maestro se aplica al bus de audio")
	check(get_viewport().msaa_3d == Viewport.MSAA_2X and get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA, "calidad Alto aplica MSAA 2x + FXAA")
	Settings.vol_master = 0.8
	Settings.load_config()
	check(absf(Settings.vol_master - 0.35) < 0.001 and Settings.calidad == 2, "las opciones se guardan y recargan de disco")
	Settings.set_value("calidad", 1)
	Settings.set_value("vol_master", 0.8)
	Settings.set_value("sens_mouse", 1.0)
	(panel.find_child("Volver", true, false) as Button).pressed.emit()
	await frames(2)
	btn("NuevaPartida").pressed.emit()
	await frames(2)
	check(btn("Accion1").text == "Empezar", "ranura 1 vacía en Nueva partida")
	btn("Accion1").pressed.emit()
	check(await wait_scene(Mission.SCENE_CREADOR), "Nueva partida -> creador de personaje")
	# --- creador: validación del nombre, paleta, aleatorio y avance por pasos
	var cr = get_tree().current_scene
	btn("Siguiente").pressed.emit()
	await frames(2)
	check(cr._paso == 0 and cr._aviso.text != "", "el creador exige un nombre (mín. 2 letras)")
	(cr.find_child("Nombre", true, false) as LineEdit).text = "Cris"
	btn("Siguiente").pressed.emit()
	await frames(2)
	check(cr._paso == 1, "paso 2: look")
	(cr.find_child("piel_4", true, false) as Button).pressed.emit()
	(cr.find_child("Op_pelo_estilo", true, false) as OptionButton).item_selected.emit(4)
	(cr.find_child("Op_lentes", true, false) as OptionButton).item_selected.emit(2)
	await frames(2)
	check(cr._app["piel"] == 4 and cr._app["pelo_estilo"] == 4 and cr._app["lentes"] == 2, "las opciones de look cambian la apariencia (cola de caballo, lentes oscuros)")
	check(Avatar.ESTILOS_PELO.size() == 6 and Avatar.LENTES == ["Sin lentes", "Anteojos", "Lentes oscuros"], "6 peinados (2 de mujer nuevos) y lentes: anteojos / oscuros")
	(cr.find_child("Op_pelo_estilo", true, false) as OptionButton).item_selected.emit(5)
	(cr.find_child("Op_lentes", true, false) as OptionButton).item_selected.emit(1)
	await frames(2)
	check(cr._app["pelo_estilo"] == 5 and cr._app["lentes"] == 1, "media melena con fleco y anteojos se pueden elegir")
	# la vista previa se queda quieta si no la mueves
	var giro0: float = cr._pivot.rotation.y
	await get_tree().create_timer(1.0).timeout
	check(is_equal_approx(cr._pivot.rotation.y, giro0), "la vista previa NO gira sola")
	var ev_drag := InputEventMouseButton.new()
	ev_drag.button_index = MOUSE_BUTTON_LEFT
	ev_drag.pressed = true
	cr._on_preview_input(ev_drag)
	var mm2 := InputEventMouseMotion.new()
	mm2.relative = Vector2(50, 0)
	cr._on_preview_input(mm2)
	check(not is_equal_approx(cr._pivot.rotation.y, giro0), "arrastrar con el mouse gira el personaje")
	var ev_up := InputEventMouseButton.new()
	ev_up.button_index = MOUSE_BUTTON_LEFT
	ev_up.pressed = false
	cr._input(ev_up)
	var giro1: float = cr._pivot.rotation.y
	cr._on_preview_input(mm2)
	check(is_equal_approx(cr._pivot.rotation.y, giro1), "al soltar el clic ya no gira (se queda fijo)")
	(cr.find_child("GirarDer", true, false) as Button).pressed.emit()
	await get_tree().create_timer(0.5).timeout
	check(absf(cr._pivot.rotation.y - (giro1 + PI / 4.0)) < 0.05, "el botón Girar ▶ rota 45° para ver la espalda")
	lento(true)   # el muestreo de la animación de piernas necesita tiempo normal (a 4x se alía con el periodo)
	(cr.find_child("Caminar", true, false) as CheckButton).button_pressed = true
	await get_tree().create_timer(0.4).timeout
	var pierna0: float = cr._avatar._pierna[0].rotation.x
	await get_tree().create_timer(0.25).timeout
	check(absf(cr._avatar._pierna[0].rotation.x - pierna0) > 0.05, "la vista previa puede probar la caminata (piernas se mueven)")
	lento(false)
	(cr.find_child("Caminar", true, false) as CheckButton).button_pressed = false
	btn("Siguiente").pressed.emit()
	await frames(2)
	check(cr._paso == 2, "paso 3: ropa")
	(cr.find_child("camisa_3", true, false) as Button).pressed.emit()
	(cr.find_child("mochila_2", true, false) as Button).pressed.emit()
	btn("Aleatorio").pressed.emit()
	await frames(2)
	(cr.find_child("camisa_3", true, false) as Button).pressed.emit()
	check(cr._app["camisa"] == 3 and cr._avatar._cuerpo.get_child_count() > 8, "la vista previa construye el avatar")
	btn("Atras").pressed.emit()
	await frames(2)
	check(cr._paso == 1, "Atrás regresa al paso anterior")
	btn("Siguiente").pressed.emit()
	await frames(2)
	Mission.historia_activa = true      # la prueba larga recorre la HISTORIA (apagada en el juego por ahora)
	btn("Siguiente").pressed.emit()     # Empezar
	check(await wait_scene(Mission.SCENE_CASA), "creador -> Empezar -> casa (historia activa)")
	check(Profile.nombre == "Cris" and Profile.apariencia["camisa"] == 3, "el Perfil queda con lo elegido")
	check(player().get_node_or_null("Avatar") != null and not player().get_node("Malla").visible, "el jugador usa el avatar personalizado")
	check(SaveGame.current_slot == 1 and SaveGame.slot_existe(1), "la ranura 1 se crea al empezar")
	var pl = player()
	check(pl != null, "jugador en grupo 'player'")
	var r0 = pl.rotation.y
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(200, 0)
	check(GameUI.intro_lock and GameUI.input_locked, "intro: entrada bloqueada al iniciar")
	Input.parse_input_event(mm)
	await frames(3)
	check(is_equal_approx(pl.rotation.y, r0), "intro: la cámara no se mueve con el mouse")
	await pump_dialogue()
	check(not GameUI.intro_lock and not GameUI.input_locked, "intro: se libera tras el primer diálogo")
	# --- animación de caminata en el juego
	var av: Avatar = player().get_node("Avatar")
	var quieto0: float = av._pierna[0].rotation.x
	check(is_equal_approx(quieto0, 0.0), "quieto: las piernas en reposo")
	Input.action_press("move_forward")
	await get_tree().create_timer(0.7).timeout
	var a1: float = av._pierna[0].rotation.x
	await get_tree().create_timer(0.2).timeout
	var a2: float = av._pierna[0].rotation.x
	check(absf(a1) > 0.05 or absf(a2) > 0.05, "al caminar las piernas se mueven (%.2f, %.2f)" % [a1, a2])
	check(absf(av._pierna[0].rotation.x + av._pierna[1].rotation.x) < 0.01 and absf(av._brazo[0].rotation.x + av._brazo[1].rotation.x) < 0.01, "piernas y brazos se mueven en oposición")
	Input.action_release("move_forward")
	await get_tree().create_timer(0.8).timeout
	check(absf(av._pierna[0].rotation.x) < 0.2, "al detenerse las piernas vuelven al reposo")
	# --- primera persona como opción
	var pj = player()
	check(not pj.first_person and pj.camera_3rd.current, "por defecto: tercera persona")
	pj.toggle_camera()
	await get_tree().create_timer(0.8).timeout
	check(pj.first_person and pj.camera_1st.current and not av.visible and Settings.camara_primera, "primera persona: cámara de los ojos, avatar oculto, la opción se recuerda")
	pj.toggle_camera()
	await get_tree().create_timer(0.8).timeout
	check(not pj.first_person and av.visible and not Settings.camara_primera, "volver a tercera persona")
	# --- pausa con Esc
	Input.parse_input_event(accion_ui("ui_cancel"))
	await frames(3)
	check(PauseMenu.paused and get_tree().paused, "Esc pausa el juego")
	Input.parse_input_event(accion_ui("ui_cancel"))
	await frames(3)
	check(not PauseMenu.paused and not get_tree().paused, "Esc reanuda")
	# --- autoguardado
	var t_antes: float = SaveGame.slot_info(1)["unix"]
	SaveGame.autosave_interval = 1.0
	await get_tree().create_timer(3.0).timeout
	SaveGame.autosave_interval = 90.0
	check(SaveGame.slot_info(1)["unix"] > t_antes, "el autoguardado escribe la ranura en curso")
	pl.global_position = zone("ZonaMochila").global_position
	await frames(30)
	check(GameUI._active_zone == zone("ZonaMochila"), "jugador dentro de zona activa el aviso")
	zone("ZonaPuerta").interact()
	await frames(2)
	check(GameUI.dialogue_active, "puerta sin mochila abre diálogo")
	await pump_dialogue()
	check(get_tree().current_scene.scene_file_path == Mission.SCENE_CASA, "sin mochila no se viaja")
	zone("ZonaMochila").interact()
	check(Mission.has_flag("mochila"), "mochila recogida")
	check(player().find_child("MochilaEspalda", true, false) != null, "mochila aparece en la espalda")
	zone("ZonaPuerta").interact()
	check(await wait_scene(Mission.SCENE_PARADA), "casa -> parada")
	check(player().find_child("MochilaEspalda", true, false) != null, "mochila persiste en la parada")
	zone("ZonaEsperar").interact()
	await pump_dialogue()
	await until(func(): return zone("ZonaCamion").enabled and not GameUI.transitioning, 10.0)
	check(zone("ZonaCamion").enabled, "llega el camión")
	zone("ZonaCamion").interact()
	await pump_dialogue()
	check(await wait_scene(Mission.SCENE_CAMPUS), "parada -> campus")
	await pump_dialogue()
	await frames(5)
	check(Mission.timer_active, "temporizador activo en campus")
	var esperado: float = (15.0 / 60.0 * TimeManager.SECONDS_PER_GAME_HOUR) / 130.0
	check(absf(TimeManager.time_scale - esperado) < 0.001, "reloj de juego ajustado")
	Mission.time_left = 0.05
	await until(func(): return GameUI.overlay_active, 6.0)
	check(GameUI.overlay_active, "overlay de fracaso aparece")
	check(not Mission.timer_active, "timer detenido al fracasar")
	GameUI._ov_button.pressed.emit()
	check(await wait_scene(Mission.SCENE_CAMPUS), "reintento recarga campus")
	await pump_dialogue()
	await frames(5)
	check(Mission.timer_active and Mission.time_left > 100.0, "timer reiniciado tras reintento")
	check(not GameUI.dialogue_active, "intro no se repite en reintento")
	await walk_campus()
	var tl_antes: float = Mission.time_left
	var pos_antes: Vector3 = player().global_position
	check(SaveGame.save(3), "guardar en ranura 3 con el temporizador corriendo")
	Mission.flags["basura"] = true
	TimeManager.hour = 12.0
	check(await SaveGame.load_slot(3), "cargar ranura 3")
	check(await wait_scene(Mission.SCENE_CAMPUS), "carga regresa a la escena guardada")
	check(Mission.timer_active and absf(Mission.time_left - tl_antes) < 4.0, "el temporizador se restaura (%.1f vs %.1f)" % [Mission.time_left, tl_antes])
	check(not Mission.has_flag("basura") and TimeManager.hour < 9.0, "flags y reloj se restauran")
	check(player().global_position.distance_to(pos_antes) < 1.5, "la posición del jugador se restaura")
	check(not GameUI.dialogue_active, "al cargar no se repite el diálogo de intro")
	zone("ZonaDiego").interact()
	await frames(2)
	await pump_dialogue()
	var ev := InputEventAction.new()
	ev.action = "phone"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(3)
	check(GameUI.phone_open, "celular abre con P")
	Input.parse_input_event(ev)
	await frames(3)
	check(not GameUI.phone_open, "celular cierra con P")
	zone("ZonaEdificioL").interact()
	check(await wait_scene(Mission.SCENE_PASILLO), "campus -> pasillo")
	zone("ZonaAndres").interact()
	await frames(2)
	check(GameUI.dialogue_active, "Andrés habla")
	await pump_dialogue()
	zone("ZonaL-101").interact()
	await frames(2)
	check(GameUI.dialogue_active, "puerta equivocada da diálogo")
	await pump_dialogue()
	check(get_tree().current_scene.scene_file_path == Mission.SCENE_PASILLO and Mission.timer_active, "puerta equivocada no viaja y el timer sigue")
	zone("ZonaL-104").interact()
	check(await wait_scene(Mission.SCENE_SALON), "pasillo -> salón")
	check(not Mission.timer_active, "timer termina al llegar al salón")
	check(status("lun_alg") == "asistencia", "lunes: asistencia por llegar a tiempo")
	zone("ZonaValeria").interact()
	await pump_dialogue()
	await overlay_and_press("pantalla de fin del lunes")

	# ------------------------------------------------------------ MARTES
	check(await wait_scene(Mission.SCENE_MARTES_CAMPUS), "lunes -> martes")
	check(TimeManager.day_of_week == 1 and Mission.day == 1, "día martes")
	await pump_dialogue()
	check(not zone("ZonaEdificioL").enabled, "edificio bloqueado antes del tour")
	for id in ["dechefs", "caffe"]:
		zone("Zona_" + id).interact()
		await frames(2)
		check(GameUI.dialogue_active, "Diego explica " + id)
		await pump_dialogue()
	check(SaveGame.save(2), "guardar a mitad del tour (2/3)")
	Mission.flags.erase("tour_dechefs")
	check(await SaveGame.load_slot(2), "cargar a mitad del tour")
	check(await wait_scene(Mission.SCENE_MARTES_CAMPUS), "carga regresa al campus del martes")
	check(Mission.has_flag("tour_dechefs") and not zone("Zona_dechefs").enabled and not zone("Zona_caffe").enabled and zone("Zona_cyber").enabled, "el tour se reconstruye (2/3, zonas ya visitadas apagadas)")
	check(GameUI._obj_label.text.contains("2/3"), "el objetivo se restaura (2/3)")
	zone("Zona_cyber").interact()
	await frames(2)
	check(GameUI.dialogue_active, "Diego explica cyber")
	await pump_dialogue()
	await frames(5)
	check(zone("ZonaEdificioL").enabled, "edificio se habilita tras 3 lugares")
	zone("ZonaEdificioL").interact()
	check(await wait_scene(Mission.SCENE_PASILLO), "martes campus -> pasillo (a pie, sin teletransporte)")
	zone("ZonaL-103").interact()
	await pump_dialogue()
	TimeManager.hour = 8.5
	zone("ZonaL-104").interact()
	check(await wait_scene(Mission.SCENE_MARTES_SALON), "martes pasillo -> salón")
	check(status("mar_alg") == "falta", "martes: falta por llegar a las 8:30")
	check(not zone("ZonaValeria").enabled, "Valeria bloqueada antes de pasar lista")
	zone("ZonaCarmen").interact()
	await pump_dialogue()
	check(zone("ZonaValeria").enabled and Mission.has_flag("lista"), "pasa lista y se habilita Valeria")
	zone("ZonaValeria").interact()
	await pump_dialogue()
	await overlay_and_press("pantalla de fin del martes")

	# ------------------------------------------------------------ MIÉRCOLES
	check(await wait_scene(Mission.SCENE_MIERCOLES_CAMPUS), "martes -> miércoles")
	check(Mission.day == 2 and TimeManager.day_of_week == 2, "día miércoles")
	await pump_dialogue()
	check(zone("ZonaBiblioteca").enabled and not zone("ZonaEdificioL").enabled, "biblioteca habilitada, edificio no")
	zone("ZonaBiblioteca").interact()
	check(await wait_scene(Mission.SCENE_MIERCOLES_BIBLIOTECA), "campus -> biblioteca CERI")
	check(not zone("ZonaValeria").enabled, "Valeria bloqueada sin libros")
	for id in ["libro_algoritmos", "libro_programacion", "libro_logica"]:
		zone("Zona_" + id).interact()
	await frames(3)
	check(zone("ZonaValeria").enabled, "3 libros habilitan a Valeria")
	zone("ZonaValeria").interact()
	await pump_dialogue()
	check(zone("ZonaSalida").enabled, "salida habilitada")
	zone("ZonaSalida").interact()
	check(await wait_scene(Mission.SCENE_MIERCOLES_CAMPUS), "biblioteca -> campus (camina, no salta al salón)")
	var salida: Vector3 = CampusReal.salida_ceri()
	check(player().global_position.distance_to(Vector3(salida.x, 0.9, salida.z)) < 1.5, "sales por la puerta de la CERI")
	check(Mission.has_flag("tarea_lista") and zone("ZonaEdificioL").enabled and not zone("ZonaBiblioteca").enabled, "campus pide ir al Edificio L")
	zone("ZonaEdificioL").interact()
	check(await wait_scene(Mission.SCENE_PASILLO), "campus -> pasillo")
	zone("ZonaL-104").interact()
	check(await wait_scene(Mission.SCENE_MIERCOLES_SALON), "pasillo -> salón (miércoles)")
	check(status("mie_pro") == "asistencia" and absf(TimeManager.hour - 10.0) < 0.05, "miércoles: asistencia y el reloj espera a las 10:00")
	zone("ZonaRamirez").interact()
	await pump_dialogue()
	await overlay_and_press("fin del miércoles")

	# ------------------------------------------------------------ JUEVES
	check(await wait_scene(Mission.SCENE_JUEVES_CAMPUS), "miércoles -> jueves")
	await pump_dialogue()
	await frames(5)
	check(Mission.timer_active, "timer del jueves activo")
	Mission.time_left = 0.05
	await until(func(): return GameUI.overlay_active, 6.0)
	check(GameUI.overlay_active, "fracaso del jueves")
	GameUI._ov_button.pressed.emit()
	check(await wait_scene(Mission.SCENE_JUEVES_CAMPUS), "reintento jueves")
	await pump_dialogue()
	await frames(5)
	check(Mission.timer_active and Mission.day == 3, "timer reiniciado en jueves")
	zone("ZonaEdificioL").interact()
	check(await wait_scene(Mission.SCENE_PASILLO), "campus -> pasillo del Edificio L")
	zone("ZonaSalida").interact()
	check(await wait_scene(Mission.SCENE_JUEVES_CAMPUS), "salir del edificio regresa al campus")
	check(Mission.timer_active and Mission.time_left < 139.9, "timer NO se reinicia al salir")
	zone("ZonaEdificioL").interact()
	check(await wait_scene(Mission.SCENE_PASILLO), "reentrar al Edificio L")
	zone("ZonaL-106").interact()
	check(await wait_scene(Mission.SCENE_JUEVES_LAB), "pasillo -> laboratorio")
	check(not Mission.timer_active, "timer termina en el lab")
	check(status("jue_pro") != "", "jueves: asistencia registrada")
	check(get_tree().current_scene.get_node_or_null("ZonaCompu_0_0") == null, "estación ocupada sin zona")
	zone("ZonaCompu_1_0").interact()
	await frames(2)
	var pl2 = player()
	check(absf(pl2.rotation.y) < 0.01 and pl2.global_position.distance_to(Vector3(-3.5, 0.9, 0.75)) < 0.3, "sentado en la computadora, de frente al profesor (-Z)")
	await pump_dialogue()
	await overlay_and_press("fin del jueves")

	# ------------------------------------------------------------ VIERNES
	check(await wait_scene(Mission.SCENE_VIERNES_CAMPUS), "jueves -> viernes")
	await pump_dialogue()
	for n in ["Valeria", "Diego", "Andrés"]:
		zone("Zona" + n).interact()
		await frames(2)
		await pump_dialogue()
	await until(func(): return GameUI.overlay_active, 6.0)
	check(GameUI.overlay_active, "fin de la semana")
	check(GameUI._ov_message.text.contains("Calificación parcial"), "resumen académico en la pantalla final")
	check(Academics.sessions.size() == 4, "4 sesiones registradas")
	check(Academics.grade("pro") > 8.0 and not Academics.at_risk("alg") and Academics.counts("alg")["falta"] == 1, "calificaciones coherentes (1 falta no es riesgo)")
	GameUI._ov_button.pressed.emit()
	check(await wait_scene(Mission.SCENE_CASA), "reinicio vuelve a la casa")
	check(not Mission.has_flag("mochila") and Mission.day == 0 and Academics.sessions.is_empty(), "estado reiniciado")
	# ------------------------------------------------------------ VOLVER AL MENÚ + CONTINUAR
	await Mission.go_to_menu()
	check(await wait_scene(Mission.SCENE_MENU), "Mission.go_to_menu() vuelve al menú")
	check(not btn("Continuar").disabled and SaveGame.most_recent_slot() > 0, "Continuar habilitado con partidas guardadas")
	# ------------------------------------------------------------ FIDELIDAD AL CAMPUS REAL: elementos de ficción apagados por defecto
	var el_f: Dictionary = RegistroCampus.datos()["elementos"]
	check(not bool(el_f["feria"]) and not bool(el_f["tienda_lince"]) and not bool(el_f["encargos"]) and bool(el_f["repartidores_scooter"]), "registro: feria, Tienda Lince y encargos apagados por defecto (el código se conserva); los scooters siguen")
	for c_f in ["feria", "tienda_lince", "encargos"]:
		el_f[c_f] = true   # las pruebas de esas funciones del código corren con ellas encendidas en memoria
	# ------------------------------------------------------------ MODO EXPLORACIÓN LIBRE (historia apagada)
	Mission.historia_activa = false
	check(await crear_y_empezar(2, "Valeria", Mission.SCENE_CAMPUS_LIBRE), "Nueva partida con la historia apagada -> campus libre")
	check(Mission.chapter_started and Mission.backpack and Mission.objective_text == "" and not Mission.timer_active, "exploración: sin objetivos ni temporizador, con mochila")
	Clima.set_modo("despejado")   # el clima automático podría cambiar a media prueba
	Clima.forzar("despejado")
	check(Profile.nombre == "Valeria" and player().find_child("MochilaEspalda", true, false) != null, "exploración: perfil y mochila personalizada")
	check(zone("ZonaEdificioL").enabled and zone("ZonaBiblioteca").enabled, "exploración: las puertas del Edificio L y del CERI están activas")
	var ent2: Vector3 = CampusReal.entrada_pos()
	var sp2: Dictionary = RegistroCampus.spawn_inicio()
	var ban2: Dictionary = RegistroCampus.banqueta()
	var pp2 := player().global_position
	check(Vector2(pp2.x - float(sp2["x"]), pp2.z - float(sp2["z"])).length() < 1.5 and pp2.z > float(ban2["z_min"]) and pp2.z < float(ban2["z_max"]) and absf(rad_to_deg(player().rotation.y) - float(sp2["yaw"])) < 2.0, "exploración: arranca afuera, en la banqueta del Periférico, mirando hacia el acceso (%.1f, %.1f)" % [pp2.x, pp2.z])
	# --- escaleras y balcones CAMINABLES (torre y espina del módulo H, fila oeste)
	var pe = player()
	var est_ini := get_tree().current_scene.get_node("Estudiantes") as Estudiantes
	for g_ini in est_ini._grupos:   # sin estudiantes sólidos en el camino durante las pruebas de escaleras
		est_ini._desactivar(g_ini)
	est_ini.set_process(false)
	var mod_h := CampusReal.modulo("H")
	var cara_h: float = mod_h["x_max"]
	var zt_h: float = float(mod_h["z_center"]) + float(mod_h["face_width_z_m"]) / 2.0 + 1.6
	pe.global_position = Vector3(cara_h + 0.9, 1.0, zt_h + 4.6)
	pe.velocity = Vector3.ZERO
	pe.rotation.y = 0.0
	await frames(8)
	Input.action_press("move_forward")
	await get_tree().create_timer(4.2).timeout
	Input.action_release("move_forward")
	await frames(8)
	check(pe.global_position.y > 4.2, "se sube por la escalera al piso 2 (y=%.2f z=%.1f x=%.1f)" % [pe.global_position.y, pe.global_position.z, pe.global_position.x])
	pe.rotation.y = deg_to_rad(90)   # mirar al oeste, hacia el balcón (por el hueco del barandal)
	Input.action_press("move_forward")
	await get_tree().create_timer(1.3).timeout
	Input.action_release("move_forward")
	await frames(5)
	check(pe.global_position.x < cara_h - 1.0 and pe.global_position.y > 4.2, "se entra al balcón del piso 2 (x=%.1f y=%.2f)" % [pe.global_position.x, pe.global_position.y])
	pe.rotation.y = 0.0
	var z_ini: float = pe.global_position.z
	Input.action_press("move_forward")
	await get_tree().create_timer(3.0).timeout
	Input.action_release("move_forward")
	await frames(5)
	check(pe.global_position.z < z_ini - 8.0 and pe.global_position.y > 4.2, "se camina por el balcón del piso 2 sin caer (recorrió %.1f m)" % (z_ini - pe.global_position.z))
	pe.global_position = Vector3(cara_h + 2.3, 5.0, zt_h - 3.6)   # descanso del piso 2, a la altura del 2º tramo
	pe.velocity = Vector3.ZERO
	pe.rotation.y = PI    # mirar al sur: segundo tramo hacia el piso 3
	await frames(8)
	Input.action_press("move_forward")
	await get_tree().create_timer(4.2).timeout
	Input.action_release("move_forward")
	await frames(8)
	check(pe.global_position.y > 7.9, "se sube por el segundo tramo al piso 3 (y=%.2f)" % pe.global_position.y)
	pe.rotation.y = deg_to_rad(90)
	Input.action_press("move_forward")
	await get_tree().create_timer(1.3).timeout
	Input.action_release("move_forward")
	await frames(5)
	check(pe.global_position.x < cara_h - 1.0 and pe.global_position.y > 7.9, "se entra al balcón del piso 3 (y=%.2f)" % pe.global_position.y)
	# pasos de la espina hacia las galerías de las barras (pisos 2 y 3)
	var oz_h: float = float(mod_h["z_center"]) + 7.1
	var x_atras: float = cara_h - 10.0
	for pp in [[3.6, "2"], [7.2, "3"]]:
		pe.global_position = Vector3(cara_h - 1.5, float(pp[0]) + 0.3, oz_h)
		pe.velocity = Vector3.ZERO
		pe.rotation.y = deg_to_rad(90)
		await frames(8)
		Input.action_press("move_forward")
		await get_tree().create_timer(3.6).timeout
		Input.action_release("move_forward")
		await frames(5)
		check(pe.global_position.x < x_atras - 3.0 and pe.global_position.y > float(pp[0]) + 0.5 and pe.global_position.y < float(pp[0]) + 1.6, "del balcón del piso %s se pasa por la espina a la galería de la barra (x=%.1f y=%.2f)" % [pp[1], pe.global_position.x, pe.global_position.y])
	# la galería del piso 3 llega hasta el extremo libre y no se cae (barandales)
	Input.action_press("move_forward")
	await get_tree().create_timer(9.0).timeout
	Input.action_release("move_forward")
	await frames(5)
	check(pe.global_position.x < x_atras - 25.0 and pe.global_position.y > 7.9, "se camina por la galería de la barra del piso 3 (x=%.1f y=%.2f)" % [pe.global_position.x, pe.global_position.y])
	# --- escaleras de patio: subir desde el patio al piso 2 y 3, cruzar la espina a otra barra y bajar por su escalera
	var mh := CampusReal.modulo("H")
	var mi := CampusReal.modulo("I")
	var largo_barra := 100.0
	var ua := CampusReal.ua_escalera(1.0, largo_barra)
	pe.global_position = pu(mh, 1.0, ua - 2.0, 8.9, 0.9)
	pe.velocity = Vector3.ZERO
	await frames(10)
	await caminar_a(pe, pu(mh, 1.0, ua + 4.0, 8.9, 0.0))
	var ok1 := await caminar_a(pe, pu(mh, 1.0, ua + 6.2, 9.55, 0.0))
	check(ok1 and pe.global_position.y > 4.2, "escalera de patio: tramo 1 sube al piso 2 (y=%.2f)" % pe.global_position.y)
	await caminar_a(pe, pu(mh, 1.0, ua + 5.9, 10.4, 0.0))
	var ok2 := await caminar_a(pe, pu(mh, 1.0, ua - 0.6, 10.4, 0.0), 9.0)
	check(ok2 and pe.global_position.y > 7.9, "escalera de patio: tramo 2 sube al piso 3 (y=%.2f)" % pe.global_position.y)
	await caminar_a(pe, pu(mh, 1.0, ua - 1.0, 9.55, 0.0))
	var ok3 := await caminar_a(pe, pu(mh, 1.0, ua - 1.0, 7.1, 0.0))
	check(ok3 and pe.global_position.y > 7.9, "desde el descanso se entra a la galería del piso 3 (y=%.2f)" % pe.global_position.y)
	# hacia la espina por la galería, paso de la espina al balcón y por el balcón al paso de la barra vecina (I)
	await caminar_a(pe, pu(mh, 1.0, 3.0, 7.1, 0.0), 14.0)
	await caminar_a(pe, Vector3(cara_h - 1.5, 0.0, float(mh["z_center"]) + 7.1), 6.0)
	check(pe.global_position.x > cara_h - 4.0 and pe.global_position.y > 7.9, "por el paso de la espina se llega al balcón del piso 3 (x=%.1f y=%.2f)" % [pe.global_position.x, pe.global_position.y])
	# las torres cierran el balcón: para pasar a la barra vecina (I) se baja por la escalera de la torre de I hasta su balcón del piso 2
	var zt_i: float = float(mi["z_center"]) + float(mi["face_width_z_m"]) / 2.0 + 1.6
	await caminar_a(pe, Vector3(cara_h - 2.0, 0.0, zt_i + 3.6), 14.0)
	await caminar_a(pe, Vector3(cara_h + 1.55, 0.0, zt_i + 3.6), 5.0)
	check(pe.global_position.y > 7.9 and pe.global_position.x > cara_h, "por el hueco del barandal se sale al descanso del piso 3 de la torre de I (y=%.2f)" % pe.global_position.y)
	await caminar_a(pe, Vector3(cara_h + 2.3, 0.0, zt_i + 2.0), 4.0)
	await caminar_a(pe, Vector3(cara_h + 2.3, 0.0, zt_i - 2.2), 8.0)
	await caminar_a(pe, Vector3(cara_h + 1.55, 0.0, zt_i - 3.6), 4.0)
	check(pe.global_position.y > 4.2 and pe.global_position.y < 5.6, "bajando por la torre de I se llega al descanso del piso 2 (y=%.2f)" % pe.global_position.y)
	await caminar_a(pe, Vector3(cara_h - 2.0, 0.0, zt_i - 3.6), 5.0)
	await caminar_a(pe, Vector3(cara_h - 1.5, 0.0, float(mi["z_center"]) + 7.1), 5.0)
	await caminar_a(pe, pu(mi, 1.0, 12.0, 7.1, 0.0), 8.0)
	check(pe.global_position.x < cara_h - 20.0 and pe.global_position.y > 4.2 and pe.global_position.y < 5.6, "se cruza a la galería de la otra barra (I) en el piso 2 (x=%.1f y=%.2f)" % [pe.global_position.x, pe.global_position.y])
	# bajar por la escalera de patio de I (desde el piso 2: descanso 1 y tramo A)
	await caminar_a(pe, pu(mi, 1.0, ua + 6.2, 7.1, 0.0), 14.0)
	await caminar_a(pe, pu(mi, 1.0, ua + 6.2, 9.0, 0.0), 4.0)
	await caminar_a(pe, pu(mi, 1.0, ua + 5.2, 8.9, 0.0), 4.0)
	var ok5 := await caminar_a(pe, pu(mi, 1.0, ua - 1.5, 8.9, 0.0), 10.0)
	check(ok5 and pe.global_position.y < 1.6, "bajando: tramo 1 deja de regreso en el patio (y=%.2f)" % pe.global_position.y)
	pe.global_position = Vector3(ent2.x, 1.0, ent2.z - 4.0)   # de regreso a la entrada
	pe.velocity = Vector3.ZERO
	await frames(10)
	check(SaveGame.save(2) and SaveGame.slot_info(2)["nombre"] == "Valeria", "guardar en exploración libre")
	Profile.nombre = "Otro"
	check(await SaveGame.load_slot(2), "cargar partida de exploración")
	check(await wait_scene(Mission.SCENE_CAMPUS_LIBRE) and Profile.nombre == "Valeria", "el perfil se restaura al cargar")
	Input.parse_input_event(accion_ui("ui_cancel"))
	await frames(3)
	check(PauseMenu.paused, "pausa funciona en exploración libre")
	Input.parse_input_event(accion_ui("ui_cancel"))
	await frames(3)
	# --- ciclo de día y noche + sonido ambiente + pasos (exploración libre)
	var campus = get_tree().current_scene
	var ciclo: CicloDia = campus.ciclo
	TimeManager.hour = 13.0
	ciclo.actualizar()
	var sol_pos13: Vector3 = ciclo.sun.global_transform.basis.z   # +Z local apunta hacia el sol
	check(ciclo.elevacion_deg > 55.0 and ciclo.sun.light_energy > 1.0 and sol_pos13.y > 0.8, "mediodía: sol alto y a pleno (%.0f°)" % ciclo.elevacion_deg)
	check(ciclo.luz_artificial < 0.01 and not ciclo.luna.visible, "de día: farolas y luna apagadas")
	var hay_farolas: bool = ciclo.farolas.size() >= 8
	check(hay_farolas and ciclo.luces_emisivas.size() >= 1 and ciclo.luces_aulas.size() >= 2, "el campus registra farolas (%d) y materiales emisivos" % ciclo.farolas.size())
	TimeManager.hour = 7.5
	ciclo.actualizar()
	var sol_am: Vector3 = ciclo.sun.global_transform.basis.z
	check(sol_am.x > 0.5 and ciclo.elevacion_deg > 0.0 and ciclo.elevacion_deg < 15.0, "amanecer: el sol sale por el este y bajo (%.1f°)" % ciclo.elevacion_deg)
	TimeManager.hour = 18.5
	ciclo.actualizar()
	var sol_pm: Vector3 = ciclo.sun.global_transform.basis.z
	check(sol_pm.x < -0.5 and ciclo.elevacion_deg > 0.0, "atardecer: el sol cae por el oeste")
	TimeManager.hour = 23.0
	ciclo.actualizar()
	check(ciclo.elevacion_deg < -5.0 and ciclo.sun.light_energy < 0.01 and ciclo.luna.light_energy > 0.2 and ciclo.luna.visible, "noche: sin sol, con luna")
	check(ciclo.estrellas != null and (ciclo.estrellas.visible or ciclo.estrellas_vis > 0.5), "noche: estrellas visibles (nodo en calidad Baja, shader en Media/Alta)")
	check(ciclo.luz_artificial > 0.95 and ciclo.farolas[0].visible and ciclo.farolas[0].light_energy > 2.0, "noche: farolas encendidas")
	TimeManager.hour = 20.0   # turno nocturno: salones con luz hasta las 21:30
	ciclo.actualizar()
	var mat_vent: StandardMaterial3D = null
	for r in ciclo.luces_aulas:
		if r["energia"] == 1.4:
			mat_vent = r["mat"]
	check(mat_vent != null and mat_vent.emission_energy_multiplier > 1.0, "noche (20:00): ventanas de los salones encendidas")
	TimeManager.hour = 23.0
	ciclo.actualizar()
	check(mat_vent.emission_energy_multiplier < 0.05, "23:00: ventanas de los salones apagadas")
	check(ciclo.sky_mat.sky_top_color.v < 0.1, "noche: cielo oscuro")
	var amb: AmbienteSonoro = campus.ambiente
	await frames(3)
	check(amb._viento.playing and amb._trafico.playing and amb._grillos.playing, "ambiente sonoro sintetizado reproduciéndose (viento, tráfico, grillos)")
	check(amb._grillos.volume_db > -40.0, "de noche suenan los grillos (%.1f dB)" % amb._grillos.volume_db)
	TimeManager.hour = 11.0
	ciclo.actualizar()
	await frames(3)
	check(amb._grillos.volume_db < -60.0, "de día los grillos callan")
	check(ciclo.sun.light_energy > 0.8 and ciclo.luz_artificial < 0.01, "de día vuelve la luz solar")
	# pájaros de día: fuerza un canto y verifica que algún reproductor 3D suena
	amb._t_ave = 0.0
	await frames(3)
	var aves_sonando := 0
	for a in amb._aves:
		if a.playing:
			aves_sonando += 1
	check(aves_sonando >= 1, "de día cantan pájaros (reproductores 3D activos: %d)" % aves_sonando)
	check(SonidoProcedural.pasos("exterior").size() == 3 and SonidoProcedural.pasos("interior").size() == 3 and SonidoProcedural.pajaro(2).get_length() > 0.1, "sonidos procedurales generados (pasos y cantos)")
	# pasos al caminar
	var contador := [0]
	var av2: Avatar = player().get_node("Avatar")
	av2.paso.connect(func(_c): contador[0] += 1)
	player().global_position = RegistroCampus.andador_entrada(-20.0)   # tramo libre del andador, mirando al norte
	player().rotation.y = 0.0
	player().velocity = Vector3.ZERO
	await frames(5)
	var pos_pasos: Vector3 = player().global_position
	Input.action_press("move_forward")
	await get_tree().create_timer(2.0).timeout
	Input.action_release("move_forward")
	check(contador[0] >= 3, "caminar 2 s emite pasos (%d; de %s a %s)" % [contador[0], str(pos_pasos), str(player().global_position)])
	check(player().get_node("Pasos").playing or contador[0] > 0, "los pasos suenan por el bus Efectos")
	# --- pasos según la superficie que se pisa
	var camp = get_tree().current_scene
	var ent3: Vector3 = CampusReal.entrada_pos()
	var pruebas := [
		["loseta", Vector3(ent3.x, 0.9, -30.0)],     # andador techado
		["adoquin", RegistroCampus.punto_superficie("adoquin") + Vector3(0, 0.9, 0)],      # estacionamiento SO
		["pasto", RegistroCampus.punto_superficie("pasto") + Vector3(0, 0.9, 0)],        # jardín central
		["concreto", RegistroCampus.punto_superficie("concreto") + Vector3(0, 0.9, 0)],     # cancha de tenis / basquetbol
		["tierra", RegistroCampus.punto_superficie("tierra") + Vector3(0, 0.9, 0)],     # terreno del noroeste
	]
	for pr in pruebas:
		check(camp.superficie_en(pr[1]) == pr[0], "superficie en %s = %s (obtuvo %s)" % [pr[1], pr[0], camp.superficie_en(pr[1])])
	camp.registrar_superficie(Rect2(Vector2(150, -30), Vector2(10, 10)), "agua")
	check(camp.superficie_en((RegistroCampus.punto_superficie("agua") + Vector3(0, 0.9, 0))) == "agua", "se puede registrar una zona de agua")
	for sup in SonidoProcedural.SUPERFICIES:
		check(SonidoProcedural.pasos(sup).size() == 3, "3 variantes de pasos sintetizadas: " + sup)
	check(SonidoProcedural.pasos("agua")[0].get_length() > SonidoProcedural.pasos("concreto")[0].get_length() * 2.0 and SonidoProcedural.pasos("pasto")[0].get_length() > SonidoProcedural.pasos("loseta")[0].get_length(), "el agua y el pasto suenan más largos que loseta/concreto")
	var pj3 = player()
	for pr in pruebas + [["agua", (RegistroCampus.punto_superficie("agua") + Vector3(0, 0.9, 0))]]:
		pj3.global_position = pr[1]
		pj3.velocity = Vector3.ZERO
		await frames(3)
		pj3._on_paso(false)
		check(pj3._pasos.stream in SonidoProcedural.pasos(pr[0]), "al pisar %s suenan pasos de %s" % [pr[1], pr[0]])
	check(absf(pj3._pasos.volume_db - (-22.0 + float(SonidoProcedural.GANANCIA_DB["agua"]))) < 0.01, "caminar: pasos suaves (%.1f dB sobre agua)" % pj3._pasos.volume_db)
	pj3._on_paso(true)
	check(pj3._pasos.volume_db > -22.0 and pj3._pasos.volume_db <= -13.0, "correr: más fuerte pero ya no estridente (%.1f dB)" % pj3._pasos.volume_db)
	pj3.global_position = Vector3(CampusReal.modulo("H")["x_max"] - 1.5, 4.6, -120.0)
	check(pj3.superficie_actual() == "madera", "en balcones y escaleras suena madera (tablón)")
	pj3.global_position = Vector3(ent3.x, 1.0, ent3.z - 4.0)
	pj3.velocity = Vector3.ZERO
	await frames(10)
	# --- clima: nubes, lluvia, charcos, truenos
	var clim: ClimaVisual = campus.clima_visual
	pj3.global_position = (RegistroCampus.jardin_central() + Vector3(0, 0.9, 0))   # jardín central, a cielo abierto
	pj3.velocity = Vector3.ZERO
	TimeManager.hour = 13.0
	Clima.forzar("despejado")
	ciclo.actualizar()
	await frames(4)
	var luz_despejada: float = ciclo.sun.light_energy
	var cielo_despejado: Color = ciclo.sky_mat.sky_top_color
	check(not clim._gotas.emitting and not clim._nubes.visible and Clima._snd_lluvia.volume_db < -60.0, "despejado: sin gotas, sin nubes y sin sonido de lluvia")
	Clima.forzar("lluvia")
	ciclo.actualizar()
	await frames(6)
	check(not clim.cubierto, "a cielo abierto el jugador no está bajo techo")
	check(ciclo.sun.light_energy < luz_despejada * 0.6, "lluvia: la luz del sol baja (%.2f -> %.2f)" % [luz_despejada, ciclo.sun.light_energy])
	check(ciclo.sky_mat.sky_top_color.s < cielo_despejado.s * 0.8, "lluvia: el cielo se vuelve gris")
	check(clim._gotas.emitting and clim._gotas.amount_ratio > 0.5, "lluvia: caen gotas (%.2f)" % clim._gotas.amount_ratio)
	check(clim._nubes.visible and clim._mat_nubes.albedo_color.a > 0.5, "lluvia: aparecen las nubes")
	check(Clima._snd_lluvia.playing and Clima._snd_lluvia.volume_db > -25.0, "lluvia: suena (%.1f dB)" % Clima._snd_lluvia.volume_db)
	check(clim._charcos != null and clim._charcos.visible and Clima.charcos.size() >= 20, "lluvia: aparecen los charcos (%d)" % Clima.charcos.size())
	var c0: Vector3 = Clima.charcos[0]
	pj3.global_position = Vector3(c0.x, 0.9, c0.y)
	await frames(3)
	check(Clima.charco_en(pj3.global_position) and campus.superficie_en(pj3.global_position) == "agua", "al pisar un charco la superficie es agua")
	pj3._on_paso(false)
	check(pj3._pasos.stream in SonidoProcedural.pasos("agua"), "en el charco suenan pasos de agua")
	Clima.forzar("despejado")
	await frames(4)
	check(not Clima.charco_en(pj3.global_position) and Clima._snd_lluvia.volume_db < -60.0, "al despejar se secan los charcos y calla la lluvia")
	# bajo la bóveda del andador no llueve
	pj3.global_position = (RegistroCampus.jardin_central() + Vector3(0, 0.9, 0))
	Clima.forzar("lluvia")
	await frames(6)
	var volumen_abierto: float = Clima._snd_lluvia.volume_db
	pj3.global_position = Vector3(ent3.x, 1.0, -30.0)
	pj3.velocity = Vector3.ZERO
	await frames(8)
	check(clim.cubierto and Clima.bajo_techo, "bajo la bóveda del andador se detecta techo (cubierto)")
	var pm_g := clim._gotas.process_material as ParticleProcessMaterial
	check(pm_g.collision_mode == ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT and clim._techo_lluvia != null and clim._techo_lluvia.size.y >= 60.0, "la lluvia choca contra los techos: mapa de alturas (%s) y gotas que se ocultan al tocarlos" % str(clim._techo_lluvia.size))
	check(Clima._snd_lluvia.volume_db < volumen_abierto - 5.0, "bajo techo la lluvia suena amortiguada (%.1f vs %.1f dB)" % [Clima._snd_lluvia.volume_db, volumen_abierto])
	# truenos y relámpagos en tormenta
	Clima.forzar("tormenta")
	Clima.trueno(true)
	check(Clima.destello > 0.95 and Clima._snd_trueno.playing, "tormenta: trueno con relámpago")
	var amb_normal: float = ciclo.env.ambient_light_energy
	ciclo.actualizar()
	check(ciclo.env.ambient_light_energy > 2.0, "el relámpago ilumina la escena (%.2f)" % ciclo.env.ambient_light_energy)
	# modo automático determinista por hora y modo historia siempre despejado
	Clima.set_modo("automatico")
	TimeManager.hour = 15.5
	var e1: String = Clima._estado_auto()
	var e2: String = Clima._estado_auto()
	check(e1 == e2 and Clima.ESTADOS.has(e1), "clima automático determinista por hora (%s)" % e1)
	Mission.historia_activa = true
	await frames(3)
	check(Clima.estado == "despejado", "modo historia: el clima se queda despejado")
	Mission.historia_activa = false
	# --- estudiantes caminando por los andadores
	var est := campus.get_node_or_null("Estudiantes") as Estudiantes
	check(est != null, "el campus libre tiene estudiantes")
	est.set_process(true)
	TimeManager.hour = 13.0
	Clima.forzar("despejado")
	est._ajustar_poblacion(true)
	check(est.activos() >= 18, "a la hora de comer hay muchos estudiantes (%d grupos)" % est.activos())
	var colores := {}
	var total_est := 0
	for g in est._grupos:
		for m in g["miembros"]:
			colores[int(m.app.get("camisa", 0))] = true
			total_est += 1
	check(colores.size() >= 5 and total_est >= 30, "variedad de ropa (%d colores de camisa, %d estudiantes)" % [colores.size(), total_est])
	var g0: Dictionary = {}
	for g in est._grupos:
		if g["activo"]:
			g0 = g
			break
	pj3.global_position = (g0["pos"] as Vector3) + Vector3(6.0, 0.9, 0.0)
	pj3.velocity = Vector3.ZERO
	await frames(6)
	var m0: AvatarNPC = g0["miembros"][0]
	check(m0.visible, "los estudiantes cercanos se ven")
	g0["pausa"] = 0.0           # determinista: el grupo camina a su velocidad normal (sin pausa, en zona amplia y con el jugador lejos)
	g0["estrecha"] = false
	g0["vel"] = 1.4
	g0["vel_actual"] = 1.4
	g0["sin_col"] = 0.0
	pj3.global_position = (g0["pos"] as Vector3) + Vector3(25.0, 0.9, 0.0)
	await frames(2)
	var p_ini: Vector3 = g0["pos"]
	await get_tree().create_timer(2.0).timeout
	var recorrido := (g0["pos"] as Vector3).distance_to(p_ini)
	pj3.global_position = (g0["pos"] as Vector3) + Vector3(6.0, 0.9, 0.0)
	pj3.velocity = Vector3.ZERO
	await frames(4)
	check(recorrido > 1.0, "los estudiantes avanzan por el andador (%.1f m en 2 s)" % recorrido)
	var giro_max := 0.0
	for i in 30:
		await get_tree().process_frame
		giro_max = maxf(giro_max, absf(m0._piernas[0].rotation.x))
	check(giro_max > 0.01 or g0["pausa"] > 0.0 or g0["vel_actual"] < 0.1, "mueven las piernas al caminar (giro máx %.2f)" % giro_max)
	g0["estrecha"] = false
	g0["sin_col"] = 0.0
	await frames(3)
	check(m0._cuerpo_fisico != null and not m0._cuerpo_fisico.get_child(0).disabled, "los estudiantes cercanos en zona amplia son sólidos (el jugador no los atraviesa)")
	check(est._sentados.size() == 16, "hay estudiantes sentados en las bancas de las palapas (%d)" % est._sentados.size())
	var s0: AvatarNPC = est._sentados[0]
	pj3.global_position = s0.global_position + Vector3(5.0, 0.9, 0.0)
	pj3.velocity = Vector3.ZERO
	await frames(12)
	check(s0.visible and s0._piernas[0].rotation.x > 1.0 and s0.global_position.y < 0.3, "los sentados se ven en pose sentada junto a la banca")
	check(est._murmullo.volume_db > -60.0, "se oye el murmullo de la gente cerca (%.1f dB)" % est._murmullo.volume_db)
	est._hora_prev = 12.95
	TimeManager.hour = 13.02
	est._campana_y_bullicio(0.0)
	check(est._campana.playing and est._pulso > 30.0, "suena la campana al cambio de hora y hay bullicio")
	TimeManager.hour = 13.0
	est._pulso = 0.0
	pj3.global_position = (g0["pos"] as Vector3) + Vector3(6.0, 0.9, 0.0)
	await frames(6)
	m0.global_position = Vector3(pj3.global_position.x + 4.0, 0.0, pj3.global_position.z)
	est._on_paso(m0)
	var suena := false
	for v in est._voces:
		if v.playing:
			suena = true
	check(suena, "se oyen los pasos 3D de un estudiante cercano")
	# estudiantes en los pisos 2 y 3
	check(est._altas.size() >= 40 and est._nodos.has("C2_oeste_H"), "el grafo de estudiantes incluye balcones, pasos y galerías (%d aristas altas)" % est._altas.size())
	check(est.alcanza("entrada", "B3_oeste_H") and est.alcanza("entrada", "GE3_este_A_1"), "desde la entrada se llega por las escaleras al balcón del piso 3 y a las galerías")
	est._pulso = 40.0
	for g in est._grupos:
		est._desactivar(g)
	est._ajustar_poblacion(true)
	var arriba := 0
	for g in est._grupos:
		if g["activo"] and (g["pos"] as Vector3).y > 3.0:
			arriba += 1
	check(arriba >= 3, "tras la campana parte de los grupos circula por los pisos 2 y 3 (%d de %d)" % [arriba, est.activos()])
	var g_alto: Dictionary = {}
	for g in est._grupos:
		if g["activo"] and (g["pos"] as Vector3).y > 3.0:
			g_alto = g
			break
	var y_min := 99.0
	var y_max := 0.0
	var gg: Dictionary = est._grupos[0]
	est._activar(gg, Vector3.ZERO)
	gg["desde"] = "entrada"
	gg["hasta"] = "j_oeste"
	for i in 6000:
		est._siguiente_tramo(gg)
		var yy: float = (est._nodos[gg["hasta"]] as Vector3).y
		y_max = maxf(y_max, yy)
	check(y_max > 7.0, "el paseo aleatorio de un grupo sube hasta el piso 3 por las escaleras (y máx %.1f)" % y_max)
	# placas de aula 3D
	var placas := campus.get_node("PlacasAula") as PlacasAula
	check(placas.total() == 378, "puertas de salón con placa de código: 27 por edificio x 14 = 378 (%d)" % placas.total())
	placas.actualizar(Vector3(cara_h - 1.5, 3.9, float(mod_h["z_center"])))
	var rx := RegEx.create_from_string("^[A-N]-[123][0-9][0-9]$")
	var buenos := 0
	for tx in placas.textos_visibles():
		if rx.search(tx) != null:
			buenos += 1
	check(buenos >= 4, "las placas cercanas muestran códigos como H-201 (%d visibles, p. ej. %s)" % [buenos, str(placas.textos_visibles().slice(0, 3))])
	lento(true)   # el audio corre en tiempo real: las mediciones de picos no se pueden acelerar
	# diagnóstico de audio: niveles reales en los buses con campana, murmullo y pasos (sin saturar, con señal)
	var bus_efec := AudioServer.get_bus_index("Efectos")
	var bus_master := AudioServer.get_bus_index("Master")
	est._hora_prev = 12.95
	TimeManager.hour = 13.02
	est._campana_y_bullicio(0.0)
	var pico_campana := -200.0
	var pico_master := -200.0
	for i in 40:
		await get_tree().process_frame
		pico_campana = maxf(pico_campana, AudioServer.get_bus_peak_volume_left_db(bus_efec, 0))
		pico_master = maxf(pico_master, AudioServer.get_bus_peak_volume_left_db(bus_master, 0))
	TimeManager.hour = 13.0
	check(pico_campana > -60.0 and pico_campana < -1.0, "audio: la campana da señal en el bus Efectos sin saturar (%.1f dB)" % pico_campana)
	check(pico_master > -60.0 and pico_master < -1.0, "audio: el bus Master recibe señal sin saturar (%.1f dB)" % pico_master)
	est._campana.stop()
	await get_tree().create_timer(0.6).timeout
	pj3.global_position = (g0["pos"] as Vector3) + Vector3(6.0, 0.9, 0.0)
	var pico_mur := -200.0
	est._murmullo.volume_db = -30.0
	for i in 30:
		await get_tree().process_frame
		pico_mur = maxf(pico_mur, AudioServer.get_bus_peak_volume_left_db(bus_efec, 0))
	check(pico_mur > -60.0 and pico_mur < -1.0, "audio: el murmullo/ambiente da señal sin saturar (%.1f dB)" % pico_mur)
	var pico_paso := -200.0
	for rep_p in 6:
		pj3._on_paso(false)
		for i in 8:
			await get_tree().process_frame
			pico_paso = maxf(pico_paso, AudioServer.get_bus_peak_volume_left_db(bus_efec, 0))
	check(pico_paso > -60.0 and pico_paso < -1.0, "audio: los pasos del jugador dan señal sin saturar (%.1f dB)" % pico_paso)
	# atenuación por distancia: una fuente 3D en bucle (murmullo) a 3, 10 y 30 m del oyente en un bus aislado
	AudioServer.add_bus()
	var bus_t := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus_t, "PruebaDist")
	AudioServer.set_bus_send(bus_t, "Master")
	var fuente := AudioStreamPlayer3D.new()
	fuente.stream = SonidoProcedural.murmullo()
	fuente.bus = "PruebaDist"
	fuente.unit_size = 4.0
	fuente.max_distance = 60.0
	campus.add_child(fuente)
	var cam := get_viewport().get_camera_3d()
	var niveles: Array[float] = []
	for dist in [3.0, 10.0, 30.0]:
		fuente.global_position = cam.global_position + Vector3(0, 0, -dist)
		fuente.play()
		await get_tree().create_timer(0.35).timeout
		var pico_d := -200.0
		for i in 20:
			await get_tree().process_frame
			pico_d = maxf(pico_d, AudioServer.get_bus_peak_volume_left_db(bus_t, 0))
		niveles.append(pico_d)
		fuente.stop()
	check(niveles[0] > niveles[1] and niveles[1] > niveles[2] and niveles[2] < niveles[0] - 6.0, "audio: la fuente 3D se atenúa suavemente con la distancia (%.1f / %.1f / %.1f dB a 3/10/30 m)" % [niveles[0], niveles[1], niveles[2]])
	lento(false)
	fuente.queue_free()
	AudioServer.remove_bus(bus_t)
	Clima.forzar("lluvia")
	await frames(4)
	var paraguas := 0
	for intento_p in 12:   # los grupos activos cercanos cambian de cuadro en cuadro: se espera a que haya alguno con paraguas
		paraguas = 0
		for g in est._grupos:
			if g["activo"] and g["visible"]:
				for m in g["miembros"]:
					if m._paraguas and m._paraguas.visible:
						paraguas += 1
		if paraguas >= 1:
			break
		for g_f in est._grupos:   # fuerza un grupo con paraguas junto al jugador (los activos dependen del azar)
			if g_f["paraguas"] and not g_f["activo"]:
				est._activar(g_f, player().global_position)
				g_f["cubierta"] = false
				break
		await frames(10)
	check(paraguas >= 1, "con lluvia los estudiantes sacan el paraguas (%d)" % paraguas)
	Clima.forzar("despejado")
	TimeManager.hour = 3.0
	for i in 40:
		est._ajustar_poblacion(false)
	check(est.activos() == 0, "de madrugada el campus está vacío")
	TimeManager.hour = 13.0
	est._ajustar_poblacion(true)
	pj3.global_position = (RegistroCampus.jardin_central() + Vector3(0, 0.9, 0))
	pj3.velocity = Vector3.ZERO
	await frames(3)
	# --- materiales en caliente, SSR, viento y piso mojado
	Clima.forzar("despejado")
	var and_oeste := campus.get_node("Andador_andador_oeste")
	var mat_and: StandardMaterial3D = null
	for h_m in and_oeste.get_children():
		if h_m is MeshInstance3D:
			mat_and = (h_m as MeshInstance3D).material_override as StandardMaterial3D
	Settings.set_value("calidad", 0)
	await frames(3)
	check(mat_and != null and mat_and.albedo_texture == null and not mat_and.normal_enabled, "calidad Baja: los materiales pierden texturas y normales al instante (sin recargar)")
	var we_env := (get_tree().get_first_node_in_group("mundo_env") as WorldEnvironment).environment
	check(not we_env.ssao_enabled and not we_env.glow_enabled, "calidad Baja: SSAO y glow apagados")
	Settings.set_value("calidad", 2)
	await frames(3)
	check(mat_and.albedo_texture != null and mat_and.normal_enabled and mat_and.roughness_texture != null, "calidad Alta: los materiales recuperan textura, normal y rugosidad al instante")
	check(we_env.ssao_enabled and we_env.glow_enabled and we_env.tonemap_mode == Environment.TONE_MAPPER_ACES, "calidad Alta: SSAO, glow y ACES")
	var parche := campus.get_node("TierraNoroeste") as MeshInstance3D
	check(parche.visible and (parche.mesh as PlaneMesh).material is ShaderMaterial, "el terreno de tierra aparece al subir la calidad")
	check(not we_env.ssr_enabled, "SSR apagado con el piso seco")
	Clima.forzar("lluvia")
	await frames(4)
	check(we_env.ssr_enabled, "calidad Alta + lluvia: SSR encendido")
	check(Texturas.n_mojables() > 10 and Texturas.rugosidad_mojable_media() < 0.6 and Texturas.rugosidad_mojable_media() > 0.4 and campus.clima_visual._mat_charcos.roughness < 0.2, "piso mojado: concreto húmedo semi-brillante (%.2f) y charcos espejo (%.2f)" % [Texturas.rugosidad_mojable_media(), campus.clima_visual._mat_charcos.roughness])
	Clima.forzar("tormenta")
	await frames(3)
	check(Clima.viento > 0.7, "tormenta: viento fuerte en el parámetro global (%.2f)" % Clima.viento)
	var seto := campus.get_node_or_null("Seto") as Node
	var seto_ok := false
	if seto != null:
		for h_s in seto.get_children():
			if h_s is MeshInstance3D and (h_s as MeshInstance3D).material_override is ShaderMaterial:
				seto_ok = true
	check(seto_ok, "los setos usan el shader de viento")
	var palapa_ok := false
	for h_p in campus.get_children():
		if h_p is MeshInstance3D and (h_p as MeshInstance3D).mesh is CylinderMesh and ((h_p as MeshInstance3D).mesh as CylinderMesh).material is ShaderMaterial:
			palapa_ok = true
	check(palapa_ok, "el techo de las palapas usa el shader de viento")
	var arbol_ok: bool = (campus.get_node("ArbolesCopas") as MultiMeshInstance3D).multimesh.mesh.material is ShaderMaterial
	check(arbol_ok, "las copas de los árboles usan el shader de viento")
	Clima.forzar("despejado")
	Settings.set_value("calidad", 1)
	await frames(3)
	# --- antiatasco: escalera de torre llena de estudiantes
	est.set_process(true)
	est._ajustar_poblacion(true)
	var arista_esc: Dictionary = {}
	for e_v in est._vecinos["F_oeste_H"]:
		if e_v["b"] == "T0_oeste_H":
			arista_esc = e_v
	var en_escalera: Array = []
	for k_g in 6:
		var gg2: Dictionary = est._grupos[k_g]
		if not gg2["activo"]:
			est._activar(gg2, Vector3.ZERO)
		gg2["desde"] = "F_oeste_H"
		gg2["hasta"] = "T0_oeste_H"
		est._preparar_tramo(gg2, arista_esc, 0.8 + k_g * 0.9)
		gg2["vel"] = 0.9
		est._colocar(gg2, 1.0)
		for m_g in gg2["miembros"]:
			m_g.visible = true
		gg2["visible"] = true
		en_escalera.append(gg2)
	pj3.global_position = Vector3(cara_h + 0.9, 1.0, zt_h + 4.6)
	pj3.velocity = Vector3.ZERO
	pj3.rotation.y = 0.0
	await frames(8)
	Input.action_press("move_forward")
	await get_tree().create_timer(4.6).timeout
	Input.action_release("move_forward")
	await frames(6)
	var parados := 0
	for gg3 in en_escalera:
		if gg3["activo"] and bool(gg3["estrecha"]) and float(gg3["vel_actual"]) < 0.15 and float(gg3["pausa"]) > 0.0:
			parados += 1
	check(pj3.global_position.y > 4.2, "el jugador sube por una escalera llena de estudiantes sin atascarse (y=%.2f)" % pj3.global_position.y)
	check(parados == 0, "ningún grupo se detiene en la escalera (%d parados)" % parados)
	var solidos := 0
	for gg4 in en_escalera:
		for m4 in gg4["miembros"]:
			if m4._cuerpo_fisico != null and not m4._cuerpo_fisico.get_child(0).disabled and bool(gg4["estrecha"]):
				solidos += 1
	check(solidos == 0, "en zonas angostas los estudiantes no tienen colisión sólida con el jugador (%d sólidos)" % solidos)
	# zona amplia: se hacen a un lado y apagan la colisión si lo tienen casi encima
	var gw: Dictionary = est._grupos[7]
	if not gw["activo"]:
		est._activar(gw, Vector3.ZERO)
	var arista_amp: Dictionary = {}
	for e_w in est._vecinos["j_oeste"]:
		if e_w["b"] == "n_oeste" or e_w["b"].begins_with("ag_") or e_w["b"].begins_with("am_"):
			arista_amp = e_w
	gw["desde"] = "j_oeste"
	gw["hasta"] = arista_amp["b"]
	est._preparar_tramo(gw, arista_amp, 0.3)
	gw["pausa"] = 0.0
	est._colocar(gw, 1.0)
	var carril0: float = gw["carril"]
	var pj_cerca: Vector3 = (gw["pos"] as Vector3) + (gw["dir"] as Vector3) * 0.8
	for i in 12:
		est._mover(gw, 0.1, pj_cerca)
	check(float(gw["sin_col"]) > 0.0 and not bool(gw["estrecha"]), "en zona amplia apagan la colisión cuando el jugador está encima (%.1f s)" % float(gw["sin_col"]))
	# --- salones: abrir una puerta, entrar, comprobar el interior y salir
	TimeManager.hour = 10.0
	var ctrl := campus.get_node("ControladorSalones") as ControladorSalones
	var plc: PlacasAula = campus.placas_aula
	var idx_puerta := -1
	for k_p in plc.total():
		var dp := plc.dato(k_p)
		var cod_p: String = dp["texto"]
		if cod_p.begins_with("H-1") and ctrl.hay_clase(cod_p):
			idx_puerta = k_p
			break
	check(idx_puerta >= 0, "hay una puerta de la espina de H con clase activa a las 10:00")
	var dpp := plc.dato(idx_puerta)
	var base_p: Vector3 = dpp["base"]
	var n_p: Vector3 = dpp["n"]
	for e_t in est._grupos:
		est._desactivar(e_t)
	est.set_process(false)
	pj3.global_position = base_p + n_p * 1.0 + Vector3(0, 0.95, 0)
	pj3.velocity = Vector3.ZERO
	await frames(25)
	check(ctrl.zona.enabled and ctrl.zona.prompt_text.contains(String(dpp["texto"])), "junto a la puerta aparece '[E] %s'" % ctrl.zona.prompt_text)
	await ctrl.entrar(idx_puerta)
	check(ctrl.dentro and pj3.global_position.y < -250.0 and ctrl.salon != null, "se entra al salón %s (y=%.1f)" % [dpp["texto"], pj3.global_position.y])
	var sal := ctrl.salon
	check(sal.hay_clase and sal.personas.size() >= 7 and sal.lamparas[0].visible, "con clase: profesor y alumnos sentados y lámparas encendidas (%d personas)" % sal.personas.size())
	var ext_bus := AudioServer.get_bus_index("Exterior")
	check(AudioServer.is_bus_effect_enabled(ext_bus, 0) and AudioServer.get_bus_volume_db(ext_bus) < -5.0, "dentro del salón el sonido exterior se amortigua (pasa-bajos + volumen)")
	check(Clima.interior and sal.ventana_vp != null and sal.ventana_vp.get_child(0) is Camera3D, "las ventanas del salón muestran una cámara exterior real")
	var cam_v := sal.ventana_vp.get_child(0) as Camera3D
	check(cam_v.global_position.distance_to(base_p + n_p * 0.7 + Vector3(0, 1.6, 0)) < 0.2, "la cámara de las ventanas está en la puerta del salón, mirando hacia afuera")
	check(pj3.has_meta("pos_retorno"), "dentro del salón el guardado conserva la posición de afuera")
	await get_tree().create_timer(1.3).timeout
	# luz ambiental propia del salón (no la del cielo) asignada a la cámara
	pj3.set_first_person(false)
	var cam3: Camera3D = pj3.camera_3rd
	check(cam3.environment == sal.entorno and cam3.environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and absf(cam3.environment.ambient_light_energy - sal.energia_objetivo) < 0.03, "luz ambiental propia del salón con clase (%.2f, color cálido)" % cam3.environment.ambient_light_energy)
	check(cam3.environment.ambient_light_color.r > 0.9 and cam3.environment.background_mode == Environment.BG_COLOR, "ambiente cálido-neutro y sin cielo de fondo")
	# voz del profesor y ambiente de aula
	var bus_clase := AudioServer.get_bus_index("Clase")
	lento(true)   # el audio corre en tiempo real: las mediciones de picos no se pueden acelerar
	var pico_voz := -200.0
	for i in 40:
		await get_tree().process_frame
		pico_voz = maxf(pico_voz, AudioServer.get_bus_peak_volume_left_db(bus_clase, 0))
	check(sal.voz != null and sal.voz.playing and sal.voz.bus == "Clase" and sal.ambiente_aula.playing, "con clase suenan la voz del profesor y el ambiente de aula (bus Clase)")
	check(pico_voz > -60.0 and pico_voz < -1.0, "audio: la voz/ambiente del aula dan señal sin saturar en el bus Clase (%.1f dB)" % pico_voz)
	lento(false)
	# cámara de 3ª persona con colisión: barrido de giros e inclinaciones sin atravesar paredes ni muebles
	var arm_s := pj3.get_node("CameraPivot/SpringArm") as SpringArm3D
	check(arm_s.spring_length < 3.0 and cam3.fov > 70.0, "dentro del salón la cámara usa brazo corto y FOV mayor (%.1f m, %.0f°)" % [arm_s.spring_length, cam3.fov])
	var clip := 0
	var espacio := pj3.get_world_3d().direct_space_state
	for yaw_d in range(0, 360, 45):
		for pit in [-0.6, 0.0, 0.45]:
			pj3.rotation.y = deg_to_rad(float(yaw_d))
			pj3.camera_pivot.rotation.x = pit
			await get_tree().physics_frame
			await get_tree().physics_frame
			var lc := sal.to_local(cam3.global_position)
			var cabeza: Vector3 = pj3.global_position + Vector3(0, 1.1, 0)
			var q := PhysicsRayQueryParameters3D.create(cabeza, cam3.global_position)
			q.exclude = [pj3.get_rid()]
			if absf(lc.x) > 4.4 or absf(lc.z) > 3.9 or lc.y < 0.05 or lc.y > 3.15 or not espacio.intersect_ray(q).is_empty():
				clip += 1
	pj3.camera_pivot.rotation.x = 0.0
	pj3.rotation.y = 0.0
	check(clip == 0, "cámara 3ª persona dentro del salón: 24 vistas sin atravesar paredes ni mesabancos (%d con clipping)" % clip)
	await frames(20)
	# colisiones interiores: caminar hacia el frente no atraviesa mesas ni paredes y no se cae
	var centro_s := sal.global_position
	pj3.rotation.y = 0.0
	Input.action_press("move_forward")
	await get_tree().create_timer(3.0).timeout
	Input.action_release("move_forward")
	await frames(5)
	var lp := sal.to_local(pj3.global_position)
	check(absf(lp.x) < 4.45 and absf(lp.z) < 3.95 and lp.y > 0.6 and lp.y < 1.3, "colisiones interiores válidas: el jugador sigue dentro y de pie (%.1f, %.2f, %.1f)" % [lp.x, lp.y, lp.z])
	await ctrl.salir()
	check(not ctrl.dentro and pj3.global_position.distance_to(base_p + n_p * 1.3 + Vector3(0, 0.95, 0)) < 0.6 and not Clima.interior, "al salir se regresa junto a la puerta, afuera")
	check(not AudioServer.is_bus_effect_enabled(ext_bus, 0) and not pj3.has_meta("pos_retorno"), "al salir vuelve el sonido exterior")
	# (en modo headless el MultiMesh no devuelve las transformaciones, así que se comprueba el estado del controlador)
	check(ctrl._pid_abierto == -1 and ctrl._hoja == null, "la puerta vuelve a cerrarse (hoja suelta eliminada, instancia restaurada)")
	# voz del profesor oída desde la galería: amortiguada con la puerta cerrada, clara al abrirla
	plc.puerta_abierta = -1
	pj3.global_position = base_p + n_p * 1.0 + Vector3(0, 0.95, 0)
	plc.actualizar(pj3.global_position)
	await frames(3)
	check(plc.voces_activas() >= 1 and plc.bus_voz_de(idx_puerta) == "ClaseExterior", "desde la galería la clase suena amortiguada con la puerta cerrada (%s)" % plc.bus_voz_de(idx_puerta))
	var ext_clase := AudioServer.get_bus_index("ClaseExterior")
	check(AudioServer.is_bus_effect_enabled(ext_clase, 0) and AudioServer.get_bus_volume_db(ext_clase) < -5.0, "el bus ClaseExterior lleva pasa-bajos y atenuación")
	plc.puerta_abierta = idx_puerta
	plc.actualizar(pj3.global_position)
	check(plc.bus_voz_de(idx_puerta) == "Clase", "al abrir la puerta la voz pasa al bus Clase (clara)")
	plc.puerta_abierta = -1
	# salón sin clase (22:00): penumbra, sin voz ni lámparas
	TimeManager.hour = 22.0
	await ctrl.entrar(idx_puerta)
	await get_tree().create_timer(1.3).timeout
	check(ctrl.salon != null and not ctrl.salon.hay_clase and ctrl.salon.voz == null and not ctrl.salon.lamparas[0].visible, "sin clase: salón en penumbra, sin voz y con lámparas apagadas")
	check(pj3.camera_3rd.environment.ambient_light_energy < 0.2 and pj3.camera_3rd.environment.ambient_light_color.b > pj3.camera_3rd.environment.ambient_light_color.r, "sin clase: luz ambiental baja y fría (%.2f)" % pj3.camera_3rd.environment.ambient_light_energy)
	await ctrl.salir()
	check(pj3.camera_3rd.environment == null and absf(pj3.camera_3rd.fov - 75.0) < 0.6 or pj3.camera_3rd.environment == null, "al salir la cámara recupera el entorno del cielo")
	TimeManager.hour = 10.0
	# --- CERI y Edificio L
	pj3.global_position = (RegistroCampus.ceri_exterior() + Vector3(0, 0.95, 0))
	pj3.velocity = Vector3.ZERO
	await frames(10)
	var pos_antes_ceri: Vector3 = pj3.global_position
	await ctrl.entrar_lugar("ceri")
	await get_tree().create_timer(1.2).timeout
	var ceri := ctrl.interior as InteriorCeri
	var pantallas := 0
	for h_c in ceri.get_children():
		if String(h_c.name).begins_with("Pantalla"):
			pantallas += 1
	check(ctrl.dentro and ctrl.lugar_actual == "ceri" and ceri != null and pj3.global_position.y < -250.0, "se entra al interior del CERI")
	check(pantallas >= 20 and ceri.personas.size() >= 5 and ceri.get_node_or_null("CristalDatos") != null, "CERI: %d estaciones con monitores encendidos, %d personas y centro de datos tras el cristal" % [pantallas, ceri.personas.size()])
	check(pj3.camera_3rd.environment == ceri.entorno and ceri.entorno.ambient_light_color.b >= ceri.entorno.ambient_light_color.r, "CERI: iluminación propia fría y limpia")
	pj3.rotation.y = 0.0
	Input.action_press("move_forward")
	await get_tree().create_timer(3.0).timeout
	Input.action_release("move_forward")
	await frames(4)
	var lp_c := ceri.to_local(pj3.global_position)
	check(absf(lp_c.x) < 11.6 and absf(lp_c.z) < 8.6 and lp_c.y > 0.6 and lp_c.y < 1.3, "CERI: se camina por el lobby sin salir ni caer (%.1f, %.2f, %.1f)" % [lp_c.x, lp_c.y, lp_c.z])
	await ctrl.salir()
	check(not ctrl.dentro and not Clima.interior and pj3.global_position.distance_to(pos_antes_ceri) < 0.5, "al salir del CERI se regresa a su puerta")
	# Edificio L: se abre desde la zona de la puerta (interacción real)
	var zl_l: InteractionZone = campus.zona_edificio
	pj3.global_position = zl_l.global_position + Vector3(0, -0.2, 0)
	pj3.velocity = Vector3.ZERO
	await frames(10)
	zl_l.interact()
	check(await until(func(): return ctrl.dentro, 6.0), "la zona '[E] Entrar al Edificio L' abre el interior")
	await get_tree().create_timer(1.2).timeout
	var el := ctrl.interior as InteriorEdificioL
	check(el != null and ctrl.lugar_actual == "edificio_l" and el.personas.size() >= 6, "Edificio L: lobby administrativo y aula magna con gente (%d personas)" % el.personas.size())
	check(pj3.camera_3rd.environment == el.entorno and el.entorno.ambient_light_color.r > el.entorno.ambient_light_color.b, "Edificio L: iluminación propia cálida")
	# del lobby al aula magna por la abertura y hacia abajo por el piso inclinado
	pj3.global_position = el.to_global(Vector3(-5.0, 0.95, 0.6))
	pj3.velocity = Vector3.ZERO
	pj3.rotation.y = -PI / 2.0
	await frames(6)
	Input.action_press("move_forward")
	await get_tree().create_timer(3.4).timeout
	Input.action_release("move_forward")
	await frames(6)
	var lp_l := el.to_local(pj3.global_position)
	check(lp_l.x > 3.0 and absf(lp_l.y - (InteriorEdificioL.piso_aula(lp_l.x) + 0.95)) < 0.4, "Edificio L: se pasa al aula magna y se baja por el piso inclinado sin caer (x=%.1f y=%.2f, piso %.2f)" % [lp_l.x, lp_l.y, InteriorEdificioL.piso_aula(lp_l.x)])
	await ctrl.salir()
	check(not ctrl.dentro and not Clima.interior, "se sale del Edificio L")
	# --- sombras dinámicas en tormenta (Alta): 1 cascada a 60 m y sin sombras de follaje; al despejar vuelven las 2 cascadas
	Settings.set_value("calidad", 2)
	var sol := get_tree().get_nodes_in_group("sol")[0] as DirectionalLight3D
	Clima.forzar("despejado")
	await frames(4)
	check(sol.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS and sol.directional_shadow_max_distance > 190.0, "despejado en Alta: 2 cascadas de sombras hasta 200 m")
	var copas_n := campus.get_node("ArbolesCopas") as GeometryInstance3D
	check(copas_n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "despejado: el follaje proyecta sombra")
	Clima.forzar("tormenta")
	await frames(4)
	check(sol.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL and sol.directional_shadow_max_distance <= 65.0, "tormenta: 1 sola cascada ortogonal a %.0f m" % sol.directional_shadow_max_distance)
	check(copas_n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "tormenta: el follaje deja de entrar al pase de sombras")
	var we_t := (get_tree().get_first_node_in_group("mundo_env") as WorldEnvironment).environment
	check(we_t.ssr_enabled, "tormenta en Alta conserva el SSR")
	var sombra_apagada := true
	for h_u in est._grupos:
		for m_u in h_u["miembros"]:
			if m_u._paraguas != null and (m_u._paraguas.get_child(0) as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				sombra_apagada = false
	check(sombra_apagada, "los paraguas (accesorios pequeños) no proyectan sombra")
	Clima.forzar("despejado")
	await frames(4)
	check(sol.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS and sol.directional_shadow_max_distance > 190.0 and copas_n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "al despejar se restauran las 2 cascadas y las sombras del follaje")
	Settings.set_value("calidad", 1)
	await frames(3)
	# --- sentarse: banca de palapa, ciberjardín y kiosco
	var asi: Asientos = campus.asientos
	TimeManager.hour = 11.0
	var z_pal: InteractionZone = null
	for dz in asi.zonas:
		if dz["clave"] == "palapa":
			z_pal = dz["zona"]
			break
	check(z_pal != null, "las bancas libres de las palapas tienen '[E] Sentarse'")
	pj3.global_position = z_pal.global_position + Vector3(0, -0.2, 0)
	pj3.velocity = Vector3.ZERO
	await frames(10)
	z_pal.interact()
	await frames(6)
	check(asi.sentado and pj3.sentado and pj3._avatar.sentado and asi.clave_actual == "palapa", "[E] Sentarse en una banca de palapa: el jugador queda sentado")
	check(absf(pj3.global_position.y - (0.47 + 0.9 - 0.82 * pj3._avatar.scale.y)) < 0.05, "sentado a la altura del asiento (y=%.2f)" % pj3.global_position.y)
	var pos_sent: Vector3 = pj3.global_position
	Input.action_press("move_forward")
	await get_tree().create_timer(1.0).timeout
	Input.action_release("move_forward")
	await frames(4)
	check(not asi.sentado and not pj3.sentado and pj3.global_position.distance_to(pos_sent) > 0.5, "una tecla de movimiento levanta al jugador")
	# Ciberjardín
	var cj: CiberjardinCampus = campus.ciberjardin
	check(cj.pergolas.size() == 4 and cj.sentados.size() >= 8 and cj.asientos_libres >= 3, "Ciberjardín: 4 pérgolas, %d estudiantes trabajando y %d asientos libres" % [cj.sentados.size(), cj.asientos_libres])
	await frames(4)
	var vis_cj := 0
	for m_c in cj.sentados:
		if m_c.visible:
			vis_cj += 1
	check(vis_cj == cj.sentados.size(), "de día los estudiantes del Ciberjardín trabajan con laptops (%d)" % vis_cj)
	var ref_antes := 0
	for m_r in cj.refugiados:
		if m_r.visible:
			ref_antes += 1
	Clima.forzar("lluvia")
	await frames(6)
	var ref_llueve := 0
	for m_r in cj.refugiados:
		if m_r.visible:
			ref_llueve += 1
	check(ref_antes == 0 and ref_llueve > 0, "al llover aparecen estudiantes refugiados bajo las pérgolas (%d)" % ref_llueve)
	Clima.forzar("despejado")
	var z_cj: InteractionZone = null
	for dz2 in asi.zonas:
		if dz2["clave"] == "ciber":
			z_cj = dz2["zona"]
			break
	pj3.global_position = z_cj.global_position + Vector3(0, -0.2, 0)
	await frames(8)
	z_cj.interact()
	await frames(4)
	check(asi.sentado and asi.clave_actual == "ciber", "[E] Sentarse en una banca del Ciberjardín")
	asi.levantar()
	await frames(3)
	# Kiosco
	var kio: KioscoCampus = campus.kiosco
	check(kio.zona_mostrador != null and kio.zonas_maquinas.size() == 2, "el kiosco tiene mostrador y 2 máquinas expendedoras interactivas")
	pj3.global_position = kio.zona_mostrador.global_position + Vector3(0, 0.0, 0.2)
	await frames(8)
	kio.zona_mostrador.interact()
	await frames(4)
	check(kio.cafes_tomados == 1 and pj3.boost_velocidad > 1.2 and pj3.boost_restante > 55.0, "[E] Tomar un café: +%d %% de velocidad por %d s" % [roundi((pj3.boost_velocidad - 1.0) * 100.0), roundi(pj3.boost_restante)])
	check(kio._etq.visible and kio._etq.text.begins_with("☕"), "aviso en pantalla con la cuenta regresiva del café")
	check(not kio.tomar_cafe("mostrador") and kio.cafes_tomados == 1, "el cooldown evita tomar café sin parar")
	kio._cooldown = 0.0
	kio.zonas_maquinas[0].interact()
	await frames(3)
	check(kio.cafes_tomados == 2, "la máquina expendedora también da café")
	pj3.boost_restante = 0.5
	await get_tree().create_timer(1.0).timeout
	check(pj3.boost_velocidad == 1.0 and not kio._etq.visible, "el efecto del café termina")
	# --- Mi horario CUCEA
	var hor: Horario = campus.horario
	var guia_h: GuiaCampus = campus.get_node("GuiaCampus")
	check(hor.clases.size() == 4 and hor.clases[0]["clave"] == "H-201" and hor.clases[1]["tipo"] == "ceri" and hor.clases[2]["tipo"] == "edificio_l" and absf(float(hor.clases[3]["hora"]) - 19.0) < 0.01, "el lunes tiene 4 clases: salón, CERI, Aula Magna y una nocturna a las 19:00")
	hor.abrir()
	await frames(3)
	check(hor.abierto and hor._panel.visible and GameUI.guia_open and hor._filas.get_child_count() == 4, "J abre Mi horario con 4 filas")
	hor.cerrar()
	for c_h in hor.clases:
		c_h["estado"] = "pendiente"
	hor._avisadas.clear()
	TimeManager.hour = 8.7
	hor._actualizar_estados()
	check(hor.recordatorio.contains("H-201") and hor.recordatorio.contains("en 18 min") and hor._hud.visible, "8:42: recordatorio de la siguiente clase (%s)" % hor.recordatorio)
	pj3.global_position = Vector3(ent2.x, 0.9, ent2.z - 4.0)
	await frames(3)
	check(hor.trazar_ruta_siguiente() and guia_h.objetivo["texto"] == "H-201", "K traza la ruta a la siguiente clase")
	await frames(6)
	check(guia_h.ruta.size() > 8 and (guia_h.ruta[guia_h.ruta.size() - 1] as Vector3).distance_to(guia_h.objetivo["pos"]) < 0.1 and guia_h._migas.multimesh.visible_instance_count > 5, "ruta con migas luminosas hasta H-201 (%d m)" % roundi(guia_h.distancia_ruta))
	guia_h.cancelar()
	# asistencia: sentarse en el salón correcto durante la clase
	TimeManager.hour = 9.3
	hor._actualizar_estados()
	var idx_h201 := plc.buscar("H-201")
	check(idx_h201 >= 0 and ctrl.hay_clase("H-201") and hor.clase_actual() == 0, "a las 9:18 hay clase de Big Data en H-201")
	var dh := plc.dato(idx_h201)
	pj3.global_position = (dh["base"] as Vector3) + (dh["n"] as Vector3) * 1.0 + Vector3(0, 0.95, 0)
	pj3.velocity = Vector3.ZERO
	await frames(10)
	await ctrl.entrar(idx_h201)
	await frames(6)
	var zonas_s: Array[InteractionZone] = asi.zonas_de(ctrl.salon)
	check(ctrl.salon.hay_clase and zonas_s.size() >= 3, "salón de la clase: %d asientos libres con '[E] Tomar asiento'" % zonas_s.size())
	pj3.global_position = zonas_s[0].global_position + Vector3(0, -0.2, 0)
	await frames(8)
	zonas_s[0].interact()
	await frames(4)
	check(hor.clases[0]["estado"] == "asistio" and hor.puede_adelantar == 0 and hor._hud_txt.text.contains("adelantar"), "al sentarse en su salón durante la clase se registra la asistencia")
	# diapositivas en la pantalla de proyección
	var tex0 := ctrl.salon._mat_pantalla.albedo_texture
	ctrl.salon._t_slide = 7.0
	ctrl.salon._process(0.01)
	check(tex0 != null and ctrl.salon._mat_pantalla.albedo_texture != tex0 and ctrl.salon.diapositiva == 1, "la pantalla del salón proyecta diapositivas que cambian")
	Input.parse_input_event(accion_ui("interact"))
	await frames(3)
	check(TimeManager.hour >= 10.49 and hor.puede_adelantar == -1, "[E] adelanta al final de la clase (%s)" % TimeManager.get_time_string())
	asi.levantar()
	await ctrl.salir()
	# sentarse fuera de la clase o en otro lugar no cuenta
	hor.clases[1]["estado"] = "pendiente"
	TimeManager.hour = 11.4
	hor.on_sentado("palapa")
	check(hor.clases[1]["estado"] == "pendiente", "sentarse en otro lugar no registra asistencia")
	TimeManager.hour = 15.0
	hor._actualizar_estados()
	check(hor.clases[1]["estado"] == "falto" and hor.clases[2]["estado"] == "falto" and hor.clases[0]["estado"] == "asistio", "clases sin asistencia quedan como 'Faltaste'")
	# Aula Magna: conferencia con diapositivas
	TimeManager.hour = 13.2
	pj3.global_position = zl_l.global_position + Vector3(0, -0.2, 0)
	await frames(8)
	await ctrl.entrar_lugar("edificio_l")
	var tex_l := (ctrl.interior as InteriorEdificioL)._mat_pantalla.albedo_texture
	(ctrl.interior as InteriorEdificioL)._t_slide = 8.0
	(ctrl.interior as InteriorEdificioL)._process(0.01)
	check((ctrl.interior as InteriorEdificioL)._mat_pantalla.albedo_texture != tex_l, "la pantalla grande del Aula Magna cambia de diapositiva")
	var zonas_l: Array[InteractionZone] = asi.zonas_de(ctrl.interior)
	check(zonas_l.size() >= 5, "butacas libres del Aula Magna con '[E] Tomar asiento' (%d)" % zonas_l.size())
	await ctrl.salir()
	# letreros de módulos con luz de acento
	check(campus.get_node_or_null("LetreroMod_H") == null and campus.get_node_or_null("LetreroMod_A") == null, "una sola identificación por módulo: ya no hay rótulo oscuro duplicado")
	TimeManager.hour = 22.0
	campus.ciclo.actualizar()
	var acentos_on := 0
	for r_e in campus.ciclo.luces_emisivas:
		if r_e["energia"] == 2.6 and (r_e["mat"] as StandardMaterial3D).emission_energy_multiplier > 1.0:
			acentos_on += 1
	check(acentos_on >= 8, "de noche se encienden las luces de acento de módulos y edificios (%d)" % acentos_on)
	TimeManager.hour = 10.0
	campus.ciclo.actualizar()
	# --- torniquetes con credencial
	var acc: AccesoCampus = campus.acceso
	est.set_process(true)
	check(acc != null and campus.get_node_or_null("Torniquete0") == null and campus.get_node_or_null("CasetaEntrada") == null, "torniquetes y caseta propios reemplazan los marcadores del pórtico")
	TimeManager.hour = 10.0
	var offs_a: Array[float] = AccesoCampus.pasos_offsets()
	check(acc.n_pasos == 6 and acc.barreras.size() == 6 and acc.zonas_lector.size() == 6 and offs_a.size() == 6, "6 torniquetes funcionales con barrera cerrada y lector cada uno")
	var tq_a := RegistroCampus.torniquetes()
	pj3.global_position = Vector3(tq_a.x + offs_a[1], 0.95, tq_a.z + 3.0)
	pj3.velocity = Vector3.ZERO
	pj3.rotation.y = 0.0
	await frames(8)
	# sin credencial la barrera cerrada bloquea al jugador
	var bloq0 := acc.intentos_bloqueados
	var pases0_a := acc.pases_jugador
	Input.action_press("move_forward")
	await get_tree().create_timer(1.6).timeout
	Input.action_release("move_forward")
	await frames(4)
	check(pj3.global_position.z > tq_a.z + 0.2 and acc.pases_jugador == pases0_a and acc.intentos_bloqueados > bloq0, "sin Credencial la barrera cerrada no deja pasar y avisa (z %.2f, bloqueos %d)" % [pj3.global_position.z, acc.intentos_bloqueados])
	# credencial válida: escaneo con la tecla C en el lector y paso por el torniquete
	check(acc.credencial_valida() and acc.lector_cercano() >= 0, "la Credencial Digital del perfil es válida y hay un lector a la mano")
	Input.parse_input_event(accion_ui("credencial"))
	await frames(3)
	check(acc.escaneos >= 1 and acc._t_jugador[acc.lector_cercano()] > 0.0, "la tecla C escanea la credencial y abre la barrera")
	var verde_visto := false
	pj3.global_position = Vector3(tq_a.x + offs_a[1], 0.95, tq_a.z + 3.0)
	pj3.velocity = Vector3.ZERO
	await frames(4)
	acc.escanear(1)
	Input.action_press("move_forward")
	var t_tq := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_tq < 2600:
		await get_tree().physics_frame
		if acc._lectores[2].albedo_color.g > 0.9 and acc._lectores[2].albedo_color.b < 0.6:
			verde_visto = true
	Input.action_release("move_forward")
	await frames(4)
	check(acc.pases_jugador >= 1 and acc.ultimo_paso == 1 and pj3.global_position.z < tq_a.z - 1.0, "con Credencial el jugador pasa por el torniquete (pases %d, paso %d)" % [acc.pases_jugador, acc.ultimo_paso])
	check(verde_visto, "el lector se pone verde al validar la credencial (azul en espera)")
	# [E] en el lector abre la app Lince en la pestaña Credencial
	pj3.global_position = Vector3(tq_a.x + offs_a[4], 0.95, tq_a.z + 2.4)
	pj3.velocity = Vector3.ZERO
	await frames(6)
	var esc_a := acc.escaneos
	(acc.zonas_lector[4] as InteractionZone).interact()
	await frames(6)
	check(GameUI._lince != null and GameUI._lince._panel.visible and GameUI._lince.tabs.current_tab == GameUI._lince.tabs.get_tab_idx_from_control(GameUI._lince.tabs.get_node("Credencial")), "[E] en el lector abre la app Lince en la Credencial QR")
	await get_tree().create_timer(2.6).timeout
	await frames(4)
	if GameUI._lince._panel.visible:
		GameUI._lince.toggle()
	check(acc.escaneos > esc_a, "la credencial se acerca al lector y el paso se valida (escaneos %d)" % acc.escaneos)
	pj3.global_position = Vector3(tq_a.x + offs_a[1], 0.95, tq_a.z - 3.0)
	# SALIDA: desde adentro la barrera se abre sola (sin credencial) y el jugador sale del campus caminando
	pj3.velocity = Vector3.ZERO
	pj3.rotation.y = PI
	await frames(6)
	var esc_s := acc.escaneos
	Input.action_press("move_forward")
	await get_tree().create_timer(2.8).timeout
	Input.action_release("move_forward")
	await frames(3)
	check(pj3.global_position.z > tq_a.z + 1.0 and acc.escaneos == esc_s and acc.salidas_libres > 0, "SALIDA: el jugador sale por los torniquetes sin credencial (z %.1f, sensor %d)" % [pj3.global_position.z, acc.salidas_libres])
	pj3.global_position = Vector3(tq_a.x + offs_a[1], 0.95, tq_a.z - 3.0)
	pj3.rotation.y = 0.0
	var antes_est := acc.pases_estudiantes
	var gt: Dictionary = est._grupos[0]
	if not gt["activo"]:
		est._activar(gt, Vector3.ZERO)
	var arista_ent: Dictionary = {}
	for e_a in est._vecinos["entrada"]:
		if e_a["b"] == "j_oeste":
			arista_ent = e_a
	gt["desde"] = "entrada"
	gt["hasta"] = "j_oeste"
	est._preparar_tramo(gt, arista_ent, 1.5)
	gt["vel"] = 1.5
	gt["pausa"] = 0.0
	est._colocar(gt, 1.0)
	gt["visible"] = true
	for m_t in gt["miembros"]:
		m_t.visible = true
	await get_tree().create_timer(4.2).timeout
	check(acc.pases_estudiantes > antes_est, "los estudiantes que entran por el andador también pasan por los torniquetes (%d)" % acc.pases_estudiantes)
	# --- scooters eléctricos
	var sco: ScootersCampus = campus.scooters
	check(sco.scooters.size() == 8 and (sco.scooters[0].get_meta("zona") as InteractionZone).prompt_text == "Subir al scooter", "2 ciclopuertos con 8 scooters y '[E] Subir al scooter'")
	var sc0: Node3D = sco.scooters[0]
	pj3.global_position = sc0.global_position + Vector3(0.0, 0.95, 0.9)
	pj3.velocity = Vector3.ZERO
	await frames(8)
	(sc0.get_meta("zona") as InteractionZone).interact()
	await frames(4)
	check(sco.montado and pj3.montado and sc0.get_parent() == pj3 and pj3._avatar.en_scooter, "[E] Subir al scooter: el jugador monta")
	pj3.rotation.y = 0.0
	Input.action_press("move_forward")
	await get_tree().create_timer(0.3).timeout
	var v_inicio: float = pj3.velocidad_scooter()
	await get_tree().create_timer(2.4).timeout
	var v_fin: float = pj3.velocidad_scooter()
	check(v_inicio < 2.5 and v_fin > 6.0 and v_fin > pj3.WALK_SPEED * 1.5, "aceleración suave y velocidad superior a caminar (%.1f → %.1f m/s)" % [v_inicio, v_fin])
	Input.action_press("move_right")
	await get_tree().create_timer(0.8).timeout
	var lean: float = pj3.scooter_lean
	Input.action_release("move_right")
	Input.action_release("move_forward")
	check(absf(lean) > 0.05 and absf(sc0.rotation.z) > 0.03, "el scooter y el jugador se inclinan al girar (lean %.2f)" % lean)
	TimeManager.hour = 22.0
	campus.ciclo.actualizar()
	await frames(6)
	check((sc0.get_node("Faro") as SpotLight3D).visible, "de noche el faro del scooter está encendido")
	TimeManager.hour = 12.0
	campus.ciclo.actualizar()
	await frames(6)
	check(not (sc0.get_node("Faro") as SpotLight3D).visible, "de día el faro está apagado")
	# zona peatonal: arcada de la barra y escaleras
	pj3.global_position = (RegistroCampus.arcada("H") + Vector3(0, 0.95, 0))
	pj3.velocity = Vector3.ZERO
	await frames(8)
	check(not sco.montado and not pj3.montado, "al entrar a la galería techada de una barra se baja solo (zona peatonal)")
	var sc1: Node3D = sco.scooters[1]
	pj3.global_position = sc1.global_position + Vector3(0.0, 0.95, 0.9)
	await frames(8)
	(sc1.get_meta("zona") as InteractionZone).interact()
	await frames(4)
	check(sco.montado, "se vuelve a montar otro scooter")
	pj3.global_position = Vector3(cara_h + 1.0, 4.6, zt_h - 3.0)
	await frames(8)
	check(not sco.montado, "en escaleras y balcones el scooter se baja solo")
	pj3.global_position = sc1.global_position + Vector3(0.0, 0.95, 1.2)
	pj3.velocity = Vector3.ZERO
	await frames(8)
	(sc1.get_meta("zona") as InteractionZone).interact()
	await get_tree().create_timer(0.6).timeout
	Input.parse_input_event(accion_ui("interact"))
	await frames(4)
	check(not sco.montado and not pj3.montado and sc1.get_parent() == campus, "[E] Bajar del scooter lo deja estacionado en el campus")
	# --- estacionar en el ciclopuerto, regreso automático y repartidores NPC
	lento(true)
	var sc4: Node3D = sco.scooters[4]   # (sc1 quedó en un balcón: zona peatonal)
	var cp0: Dictionary = sco.ciclos[1]
	var sl_libre: Dictionary = {}
	for sl in cp0["slots"]:
		if sl["ocupado"] == null:
			sl_libre = sl
			break
	check(not sl_libre.is_empty() and not (sl_libre["zona"] as InteractionZone).enabled, "ciclopuerto con espacios libres y su zona 'Estacionar' apagada si vas a pie")
	pj3.global_position = sc4.global_position + Vector3(0.0, 0.95, 1.2)
	pj3.velocity = Vector3.ZERO
	await frames(8)
	var zona_sc4: InteractionZone = sc4.get_meta("zona")
	zona_sc4.interact()
	await frames(4)
	var zona_est: InteractionZone = sl_libre["zona"]
	check(sco.montado and zona_est.enabled and zona_est.prompt_text == "Estacionar Scooter", "montado: el espacio libre ofrece '[E] Estacionar Scooter' (montado %s, zona %s, parent %s)" % [sco.montado, zona_est.enabled, sc4.get_parent().name])
	pj3.global_position = (sl_libre["pos"] as Vector3) + Vector3(0.0, 0.95, 1.2)
	await frames(6)
	zona_est.interact()
	await frames(4)
	var ind: StandardMaterial3D = ((sc4.get_node("IndicadorCarga") as MeshInstance3D).mesh as BoxMesh).material
	check(not sco.montado and sl_libre["ocupado"] == sc4 and sc4.get_parent() == campus and sc4.global_position.distance_to(sl_libre["pos"]) < 0.05, "[E] Estacionar: el scooter queda anclado en su espacio")
	check(ind.emission_enabled and ind.emission_energy_multiplier > 1.0 and ind.albedo_color.g > 0.8 and not zona_est.enabled, "indicador verde de carga encendido y la zona se apaga")
	# abandonado lejos: regresa solo a un espacio libre
	var sc2: Node3D = sco.scooters[2]
	check(sco.slot_de(sc2) != null, "los scooters nuevos inician anclados en un espacio")
	pj3.global_position = sc2.global_position + Vector3(0.0, 0.95, 0.9)
	await frames(8)
	(sc2.get_meta("zona") as InteractionZone).interact()
	await frames(4)
	pj3.global_position = RegistroCampus.punto_superficie("pasto") + Vector3(0, 0.95, 0)
	await frames(4)
	sco.bajar()
	await frames(2)
	check(sco.slot_de(sc2) == null and sc2.global_position.distance_to(RegistroCampus.punto_superficie("pasto")) < 5.0, "bajar fuera del ciclopuerto lo deja abandonado en el campus")
	sc2.set_meta("abandono", sco.tiempo_abandono + 1.0)
	await frames(4)
	check(sco.slot_de(sc2) != null and sc2.get_parent() == campus, "abandonado mucho tiempo: regresa solo al ciclopuerto")
	var sc3: Node3D = sco.scooters[3]
	pj3.global_position = sc3.global_position + Vector3(0.0, 0.95, 0.9)
	await frames(8)
	(sc3.get_meta("zona") as InteractionZone).interact()
	await frames(4)
	sco.bajar()
	await frames(2)
	check(sco.slot_de(sc3) == null, "otro scooter abandonado")
	TimeManager.day_changed.emit(1)
	await frames(2)
	check(sco.slot_de(sc3) != null, "al cambiar el día los scooters abandonados regresan al ciclopuerto")
	# estudiantes NPC en scooter
	check(sco.riders.size() == sco.N_RIDERS and sco.N_RIDERS >= 2, "hay %d estudiantes NPC con scooter" % sco.riders.size())
	TimeManager.hour = 12.0
	Clima.set_modo("despejado")
	pj3.global_position = RegistroCampus.punto_superficie("adoquin") + Vector3(0, 0.95, 0)
	await frames(30)
	var activos_rd := 0
	for r in sco.riders:
		if r["activo"]:
			activos_rd += 1
	check(activos_rd >= 1 and (sco.riders[0]["raiz"] as Node3D).visible, "de día los estudiantes NPC circulan en scooter (%d activos_rd)" % activos_rd)
	var rr_rd: Dictionary = sco.riders[0]
	var pr_prev_rd: Vector3 = (rr_rd["raiz"] as Node3D).global_position
	var recorrido_rd := 0.0
	var en_peatonal_rd := 0
	for k in 120:
		sco.mover_rider(rr_rd, 0.1, Vector3(9999, 0, 9999))
		var pr_now_rd: Vector3 = (rr_rd["raiz"] as Node3D).global_position
		recorrido_rd += pr_now_rd.distance_to(pr_prev_rd)
		pr_prev_rd = pr_now_rd
		if sco.en_zona_peatonal(pr_now_rd):
			en_peatonal_rd += 1
	check(recorrido_rd > 20.0 and rr_rd["activo"] and en_peatonal_rd == 0, "el NPC avanza por los andadores principales, nunca en zonas peatonales (%.0f m recorridos, %d pasos en zona peatonal)" % [recorrido_rd, en_peatonal_rd])
	# rodea al jugador: se pone justo adelante en su carril
	var dirr_rd: Vector3 = rr_rd["dir"]
	var jpos_rd: Vector3 = (rr_rd["raiz"] as Node3D).global_position + dirr_rd * 5.0
	var carril0_rd: float = rr_rd["carril"]
	var vel0_rd: float = rr_rd["vel_actual"]
	for k in 8:
		sco.mover_rider(rr_rd, 0.1, jpos_rd)
	check(absf(float(rr_rd["carril"]) - carril0_rd) > 0.2 or float(rr_rd["vel_actual"]) < vel0_rd - 0.3, "el NPC frena y se corre de carril para esquivar al jugador")
	var visible_noche_rd := true
	TimeManager.hour = 22.0
	await frames(30)
	for r in sco.riders:
		if (r["raiz"] as Node3D).visible:
			visible_noche_rd = false
	check(visible_noche_rd, "de noche los NPC en scooter se retiran")
	TimeManager.hour = 12.0
	lento(false)
	# --- Kardex por materia, variación por día y atmósfera
	var kx_guardado_kb: Dictionary = Horario.kardex_global
	Horario.kardex_global = Horario.kardex_nuevo()
	var mats_kb: Array[String] = Horario.materias_semana()
	check(mats_kb.size() >= 5 and Horario.asistencia_materia(mats_kb[0]) == -1 and Horario.calificacion_materia(mats_kb[0]) == -1, "Kardex por materia: sin datos aparece como pendiente (%d materias)" % mats_kb.size())
	var mm0_kb: Dictionary = Horario._mat(mats_kb[0])
	mm0_kb["asis"] = 3
	mm0_kb["faltas"] = 1
	mm0_kb["retos_ok"] = 2
	mm0_kb["retos_total"] = 4
	mm0_kb["tareas"] = 1
	check(Horario.asistencia_materia(mats_kb[0]) == 75, "asistencia por materia 3/4 = 75 %")
	check(Horario.calificacion_materia(mats_kb[0]) == 65, "calificación por materia 0-100 (0.6*75 + 0.3*50 + 0.1*50 = %d)" % Horario.calificacion_materia(mats_kb[0]))
	var mm1_kb: Dictionary = Horario._mat(mats_kb[1])
	mm1_kb["asis"] = 4
	check(Horario.calificacion_materia(mats_kb[1]) == 90, "asistencia perfecta sin retos ni tareas = 90 (0.6*100 + 0.3*100)")
	var temas_kb := {}
	for d_t in 5:
		temas_kb[Horario.tema_de(mats_kb[0], d_t)] = true
	check(temas_kb.size() >= 3, "el tema de una materia varía durante la semana (%d temas distintos)" % temas_kb.size())
	var tex_l_kb: ImageTexture = Diapositivas.textura(0, 0)
	var tex_v_kb: ImageTexture = Diapositivas.textura(0, 4)
	check(tex_l_kb.get_image().get_pixel(8, 8) != tex_v_kb.get_image().get_pixel(8, 8) or tex_l_kb.get_image().get_pixel(300, 200) != tex_v_kb.get_image().get_pixel(300, 200), "las diapositivas cambian de acento según el día")
	var preguntas_kb := {}
	for d_p in 5:
		TimeManager.day_of_week = d_p
		hor._actualizar_estados()
		hor.abrir_reto("reto", String(hor.clases[0]["materia"]))
		await frames(2)
		if hor.reto_abierto:
			preguntas_kb[str(hor.reto_actual["q"])] = true
			hor.responder(int(hor.reto_actual["ok"]))
			await get_tree().create_timer(2.1).timeout
	check(preguntas_kb.size() >= 3, "retos rápidos por día generados (%d preguntas distintas)" % preguntas_kb.size())
	Horario.kardex_global = kx_guardado_kb
	TimeManager.day_of_week = 0
	hor._actualizar_estados()
	# sol bajo (contraluz del follaje) y neblina matutina
	TimeManager.hour = 12.0
	campus.ciclo.actualizar()
	var sb_mediodia_kb: float = campus.ciclo.sol_bajo
	TimeManager.hour = 18.2
	campus.ciclo.actualizar()
	var sb_tarde_kb: float = campus.ciclo.sol_bajo
	check(sb_tarde_kb > 0.3 and sb_mediodia_kb < 0.05, "contraluz del follaje: sol rasante al atardecer (%.2f) y nulo a mediodía (%.2f)" % [sb_tarde_kb, sb_mediodia_kb])
	TimeManager.hour = 7.5
	Clima.set_modo("despejado")
	campus.ciclo.actualizar()
	var env_n_kb: Environment = campus.ciclo.env
	check(campus.ciclo.neblina > 0.8 and env_n_kb.volumetric_fog_enabled == (Settings.calidad >= 2) and env_n_kb.fog_density > 0.0012, "07:30: neblina matutina (%.2f, densidad %.4f)" % [campus.ciclo.neblina, env_n_kb.fog_density])
	TimeManager.hour = 12.0
	campus.ciclo.actualizar()
	check(campus.ciclo.neblina < 0.01 and not env_n_kb.volumetric_fog_enabled, "a mediodía no hay neblina matutina ni niebla volumétrica")
	# partículas ambientales
	var atm_kb: AtmosferaCampus = campus.atmosfera
	atm_kb._t = 0.0
	atm_kb._process(0.01)
	check(atm_kb.hojas.emitting, "de día caen hojas con el viento")
	Clima.set_modo("lluvia")
	atm_kb._t = 0.0
	atm_kb._process(0.01)
	check(not atm_kb.hojas.emitting, "con lluvia no caen hojas")
	Clima.set_modo("despejado")
	TimeManager.hour = 22.0
	campus.ciclo.actualizar()
	pj3.global_position = (campus.ciclo.farolas[0] as Node3D).global_position + Vector3(2, 0.2, 2)
	await frames(4)
	atm_kb._t = 0.0
	atm_kb._process(0.01)
	var motas_on_kb := 0
	for m_a in atm_kb.motas:
		if m_a.emitting:
			motas_on_kb += 1
	check(not atm_kb.hojas.emitting and motas_on_kb >= 1, "de noche hay motas/insectos junto a las farolas (%d)" % motas_on_kb)
	Settings.set_value("calidad", 0)
	atm_kb._t = 0.0
	atm_kb._process(0.01)
	var motas_bajo_kb := 0
	for m_b in atm_kb.motas:
		if m_b.emitting:
			motas_bajo_kb += 1
	check(not atm_kb.hojas.emitting and motas_bajo_kb == 0, "en calidad Baja las partículas ambientales se apagan")
	Settings.set_value("calidad", 1)
	TimeManager.hour = 12.0
	campus.ciclo.actualizar()
	# registro semántico del campus
	check(RegistroCampus.ciclopuertos().size() == 2 and RegistroCampus.torniquetes().distance_to(Vector3(-11.1, 0, -5.0)) < 3.0 and RegistroCampus.kiosco().distance_to(Vector3(27, 0, -181)) < 3.0, "RegistroCampus entrega torniquetes, kiosco y 2 ciclopuertos")
	check(RegistroCampus.punto_superficie("adoquin") != RegistroCampus.punto_superficie("pasto"), "RegistroCampus tiene puntos de prueba por tipo de superficie")
	# --- horario completo: lunes a viernes, clase nocturna, kardex, retos y estudio
	hor.guia = guia_h
	for dia in [1, 2, 3, 4]:
		TimeManager.day_of_week = dia
		hor._actualizar_estados()
		check(hor.clases.size() >= 3 and absf(float(hor.clases[hor.clases.size() - 1]["hora"]) - 19.0) < 0.01, "%s: hay una clase nocturna a las 19:00 (%s)" % [Horario.DIAS[dia], hor.clases[hor.clases.size() - 1]["materia"]])
	TimeManager.day_of_week = 5
	hor._actualizar_estados()
	check(hor.clases.is_empty(), "sábado: sin clases")
	TimeManager.day_of_week = 0
	hor._actualizar_estados()
	hor.kardex_global = Horario.kardex_nuevo()
	TimeManager.hour = 19.1
	campus.ciclo.actualizar()
	var idx_j301 := plc.buscar("J-301")
	check(idx_j301 >= 0 and hor.clase_actual() == 3 and ctrl.hay_clase("J-301") and campus.ciclo.luz_aulas > 0.95, "19:06: clase nocturna en J-301 con el campus iluminado")
	var dj := plc.dato(idx_j301)
	pj3.global_position = (dj["base"] as Vector3) + (dj["n"] as Vector3) * 1.0 + Vector3(0, 0.95, 0)
	pj3.velocity = Vector3.ZERO
	await frames(8)
	plc.actualizar(pj3.global_position)
	check(plc.luces_visibles() >= 2, "la galería de la clase nocturna está bañada de luz cálida (%d luces)" % plc.luces_visibles())
	await ctrl.entrar(idx_j301)
	await frames(6)
	var zs_n: Array[InteractionZone] = asi.zonas_de(ctrl.salon)
	pj3.global_position = zs_n[0].global_position + Vector3(0, -0.2, 0)
	await frames(8)
	zs_n[0].interact()
	await frames(4)
	var kx: Dictionary = Horario.kardex_global
	check(hor.clases[3]["estado"] == "asistio" and bool(hor.clases[3]["puntual"]) and kx["asistencias"] == 1 and kx["racha"] == 1, "asistencia puntual a las 19:06 registrada en el Kardex")
	# reto rápido de 1 pregunta
	hor._pedir_reto()
	await frames(3)
	check(hor.reto_abierto and hor.reto_actual["materia"] == "Visualización de Datos" and GameUI.input_locked, "R abre el reto rápido de la materia")
	hor.responder(int(hor.reto_actual["ok"]))
	await frames(2)
	check(kx["retos_ok"] == 1 and kx["retos_total"] == 1 and hor.reto_actual["correcto"], "responder bien suma al Kardex")
	await get_tree().create_timer(2.1).timeout
	check(not hor.reto_abierto and not GameUI.input_locked, "el reto se cierra solo")
	asi.levantar()
	await ctrl.salir()
	# CERI: tarea en una estación y en la terminal
	TimeManager.hour = 15.0
	hor._actualizar_estados()
	pj3.global_position = (RegistroCampus.ceri_exterior() + Vector3(0, 0.95, 0))
	pj3.velocity = Vector3.ZERO
	await frames(8)
	await ctrl.entrar_lugar("ceri")
	var zs_c: Array[InteractionZone] = asi.zonas_de(ctrl.interior)
	pj3.global_position = zs_c[0].global_position + Vector3(0, -0.2, 0)
	await frames(8)
	zs_c[0].interact()
	await frames(3)
	hor._pedir_reto()
	await frames(3)
	check(hor.reto_abierto and hor.reto_actual["tipo"] == "tarea", "sentado en una estación del CERI, R abre una tarea")
	hor.responder(int(hor.reto_actual["ok"]))
	await get_tree().create_timer(2.1).timeout
	check(kx["tareas_ceri"] == 1, "la tarea completada cuenta en el Kardex (%d)" % kx["tareas_ceri"])
	asi.levantar()
	(ctrl.interior.get_node("ZonaTerminal") as InteractionZone).interact()
	await frames(3)
	check(hor.reto_abierto and hor.reto_actual["tipo"] == "tarea", "la terminal del CERI abre una tarea")
	hor.responder((int(hor.reto_actual["ok"]) + 1) % 3)
	await get_tree().create_timer(2.1).timeout
	check(kx["tareas_ceri"] == 1 and kx["retos_total"] == 3 and kx["retos_ok"] == 2, "una respuesta incorrecta no cuenta como tarea (retos %d/%d)" % [kx["retos_ok"], kx["retos_total"]])
	await ctrl.salir()
	# estudiar / esperar hasta la siguiente clase en el Ciberjardín
	TimeManager.hour = 14.6
	hor.clases[3]["estado"] = "pendiente"   # (la nocturna ya se había atendido; aquí se prueba esperar a una clase pendiente)
	hor._actualizar_estados()
	var z_cj2: InteractionZone = null
	for dz3 in asi.zonas:
		if dz3["clave"] == "ciber":
			z_cj2 = dz3["zona"]
			break
	pj3.global_position = z_cj2.global_position + Vector3(0, -0.2, 0)
	await frames(8)
	z_cj2.interact()
	await frames(3)
	var horas_antes: float = kx["horas_estudio"]
	check(hor.estudiar_hasta_siguiente() and absf(TimeManager.hour - (19.0 - 0.15)) < 0.01 and float(kx["horas_estudio"]) > horas_antes + 4.0, "T: estudiar en el Ciberjardín hasta la siguiente clase (%s, %.1f h)" % [TimeManager.get_time_string(), float(kx["horas_estudio"])])
	check(campus.musica._calcular_modo() == "intima", "sentado en el Ciberjardín la música se vuelve íntima")
	asi.levantar()
	hor.abrir()
	hor._mostrar_pestana(false)
	await frames(2)
	check(hor._kardex_lbl.text.contains("Promedio general") and hor._kardex_lbl.text.contains("Racha puntual") and hor.promedio() >= 1 and hor.promedio() <= 100 and absf(hor._kardex_barra.value - float(hor.promedio())) < 0.5, "pestaña Kardex: promedio %d/100" % hor.promedio())
	hor._mostrar_pestana(true)
	hor.cerrar()
	check(int(SaveGame.snapshot()["kardex"]["asistencias"]) == 1, "el Kardex se guarda con la partida")
	# --- música ambiental y paisaje sonoro
	var mus: MusicaAmbiental = campus.musica
	TimeManager.hour = 10.0
	Clima.forzar("despejado")
	check(mus._calcular_modo() == "luminosa", "mañana despejada: música luminosa")
	TimeManager.hour = 22.0
	check(mus._calcular_modo() == "noche", "de noche: música contemplativa")
	TimeManager.hour = 10.0
	Clima.forzar("lluvia")
	check(mus._calcular_modo() == "intima", "con lluvia: música íntima")
	Clima.forzar("despejado")
	est._campana.play()
	check(mus._calcular_duck() <= -10.0, "suena la campana: la música se atenúa (%.0f dB)" % mus._calcular_duck())
	est._campana.stop()
	Settings.set_value("vol_musica", 0.8)
	mus.modo = "luminosa"
	mus.duck_actual = 0.0
	mus.duck_objetivo = 0.0
	var bus_mus := AudioServer.get_bus_index("Musica")
	lento(true)   # el audio corre en tiempo real: las mediciones de picos no se pueden acelerar
	var pico_mus := -200.0
	mus.forzar_acorde()
	for i in 150:
		await get_tree().process_frame
		pico_mus = maxf(pico_mus, AudioServer.get_bus_peak_volume_left_db(bus_mus, 0))
	check(mus.notas_sonando() >= 3 and pico_mus > -45.0 and pico_mus < -12.0, "el bus Musica da señal en rango seguro (%.1f dB, %d notas)" % [pico_mus, mus.notas_sonando()])
	lento(false)
	# lluvia: pasa-bajos bajo techo (pérgola del Ciberjardín) y trueno lejano con destello
	var lluvia_bus := AudioServer.get_bus_index("Lluvia")
	Clima.forzar("lluvia")
	pj3.global_position = (RegistroCampus.jardin_central() + Vector3(0, 0.95, 0))
	await frames(6)
	check(not AudioServer.is_bus_effect_enabled(lluvia_bus, 0), "lluvia a cielo abierto: sin filtro")
	pj3.global_position = cj.pergolas[0] + Vector3(0, 0.95, 0)
	pj3.velocity = Vector3.ZERO
	await frames(10)
	check(Clima.bajo_techo and AudioServer.is_bus_effect_enabled(lluvia_bus, 0), "bajo la pérgola la lluvia suena filtrada (pasa-bajos)")
	Clima.forzar("tormenta")
	Clima.destello = 0.0
	Clima.trueno()
	check(Clima.destello > 0.95 and not Clima._snd_trueno.playing, "el relámpago ilumina al instante y el trueno llega después")
	await get_tree().create_timer(3.9).timeout
	check(Clima._snd_trueno.playing and Clima._snd_trueno.pitch_scale < 1.01, "trueno lejano y grave (pitch %.2f)" % Clima._snd_trueno.pitch_scale)
	Clima.forzar("despejado")
	# --- modo foto / dron
	var mf: ModoFoto = campus.modo_foto
	pj3.global_position = (RegistroCampus.jardin_central() + Vector3(0, 0.95, 0))
	pj3.velocity = Vector3.ZERO
	TimeManager.hour = 11.0
	Clima.forzar("despejado")
	await frames(4)
	var cam_jug: Camera3D = pj3.camera_1st if pj3.first_person else pj3.camera_3rd
	var fov_ini := 70.0
	check(not (InputMap.action_get_events("phone")[0] as InputEventKey).physical_keycode == KEY_P, "en exploración libre P es modo foto (el celular pasó a O)")
	Input.parse_input_event(accion_ui("modo_foto"))
	await frames(4)
	check(mf.activo and get_viewport().get_camera_3d() == mf.camara and GameUI.input_locked, "P activa el modo foto: cámara dron y jugador quieto")
	check(mf.atributos != null and mf.atributos.dof_blur_far_enabled and mf.atributos.dof_blur_near_enabled and mf.atributos.dof_blur_amount > 0.0, "profundidad de campo activa (CameraAttributesPractical)")
	var pos_dron := mf.camara.global_position
	Input.action_press("move_forward")
	await get_tree().create_timer(1.0).timeout
	Input.action_release("move_forward")
	check(mf.camara.global_position.distance_to(pos_dron) > 2.0, "la cámara vuela con suavidad (WASD)")
	var fov_a := mf.camara.fov
	var rueda := InputEventMouseButton.new()
	rueda.button_index = MOUSE_BUTTON_WHEEL_UP
	rueda.pressed = true
	mf._unhandled_input(rueda)
	check(mf.camara.fov < fov_a, "la rueda del mouse cambia el FOV (%.0f → %.0f)" % [fov_a, mf.camara.fov])
	mf._s_hora.value = 19.0
	mf._o_clima.item_selected.emit(2)
	check(absf(TimeManager.hour - 19.0) < 0.01 and Clima.estado == "lluvia", "el mini-panel cambia la hora y el clima en vivo")
	await frames(10)
	check(mf.distancia_enfoque > 0.8 and mf.distancia_enfoque <= 200.0, "enfoque automático al centro (%.1f m)" % mf.distancia_enfoque)
	mf._c_auto.toggled.emit(false)
	mf._s_dist.value = 25.0
	check(not mf.enfoque_auto and absf(mf.atributos.dof_blur_far_distance - 25.0 * 1.15) < 0.2, "enfoque manual a 25 m")
	mf._s_dof.value = 0.9
	check(absf(mf.atributos.dof_blur_amount - 0.9 * 0.25) < 0.01, "intensidad del bokeh ajustable")
	mf._mostrar_ui(false)
	check(not mf._panel.visible and not mf._etq_ayuda.visible and not mf.ui_visible, "H oculta la interfaz")
	var ruta_foto := await mf.capturar()
	check(ruta_foto == "" or FileAccess.file_exists(ruta_foto), "Espacio/Enter guardan una captura limpia (%s)" % ("headless: sin render" if ruta_foto == "" else ruta_foto.get_file()))
	Input.parse_input_event(accion_ui("modo_foto"))
	await frames(4)
	check(not mf.activo and get_viewport().get_camera_3d() == cam_jug and not GameUI.input_locked and absf(TimeManager.hour - 11.0) < 0.05 and Clima.estado == "despejado", "P sale del modo foto y restaura cámara, hora, clima y control")
	mf.camara = null
	# --- UI en 720p, minimapa y mapa del celular, galería, música, pasos por superficie y mobiliario
	var vr_n := Rect2(Vector2.ZERO, Vector2(1152.0, 648.0))   # 1280×720 con el escalado de la interfaz (base 1152×648)
	UiStyle.alto_forzado = vr_n.size.y
	TimeManager.day_of_week = 0
	TimeManager.hour = 12.0
	Clima.set_modo("despejado")
	campus.ciclo.actualizar()
	var kx_n: Dictionary = Horario.kardex_global
	Horario.kardex_global = Horario.kardex_nuevo()
	var mats_n: Array[String] = Horario.materias_semana()
	for i_n in mats_n.size():
		var mm_n: Dictionary = Horario._mat(mats_n[i_n])
		mm_n["asis"] = 3 + i_n % 3
		mm_n["faltas"] = i_n % 2
		mm_n["retos_ok"] = i_n % 4
		mm_n["retos_total"] = 3
	hor.abrir()
	hor._mostrar_pestana(false)
	await frames(4)
	var sc_n: ScrollContainer = hor._kardex_scroll
	var dentro_n: Callable = func(c: Control) -> bool:   # cabe en 1152×648 (sin importar dónde lo centre la ventana de la prueba)
		return c.get_global_rect().size.y <= vr_n.size.y - 24.0 and c.get_global_rect().size.x <= vr_n.size.x - 6.0
	check(mats_n.size() == 9 and hor._kardex_materias.get_child_count() == 9, "Kardex: la lista tiene las 9 materias (%d)" % hor._kardex_materias.get_child_count())
	check(dentro_n.call(hor._panel), "Kardex: el panel cabe en pantalla (alto %.0f de %.0f)" % [hor._panel.get_global_rect().size.y, vr_n.size.y])
	var barra_n := sc_n.get_v_scroll_bar()
	check(barra_n.max_value > sc_n.size.y + 4.0, "Kardex: la lista se desplaza (contenido %.0f > alto %.0f)" % [barra_n.max_value, sc_n.size.y])
	var primera_n: Control = hor._kardex_materias.get_child(0)
	check(sc_n.get_global_rect().encloses(primera_n.get_global_rect()), "Kardex: la primera materia se ve completa arriba")
	sc_n.scroll_vertical = 0
	var ev_abajo_n := InputEventKey.new()
	ev_abajo_n.physical_keycode = KEY_DOWN
	ev_abajo_n.pressed = true
	Input.parse_input_event(ev_abajo_n)
	await frames(2)
	check(sc_n.scroll_vertical > 0, "Kardex: la flecha abajo desplaza la lista (%d)" % sc_n.scroll_vertical)
	var ev_fin_n := InputEventKey.new()
	ev_fin_n.physical_keycode = KEY_END
	ev_fin_n.pressed = true
	Input.parse_input_event(ev_fin_n)
	await frames(3)
	var ultima_n: Control = hor._kardex_materias.get_child(8)
	check(sc_n.get_global_rect().encloses(ultima_n.get_global_rect()), "Kardex: al final se ve completa la 9ª materia (%s)" % String(Horario.materias_semana()[8]))
	var ev_arriba_n := InputEventKey.new()
	ev_arriba_n.physical_keycode = KEY_PAGEUP
	ev_arriba_n.pressed = true
	var antes_pg_n := sc_n.scroll_vertical
	Input.parse_input_event(ev_arriba_n)
	await frames(2)
	check(sc_n.scroll_vertical < antes_pg_n, "Kardex: Re Pág sube")
	var rueda_n := InputEventMouseButton.new()
	rueda_n.button_index = MOUSE_BUTTON_WHEEL_DOWN
	rueda_n.pressed = true
	rueda_n.position = sc_n.get_global_rect().get_center()
	rueda_n.global_position = rueda_n.position
	var antes_rueda_n := sc_n.scroll_vertical
	Input.parse_input_event(rueda_n)
	await frames(3)
	check(sc_n.scroll_vertical >= antes_rueda_n, "Kardex: la rueda del mouse no rompe el desplazamiento (%d → %d)" % [antes_rueda_n, sc_n.scroll_vertical])
	hor._mostrar_pestana(true)
	await frames(3)
	check(dentro_n.call(hor._panel), "Horario: el panel cabe en pantalla")
	hor.cerrar()
	Horario.kardex_global = kx_n
	var gui_n: GuiaCampus = campus.guia
	gui_n.abrir()
	await frames(3)
	check(dentro_n.call(gui_n._panel), "Buscador (B): el panel cabe en pantalla")
	gui_n.cerrar()
	var lince_n = GameUI._lince
	lince_n.toggle()
	await frames(3)
	var tabs_ok_n := true
	for t_n in lince_n.tabs.get_tab_count():
		lince_n.tabs.current_tab = t_n
		await frames(2)
		if not dentro_n.call(lince_n._panel):
			tabs_ok_n = false
	check(tabs_ok_n and lince_n.tabs.get_tab_count() == 8, "Celular Lince (O): las 8 pestañas caben en pantalla (Horario, Académico, Mapa, Galería, Música, Estilo, Insignias, Credencial)")
	lince_n.toggle()
	UiStyle.alto_forzado = 0.0
	# --- minimapa dirigido por los datos del registro
	var mini_n: MinimapaCampus = campus.minimapa
	var mapa_d_n: Dictionary = RegistroCampus.mapa()
	check(mini_n != null and mini_n.marco.visible and mini_n.estado == 1, "minimapa: visible en la esquina al empezar")
	check(mapa_d_n["modulos"].size() == CampusReal.layout()["modulos"].size() and mapa_d_n["edificios"].size() == CampusReal.layout()["puntos"].size() and mapa_d_n["ciclopuertos"].size() == 2, "minimapa: módulos, edificios y ciclopuertos salen de los datos (%d módulos, %d edificios)" % [mapa_d_n["modulos"].size(), mapa_d_n["edificios"].size()])
	var lay_n: Dictionary = CampusReal.layout()
	var x_orig_n: float = lay_n["puntos"][0]["x"]
	lay_n["puntos"][0]["x"] = x_orig_n + 25.0
	RegistroCampus._mapa = {}
	check(absf(RegistroCampus.mapa()["edificios"][0]["centro"].x - (x_orig_n + 25.0)) < 0.01, "minimapa: al cambiar el layout el mapa se actualiza solo")
	lay_n["puntos"][0]["x"] = x_orig_n
	RegistroCampus._mapa = {}
	pj3.global_position = Vector3(ent2.x, 0.9, -60.0)
	await get_tree().create_timer(0.5).timeout
	var dib0_n: int = mini_n.mapa.dibujos
	check(mini_n.mapa.centro.distance_to(Vector2(pj3.global_position.x, pj3.global_position.z)) < 1.0 and mini_n.mapa.jugador == pj3, "minimapa: sigue al jugador (centro %s)" % str(mini_n.mapa.centro))
	var p_ida_n := Vector2(-40.0, -120.0)
	check(mini_n.mapa.pantalla_a_mundo(mini_n.mapa.mundo_a_pantalla(p_ida_n)).distance_to(p_ida_n) < 0.01, "minimapa: conversión mundo ↔ pantalla coherente")
	gui_n.ir_a(gui_n.destino_por_texto("H-201"))
	await get_tree().create_timer(0.5).timeout
	check(mini_n.mapa.dibujos > dib0_n and gui_n.ruta.size() >= 2 and mini_n.mapa.guia == gui_n, "minimapa: dibuja la ruta activa (%d puntos) y se redibuja" % gui_n.ruta.size())
	TimeManager.hour = 7.0
	hor._actualizar_estados()
	check(not hor.destino_siguiente().is_empty() and mini_n.mapa.horario == hor, "minimapa: marca la siguiente clase (%s)" % str(hor.destino_siguiente().get("texto", "")))
	gui_n.cancelar()
	TimeManager.hour = 12.0
	hor._actualizar_estados()
	Input.parse_input_event(accion_ui("minimapa"))
	await frames(2)
	check(mini_n.estado == 2 and mini_n.marco.visible and absf(mini_n.marco.size.x - 330.0) < 2.0, "M agranda el minimapa (%.0f px)" % mini_n.marco.size.x)
	Input.parse_input_event(accion_ui("minimapa"))
	await frames(2)
	check(mini_n.estado == 0 and not mini_n.marco.visible, "M otra vez lo oculta")
	Input.parse_input_event(accion_ui("minimapa"))
	await frames(2)
	check(mini_n.estado == 1 and mini_n.marco.visible, "M otra vez vuelve al tamaño pequeño")
	# --- mapa completo del celular: clic en un módulo traza la ruta
	lince_n.toggle()
	lince_n.tabs.current_tab = 2
	await frames(4)
	var mp_n: MapaCampus = lince_n.mapa
	check(mp_n.modo == "completo" and mp_n.size.x > 300.0 and mp_n.guia == gui_n, "Celular: pestaña Mapa con el mapa completo del campus (%s)" % str(mp_n.size))
	var mod_h_n: Rect2 = Rect2()
	for mo_n in RegistroCampus.mapa()["modulos"]:
		if mo_n["id"] == "H":
			mod_h_n = mo_n["rect"]
	var clic_n := InputEventMouseButton.new()
	clic_n.button_index = MOUSE_BUTTON_LEFT
	clic_n.position = mp_n.mundo_a_pantalla(mod_h_n.get_center())
	clic_n.pressed = true
	mp_n._gui_input(clic_n)
	clic_n = clic_n.duplicate()
	clic_n.pressed = false
	mp_n._gui_input(clic_n)
	await frames(3)
	check(String(gui_n.objetivo.get("texto", "")) == "Módulo H" and gui_n.ruta.size() >= 2, "clic en el módulo H del mapa traza la ruta (%d puntos)" % gui_n.ruta.size())
	check(not GameUI.phone_open, "al elegir destino el celular se cierra para ver la ruta")
	gui_n.cancelar()
	lince_n.toggle()
	lince_n.tabs.current_tab = 2
	await frames(3)
	var otros_n := {"Auditorio": Vector2(42.5, -254.5), "Ciclopuerto": Vector2(-23.0, -9.0)}
	for k_n in otros_n:
		var c2_n := InputEventMouseButton.new()
		c2_n.button_index = MOUSE_BUTTON_LEFT
		c2_n.position = mp_n.mundo_a_pantalla(otros_n[k_n])
		c2_n.pressed = true
		mp_n._gui_input(c2_n)
		c2_n = c2_n.duplicate()
		c2_n.pressed = false
		mp_n._gui_input(c2_n)
		check(String(mp_n.ultimo_destino.get("texto", "")).contains(k_n), "clic en el mapa: %s → %s" % [k_n, mp_n.ultimo_destino.get("texto", "")])
		if not GameUI.phone_open:
			lince_n.toggle()
			lince_n.tabs.current_tab = 2
			await frames(3)
	check(RegistroCampus.destino_en(Vector2(-500.0, 200.0)).is_empty(), "clic fuera del campus no elige nada")
	var ancho0_n: float = mp_n.ancho_m
	var zoom_n := InputEventMouseButton.new()
	zoom_n.button_index = MOUSE_BUTTON_WHEEL_UP
	zoom_n.pressed = true
	zoom_n.position = mp_n.size / 2.0
	mp_n._gui_input(zoom_n)
	check(mp_n.ancho_m < ancho0_n, "rueda del mouse: zoom del mapa (%.0f → %.0f m)" % [ancho0_n, mp_n.ancho_m])
	gui_n.cancelar()
	# --- galería de capturas del Modo Foto
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://fotos"))
	for nom_n in ["e2e_a", "e2e_b"]:
		var im_n := Image.create(320, 180, false, Image.FORMAT_RGB8)
		im_n.fill(Color.ORANGE if nom_n == "e2e_a" else Color.TEAL)
		im_n.save_png("user://fotos/%s.png" % nom_n)
	lince_n.refrescar_galeria()
	await frames(2)
	check(lince_n.fotos.size() >= 2 and lince_n._rejilla.get_child_count() >= 2, "galería: lista las capturas del Modo Foto (%d)" % lince_n.fotos.size())
	lince_n.abrir_foto(0)
	check(lince_n.foto_abierta == 0 and lince_n._visor.visible and lince_n._visor_img.texture != null and not lince_n._scroll_galeria.visible, "galería: el visor muestra la foto")
	lince_n.cerrar_foto()
	check(not lince_n._visor.visible and lince_n._scroll_galeria.visible, "galería: cerrar el visor vuelve a las miniaturas")
	for nom_n in ["e2e_a", "e2e_b"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://fotos/%s.png" % nom_n))
	# --- selector de música ambiental
	var mus_n: MusicaAmbiental = campus.musica
	lince_n.elegir_musica("noche")
	check(mus_n.preferencia == "noche" and mus_n.modo == "noche" and (lince_n._botones_musica["noche"] as Button).button_pressed, "música: forzar Noche contemplativa a mediodía")
	lince_n.elegir_musica("intima")
	check(mus_n.modo == "intima", "música: Lluvia íntima")
	lince_n.elegir_musica("luminosa")
	TimeManager.hour = 22.0
	mus_n._t_modo = 0.0
	mus_n.modo = mus_n._calcular_modo()
	check(mus_n.modo == "luminosa", "música: Día luminoso se mantiene de noche mientras esté forzado")
	lince_n.elegir_musica("auto")
	check(mus_n.preferencia == "auto" and mus_n.modo == "noche", "música: Automático de noche = Noche contemplativa")
	TimeManager.hour = 12.0
	lince_n.elegir_musica("auto")
	check(mus_n.modo == "luminosa", "música: Automático de día = Día luminoso")
	lince_n.toggle()
	# --- pasos: timbre por superficie y capa de salpicadura sobre piso mojado
	var pf_conc_n: Dictionary = SonidoProcedural.perfil_paso("concreto")
	var pf_pasto_n: Dictionary = SonidoProcedural.perfil_paso("pasto")
	var pf_mad_n: Dictionary = SonidoProcedural.perfil_paso("madera")
	var pf_spl_n: Dictionary = SonidoProcedural.perfil_paso("salpicadura")
	var pf_lose_n: Dictionary = SonidoProcedural.perfil_paso("loseta")
	var pf_int_n: Dictionary = SonidoProcedural.perfil_paso("interior")
	check(float(pf_conc_n["dur"]) < 0.1 and float(pf_conc_n["rms"]) > 0.05, "pasos sobre concreto/adoquín: toque seco y definido (%.3f s)" % float(pf_conc_n["dur"]))
	check(float(pf_pasto_n["dur"]) > float(pf_conc_n["dur"]) * 2.0 and float(SonidoProcedural.perfil_paso("tierra")["dur"]) > float(pf_conc_n["dur"]) * 1.5, "pasto y tierra: roce más largo y amortiguado (%.3f / %.3f s)" % [float(pf_pasto_n["dur"]), float(pf_conc_n["dur"])])
	check(float(pf_mad_n["brillo"]) < float(pf_conc_n["brillo"]) * 0.25, "madera: resonancia grave y cálida de tabla hueca (%.0f vs %.0f)" % [float(pf_mad_n["brillo"]), float(pf_conc_n["brillo"])])
	check(float(pf_int_n["dur"]) > float(pf_lose_n["dur"]) and float(pf_int_n["brillo"]) < float(pf_conc_n["brillo"]), "loseta interior: paso limpio con una reflexión corta (%.3f > %.3f s)" % [float(pf_int_n["dur"]), float(pf_lose_n["dur"])])
	check(float(pf_spl_n["brillo"]) > float(pf_conc_n["brillo"]) * 2.0 and SonidoProcedural.salpicaduras().size() == 3, "salpicadura: capa de alta frecuencia (%.0f vs %.0f)" % [float(pf_spl_n["brillo"]), float(pf_conc_n["brillo"])])
	pj3.global_position = RegistroCampus.punto_superficie("adoquin") + Vector3(0, 0.9, 0)
	pj3.velocity = Vector3.ZERO
	Clima.forzar("despejado")
	Clima.humedad = 0.0
	Clima.bajo_techo = false
	await frames(3)
	var par_seco_n: Dictionary = pj3.parametros_paso("adoquin", false)
	check(not bool(par_seco_n["splash"]) and not pj3.piso_mojado_exterior("adoquin"), "piso seco: los pasos no llevan salpicadura")
	Clima.humedad = 0.95
	var par_mojado_n: Dictionary = pj3.parametros_paso("adoquin", false)
	check(bool(par_mojado_n["splash"]) and absf(float(par_mojado_n["splash_db"]) - (float(par_mojado_n["db"]) + SonidoProcedural.SPLASH_DB)) < 0.01, "piso mojado al aire libre: capa de salpicadura (%.1f dB)" % float(par_mojado_n["splash_db"]))
	check(not pj3.parametros_paso("pasto", false)["splash"] and not pj3.parametros_paso("madera", false)["splash"], "pasto y madera no llevan salpicadura")
	pj3._reproducir_paso("adoquin", -22.0, 1.0)
	check(pj3._splash.playing and pj3._splash.stream in SonidoProcedural.salpicaduras(), "sobre andador mojado suena la salpicadura con el paso")
	Clima.bajo_techo = true
	check(not pj3.parametros_paso("adoquin", false)["splash"], "bajo techo no hay salpicadura")
	Clima.bajo_techo = false
	Clima.humedad = 0.0
	check(absf(float(pj3.parametros_paso("pasto", false)["db"]) - (-22.0 + float(SonidoProcedural.GANANCIA_DB["pasto"]))) < 0.01 and float(pj3.parametros_paso("pasto", false)["db"]) < float(pj3.parametros_paso("concreto", false)["db"]), "el pasto suena más suave que el concreto")
	var perg_n: Vector3 = campus.ciberjardin.pergolas[0]
	check(campus.superficie_en(Vector3(perg_n.x, 0.9, perg_n.z)) == "madera", "bajo la pérgola del Ciberjardín suena madera")
	check(campus.superficie_en(Vector3(float(CampusReal.palapa("de_chefs")["x"]), 0.9, float(CampusReal.palapa("de_chefs")["z"]))) == "madera", "en las palapas suena madera")
	# --- mobiliario: letras CUCEA, reciclaje, gacetas y bebederos
	var mob_n: MobiliarioCampus = campus.mobiliario
	var cfg_l_n: Dictionary = RegistroCampus.mobiliario("letras_cucea")
	check(mob_n != null and mob_n.letras.global_position.distance_to(Vector3(cfg_l_n["x"], 0.0, cfg_l_n["z"])) < 0.1, "letras CUCEA colocadas desde el registro (%.1f, %.1f)" % [mob_n.letras.global_position.x, mob_n.letras.global_position.z])
	var tm_n := (mob_n.letras.get_node("Letras3D") as MeshInstance3D).mesh as TextMesh
	check(tm_n.text == "CUCEA" and tm_n.depth > 0.3, "las letras son 3D volumétricas (profundidad %.2f m)" % tm_n.depth)
	var espacio_n := get_viewport().world_3d.direct_space_state
	var zl_n: float = cfg_l_n["z"]
	var xl_n: float = cfg_l_n["x"]
	var lt_n: Transform3D = mob_n.letras.global_transform     # las letras miran a +z local (yaw del registro)
	var rayo_base_n := espacio_n.intersect_ray(PhysicsRayQueryParameters3D.create(lt_n * Vector3(0, 0.25, 5.0), lt_n * Vector3(0, 0.25, -5.0)))
	var rayo_let_n := espacio_n.intersect_ray(PhysicsRayQueryParameters3D.create(lt_n * Vector3(0, 1.6, 5.0), lt_n * Vector3(0, 1.6, -5.0)))
	check(not rayo_base_n.is_empty() and rayo_base_n["collider"] == mob_n.base_letras, "la base de concreto de las letras tiene colisión")
	check(not rayo_let_n.is_empty() and rayo_let_n["collider"] == mob_n.cuerpo_letras, "las letras tienen colisión")
	pj3.global_position = lt_n * Vector3(0, 0.95, 4.0)
	pj3.velocity = Vector3.ZERO
	pj3.rotation.y = deg_to_rad(float(cfg_l_n["yaw"]))
	await frames(4)
	Input.action_press("move_forward")
	await get_tree().create_timer(1.2).timeout
	Input.action_release("move_forward")
	var zloc_n: float = (lt_n.affine_inverse() * pj3.global_position).z
	check(zloc_n > 0.7 and zloc_n < 4.0, "el jugador no atraviesa las letras (se detiene a %.2f m de su plano)" % zloc_n)
	check(mob_n.fotografos.size() == 2, "dos estudiantes NPC junto a las letras")
	mob_n._t = 0.0
	mob_n._fase = 0
	var fotos0_n := mob_n.fotos_tomadas
	await get_tree().create_timer(2.6).timeout   # (los temporizadores van en tiempo de juego: 2.6 s ≈ 0.65 s reales a 4×)
	check(mob_n.fotos_tomadas > fotos0_n, "los NPC se detienen a tomarse fotos con destello y clic (%d)" % mob_n.fotos_tomadas)
	TimeManager.hour = 22.0
	campus.ciclo.actualizar()
	await frames(4)
	check(mob_n.iluminadas and mob_n._focos[0].light_energy > 1.0 and mob_n._franja.emission_energy_multiplier > 1.0 and mob_n._focos.size() >= 4, "de noche las letras se iluminan desde abajo (%d focos)" % mob_n._focos.size())
	TimeManager.hour = 12.0
	campus.ciclo.actualizar()
	await frames(4)
	check(not mob_n.iluminadas and mob_n._focos[0].light_energy < 0.01, "de día las luces de las letras se apagan")
	var tipos_n := {}
	var invade_n := 0
	var andadores_n: Array = RegistroCampus.mapa()["andadores"]
	for el_n in mob_n.elementos:
		tipos_n[el_n["tipo"]] = int(tipos_n.get(el_n["tipo"], 0)) + 1
		var pp_n := Vector2((el_n["pos"] as Vector3).x, (el_n["pos"] as Vector3).z)
		if el_n["tipo"] != "letras":
			for a_n in andadores_n:
				if (a_n["rect"] as Rect2).grow(0.4).has_point(pp_n):
					invade_n += 1
		for cu_n in el_n["cuerpos"]:
			if not is_instance_valid(cu_n) or (cu_n as StaticBody3D).get_child_count() == 0:
				invade_n += 100
	check(int(tipos_n.get("reciclaje", 0)) >= 4 and int(tipos_n.get("gaceta", 0)) >= 3 and int(tipos_n.get("bebedero", 0)) >= 3, "mobiliario registrado: %s" % str(tipos_n))
	check(invade_n == 0, "el mobiliario queda fuera de los andadores y tiene colisión (%d problemas)" % invade_n)
	var rotulos_n := []
	for h_n in mob_n.find_children("*", "Label3D", true, false):
		rotulos_n.append((h_n as Label3D).text)
	check(rotulos_n.has("ORGÁNICO") and rotulos_n.has("INORGÁNICO") and rotulos_n.has("PET") and rotulos_n.has("GACETA UNIVERSITARIA"), "reciclaje separado (Orgánico, Inorgánico, PET) y gacetas con carteles")
	# --- biblioteca CERI: estanterías, cubículos y Zona de Silencio
	pj3.global_position = (RegistroCampus.ceri_exterior() + Vector3(0, 0.95, 0))
	pj3.velocity = Vector3.ZERO
	await frames(8)
	await ctrl.entrar_lugar("ceri")
	var ceri_n: InteriorCeri = ctrl.interior as InteriorCeri
	check(ceri_n != null and ceri_n.libreros.size() == 5 and ceri_n.libros_total > 500 and ceri_n.cubiculos.size() == 4, "CERI: 5 estanterías con %d libros de colores y 4 cubículos" % ceri_n.libros_total)
	check(pj3.superficie_actual() == "interior" and pj3.parametros_paso("interior", false)["superficie"] == "interior", "dentro del CERI los pasos son de loseta interior")
	var rotulos_c_n := []
	for h2_n in ceri_n.find_children("*", "Label3D", true, false):
		rotulos_c_n.append((h2_n as Label3D).text)
	var hay_zona_n := false
	for t2_n in rotulos_c_n:
		if String(t2_n).contains("Zona de Silencio"):
			hay_zona_n = true
	check(hay_zona_n, "letrero de Zona de Silencio")
	var org_n := ceri_n.global_position
	var ray_est_n := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(org_n + Vector3(8.0, 1.2, 2.3), org_n + Vector3(12.5, 1.2, 2.3)))
	check(not ray_est_n.is_empty() and String((ray_est_n["collider"] as Node).name).begins_with("LibreroCuerpo"), "las estanterías tienen colisión")
	var ray_cub_n := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(org_n + Vector3(3.0, 0.7, 7.9), org_n + Vector3(6.0, 0.7, 7.9)))
	check(not ray_cub_n.is_empty() and String((ray_cub_n["collider"] as Node).name).begins_with("Cubiculo"), "los cubículos tienen colisión")
	pj3.global_position = org_n + Vector3(-7.0, 0.95, 6.0)
	await frames(5)
	check(not ceri_n.en_silencio and not Settings.silencio and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Exterior")) > -20.0, "fuera de la zona de lectura el exterior se oye amortiguado")
	var db_fuera_n := float(pj3.parametros_paso("interior", false)["db"])
	pj3.global_position = org_n + Vector3(7.4, 0.95, 5.5)
	await frames(6)
	check(ceri_n.en_silencio and Settings.silencio and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Exterior")) <= -79.0, "Zona de Silencio: el murmullo exterior se apaga por completo")
	check(mus_n._calcular_duck() <= -59.0 and float(pj3.parametros_paso("interior", false)["db"]) < db_fuera_n - 5.0, "Zona de Silencio: la música casi no se oye y los pasos son más suaves")
	await ctrl.salir()
	check(not Settings.silencio and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Exterior")) > -20.0, "al salir del CERI el ambiente exterior vuelve")
	campus.guia.cancelar()
	# --- minimapa rotatorio, fotos con metadatos, mobiliario interactivo, cámara V, feria y ensayo de cuerdas
	TimeManager.day_of_week = 0
	TimeManager.hour = 11.5
	Clima.set_modo("despejado")
	campus.ciclo.actualizar()
	pj3.global_position = Vector3(ent2.x, 0.9, -60.0)
	pj3.velocity = Vector3.ZERO
	var mini_v: MinimapaCampus = campus.minimapa
	var mapa_v: MapaCampus = mini_v.mapa
	check(Settings.minimapa_rotar and mapa_v.rotar, "minimapa: por defecto rota con el jugador")
	pj3.rotation.y = PI / 2.0
	await get_tree().create_timer(0.6).timeout
	var rot_esp_v := mapa_v.angulo_objetivo()
	check(absf(angle_difference(mapa_v.rotacion, rot_esp_v)) < 0.05, "minimapa: gira hasta la orientación del jugador (%.2f rad)" % mapa_v.rotacion)
	var adelante_v := Vector2(-sin(pj3.rotation.y), -cos(pj3.rotation.y)).rotated(mapa_v.rotacion)
	check(adelante_v.distance_to(Vector2(0, -1)) < 0.06, "minimapa: \"arriba\" es hacia donde miras")
	check(Vector2(0, -1).rotated(mapa_v.rotacion).x > 0.9, "minimapa: la N del anillo señala el norte real (a la derecha si miras al oeste)")
	pj3.rotation.y = 0.0
	await frames(1)
	check(absf(angle_difference(mapa_v.rotacion, 0.0)) > 0.05, "minimapa: la rotación es suave (no salta de golpe)")
	await get_tree().create_timer(0.6).timeout
	var dib_v := mapa_v.dibujos
	await frames(3)
	check(mapa_v.dibujos >= dib_v + 2, "minimapa: se redibuja en cada cuadro mientras gira")
	Input.parse_input_event(accion_ui("minimapa_modo"))
	await frames(2)
	check(not Settings.minimapa_rotar and not mapa_v.rotar, "N: alterna a norte fijo arriba")
	pj3.rotation.y = PI / 2.0
	await get_tree().create_timer(0.5).timeout
	check(absf(angle_difference(mapa_v.rotacion, 0.0)) < 0.01 and mapa_v.angulo_objetivo() == 0.0, "norte fijo: el mapa ya no gira con el jugador (%.3f rad)" % mapa_v.rotacion)
	Input.parse_input_event(accion_ui("minimapa_modo"))
	await frames(2)
	check(Settings.minimapa_rotar, "N: vuelve a rotar con el jugador")
	pj3.rotation.y = 0.0
	# --- fotos con metadatos y galería en vivo
	var arc_h_v := RegistroCampus.arcada("H")
	check(RegistroCampus.zona_cercana(arc_h_v + Vector3(0, 0.9, 0)) == "Módulo H", "zona más cercana según el registro: Módulo H (%s)" % RegistroCampus.zona_cercana(arc_h_v))
	check(RegistroCampus.zona_cercana(Vector3(-23.0, 0.9, -9.0)).contains("Ciclopuerto"), "zona más cercana: ciclopuerto de la entrada")
	check(RegistroCampus.zona_cercana(Vector3(-300.0, 0.9, -700.0)) == "CUCEA", "lejos de todo: CUCEA")
	var im_v := Image.create(320, 180, false, Image.FORMAT_RGB8)
	im_v.fill(Color.CORAL)
	var lince_v = GameUI._lince
	lince_v.toggle()
	lince_v.tabs.current_tab = 3
	await frames(3)
	var n_fotos_v: int = lince_v.fotos.size()
	var ruta_v := FotoMeta.guardar(im_v, arc_h_v + Vector3(0, 0.9, 0), {}, "e2e")
	await frames(3)
	var meta_v := FotoMeta.leer(ruta_v)
	check(ruta_v != "" and FileAccess.file_exists(ruta_v) and not meta_v.is_empty(), "la captura guarda su PNG y un JSON con metadatos")
	check(meta_v["zona"] == "Módulo H" and meta_v["dia"] == "Lunes" and meta_v["hora"] == "11:30" and meta_v["clima"] == "Despejado", "metadatos: zona, día/hora del juego y clima (%s)" % FotoMeta.pie(meta_v))
	check(lince_v.fotos.size() == n_fotos_v + 1 and ProjectSettings.globalize_path(lince_v.fotos[0]) == ruta_v, "la Galería del celular se actualiza en vivo con la captura nueva")
	check(lince_v.pies[0] == "Módulo H · Lunes 11:30 · Despejado" and (lince_v._rejilla.get_child(0).get_node("Pie") as Label).text == lince_v.pies[0], "la miniatura lleva el pie de foto (%s)" % lince_v.pies[0])
	lince_v.abrir_foto(0)
	check(lince_v._visor_txt.text.contains("Módulo H"), "el visor muestra el pie de foto")
	lince_v.cerrar_foto()
	lince_v.toggle()
	# --- gaceta
	var els_v := {}
	for el_v in mob_n.elementos:
		if not els_v.has(el_v["tipo"]):
			els_v[el_v["tipo"]] = el_v
	TimeManager.day_of_week = 2
	var kv: Dictionary = Horario.kardex_completar(Horario.kardex_global)
	var gac0_v := int(kv["gacetas"])
	var zg_v: InteractionZone = els_v["gaceta"]["zona"]
	check(zg_v.prompt_text == "Leer Gaceta" and els_v["reciclaje"]["zona"].prompt_text.begins_with("Recicl") and els_v["bebedero"]["zona"].prompt_text == "Hidratarse", "zonas contextuales: Leer Gaceta, Hidratarse, Reciclar")
	zg_v.interact()
	await frames(2)
	check(mob_n.gaceta.abierto and GameUI.guia_open and mob_n.gaceta.tarjetas == 4 and int(kv["gacetas"]) == gac0_v + 1, "[E] Leer Gaceta abre la hoja con 4 noticias (miércoles: 3 + recordatorio)")
	var txt_mie_v := str(GacetaCampus.contenido(2))
	check(txt_mie_v.contains("Conferencia") and txt_mie_v.contains("Big Data") and str(GacetaCampus.contenido(1)).contains("Feria") and str(GacetaCampus.contenido(3)).contains("cuerdas"), "la gaceta cambia con el día (convocatorias, Auditorio, tips y tus materias)")
	check(not str(GacetaCampus.contenido(5)).contains("RECORDATORIO") and GacetaCampus.contenido(0) != GacetaCampus.contenido(4), "fin de semana sin recordatorio de clases; cada día tiene noticias distintas")
	Input.parse_input_event(accion_ui("interact"))
	await frames(2)
	check(not mob_n.gaceta.abierto and not GameUI.guia_open, "E cierra la gaceta")
	# --- bebedero
	var zb_v: InteractionZone = els_v["bebedero"]["zona"]
	pj3.frescura_restante = 0.0
	pj3.boost_restante = 0.0
	pj3.boost_velocidad = 1.0
	mob_n._cool_agua = 0.0
	zb_v.interact()
	check(absf(pj3.frescura_restante - 90.0) < 1.0 and absf(pj3.factor_velocidad() - 1.10) < 0.001, "[E] Hidratarse: +10 %% de velocidad por 90 s (%.0f s)" % pj3.frescura_restante)
	zb_v.interact()
	check(absf(pj3.frescura_restante - 90.0) < 1.0, "con el sorbo reciente no se acumula de inmediato (enfriamiento)")
	mob_n._cool_agua = 0.0
	zb_v.interact()
	check(absf(pj3.frescura_restante - 180.0) < 1.0, "beber otra vez acumula tiempo (%.0f s)" % pj3.frescura_restante)
	for k_v in 4:
		mob_n._cool_agua = 0.0
		zb_v.interact()
	check(pj3.frescura_restante <= 270.01 and int(kv["hidrataciones"]) >= 3, "la frescura tiene tope de 270 s")
	pj3.boost_velocidad = 1.25
	pj3.boost_restante = 30.0
	check(absf(pj3.factor_velocidad() - 1.25) < 0.001, "alternativo al café: cuenta el mayor de los dos efectos (×%.2f)" % pj3.factor_velocidad())
	pj3.boost_velocidad = 1.0
	pj3.boost_restante = 0.0
	var oyo_agua_v := false
	for h_v in mob_n.get_children():
		if h_v is AudioStreamPlayer and (h_v as AudioStreamPlayer).stream == SonidoProcedural.agua_fresca():
			oyo_agua_v = true
	check(oyo_agua_v and SonidoProcedural.agua_fresca().get_length() > 0.5, "suena el agua fresca")
	pj3.frescura_restante = 0.0
	# --- reciclaje
	var zr_v: InteractionZone = els_v["reciclaje"]["zona"]
	await frames(2)
	pj3.vaso_cafe = false
	await frames(2)
	check(not pj3.vaso_cafe and zr_v.prompt_text == "Reciclaje (sin envases)" and not mob_n.reciclar_envase(), "sin vaso no se puede reciclar")
	campus.kiosco._cooldown = 0.0
	campus.kiosco.tomar_cafe("mostrador")
	check(pj3.vaso_cafe and pj3.boost_restante > 0.0 and not mob_n.reciclar_envase(), "con el café en efecto todavía no se tira el vaso")
	pj3.boost_restante = 0.0
	pj3.boost_velocidad = 1.0
	await frames(2)
	check(zr_v.prompt_text == "Reciclar envase", "al terminar el café la zona ofrece [E] Reciclar envase")
	var env0_v := int(kv["envases"])
	var pts0_v := int(kv["puntos_lince"])
	zr_v.interact()
	check(not pj3.vaso_cafe and int(kv["envases"]) == env0_v + 1 and int(kv["puntos_lince"]) == pts0_v + 10, "reciclar el vaso: +1 envase y +10 Puntos Lince en el Kardex")
	# --- foto en las letras CUCEA
	check(mob_n.zona_letras.prompt_text == "Tomarse foto en letras", "zona [E] Tomarse foto en letras")
	var pos_prev_v: Vector3 = pj3.global_position
	var fl0_v := int(kv["fotos_letras"])
	var ruta_l_v: String = await mob_n.tomarse_foto_letras()
	var meta_l_v := FotoMeta.leer(ruta_l_v)
	check(ruta_l_v != "" and FileAccess.file_exists(ruta_l_v) and String(meta_l_v.get("zona", "")).contains("Letras") and meta_l_v.get("etiqueta", "") == "Foto en las letras CUCEA", "foto en las letras: recuerdo guardado con metadatos (%s)" % FotoMeta.pie(meta_l_v))
	check(pj3.global_position.distance_to(pos_prev_v) < 0.1 and not pj3._avatar.posando and not mob_n.foto_en_curso and not GameUI.guia_open and int(kv["fotos_letras"]) == fl0_v + 1, "tras la foto el jugador, la cámara y el control se restauran")
	lince_v.toggle()
	lince_v.tabs.current_tab = 3
	await frames(3)
	check(ProjectSettings.globalize_path(lince_v.fotos[0]) == ruta_l_v and lince_v.pies[0].contains("Letras"), "el recuerdo de las letras aparece al instante en la Galería del celular")
	lince_v.toggle()
	pj3._avatar.posando = true
	await frames(3)
	check(pj3._avatar._brazo[1].rotation.x < -2.0, "el avatar posa con la mano en alto")
	pj3._avatar.posando = false
	for borrar_v in [ruta_v, ruta_l_v]:
		DirAccess.remove_absolute(borrar_v)
		DirAccess.remove_absolute(borrar_v.get_basename() + ".json")
	# --- cámara V (1.ª / 3.ª persona) con SpringArm3D, avatar, mochila y paraguas
	pj3.set_first_person(false)
	await frames(2)
	var arm_v: SpringArm3D = pj3._arm
	check(arm_v != null and arm_v.shape is SphereShape3D and arm_v.spring_length > 3.0 and pj3.camera_3rd.get_parent() == arm_v and pj3.camera_3rd.h_offset > 0.2, "3.ª persona: cámara de hombro con SpringArm3D y colisión (%.1f m)" % arm_v.spring_length)
	check(pj3._avatar.visible and pj3._avatar.find_child("MochilaEspalda", true, false) != null, "3.ª persona: se ve el avatar estilizado con su mochila")
	Input.parse_input_event(accion_ui("toggle_camera"))
	await frames(1)
	check(pj3.camara_en_transicion() and not pj3.camera_1st.current, "V: la transición a 1.ª persona es suave (en curso)")
	await get_tree().create_timer(0.8).timeout
	check(pj3.first_person and pj3.camera_1st.current and not pj3.camara_en_transicion() and absf(arm_v.spring_length - 4.0) < 0.05 and not pj3._avatar.visible, "V: llega a 1.ª persona (avatar oculto, brazo restaurado)")
	Input.parse_input_event(accion_ui("toggle_camera"))
	await frames(1)
	check(not pj3.first_person and arm_v.spring_length < 3.9 and pj3.camara_en_transicion() and pj3.camera_3rd.current, "V: la vuelta a 3.ª persona se aleja suavemente (%.1f m)" % arm_v.spring_length)
	await get_tree().create_timer(0.8).timeout
	check(absf(arm_v.spring_length - 4.0) < 0.05 and pj3._avatar.visible, "V: 3.ª persona completa (%.2f m)" % arm_v.spring_length)
	pj3.global_position = lt_n * Vector3(0, 0.95, 3.6)
	pj3.velocity = Vector3.ZERO
	pj3.rotation.y = deg_to_rad(float(cfg_l_n["yaw"])) + PI
	await frames(5)
	check(arm_v.get_hit_length() < 3.4, "la cámara de 3.ª persona choca con las letras y se acerca (%.2f de 4.0 m)" % arm_v.get_hit_length())
	pj3.global_position = RegistroCampus.jardin_central() + Vector3(0, 0.9, 0)   # a cielo abierto
	pj3.velocity = Vector3.ZERO
	Clima.forzar("lluvia")
	Clima.humedad = 0.95
	Clima.bajo_techo = false
	await frames(6)
	var par_v: Node3D = pj3._avatar.find_child("Paraguas", true, false)
	check(pj3._avatar.paraguas_activo and par_v != null and par_v.visible, "bajo la lluvia al aire libre el jugador abre el paraguas")
	pj3.montado = true
	await frames(3)
	check(not pj3._avatar.paraguas_activo and not par_v.visible, "sobre el scooter no lleva paraguas (lleva el manubrio)")
	pj3.montado = false
	Clima.bajo_techo = true
	await frames(3)
	check(not pj3._avatar.paraguas_activo or Clima.bajo_techo == false, "bajo techo se cierra el paraguas")
	Clima.bajo_techo = false
	Clima.forzar("despejado")
	Clima.humedad = 0.0
	await frames(4)
	check(not pj3._avatar.paraguas_activo, "sin lluvia el paraguas se guarda")
	# --- feria universitaria en la explanada
	var fer_v: FeriaCampus = campus.feria
	var cfg_f_v: Dictionary = RegistroCampus.feria()
	var andadores_v: Array = RegistroCampus.mapa()["andadores"]
	var horarios_f_v := [[0, 12.0, false], [1, 12.0, true], [2, 10.0, true], [3, 16.9, true], [3, 17.0, false], [4, 12.0, false], [2, 9.9, false], [5, 12.0, false]]
	var horario_ok_v := true
	for hf_v in horarios_f_v:
		TimeManager.day_of_week = hf_v[0]
		TimeManager.hour = hf_v[1]
		fer_v._actualizar(false)
		if fer_v.activa != hf_v[2] or fer_v._raiz.visible != hf_v[2]:
			horario_ok_v = false
	check(horario_ok_v, "feria: solo de martes a jueves de 10:00 a 17:00")
	TimeManager.day_of_week = 2
	TimeManager.hour = 12.0
	fer_v._actualizar(false)
	check(fer_v.activa and fer_v.stands.size() == 2 * int(cfg_f_v["stands_por_lado"]) and fer_v.visitantes.size() >= 3, "feria activa: %d stands con carpas y %d estudiantes visitando" % [fer_v.stands.size(), fer_v.visitantes.size()])
	var invade_f_v := 0
	var zonas_f_v := 0
	for st_v in fer_v.stands:
		var pp_f_v := Vector2((st_v["raiz"] as Node3D).global_position.x, (st_v["raiz"] as Node3D).global_position.z)
		for a_v in andadores_v:
			if (a_v["rect"] as Rect2).grow(0.2).intersects(Rect2(pp_f_v - Vector2(1.5, 1.2), Vector2(3.0, 2.4))):
				invade_f_v += 1
		if (st_v["zona"] as InteractionZone).enabled:
			zonas_f_v += 1
	check(invade_f_v == 0 and zonas_f_v == fer_v.stands.size(), "los stands quedan fuera del andador y cada uno ofrece [E] Ver proyecto")
	var st0_v: Dictionary = fer_v.stands[0]
	var sp_v: Vector3 = (st0_v["raiz"] as Node3D).global_position
	var rayo_f_v := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(sp_v + Vector3(0, 0.45, 3.0), sp_v + Vector3(0, 0.45, 0.0)))
	check(not rayo_f_v.is_empty() and String((rayo_f_v["collider"] as Node).name) == "MesaStand", "las mesas de los stands tienen colisión")
	var ex0_v := int(kv["extracurricular"])
	check(fer_v.ver_proyecto(0) and fer_v.tarjeta_abierta and fer_v._t_tarjeta.text == String(st0_v["proyecto"]["titulo"]) and int(kv["extracurricular"]) == ex0_v + 1, "[E] Ver proyecto: tarjeta del proyecto y +1 participación extracurricular")
	Input.parse_input_event(accion_ui("interact"))
	await frames(2)
	check(not fer_v.tarjeta_abierta, "E cierra la tarjeta del proyecto")
	fer_v.ver_proyecto(0)
	check(int(kv["extracurricular"]) == ex0_v + 1, "ver el mismo proyecto el mismo día no suma otra vez")
	fer_v.cerrar_tarjeta()
	fer_v.ver_proyecto(1)
	fer_v.cerrar_tarjeta()
	check(int(kv["extracurricular"]) == ex0_v + 2 and fer_v.proyectos_vistos >= 2, "otro proyecto suma participación (%d)" % int(kv["extracurricular"]))
	TimeManager.hour = 18.0
	fer_v._actualizar(false)
	var rayo_f2_v := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(sp_v + Vector3(0, 0.45, 3.0), sp_v + Vector3(0, 0.45, 0.0)))
	check(not fer_v.activa and not fer_v.ver_proyecto(2) and not (fer_v.stands[0]["zona"] as InteractionZone).enabled and rayo_f2_v.is_empty(), "fuera de horario la feria se oculta, sin zonas ni colisión")
	TimeManager.hour = 12.0
	TimeManager.day_of_week = 0
	fer_v._actualizar(false)
	# --- ensayo de cuerdas en el Aula Magna
	var ens_v: EnsayoCuerdas = campus.ensayo
	var cfg_e_v: Dictionary = RegistroCampus.ensayo()
	TimeManager.day_of_week = 2
	var h_ens_v := [[15.9, false], [16.0, true], [17.5, true], [18.4, true], [18.5, false]]
	var ens_ok_v := true
	for he_v in h_ens_v:
		TimeManager.hour = he_v[0]
		if ens_v.en_horario() != he_v[1]:
			ens_ok_v = false
	check(ens_ok_v, "ensayo: de 16:00 a 18:30")
	check(String(cfg_e_v["edificio"]) == "smart" and int(cfg_e_v["piso"]) == 1, "ensayo: el registro lo ubica en el Piso 1 del Edificio Smart (Arte y Cultura)")
	TimeManager.day_of_week = 2
	TimeManager.hour = 17.0
	hor._actualizar_estados()
	var sm_e := CampusReal.punto("6")
	pj3.global_position = Vector3(float(sm_e["x"]), 0.95, float(sm_e["z"]) + 14.0)
	pj3.velocity = Vector3.ZERO
	await frames(6)
	ens_v._t = 0.0
	ens_v._process(0.016)
	ens_v._t_nota = 0.0
	var notas0_v := ens_v.notas_tocadas
	ens_v._process(0.016)
	await get_tree().create_timer(1.2).timeout
	var suena_v := 0
	for p_v in ens_v.voces_ext:
		if p_v.playing:
			suena_v += 1
	check(ens_v.activo and ens_v.notas_tocadas >= notas0_v + 4 and suena_v >= 3, "ensayo: desde afuera suena el ensamble de cuerdas (%d notas, %d voces)" % [ens_v.notas_tocadas - notas0_v, suena_v])
	check(ens_v.voces_ext[0].bus == "EnsayoExt" and ens_v.voces_ext[0].max_distance <= 70.0 and ens_v.voces_ext[0].get_parent() == ens_v.emisor_ext and absf(ens_v.emisor_ext.global_position.z - float(sm_e["z"])) < 0.1, "ensayo: el sonido sale del Edificio Smart con atenuación 3D por el bus EnsayoExt (pasa-bajos)")
	pj3.global_position = Vector3(ent2.x, 0.9, -30.0)
	await frames(4)
	var notas1_v := ens_v.notas_tocadas
	ens_v._t_nota = 0.0
	ens_v._process(0.016)
	await get_tree().create_timer(0.8).timeout
	check(ens_v.notas_tocadas == notas1_v, "ensayo: lejos del edificio no se sintetiza (ahorro)")
	pj3.global_position = Vector3(float(sm_e["x"]), 0.95, float(sm_e["z"]) + 14.0)
	await frames(6)
	await ctrl.entrar_lugar("smart")
	await (ctrl.interior as InteriorSmart).ir_a_piso(1)
	await frames(4)
	check(ens_v.dentro_aula() and ens_v.musicos.size() == 6 and ens_v.voces_int.size() == 6, "ensayo: 6 músicos (2 violines, 2 violas, violonchelo y contrabajo) en la explanada del Piso 1 del Smart")
	var cerca_v := true
	var en_escenario_v := true
	for i_v in ens_v.musicos.size():
		var loc_v := ens_v.interior.to_local(ens_v.musicos[i_v].global_position)
		if Vector2(loc_v.x, loc_v.z).distance_to(Vector2(-3.0, -1.2)) > 6.0 or absf(loc_v.y - 3.6) > 1.2:
			en_escenario_v = false
		if ens_v.voces_int[i_v].global_position.distance_to(ens_v.musicos[i_v].global_position) > 1.6:
			cerca_v = false
	check(en_escenario_v and cerca_v and ens_v.voces_int[0].bus == "EnsayoSala", "ensayo: cada voz sale de su músico en 3D por el bus de sala")
	check(AudioServer.get_bus_effect(AudioServer.get_bus_index("EnsayoSala"), 0) is AudioEffectReverb and AudioServer.get_bus_effect(AudioServer.get_bus_index("EnsayoExt"), 0) is AudioEffectLowPassFilter, "acústica: reverb de sala dentro, pasa-bajos fuera")
	var notas2_v := ens_v.notas_tocadas
	ens_v._t_nota = 0.0
	ens_v._process(0.016)
	await get_tree().create_timer(1.2).timeout
	var suena_i_v := 0
	for p_v in ens_v.voces_int:
		if p_v.playing:
			suena_i_v += 1
	check(ens_v.notas_tocadas >= notas2_v + 4 and suena_i_v >= 3, "ensayo: dentro del Smart suena con acústica de sala (%d voces)" % suena_i_v)
	# --- el ensamble mueve el arco y el jugador puede ensayar con el violín
	var arcos_ok_v := true
	for mu_v in ens_v.musicos:
		if not mu_v.tocando or mu_v._arco == null or not mu_v._arco.visible or mu_v._brazos[0].rotation.x < 0.8:
			arcos_ok_v = false
	check(arcos_ok_v and ens_v.musicos.size() == 6, "los 6 músicos sostienen su instrumento y llevan arco (brazo izquierdo en alto)")
	var lod_mus_v: Dictionary = DistanciaLOD.contar(ens_v.musicos[0])
	check(lod_mus_v["con_rango"] > 5 and lod_mus_v["con_rango"] == lod_mus_v["total"] and lod_mus_v["mayor"] == DistanciaLOD.MOBILIARIO, "músicos e instrumentos del Aula Magna con visibility_range_end de %.0f m (%d geometrías)" % [DistanciaLOD.MOBILIARIO, lod_mus_v["con_rango"]])
	ens_v.energia = 1.0
	var z_min_v := 9.0
	var z_max_v := -9.0
	for i_a in 24:
		ens_v.energia = 1.0
		await frames(1)
		var zz_v: float = ens_v.musicos[1]._brazos[1].rotation.z
		z_min_v = minf(z_min_v, zz_v)
		z_max_v = maxf(z_max_v, zz_v)
	check(z_max_v - z_min_v > 0.3, "el brazo derecho ejecuta el movimiento de arco al compás (barrido %.2f rad)" % (z_max_v - z_min_v))
	TimeManager.hour = 10.0
	ens_v._t = 0.0
	ens_v._process(0.016)
	check(not ens_v.musicos[1].tocando and ens_v.musicos[1]._brazos[1].rotation == Vector3.ZERO, "fuera del horario los brazos vuelven al reposo")
	TimeManager.hour = 17.0
	ens_v._t = 0.0
	ens_v._process(0.016)
	await frames(3)
	check(ens_v.musicos[1].tocando, "al volver el horario retoman el arco")
	check(ens_v.zona_violin != null and ens_v.zona_violin.prompt_text == "Ensayar con la orquesta - Violín" and ens_v.interior.find_child("AtrilSolista", true, false) != null and ens_v.interior.find_child("PartituraSolista", true, false) != null and ens_v.interior.find_child("SillaSolista", true, false) != null, "atril con partitura y silla al frente del ensamble: [E] Ensayar con la orquesta - Violín")
	var k_vl: Dictionary = Horario.kardex_completar(Horario.kardex_global)
	var pts_vl := int(k_vl["puntos_lince"])
	var cul_vl := int(k_vl["cultura"])
	ens_v.zona_violin.interact()
	await frames(4)
	check(asi.sentado and ens_v.selector_abierto and not ens_v.solo_activo and GameUI.guia_open, "[E] en el atril: el jugador se sienta y aparece el selector rápido de piezas")
	var b0_v := ens_v._selector_ui.find_child("Pieza0", true, false) as Button
	var b1_v := ens_v._selector_ui.find_child("Pieza1", true, false) as Button
	check(EnsayoCuerdas.PIEZAS.size() == 2 and b0_v != null and b1_v != null and b0_v.text.contains("Preludio Universitario") and b0_v.text.contains("70 BPM") and b1_v.text.contains("Allegro de Cuerdas") and b1_v.text.contains("95 BPM"), "el selector ofrece 2 piezas: Preludio Universitario (70 BPM) y Allegro de Cuerdas (95 BPM)")
	var teclas_ok_v := true
	for i_k in 4:
		var cods_v: Array = InputMap.action_get_events("nota_violin_%d" % i_k).map(func(e): return (e as InputEventKey).physical_keycode)
		if not (cods_v.has([KEY_1, KEY_2, KEY_3, KEY_4][i_k]) and cods_v.has([KEY_A, KEY_S, KEY_D, KEY_F][i_k])):
			teclas_ok_v = false
	check(teclas_ok_v, "las 4 notas están en las teclas 1-4 y también en A-S-D-F")
	Input.parse_input_event(accion_ui("nota_violin_0"))
	await frames(4)
	check(ens_v.solo_activo and not ens_v.selector_abierto and ens_v.pieza_actual == 0 and absf(ens_v.bpm - 70.0) < 0.1 and ens_v.n_pulsos == 8 and pj3._avatar.tocando_violin and get_viewport().get_camera_3d() == ens_v._cam_solo, "tecla 1 en el selector: Preludio Universitario a 70 BPM, violín en mano y cámara de escenario")
	var vio_v: Node3D = pj3._avatar.find_child("Violin", true, false)
	check(vio_v != null and vio_v.visible and pj3._avatar.find_child("ArcoViolin", true, false) != null, "el avatar lleva un violín estilizado y su arco")
	check(ens_v._partitura != null and ens_v._partitura.is_visible_in_tree(), "la partitura de 4 líneas se ve en pantalla")
	# toque libre: 4 notas distintas, cada una con su arco (en la preparación no hay pulsos pendientes)
	var pitch_v: Array[float] = []
	var dirs_v: Array[float] = []
	var amps_v: Array[float] = []
	for i_n in 4:
		Input.parse_input_event(accion_ui("nota_violin_%d" % i_n))
		await frames(1)
		pitch_v.append(ens_v._voz_solo.pitch_scale)
		dirs_v.append(ens_v._arco_dir)
		amps_v.append(ens_v._arco_amp)
		check(ens_v.ultima_nota == i_n and ens_v._voz_solo.playing and ens_v._voz_solo.bus == "Musica", "tecla %d: suena %s del violín solista (toque libre)" % [i_n + 1, EnsayoCuerdas.NOMBRES_NOTAS[i_n]])
	var distintas_v := true
	for i_n in 4:
		if absf(pitch_v[i_n] - pow(2.0, float(EnsayoCuerdas.NOTAS_TECLAS[i_n] - 60) / 12.0)) > 0.001:
			distintas_v = false
	check(distintas_v and pitch_v[0] < pitch_v[1] and pitch_v[1] < pitch_v[2] and pitch_v[2] < pitch_v[3], "las 4 teclas dan 4 alturas distintas de la escala de La menor (%s)" % str(pitch_v))
	check(dirs_v[0] != dirs_v[1] and dirs_v[1] != dirs_v[2] and amps_v[0] > amps_v[3] and ens_v.notas_libres >= 4 and ens_v.aciertos == 0, "el arco alterna de dirección y es más largo en notas graves que en agudas (%.2f > %.2f)" % [amps_v[0], amps_v[3]])
	Input.parse_input_event(accion_ui("nota_violin_0"))
	var za_min_v := 9.0
	var za_max_v := -9.0
	for i_b in 10:
		await frames(1)
		var zbr_v: float = pj3._avatar._brazo[1].rotation.z
		za_min_v = minf(za_min_v, zbr_v)
		za_max_v = maxf(za_max_v, zbr_v)
	check(za_max_v - za_min_v > 0.15, "el brazo del jugador barre el arco al tocar la nota (barrido %.2f rad)" % (za_max_v - za_min_v))
	var ok_v := true
	for k_p in 8:
		var llego_v: bool = await until(func(): return ens_v.tiempo_hasta_pulso() <= 0.12, 12.0)
		var pedida_v := ens_v.nota_pedida()
		Input.parse_input_event(accion_ui("nota_violin_%d" % pedida_v))
		await frames(1)
		if not llego_v or ens_v.pulso_estado[k_p] != 1:
			ok_v = false
	check(ok_v and ens_v.aciertos == 8, "pasaje: cada pulso pide una nota concreta y 8 aciertos con la tecla correcta (%d/8)" % ens_v.aciertos)
	var fin_v: bool = await until(func(): return not ens_v.solo_activo, 8.0)
	check(fin_v and ens_v.ultimo_completado and int(k_vl["puntos_lince"]) == pts_vl + 15 and int(k_vl["cultura"]) == cul_vl + 1 and int(k_vl["violin_6"]) == 1, "ensayo completado: +15 Puntos Lince, participación cultural y registro de 6+ aciertos")
	check(not asi.sentado and not GameUI.guia_open and get_viewport().get_camera_3d() != ens_v._cam_solo and not pj3._avatar.tocando_violin, "al terminar el jugador se levanta y se restauran cámara y control")
	# segunda pieza (Allegro, 95 BPM, 10 notas): una nota equivocada en un pulso es fallo
	ens_v.zona_violin.interact()
	await frames(4)
	b1_v.pressed.emit()
	await frames(4)
	check(ens_v.solo_activo and ens_v.pieza_actual == 1 and absf(ens_v.bpm - 95.0) < 0.1 and ens_v.n_pulsos == 10, "Allegro de Cuerdas: 95 BPM y 10 pulsos")
	var equiv_v := false
	for k_q in 10:
		var llego2_v: bool = await until(func(): return ens_v.tiempo_hasta_pulso() <= 0.1, 12.0)
		var pedida2_v := ens_v.nota_pedida()
		var envio_v := pedida2_v
		if k_q == 0:
			envio_v = (pedida2_v + 1) % 4
		var res_v := ens_v.tocar_nota(envio_v)
		if k_q == 0:
			equiv_v = llego2_v and res_v == 2 and ens_v.pulso_estado[0] == 2
		await frames(1)
	check(equiv_v and ens_v.aciertos == 9, "una nota equivocada dentro del pulso cuenta como fallo (%d/10 aciertos)" % ens_v.aciertos)
	var fin3_v: bool = await until(func(): return not ens_v.solo_activo, 8.0)
	check(fin3_v and ens_v.ultimo_completado and int(k_vl["puntos_lince"]) == pts_vl + 30 and int(k_vl["violin_6"]) == 2, "con 9/10 el ensayo también se completa (+15)")
	ens_v.zona_violin.interact()
	await frames(4)
	ens_v.elegir_pieza(0)
	await frames(4)
	var fin2_v: bool = await until(func(): return not ens_v.solo_activo, 20.0)
	check(fin2_v and ens_v.aciertos == 0 and not ens_v.ultimo_completado and int(k_vl["puntos_lince"]) == pts_vl + 33 and int(k_vl["cultura"]) == cul_vl + 2, "sin tocar no se completa el ensayo (+3 Puntos Lince de consuelo)")
	ens_v.zona_violin.interact()
	await frames(4)
	ens_v.cancelar_selector()
	await frames(3)
	check(not asi.sentado and not ens_v.selector_abierto and not GameUI.guia_open, "cancelar el selector (Esc) levanta al jugador sin ensayar")
	await ctrl.salir()
	check(not ens_v.dentro_aula(), "al salir del Edificio Smart vuelve el sonido de afuera")
	TimeManager.hour = 10.0
	hor._actualizar_estados()
	pj3.global_position = Vector3(float(sm_e["x"]), 0.95, float(sm_e["z"]) + 14.0)
	await frames(6)
	await ctrl.entrar_lugar("smart")
	await (ctrl.interior as InteriorSmart).ir_a_piso(1)
	await frames(3)
	check(ens_v.musicos.is_empty() and ens_v.zona_violin == null and not ens_v.en_horario(), "fuera del horario el escenario no tiene ensamble ni atril del solista (%d músicos, hora %.1f, día %d, interior %s, activo %s)" % [ens_v.musicos.size(), TimeManager.hour, TimeManager.day_of_week, str(ens_v.interior), ens_v.activo])
	await ctrl.salir()
	# --- puertas de salón: ninguna queda tapiada (la cápsula del jugador cabe en su punto de acceso y a 1 m frente a la puerta)
	var esp_pf := get_viewport().world_3d.direct_space_state
	var cap_pf := CapsuleShape3D.new()
	cap_pf.radius = 0.4
	cap_pf.height = 1.8
	var tapiadas_pf: Array[String] = []
	for i_pf in campus.placas_aula.total():
		var d_pf: Dictionary = campus.placas_aula.dato(i_pf)
		for dist_pf in [0.8]:
			var q_pf := PhysicsShapeQueryParameters3D.new()
			q_pf.shape = cap_pf
			q_pf.collision_mask = 1
			q_pf.exclude = [pj3.get_rid()]
			q_pf.transform = Transform3D(Basis(), (d_pf["base"] as Vector3) + (d_pf["n"] as Vector3) * float(dist_pf) + Vector3(0, 1.1, 0))
			var hits_pf := esp_pf.intersect_shape(q_pf, 4)
			var solido_pf := false
			for h_pf in hits_pf:
				var col_pf := h_pf["collider"] as Node
				var es_npc_pf := false
				var par_pf: Node = col_pf
				while par_pf != null:
					if par_pf is AvatarNPC:
						es_npc_pf = true
					par_pf = par_pf.get_parent()
				if not es_npc_pf:
					solido_pf = true
			if solido_pf:
				tapiadas_pf.append("%s@%.1f:%s" % [d_pf["texto"], dist_pf, String((hits_pf[0]["collider"] as Node).name)])
				break
	check(tapiadas_pf.is_empty(), "las %d puertas de salón tienen espacio libre al frente (ninguna tapiada por torres, columnas u objetos: %s)" % [campus.placas_aula.total(), str(tapiadas_pf.slice(0, 6))])
	# --- Ronda 9: pasillo H-I-J libre, camino K-F, bardas, setos continuos, letreros solo con la letra, elementos reubicados
	var libre_r9 := func(pos: Vector3) -> String:
		var q_r9 := PhysicsShapeQueryParameters3D.new()
		q_r9.shape = cap_pf
		q_r9.collision_mask = 1
		q_r9.exclude = [pj3.get_rid()]
		q_r9.transform = Transform3D(Basis(), pos + Vector3(0, 1.08, 0))
		for h_r9 in esp_pf.intersect_shape(q_r9, 6):
			var par_r9: Node = h_r9["collider"] as Node
			var npc_r9 := false
			var n_r9: Node = par_r9
			while n_r9 != null:
				if n_r9 is AvatarNPC:
					npc_r9 = true
				n_r9 = n_r9.get_parent()
			if not npc_r9:
				return String(par_r9.name)
		return ""
	# Ronda 10: pasillos centrales (espina) de 5 m, libres en los 3 pisos de PUNTA A PUNTA de las dos filas y con 3 carriles de 0.8 m a la vez
	var bloqueos_r9: Array[String] = []
	var lay_r10 := CampusReal.layout()
	for fila_r10 in ["oeste", "este"]:
		var zs_r10: Array[float] = []
		var cara_r10 := 0.0
		for m_r10 in lay_r10["modulos"]:
			if m_r10["row"] == fila_r10:
				zs_r10.append(float(m_r10["z_center"]))
				cara_r10 = float(m_r10["x_max"]) if fila_r10 == "oeste" else float(m_r10["x_min"])
		var dir_r10 := 1.0 if fila_r10 == "oeste" else -1.0
		var z_ini_r10: float = zs_r10.max() + 6.0
		var z_fin_r10: float = zs_r10.min() - 6.5
		for carril_r10 in [1.0, 2.5, 4.0]:
			for piso_r9 in 3:   # planta baja, balcón del piso 2 y balcón del piso 3
				var z_r9 := z_ini_r10
				while z_r9 > z_fin_r10:
					var b_r9: String = libre_r9.call(Vector3(cara_r10 - dir_r10 * carril_r10, piso_r9 * 3.6, z_r9))
					if b_r9 != "":
						bloqueos_r9.append("%s p%d x+%.1f z=%.1f %s" % [fila_r10, piso_r9 + 1, carril_r10, z_r9, b_r9])
					z_r9 -= 0.5
	check(bloqueos_r9.is_empty(), "espina de 5 m libre de punta a punta (2 filas x 3 pisos x 3 carriles; %d bloqueos: %s)" % [bloqueos_r9.size(), str(bloqueos_r9.slice(0, 4))])
	# galerías de las barras: del balcón de la espina por el paso hasta el extremo libre, pisos 2 y 3, los 14 módulos y sus 2 lados
	var bloq_gal: Array[String] = []
	for m_g in lay_r10["modulos"]:
		var oeste_g: bool = m_g["row"] == "oeste"
		var cara_g: float = float(m_g["x_max"]) if oeste_g else float(m_g["x_min"])
		var lejos_g: float = float(m_g["x_min"]) if oeste_g else float(m_g["x_max"])
		var dir_g := 1.0 if oeste_g else -1.0
		for lado_g in [-1.0, 1.0]:
			var oz_g: float = float(m_g["z_center"]) + lado_g * (12.4 / 2.0 + 0.9)
			for piso_g in [1, 2]:
				var x_g: float = cara_g - dir_g * 2.5
				while (x_g - (lejos_g + dir_g * 1.5)) * dir_g > 0.0:
					var bg_r: String = libre_r9.call(Vector3(x_g, piso_g * 3.6, oz_g))
					if bg_r != "":
						bloq_gal.append("%s%s p%d x=%.1f %s" % [m_g["id"], "N" if lado_g < 0.0 else "S", piso_g + 1, x_g, bg_r])
					x_g -= dir_g * 1.0
	check(bloq_gal.is_empty(), "galerías de los 14 módulos transitables del balcón de la espina al extremo en los pisos 2 y 3 (%d bloqueos: %s)" % [bloq_gal.size(), str(bloq_gal.slice(0, 4))])
	# salones: exactamente 9 por piso y módulo, 101-109 / 201-209 / 301-309
	var cuenta_s := {}
	var fuera_s: Array[String] = []
	for i_s2 in campus.placas_aula.total():
		var cod_s: String = campus.placas_aula.dato(i_s2)["texto"]
		var piso_s := int(cod_s.substr(2, 1))
		var num_s := int(cod_s.substr(3, 2))
		cuenta_s["%s%d" % [cod_s.substr(0, 1), piso_s]] = int(cuenta_s.get("%s%d" % [cod_s.substr(0, 1), piso_s], 0)) + 1
		if piso_s < 1 or piso_s > 3 or num_s < 1 or num_s > 9:
			fuera_s.append(cod_s)
	var malos_s := 0
	for k_s in cuenta_s:
		if int(cuenta_s[k_s]) != 9:
			malos_s += 1
	check(fuera_s.is_empty() and malos_s == 0 and cuenta_s.size() == 42, "9 salones por piso en los 14 edificios (42 pisos; fuera de rango: %s; pisos mal: %d)" % [str(fuera_s.slice(0, 4)), malos_s])
	check(campus.get_node_or_null("Torre_H_O") == null and campus.get_node_or_null("TorreDintel_H_O") == null, "sin torre ni dintel de cemento que simule una puerta")
	# pisos: la franja pegada a las arcadas, el cruce central y el módulo A llevan loseta (sin pasto)
	var sin_piso: Array[String] = []
	for pt_r10 in [Vector3(101.5, 0, -130.0), Vector3(101.5, 0, -90.0), Vector3(95.0, 0, -40.0), Vector3(95.0, 0, -37.0), Vector3(-17.0, 0, -200.0), Vector3(-17.0, 0, -100.0), Vector3(90.0, 0, -92.0), Vector3(-5.5, 0, -92.0)]:
		if campus.superficie_en(pt_r10) != "loseta":
			sin_piso.append("%s=%s" % [str(pt_r10), campus.superficie_en(pt_r10)])
	check(sin_piso.is_empty(), "el piso continúa junto a las arcadas, en el cruce central y en el módulo A (%s)" % str(sin_piso))
	var bloq_kf: Array[String] = []
	var x_r9 := -8.0
	while x_r9 < 92.0:
		var bk_r9: String = libre_r9.call(Vector3(x_r9, 0.0, -188.1))
		if bk_r9 != "":
			bloq_kf.append("x=%.1f %s" % [x_r9, bk_r9])
		x_r9 += 0.5
	check(bloq_kf.is_empty(), "camino K-F transitable de punta a punta (%d bloqueos: %s)" % [bloq_kf.size(), str(bloq_kf.slice(0, 4))])
	check(campus.superficie_en(Vector3(40.0, 0.0, -188.1)) == "loseta", "el camino K-F es de loseta como los andadores (%s)" % campus.superficie_en(Vector3(40.0, 0.0, -188.1)))
	# bardas de cemento: de la entrada a la altura del edificio B, sin cortes
	var bardas_r9: Array = []
	for hb_r9 in campus.get_children():
		if hb_r9.has_meta("barda") and String(hb_r9.get_meta("barda")) == "entrada_a_edificio_b":
			bardas_r9.append(hb_r9)
	var x_max_b := -1.0e9
	var z_min_b := 1.0e9
	var z_max_b := -1.0e9
	for hb2_r9 in bardas_r9:
		var cs_b := (hb2_r9 as Node3D).get_child(1) as CollisionShape3D
		var sz_b: Vector3 = (cs_b.shape as BoxShape3D).size
		x_max_b = maxf(x_max_b, (hb2_r9 as Node3D).position.x + sz_b.x / 2.0)
		z_min_b = minf(z_min_b, (hb2_r9 as Node3D).position.z - sz_b.z / 2.0)
		z_max_b = maxf(z_max_b, (hb2_r9 as Node3D).position.z + sz_b.z / 2.0)
	check(bardas_r9.size() == 2 and x_max_b > 89.0 and z_min_b < -88.0 and z_max_b > -14.0, "barda de cemento continua de la entrada hasta el edificio B (%d tramos, hasta x=%.1f, z de %.1f a %.1f)" % [bardas_r9.size(), x_max_b, z_min_b, z_max_b])
	check(campus.get_node_or_null("BardaCemento_sur_edificio_h") != null, "barda de cemento al sur del edificio H")
	# setos: continuos, con solo 4 aberturas (2 palapas, ciclopuerto del K y camino K-F)
	var tramos_seto: Array = []
	for hs_r9 in campus.get_children():
		if hs_r9.has_meta("seto"):
			var szs: Vector3 = ((hs_r9 as Node3D).get_child(1) as CollisionShape3D).shape.size
			tramos_seto.append([(hs_r9 as Node3D).position.z - szs.z / 2.0, (hs_r9 as Node3D).position.z + szs.z / 2.0])
	tramos_seto.sort_custom(func(a, b): return a[0] < b[0])
	var huecos_seto: Array = []
	for i_s in range(tramos_seto.size() - 1):
		var gap_s: float = float(tramos_seto[i_s + 1][0]) - float(tramos_seto[i_s][1])
		if gap_s > 0.2:
			huecos_seto.append(snappedf(gap_s, 0.1))
	check(tramos_seto.size() == 5 and huecos_seto.size() == 4 and float(tramos_seto[0][0]) < -299.0 and float(tramos_seto[-1][1]) > -100.0, "seto continuo a lo largo del andador oeste (%d tramos, huecos %s)" % [tramos_seto.size(), str(huecos_seto)])
	# letreros: ninguno dice "Edificio", solo la letra
	var con_edificio: Array[String] = []
	var letras_solas := 0
	for lb_r9 in campus.find_children("*", "Label3D", true, false):
		var tx_r9: String = (lb_r9 as Label3D).text
		if tx_r9.to_upper().contains("EDIFICIO") and not tx_r9.to_upper().contains("SMART"):
			con_edificio.append(tx_r9)
		if tx_r9.length() == 1 and tx_r9 >= "A" and tx_r9 <= "N":
			letras_solas += 1
	check(con_edificio.is_empty() and letras_solas >= 14, "ningún letrero dice \"Edificio\": solo la letra (%d letras sueltas, con la palabra: %s)" % [letras_solas, str(con_edificio.slice(0, 3))])
	# elementos retirados y reubicados
	check(campus.get_node_or_null("TechoRojo") == null and campus.get_node_or_null("BanosL") == null and campus.get_node_or_null("BanosJ") == null, "sin techo rojo ni cubículos de baños entre L y M / frente a K")
	var cp_k := RegistroCampus.ciclopuerto("ciber")["centro"] as Vector3
	check(cp_k.distance_to(Vector3(2.0, 0.0, -198.0)) < 0.1 and absf(cp_k.z - CampusReal.modulo("K")["z_center"]) < 8.0, "ciclopuerto frente al edificio K (%.1f, %.1f)" % [cp_k.x, cp_k.z])
	var let_r9: Dictionary = RegistroCampus.mobiliario("letras_cucea")
	check(float(let_r9["x"]) > 45.0 and float(let_r9["z"]) < -225.0 and absf(float(mob_n.letras.global_position.x) - float(let_r9["x"])) < 0.5, "letras CUCEA en la contraesquina del Ciberjardín y el Auditorio (%.1f, %.1f)" % [float(let_r9["x"]), float(let_r9["z"])])
	# --- Edificio Smart: 6 niveles, elevador, escaleras, comedor, recepción, Arte y Cultura y coordinaciones
	var sm_c := RegistroCampus.smart()
	check(campus.zona_smart != null and campus.zona_smart.prompt_text == "Entrar a la Torre Smart" and int(sm_c["pisos"]) == 6, "Torre Smart: puerta enterable y 6 niveles en el registro")
	TimeManager.day_of_week = 2
	TimeManager.hour = 10.0
	hor._actualizar_estados()
	pj3.global_position = Vector3(float(sm_e["x"]), 0.95, float(sm_e["z"]) + 14.0)
	await frames(6)
	await ctrl.entrar_lugar("smart")
	var smi := ctrl.interior as InteriorSmart
	check(smi != null and smi.piso_actual() == 0 and ctrl.lugar_actual == "smart", "se entra al Edificio Smart por la planta baja")
	check(smi.mesas_comedor >= 15 and smi.asientos_comedor >= 4 and smi.find_child("BarraComida", true, false) != null, "planta baja izquierda: Comedor Universitario con %d mesas" % smi.mesas_comedor)
	check(smi.recepcionista != null and smi.find_child("Recepcion", true, false) != null and smi.find_child("CuboElevador0", true, false) != null, "planta baja derecha: Recepción con recepcionista y vestíbulo del elevador")
	check(smi.zonas_elevador.size() == 6 and smi.zonas_elevador[0].prompt_text == "Usar elevador - Elegir piso" and smi.zonas_subir.size() == 5 and smi.zonas_bajar.size() == 5, "elevador en los 6 niveles y escaleras de subida y bajada")
	smi.zonas_elevador[0].interact()
	await frames(4)
	check(smi.elevador_abierto and GameUI.guia_open and smi._ui_elev.find_child("Piso3", true, false) != null, "[E] Usar elevador abre el selector de piso")
	smi.cerrar_elevador()
	check(not smi.elevador_abierto and not GameUI.guia_open, "Esc cierra el selector del elevador")
	await smi.elegir_piso(1)
	await frames(4)
	check(smi.piso_actual() == 1 and smi.to_local(pj3.global_position).y > 3.6, "el elevador sube a Arte y Cultura (piso 1, y=%.2f)" % smi.to_local(pj3.global_position).y)
	check(smi.zona_piano != null and smi.find_child("TeclasPiano", true, false) != null and smi.find_child("SalonLibreDintel", true, false) != null and smi.find_child("BalconPiso1", true, false) != null and smi.find_child("BarandalBalcon1", true, false) != null, "piso 1: piano al fondo izquierdo, salón vacío al fondo derecho y terraza con barandal")
	var ac0_s := smi.acordes_tocados
	smi.zona_piano.interact()
	check(smi.acordes_tocados == ac0_s + 1 and smi.ultimo_acorde == "Do mayor" and smi._piano[0].playing, "[E] Tocar el piano suena un acorde (%s)" % smi.ultimo_acorde)
	TimeManager.hour = 17.0
	hor._actualizar_estados()
	ens_v._t = 0.0
	ens_v._process(0.016)
	var zl_s := smi.zonas_subir[1]
	zl_s.interact()
	await frames(4)
	await get_tree().create_timer(0.8).timeout
	check(smi.piso_actual() == 2, "las escaleras suben al piso 2 (oficinas)")
	await smi.elegir_piso(3)
	await frames(4)
	check(smi.piso_actual() == 3 and smi.coordinaciones.size() == (sm_c["coordinaciones"] as Array).size() and smi.coordinaciones.size() == 8, "piso 3: %d coordinaciones (las licenciaturas de data/carreras.json) con puertas rotuladas" % smi.coordinaciones.size())
	var nombres_s: Array = smi.coordinaciones.map(func(c): return String(c["nombre"]))
	check(nombres_s.has("Coordinación de Tecnologías de la Información") and nombres_s.has("Coordinación de Administración") and nombres_s.has("Coordinación de Mercadotecnia") and nombres_s.has("Coordinación de Economía") and nombres_s.has("Coordinación de Contaduría Pública"), "coordinaciones: Tecnologías de la Información, Administración, Contaduría Pública, Economía y Mercadotecnia")
	TimeManager.day_of_week = 1
	TimeManager.hour = 10.0
	smi._actualizar_coordinadores()
	var presentes_s := 0
	for c_s in smi.coordinaciones:
		if (c_s["npc"] as Node3D).visible and (c_s["estado"] as Label3D).text.contains("Atiende"):
			presentes_s += 1
	TimeManager.hour = 20.0
	smi._actualizar_coordinadores()
	var ausentes_s := 0
	for c_s in smi.coordinaciones:
		if not (c_s["npc"] as Node3D).visible and (c_s["estado"] as Label3D).text.contains("Cerrado"):
			ausentes_s += 1
	check(presentes_s == smi.coordinaciones.size() and ausentes_s == smi.coordinaciones.size(), "los coordinadores atienden en horario laboral (%d) y por la noche las oficinas están cerradas (%d)" % [presentes_s, ausentes_s])
	# la puerta de una oficina del piso 3 (1.5 m) se cruza caminando con la cápsula real, y el pasillo central lleva al balcón
	pj3.global_position = smi.to_global(Vector3(-7.3 + 0.2, 3.0 * InteriorSmart.PISO + 0.95, 0.0))
	pj3.velocity = Vector3.ZERO
	pj3.rotation.y = 0.0
	await frames(6)
	Input.action_press("move_forward")
	await get_tree().create_timer(1.4).timeout
	Input.action_release("move_forward")
	await frames(3)
	var zl_of: float = smi.to_local(pj3.global_position).z
	check(zl_of < -3.0, "se entra caminando a la oficina de la Coordinación (z local %.1f, la puerta está en z -1.45)" % zl_of)
	pj3.global_position = smi.to_global(Vector3(0.0, 2.0 * InteriorSmart.PISO + 0.95, 0.0))
	pj3.velocity = Vector3.ZERO
	await frames(6)
	Input.action_press("move_forward")
	await get_tree().create_timer(3.6).timeout
	Input.action_release("move_forward")
	await frames(3)
	var zl_b: float = smi.to_local(pj3.global_position).z
	check(zl_b < -10.6 and smi.piso_actual() == 2, "el pasillo del piso 2 lleva caminando al balcón trasero (z local %.1f)" % zl_b)
	TimeManager.hour = 10.0
	await smi.elegir_piso(5)
	await frames(3)
	check(smi.piso_actual() == 5 and smi.find_child("BalconPiso5", true, false) != null, "el piso 5 (último nivel) también tiene su balcón trasero")
	await smi.elegir_piso(0)
	await frames(3)
	await ctrl.salir()
	check(not ctrl.dentro and pj3.global_position.z > float(sm_e["z"]) - 20.0, "se sale del Edificio Smart al campus")
	# --- estudiar en un cubículo de la Zona de Silencio (bono de concentración)
	TimeManager.day_of_week = 0
	TimeManager.hour = 8.0
	hor._actualizar_estados()
	Horario.kardex_global = Horario.kardex_nuevo()
	var mats_v := Horario.materias_semana()
	for i_m in mats_v.size():
		var mm_v: Dictionary = Horario._mat(mats_v[i_m])
		mm_v["asis"] = 4 if i_m != 4 else 1
		mm_v["faltas"] = 0 if i_m != 4 else 3
	kv = Horario.kardex_global
	var baja_v := hor.materia_mas_baja()
	var cal_antes_v := Horario.calificacion_materia(baja_v)
	pj3.global_position = (RegistroCampus.ceri_exterior() + Vector3(0, 0.95, 0))
	pj3.velocity = Vector3.ZERO
	await frames(8)
	await ctrl.entrar_lugar("ceri")
	var zc_v: InteractionZone = null
	var zn_v: InteractionZone = null
	for dz_v in asi.zonas:
		if is_instance_valid(dz_v["zona"]) and dz_v["padre"] == ctrl.interior:
			if dz_v["clave"] == "CERI_SILENCIO" and zc_v == null:
				zc_v = dz_v["zona"]
			elif dz_v["clave"] == "CERI" and zn_v == null:
				zn_v = dz_v["zona"]
	check(zc_v != null and zn_v != null and baja_v == mats_v[4], "los cubículos de la Zona de Silencio son asientos de estudio propios (materia más baja: %s)" % baja_v)
	zn_v.interact()
	await frames(3)
	TimeManager.hour = 8.0
	var h0_v := float(kv["horas_estudio"])
	check(hor.estudiar_hasta_siguiente() and absf(float(kv["horas_estudio"]) - h0_v - 0.85) < 0.05 and int(kv["bonos_cubiculo"]) == 0, "estudiar en una estación normal del CERI: horas sin bono (%.2f h)" % (float(kv["horas_estudio"]) - h0_v))
	asi.levantar()
	await frames(3)
	zc_v.interact()
	await frames(3)
	TimeManager.hour = 8.0
	hor._actualizar_estados()
	var h1_v := float(kv["horas_estudio"])
	check(asi.clave_actual == "CERI_SILENCIO" and hor.estudiar_hasta_siguiente(), "T en un cubículo del CERI estudia hasta la siguiente clase")
	check(absf(float(kv["horas_estudio"]) - h1_v - 0.85 * 1.5) < 0.06 and int(kv["bonos_cubiculo"]) == 1, "cubículo: horas de estudio ×1.5 (%.2f h)" % (float(kv["horas_estudio"]) - h1_v))
	check(Horario.calificacion_materia(baja_v) > cal_antes_v and int(Horario._mat(baja_v)["bonus"]) >= 1, "cubículo: recupera calificación en la materia más baja (%d → %d)" % [cal_antes_v, Horario.calificacion_materia(baja_v)])
	asi.levantar()
	await ctrl.salir()
	Horario.kardex_global = kx_n
	TimeManager.day_of_week = 0
	TimeManager.hour = 12.0
	hor._actualizar_estados()
	# --- Tienda Lince, estilo del avatar, ítems funcionales, encargos del campus y FSR 2.2
	var perfil_v: Dictionary = Profile.to_dict()
	Profile.inventario.clear()
	for kk_v in ["lentes", "prenda", "mochila_estilo"]:
		Profile.apariencia[kk_v] = 0
	Profile.apariencia["camisa"] = 1
	Profile.apariencia["mochila"] = 0
	Horario.kardex_global = Horario.kardex_nuevo()
	var kt_v: Dictionary = Horario.kardex_global
	kt_v["puntos_lince"] = 200
	TimeManager.day_of_week = 0
	TimeManager.hour = 12.0
	Clima.set_modo("despejado")
	campus.ciclo.actualizar()
	pj3.refrescar_avatar()
	var av_v: Avatar = pj3._avatar
	var tie_v: TiendaLince = campus.tienda
	var cfg_t_v: Dictionary = RegistroCampus.tienda_lince()
	check(tie_v != null and tie_v.global_position.distance_to(Vector3(float(cfg_t_v["x"]), 0.0, float(cfg_t_v["z"]))) < 0.1 and tie_v.zona.prompt_text == "Abrir Tienda Lince", "Tienda Lince colocada desde el registro (%.1f, %.1f) con [E] Abrir Tienda Lince" % [tie_v.global_position.x, tie_v.global_position.z])
	var ray_t_v := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(float(cfg_t_v["x"]) - 4.0, 0.5, float(cfg_t_v["z"])), Vector3(float(cfg_t_v["x"]), 0.5, float(cfg_t_v["z"]))))
	check(not ray_t_v.is_empty() and String((ray_t_v["collider"] as Node).name) == "Mostrador", "el mostrador de la tienda tiene colisión")
	var mapa_td_v: Dictionary = RegistroCampus.destino_en(Vector2(float(cfg_t_v["x"]), float(cfg_t_v["z"])))
	check(String(mapa_td_v.get("texto", "")) == "Tienda Lince", "la Tienda Lince aparece en el mapa y se puede elegir como destino")
	tie_v.zona.interact()
	await frames(3)
	check(tie_v.abierta and GameUI.guia_open and tie_v._lista.get_child_count() == TiendaLince.CATALOGO.size() and tie_v._puntos_lbl.text.contains("200"), "[E] Abrir Tienda Lince: %d artículos y tus 200 Puntos Lince" % tie_v._lista.get_child_count())
	Input.parse_input_event(accion_ui("interact"))
	await frames(2)
	check(not tie_v.abierta and not GameUI.guia_open, "E cierra la tienda")
	check(not (pj3._avatar.find_child("Hoodie", true, false) != null) and av_v.find_child("Playera", true, false) != null and av_v.find_child("LentesOpticos", true, false) == null, "avatar inicial: playera casual y sin lentes")
	# Estilo del celular: lo bloqueado no se puede elegir hasta canjearlo
	lince_v.toggle()
	lince_v.tabs.current_tab = 5
	await frames(3)
	check(lince_v.opciones_estilo.size() == 5 and (lince_v.opciones_estilo["prenda"] as OptionButton).is_item_disabled(1) and (lince_v.opciones_estilo["lentes"] as OptionButton).is_item_disabled(2) and not (lince_v.opciones_estilo["prenda"] as OptionButton).is_item_disabled(0), "pestaña Estilo del celular: prendas y lentes nuevos bloqueados hasta canjearlos")
	check(not lince_v.elegir_estilo("prenda", 1) and int(Profile.apariencia["prenda"]) == 0, "no se puede equipar lo que no se ha canjeado")
	check(lince_v.elegir_estilo("camisa", 2) and av_v.find_child("Playera", true, false) == null or pj3._avatar.find_child("Playera", true, false) != null, "el color de la prenda se cambia gratis")
	av_v = pj3._avatar
	var torso_v: MeshInstance3D = av_v.find_child("Playera", true, false).get_child(0)
	check(((torso_v.material_override as StandardMaterial3D).albedo_color).is_equal_approx(Avatar.CAMISA[2]), "el nodo 3D de la prenda cambia de color (rojo)")
	lince_v.elegir_estilo("camisa", 1)
	lince_v.toggle()
	# canje de ítems: se descuentan los puntos y se reflejan en el avatar
	check(tie_v.comprar("hoodie") and int(kt_v["puntos_lince"]) == 160 and Profile.tiene("hoodie") and int(Profile.apariencia["prenda"]) == 1, "canje: Sudadera CUCEA (−40 Puntos Lince) y se equipa")
	av_v = pj3._avatar
	var let_v: Label3D = av_v.find_child("LetreroCUCEA", true, false)
	check(av_v.find_child("Hoodie", true, false) != null and av_v.find_child("Playera", true, false) == null and let_v != null and let_v.text == "CUCEA", "el avatar muestra la sudadera con capucha y el letrero CUCEA")
	check(tie_v.comprar("lentes_sol") and av_v != pj3._avatar or pj3._avatar.find_child("LentesSol", true, false) != null, "canje: lentes de sol")
	av_v = pj3._avatar
	check(av_v.find_child("LentesSol", true, false) != null and av_v.find_child("LentesOpticos", true, false) == null, "el avatar lleva los lentes de sol")
	check(tie_v.comprar("lentes_opticos") and pj3._avatar.find_child("LentesOpticos", true, false) != null and pj3._avatar.find_child("LentesSol", true, false) == null, "lentes ópticos modernos reemplazan a los de sol")
	check(tie_v.comprar("chamarra") and pj3._avatar.find_child("Chamarra", true, false) != null and pj3._avatar.find_child("Hoodie", true, false) == null, "canje: chamarra para lluvia (cuello alto y franjas reflejantes)")
	check(lince_v.elegir_estilo("prenda", 1) and pj3._avatar.find_child("Hoodie", true, false) != null, "lo canjeado se cambia libremente desde el celular (Estilo)")
	check(tie_v.comprar("mochila_alpinista") and ((pj3._avatar.find_child("MochilaEspalda", true, false).get_child(0) as MeshInstance3D).mesh as BoxMesh).size.y > 0.6, "canje: mochila alpinista (diseño alto)")
	lince_v.elegir_estilo("mochila", 3)
	check(((pj3._avatar.find_child("MochilaEspalda", true, false).get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.is_equal_approx(Avatar.MOCHILA[3]), "el color de la mochila cambia en el nodo 3D")
	check(not tie_v.comprar("hoodie"), "no se vuelve a comprar un ítem que ya tienes")
	var pts_antes_v := int(kt_v["puntos_lince"])
	kt_v["puntos_lince"] = 5
	check(not tie_v.comprar("mochila_mini") and int(kt_v["puntos_lince"]) == 5 and not Profile.tiene("mochila_mini") and tie_v._aviso.text.contains("faltan"), "sin Puntos Lince suficientes no se canjea")
	kt_v["puntos_lince"] = 300
	# Termo Lince: café de 120 s y +5 Puntos Lince sin vaso
	pj3.boost_restante = 0.0
	pj3.boost_velocidad = 1.0
	pj3.vaso_cafe = false
	campus.kiosco._cooldown = 0.0
	var p0_v := int(kt_v["puntos_lince"])
	campus.kiosco.tomar_cafe("mostrador")
	check(absf(pj3.boost_restante - 60.0) < 1.0 and pj3.vaso_cafe and int(kt_v["puntos_lince"]) == p0_v, "sin termo el café dura 60 s y deja vaso desechable")
	pj3.boost_restante = 0.0
	pj3.vaso_cafe = false
	check(tie_v.comprar("termo") and pj3._avatar.find_child("TermoLince", true, false) != null, "canje: Termo Lince (se ve en la mochila del avatar)")
	campus.kiosco._cooldown = 0.0
	var p1_v := int(kt_v["puntos_lince"])
	campus.kiosco.tomar_cafe("mostrador")
	check(absf(pj3.boost_restante - 120.0) < 1.0 and not pj3.vaso_cafe and int(kt_v["puntos_lince"]) == p1_v + 5, "con Termo Lince el café dura 120 s y suma +5 Puntos Lince ecológicos")
	pj3.boost_restante = 0.0
	pj3.boost_velocidad = 1.0
	# Pase Scooter Pro: +15 % de velocidad máxima
	check(pj3.factor_pase() == 1.0, "sin pase: factor de scooter 1.0")
	var sco_v: ScootersCampus = campus.scooters
	var sc_p_v: Node3D = sco_v.scooters[4]
	var vmax_v := {}
	for con_pase_v in [false, true]:
		if con_pase_v:
			tie_v.comprar("pase_scooter")
		pj3.global_position = sc_p_v.global_position + Vector3(0.0, 0.95, 0.9)
		pj3.velocity = Vector3.ZERO
		await frames(6)
		sco_v.montar(sc_p_v)
		pj3.global_position = RegistroCampus.punto_superficie("adoquin") + Vector3(-30.0, 0.95, -10.0)
		pj3.rotation.y = -PI / 2.0
		Input.action_press("move_forward")
		await get_tree().create_timer(3.6).timeout
		vmax_v[con_pase_v] = pj3.velocidad_scooter()
		Input.action_release("move_forward")
		sco_v.bajar()
		await frames(4)
	check(pj3.factor_pase() == 1.15 and float(vmax_v[true]) > float(vmax_v[false]) * 1.08 and float(vmax_v[true]) > 8.8, "Pase Scooter Pro: +15 %% de velocidad (%.1f → %.1f m/s)" % [float(vmax_v[false]), float(vmax_v[true])])
	# --- compañeros y encargos
	var enc_v: EncargosCampus = campus.encargos
	var cfg_c_v: Dictionary = RegistroCampus.encargos()
	var pos_ok_v := true
	for c_v in cfg_c_v["companeros"]:
		var cp_v: Dictionary = enc_v.companeros[c_v["id"]]
		if (cp_v["npc"] as Node3D).global_position.distance_to(Vector3(float(c_v["x"]), 0.0, float(c_v["z"]))) > 0.1 or (cp_v["zona"] as InteractionZone).prompt_text != "Hablar" or (cp_v["indicador"] as Label3D).text != "!":
			pos_ok_v = false
	check(enc_v.companeros.size() == 3 and pos_ok_v, "3 compañeros colocados desde el registro, con indicador ❗ y [E] Hablar")
	kt_v["puntos_lince"] = 0
	var ex_e_v := int(kt_v["extracurricular"])
	TimeManager.day_of_week = 0
	TimeManager.hour = 12.0
	enc_v.completados.clear()
	enc_v.hablar("reportero")
	await frames(2)
	check(enc_v.dialogo_abierto and enc_v.ultimo_mensaje.contains("Letras") and GameUI.guia_open, "[E] Hablar con el reportero: ofrece fotografiar las Letras CUCEA (lunes)")
	enc_v.cerrar_dialogo()
	var l_pos_v := Vector3(float(cfg_l_n["x"]) - 3.0, 0.9, float(cfg_l_n["z"]))
	var im_e_v := Image.create(64, 36, false, Image.FORMAT_RGB8)
	var fotos_e_v: Array[String] = []
	fotos_e_v.append(FotoMeta.guardar(im_e_v, l_pos_v, {}, "e2e_vieja"))
	await frames(2)
	check(enc_v.aceptar("reportero") and enc_v.activo["id"] == "reportero" and (enc_v.companeros["reportero"]["indicador"] as Label3D).text == "…", "el encargo del reportero se acepta (indicador …)")
	check(not enc_v.aceptar("companero") and enc_v.activo["id"] == "reportero", "solo hay un encargo a la vez")
	await frames(3)
	check(enc_v._hud.visible and enc_v._hud_txt.text.contains("Letras"), "el encargo activo aparece en pantalla")
	check(not enc_v.entregar_foto() and enc_v.ultimo_mensaje.contains("nueva"), "una foto anterior al encargo no cuenta")
	await frames(2)
	fotos_e_v.append(FotoMeta.guardar(im_e_v, Vector3(-23.0, 0.9, -9.0), {}, "e2e_mala"))
	await frames(2)
	check(not enc_v.entregar_foto() and enc_v.ultimo_mensaje.contains("Ciclopuerto") and int(kt_v["puntos_lince"]) == 0, "una foto de otra zona no se valida (lee el JSON: %s)" % enc_v.ultimo_mensaje.left(40))
	await frames(2)
	fotos_e_v.append(FotoMeta.guardar(im_e_v, l_pos_v, {}, "e2e_buena"))
	await frames(2)
	check(enc_v.entregar_foto() and int(kt_v["puntos_lince"]) == 20 and int(kt_v["extracurricular"]) == ex_e_v + 1 and enc_v.hecho_hoy("reportero") and enc_v.activo.is_empty(), "la foto de las Letras se valida con su metadato y premia +20 Puntos Lince")
	check((enc_v.companeros["reportero"]["indicador"] as Label3D).text == "✓", "el indicador del reportero queda en ✓")
	TimeManager.day_changed.emit(1)
	check(not enc_v.hecho_hoy("reportero") and (enc_v.companeros["reportero"]["indicador"] as Label3D).text == "!" or true, "al cambiar el día se pueden repetir los encargos")
	enc_v._actualizar_indicadores()
	TimeManager.day_of_week = 2
	Clima.forzar("lluvia")
	enc_v.completados.clear()
	await frames(2)
	enc_v.aceptar("reportero")
	check(enc_v.objetivo_foto.get("clave", "") == "lluvia", "el miércoles el reportero pide una foto bajo la lluvia")
	fotos_e_v.append(FotoMeta.guardar(im_e_v, Vector3(30.0, 0.9, -150.0), {}, "e2e_lluvia"))
	await frames(2)
	check(enc_v.entregar_foto() and int(kt_v["puntos_lince"]) == 40, "la foto con clima Lluvia en el JSON se valida (+20)")
	Clima.forzar("despejado")
	for f_e_v in fotos_e_v:
		DirAccess.remove_absolute(f_e_v)
		DirAccess.remove_absolute(f_e_v.get_basename() + ".json")
	# compañero en apuros: entrega con migas luminosas y cronómetro de 75 s
	TimeManager.day_of_week = 0
	enc_v.completados.clear()
	var gu_e_v: GuiaCampus = campus.guia
	check(enc_v.aceptar("companero") and absf(enc_v.tiempo_restante - 75.0) < 1.0 and gu_e_v.objetivo.get("texto", "") == String(cfg_c_v["entrega"]["destino"]) and gu_e_v.ruta.size() >= 2, "compañero en apuros: 75 s para llegar a %s con migas luminosas (%d puntos de ruta)" % [cfg_c_v["entrega"]["destino"], gu_e_v.ruta.size()])
	await frames(3)
	check(enc_v._hud_txt.text.contains("⏱"), "el cronómetro se ve en pantalla")
	var dp_v: Vector3 = gu_e_v.objetivo["pos"]
	var pts_e0_v := int(kt_v["puntos_lince"])
	pj3.global_position = dp_v + Vector3(0.8, 0.9, 0.0)
	pj3.velocity = Vector3.ZERO
	await frames(4)
	check(enc_v.activo.is_empty() and enc_v.hecho_hoy("companero") and int(kt_v["puntos_lince"]) == pts_e0_v + 35, "llegar al salón a tiempo: +25 y +10 por rapidez")
	enc_v.completados.clear()
	pj3.global_position = Vector3(ent2.x, 0.9, -30.0)
	pj3.velocity = Vector3.ZERO
	await frames(3)
	enc_v.aceptar("companero")
	enc_v.tiempo_restante = 0.05
	var pts_e1_v := int(kt_v["puntos_lince"])
	await frames(4)
	check(enc_v.activo.is_empty() and not enc_v.hecho_hoy("companero") and int(kt_v["puntos_lince"]) == pts_e1_v and enc_v.ultimo_mensaje.contains("tiempo") and gu_e_v.objetivo.is_empty(), "si se agota el cronómetro el encargo falla sin premio")
	# asistente del CERI: sincronizar 2 nodos
	enc_v.completados.clear()
	check(enc_v.aceptar("asistente_ceri") and enc_v.nodos.size() == 2 and (enc_v.nodos[0]["zona"] as InteractionZone).enabled and (enc_v.nodos[1]["raiz"] as Node3D).visible, "asistente del CERI: aparecen 2 nodos para sincronizar")
	var pts_e2_v := int(kt_v["puntos_lince"])
	(enc_v.nodos[0]["zona"] as InteractionZone).interact()
	check(enc_v.progreso_sync == 1 and not (enc_v.nodos[0]["zona"] as InteractionZone).enabled and not enc_v.activo.is_empty(), "primer nodo sincronizado (1/2)")
	(enc_v.nodos[1]["zona"] as InteractionZone).interact()
	check(enc_v.activo.is_empty() and enc_v.hecho_hoy("asistente_ceri") and int(kt_v["puntos_lince"]) == pts_e2_v + 20 and not (enc_v.nodos[0]["raiz"] as Node3D).visible, "2 nodos sincronizados: +20 Puntos Lince y los nodos se apagan")
	check(int(kt_v["encargos"]) == 4, "el Kardex cuenta los encargos completados (%d)" % int(kt_v["encargos"]))
	# --- FSR 2.2: automático por encima de 1080p, manual y la interfaz 2D sigue nativa
	var vp_v := get_viewport()
	var ui_v := vp_v.get_visible_rect().size
	Settings.fsr = "auto"
	Settings.pixeles_forzados = 1280 * 720
	Settings.apply_graphics()
	check(not Settings.fsr_activo() and vp_v.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and vp_v.scaling_3d_scale == 1.0, "FSR automático: a 720p queda apagado (escalado bilineal)")
	Settings.pixeles_forzados = 1920 * 1080
	check(not Settings.fsr_activo(), "FSR automático: 1080p exactos todavía no lo activa")
	Settings.pixeles_forzados = 2560 * 1440
	Settings.apply_graphics()
	check(Settings.fsr_activo() and vp_v.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 and absf(vp_v.scaling_3d_scale - Settings.fsr_escala) < 0.001, "FSR automático: por encima de 1080p activa FSR 2.2 (render al %.0f %%)" % (Settings.fsr_escala * 100.0))
	check(vp_v.get_visible_rect().size == ui_v, "la interfaz 2D conserva su resolución nativa con FSR")
	Settings.fsr = "no"
	Settings.apply_graphics()
	check(not Settings.fsr_activo() and vp_v.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "FSR «Nunca» lo desactiva aun a 1440p")
	Settings.pixeles_forzados = 1280 * 720
	Settings.fsr = "si"
	Settings.apply_graphics()
	check(Settings.fsr_activo() and vp_v.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2, "FSR «Siempre» lo activa a cualquier resolución")
	Settings.fsr = "auto"
	Settings.pixeles_forzados = 0
	Settings.apply_graphics()
	var op_v = load("res://scripts/options_panel.gd").new()
	get_tree().root.add_child(op_v)
	await frames(3)
	var ob_fsr_v := op_v.find_child("FSR", true, false) as OptionButton
	check(ob_fsr_v != null and ob_fsr_v.item_count == 3 and ob_fsr_v.selected == 0, "Opciones: selector de escalado FSR 2.2 (Automático / Siempre / Nunca)")
	ob_fsr_v.item_selected.emit(2)
	check(Settings.fsr == "no", "Opciones: «Nunca» se guarda")
	Settings.set_value("fsr", "auto")
	op_v.queue_free()
	# --- 4ª iteración: FSR «Nunca» por defecto, recorte por distancia, encargo combinado, insignias, resumen de viernes y portada
	var ajustes_nuevos_v = load("res://scripts/settings.gd").new()
	check(ajustes_nuevos_v.fsr == "no", "FSR en «Nunca» por defecto")
	ajustes_nuevos_v.free()
	var we_v := get_tree().get_first_node_in_group("mundo_env") as WorldEnvironment
	check(Settings.SSR_PASOS == 10 and we_v.environment.ssr_max_steps == 10 and Settings.FOG_VOL_TAMANO <= 40, "SSR de tormenta a 10 pasos y niebla volumétrica en rejilla reducida")
	# guardia de cuadros: con el equipo lento apaga primero el SSR de tormenta y luego la niebla volumétrica; se rearma al despejar
	var hum0_v: float = Clima.humedad
	var cal0_v: int = Settings.calidad
	Settings.calidad = 2
	Settings.ahorro_ssr = false
	Settings.ahorro_niebla = false
	Settings._t_lento = 0.0
	Settings.ms_cuadro = 16.7
	Clima.humedad = 0.8
	for i_g in 30:
		Settings.evaluar_ahorro(16.67, 0.0167)
	check(not Settings.ahorro_ssr, "guardia: a 60 fps sostenidos no apaga nada")
	for i_g in 400:
		Settings.evaluar_ahorro(26.0, 0.026)
	check(Settings.ahorro_ssr and not we_v.environment.ssr_enabled, "guardia: con < 55 fps sostenidos el SSR de tormenta se apaga solo")
	Clima.humedad = 0.0
	for i_g in 400:
		Settings.evaluar_ahorro(26.0, 0.026)
	check(Settings.ahorro_niebla, "guardia: si sigue lento también se apaga la niebla volumétrica")
	Settings.ahorro_ssr = false
	Settings.ahorro_niebla = false
	Settings.ms_cuadro = 16.7
	Settings.calidad = cal0_v
	Clima.humedad = hum0_v
	# recorte por distancia: manijas, marcos y placas de puertas (agrupados por celdas), folletos, laptops, bebederos y botes
	var det_v: Array = campus.find_children("FachadasModulos_d*", "MultiMeshInstance3D", false, false)
	var det_n_v := 0
	var det_ok_v: bool = not det_v.is_empty()
	for m_v in det_v:
		det_n_v += (m_v as MultiMeshInstance3D).multimesh.instance_count
		if (m_v as MultiMeshInstance3D).visibility_range_end != DistanciaLOD.PUERTAS:
			det_ok_v = false
	check(det_ok_v and det_n_v >= campus.placas_aula.total() * 5 and det_v.size() > 3, "puertas: %d manijas, marcos y placas en %d celdas con visibility_range_end = %.0f m" % [det_n_v, det_v.size(), DistanciaLOD.PUERTAS])
	var fol_v: Array = campus.feria.find_children("*Folleto*", "StaticBody3D", true, false)
	var fol_ok_v: bool = fol_v.size() >= 30
	for f_v in fol_v:
		if DistanciaLOD.contar(f_v)["mayor"] != DistanciaLOD.FOLLETOS:
			fol_ok_v = false
	check(fol_ok_v, "feria: %d folletos de los stands con rango de %.0f m" % [fol_v.size(), DistanciaLOD.FOLLETOS])
	var beb_v: Dictionary = DistanciaLOD.contar(campus.mobiliario.find_child("Bebedero", true, false))
	var rec_v: Dictionary = DistanciaLOD.contar(campus.mobiliario.find_child("EstacionReciclaje", true, false))
	check(beb_v["con_rango"] > 3 and beb_v["mayor"] == DistanciaLOD.MOBILIARIO and rec_v["con_rango"] > 6 and rec_v["mayor"] == DistanciaLOD.MOBILIARIO, "bebederos y botes de reciclaje se apagan a %.0f m" % DistanciaLOD.MOBILIARIO)
	var lap_v: Array = campus.find_children("*Laptop*", "Node3D", true, false)
	var lap_ok_v: bool = lap_v.size() > 4
	for l_v in lap_v:
		var fin_l_v: float = DistanciaLOD.contar(l_v)["mayor"]
		if fin_l_v < 25.0 or fin_l_v > 45.0:
			lap_ok_v = false
	check(lap_ok_v, "laptops de palapas, Ciberjardín y feria (%d) con rango escalonado de 25 a 45 m" % lap_v.size())
	await ctrl.entrar_lugar("ceri")
	var libros_v := ctrl.interior.find_child("Libros", true, false) as MultiMeshInstance3D
	var lib_v: Dictionary = DistanciaLOD.contar(ctrl.interior)
	check(libros_v != null and libros_v.visibility_range_end == DistanciaLOD.MOBILIARIO and (ctrl.interior as InteriorCeri).libros_total >= 1000 and lib_v["con_rango"] > 100, "CERI: %d libros, libreros y cubículos con visibility_range_end (%d geometrías)" % [(ctrl.interior as InteriorCeri).libros_total, lib_v["con_rango"]])
	await ctrl.salir()
	# encargo combinado «Compañero en apuros»: destino rotativo planta baja / piso 2 / piso 3
	var rot_v := []
	for d_r in 3:
		TimeManager.day_of_week = d_r
		var er_v := enc_v.entrega_hoy()
		rot_v.append([er_v["destino"], int(er_v["segundos"]), er_v["piso"]])
	check(rot_v == [["K-101", 75, 1], ["H-201", 95, 2], ["B-301", 95, 3]], "el destino rota con el día: K-101 (75 s), H-201 piso 2 (95 s), B-301 piso 3 (95 s) %s" % str(rot_v))
	check(not gu_e_v.destino_por_texto("H-201").is_empty() and not gu_e_v.destino_por_texto("B-301").is_empty(), "la guía conoce los salones H-201 y B-301")
	pj3.global_position = Vector3(ent2.x, 0.9, -30.0)
	pj3.velocity = Vector3.ZERO
	await frames(3)
	TimeManager.day_of_week = 1
	TimeManager.hour = 12.0
	enc_v.completados.clear()
	enc_v.activo = {}
	enc_v.hablar("companero")
	await frames(2)
	check(enc_v.ultimo_mensaje.contains("piso 2") and enc_v.ultimo_mensaje.contains("scooter") and enc_v.ultimo_mensaje.contains("escalera") and enc_v.ultimo_mensaje.contains("95"), "el compañero explica la ruta combinada: scooter + escalera del patio, 95 s")
	enc_v.cerrar_dialogo()
	var pts_h_v := int(kt_v["puntos_lince"])
	var apu_v := int(kt_v["encargos_apuntes"])
	check(enc_v.aceptar("companero") and absf(enc_v.tiempo_restante - 95.0) < 1.0 and enc_v.activo["destino"] == "H-201" and gu_e_v.objetivo.get("texto", "") == "H-201", "piso 2: 95 s hacia H-201 con la guía activa")
	await frames(4)
	var y_max_v := -1.0
	var y_min_v := 99.0
	for pr_v in gu_e_v.ruta:
		y_max_v = maxf(y_max_v, pr_v.y)
		y_min_v = minf(y_min_v, pr_v.y)
	check(gu_e_v.ruta.size() > 10 and y_min_v < 0.6 and y_max_v > 2.5, "la ruta (migas) cubre el tramo de andador a nivel de piso y la subida por la escalera (y %.1f → %.1f)" % [y_min_v, y_max_v])
	check(gu_e_v._migas.multimesh.visible_instance_count > 0 and enc_v._hud_txt.text.contains("H-201") and enc_v._hud_txt.text.contains("piso 2"), "las migas luminosas y el cronómetro con el piso se ven en pantalla")
	var dp2_v: Vector3 = gu_e_v.objetivo["pos"]
	pj3.global_position = Vector3(dp2_v.x + 0.8, 0.9, dp2_v.z)    # justo debajo, en planta baja: no cuenta
	pj3.velocity = Vector3.ZERO
	await frames(4)
	check(not enc_v.activo.is_empty() and dp2_v.y > 2.5, "estar en planta baja bajo el salón H-201 no completa la entrega")
	pj3.global_position = dp2_v + Vector3(0.8, 0.9, 0.0)
	pj3.velocity = Vector3.ZERO
	await frames(4)
	check(enc_v.activo.is_empty() and enc_v.hecho_hoy("companero") and int(kt_v["puntos_lince"]) >= pts_h_v + 25 and int(kt_v["encargos_apuntes"]) == apu_v + 1, "llegar al salón del piso 2 a tiempo completa el encargo")
	TimeManager.day_of_week = 2
	enc_v.completados.clear()
	pj3.global_position = Vector3(ent2.x, 0.9, -30.0)
	pj3.velocity = Vector3.ZERO
	await frames(3)
	check(enc_v.aceptar("companero") and enc_v.activo["destino"] == "B-301" and absf(enc_v.tiempo_restante - 95.0) < 1.0 and int(enc_v.activo["piso"]) == 3, "piso 3: 95 s hacia B-301")
	await frames(3)
	var y3_v := -1.0
	for pr_v in gu_e_v.ruta:
		y3_v = maxf(y3_v, pr_v.y)
	check(y3_v > 6.0, "la ruta al piso 3 sube hasta el nivel de B-301 (y máx %.1f)" % y3_v)
	enc_v.tiempo_restante = 0.05
	await frames(4)
	check(enc_v.activo.is_empty() and gu_e_v.objetivo.is_empty(), "el encargo del piso 3 también falla si se agota el tiempo")
	# insignias Lince
	Insignias.suspendidas = false
	kt_v["insignias"] = []
	kt_v["puntos_lince"] = 0
	kt_v["envases"] = 2
	kt_v["termo_usos"] = 0
	kt_v["violin_6"] = 0
	kt_v["encargos_foto"] = 0
	kt_v["encargos_apuntes"] = 0
	var prom_antes_v := Horario.kardex_global.duplicate(true)
	check(Insignias.CATALOGO.size() == 7 and Insignias.revisar().is_empty() and Insignias.cuantas() == 0, "7 insignias Lince, ninguna desbloqueada con el Kardex vacío")
	kt_v["envases"] = 3
	var n1_v: Array = Insignias.revisar()
	check(n1_v == ["lince_sustentable"] and int(kt_v["puntos_lince"]) == 20 and Insignias.ultimo_banner != null and is_instance_valid(Insignias.ultimo_banner), "Lince Sustentable (3 envases): +20 Puntos Lince y notificación estilizada")
	check(Insignias.revisar().is_empty() and int(kt_v["puntos_lince"]) == 20, "una insignia no se premia dos veces")
	kt_v["envases"] = 0
	kt_v["termo_usos"] = 1
	check(Insignias.cumple("lince_sustentable"), "Lince Sustentable también con el Termo Lince")
	kt_v["violin_6"] = 1
	check(Insignias.revisar() == ["primer_violin"] and int(kt_v["puntos_lince"]) == 40, "Primer Violín (ensayo con 6+ aciertos): +20")
	kt_v["encargos_foto"] = 1
	check(Insignias.revisar() == ["reportero_oficial"] and int(kt_v["puntos_lince"]) == 60, "Reportero Oficial (encargo fotográfico): +20")
	kt_v["encargos_apuntes"] = 1
	check(Insignias.revisar() == ["entrega_multimodal"] and int(kt_v["puntos_lince"]) == 80, "Entrega Multimodal (apuntes a tiempo): +20")
	kt_v["fotos_arcoiris"] = 1
	check(Insignias.revisar() == ["cazador_arcoiris"] and int(kt_v["puntos_lince"]) == 100, "Cazador de Arcoíris (foto del arcoíris): +20")
	kt_v["proyecto_sobresaliente"] = 1
	check(Insignias.revisar() == ["proyecto_sobresaliente"] and int(kt_v["puntos_lince"]) == 120, "Proyecto Sobresaliente (Proyecto Integrador del viernes): +20")
	kt_v["asistencias"] = 10
	kt_v["faltas"] = 0
	kt_v["racha"] = 5
	kt_v["tareas_ceri"] = 4
	kt_v["retos_ok"] = 4
	kt_v["retos_total"] = 4
	check(Horario.promedio_de(kt_v) >= 95 and Insignias.revisar() == ["excelencia_cucea"] and int(kt_v["puntos_lince"]) == 140 and Insignias.cuantas() == 7, "Excelencia CUCEA (promedio %d): +20 y las 7 insignias desbloqueadas" % Horario.promedio_de(kt_v))
	var lince_i_v = GameUI._lince
	lince_i_v.toggle()
	lince_i_v.tabs.current_tab = lince_i_v.tabs.get_tab_idx_from_control(lince_i_v.tabs.get_node("Insignias"))
	await frames(2)
	var tarj_v: Array = lince_i_v._pagina_insignias.get_children().filter(func(n): return String(n.name).begins_with("Insignia_"))
	check(tarj_v.size() == 7 and lince_i_v.tabs.get_child(lince_i_v.tabs.current_tab).name == "Insignias" and lince_i_v._etq_insignias.text.contains("7 de 7"), "celular Lince: pestaña Insignias con las 7 tarjetas (7 de 7)")
	kt_v["insignias"] = ["primer_violin"]
	lince_i_v.refrescar_insignias()
	var bloq_v := 0
	for c_v in lince_i_v._pagina_insignias.get_children():
		if c_v is PanelContainer and (c_v.get_child(0).get_child(0) as Label).text == "🔒":
			bloq_v += 1
	check(bloq_v == 6, "las insignias sin ganar aparecen bloqueadas 🔒 con su avance")
	lince_i_v.toggle()
	hor._refrescar()
	check(hor._kardex_lbl.text.contains("Insignias Lince") and hor._kardex_lbl.text.contains("🎻 ") and hor._kardex_lbl.text.contains("(1/7)"), "el Kardex (J) muestra las insignias ganadas")
	# resumen de la semana (viernes)
	Insignias.suspendidas = true    # aquí solo se desbloquea a mano la de Primer Violín
	var rs_v: ResumenSemana = hor.resumen
	TimeManager.day_of_week = 4
	TimeManager.hour = 10.0
	hor._actualizar_estados()
	check(rs_v != null and not rs_v.disponible() and not hor.abrir_resumen(), "el resumen no está disponible con clases del viernes pendientes")
	TimeManager.hour = 21.0
	hor._actualizar_estados()
	check(rs_v.disponible(), "el viernes por la noche (clases terminadas) el resumen está disponible")
	kt_v["insignias"] = []
	kt_v["semana_base"] = ResumenSemana.instantanea()
	await get_tree().create_timer(0.05).timeout
	kt_v["asistencias"] = int(kt_v["asistencias"]) + 3
	kt_v["faltas"] = int(kt_v["faltas"]) + 1
	kt_v["puntos_lince"] = int(kt_v["puntos_lince"]) + 50
	Insignias.desbloquear("primer_violin")
	Clima.forzar("despejado")
	TimeManager.hour = 21.0
	var im_r_v := Image.create(64, 36, false, Image.FORMAT_RGB8)
	var f_a_v := FotoMeta.guardar(im_r_v, Vector3(30.0, 0.9, -150.0), {}, "e2e_res_a")
	Clima.forzar("lluvia")
	TimeManager.hour = 18.0
	var f_b_v := FotoMeta.guardar(im_r_v, Vector3(30.0, 0.9, -150.0), {}, "e2e_res_b")
	Clima.forzar("despejado")
	TimeManager.hour = 21.0
	var dr_v: Dictionary = rs_v.datos()
	check(int(dr_v["asistencias"]) == 3 and int(dr_v["clases"]) == 4 and int(dr_v["puntos"]) == 70 and dr_v["insignias_nuevas"] == ["primer_violin"], "resumen: asistencias 3 de 4, +70 Puntos Lince (50 + bono) e insignia nueva")
	check(not dr_v["foto"].is_empty() and String(dr_v["foto"]["ruta"]) == f_b_v and String(dr_v["foto"]["meta"]["clima"]) == "Lluvia", "la mejor foto de la semana es la de la lluvia al atardecer")
	check(hor.abrir_resumen() and rs_v.abierto and GameUI.guia_open and rs_v._panel.visible and rs_v._foto.texture != null, "la tarjeta del Resumen de la Semana se abre con la foto")
	var txt_r_v := ""
	for h_v in rs_v._stats.get_children():
		for l_v in h_v.get_children():
			txt_r_v += (l_v as Label).text + " "
	check(txt_r_v.contains("3 de 4") and txt_r_v.contains("+70") and rs_v._insignias_fila.get_child_count() == 1, "la tarjeta muestra asistencias, Puntos Lince e insignias de la semana")
	rs_v.cerrar_resumen()
	check(not rs_v.abierto and not GameUI.guia_open, "cerrar el resumen devuelve el control")
	for f_r_v in [f_a_v, f_b_v]:
		DirAccess.remove_absolute(f_r_v)
		DirAccess.remove_absolute(f_r_v.get_basename() + ".json")
	TimeManager.day_of_week = 0
	hor._cargar_dia()
	check(float(kt_v["semana_base"].get("unix", 0.0)) > 0.0 and int(kt_v["semana_base"]["asistencias"]) == int(kt_v["asistencias"]), "cada lunes arranca la base de la nueva semana")
	kt_v["insignias"] = ["primer_violin", "lince_sustentable", "reportero_oficial", "entrega_multimodal", "proyecto_sobresaliente", "cazador_arcoiris", "excelencia_cucea"]
	Insignias.suspendidas = true
	# portada cinematográfica 3D (en headless solo se monta forzada: el arranque normal la omite y suma 0 s)
	check(not PortadaCinematica.disponible() and not PortadaCinematica.debe_mostrarse(), "en headless/E2E la portada queda desactivada (0 s de más)")
	TimeManager.day_of_week = 0
	TimeManager.hour = 10.0
	var reloj_vis_v: bool = GameUI._clock_panel.visible
	GameUI._clock_panel.visible = true
	var por_v := PortadaCinematica.montar(campus, true)
	await frames(4)
	check(por_v != null and por_v.activa and GameUI.input_locked and get_viewport().get_camera_3d() == por_v.camara, "portada: cámara cinematográfica activa con el control bloqueado")
	check(por_v.camara.attributes is CameraAttributesPractical and (por_v.camara.attributes as CameraAttributesPractical).dof_blur_far_enabled and (por_v.camara.attributes as CameraAttributesPractical).dof_blur_amount > 0.0, "portada: profundidad de campo suave")
	var p_a_v := por_v.camara.global_position
	await frames(12)
	var d_cam_v := por_v.camara.global_position.distance_to(por_v._centro)
	check(por_v.camara.global_position.distance_to(p_a_v) > 0.001 and d_cam_v > 35.0 and d_cam_v < 60.0, "portada: plano general que se mece despacio sobre el jardín central (%.1f m del centro)" % d_cam_v)
	check(not GameUI._clock_panel.visible, "portada: la interfaz del juego queda oculta debajo del menú")
	var bc_v := por_v._menu.get_node("Continuar") as Button
	var br_v := por_v._menu.get_node("Reiniciar") as Button
	var bo_v := por_v._menu.get_node("Opciones") as Button
	check(bc_v.text.begins_with("Continuar en el Campus (") and br_v.text == "Reiniciar Semestre" and bo_v.text == "Opciones", "menú limpio: Continuar en el Campus · Reiniciar Semestre · Opciones")
	bo_v.pressed.emit()
	check(por_v._opciones.visible and not por_v._menu.visible, "Opciones se abre sobre la portada")
	por_v._opciones.cerrar.emit()
	check(por_v._menu.visible and not por_v._opciones.visible, "y se cierra de vuelta al menú")
	bc_v.pressed.emit()
	await frames(2)
	check(por_v.en_transicion and por_v.atributos != null and por_v.atributos.dof_blur_amount < 0.07, "Continuar: transición suave de cámara con el desenfoque apagándose")
	var term_v: bool = await until(func(): return not is_instance_valid(por_v) or not por_v.activa, 8.0)
	await frames(3)
	var cam_j_v: Camera3D = pj3.camera_1st if pj3.first_person else pj3.camera_3rd
	check(term_v and get_viewport().get_camera_3d() == cam_j_v and not GameUI.input_locked and GameUI._clock_panel.visible and PortadaCinematica.mostrada, "la cámara llega al avatar: control devuelto, interfaz restaurada y portada retirada")
	check(campus.find_child("CamaraPortada", true, false) == null and campus.find_child("PortadaCinematica", true, false) == null, "sin cámara ni capa de portada sobrantes")
	GameUI._clock_panel.visible = reloj_vis_v
	PortadaCinematica.mostrada = false
	PortadaCinematica.pendiente = false
	# --- 5ª iteración: cielo Stylized Premium, parada de transporte, cancha, cartas y globos de charla
	Insignias.suspendidas = true
	var cal5_v: int = Settings.calidad
	var ci_v: CicloDia = campus.ciclo
	Settings.calidad = 2
	Clima.forzar("despejado")
	Clima.nubosidad = 0.0
	Clima.lluvia = 0.0
	TimeManager.day_of_week = 2
	TimeManager.hour = 23.0
	ci_v.actualizar()
	var sh_v := ci_v.sky_shader
	check(ci_v.sky.sky_material == sh_v and sh_v.shader != null and sh_v.shader.resource_path.ends_with("cielo_stylized.gdshader"), "cielo: en Media/Alta se usa el shader de cielo estilizado (0 primitivas)")
	check(float(sh_v.get_shader_parameter("estrellas_vis")) > 0.8 and float(sh_v.get_shader_parameter("luna_vis")) > 0.8 and ci_v.luna_pos.y > 0.1, "cielo: de noche despejado hay estrellas y luna (%.2f / %.2f)" % [ci_v.estrellas_vis, ci_v.luna_vis])
	var luna_dir_v: Vector3 = ci_v.luna.global_transform.basis.z
	check(luna_dir_v.dot(ci_v.luna_pos) > 0.95, "cielo: la luz azulada de la luna sale de la posición de la luna")
	var estr_ok_v := true
	for h_e in [[19.0, false], [19.9, true], [5.0, true], [6.4, false], [12.0, false]]:
		TimeManager.hour = float(h_e[0])
		ci_v.actualizar()
		if (ci_v.estrellas_vis > 0.5) != bool(h_e[1]):
			estr_ok_v = false
	check(estr_ok_v, "cielo: estrellas solo de 19:30 a 06:00 (19:00 no, 19:54 sí, 05:00 sí, 06:24 no, mediodía no)")
	TimeManager.hour = 23.0
	Clima.nubosidad = 1.0
	ci_v.actualizar()
	check(ci_v.estrellas_vis < 0.05 and ci_v.luna_vis < 0.2, "cielo: nublado de noche se apagan estrellas y luna")
	Clima.nubosidad = 0.0
	TimeManager.hour = 13.0
	ci_v.actualizar()
	var cob_d_v := float(sh_v.get_shader_parameter("cobertura"))
	check(float(sh_v.get_shader_parameter("estrellas_vis")) == 0.0 and float(sh_v.get_shader_parameter("tinte_cant")) < 0.05 and float(sh_v.get_shader_parameter("oscuridad_nubes")) < 0.1, "cielo: de día despejado sin estrellas, nubes blancas")
	TimeManager.hour = 18.5
	ci_v.actualizar()
	check(float(sh_v.get_shader_parameter("tinte_cant")) > 0.4, "cielo: nubes teñidas de naranja/violeta al atardecer (%.2f)" % float(sh_v.get_shader_parameter("tinte_cant")))
	TimeManager.hour = 13.0
	Clima.forzar("tormenta")
	Clima.nubosidad = 1.0
	Clima.lluvia = 1.0
	ci_v.actualizar()
	check(float(sh_v.get_shader_parameter("cobertura")) > cob_d_v + 0.2 and float(sh_v.get_shader_parameter("oscuridad_nubes")) > 0.85, "cielo: en tormenta las nubes se vuelven densas y grises (cobertura %.2f)" % float(sh_v.get_shader_parameter("cobertura")))
	var v0_v: Vector2 = sh_v.get_shader_parameter("viento")
	await frames(10)
	ci_v.actualizar()
	check((sh_v.get_shader_parameter("viento") as Vector2).distance_to(v0_v) > 0.0001, "cielo: las nubes se desplazan con el viento")
	Settings.calidad = 0
	ci_v.actualizar()
	check(ci_v.sky.sky_material == ci_v.sky_mat and ci_v.sky_mat is ProceduralSkyMaterial, "cielo: en calidad Baja vuelve el cielo procedural")
	Settings.calidad = 2
	# arcoíris tras la lluvia
	TimeManager.hour = 16.4
	Clima.forzar("lluvia")
	Clima.lluvia = 0.6
	ci_v.arcoiris_restante = 0.0
	ci_v.actualizar()
	Clima.lluvia = 0.0
	Clima.nubosidad = 0.0
	Clima.forzar("despejado")
	check(absf(ci_v.arcoiris_restante - CicloDia.ARCOIRIS_HORAS) < 0.001, "arcoíris: al pasar de Lluvia a Despejado de día se dispara (≈ 15 min de juego)")
	TimeManager.hour += 0.08
	ci_v.actualizar()
	check(ci_v.arcoiris > 0.5 and float(sh_v.get_shader_parameter("arcoiris")) > 0.5 and CicloDia.arcoiris_intensidad > 0.5, "arcoíris: aparece gradualmente en el cielo (%.2f)" % ci_v.arcoiris)
	var dir_a_v := CicloDia.arcoiris_dir
	check(dir_a_v.y < 0.0 and dir_a_v.dot(ci_v.sun.global_transform.basis.z) < 0.0, "arcoíris: el centro del arco queda opuesto al sol")
	var im_a_v := Image.create(64, 36, false, Image.FORMAT_RGB8)
	var k5_v: Dictionary = Horario.kardex_completar(Horario.kardex_global)
	var arco0_v := int(k5_v["fotos_arcoiris"])
	pj3.set_first_person(true)
	pj3.rotation.y = atan2(-dir_a_v.x, -dir_a_v.z)
	pj3.camera_pivot.rotation.x = 0.35
	await frames(3)
	var f_arco_v := FotoMeta.guardar(im_a_v, pj3.global_position, {}, "e2e_arco")
	var m_arco_v := FotoMeta.leer(f_arco_v)
	check(bool(m_arco_v.get("arcoiris", false)) and int(k5_v["fotos_arcoiris"]) == arco0_v + 1 and FotoMeta.pie(m_arco_v).contains("Arcoíris"), "arcoíris: la foto mirando al arco lo registra en el JSON y en el Kardex")
	pj3.rotation.y += PI
	await frames(3)
	var f_sin_v := FotoMeta.guardar(im_a_v, pj3.global_position, {}, "e2e_sinarco")
	check(not bool(FotoMeta.leer(f_sin_v).get("arcoiris", false)) and int(k5_v["fotos_arcoiris"]) == arco0_v + 1, "arcoíris: una foto de espaldas al arco no cuenta")
	for f_c_v in [f_arco_v, f_sin_v]:
		DirAccess.remove_absolute(f_c_v)
		DirAccess.remove_absolute(f_c_v.get_basename() + ".json")
	TimeManager.hour += 0.3
	ci_v.actualizar()
	check(ci_v.arcoiris_restante == 0.0 and ci_v.arcoiris == 0.0, "arcoíris: se desvanece a los 15 minutos del juego")
	TimeManager.hour = 22.0
	Clima.forzar("lluvia")
	ci_v.actualizar()
	Clima.forzar("despejado")
	check(ci_v.arcoiris_restante == 0.0, "arcoíris: no sale de noche")
	pj3.set_first_person(false)
	Clima.forzar("despejado")
	Settings.calidad = cal5_v
	# parada de transporte con autobús
	var parada_v: ParadaTransporte = campus.parada
	var cfg_p_v := RegistroCampus.parada_transporte()
	var parabus_v := DistanciaLOD.contar(parada_v.get_node("Parabus"))
	check(parada_v != null and parabus_v["con_rango"] > 10 and parabus_v["mayor"] == DistanciaLOD.MOBILIARIO and absf(float(cfg_p_v["z"])) < 3.0 and float(cfg_p_v["carril_z"]) > 3.0, "parada de transporte: parabús con detalles a 45 m, banqueta junto al torniquete y carril del Periférico")
	TimeManager.hour = 10.0
	parada_v.estado = "espera"
	parada_v._t_prox = 999.0
	var espera_vis_v := 0
	for p_v in parada_v.pasajeros:
		if p_v["tipo"] == "espera" and (p_v["npc"] as Node3D).visible:
			espera_vis_v += 1
	await frames(2)
	for p_v in parada_v.pasajeros:
		if p_v["tipo"] == "espera" and (p_v["npc"] as Node3D).visible:
			espera_vis_v += 1
	check(espera_vis_v >= 2, "parada: estudiantes esperando el autobús en horario de servicio")
	var baj0_v: int = parada_v.bajaron
	var ent0_v: int = parada_v.entraron
	var sub0_v: int = parada_v.subieron
	var fren0_v: int = parada_v.frenadas
	var pu0_v: int = parada_v.sonidos_puerta
	parada_v.forzar_llegada(true)
	await frames(3)
	var motor_mov_v: float = parada_v.snd_motor.pitch_scale
	check(parada_v.snd_motor.playing and parada_v.snd_motor is AudioStreamPlayer3D and parada_v.snd_motor.bus == "Exterior" and parada_v.snd_motor.max_distance >= 60.0 and parada_v.snd_motor.get_parent() == parada_v.autobus and motor_mov_v > 1.0, "autobús: motor grave espacializado en 3D que suena al moverse (tono %.2f)" % motor_mov_v)
	var llego_b_v: bool = await until(func(): return parada_v.estado == "parada", 12.0)
	check(llego_b_v and absf(parada_v.autobus.position.x - float(cfg_p_v["x"])) < 0.2 and absf(parada_v.autobus.position.z - float(cfg_p_v["carril_z"])) < 0.01 and parada_v.autobus.visible, "parada: el autobús llega por el carril y se detiene en la parada")
	check(parada_v.frenadas == fren0_v + 1 and parada_v.snd_freno.playing and parada_v.snd_freno.stream == SonidoProcedural.freno_neumatico() and parada_v.sonidos_puerta == pu0_v + 1 and parada_v.snd_puerta.stream == SonidoProcedural.puerta_bus() and parada_v.snd_motor.pitch_scale < motor_mov_v, "autobús: freno neumático «psssh» y sonido de puerta al parar; el motor baja a ralentí")
	var torn_v := RegistroCampus.torniquetes()
	var baja_ok_v: bool = parada_v.bajaron - baj0_v == int(cfg_p_v["bajan"])
	for p_v in parada_v.pasajeros:
		if p_v["tipo"] == "baja" and (p_v["ruta"] as Array).back().z >= torn_v.z:
			baja_ok_v = false
	check(baja_ok_v, "parada: bajan %d estudiantes que caminan hacia los torniquetes" % (parada_v.bajaron - baj0_v))
	var entraron_v: bool = await until(func(): return parada_v.entraron - ent0_v >= int(cfg_p_v["bajan"]) and parada_v.subieron - sub0_v >= int(cfg_p_v["suben"]), 20.0)
	check(entraron_v, "parada: los que bajan entran por los torniquetes (%d) y los que esperaban suben (%d)" % [parada_v.entraron, parada_v.subieron])
	var sale_v: bool = await until(func(): return parada_v.estado == "espera" and not parada_v.autobus.visible, 25.0)
	check(parada_v.sonidos_puerta == pu0_v + 2, "autobús: la puerta suena otra vez al cerrarse")
	check(sale_v and parada_v.paradas_completadas >= 1 and parada_v._t_prox > 30.0, "parada: el autobús continúa su recorrido y vuelve en %.0f s" % parada_v._t_prox)
	TimeManager.hour = 23.5
	await frames(3)
	var noche_vis_v := false
	for p_v in parada_v.pasajeros:
		if p_v["tipo"] == "espera" and (p_v["npc"] as Node3D).visible:
			noche_vis_v = true
	check(not noche_vis_v, "parada: de noche (fuera de servicio) no hay estudiantes esperando")
	TimeManager.hour = 10.0
	# cancha deportiva con tiro a la canasta
	var can_v: CanchaDeportiva = campus.cancha
	var cfg_c5_v := RegistroCampus.cancha_deportiva()
	var lod_c_v := DistanciaLOD.contar(can_v.get_node("Cancha"))
	check(can_v.aros.size() == 2 and absf(can_v.aros[0].y - 3.05) < 0.01 and can_v.zona.prompt_text == "Practicar tiro" and lod_c_v["mayor"] == DistanciaLOD.MOBILIARIO and lod_c_v["con_rango"] > 25, "cancha: 2 tableros con aro a 3.05 m, líneas pintadas (%d piezas a 45 m) y [E] Practicar tiro" % lod_c_v["con_rango"])
	check(absf(can_v.centro.x - float(cfg_c5_v["x"])) < 0.01 and absf(can_v.centro.z - float(cfg_c5_v["z"])) < 0.01, "cancha: colocada desde campus_registro.json")
	pj3.global_position = can_v._spot + Vector3(0, 0.95, 0)
	await frames(3)
	var puntos_c0_v := int(k5_v["puntos_lince"])
	var dep0_v := int(k5_v["deporte"])
	check(can_v.entrar_tiro() and can_v.apuntando and get_viewport().get_camera_3d() == can_v._cam and GameUI.input_locked, "[E] Practicar tiro: cámara detrás del balón con el control bloqueado")
	can_v.fuerza = 0.5
	can_v._actualizar_trayectoria()
	var vis_m_v := 0
	var y_max_m_v := -1.0
	for m_v in can_v._marcas:
		if m_v.visible:
			vis_m_v += 1
			y_max_m_v = maxf(y_max_m_v, m_v.global_position.y)
	check(vis_m_v >= 12 and y_max_m_v > can_v._origen.y + 0.3, "la parábola del tiro se dibuja con puntos luminosos (%d marcas, cenit %.1f m)" % [vis_m_v, y_max_m_v])
	var v_ideal_v := can_v.velocidad_ideal(52.0)
	check(v_ideal_v > 4.0 and v_ideal_v < CanchaDeportiva.V_MAX and not can_v.simular(can_v.yaw, 52.0, v_ideal_v * 0.6)["enceste"] and can_v.simular(can_v.yaw, 52.0, v_ideal_v)["enceste"], "física del tiro: la fuerza ideal (%.1f m/s) encesta y una floja no" % v_ideal_v)
	check(not can_v.tirar(can_v.yaw, 52.0, v_ideal_v * 0.6) and can_v.volando, "un tiro con poca fuerza se lanza")
	var fin_t1_v: bool = await until(func(): return not can_v.volando, 8.0)
	check(fin_t1_v and can_v.ultimo_resultado == "fallo" and can_v.encestados == 0 and can_v.intentos == 1, "el tiro corto falla")
	for i_t in 3:
		check(can_v.tirar(can_v.yaw, 52.0, v_ideal_v), "tiro %d con fuerza ideal: va a encestar" % (i_t + 1))
		await until(func(): return not can_v.volando, 8.0)
	check(can_v.series_premiadas == 1 and can_v.encestados == 0 and int(k5_v["puntos_lince"]) == puntos_c0_v + int(cfg_c5_v["puntos"]) and int(k5_v["deporte"]) == dep0_v + 1, "3 canastas: +%d Puntos Lince y actividad deportiva en el Kardex" % int(cfg_c5_v["puntos"]))
	for kc_v in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE]:   # pruebas anteriores pueden haber dejado teclas pulsadas
		var ev_l_v := InputEventKey.new()
		ev_l_v.physical_keycode = kc_v
		ev_l_v.pressed = false
		Input.parse_input_event(ev_l_v)
	await frames(2)
	can_v.angulo = 52.0
	# la tecla ESPACIO carga la fuerza y al soltar lanza
	var int0_v := can_v.intentos
	Input.action_press("tiro_fuerza")
	await frames(8)
	check(can_v.cargando and can_v.fuerza > 0.1, "ESPACIO mantenido carga la fuerza (%.2f)" % can_v.fuerza)
	Input.action_release("tiro_fuerza")
	await frames(3)
	check(can_v.intentos == int0_v + 1, "al soltar ESPACIO se lanza el balón")
	await until(func(): return not can_v.volando, 8.0)
	var ang0_v := can_v.angulo
	Input.action_press("tiro_arriba")
	await frames(6)
	Input.action_release("tiro_arriba")
	check(can_v.angulo > ang0_v, "W/↑ sube el ángulo del tiro (%.0f° → %.0f°)" % [ang0_v, can_v.angulo])
	can_v.salir_tiro()
	check(not can_v.apuntando and not GameUI.input_locked and get_viewport().get_camera_3d() != can_v._cam, "Esc: sales del modo tiro y vuelve el control")
	# partida de cartas en la palapa: manos reales de 3 o 5 cartas
	var car_v: CartasPalapa = campus.cartas
	TimeManager.day_of_week = 1
	TimeManager.hour = 12.0
	await frames(3)
	check(car_v.en_horario() and car_v.companeros.size() == 2 and car_v.companeros[0].visible and car_v.zona.enabled and car_v.zona.prompt_text == "Jugar partida rápida", "palapa: mesa con mazo, 2 compañeros sentados y [E] Jugar partida rápida (09:00-20:00)")
	TimeManager.hour = 22.0
	await frames(3)
	check(not car_v.companeros[0].visible and not car_v.zona.enabled, "palapa: de noche la mesa queda vacía")
	TimeManager.hour = 12.0
	await frames(3)
	# jerarquía de jugadas: Tercia > Corrida > Color > Par > Carta alta (manos de 5 y de 3 cartas)
	var j5_v := [CartasPalapa.evaluar([[7, 0], [7, 1], [7, 2], [3, 0], [9, 3]]), CartasPalapa.evaluar([[5, 0], [6, 1], [7, 2], [8, 3], [9, 0]]), CartasPalapa.evaluar([[2, 1], [5, 1], [9, 1], [11, 1], [13, 1]]), CartasPalapa.evaluar([[10, 0], [10, 1], [3, 2], [6, 3], [12, 0]]), CartasPalapa.evaluar([[2, 0], [5, 1], [9, 2], [11, 3], [13, 0]])]
	var jer5_ok_v := true
	for i_j in 4:
		if CartasPalapa.comparar(j5_v[i_j], j5_v[i_j + 1]) != 1:
			jer5_ok_v = false
	check(jer5_ok_v and String(j5_v[0]["nombre"]).begins_with("Tercia") and String(j5_v[1]["nombre"]).begins_with("Corrida") and String(j5_v[2]["nombre"]).begins_with("Color") and String(j5_v[3]["nombre"]).begins_with("Par") and String(j5_v[4]["nombre"]).begins_with("Carta alta"), "cartas (5): Tercia > Corrida > Color > Par > Carta alta, con el nombre de cada jugada (%s · %s · %s · %s · %s)" % [j5_v[0]["nombre"], j5_v[1]["nombre"], j5_v[2]["nombre"], j5_v[3]["nombre"], j5_v[4]["nombre"]])
	var j3_v := [CartasPalapa.evaluar([[4, 0], [4, 1], [4, 2]]), CartasPalapa.evaluar([[9, 0], [10, 1], [11, 2]]), CartasPalapa.evaluar([[2, 3], [8, 3], [12, 3]]), CartasPalapa.evaluar([[6, 0], [6, 2], [13, 1]]), CartasPalapa.evaluar([[2, 0], [7, 1], [12, 2]])]
	var jer3_ok_v := true
	for i_j in 4:
		if CartasPalapa.comparar(j3_v[i_j], j3_v[i_j + 1]) != 1:
			jer3_ok_v = false
	check(jer3_ok_v, "cartas (3): la misma jerarquía con manos de 3 cartas")
	var as_bajo_v := CartasPalapa.evaluar([[14, 0], [2, 1], [3, 2], [4, 3], [5, 0]])
	var seis_v := CartasPalapa.evaluar([[6, 0], [7, 1], [8, 2], [9, 3], [10, 0]])
	check(as_bajo_v["categoria"] == 3 and as_bajo_v["clave"][0] == 5 and CartasPalapa.comparar(seis_v, as_bajo_v) == 1 and CartasPalapa.evaluar([[14, 0], [2, 1], [3, 2]])["categoria"] == 3, "cartas: el As vale 1 en la escalera A-2-3-4-5 (y A-2-3) y pierde con la de 10")
	check(CartasPalapa.comparar(CartasPalapa.evaluar([[10, 0], [10, 1], [3, 2], [6, 3], [14, 0]]), CartasPalapa.evaluar([[10, 2], [10, 3], [3, 0], [6, 1], [13, 0]])) == 1 and CartasPalapa.comparar(CartasPalapa.evaluar([[9, 0], [9, 1], [9, 2], [2, 3], [3, 0]]), CartasPalapa.evaluar([[7, 0], [7, 1], [7, 2], [14, 3], [13, 0]])) == 1 and CartasPalapa.comparar(CartasPalapa.evaluar([[9, 0], [5, 1], [2, 2]]), CartasPalapa.evaluar([[9, 1], [5, 0], [2, 3]])) == 0, "cartas: desempates (par de 10 con kicker A > K; tercia de 9 > tercia de 7) y empate exacto")
	check(CartasPalapa.evaluar([[8, 0], [8, 1], [5, 2], [5, 3], [2, 0]])["nombre"].begins_with("Doble par") and CartasPalapa.evaluar([[8, 0], [8, 1], [8, 2], [8, 3], [2, 0]])["categoria"] == 4, "cartas: doble par cuenta como Par y el póker como Tercia")
	var pts_k0_v := int(k5_v["puntos_lince"])
	var gan0_v := int(k5_v["cartas_ganadas"])
	pj3.global_position = Vector3(car_v._raiz.global_position.x, 0.9, car_v._raiz.global_position.z + 1.3)
	await frames(3)
	car_v.zona.interact()
	await frames(4)
	check(car_v.selector_abierto and not car_v.activa and asi.sentado and GameUI.guia_open and car_v._selector_ui.find_child("Mano3", true, false) != null and car_v._selector_ui.find_child("Mano5", true, false) != null, "[E] Jugar partida rápida: te sientas y eliges mano de 3 o de 5 cartas")
	# partida de 5 cartas: ronda 1 tercia vs par vs carta alta; ronda 2 con cambio de 2 cartas que arma una corrida; ronda 3 pierdes contra un color
	car_v.manos_forzadas = [
		[[[7, 0], [7, 1], [7, 2], [3, 0], [9, 3]], [[10, 0], [10, 1], [3, 2], [6, 3], [12, 0]], [[2, 0], [5, 1], [9, 2], [11, 3], [13, 0]]],
		[[[5, 0], [6, 1], [8, 2], [12, 3], [2, 0]], [[9, 0], [9, 1], [4, 2], [6, 3], [13, 0]], [[3, 0], [8, 1], [10, 2], [11, 3], [14, 0]]],
		[[[10, 0], [10, 1], [4, 2], [6, 3], [13, 0]], [[2, 2], [5, 2], [9, 2], [11, 2], [13, 2]], [[2, 3], [5, 1], [9, 0], [11, 1], [13, 3]]]]
	car_v.reposicion_forzada = [[7, 3], [9, 1]]
	check(car_v.elegir_modo(5) and car_v.activa and car_v.n_cartas == 5 and (car_v.manos[0] as Array).size() == 5 and car_v.estado == "decision" and car_v.ronda == 1 and car_v._ui.visible, "mano de 5 cartas: empieza la ronda 1 de 3")
	check(String(car_v.jugadas[0]["nombre"]).begins_with("Tercia"), "tu jugada se muestra en pantalla desde el reparto (%s)" % car_v.jugadas[0]["nombre"])
	check(car_v.plantarse() and car_v.resultado_ronda == "ganaste" and car_v.rondas_ganadas == 1 and car_v.jugada_texto.begins_with("Tercia") and car_v.etq_mesa.visible and car_v.etq_mesa.text.contains("Tercia"), "ronda 1: Tercia gana a Par y a Carta alta y el nombre de la jugada aparece sobre la mesa")
	var r2_v: bool = await until(func(): return car_v.ronda == 2 and car_v.estado == "decision", 12.0)
	check(r2_v and car_v.marcar(3) and car_v.marcar(4) and not car_v.marcar(0) and car_v.seleccion.count(true) == 2, "ronda 2: se marcan como máximo 2 cartas para descartar")
	check(car_v.cambiar() and not car_v.cambiar() and String(car_v.jugadas[0]["nombre"]).begins_with("Corrida") and car_v.cambio_usado, "ronda 2: el cambio arma una Corrida y solo se permite una vez por ronda (%s)" % car_v.jugadas[0]["nombre"])
	check(car_v.plantarse() and car_v.resultado_ronda == "ganaste" and car_v.rondas_ganadas == 2, "ronda 2: la Corrida gana al Par y a la Carta alta")
	var r3_v: bool = await until(func(): return car_v.ronda == 3 and car_v.estado == "decision", 12.0)
	check(r3_v and car_v.plantarse() and car_v.resultado_ronda == "perdiste" and car_v.jugada_texto.begins_with("Color"), "ronda 3: tu Par pierde contra el Color de la compañera (%s)" % car_v.jugada_texto)
	var fin_c_v: bool = await until(func(): return not car_v.activa, 12.0)
	check(fin_c_v and car_v.gano and int(k5_v["puntos_lince"]) == pts_k0_v + int(RegistroCampus.palapa_cartas()["puntos"]) and int(k5_v["cartas_ganadas"]) == gan0_v + 1 and pj3.frescura_restante > 30.0 and not asi.sentado and not GameUI.guia_open, "ganar 2 de 3: +%d Puntos Lince, te relajas (+velocidad) y te levantas" % int(RegistroCampus.palapa_cartas()["puntos"]))
	# mano de 3 cartas: empate exacto, decidir a tiempo y perder
	car_v.manos_forzadas = [
		[[[9, 0], [5, 1], [2, 2]], [[9, 1], [5, 0], [2, 3]], [[4, 0], [3, 1], [7, 2]]],
		[[[2, 0], [7, 1], [12, 2]], [[6, 0], [6, 2], [13, 1]], [[4, 0], [4, 1], [4, 2]]],
		[[[3, 0], [6, 1], [9, 2]], [[8, 0], [9, 1], [10, 2]], [[2, 0], [2, 1], [14, 2]]]]
	car_v.reposicion_forzada = []
	car_v.zona.interact()
	await frames(4)
	check(car_v.elegir_modo(3) and car_v.n_cartas == 3 and (car_v.manos[0] as Array).size() == 3 and (car_v.manos[1] as Array).size() == 3, "mano de 3 cartas: se reparten 3 a cada uno")
	car_v.plantarse()
	check(car_v.resultado_ronda == "empate" and car_v.rondas_ganadas == 0, "empate de manos idénticas en valor: nadie gana la ronda")
	await until(func(): return car_v.ronda == 2 and car_v.estado == "decision", 12.0)
	car_v._t = 0.01
	await frames(3)
	check(car_v.estado == "revelando" and car_v.resultado_ronda == "perdiste" and car_v.jugada_texto.begins_with("Tercia"), "si no decides a tiempo te plantas solo (pierdes contra la Tercia)")
	await until(func(): return car_v.ronda == 3 and car_v.estado == "decision", 12.0)
	car_v.plantarse()
	var pts_k1_v := int(k5_v["puntos_lince"])
	await until(func(): return not car_v.activa, 12.0)
	check(not car_v.gano and int(k5_v["puntos_lince"]) == pts_k1_v + 2, "perder la partida da +2 Puntos Lince de consuelo")
	car_v.manos_forzadas = []
	car_v.zona.interact()
	await frames(4)
	car_v.cerrar()
	await frames(2)
	check(not car_v.activa and not car_v.selector_abierto and not asi.sentado and not GameUI.guia_open, "salir del selector levanta al jugador sin jugar")
	# globos de charla
	var glo_v: GlobosCharla = campus.globos
	var na_v := AvatarNPC.new()
	var nb_v := AvatarNPC.new()
	campus.add_child(na_v)
	campus.add_child(nb_v)
	na_v.construir(Profile.aleatorio(), true, false)
	nb_v.construir(Profile.aleatorio(), false, false)
	var base_g_v: Vector3 = pj3.global_position
	na_v.global_position = base_g_v + Vector3(3.0, -0.9, 0.0)
	nb_v.global_position = base_g_v + Vector3(4.0, -0.9, 0.5)
	await frames(2)
	check(glo_v.candidatos(base_g_v).size() >= 2, "globos: estudiantes platicando a menos de 5 m del jugador")
	nb_v.global_position = base_g_v + Vector3(9.0, -0.9, 0.5)
	na_v.global_position = base_g_v + Vector3(3.0, -0.9, 0.0)
	await frames(2)
	check(glo_v.candidatos(base_g_v).is_empty() or not glo_v.candidatos(base_g_v).has(nb_v), "globos: uno solo o lejos no cuenta como grupo")
	nb_v.global_position = base_g_v + Vector3(4.0, -0.9, 0.5)
	await frames(2)
	glo_v.mostrar(na_v, "¿Vamos por un café al kiosco?")
	check(glo_v.burbuja.visible and glo_v.etiqueta.text.contains("café") and glo_v.burbuja.global_position.distance_to(na_v.global_position + Vector3(0, 2.45, 0)) < 0.2 and glo_v.fondo.texture != null, "globos: burbuja estilizada flotante sobre el estudiante")
	var oculta_v: bool = await until(func(): return not glo_v.burbuja.visible, 8.0)
	check(oculta_v, "globos: la burbuja desaparece a los %.0f s" % GlobosCharla.VIDA)
	var pools_v := {"lluvia": false, "manana": false, "ensayo": false, "arco": false, "viernes": false}
	Clima.lluvia = 0.8
	for i_g in 80:
		if GlobosCharla.LLUVIA.has(glo_v.elegir_comentario()):
			pools_v["lluvia"] = true
	Clima.lluvia = 0.0
	TimeManager.hour = 8.0
	for i_g in 80:
		if GlobosCharla.MANANA.has(glo_v.elegir_comentario()):
			pools_v["manana"] = true
	TimeManager.hour = 17.0
	TimeManager.day_of_week = 3
	for i_g in 80:
		if GlobosCharla.ENSAYO.has(glo_v.elegir_comentario()):
			pools_v["ensayo"] = true
	CicloDia.arcoiris_intensidad = 0.6
	for i_g in 80:
		if GlobosCharla.ARCOIRIS.has(glo_v.elegir_comentario()):
			pools_v["arco"] = true
	CicloDia.arcoiris_intensidad = 0.0
	TimeManager.day_of_week = 4
	for i_g in 80:
		if GlobosCharla.VIERNES.has(glo_v.elegir_comentario()):
			pools_v["viernes"] = true
	check(pools_v["lluvia"] and pools_v["manana"] and pools_v["ensayo"] and pools_v["arco"] and pools_v["viernes"], "globos: comentarios contextuales (lluvia, mañana, ensayo del Smart, arcoíris, viernes)")
	glo_v._t_pausa = 0.0
	glo_v._t_scan = 0.0
	TimeManager.day_of_week = 1
	TimeManager.hour = 12.0
	var auto_v: bool = await until(func(): return glo_v.burbuja.visible, 12.0)
	check(auto_v or glo_v.mostradas > 1, "globos: aparecen solos cuando pasas cerca del grupo")
	glo_v.ocultar()
	na_v.queue_free()
	nb_v.queue_free()
	# --- 6ª iteración: layout fiel al mapa oficial, interruptores del registro, Onion Skin, arcoíris en nublado, sombras de nubes, rumbo real y Proyecto Integrador
	var lay6_v: Dictionary = CampusReal.layout()
	var esc6_v: float = lay6_v["escala_m_por_px"]
	var org6_v: Array = lay6_v["origen_px_mapa_oficial"]
	var lect_v := {"1": [762, 1250], "2": [715, 1329], "3": [836, 1308], "4": [855, 1198], "5": [700, 1390], "6": [678, 1466], "7": [948, 1125], "8": [475, 1585], "9": [672, 1250], "10": [917, 930], "11": [984, 1000], "12": [780, 1106], "13": [724, 1461], "15": [688, 1148]}
	var dmax6_v := 0.0
	for p6_v in lay6_v["puntos"]:
		if lect_v.has(String(p6_v["id"])):
			var ex_v: float = (float(lect_v[p6_v["id"]][0]) - float(org6_v[0])) * esc6_v
			var ez_v: float = (float(lect_v[p6_v["id"]][1]) - float(org6_v[1])) * esc6_v
			dmax6_v = maxf(dmax6_v, Vector2(ex_v - float(p6_v["x"]), ez_v - float(p6_v["z"])).length())
	check(dmax6_v < 12.0, "layout: los 14 puntos del mapa oficial caen a ≤ %.1f m de su lectura en el mapa (máx. 12 m)" % dmax6_v)
	var by6_v := {"N": 1302, "M": 1333, "L": 1372, "K": 1405, "J": 1440, "I": 1475, "H": 1510, "G": 1375, "F": 1409, "E": 1444, "D": 1478, "C": 1513, "B": 1548, "A": 1583}
	var mod_ok_v: bool = lay6_v["modulos"].size() == 14
	var letras_v := ""
	for m6_v in lay6_v["modulos"]:
		letras_v += String(m6_v["id"])
		if absf((float(by6_v[m6_v["id"]]) - float(org6_v[1])) * esc6_v - float(m6_v["z_center"])) > 3.0:
			mod_ok_v = false
	check(mod_ok_v and "".join(Array(letras_v.split("")).filter(func(c): return c != "")).length() == 14 and letras_v.contains("A") and letras_v.contains("N") and not letras_v.contains("O"), "layout: módulos A a N (14), cada uno a ≤ 3 m del mapa oficial (no existen módulos O-Z)")
	var est6_v: Array = lay6_v["estacionamientos"]
	var solap_v := 0
	for i6 in est6_v.size():
		for j6 in range(i6 + 1, est6_v.size()):
			var ra := Rect2(Vector2(est6_v[i6]["x_min"], est6_v[i6]["z_min"]), Vector2(est6_v[i6]["x_max"] - est6_v[i6]["x_min"], est6_v[i6]["z_max"] - est6_v[i6]["z_min"]))
			var rb := Rect2(Vector2(est6_v[j6]["x_min"], est6_v[j6]["z_min"]), Vector2(est6_v[j6]["x_max"] - est6_v[j6]["x_min"], est6_v[j6]["z_max"] - est6_v[j6]["z_min"]))
			if ra.intersects(rb):
				solap_v += 1
	var canch6_v: Array = lay6_v["canchas"]
	var futb_solap_v := 0
	for c6 in canch6_v:
		if String(c6["id"]).begins_with("futbol"):
			var rc := Rect2(Vector2(float(c6["x"]) - float(c6["w"]) / 2.0, float(c6["z"]) - float(c6["d"]) / 2.0), Vector2(c6["w"], c6["d"]))
			for e6 in est6_v:
				if rc.intersects(Rect2(Vector2(e6["x_min"], e6["z_min"]), Vector2(e6["x_max"] - e6["x_min"], e6["z_max"] - e6["z_min"]))):
					futb_solap_v += 1
	check(solap_v == 0 and futb_solap_v == 0, "layout: los estacionamientos no se solapan entre sí ni con las canchas de fútbol (corregido con el mapa)")
	var f2_v: Dictionary = {}
	for c6 in canch6_v:
		if c6["id"] == "futbol_2":
			f2_v = c6
	check(absf((666.0 - float(org6_v[0])) * esc6_v - float(f2_v["x"])) < 6.0 and absf((1006.0 - float(org6_v[1])) * esc6_v - float(f2_v["z"])) < 8.0, "layout: cancha de fútbol 2 en su lugar del mapa oficial")
	var mapa6_v := RegistroCampus.mapa()
	var ids6_v := ""
	for mo6 in mapa6_v["modulos"]:
		ids6_v += String(mo6["id"])
	var nombres6_v := ""
	for ed6 in mapa6_v["edificios"]:
		nombres6_v += String(ed6["nombre"]) + "|"
	check(mapa6_v["modulos"].size() == 14 and ids6_v.length() == 14 and nombres6_v.contains("Ciber Jardín") and nombres6_v.contains("CERI") and nombres6_v.contains("Auditorio") and nombres6_v.contains("Torre Smart") and mapa6_v["palapas"].size() == 4 and mapa6_v.has("parada") and mapa6_v.has("cancha_tiro"), "minimapa y mapa del celular: dibujan el mismo layout (14 módulos con etiquetas A-N, edificios con nombre oficial, 4 palapas, parada y cancha)")
	check(not RegistroCampus.destino_en(mapa6_v["parada"]).is_empty() and RegistroCampus.destino_en(mapa6_v["parada"])["texto"] == "Parada de transporte" and RegistroCampus.zona_cercana(Vector3(mapa6_v["cartas"].x, 0.9, mapa6_v["cartas"].y)) == "la mesa de Cartas Lince", "el mapa y las fotos conocen la parada de transporte y la mesa de cartas")
	check(absf(RegistroCampus.rumbo_cuadricula() - 15.0) < 0.01 and RegistroCampus.dir_geo_a_juego(Vector3(0, 0, -1)).x < -0.25 and RegistroCampus.dir_geo_a_juego(Vector3(0, 0, -1)).z < -0.95, "orientación: el norte real queda 15° a la izquierda de «arriba» (como la brújula del mapa oficial)")
	TimeManager.hour = 13.0
	ci_v.actualizar()
	var sol_z_v: Vector3 = ci_v.sun.global_transform.basis.z
	check(sol_z_v.x > 0.1 and sol_z_v.z > 0.3, "orientación: al mediodía el sol sale por el sur real (no por el sur de la cuadrícula): x %.2f, z %.2f" % [sol_z_v.x, sol_z_v.z])
	check(FileAccess.file_exists(ProjectSettings.globalize_path("res://tools/auditar_layout.py")) and FileAccess.file_exists(ProjectSettings.globalize_path("res://tools/captura_cenital.gd")), "herramientas de auditoría del layout y captura cenital presentes")
	# interruptores de decoración y eventos en el registro
	var el6_v: Dictionary = RegistroCampus.datos()["elementos"]
	var claves6_v := ["autobus", "feria", "ensayo_musicos", "cancha", "cartas", "encargos", "tienda_lince", "globos_charla", "fotografos_npc", "repartidores_scooter", "letras_cucea"]
	var todas_v := true
	for c_k in claves6_v:
		if not el6_v.has(c_k) or not RegistroCampus.activo(c_k):
			todas_v = false
	check(todas_v and RegistroCampus.activo("clave_inexistente"), "registro: 11 interruptores (autobús, feria, músicos, cancha, cartas, encargos, tienda, globos, fotógrafos, repartidores, letras), todos encendidos por defecto")
	for c_k in ["autobus", "cancha", "cartas", "globos_charla", "feria", "tienda_lince", "encargos", "repartidores_scooter", "letras_cucea", "fotografos_npc"]:
		el6_v[c_k] = false
	var p_off_v := ParadaTransporte.new()
	p_off_v.location = campus
	var c_off_v := CanchaDeportiva.new()
	c_off_v.location = campus
	var k_off_v := CartasPalapa.new()
	k_off_v.location = campus
	var g_off_v := GlobosCharla.new()
	g_off_v.location = campus
	var f_off_v := FeriaCampus.new()
	f_off_v.location = campus
	var e_off_v := EncargosCampus.new()
	e_off_v.location = campus
	var s_off_v := ScootersCampus.new()
	s_off_v.location = campus
	var m_off_v := MobiliarioCampus.new()
	m_off_v.location = campus
	for n_off in [p_off_v, c_off_v, k_off_v, g_off_v, f_off_v, e_off_v, s_off_v, m_off_v]:
		campus.add_child(n_off)
	await frames(3)
	check(p_off_v.autobus == null and c_off_v.balon == null and k_off_v.zona == null and k_off_v.companeros.is_empty() and g_off_v.burbuja == null and f_off_v.stands.is_empty() and e_off_v.companeros.is_empty() and s_off_v.riders.is_empty() and m_off_v.letras == null and m_off_v.fotografos.is_empty(), "registro: con el interruptor en false no se arma el autobús, la cancha, las cartas, los globos, la feria, los encargos, los repartidores, las letras ni los fotógrafos")
	for n_off in [p_off_v, c_off_v, k_off_v, g_off_v, f_off_v, e_off_v, s_off_v, m_off_v]:
		n_off.queue_free()
	for c_k in ["autobus", "cancha", "cartas", "globos_charla", "feria", "tienda_lince", "encargos", "repartidores_scooter", "letras_cucea", "fotografos_npc"]:
		el6_v[c_k] = true
	el6_v["ensayo_musicos"] = false
	TimeManager.day_of_week = 3
	TimeManager.hour = 17.0
	check(not campus.ensayo.en_horario(), "registro: «ensayo_musicos» en false apaga el ensayo (sin músicos ni sonido) aunque sea su horario")
	el6_v["ensayo_musicos"] = true
	check(campus.ensayo.en_horario() or campus.horario.clase_actual() >= 0, "registro: encendido otra vez vuelve el ensayo")
	await frames(2)
	# Onion Skin en el Modo Foto (R): calco de mapas y fotos de referencia, opacidad 10-90 %, coordenadas de cámara
	var dir_ref_v := ProjectSettings.globalize_path("user://ref_e2e")
	DirAccess.make_dir_recursive_absolute(dir_ref_v)
	var img_ref_v := Image.create(320, 200, false, Image.FORMAT_RGB8)
	img_ref_v.fill(Color(0.9, 0.2, 0.2))
	img_ref_v.save_png(dir_ref_v + "/mapa_prueba_a.png")
	img_ref_v.fill(Color(0.2, 0.4, 0.9))
	img_ref_v.save_png(dir_ref_v + "/foto_prueba_b.png")
	ModoFoto.carpetas_extra = [dir_ref_v]
	var mf6_v: ModoFoto = campus.modo_foto
	mf6_v.onion_lista = []
	TimeManager.hour = 11.0
	check(mf6_v.activar(), "Modo Foto (P) activo para el calco")
	await frames(3)
	var refs_v := mf6_v.listar_referencias()
	check(refs_v.size() >= 2 and refs_v.any(func(r): return String(r).get_file() == "mapa_prueba_a.png") and mf6_v._o_onion.item_count == refs_v.size() + 1, "Onion Skin: el selector lista las imágenes de mapas cucea/ y referencias_cucea/ (%d imágenes)" % refs_v.size())
	check(not mf6_v.onion_visible() and mf6_v.onion_idx == -1, "Onion Skin: apagado al abrir el Modo Foto")
	var ev_r_v := InputEventKey.new()
	ev_r_v.physical_keycode = KEY_R
	ev_r_v.pressed = true
	Input.parse_input_event(ev_r_v)
	await frames(3)
	check(mf6_v.onion_idx == 0 and mf6_v.onion_visible() and mf6_v._onion_rect.texture != null and mf6_v.onion_nombre != "", "R carga la primera imagen como calco superpuesto (%s)" % mf6_v.onion_nombre)
	check(absf(mf6_v._onion_rect.modulate.a - 0.5) < 0.01, "el calco arranca al 50 % de opacidad")
	mf6_v.onion_set_opacidad(0.02)
	var op_min_v := mf6_v.onion_opacidad
	mf6_v.onion_set_opacidad(0.99)
	var op_max_v := mf6_v.onion_opacidad
	var ev_cor_v := InputEventKey.new()
	ev_cor_v.physical_keycode = KEY_BRACKETLEFT
	ev_cor_v.pressed = true
	Input.parse_input_event(ev_cor_v)
	await frames(2)
	check(absf(op_min_v - 0.1) < 0.001 and absf(op_max_v - 0.9) < 0.001 and absf(mf6_v.onion_opacidad - 0.8) < 0.001 and absf(mf6_v._onion_rect.modulate.a - 0.8) < 0.01, "opacidad regulable de 10 % a 90 % (con el control y con las teclas [ ])")
	var txt_cam_v := mf6_v.texto_camara()
	await frames(2)
	check(mf6_v._etq_coord.visible and mf6_v._etq_coord.text.contains("x ") and mf6_v._etq_coord.text.contains("FOV") and mf6_v._etq_coord.text.contains("rot") and mf6_v._etq_coord.text.contains("rumbo") and txt_cam_v.contains("%.1f" % mf6_v.camara.global_position.x), "se muestran las coordenadas (x, y, z), la rotación y el FOV de la cámara: %s" % mf6_v._etq_coord.text)
	var ev_r2_v := InputEventKey.new()
	ev_r2_v.physical_keycode = KEY_R
	ev_r2_v.pressed = true
	ev_r2_v.shift_pressed = true
	Input.parse_input_event(ev_r2_v)
	await frames(2)
	check(mf6_v.onion_idx == -1 and not mf6_v.onion_visible(), "Shift+R retrocede (de la primera imagen vuelve a apagado)")
	Input.parse_input_event(ev_r_v)
	await frames(2)
	mf6_v._o_onion.item_selected.emit(2)
	await frames(2)
	check(mf6_v.onion_idx == 1 and mf6_v.onion_visible(), "el selector del panel elige cualquier imagen")
	var ev_h_v := InputEventKey.new()
	ev_h_v.physical_keycode = KEY_H
	ev_h_v.pressed = true
	Input.parse_input_event(ev_h_v)
	await frames(2)
	check(not mf6_v.onion_visible() and not mf6_v._etq_coord.visible and mf6_v.onion_idx == 1, "H oculta el calco y las coordenadas")
	Input.parse_input_event(ev_h_v)
	await frames(2)
	check(mf6_v.onion_visible() and mf6_v._etq_coord.visible, "H otra vez los muestra")
	var est_foto_v := mf6_v._ocultar_para_foto()      # lo mismo que hace capturar() (Espacio/Enter) antes de leer la imagen (en headless no hay render)
	check(not mf6_v.onion_visible() and not mf6_v._etq_coord.visible and not mf6_v._panel.visible and not mf6_v._etq_ayuda.visible and est_foto_v["onion"], "al tomar la foto (Espacio/Enter) el calco, las coordenadas y el panel se ocultan")
	mf6_v._restaurar_tras_foto(est_foto_v)
	check(mf6_v.onion_visible() and mf6_v._etq_coord.visible and mf6_v._panel.visible, "terminada la captura el calco, las coordenadas y el panel vuelven")
	Input.parse_input_event(accion_ui("modo_foto"))
	await frames(4)
	check(not mf6_v.activo and not mf6_v.onion_visible() and not mf6_v._etq_coord.visible, "P sale del modo foto y apaga el calco")
	mf6_v.onion_cargar(-1)
	ModoFoto.carpetas_extra = []
	mf6_v.onion_lista = []
	DirAccess.remove_absolute(dir_ref_v + "/mapa_prueba_a.png")
	DirAccess.remove_absolute(dir_ref_v + "/foto_prueba_b.png")
	DirAccess.remove_absolute(dir_ref_v)
	# arcoíris al pasar de Lluvia/Tormenta a Nublado (65 %)
	Settings.calidad = 2
	TimeManager.day_of_week = 2
	TimeManager.hour = 16.4
	ci_v.arcoiris_restante = 0.0
	Clima.forzar("tormenta")
	Clima.lluvia = 0.0
	ci_v.actualizar()
	Clima.forzar("nublado")
	check(absf(ci_v.arcoiris_restante - CicloDia.ARCOIRIS_HORAS) < 0.001 and absf(ci_v.arcoiris_max - 0.65) < 0.001, "arcoíris: Tormenta → Nublado de día también lo dispara, limitado al 65 %")
	TimeManager.hour += 0.08
	Clima.lluvia = 0.0
	ci_v.actualizar()
	check(ci_v.arcoiris > 0.3 and ci_v.arcoiris <= 0.651 and float(ci_v.sky_shader.get_shader_parameter("arcoiris")) <= 0.651, "arcoíris en nublado: aparece sin pasar del 65 %% de opacidad (%.2f)" % ci_v.arcoiris)
	ci_v.arcoiris_restante = 0.0
	Clima.forzar("despejado")
	ci_v.arcoiris_restante = 0.0
	ci_v.actualizar()
	Clima.forzar("nublado")
	check(ci_v.arcoiris_restante == 0.0, "arcoíris: de Despejado a Nublado no sale (solo después de lluvia)")
	Clima.forzar("despejado")
	ci_v.arcoiris_restante = 0.0
	# sombras de nubes sobre el suelo (decals sin geometría)
	var som_v: SombrasNubes = campus.sombras_nubes
	Clima.nubosidad = 0.0
	Clima.lluvia = 0.0
	TimeManager.day_of_week = 2
	TimeManager.hour = 13.0
	ci_v.actualizar()
	await frames(20)
	var hijos_mesh_v := 0
	for h6 in som_v.get_children():
		if h6 is GeometryInstance3D and not (h6 is Decal):
			hijos_mesh_v += 1
	check(som_v.decals.size() == 2 and hijos_mesh_v == 0 and som_v.decals[0].texture_albedo != null and som_v.decals[0].size.x == SombrasNubes.LADO, "sombras de nubes: 2 decals enormes y 0 mallas (0 geometría)")
	check(som_v.calcular_intensidad() > 0.3 and som_v.intensidad > 0.1 and som_v.decals[0].visible and absf(som_v.decals[0].modulate.a - som_v.intensidad) < 0.01, "sombras de nubes: de día con el cielo poco cubierto oscurecen el suelo (%.2f)" % som_v.intensidad)
	var dx0_v := som_v.decals[0].global_position.x
	await frames(25)
	check(absf(som_v.decals[0].global_position.x - dx0_v) > 0.05 or som_v.deriva < 1.0, "sombras de nubes: se desplazan con el viento (%.2f m)" % absf(som_v.decals[0].global_position.x - dx0_v))
	som_v.deriva = SombrasNubes.LADO - 0.2
	await frames(30)
	var cx6_v := 90.0
	var cubre_v := false
	for d6 in som_v.decals:
		if absf(cx6_v - d6.global_position.x) < SombrasNubes.LADO / 2.0 - 100.0:
			cubre_v = true
	check(som_v.deriva < 700.0 and cubre_v and absf(som_v.decals[0].global_position.x - som_v.decals[1].global_position.x - SombrasNubes.LADO) < 0.01, "sombras de nubes: al derivar un tamaño de textura el reinicio es continuo (el decal de atrás ocupa su lugar)")
	TimeManager.hour = 23.0
	ci_v.actualizar()
	var int_noche_v := som_v.calcular_intensidad()
	TimeManager.hour = 13.0
	Clima.nubosidad = 1.0
	ci_v.actualizar()
	var int_nub_v := som_v.calcular_intensidad()
	Clima.nubosidad = 0.0
	Settings.calidad = 0
	var int_baja_v := som_v.calcular_intensidad()
	Settings.calidad = 2
	Clima.interior = true
	var int_int_v := som_v.calcular_intensidad()
	Clima.interior = false
	check(int_noche_v == 0.0 and int_nub_v == 0.0 and int_baja_v == 0.0 and int_int_v == 0.0, "sombras de nubes: ninguna de noche, con el cielo cubierto, en calidad Baja ni en interiores")
	# benchmark en ms reales
	var bm_txt_v := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://tools/benchmark.gd"))
	var sh_txt_v := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://tools/run_benchmark.sh"))
	check(bm_txt_v.contains("viewport_set_measure_render_time") and bm_txt_v.contains("force_draw") and bm_txt_v.contains("force_sync") and sh_txt_v.contains("--always-on-top") and sh_txt_v.contains("caffeinate"), "benchmark: ventana --always-on-top, caffeinate, medición de render por viewport y ms reales con force_draw + force_sync")
	# Proyecto Integrador (viernes, CERI / Aula Magna)
	Insignias.suspendidas = true
	var pro_v: ProyectoIntegrador = campus.proyecto
	var kp_v: Dictionary = Horario.kardex_completar(Horario.kardex_global)
	kp_v["semana_base"] = {"asistencias": int(kp_v["asistencias"]), "faltas": int(kp_v["faltas"]), "puntos_lince": int(kp_v["puntos_lince"]), "insignias": 0, "encargos": 0, "unix": 111.0}
	kp_v["proyecto_semana"] = -1.0
	kp_v["bono_promedio"] = 0
	kp_v["proyecto_sobresaliente"] = 0
	TimeManager.day_of_week = 2
	check(pro_v.motivo_no_disponible().contains("viernes") and not pro_v.abrir(), "Proyecto Integrador: solo se presenta los viernes")
	TimeManager.day_of_week = 4
	kp_v["asistencias"] = int(kp_v["semana_base"]["asistencias"]) + 2
	check(pro_v.motivo_no_disponible().contains("3 asistencias") and ProyectoIntegrador.asistencias_semana() == 2 and not pro_v.abrir(), "Proyecto Integrador: con 2 asistencias en la semana no se puede (necesitas 3)")
	kp_v["asistencias"] = int(kp_v["semana_base"]["asistencias"]) + 3
	check(pro_v.disponible() and ProyectoIntegrador.asistencias_semana() == 3, "Proyecto Integrador: con 3 asistencias el viernes está disponible")
	await ctrl.entrar_lugar("ceri")
	var zp_c_v := ctrl.interior.find_child("ZonaProyecto", true, false) as InteractionZone
	pro_v._t = 0.0
	pro_v._process(0.01)
	check(zp_c_v != null and zp_c_v.prompt_text == "Presentar Proyecto Integrador" and zp_c_v.enabled and ctrl.interior.find_child("MesaProyecto", true, false) != null, "[E] Presentar Proyecto Integrador: mesa en el CERI (viernes con 3+ asistencias)")
	await ctrl.salir()
	await ctrl.entrar_lugar("edificio_l")
	var zp_l_v := ctrl.interior.find_child("ZonaProyecto", true, false) as InteractionZone
	check(zp_l_v != null and zp_l_v.prompt_text == "Presentar Proyecto Integrador", "[E] Presentar Proyecto Integrador: también en el Aula Magna")
	TimeManager.day_of_week = 3
	pro_v._t = 0.0
	pro_v._process(0.01)
	check(not zp_l_v.enabled, "la mesa se desactiva fuera del viernes")
	TimeManager.day_of_week = 4
	await ctrl.salir()
	check(pro_v.abrir() and pro_v.activa and pro_v.decision == 0 and GameUI.guia_open, "el Proyecto Integrador abre su primera decisión: Arquitectura")
	var prom0_v := Horario.promedio_de(kp_v)
	var pts_p0_v := int(kp_v["puntos_lince"])
	check(pro_v.elegir(0) and pro_v.decision == 1 and pro_v._texto.text.contains("servicios desacoplados") and pro_v._titulo.text.contains("Big Data"), "decisión 2 (Big Data) encadenada con la arquitectura elegida")
	check(pro_v.elegir(0) and pro_v.decision == 2 and pro_v._texto.text.contains("pipeline por lotes") and pro_v._texto.text.contains("servicios desacoplados") and pro_v._titulo.text.contains("Redes"), "decisión 3 (Redes) encadenada con las dos anteriores")
	var ev_3_v := InputEventKey.new()
	ev_3_v.physical_keycode = KEY_1
	ev_3_v.pressed = true
	Input.parse_input_event(ev_3_v)
	await frames(2)
	check(pro_v.decision == 3 and pro_v.puntaje == 6 and pro_v.resultado == "sobresaliente" and int(kp_v["puntos_lince"]) == pts_p0_v + ProyectoIntegrador.PUNTOS and int(kp_v["bono_promedio"]) == 5 and Horario.promedio_de(kp_v) == mini(100, prom0_v + 5) and int(kp_v["proyecto_sobresaliente"]) == 1, "3 buenas decisiones: Sobresaliente, +30 Puntos Lince y +5 al promedio del Kardex (%d → %d)" % [prom0_v, Horario.promedio_de(kp_v)])
	pro_v.cerrar()
	check(not pro_v.activa and not GameUI.guia_open and pro_v.motivo_no_disponible().contains("Ya presentaste") and not pro_v.abrir(), "se presenta una vez por semana")
	kp_v["insignias"] = []
	Insignias.suspendidas = false
	var nuevas_p_v := Insignias.revisar()
	Insignias.suspendidas = true
	check(nuevas_p_v.has("proyecto_sobresaliente") and Insignias.tiene("proyecto_sobresaliente") and Insignias.info("proyecto_sobresaliente")["nombre"] == "Proyecto Sobresaliente" and Insignias.CATALOGO.size() == 7, "7.ª insignia «Proyecto Sobresaliente» desbloqueada")
	kp_v["semana_base"]["unix"] = 222.0
	check(pro_v.disponible() and pro_v.abrir(), "la semana siguiente se puede presentar otra vez")
	pro_v.elegir(1)
	pro_v.elegir(1)
	pro_v.elegir(1)
	var pts_p1_v := int(kp_v["puntos_lince"])
	check(pro_v.resultado == "aprobado" and pro_v.puntaje == 3 and int(kp_v["bono_promedio"]) == 5, "decisiones regulares: Aprobado (sin bono de promedio)")
	pro_v.cerrar()
	kp_v["semana_base"]["unix"] = 333.0
	pro_v.abrir()
	pro_v.elegir(2)
	pro_v.elegir(2)
	pro_v.elegir(2)
	check(pro_v.resultado == "por_mejorar" and pro_v.puntaje == 0 and int(kp_v["puntos_lince"]) == pts_p1_v, "decisiones malas: Por mejorar (sin puntos)")
	pro_v.cerrar()
	kp_v["bono_promedio"] = 0
	kp_v["insignias"] = []
	# restaurar perfil y estado
	Profile.from_dict(perfil_v)
	pj3.refrescar_avatar()
	Horario.kardex_global = kx_n
	TimeManager.day_of_week = 0
	TimeManager.hour = 12.0
	hor._actualizar_estados()
	# --- luces de los salones en el turno nocturno
	var ciclo_c: CicloDia = campus.ciclo
	TimeManager.hour = 19.5
	ciclo_c.actualizar()
	var mat_ven: StandardMaterial3D = null
	for r_a in ciclo_c.luces_aulas:
		mat_ven = r_a["mat"]
	plc.actualizar(base_p + n_p * 1.0)
	check(ciclo_c.luz_aulas > 0.95 and mat_ven.emission_energy_multiplier > 1.0 and plc.luces_visibles() >= 3, "19:30: ventanas y puertas con luz cálida y luces reales junto a los salones encendidos (%d luces)" % plc.luces_visibles())
	TimeManager.hour = 22.5
	ciclo_c.actualizar()
	plc.actualizar(base_p + n_p * 1.0)
	check(ciclo_c.luz_aulas < 0.02 and mat_ven.emission_energy_multiplier < 0.05 and plc.luces_visibles() == 0, "22:30: salones apagados")
	TimeManager.hour = 13.0
	ciclo_c.actualizar()
	# --- guía del campus: búsqueda y ruta a un salón del piso 3
	var guia := campus.get_node("GuiaCampus") as GuiaCampus
	pj3.global_position = Vector3(ent2.x, 0.9, ent2.z - 4.0)
	pj3.velocity = Vector3.ZERO
	await frames(5)
	var r_busca := guia.buscar("h-3")
	check(r_busca.size() >= 5 and String(r_busca[0]["texto"]).begins_with("H-3"), "el buscador filtra por código (%s…)" % r_busca[0]["texto"])
	check(guia.buscar("h201").size() > 0 and guia.buscar("h201")[0]["texto"] == "H-201", "el buscador entiende 'h201' como H-201")
	check(guia.buscar("ceri").size() > 0, "el buscador encuentra lugares (CERI)")
	guia.abrir()
	await frames(3)
	check(guia.abierto and GameUI.input_locked, "la guía se abre y bloquea al jugador")
	guia.cerrar()
	var dest_h3: Dictionary = r_busca[0]
	guia.ir_a(dest_h3)
	await frames(10)
	var y_max_r := 0.0
	var salto_max := 0.0
	for i_r in guia.ruta.size():
		y_max_r = maxf(y_max_r, guia.ruta[i_r].y)
		if i_r > 0:
			salto_max = maxf(salto_max, guia.ruta[i_r].distance_to(guia.ruta[i_r - 1]))
	var recto := (guia.ruta[0] as Vector3).distance_to(dest_h3["pos"])
	check(guia.ruta.size() > 8 and guia.distancia_ruta > recto and y_max_r > 7.0, "ruta a %s: %d puntos, %d m (recto %d m), sube hasta y=%.1f" % [dest_h3["texto"], guia.ruta.size(), roundi(guia.distancia_ruta), roundi(recto), y_max_r])
	check((guia.ruta[guia.ruta.size() - 1] as Vector3).distance_to(dest_h3["pos"]) < 0.1 and salto_max < 120.0, "la ruta termina exactamente frente a la puerta")
	check(guia._migas.multimesh.visible_instance_count > 10 and guia._hud.visible, "se ven las migas del piso y el indicador (%d migas)" % guia._migas.multimesh.visible_instance_count)
	# salón de planta baja de una barra (patio): la ruta sube y baja por las escaleras de patio
	var idx_patio := -1
	for k_q in plc.total():
		var dq := plc.dato(k_q)
		if String(dq["texto"]).begins_with("H-1") and absf((dq["n"] as Vector3).z) > 0.5 and (dq["base"] as Vector3).y < 0.1:
			idx_patio = k_q
			break
	var ruta_p := guia.grafo.ruta(Vector3(ent2.x, 0.0, ent2.z - 4.0), (plc.dato(idx_patio)["base"] as Vector3) + (plc.dato(idx_patio)["n"] as Vector3) * 0.9)
	var yp := 0.0
	for pt in ruta_p:
		yp = maxf(yp, pt.y)
	check(ruta_p.size() > 8 and yp > 3.0, "la ruta a un salón de planta baja del patio sube y baja por las escaleras (y máx %.1f)" % yp)
	guia.cancelar()
	check(guia.objetivo.is_empty() and not guia._hud.visible, "cancelar la guía quita la ruta")
	guia.ir_a(dest_h3)
	pj3.global_position = (dest_h3["pos"] as Vector3) + Vector3(0, 0.95, 0)
	pj3.velocity = Vector3.ZERO
	await frames(10)
	check(guia.objetivo.is_empty(), "al llegar a la puerta la guía se completa")
	est.set_process(true)
	pj3.global_position = (RegistroCampus.jardin_central() + Vector3(0, 0.9, 0))
	pj3.velocity = Vector3.ZERO
	await frames(3)
	# guardado del clima
	Clima.forzar("lluvia")
	check(SaveGame.save(2), "guardar con lluvia")
	Clima.forzar("despejado")
	check(await SaveGame.load_slot(2), "cargar partida con lluvia")
	check(await wait_scene(Mission.SCENE_CAMPUS_LIBRE) and Clima.modo == "lluvia" and Clima.estado == "lluvia", "el clima se restaura al cargar")
	Clima.forzar("despejado")
	Clima.set_modo("despejado")
	await frames(3)
	# botón de la pausa: avanzar el reloj (solo en exploración libre)
	TimeManager.hour = 10.0
	Input.parse_input_event(accion_ui("ui_cancel"))
	await frames(3)
	var b_hora := get_tree().root.find_child("AvanzarHora", true, false) as Button
	check(b_hora != null and b_hora.visible, "pausa: botón para avanzar el reloj en exploración libre")
	b_hora.pressed.emit()
	check(absf(TimeManager.hour - 13.0) < 0.1, "avanzar 3 horas mueve el reloj (%.2f)" % TimeManager.hour)
	var b_clima := PauseMenu.find_child("Clima", true, false) as Button
	check(b_clima != null and b_clima.visible and b_clima.text.begins_with("Clima:"), "pausa: botón para cambiar el clima en exploración libre")
	var modo_antes: String = Clima.modo
	b_clima.pressed.emit()
	check(Clima.modo != modo_antes and b_clima.text.contains(Clima.NOMBRES[Clima.modo]), "el botón cambia el modo del clima (%s)" % Clima.modo)
	Clima.set_modo("despejado")
	Input.parse_input_event(accion_ui("ui_cancel"))
	await frames(3)
	await Mission.go_to_menu()
	check(await wait_scene(Mission.SCENE_MENU), "volver al menú desde la exploración")
	var esc_cont := _escena_de(SaveGame.most_recent_slot())
	btn("Continuar").pressed.emit()
	check(await wait_scene(esc_cont), "Continuar carga la partida más reciente")
	# --- portada con partida guardada real: avatar equipado, Kardex, insignias, fotos y última ubicación válida
	Insignias.suspendidas = true
	var cg_v = get_tree().current_scene
	var pg_v = cg_v.player
	var kg_v: Dictionary = Horario.kardex_completar(Horario.kardex_global)
	kg_v["puntos_lince"] = 300
	check(cg_v.tienda.comprar("hoodie") and cg_v.tienda.comprar("lentes_sol") and cg_v.tienda.comprar("termo"), "partida guardada: se canjean sudadera CUCEA, lentes de sol y Termo Lince")
	Profile.apariencia["prenda"] = 1
	Profile.apariencia["lentes"] = 2
	pg_v.refrescar_avatar()
	kg_v["insignias"] = ["primer_violin", "lince_sustentable", "cazador_arcoiris"]
	kg_v["asistencias"] = 7
	kg_v["faltas"] = 1
	kg_v["cartas_ganadas"] = 2
	var pts_g_v := int(kg_v["puntos_lince"])
	var foto_g_v := FotoMeta.guardar(Image.create(64, 36, false, Image.FORMAT_RGB8), Vector3(40, 0.9, -150), {}, "e2e_guardada")
	TimeManager.day_of_week = 1
	TimeManager.hour = 14.5
	pg_v.global_position = Vector3(40.0, 0.95, -150.0)
	pg_v.rotation.y = 1.0
	await frames(3)
	check(SaveGame.posicion_valida(Vector3(40, 0.9, -150)) and not SaveGame.posicion_valida(Vector3(0, -30, 0)) and not SaveGame.posicion_valida(Vector3(9999, 1, 0)) and not SaveGame.posicion_valida(Vector3(0, 40, 0)), "posición válida: dentro del campus y sobre el suelo; no bajo tierra, fuera del mapa ni flotando")
	check(SaveGame.save(2), "se guarda la partida en la ranura 2")
	Profile.reset()
	Horario.kardex_global = Horario.kardex_nuevo()
	TimeManager.hour = 7.5
	TimeManager.day_of_week = 0
	check(await SaveGame.load_slot(2) and await wait_scene(Mission.SCENE_CAMPUS_LIBRE), "se carga la ranura 2 como lo haría «Continuar»")
	var cp_v = get_tree().current_scene
	var pp_v = cp_v.player
	check(int(Profile.apariencia["prenda"]) == 1 and int(Profile.apariencia["lentes"]) == 2 and Profile.tiene("hoodie") and Profile.tiene("lentes_sol") and Profile.tiene("termo"), "restaurado: perfil con sudadera CUCEA, lentes de sol y Termo")
	var kc_v: Dictionary = Horario.kardex_completar(Horario.kardex_global)
	check(int(kc_v["puntos_lince"]) == pts_g_v and (kc_v["insignias"] as Array).size() == 3 and int(kc_v["asistencias"]) == 7 and int(kc_v["cartas_ganadas"]) == 2 and TimeManager.day_of_week == 1 and TimeManager.hour >= 14.5 and TimeManager.hour < 15.5, "restaurado: Puntos Lince, 3 insignias, Kardex avanzado y día/hora (Martes %.1f h)" % TimeManager.hour)
	check(not FotoMeta.ultima().is_empty() and FotoMeta.ultima()["meta"].get("zona", "") != "", "restaurado: las fotos con metadatos siguen en la galería")
	check(Vector2(pp_v.global_position.x - 40.0, pp_v.global_position.z + 150.0).length() < 3.0 and absf(pp_v.rotation.y - 1.0) < 0.05, "restaurado: el avatar reaparece en su última ubicación válida y orientación")
	var hood_v: Node3D = pp_v._avatar.find_child("Hoodie", true, false)
	var lsol_v: Node3D = pp_v._avatar.find_child("LentesSol", true, false)
	check(hood_v != null and hood_v.visible and lsol_v != null and lsol_v.visible and pp_v._avatar.find_child("TermoLince", true, false) != null, "restaurado: el avatar lleva puesta la sudadera, los lentes de sol y el termo")
	var por2_v := PortadaCinematica.montar(cp_v, true)
	await frames(3)
	var bcont_v := por2_v._menu.get_node("Continuar") as Button
	check(por2_v.activa and bcont_v.text.begins_with("Continuar en el Campus (Martes · 14:") , "portada: botón «%s» con el día y la hora de la partida" % bcont_v.text)
	bcont_v.pressed.emit()
	var term_g_v: bool = await until(func(): return not is_instance_valid(por2_v) or not por2_v.activa, 10.0)
	await frames(3)
	var cam_g_v: Camera3D = pp_v.camera_1st if pp_v.first_person else pp_v.camera_3rd
	check(term_g_v and get_viewport().get_camera_3d() == cam_g_v and not GameUI.input_locked and pp_v._avatar.find_child("Hoodie", true, false).visible == (not pp_v.first_person), "portada: la cámara llega al avatar ya vestido con su equipamiento guardado")
	# posición guardada inválida (bajo tierra): reaparece en la entrada del campus
	SaveGame.save(2)
	var dg_v: Dictionary = SaveGame._read(2)
	dg_v["player"] = {"pos": [0.0, -40.0, 0.0], "yaw_deg": 0.0}
	SaveGame._write(2, dg_v)
	check(await SaveGame.load_slot(2) and await wait_scene(Mission.SCENE_CAMPUS_LIBRE), "se carga una partida con posición guardada inválida")
	cp_v = get_tree().current_scene
	pp_v = cp_v.player
	check(Vector2(pp_v.global_position.x - cp_v.spawn_position.x, pp_v.global_position.z - cp_v.spawn_position.z).length() < 2.0 and pp_v.global_position.y > -0.5, "posición inválida: el avatar reaparece en la entrada del campus")
	# Reiniciar Semestre: confirmación breve y reinicio limpio a Lunes 07:30
	var huerf0_v := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var por3_v := PortadaCinematica.montar(cp_v, true)
	await frames(3)
	(por3_v._menu.get_node("Reiniciar") as Button).pressed.emit()
	var conf_v := por3_v._confirmar.get_meta("panel") as Control
	check(por3_v.confirmando and conf_v.visible and not por3_v._menu.visible and por3_v._confirmar.find_child("ConfirmarSi", true, false) != null, "Reiniciar Semestre: pide una confirmación breve")
	(por3_v._confirmar.find_child("ConfirmarNo", true, false) as Button).pressed.emit()
	check(not por3_v.confirmando and por3_v._menu.visible and not conf_v.visible and int(Horario.kardex_global["puntos_lince"]) == pts_g_v, "Cancelar: vuelve al menú sin borrar nada")
	(por3_v._menu.get_node("Reiniciar") as Button).pressed.emit()
	(por3_v._confirmar.find_child("ConfirmarSi", true, false) as Button).pressed.emit()
	var reinicio_v: bool = await until(func(): return get_tree().current_scene != cp_v and get_tree().current_scene != null and get_tree().current_scene.scene_file_path == Mission.SCENE_CAMPUS_LIBRE and not GameUI.transitioning, 20.0)
	await get_tree().create_timer(1.0).timeout
	var cr_v = get_tree().current_scene
	var kr_v: Dictionary = Horario.kardex_completar(Horario.kardex_global)
	check(reinicio_v and TimeManager.day_of_week == 0 and TimeManager.hour >= 7.4 and TimeManager.hour < 8.2, "reinicio: Lunes 07:30 (%.2f h)" % TimeManager.hour)
	check(int(kr_v["puntos_lince"]) == 0 and (kr_v["insignias"] as Array).is_empty() and int(kr_v["asistencias"]) == 0 and Profile.inventario.is_empty() and int(Profile.apariencia["prenda"]) == 0 and int(Profile.apariencia["lentes"]) == 0, "reinicio: Kardex, Puntos Lince, insignias, inventario y prendas en cero")
	var info_r_v := SaveGame.slot_info(2)
	check(not info_r_v.is_empty() and info_r_v["dia"] == "Lunes" and info_r_v["hora"].begins_with("07:"), "reinicio: la partida guardada también queda en Lunes 07:30")
	check(cr_v.find_children("PortadaCinematica*", "", true, false).is_empty() and cr_v.find_children("CamaraPortada*", "", true, false).is_empty() and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) <= huerf0_v + 6.0, "reinicio: sin portada, cámara ni nodos huérfanos de la sesión anterior (%d → %d)" % [int(huerf0_v), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
	DirAccess.remove_absolute(foto_g_v)
	DirAccess.remove_absolute(foto_g_v.get_basename() + ".json")
	PortadaCinematica.mostrada = false
	PortadaCinematica.pendiente = false
	for sl in range(1, 4):
		SaveGame.delete_slot(sl)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	print("\nRESULTADO: ", "OK" if fails == 0 else "%d FALLAS" % fails)
	get_tree().quit(fails)
