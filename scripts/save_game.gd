extends Node

## Autoload "SaveGame": 3 ranuras (user://saves/slot_N.json) con autoguardado.
## Guarda escena, posición del jugador, misión (flags, objetivo, temporizador, checkpoint), reloj y sistema académico.
## Las escenas se reconstruyen a partir de los flags (por eso son idempotentes). No se guarda a mitad de un diálogo.

signal guardado(slot: int)

const SAVE_DIR := "user://saves"
const VERSION := 1
const SLOTS := 3
const MENU_SCENE := "res://scenes/menu_principal.tscn"

const NOMBRES_ESCENA := {
	"res://scenes/exploracion/campus_libre.tscn": "CUCEA · Exploración libre",
	"res://scenes/lunes/casa.tscn": "Casa",
	"res://scenes/lunes/parada.tscn": "Parada del Macro Periférico",
	"res://scenes/lunes/campus_entrada.tscn": "CUCEA · Entrada",
	"res://scenes/lunes/pasillo.tscn": "Edificio L · Pasillo",
	"res://scenes/lunes/salon.tscn": "Aula L-104",
	"res://scenes/martes/martes_campus.tscn": "CUCEA",
	"res://scenes/martes/martes_salon.tscn": "Aula L-104",
	"res://scenes/miercoles/miercoles_campus.tscn": "CUCEA",
	"res://scenes/miercoles/miercoles_biblioteca.tscn": "Biblioteca CERI",
	"res://scenes/miercoles/miercoles_salon.tscn": "Aula L-104",
	"res://scenes/jueves/jueves_campus.tscn": "CUCEA",
	"res://scenes/jueves/jueves_lab.tscn": "Laboratorio de cómputo",
	"res://scenes/viernes/viernes_campus.tscn": "CUCEA",
}

var current_slot := -1
## Ranura elegida en "Nueva partida" mientras se crea el personaje.
var slot_pendiente := 1
var play_time := 0.0
var autosave_interval := 90.0
var _desde_autosave := 0.0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

func _path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]

## ¿Hay una partida en curso (no estamos en el menú)?
func en_juego() -> bool:
	var s := get_tree().current_scene
	return s != null and s.scene_file_path != MENU_SCENE and Mission.chapter_started

func puede_guardar() -> bool:
	return en_juego() and not GameUI.transitioning and not GameUI.overlay_active and not GameUI.dialogue_active

func _process(delta: float) -> void:
	if not en_juego() or get_tree().paused:
		return
	play_time += delta
	if current_slot > 0:
		_desde_autosave += delta
		if _desde_autosave >= autosave_interval and puede_guardar():
			save(current_slot)

## Adelanta el autoguardado (p. ej. al cambiar de día) para que ocurra en unos segundos.
func autosave_soon(segundos := 3.0) -> void:
	_desde_autosave = maxf(_desde_autosave, autosave_interval - segundos)

# ---------------------------------------------------------------- guardar

func snapshot() -> Dictionary:
	var d := _estado_base()
	var sc := get_tree().current_scene
	d["scene"] = sc.scene_file_path if sc else Mission.SCENE_CASA
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p:
		d["player"] = {"pos": [p.global_position.x, p.global_position.y, p.global_position.z], "yaw_deg": p.rotation_degrees.y}
		if p.has_meta("pos_retorno"):   # dentro de un salón: se guarda la posición de afuera (junto a la puerta)
			var pr: Dictionary = p.get_meta("pos_retorno")
			var pos_r: Vector3 = pr["pos"]
			d["player"] = {"pos": [pos_r.x, pos_r.y, pos_r.z], "yaw_deg": rad_to_deg(float(pr["yaw"]))}
	return d

func _estado_base() -> Dictionary:
	return {
		"version": VERSION,
		"unix": Time.get_unix_time_from_system(),
		"fecha": Time.get_datetime_string_from_system(false, true),
		"play_time": play_time,
		"perfil": Profile.to_dict(),
		"clima": Clima.to_dict(),
		"mission": Mission.to_dict(),
		"academics": Academics.to_dict(),
		"kardex": Horario.kardex_global.duplicate(),
		"time": {"hour": TimeManager.hour, "day_of_week": TimeManager.day_of_week, "time_scale": TimeManager.time_scale},
	}

func save(slot: int) -> bool:
	if not puede_guardar():
		return false
	var ok := _write(slot, snapshot())
	if ok:
		current_slot = slot
		_desde_autosave = 0.0
		guardado.emit(slot)
	return ok

func _write(slot: int, datos: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(_path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(datos, "\t"))
	return true

# ---------------------------------------------------------------- leer / cargar

func _read(slot: int) -> Dictionary:
	if not FileAccess.file_exists(_path(slot)):
		return {}
	var f := FileAccess.open(_path(slot), FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary and int(parsed.get("version", 0)) == VERSION and parsed.has("scene"):
		return parsed
	return {}

func slot_existe(slot: int) -> bool:
	return not _read(slot).is_empty()

## Resumen para mostrar en las listas: {} si la ranura está vacía.
func slot_info(slot: int) -> Dictionary:
	var d := _read(slot)
	if d.is_empty():
		return {}
	var m: Dictionary = d["mission"]
	var t: Dictionary = d["time"]
	var h := float(t["hour"])
	var perfil: Dictionary = d.get("perfil", {})
	return {
		"nombre": String(perfil.get("nombre", "—")),
		"dia": Mission.DAY_NAMES[clampi(int(m["day"]), 0, 4)],
		"hora": "%02d:%02d" % [int(h), int((h - int(h)) * 60.0)],
		"lugar": NOMBRES_ESCENA.get(d["scene"], "—"),
		"minutos": int(float(d["play_time"]) / 60.0),
		"fecha": str(d["fecha"]),
		"unix": float(d["unix"]),
	}

func most_recent_slot() -> int:
	var mejor := -1
	var mejor_t := -1.0
	for s in range(1, SLOTS + 1):
		var info := slot_info(s)
		if not info.is_empty() and info["unix"] > mejor_t:
			mejor_t = info["unix"]
			mejor = s
	return mejor

func delete_slot(slot: int) -> void:
	if FileAccess.file_exists(_path(slot)):
		DirAccess.remove_absolute(_path(slot))
	if current_slot == slot:
		current_slot = -1

func start_new(slot: int) -> void:
	current_slot = slot
	play_time = 0.0
	_desde_autosave = 0.0
	get_tree().paused = false
	Mission.reset_chapter()
	Horario.kardex_global = Horario.kardex_nuevo()
	var escena := Mission.SCENE_CASA
	if not Mission.historia_activa:
		Mission.iniciar_exploracion()
		escena = Mission.SCENE_CAMPUS_LIBRE
	GameUI.reset_state()
	var d := _estado_base()
	d["scene"] = escena
	_write(slot, d)
	await Mission.travel(escena)

func load_slot(slot: int) -> bool:
	var d := _read(slot)
	if d.is_empty():
		return false
	current_slot = slot
	play_time = float(d["play_time"])
	_desde_autosave = 0.0
	get_tree().paused = false
	GameUI.reset_state()
	Profile.from_dict(d.get("perfil", {}))
	Clima.from_dict(d.get("clima", {}))
	Mission.from_dict(d["mission"])
	Academics.from_dict(d["academics"])
	Horario.kardex_global = Horario.kardex_completar(d.get("kardex", Horario.kardex_nuevo()))
	var t: Dictionary = d["time"]
	TimeManager.hour = float(t["hour"])
	TimeManager.day_of_week = int(t["day_of_week"])
	TimeManager.time_scale = float(t["time_scale"])
	if d.has("player"):
		var pp: Array = d["player"]["pos"]
		var pos_g := Vector3(pp[0], pp[1], pp[2])
		if posicion_valida(pos_g):
			Mission.next_spawn = {"pos": pos_g, "yaw": float(d["player"]["yaw_deg"])}
		# posición inválida (bajo tierra en un interior, fuera del mapa...): se usa el punto de entrada del campus
	await Mission.travel(d["scene"])
	return true

## ¿La posición guardada es un lugar válido del campus libre? Dentro de los límites del campus y la calle de acceso, sobre el suelo (los interiores
## están bajo el campus) y no flotando.
static func posicion_valida(p: Vector3) -> bool:
	var lim: Dictionary = CampusReal.layout()["limites_campus_m"]
	return p.x >= float(lim["x_min"]) - 5.0 and p.x <= float(lim["x_max"]) + 5.0 and p.z >= float(lim["z_min"]) - 5.0 and p.z <= 22.0 and p.y > -0.5 and p.y < 14.0

## «Reiniciar Semestre»: borra el progreso de la ranura (Kardex, Puntos Lince, insignias, prendas, inventario) y arranca de nuevo el Lunes 07:30 en la
## entrada del campus. Guarda el estado limpio y recarga la escena (así no quedan nodos huérfanos de la sesión anterior).
func reiniciar_semestre(slot := -1) -> void:
	var s := slot if slot >= 1 else (current_slot if current_slot >= 1 else maxi(most_recent_slot(), 1))
	current_slot = s
	play_time = 0.0
	_desde_autosave = 0.0
	get_tree().paused = false
	GameUI.reset_state()
	Profile.inventario.clear()
	for campo in ["lentes", "prenda", "mochila_estilo"]:
		Profile.apariencia[campo] = 0
	Horario.kardex_global = Horario.kardex_nuevo()
	Insignias.desbloqueadas_sesion = 0
	Insignias.ultimo_banner = null
	Mission.iniciar_exploracion()
	TimeManager.day_of_week = 0
	TimeManager.hour = 7.5
	TimeManager.time_scale = 1.0
	Clima.set_modo("automatico")
	PortadaCinematica.mostrada = true
	PortadaCinematica.pendiente = false
	var d := _estado_base()
	d["scene"] = Mission.SCENE_CAMPUS_LIBRE
	_write(s, d)
	await Mission.travel(Mission.SCENE_CAMPUS_LIBRE)
