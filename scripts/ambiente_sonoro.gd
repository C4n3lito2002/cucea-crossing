class_name AmbienteSonoro
extends Node

## Ambiente sonoro del campus según la hora del juego y la posición del jugador (todo sintetizado, sin archivos):
##  - viento suave siempre; tráfico lejano del Periférico (más fuerte cerca del borde sur del campus)
##  - de día: cantos de pájaro al azar a tu alrededor (3D); de noche: grillos
##  - en interiores todo se amortigua. Sale por el bus "Efectos" (volumen en Opciones).

var indoor := false
var player: Node3D

var _viento: AudioStreamPlayer
var _trafico: AudioStreamPlayer
var _grillos: AudioStreamPlayer
var _aves: Array[AudioStreamPlayer3D] = []
var _t_ave := 2.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_viento = _crear("Viento", SonidoProcedural.viento())
	_trafico = _crear("Trafico", SonidoProcedural.trafico())
	_grillos = _crear("Grillos", SonidoProcedural.grillos())
	for i in 4:
		var p := AudioStreamPlayer3D.new()
		p.name = "Ave%d" % i
		p.bus = "Exterior"
		p.max_distance = 70.0
		p.unit_size = 10.0
		add_child(p)
		_aves.append(p)

func _crear(nombre: String, stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = nombre
	p.stream = stream
	p.bus = "Exterior"
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p

func _process(delta: float) -> void:
	var h: float = TimeManager.hour
	var dia := smoothstep(6.0, 7.5, h) * (1.0 - smoothstep(18.5, 20.0, h)) * (1.0 - clampf(Clima.lluvia * 1.4, 0.0, 1.0))
	var noche := 1.0 - dia
	var amort := -28.0 if indoor else 0.0
	_viento.volume_db = lerpf(-24.0, -32.0, noche) + amort + 5.0 * Clima.lluvia
	# tráfico: más fuerte cerca del Periférico (z≈0), se desvanece hacia el norte del campus
	var cerca := 0.0
	if player and not indoor:
		cerca = clampf(1.0 + player.global_position.z / 320.0, 0.0, 1.0)   # z=0 -> 1, z=-320 -> 0
	_trafico.volume_db = lerpf(-46.0, -17.0, cerca) + lerpf(0.0, -7.0, noche) + (amort if indoor else 0.0)
	_grillos.volume_db = (-80.0 if noche < 0.05 else linear_to_db(0.22 * noche * noche) + amort)
	# cantos de pájaro de día
	if dia > 0.15 and not indoor and player:
		_t_ave -= delta
		if _t_ave <= 0.0:
			_cantar()
			_t_ave = _rng.randf_range(1.5, 5.5) / maxf(dia, 0.3)

func _cantar() -> void:
	for p in _aves:
		if not p.playing:
			p.stream = SonidoProcedural.pajaro(_rng.randi_range(0, 3))
			var ang := _rng.randf() * TAU
			var dist := _rng.randf_range(10.0, 38.0)
			p.global_position = player.global_position + Vector3(cos(ang) * dist, _rng.randf_range(3.0, 9.0), sin(ang) * dist)
			p.pitch_scale = _rng.randf_range(0.88, 1.2)
			p.volume_db = _rng.randf_range(-12.0, -4.0)
			p.play()
			return
