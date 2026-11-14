extends Node

## Autoload "Clima": estado del tiempo atmosférico (despejado, nublado, lluvia, tormenta) con transiciones suaves,
## humedad del piso (charcos), truenos y sonido de lluvia. Los efectos visuales por escena los pone ClimaVisual;
## CicloDia lee `nubosidad`/`lluvia`/`destello` para oscurecer el cielo y la luz.
## En modo historia el clima se queda DESPEJADO (la historia no se toca).

signal estado_cambiado(estado: String)

const ESTADOS := ["despejado", "nublado", "lluvia", "tormenta"]
const MODOS := ["automatico", "despejado", "nublado", "lluvia", "tormenta"]
const NOMBRES := {"automatico": "Automático", "despejado": "Despejado", "nublado": "Nublado", "lluvia": "Lluvia", "tormenta": "Tormenta"}
const NUB_OBJ := {"despejado": 0.0, "nublado": 0.65, "lluvia": 0.85, "tormenta": 1.0}
const LLU_OBJ := {"despejado": 0.0, "nublado": 0.0, "lluvia": 0.6, "tormenta": 1.0}

var modo := "automatico"
var estado := "despejado"
var nubosidad := 0.0    # 0..1
var lluvia := 0.0       # 0..1 intensidad de las gotas
var humedad := 0.0      # 0..1 mojado del piso (los charcos aparecen)
var destello := 0.0     # relámpago
var bajo_techo := false # lo actualiza ClimaVisual
var interior := false   # lo fija Location
var charcos: Array = [] # Vector3(x, z, radio) de la escena actual

var _snd_lluvia: AudioStreamPlayer
var _snd_trueno: AudioStreamPlayer
var _t_trueno := 8.0
var viento := 0.1       # 0..1 intensidad del viento (mece la vegetación)
var _viento_enviado := -1.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	RenderingServer.global_shader_parameter_add("viento", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.1)
	RenderingServer.global_shader_parameter_add("sol_bajo", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	_snd_lluvia = AudioStreamPlayer.new()
	_snd_lluvia.name = "Lluvia"
	_snd_lluvia.stream = SonidoProcedural.lluvia()
	_snd_lluvia.bus = "Lluvia"
	_snd_lluvia.volume_db = -80.0
	add_child(_snd_lluvia)
	_snd_lluvia.play()
	_snd_trueno = AudioStreamPlayer.new()
	_snd_trueno.name = "Trueno"
	_snd_trueno.bus = "Exterior"
	add_child(_snd_trueno)

## Cambia el modo ("automatico", "despejado", "nublado", "lluvia" o "tormenta").
func set_modo(nuevo: String) -> void:
	if not MODOS.has(nuevo):
		return
	modo = nuevo
	if modo != "automatico":
		_set_estado(modo)

## Salta de inmediato a un estado (pruebas): sin transición.
func forzar(nuevo: String) -> void:
	modo = nuevo
	_set_estado(nuevo)
	nubosidad = NUB_OBJ[nuevo]
	lluvia = LLU_OBJ[nuevo]
	humedad = 0.95 if lluvia > 0.05 else 0.0
	viento = clampf(0.1 + 0.3 * nubosidad + 0.5 * lluvia + (0.15 if nuevo == "tormenta" else 0.0), 0.0, 1.0)

func _set_estado(nuevo: String) -> void:
	if estado != nuevo:
		estado = nuevo
		estado_cambiado.emit(estado)

## Estado automático para la hora de juego: determinista por (día, hora). En octubre llueve más por la tarde.
func _estado_auto() -> String:
	var h := int(TimeManager.hour)
	var r := RandomNumberGenerator.new()
	r.seed = hash([TimeManager.day_of_week, h, 17])
	var v := r.randf()
	var p_lluvia := 0.07
	var p_tormenta := 0.01
	var p_nublado := 0.2
	if h >= 14 and h < 19:
		p_lluvia = 0.3
		p_tormenta = 0.12
		p_nublado = 0.28
	elif h >= 19 or h < 5:
		p_lluvia = 0.12
		p_nublado = 0.25
	if v < p_tormenta:
		return "tormenta"
	if v < p_tormenta + p_lluvia:
		return "lluvia"
	if v < p_tormenta + p_lluvia + p_nublado:
		return "nublado"
	return "despejado"

func _process(delta: float) -> void:
	if Mission.historia_activa:
		_set_estado("despejado")
	elif modo == "automatico":
		_set_estado(_estado_auto())
	nubosidad = move_toward(nubosidad, NUB_OBJ[estado], delta * 0.08)
	lluvia = move_toward(lluvia, LLU_OBJ[estado], delta * 0.12)
	if lluvia > 0.1:
		humedad = minf(1.0, humedad + delta * 0.02 * lluvia)
	else:
		humedad = maxf(0.0, humedad - delta * 0.004)
	destello = move_toward(destello, 0.0, delta * 5.0)
	viento = clampf(0.1 + 0.3 * nubosidad + 0.5 * lluvia + (0.15 if estado == "tormenta" else 0.0), 0.0, 1.0)
	if absf(viento - _viento_enviado) > 0.01:   # actualizar el parámetro global cada cuadro cuesta; solo cuando cambia de verdad
		_viento_enviado = viento
		RenderingServer.global_shader_parameter_set("viento", viento)
	Texturas.set_mojado(clampf(humedad * 1.1, 0.0, 1.0))
	if estado == "tormenta" and lluvia > 0.7:
		_t_trueno -= delta
		if _t_trueno <= 0.0:
			trueno()
			_t_trueno = _rng.randf_range(7.0, 18.0)
	_actualizar_sonido()

func _actualizar_sonido() -> void:
	var il := AudioServer.get_bus_index("Lluvia")
	if il != -1:
		AudioServer.set_bus_effect_enabled(il, 0, bajo_techo or interior)
	if lluvia < 0.02:
		_snd_lluvia.volume_db = -80.0
		return
	var db := lerpf(-30.0, -10.0, lluvia)
	var tono := 1.0
	if interior:
		db -= 20.0
		tono = 0.7
	elif bajo_techo:
		db -= 8.0
		tono = 0.82
	_snd_lluvia.volume_db = db
	_snd_lluvia.pitch_scale = tono

## Relámpago (el destello ilumina el ambiente al instante) y trueno LEJANO que llega 0.8-3.5 s después, como en la realidad.
## `inmediato` (pruebas): el trueno suena en el mismo momento.
func trueno(inmediato := false) -> void:
	destello = 1.0
	if inmediato:
		_sonar_trueno()
	else:
		get_tree().create_timer(_rng.randf_range(0.8, 3.5)).timeout.connect(_sonar_trueno)

func _sonar_trueno() -> void:
	_snd_trueno.stream = SonidoProcedural.trueno()
	_snd_trueno.pitch_scale = _rng.randf_range(0.75, 1.0)   # grave y lejano
	_snd_trueno.volume_db = -24.0 if interior else (-16.0 if bajo_techo else -10.0)
	_snd_trueno.play()

## ¿Hay un charco bajo esa posición del mundo? (los pasos suenan a agua)
func charco_en(pos: Vector3) -> bool:
	if humedad < 0.35 or interior:
		return false
	for c in charcos:
		var dx: float = pos.x - float(c.x)
		var dz: float = pos.z - float(c.y)
		if dx * dx + dz * dz <= float(c.z) * float(c.z):
			return true
	return false

func to_dict() -> Dictionary:
	return {"modo": modo, "estado": estado, "nubosidad": nubosidad, "lluvia": lluvia, "humedad": humedad}

func from_dict(d: Dictionary) -> void:
	modo = String(d.get("modo", "automatico"))
	estado = String(d.get("estado", "despejado"))
	nubosidad = float(d.get("nubosidad", 0.0))
	lluvia = float(d.get("lluvia", 0.0))
	humedad = float(d.get("humedad", 0.0))
