extends Node

## Autoload "Mission": estado del Capítulo 1 (el Lunes), cambio entre escenas,
## objetivo con temporizador y flujo de fracaso/reintento.

const SCENE_MENU := "res://scenes/menu_principal.tscn"
const SCENE_CREADOR := "res://scenes/creador_personaje.tscn"
const SCENE_CAMPUS_LIBRE := "res://scenes/exploracion/campus_libre.tscn"
const SCENE_CASA := "res://scenes/lunes/casa.tscn"
const SCENE_PARADA := "res://scenes/lunes/parada.tscn"
const SCENE_CAMPUS := "res://scenes/lunes/campus_entrada.tscn"
const SCENE_PASILLO := "res://scenes/lunes/pasillo.tscn"
const SCENE_SALON := "res://scenes/lunes/salon.tscn"
const SCENE_MARTES_CAMPUS := "res://scenes/martes/martes_campus.tscn"
const SCENE_MARTES_SALON := "res://scenes/martes/martes_salon.tscn"
const SCENE_MIERCOLES_CAMPUS := "res://scenes/miercoles/miercoles_campus.tscn"
const SCENE_MIERCOLES_BIBLIOTECA := "res://scenes/miercoles/miercoles_biblioteca.tscn"
const SCENE_MIERCOLES_SALON := "res://scenes/miercoles/miercoles_salon.tscn"
const SCENE_JUEVES_CAMPUS := "res://scenes/jueves/jueves_campus.tscn"
const SCENE_JUEVES_LAB := "res://scenes/jueves/jueves_lab.tscn"
const SCENE_VIERNES_CAMPUS := "res://scenes/viernes/viernes_campus.tscn"

## Escena inicial, hora de inicio y mensaje de cierre de cada día (0 = Lunes ... 4 = Viernes).
const DAY_NAMES := ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes"]
const DAY_SCENES := [SCENE_CASA, SCENE_MARTES_CAMPUS, SCENE_MIERCOLES_CAMPUS, SCENE_JUEVES_CAMPUS, SCENE_VIERNES_CAMPUS]
const DAY_START_HOURS := [7.25, 7.0, 8.0, 8.25, 9.0]
const DAY_END_MESSAGES := [
	"Llegaste a tiempo y conociste a Valeria.",
	"Conociste el campus y pasaste lista con la Profa. Carmen.",
	"Entregaste la tarea y el Prof. Ramírez te cayó bien.",
	"Llegaste al laboratorio a tiempo y escribiste tu primer programa.",
	"Ya tienes equipo para el proyecto.",
]

const START_HOUR := 7.25  # lunes 07:15

## Interruptor de la HISTORIA (Lunes-Viernes, misiones, amigos). Acordado con Cris: por ahora está APAGADO y las
## partidas nuevas arrancan en exploración libre del campus; la historia se reactiva al final. No se borró nada.
var historia_activa := false

var chapter_started := false
## 0 = Lunes ... 4 = Viernes
var day := 0
var flags: Dictionary = {}
var objective_text := ""
## true desde que el jugador agarra la mochila el Lunes; se ve en su espalda.
var backpack := false

## Destino del pasillo del edificio al que se entra (lo fija quien abre la puerta del edificio).
var pasillo_edificio := "L"
var pasillo_puerta := "L-104"
var pasillo_escena := SCENE_SALON
var pasillo_salida := SCENE_CAMPUS
var pasillo_salida_spawn := Vector3(0, 1.0, 2.0)  # se fija con CampusReal.salida_modulo() al empezar

## Aparición del jugador en la próxima escena (por defecto la de la escena): {"pos", "yaw"}.
var next_spawn: Variant = null

var timer_active := false
var time_left := 0.0

var _checkpoint: Dictionary = {}
var _traveling := false
var _failing := false

# ---------------------------------------------------------------- capítulo

func reset_chapter() -> void:
	chapter_started = true
	day = 0
	backpack = false
	next_spawn = null
	Academics.reset()
	set_pasillo("L", "L-104", SCENE_SALON, SCENE_CAMPUS, CampusReal.salida_modulo("L"))
	flags.clear()
	_checkpoint.clear()
	timer_active = false
	time_left = 0.0
	TimeManager.hour = START_HOUR
	TimeManager.day_of_week = 0
	TimeManager.time_scale = 1.0
	set_objective("")
	GameUI.set_timer(-1.0)

## Configura a dónde lleva el pasillo del próximo edificio al que se entre.
func set_pasillo(edificio: String, puerta: String, escena: String, salida: String, salida_pos: Vector3) -> void:
	pasillo_edificio = edificio
	pasillo_puerta = puerta
	pasillo_escena = escena
	pasillo_salida = salida
	pasillo_salida_spawn = salida_pos

## Viaja y hace que el jugador aparezca en `pos` mirando `yaw_deg`.
func travel_to(path: String, pos: Vector3, yaw_deg := 0.0) -> void:
	next_spawn = {"pos": pos, "yaw": yaw_deg}
	await travel(path)

func consume_spawn() -> Variant:
	var s: Variant = next_spawn
	next_spawn = null
	return s

## Arranca el modo exploración libre (sin historia): campus de día, mochila puesta, sin objetivos ni temporizadores.
func iniciar_exploracion() -> void:
	chapter_started = true
	day = 0
	flags.clear()
	_checkpoint.clear()
	backpack = true
	timer_active = false
	next_spawn = null
	Academics.reset()
	TimeManager.day_of_week = 0
	TimeManager.hour = 10.0
	TimeManager.time_scale = 1.0
	set_objective("")
	GameUI.set_timer(-1.0)

## Estado serializable para guardar la partida (ver SaveGame).
func to_dict() -> Dictionary:
	return {
		"day": day, "flags": flags.duplicate(true), "backpack": backpack, "objective": objective_text,
		"chapter_started": chapter_started, "timer_active": timer_active, "time_left": time_left,
		"timer_prefix": GameUI.timer_prefix, "checkpoint": _checkpoint.duplicate(true),
		"pasillo": {"edificio": pasillo_edificio, "puerta": pasillo_puerta, "escena": pasillo_escena, "salida": pasillo_salida,
			"salida_spawn": [pasillo_salida_spawn.x, pasillo_salida_spawn.y, pasillo_salida_spawn.z]},
	}

func from_dict(d: Dictionary) -> void:
	day = int(d["day"])
	flags = d["flags"].duplicate(true)
	backpack = bool(d["backpack"])
	chapter_started = bool(d["chapter_started"])
	_checkpoint = d["checkpoint"].duplicate(true)
	_traveling = false
	_failing = false
	var p: Dictionary = d["pasillo"]
	var ss: Array = p["salida_spawn"]
	set_pasillo(p["edificio"], p["puerta"], p["escena"], p["salida"], Vector3(ss[0], ss[1], ss[2]))
	next_spawn = null
	set_objective(String(d["objective"]))
	GameUI.timer_prefix = String(d["timer_prefix"])
	timer_active = bool(d["timer_active"])
	time_left = float(d["time_left"])
	GameUI.set_timer(time_left if timer_active else -1.0)

## Vuelve al menú principal (descarta el estado de la partida en curso; la partida guardada no se toca).
func go_to_menu() -> void:
	get_tree().paused = false
	GameUI.reset_state()
	timer_active = false
	TimeManager.time_scale = 1.0
	chapter_started = false
	_traveling = false
	_failing = false
	await travel(SCENE_MENU)

func has_flag(flag: String) -> bool:
	return flags.get(flag, false)

func set_flag(flag: String, value := true) -> void:
	flags[flag] = value

func set_objective(text: String) -> void:
	objective_text = text
	GameUI.set_objective(text)

## Fin del día: lleva al siguiente día; el Viernes reinicia la semana.
func finish_chapter() -> void:
	set_objective("")
	if day < DAY_NAMES.size() - 1:
		await GameUI.show_overlay(
			"Fin del " + DAY_NAMES[day],
			DAY_END_MESSAGES[day],
			"Continuar al " + DAY_NAMES[day + 1].to_lower())
		await begin_day(day + 1)
	else:
		await GameUI.show_overlay(
			"Fin de la Semana 1",
			DAY_END_MESSAGES[day] + "\n\n" + Academics.summary_text() + "\n\nCapítulo 1 (prototipo, contenido provisional).",
			"Volver a empezar")
		reset_chapter()
		await travel(SCENE_CASA)

func begin_day(d: int) -> void:
	chapter_started = true
	day = d
	flags.clear()
	_checkpoint.clear()
	finish_timed_objective()
	TimeManager.day_of_week = d
	TimeManager.hour = DAY_START_HOURS[d]
	await travel(DAY_SCENES[d])
	SaveGame.autosave_soon()

# ---------------------------------------------------------------- escenas

func travel(path: String) -> void:
	if _traveling:
		return
	_traveling = true
	GameUI.transitioning = true
	await GameUI.fade_out(0.4)
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	await GameUI.fade_in(0.5)
	GameUI.transitioning = false
	_traveling = false

# ---------------------------------------------------------------- objetivo con temporizador

## Arranca "encuentra tu salón antes de que cierre la puerta".
## `seconds` son segundos REALES de juego; el reloj del juego se ajusta para que
## esos segundos equivalgan a `game_minutes` minutos (ej. 100 s reales = 15 min).
## Guarda un checkpoint: si el tiempo se acaba, el reintento recarga la escena actual.
func start_timed_objective(text: String, seconds: float, game_minutes := 15.0, start_hour := 8.0, fail_text := "Llegaste tarde: la puerta del salón ya está cerrada y no te dejan entrar.", timer_prefix := "Puerta cierra en") -> void:
	TimeManager.hour = start_hour
	_checkpoint = {
		"scene": get_tree().current_scene.scene_file_path,
		"flags": flags.duplicate(true),
		"hour": start_hour,
		"objective": text,
		"seconds": seconds,
		"minutes": game_minutes,
		"fail_text": fail_text,
	}
	GameUI.timer_prefix = timer_prefix
	_begin_timer(text, seconds, game_minutes)

func _begin_timer(text: String, seconds: float, game_minutes: float) -> void:
	set_objective(text)
	time_left = seconds
	timer_active = true
	TimeManager.time_scale = (game_minutes / 60.0 * TimeManager.SECONDS_PER_GAME_HOUR) / seconds
	GameUI.set_timer(time_left)

## Llamar al cumplir el objetivo a tiempo.
func finish_timed_objective() -> void:
	timer_active = false
	TimeManager.time_scale = 1.0
	GameUI.set_timer(-1.0)

func _process(delta: float) -> void:
	if not timer_active or GameUI.world_paused:
		return
	time_left -= delta
	GameUI.set_timer(maxf(time_left, 0.0))
	if time_left <= 0.0 and not _failing:
		_expire()

func _expire() -> void:
	_failing = true
	finish_timed_objective()
	await GameUI.show_overlay(
		"Se acabó el tiempo",
		_checkpoint.get("fail_text", ""),
		"Reintentar")
	await retry()
	_failing = false

## Reintenta desde el último checkpoint (inicio del objetivo con temporizador).
func retry() -> void:
	if _checkpoint.is_empty():
		reset_chapter()
		await travel(SCENE_CASA)
		return
	flags = _checkpoint["flags"].duplicate(true)
	TimeManager.hour = _checkpoint["hour"]
	# La escena del checkpoint vuelve a llamar start_timed_objective() en su _start().
	await travel(_checkpoint["scene"])
