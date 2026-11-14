class_name GrafoCampus
extends RefCounted

## Grafo de rutas peatonales del campus, compartido por los estudiantes (Estudiantes) y la guía del campus (GuiaCampus):
## andadores, arcadas, escaleras de las torres, balcones de la espina (los cierran las torres), pasos de la espina, galerías de las
## barras, escaleras de patio y la banqueta de cada patio. Los nodos llevan la altura del piso (0, 3.6, 7.2).
## `ruta()` calcula caminos con AStar3D entre dos puntos cualesquiera (se proyectan sobre la arista más cercana).

var nodos: Dictionary = {}     # id -> Vector3
var vecinos: Dictionary = {}   # id -> Array[{a, b, ancho, patio, cubierta}]
var bajas: Array[Dictionary] = []   # aristas a nivel de calle (sin patios)
var altas: Array[Dictionary] = []   # aristas planas en balcones y galerías de los pisos 2 y 3
var todas: Array[Dictionary] = []   # una por arista (para proyectar puntos)

var _astar: AStar3D
var _ids: Dictionary = {}      # id texto -> int
var _nombres: Array[String] = []

static var _instancia: GrafoCampus

static func compartido() -> GrafoCampus:
	if _instancia == null:
		_instancia = GrafoCampus.new()
		_instancia.construir()
	return _instancia

func _nodo(id: String, p: Vector3) -> void:
	nodos[id] = p
	vecinos[id] = []

func _arista(a: String, b: String, ancho: float, cubierta := false, patio := false) -> void:
	var e := {"a": a, "b": b, "ancho": ancho, "patio": patio, "cubierta": cubierta}
	vecinos[a].append(e)
	vecinos[b].append({"a": b, "b": a, "ancho": ancho, "patio": patio, "cubierta": cubierta})
	todas.append(e)
	var ya: float = (nodos[a] as Vector3).y
	var yb: float = (nodos[b] as Vector3).y
	if patio:
		return
	if ya < 0.5 and yb < 0.5:
		bajas.append(e)
	elif ya > 3.0 and yb > 3.0:
		altas.append(e)

func construir() -> void:
	var lay := CampusReal.layout()
	var anda := {}
	for a in lay["andadores"]:
		anda[a["id"]] = a
	var ent: Dictionary = anda["caminata_entrada"]
	var oeste: Dictionary = anda["andador_oeste"]
	var cruce: Dictionary = anda["cruce_central"]
	var este: Dictionary = anda["andador_este"]
	var eje: Dictionary = anda["eje_norte"]
	var con: Dictionary = anda["conector_ceri"]
	var cx_ent := (float(ent["x0"]) + float(ent["x1"])) / 2.0
	var cx_o := (float(oeste["x0"]) + float(oeste["x1"])) / 2.0
	var cz_c := (float(cruce["z0"]) + float(cruce["z1"])) / 2.0
	var cx_e := (float(este["x0"]) + float(este["x1"])) / 2.0
	var cx_n := (float(eje["x0"]) + float(eje["x1"])) / 2.0
	var cz_k := (float(con["z0"]) + float(con["z1"])) / 2.0
	_nodo("entrada", Vector3(cx_ent, 0, float(ent["z1"])))
	_nodo("j_oeste", Vector3(cx_o, 0, cz_c))
	_nodo("n_oeste", Vector3(cx_o, 0, float(oeste["z0"])))
	_nodo("j_este", Vector3(cx_e, 0, cz_c))
	_nodo("n_este", Vector3(cx_e, 0, float(este["z0"])))
	_nodo("s_este", Vector3(cx_e, 0, float(este["z1"])))
	_nodo("c_eje", Vector3(cx_n, 0, cz_k))
	_nodo("n_eje", Vector3(cx_n, 0, float(eje["z0"])))
	_nodo("s_eje", Vector3(cx_n, 0, float(eje["z1"])))
	_nodo("w_con", Vector3(float(con["x0"]), 0, cz_k))
	_nodo("e_con", Vector3(float(con["x1"]), 0, cz_k))
	_arista("entrada", "j_oeste", float(ent["x1"]) - float(ent["x0"]), true)   # el andador de la entrada es techado
	_arista("j_oeste", "j_este", float(cruce["z1"]) - float(cruce["z0"]))
	_pisos(lay, cx_o, cx_e, float(oeste["x1"]) - float(oeste["x0"]), float(este["x1"]) - float(este["x0"]))
	var a_n := float(eje["x1"]) - float(eje["x0"])
	var a_k := float(con["z1"]) - float(con["z0"])
	_arista("c_eje", "n_eje", a_n)
	_arista("c_eje", "s_eje", a_n)
	_arista("c_eje", "w_con", a_k)
	_arista("c_eje", "e_con", a_k)
	_armar_astar()

## Cadenas de los andadores oeste/este (una unión frente a cada torre y a cada tramo de arcada) y los grafos de los pisos.
func _pisos(lay: Dictionary, cx_o: float, cx_e: float, a_o: float, a_e: float) -> void:
	var t: Dictionary = lay["tipologia_modulo"]
	var alto_piso: float = t["alto_piso_m"]
	var fondo: float = t["fondo_nucleo_m"]
	var galeria: float = t["ancho_galeria_m"]
	var espina_w: float = t["ancho_espina_m"]
	var v0 := fondo / 2.0 + galeria
	var cadenas := {"oeste": [], "este": []}   # [z, id] de las uniones en el andador
	for fila in ["oeste", "este"]:
		var mods: Array = []
		for m in lay["modulos"]:
			if m["row"] == fila:
				mods.append(m)
		var dir_e := 1.0 if fila == "oeste" else -1.0
		var cara: float = float(mods[0]["x_max"]) if fila == "oeste" else float(mods[0]["x_min"])
		var cx_and := cx_o if fila == "oeste" else cx_e
		var zmin := 1.0e9
		var zmax := -1.0e9
		var paradas := {2: [], 3: []}   # piso -> [[z, id]] en el balcón de la espina
		var torres: Array = []          # [z0, z1] de cada torre de escalera (cierran balcón y arcada)
		for mi in mods.size():
			var m: Dictionary = mods[mi]
			var zc: float = m["z_center"]
			zmin = minf(zmin, zc - float(m["face_width_z_m"]) / 2.0)
			zmax = maxf(zmax, zc + float(m["face_width_z_m"]) / 2.0)
			var zt: float = zc + float(m["face_width_z_m"]) / 2.0 + 1.6
			torres.append([zt - 1.6, zt + 1.6])
			var id := "%s_%s" % [fila, m["id"]]
			# escalera de la torre (misma geometría que CampusReal._torre_escalera)
			var ag := "ag_" + id
			_nodo(ag, Vector3(cx_and, 0, zt + 3.1))
			cadenas[fila].append([zt + 3.1, ag])
			_nodo("F_" + id, Vector3(cara + dir_e * 0.8, 0, zt + 3.1))
			_nodo("T0_" + id, Vector3(cara + dir_e * 0.8, alto_piso, zt - 2.6))
			_nodo("C1_" + id, Vector3(cara + dir_e * 1.55, alto_piso, zt - 3.6))
			_nodo("T1s_" + id, Vector3(cara + dir_e * 2.3, alto_piso, zt - 2.6))
			_nodo("T1e_" + id, Vector3(cara + dir_e * 2.3, alto_piso * 2.0, zt + 2.6))
			_nodo("C2_" + id, Vector3(cara + dir_e * 1.55, alto_piso * 2.0, zt + 3.6))
			_arista(ag, "F_" + id, 4.0)
			_arista("F_" + id, "T0_" + id, 1.4)
			_arista("T0_" + id, "C1_" + id, 3.0)
			_arista("C1_" + id, "T1s_" + id, 1.4)
			_arista("T1s_" + id, "T1e_" + id, 1.4)
			_arista("T1e_" + id, "C2_" + id, 3.0)
			# del descanso al balcón por el hueco del barandal (recta en x)
			_nodo("B2_" + id, Vector3(cara - dir_e * 1.5, alto_piso, zt - 3.6))
			_nodo("B3_" + id, Vector3(cara - dir_e * 1.5, alto_piso * 2.0, zt + 3.6))
			_arista("C1_" + id, "B2_" + id, 3.0)
			_arista("C2_" + id, "B3_" + id, 3.0)
			paradas[2].append([zt - 3.6, "B2_" + id])
			paradas[3].append([zt + 3.6, "B3_" + id])
			# pasos de la espina hacia las galerías de las barras, escaleras de patio y banqueta del patio
			var x_a: float = cara - dir_e * espina_w
			var lejos: float = float(m["x_min"]) if fila == "oeste" else float(m["x_max"])
			var largo := absf(lejos - x_a)
			for lado in [-1.0, 1.0]:
				var ua: float = largo * (0.62 if lado > 0.0 else 0.38)
				var oz: float = zc + lado * (fondo / 2.0 + galeria / 2.0)
				var li := int(lado)
				var pos_uv := func(u: float, v: float, y: float) -> Vector3:
					return Vector3(x_a - dir_e * u, y, zc + lado * v)
				# escalera de patio (misma geometría que CampusReal._escalera_patio)
				var pid := "%s_%d" % [id, li]
				_nodo("P0_" + pid, pos_uv.call(ua - 1.5, v0 + 0.9, 0.0))
				_nodo("PAt_" + pid, pos_uv.call(ua + 5.2, v0 + 0.9, alto_piso))
				_nodo("PL1_" + pid, pos_uv.call(ua + 6.2, v0 + 1.55, alto_piso))
				_nodo("PBs_" + pid, pos_uv.call(ua + 5.4, v0 + 2.4, alto_piso))
				_nodo("PBe_" + pid, pos_uv.call(ua - 0.2, v0 + 2.4, alto_piso * 2.0))
				_nodo("PL2_" + pid, pos_uv.call(ua - 1.0, v0 + 1.55, alto_piso * 2.0))
				_arista("P0_" + pid, "PAt_" + pid, 1.4, false, true)
				_arista("PAt_" + pid, "PL1_" + pid, 3.0)
				_arista("PL1_" + pid, "PBs_" + pid, 1.4)
				_arista("PBs_" + pid, "PBe_" + pid, 1.4)
				_arista("PBe_" + pid, "PL2_" + pid, 3.0)
				# banqueta del patio (planta baja): a lo largo de la barra pasando por el pie de la escalera
				_nodo("PG0_" + pid, pos_uv.call(0.5, v0 + 0.9, 0.0))
				_nodo("PG1_" + pid, pos_uv.call(largo - 1.0, v0 + 0.9, 0.0))
				_arista("PG0_" + pid, "P0_" + pid, 3.0, false, true)
				_arista("P0_" + pid, "PG1_" + pid, 3.0, false, true)
				for piso in [2, 3]:
					var y: float = alto_piso * (piso - 1)
					var j := "J%d_%s_%d" % [piso, id, li]
					var g0 := "G0%d_%s_%d" % [piso, id, li]
					var gj := "GJ%d_%s_%d" % [piso, id, li]
					var ge := "GE%d_%s_%d" % [piso, id, li]
					_nodo(j, Vector3(cara - dir_e * 1.5, y, oz))
					_nodo(g0, Vector3(x_a - dir_e * 1.0, y, oz))
					var u_j: float = ua + 6.2 if piso == 2 else ua - 1.0
					_nodo(gj, pos_uv.call(u_j, v0 - 0.9, y))
					_nodo(ge, Vector3(lejos + dir_e * 1.5, y, oz))
					_arista(j, g0, galeria)
					_arista(g0, gj, galeria)
					_arista(gj, ge, galeria)
					_arista("PL1_" + pid if piso == 2 else "PL2_" + pid, gj, 3.0)
					paradas[piso].append([oz, j])
		# balcón de la espina: cadena N-S por piso, con los nodos de las paradas
		for piso in [2, 3]:
			var y: float = alto_piso * (piso - 1)
			var ps: Array = paradas[piso]
			ps.append([zmin + 1.0, "BN%d_%s" % [piso, fila]])
			ps.append([zmax + 7.0, "BS%d_%s" % [piso, fila]])
			for e in ps:
				if not nodos.has(e[1]):
					_nodo(e[1], Vector3(cara - dir_e * 1.5, y, e[0]))
			ps.sort_custom(func(a, b): return a[0] < b[0])
			for i in range(ps.size() - 1):
				var za: float = ps[i][0]
				var zb: float = ps[i + 1][0]
				if absf(za - zb) <= 0.3:
					continue
				var cerrado := false
				for tz in torres:
					if float(tz[1]) > za and float(tz[0]) < zb:
						cerrado = true
				if not cerrado:
					_arista(ps[i][1], ps[i + 1][1], 3.0)
		# arcada de planta baja (cubierta): un tramo entre cada par de torres, conectado al andador
		torres.sort_custom(func(a, b): return a[0] < b[0])
		for i in range(torres.size() - 1):
			var z_n: float = float(torres[i][1]) + 1.2
			var z_s: float = float(torres[i + 1][0]) - 1.2
			if z_s - z_n < 3.0:
				continue
			var z_m := (z_n + z_s) / 2.0
			var x_ar: float = cara - dir_e * 1.5
			var a_id := "ar_%s_%d" % [fila, i]
			_nodo(a_id + "n", Vector3(x_ar, 0, z_n))
			_nodo(a_id + "m", Vector3(x_ar, 0, z_m))
			_nodo(a_id + "s", Vector3(x_ar, 0, z_s))
			_arista(a_id + "n", a_id + "m", 3.0, true)
			_arista(a_id + "m", a_id + "s", 3.0, true)
			var am := "am_%s_%d" % [fila, i]
			_nodo(am, Vector3(cx_and, 0, z_m))
			cadenas[fila].append([z_m, am])
			_arista(am, a_id + "m", 5.0, true)
	# cadenas de los andadores (una unión frente a cada torre y arcada)
	var z_j := (nodos["j_oeste"] as Vector3).z
	var ord_o: Array = cadenas["oeste"].duplicate()
	ord_o.sort_custom(func(a, b): return a[0] > b[0])   # de la unión hacia el norte
	var prev := "j_oeste"
	for e in ord_o:
		_arista(prev, e[1], a_o)
		prev = e[1]
	_arista(prev, "n_oeste", a_o)
	var norte: Array = []
	var sur: Array = []
	for e in cadenas["este"]:
		if float(e[0]) < z_j:
			norte.append(e)
		else:
			sur.append(e)
	norte.sort_custom(func(a, b): return a[0] > b[0])
	sur.sort_custom(func(a, b): return a[0] < b[0])
	prev = "j_este"
	for e in norte:
		_arista(prev, e[1], a_e)
		prev = e[1]
	_arista(prev, "n_este", a_e)
	prev = "j_este"
	for e in sur:
		_arista(prev, e[1], a_e)
		prev = e[1]
	if not sur.is_empty():   # el andador llega hasta la torre más al sur aunque el plano lo termine antes
		var p_s: Vector3 = nodos["s_este"]
		nodos["s_este"] = Vector3(p_s.x, 0, maxf(p_s.z, float(sur[sur.size() - 1][0]) + 2.0))
	_arista(prev, "s_este", a_e)

# ---------------------------------------------------------------- rutas

func _armar_astar() -> void:
	_astar = AStar3D.new()
	_ids.clear()
	_nombres.clear()
	for id in nodos:
		var i := _nombres.size()
		_ids[id] = i
		_nombres.append(id)
		_astar.add_point(i, nodos[id])
	for e in todas:
		var ia: int = _ids[e["a"]]
		var ib: int = _ids[e["b"]]
		if not _astar.are_points_connected(ia, ib):
			_astar.connect_points(ia, ib, true)

## Arista más cercana (distancia 3D al segmento) a `p` (con la y de los pies). Devuelve {e, punto}.
func proyectar(p: Vector3) -> Dictionary:
	var mejor := {}
	var dmin := 1.0e9
	for e in todas:
		var a: Vector3 = nodos[e["a"]]
		var b: Vector3 = nodos[e["b"]]
		var q := Geometry3D.get_closest_point_to_segment(p, a, b)
		var d := q.distance_to(p)
		if d < dmin:
			dmin = d
			mejor = {"e": e, "punto": q}
	return mejor

## Ruta entre dos puntos del mundo (y = altura de los pies). Devuelve la polilínea (vacía si no hay camino).
func ruta(desde: Vector3, hasta: Vector3) -> PackedVector3Array:
	var pi := proyectar(desde)
	var pf := proyectar(hasta)
	if pi.is_empty() or pf.is_empty():
		return PackedVector3Array()
	var n := _nombres.size()
	var id_i := n
	var id_f := n + 1
	_astar.add_point(id_i, pi["punto"])
	_astar.add_point(id_f, pf["punto"])
	var ei: Dictionary = pi["e"]
	var ef: Dictionary = pf["e"]
	_astar.connect_points(id_i, _ids[ei["a"]], true)
	_astar.connect_points(id_i, _ids[ei["b"]], true)
	_astar.connect_points(id_f, _ids[ef["a"]], true)
	_astar.connect_points(id_f, _ids[ef["b"]], true)
	if (ei["a"] == ef["a"] and ei["b"] == ef["b"]) or (ei["a"] == ef["b"] and ei["b"] == ef["a"]):
		_astar.connect_points(id_i, id_f, true)
	var camino := _astar.get_point_path(id_i, id_f)
	_astar.remove_point(id_i)
	_astar.remove_point(id_f)
	if camino.is_empty():
		return camino
	var res := PackedVector3Array()
	res.append(desde)
	res.append_array(camino)
	res.append(hasta)
	return res

static func longitud(camino: PackedVector3Array) -> float:
	var s := 0.0
	for i in range(camino.size() - 1):
		s += camino[i].distance_to(camino[i + 1])
	return s
