class_name MusicaAmbiental
extends Node

## Música ambiental generativa y ligera (bus "Musica", sin archivos): acordes suaves y espaciados con timbre de piano eléctrico y un
## colchón de cuerdas, pasados por una reverb del bus. El carácter cambia con el contexto:
##  - LUMINOSA (mañana y tarde): progresión I-IV-vi-V en Do mayor con séptimas, cálida y abierta.
##  - NOCHE (de 19:30 a 6:30): progresión modal en Re dórico, más lenta, grave y contemplativa.
##  - ÍNTIMA (con lluvia o sentado en el Ciberjardín): notas sueltas de una pentatónica en registro alto y un pasa-bajos suave.
## Se atenúa sola mientras suena la campana (−14 dB) y casi se apaga dentro de un salón con clase (−40 dB) o en otros interiores (−8 dB).

const PROG := {
	"luminosa": [[48, 55, 59, 64], [53, 57, 60, 64], [57, 60, 64, 67], [55, 59, 62, 64]],
	"noche": [[50, 57, 60, 64], [58, 62, 65, 69], [55, 58, 62, 65], [57, 60, 64, 67]],
}
const PENTATONICA := [60, 62, 65, 67, 69, 72, 74, 77]
const VOCES := 12

var location: Location
var controlador: ControladorSalones
var asientos: Asientos
var estudiantes: Estudiantes
var modo := "luminosa"
var acordes_tocados := 0
var duck_objetivo := 0.0
var duck_actual := 0.0

var _voces: Array[AudioStreamPlayer] = []
var _base_db: Array[float] = []
var _i_voz := 0
var _prog := 0
var _t_proximo := 3.0
var _t_modo := 0.0
var _cola: Array = []       # notas pendientes del arpegio: [tiempo_restante, midi, db, es_cuerda]
var _rng := RandomNumberGenerator.new()
var _bus_musica := -1

func _ready() -> void:
	_rng.randomize()
	_bus_musica = AudioServer.get_bus_index("Musica")
	var piano := SonidoProcedural.piano_electrico()
	var cuerdas := SonidoProcedural.cuerdas_suaves()
	for i in VOCES:
		var p := AudioStreamPlayer.new()
		p.bus = "Musica"
		p.stream = cuerdas if i >= VOCES - 3 else piano
		p.volume_db = -80.0
		add_child(p)
		_voces.append(p)
		_base_db.append(-80.0)
	_prog = _rng.randi() % 4

func _process(delta: float) -> void:
	_t_modo -= delta
	if _t_modo <= 0.0:
		_t_modo = 1.0
		modo = _calcular_modo()
		duck_objetivo = _calcular_duck()
		if _bus_musica != -1:
			AudioServer.set_bus_effect_enabled(_bus_musica, 1, modo == "intima")
	duck_actual = lerpf(duck_actual, duck_objetivo, clampf(delta * 1.2, 0.0, 1.0))
	for i in _voces.size():
		if _voces[i].playing:
			_voces[i].volume_db = _base_db[i] + duck_actual
	# arpegio pendiente
	for n in _cola.duplicate():
		n[0] -= delta
		if n[0] <= 0.0:
			_cola.erase(n)
			_tocar(int(n[1]), float(n[2]), bool(n[3]))
	_t_proximo -= delta
	if _t_proximo <= 0.0:
		if duck_actual > -30.0:
			forzar_acorde()
		_t_proximo = _intervalo()

func _intervalo() -> float:
	match modo:
		"noche":
			return _rng.randf_range(12.0, 17.0)
		"intima":
			return _rng.randf_range(5.0, 8.5)
	return _rng.randf_range(9.0, 12.5)

## "auto" (según clima y hora) o uno forzado desde el celular: "luminosa", "noche" o "intima".
var preferencia := "auto"

func _calcular_modo() -> String:
	if preferencia != "auto" and PROG.has(preferencia) or preferencia == "intima":
		return preferencia
	var llueve := Clima.estado == "lluvia" or Clima.estado == "tormenta"
	var en_ciber: bool = asientos != null and asientos.sentado and asientos.clave_actual == "ciber"
	if llueve or en_ciber:
		return "intima"
	var h := TimeManager.hour
	if h >= 19.5 or h < 6.5:
		return "noche"
	return "luminosa"

## Atenuación por contexto: campana, salón con clase e interiores.
func _calcular_duck() -> float:
	var d := 0.0
	if Settings.silencio:
		return -60.0
	if estudiantes != null and estudiantes._campana != null and estudiantes._campana.playing:
		d = -14.0
	if controlador != null and controlador.dentro:
		if controlador.salon != null and controlador.salon.hay_clase:
			d = minf(d, -40.0)
		else:
			d = minf(d, -8.0)
	return d

## Toca un acorde (o una frase de notas sueltas en el modo íntimo) ahora mismo.
func forzar_acorde() -> void:
	acordes_tocados += 1
	if modo == "intima":
		var n := _rng.randi_range(1, 2)
		for k in n:
			_cola.append([k * _rng.randf_range(0.7, 1.4), PENTATONICA[_rng.randi() % PENTATONICA.size()], -24.0 + _rng.randf_range(-3.0, 0.0), false])
		_cola.append([0.0, 48 if _rng.randf() < 0.5 else 53, -33.0, true])
		return
	var acordes: Array = PROG[modo]
	_prog = (_prog + 1) % acordes.size()
	var ch: Array = acordes[_prog]
	var t := 0.0
	for k in ch.size():
		_cola.append([t, int(ch[k]), -22.0 + _rng.randf_range(-3.0, 0.0), false])
		t += _rng.randf_range(0.28, 0.55)
	_cola.append([0.0, int(ch[0]) - 12 + 12, -33.0, true])     # colchón de cuerdas con la fundamental
	_cola.append([0.2, int(ch[2]), -35.0, true])

func _tocar(midi: int, db: float, cuerda: bool) -> void:
	var inicio := 0 if not cuerda else VOCES - 3
	var cuenta := VOCES - 3 if not cuerda else 3
	var idx := inicio + (_i_voz % cuenta)
	_i_voz += 1
	var p := _voces[idx]
	p.pitch_scale = pow(2.0, float(midi - 60) / 12.0)
	_base_db[idx] = db
	p.volume_db = db + duck_actual
	p.play()

func notas_sonando() -> int:
	var n := 0
	for p in _voces:
		if p.playing:
			n += 1
	return n
