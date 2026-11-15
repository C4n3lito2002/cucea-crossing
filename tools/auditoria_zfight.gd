extends Node

## Auditoría de z-fighting (NO es parte del juego; se inyecta con tools/run_captura.sh). Recorre todas las cajas del campus alineadas a los ejes
## (MeshInstance3D con BoxMesh y MultiMesh de cajas) y busca pares cuyas caras apuntan al MISMO lado, están en el mismo plano (±2 mm) y se traslapan
## más de 0.02 m²: esa franja parpadea al moverse. Imprime "SHOT ..." con el resumen y los 40 peores casos.

var cajas: Array = []   # {min: Vector3, max: Vector3, fuente: String}

func _ready() -> void:
	PortadaCinematica.mostrada = true
	await get_tree().create_timer(1.0).timeout
	Profile.reset()
	Mission.iniciar_exploracion()
	Settings.calidad = 1
	await Mission.travel(Mission.SCENE_CAMPUS_LIBRE)
	await get_tree().create_timer(2.0).timeout
	var loc := get_tree().current_scene
	_recolectar(loc)
	print("SHOT cajas recolectadas: ", cajas.size())
	var grid := {}
	for i in cajas.size():
		var c: Dictionary = cajas[i]
		var a: Vector3 = c["min"]
		var b: Vector3 = c["max"]
		for gx in range(floori(a.x / 6.0), floori(b.x / 6.0) + 1):
			for gz in range(floori(a.z / 6.0), floori(b.z / 6.0) + 1):
				var k := Vector2i(gx, gz)
				if not grid.has(k):
					grid[k] = []
				grid[k].append(i)
	var vistos := {}
	var casos: Array = []
	for k in grid:
		var lst: Array = grid[k]
		for ia in lst.size():
			for ib in range(ia + 1, lst.size()):
				var i: int = lst[ia]
				var j: int = lst[ib]
				var kk := i * 1000003 + j
				if vistos.has(kk):
					continue
				vistos[kk] = true
				var r := _coplanar(cajas[i], cajas[j])
				if r.size() > 0:
					casos.append([r[0], cajas[i]["fuente"], cajas[j]["fuente"], r[1]])
	casos.sort_custom(func(x, y): return x[0] > y[0])
	print("SHOT pares coplanares con traslape: ", casos.size())
	var vistas_f := {}
	var n := 0
	for c in casos:
		var clave := "%s|%s" % [c[1], c[2]]
		if vistas_f.has(clave):
			continue
		vistas_f[clave] = true
		print("SHOT zf %.2f m2 %s <> %s @ %s" % [c[0], c[1], c[2], c[3]])
		n += 1
		if n >= 40:
			break
	get_tree().quit()

func _recolectar(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var tf := mi.global_transform
		if mi.visible and mi.mesh is BoxMesh and _eje(tf.basis):
			_agregar(tf, (mi.mesh as BoxMesh).size, String(mi.get_parent().name) if mi.get_parent() != null else String(mi.name))
	elif n is MultiMeshInstance3D:
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh is BoxMesh and (n as Node3D).visible:
			var sz: Vector3 = (mm.mesh as BoxMesh).size
			var gt := (n as Node3D).global_transform
			for i in mm.instance_count:
				var tf2 := gt * mm.get_instance_transform(i)
				if _eje(tf2.basis):
					_agregar(tf2, sz, String(n.name))
	for h in n.get_children():
		_recolectar(h)

func _eje(b: Basis) -> bool:
	# alineada a los ejes: cada columna con una sola componente significativa
	for col in [b.x, b.y, b.z]:
		var v: Vector3 = col
		var m := maxf(absf(v.x), maxf(absf(v.y), absf(v.z)))
		if m < 1.0e-5:
			return false
		var otros := absf(v.x) + absf(v.y) + absf(v.z) - m
		if otros > 0.002 * m:
			return false
	return true

func _agregar(tf: Transform3D, size: Vector3, fuente: String) -> void:
	var ext := Vector3(
		absf(tf.basis.x.x) * size.x + absf(tf.basis.y.x) * size.y + absf(tf.basis.z.x) * size.z,
		absf(tf.basis.x.y) * size.x + absf(tf.basis.y.y) * size.y + absf(tf.basis.z.y) * size.z,
		absf(tf.basis.x.z) * size.x + absf(tf.basis.y.z) * size.y + absf(tf.basis.z.z) * size.z) / 2.0
	cajas.append({"min": tf.origin - ext, "max": tf.origin + ext, "fuente": fuente})

func _coplanar(a: Dictionary, b: Dictionary) -> Array:
	var amin: Vector3 = a["min"]
	var amax: Vector3 = a["max"]
	var bmin: Vector3 = b["min"]
	var bmax: Vector3 = b["max"]
	var mejor := 0.0
	var donde := ""
	for ax in 3:
		var u := (ax + 1) % 3
		var v := (ax + 2) % 3
		var ou := minf(amax[u], bmax[u]) - maxf(amin[u], bmin[u])
		var ov := minf(amax[v], bmax[v]) - maxf(amin[v], bmin[v])
		if ou <= 0.01 or ov <= 0.01:
			continue
		if ou * ov < 0.02:
			continue
		if absf(amax[ax] - bmax[ax]) < 0.002 or absf(amin[ax] - bmin[ax]) < 0.002:
			# mismo plano y misma orientación; descarta si una caja contiene a la otra en ese eje de forma que oculte la cara (se traslapan en volumen)
			var ov_ax := minf(amax[ax], bmax[ax]) - maxf(amin[ax], bmin[ax])
			if ov_ax <= 0.0:
				continue
			if ou * ov > mejor:
				mejor = ou * ov
				var cx := (maxf(amin[0], bmin[0]) + minf(amax[0], bmax[0])) / 2.0
				var cy := (maxf(amin[1], bmin[1]) + minf(amax[1], bmax[1])) / 2.0
				var cz := (maxf(amin[2], bmin[2]) + minf(amax[2], bmax[2])) / 2.0
				donde = "eje %d (%.1f, %.1f, %.1f)" % [ax, cx, cy, cz]
	if mejor > 0.0:
		return [mejor, donde]
	return []
