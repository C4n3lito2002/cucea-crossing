class_name PlacasAula
extends Node3D

## Datos de las puertas de salón (más de mil): código (A-201, B-304...), posición de la placa, base de la puerta, normal y si el
## salón tiene luz de noche. NO se crea un Label3D ni una luz por puerta: los datos van en una cuadrícula y un grupo reducido de
## etiquetas (y de luces cálidas) se reasigna a las puertas más cercanas al jugador cada medio segundo.

const CELDA := 20.0
const MAX_ETIQUETAS := 48
const MAX_LUCES := 10
const DIST_MAX := 32.0

var _datos: Array[Dictionary] = []       # {pos, yaw, texto, lit, base, n, u}
var _celdas: Dictionary = {}             # Vector2i -> Array[int]
var _etiquetas: Array[Label3D] = []
var _luces: Array[OmniLight3D] = []
var _t := 0.0
## Callable(texto: String) -> bool que dice si ese salón tiene clase ahora (lo pone ControladorSalones).
var es_clase := Callable()
## Índice de la puerta que se está abriendo: su voz suena clara (bus "Clase"); las demás, amortiguadas ("ClaseExterior").
var puerta_abierta := -1
var _voces: Array[AudioStreamPlayer3D] = []
var _voz_puerta: Array[int] = []

func agregar(pos: Vector3, yaw_deg: float, texto: String, lit := false, base := Vector3.ZERO, n := Vector3.ZERO, u := Vector3.ZERO) -> void:
	_datos.append({"pos": pos, "yaw": yaw_deg, "texto": texto, "lit": lit, "base": base, "n": n, "u": u})

func construir() -> void:
	for i in _datos.size():
		var p: Vector3 = _datos[i]["pos"]
		var c := Vector2i(floori(p.x / CELDA), floori(p.z / CELDA))
		if not _celdas.has(c):
			_celdas[c] = []
		_celdas[c].append(i)
	for i in MAX_ETIQUETAS:
		var l := Label3D.new()
		l.font_size = 64
		l.pixel_size = 0.0026
		l.outline_size = 8
		l.modulate = Color(0.97, 0.97, 1.0)
		l.outline_modulate = Color(0.05, 0.1, 0.35)
		l.visible = false
		add_child(l)
		_etiquetas.append(l)
	for i in 3:
		var v := AudioStreamPlayer3D.new()
		v.name = "VozGaleria%d" % i
		v.stream = SonidoProcedural.voz_profesor()
		v.bus = "ClaseExterior"
		v.volume_db = -8.0
		v.unit_size = 3.0
		v.max_distance = 16.0
		add_child(v)
		_voces.append(v)
		_voz_puerta.append(-1)
	for i in MAX_LUCES:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.8, 0.5)
		o.omni_range = 7.5
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_luces.append(o)

func total() -> int:
	return _datos.size()

func dato(i: int) -> Dictionary:
	return _datos[i]

## Índice de la puerta cuyo punto de acceso (base + normal*0.8) esté a menos de `radio` m de `p` (la más cercana), o -1.
func cercana(p: Vector3, radio := 2.4) -> int:
	var c0 := Vector2i(floori(p.x / CELDA), floori(p.z / CELDA))
	var mejor := -1
	var dmin := radio
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var c := Vector2i(c0.x + dx, c0.y + dz)
			if not _celdas.has(c):
				continue
			for i in _celdas[c]:
				var d: Dictionary = _datos[i]
				var acceso: Vector3 = (d["base"] as Vector3) + (d["n"] as Vector3) * 0.8
				if absf(acceso.y + 0.9 - p.y) > 1.6:
					continue
				var dd := Vector2(acceso.x - p.x, acceso.z - p.z).length()
				if dd < dmin:
					dmin = dd
					mejor = i
	return mejor

## Índice de la puerta con ese código (o -1).
func buscar(codigo: String) -> int:
	for i in _datos.size():
		if _datos[i]["texto"] == codigo:
			return i
	return -1

func codigos() -> Array[String]:
	var res: Array[String] = []
	for d in _datos:
		res.append(d["texto"])
	return res

## Textos de las etiquetas visibles ahora (pruebas).
func textos_visibles() -> Array[String]:
	var res: Array[String] = []
	for l in _etiquetas:
		if l.visible:
			res.append(l.text)
	return res

func luces_visibles() -> int:
	var n := 0
	for l in _luces:
		if l.visible:
			n += 1
	return n

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var loc := get_parent() as Location
	if loc == null or loc.player == null:
		return
	actualizar(loc.player.global_position)

func actualizar(pj: Vector3) -> void:
	var c0 := Vector2i(floori(pj.x / CELDA), floori(pj.z / CELDA))
	var cand: Array = []
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var c := Vector2i(c0.x + dx, c0.y + dz)
			if not _celdas.has(c):
				continue
			for i in _celdas[c]:
				var d: float = (_datos[i]["pos"] as Vector3).distance_to(pj)
				if d < DIST_MAX:
					cand.append([d, i])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	for k in _etiquetas.size():
		var l := _etiquetas[k]
		if k < cand.size():
			var dato_k: Dictionary = _datos[cand[k][1]]
			l.text = dato_k["texto"]
			l.global_position = dato_k["pos"]
			l.rotation_degrees = Vector3(0, float(dato_k["yaw"]), 0)
			l.visible = true
		else:
			l.visible = false
	# luces cálidas de los salones encendidos más cercanos (turno nocturno)
	var loc := get_parent() as Location
	var energia := 0.0
	if loc != null and loc.ciclo != null:
		energia = loc.ciclo.luz_aulas
	var usadas := 0
	if energia > 0.03:
		for par in cand:
			if usadas >= _luces.size():
				break
			var dato_l: Dictionary = _datos[par[1]]
			if not dato_l["lit"]:
				continue
			var o := _luces[usadas]
			o.global_position = (dato_l["base"] as Vector3) + (dato_l["n"] as Vector3) * 1.0 + Vector3(0, 2.0, 0)
			o.light_energy = 1.8 * energia
			o.visible = true
			usadas += 1
	for k in range(usadas, _luces.size()):
		_luces[k].visible = false
	_actualizar_voces(cand)

## Voz del profesor de los (hasta 3) salones con clase más cercanos, oída desde la galería: amortiguada con la puerta cerrada.
func _actualizar_voces(cand: Array) -> void:
	var deseados: Array[int] = []
	if es_clase.is_valid() and not Clima.interior:
		for par in cand:
			if float(par[0]) > 14.0 or deseados.size() >= _voces.size():
				break
			if bool(es_clase.call(String(_datos[par[1]]["texto"]))):
				deseados.append(int(par[1]))
	for k in _voces.size():
		if _voz_puerta[k] != -1 and not deseados.has(_voz_puerta[k]):
			_voces[k].stop()
			_voz_puerta[k] = -1
	for di in deseados:
		if _voz_puerta.has(di):
			continue
		for k in _voces.size():
			if _voz_puerta[k] == -1:
				var d: Dictionary = _datos[di]
				_voces[k].global_position = (d["base"] as Vector3) + (d["n"] as Vector3) * 0.3 + Vector3(0, 1.5, 0)
				_voces[k].play(randf() * 6.0)
				_voz_puerta[k] = di
				break
	for k in _voces.size():
		if _voz_puerta[k] != -1:
			_voces[k].bus = "Clase" if _voz_puerta[k] == puerta_abierta else "ClaseExterior"

func voces_activas() -> int:
	var n := 0
	for k in _voces.size():
		if _voz_puerta[k] != -1 and _voces[k].playing:
			n += 1
	return n

func bus_voz_de(idx: int) -> String:
	for k in _voces.size():
		if _voz_puerta[k] == idx:
			return String(_voces[k].bus)
	return ""
