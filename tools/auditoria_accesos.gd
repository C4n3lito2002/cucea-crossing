extends Node

## Auditoría física de accesos (NO es parte del juego; se inyecta con tools/run_captura.sh). Con la cápsula real del jugador (r 0.4, h 1.8) hace un
## relleno por inundación del suelo del campus y de cada interior y comprueba qué puertas y zonas de interacción se pueden alcanzar caminando.
## Escribe AUDITORIA_JSON (por defecto /tmp/auditoria_accesos.json) y líneas "SHOT ..." con el resumen.

const R := 0.4
const H := 1.8
var space: PhysicsDirectSpaceState3D
var forma := CapsuleShape3D.new()
var jugador_rid: RID

var excluir: Array[RID] = []

func recolectar_excluidos(raiz: Node) -> void:
	excluir = [jugador_rid]
	for n in raiz.find_children("*", "AvatarNPC", true, false):
		for c in n.find_children("*", "CollisionObject3D", true, false):
			excluir.append((c as CollisionObject3D).get_rid())
		if n is CollisionObject3D:
			excluir.append((n as CollisionObject3D).get_rid())

func _suelo(x: float, z: float, y_arriba: float, y_abajo: float) -> Variant:
	var rq := PhysicsRayQueryParameters3D.create(Vector3(x, y_arriba, z), Vector3(x, y_abajo, z), 1)
	rq.exclude = excluir.duplicate()
	for i in 4:
		var h := space.intersect_ray(rq)
		if h.is_empty():
			return null
		if _es_npc(h["collider"]):
			rq.exclude.append((h["collider"] as CollisionObject3D).get_rid())
			continue
		if (h["normal"] as Vector3).y < 0.6:
			return null
		return float((h["position"] as Vector3).y)
	return null

func _es_npc(n: Node) -> bool:
	var p := n
	while p != null:
		if p is AvatarNPC:
			return true
		p = p.get_parent()
	return false

## ¿Cabe la cápsula de (x0,y0,z0) a (x1,y1,z1) (centros) sin chocar? Barrido continuo: una barandilla delgada entre dos celdas libres también bloquea.
func camino_libre(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forma
	q.transform = Transform3D(Basis(), a)
	q.motion = b - a
	q.collision_mask = 1
	q.exclude = excluir
	var r := space.cast_motion(q)
	return r.size() >= 2 and float(r[0]) >= 0.999

## Relleno 4-conexo caminable a `paso` m: sube escalones de hasta 0.45 m y rampas, baja hasta 0.6 m. Semillas = pies del jugador. Devuelve
## {Vector2i: Array[float]} con las alturas de suelo alcanzadas en cada celda.
func inundar(semillas: Array, x0: float, x1: float, z0: float, z1: float, paso: float) -> Dictionary:
	var vis := {}
	var llaves := {}
	var cola: Array[Vector3] = []
	var cab := 0
	for s in semillas:
		var v := s as Vector3
		var k := Vector3i(roundi(v.x / paso), roundi(v.z / paso), roundi(v.y * 4.0))
		if not llaves.has(k):
			llaves[k] = true
			cola.append(Vector3(float(k.x) * paso, v.y, float(k.y) * paso))
			var c2 := Vector2i(k.x, k.y)
			if not vis.has(c2):
				vis[c2] = []
			(vis[c2] as Array).append(v.y)
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while cab < cola.size():
		var c: Vector3 = cola[cab]
		cab += 1
		var ci := Vector2i(roundi(c.x / paso), roundi(c.z / paso))
		for d in dirs:
			var n: Vector2i = ci + d
			var px := float(n.x) * paso
			var pz := float(n.y) * paso
			if px < x0 or px > x1 or pz < z0 or pz > z1:
				continue
			var fy: Variant = _suelo(px, pz, c.y + 0.6, c.y - 0.7)
			if fy == null:   # una costura exacta entre dos losas puede dejar pasar el rayo: se reintenta un poco al lado
				fy = _suelo(px + 0.07, pz + 0.07, c.y + 0.6, c.y - 0.7)
			if fy == null or float(fy) - c.y > 0.45:
				continue
			var k := Vector3i(n.x, n.y, roundi(float(fy) * 4.0))
			if llaves.has(k):
				continue
			llaves[k] = true
			var a := Vector3(c.x, c.y + 1.08, c.z)
			var b := Vector3(px, float(fy) + 1.08, pz)
			if not camino_libre(a, b):
				continue
			cola.append(Vector3(px, float(fy), pz))
			if not vis.has(n):
				vis[n] = []
			(vis[n] as Array).append(float(fy))
	return vis

## ¿Hay una celda alcanzada a menos de `radio` m (en planta) de `p` cuyo suelo + 0.98 caiga en [y_lo, y_hi]?
func alcanzable(vis: Dictionary, p: Vector3, radio: float, paso: float, y_lo: float, y_hi: float) -> bool:
	var n := int(ceil(radio / paso))
	var cx := roundi(p.x / paso)
	var cz := roundi(p.z / paso)
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			var k := Vector2i(cx + dx, cz + dz)
			if vis.has(k) and Vector2(float(dx), float(dz)).length() * paso <= radio:
				for fy in vis[k]:
					if float(fy) + 0.98 >= y_lo and float(fy) + 0.98 <= y_hi:
						return true
	return false

func pl_total_guard(loc: Node) -> int:
	return (loc.placas_aula as PlacasAula).total()

func zonas_de(raiz: Node, y_min: float, y_max: float) -> Array:
	var res := []
	for z in raiz.find_children("*", "InteractionZone", true, false):
		var zz := z as InteractionZone
		if not zz.enabled and zz.name == "ZonaPuertaSalon":
			continue
		var gy := zz.global_position.y
		if gy >= y_min and gy <= y_max:
			res.append(zz)
	return res

func _ready() -> void:
	PortadaCinematica.mostrada = true
	forma.radius = R
	forma.height = H
	await get_tree().create_timer(1.0).timeout
	Profile.reset()
	Profile.nombre = "Auditor"
	Profile.carrera = "Tecnologías de la Información"
	Mission.iniciar_exploracion()
	Settings.calidad = 0
	await Mission.travel(Mission.SCENE_CAMPUS_LIBRE)
	await get_tree().create_timer(2.0).timeout
	var loc := get_tree().current_scene
	TimeManager.time_scale = 0.0
	TimeManager.day_of_week = 2
	TimeManager.hour = 11.0
	Clima.set_modo("despejado")
	Clima.forzar("despejado")
	var est := loc.get_node("Estudiantes") as Estudiantes
	for g in est._grupos:
		est._desactivar(g)
	est.set_process(false)
	var pj: CharacterBody3D = loc.player
	jugador_rid = pj.get_rid()
	space = pj.get_world_3d().direct_space_state
	var rep := {"campus": {}, "interiores": {}}
	# ---------------- campus exterior (planta baja)
	var tq := RegistroCampus.torniquetes()
	var sp: Dictionary = RegistroCampus.spawn_inicio()
	var semillas := [Vector3(float(sp["x"]), 0, float(sp["z"])), Vector3(tq.x, 0, tq.z - 6.0)]
	recolectar_excluidos(loc)
	var t0 := Time.get_ticks_msec()
	var vis := inundar(semillas, -150.0, 340.0, -420.0, 40.0, 0.5)
	var ncel := 0
	var nalto := 0
	for k in vis:
		for fy in vis[k]:
			ncel += 1
			if float(fy) > 1.5:
				nalto += 1
	print("SHOT campus nodos alcanzables: ", ncel, " (en altura: ", nalto, ") en ", Time.get_ticks_msec() - t0, " ms")
	rep["campus"]["nodos"] = ncel
	rep["campus"]["nodos_en_altura"] = nalto
	var malas := []
	for z in zonas_de(loc, -0.5, 12.0):
		var zs := (z as InteractionZone).zone_size
		var r := maxf(zs.x, zs.z) / 2.0 + R
		var yc := (z as InteractionZone).global_position.y
		if not alcanzable(vis, z.global_position, r, 0.5, yc - zs.y / 2.0 - 0.9, yc + zs.y / 2.0 + 0.9):
			malas.append("%s «%s» (%.1f, %.1f, y %.1f)" % [z.name, (z as InteractionZone).prompt_text, z.global_position.x, z.global_position.z, yc])
	rep["campus"]["zonas_inalcanzables"] = malas
	var sin_malla := {}
	for sb in loc.find_children("*", "StaticBody3D", true, false):
		var tiene_malla := false
		for ch in sb.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).is_visible_in_tree():
				tiene_malla = true
		if not tiene_malla and (sb as StaticBody3D).collision_layer & 1:
			var clave_n := String(sb.name)
			if sb.name.length() > 0 and clave_n.substr(clave_n.length() - 1).is_valid_int():
				clave_n = clave_n.rstrip("0123456789")
			sin_malla[clave_n] = int(sin_malla.get(clave_n, 0)) + 1
	rep["campus"]["colisiones_sin_malla"] = sin_malla
	var por_nivel := {}
	for kk in vis:
		for fy in vis[kk]:
			var nv := roundi(float(fy) / 3.6)
			if nv >= 1:
				var zc := float(kk.y) * 0.5
				var xc := float(kk.x) * 0.5
				var clave_m := "%s%d" % ["E" if xc > 50.0 else "O", nv]
				var fila := "z%d" % (int(floorf(zc / 20.0)) * 20)
				por_nivel[clave_m + fila] = int(por_nivel.get(clave_m + fila, 0)) + 1
	rep["campus"]["alcanzados_en_altura_por_zona"] = por_nivel
	for sonda in OS.get_environment("AUDIT_SONDA").split(";", false):
		var sp2 := sonda.split(",")
		var cx0 := float(sp2[0])
		var cz0 := float(sp2[1])
		var mitad := float(sp2[2]) if sp2.size() > 2 else 6.0
		print("SHOT sonda ", sonda, "  (cifra = altura alcanzada redondeada; ? = hay suelo sin alcanzar; espacio = sin suelo)")
		var zz := cz0 - mitad
		while zz <= cz0 + mitad:
			var fila := ""
			var xx := cx0 - mitad
			while xx <= cx0 + mitad:
				var k2 := Vector2i(roundi(xx / 0.5), roundi(zz / 0.5))
				if vis.has(k2):
					var mx := 0.0
					for fy in vis[k2]:
						mx = maxf(mx, float(fy))
					fila += str(clampi(roundi(mx), 0, 9))
				else:
					fila += "?" if _suelo(xx, zz, 12.0, -1.0) != null else " "
				xx += 0.5
			print("SHOT ", "%7.1f " % zz, fila)
			zz += 0.5
	for tr in OS.get_environment("AUDIT_TRANS").split(";", false):
		var q := tr.split(",")
		var a0 := Vector3(float(q[0]), float(q[1]), float(q[2]))
		var fy2: Variant = _suelo(float(q[3]), float(q[4]), a0.y + 0.6, a0.y - 0.7)
		print("SHOT trans ", tr, " suelo destino=", fy2)
		if fy2 != null:
			var b0 := Vector3(float(q[3]), float(fy2), float(q[4]))
			print("SHOT   camino libre=", camino_libre(a0 + Vector3(0, 1.08, 0), b0 + Vector3(0, 1.08, 0)))
			var qq := PhysicsShapeQueryParameters3D.new()
			qq.shape = forma
			qq.transform = Transform3D(Basis(), b0 + Vector3(0, 1.08, 0))
			qq.collision_mask = 1
			for r in space.intersect_shape(qq, 8):
				print("SHOT   choca con destino: ", (r["collider"] as Node).name, " ", (r["collider"] as Node3D).global_position)
			qq.transform = Transform3D(Basis(), a0 + Vector3(0, 1.08, 0))
			for r in space.intersect_shape(qq, 8):
				print("SHOT   choca en origen: ", (r["collider"] as Node).name, " ", (r["collider"] as Node3D).global_position)
	var pl: PlacasAula = loc.placas_aula
	var pb_mal := []
	var pb_tot := 0
	var alto_tot := 0
	var alto_mal := []
	for i in pl.total():
		var d := pl.dato(i)
		var b: Vector3 = d["base"]
		var n: Vector3 = d["n"]
		var p: Vector3 = b + n * 0.8
		var ok := alcanzable(vis, p, 1.3, 0.5, b.y + 0.2, b.y + 1.9)
		if b.y < 1.5:
			pb_tot += 1
			if not ok:
				pb_mal.append("%s (%.0f, %.0f)" % [d["texto"], p.x, p.z])
		else:
			alto_tot += 1
			if not ok:
				alto_mal.append("%s y=%.1f (%.0f, %.0f)" % [d["texto"], b.y, p.x, p.z])
	rep["campus"]["puertas_pb_total"] = pb_tot
	rep["campus"]["puertas_pb_inalcanzables"] = pb_mal
	rep["campus"]["puertas_alto_total"] = alto_tot
	rep["campus"]["puertas_alto_inalcanzables"] = alto_mal
	print("SHOT campus puertas pb ", pb_tot, " malas ", pb_mal.size(), " | altas ", alto_tot, " malas ", alto_mal.size(), " | zonas malas ", malas.size())
	# ---------------- interiores
	var ctrl: ControladorSalones = loc.salones
	var sm := CampusReal.punto("6")
	for clave in ["smart", "ceri", "edificio_l"]:
		var base_pos := Vector3(float(sm["x"]), 0.95, float(sm["z"]) + 14.0)
		if clave == "ceri":
			base_pos = RegistroCampus.ceri_exterior() + Vector3(0, 0.95, 0)
		elif clave == "edificio_l":
			base_pos = RegistroCampus.edificio_l_acceso() + Vector3(0, 0.95, 0)
		pj.global_position = base_pos
		pj.velocity = Vector3.ZERO
		await get_tree().create_timer(0.5).timeout
		await ctrl.entrar_lugar(clave)
		await get_tree().create_timer(0.6).timeout
		var it: InteriorBase = ctrl.interior
		var info := {}
		var pisos := 1
		var alto_piso := 3.6
		if it is InteriorSmart:
			pisos = InteriorSmart.N_PISOS
		recolectar_excluidos(ctrl.location)
		var sem := []
		if clave == "smart":
			for k in pisos:
				var yl := float(k) * alto_piso
				sem.append(it.to_global(Vector3(0.0, yl, 7.5)))
				sem.append(it.to_global(Vector3(InteriorSmart.ELEV_X, yl, InteriorSmart.ELEV_Z - 3.7)))
				sem.append(it.to_global(Vector3(InteriorSmart.ESC_X + 1.0, yl, InteriorSmart.ELEV_Z - 3.7)))
		else:
			sem = [it.to_global(it.entrada_local() - Vector3(0, 0.95, 0))]
		var lim := it.limites
		var vi := inundar(sem, it.global_position.x - lim.x - 1.0, it.global_position.x + lim.x + 1.0, it.global_position.z - lim.z - 6.0, it.global_position.z + lim.z + 1.0, 0.5)
		for k in pisos:
			var yw := it.global_position.y + float(k) * alto_piso
			var tot_zonas := 0
			var malas_i := []
			var celdas_k := 0
			for kk in vi:
				for fy in vi[kk]:
					if absf(float(fy) - yw) < 1.0:
						celdas_k += 1
			for z in zonas_de(it, yw - 0.5, yw + 2.6):
				tot_zonas += 1
				var zs := (z as InteractionZone).zone_size
				var r := maxf(zs.x, zs.z) / 2.0 + R
				var yc := (z as InteractionZone).global_position.y
				if not alcanzable(vi, z.global_position, r, 0.5, yc - zs.y / 2.0 - 0.9, yc + zs.y / 2.0 + 0.9):
					var lp := it.to_local(z.global_position)
					malas_i.append("%s «%s» local(%.1f, %.1f)" % [z.name, (z as InteractionZone).prompt_text, lp.x, lp.z])
			info["piso%d" % k] = {"m2": float(celdas_k) * 0.25, "zonas": tot_zonas, "zonas_inalcanzables": malas_i}
			print("SHOT ", clave, " piso ", k, " m2 ", float(celdas_k) * 0.25, " zonas ", tot_zonas, " malas ", malas_i.size())
		if clave == "smart":
			# puntos clave (local, piso, descripción): cada espacio visible debe poder pisarse
			var pts := [[-6.0, 0, 0.0, "comedor (centro)"], [-12.8, 0, -4.0, "comedor: pasillo de la barra"], [5.5, 0, -0.6, "recepción (frente al mostrador)"],
				[-3.0, 1, 3.0, "piso 1: explanada de la orquesta"], [-9.5, 1, -4.5, "piso 1: junto al piano"], [9.0, 1, -6.4, "piso 1: salón vacío (dentro)"],
				[0.0, 1, -12.5, "piso 1: terraza grande"], [0.0, 2, -10.9, "piso 2: balcón"], [0.0, 3, -10.9, "piso 3: balcón"], [0.0, 4, -10.9, "piso 4: balcón"], [0.0, 5, -10.9, "piso 5: balcón"]]
			for k2 in [2, 3, 4, 5]:
				for xo in [-11.1, -7.3, -3.5, 3.5, 7.3, 11.1]:
					pts.append([xo, k2, -4.5, "piso %d: oficina norte x=%.1f" % [k2, xo]])
				for xo in [-11.1, -7.3, -3.5]:
					pts.append([xo, k2, 2.6, "piso %d: oficina sur x=%.1f" % [k2, xo]])
				pts.append([0.0, k2, -8.0, "piso %d: pasillo al balcón" % k2])
			var fuera := []
			for pt in pts:
				var gl := it.to_global(Vector3(float(pt[0]), float(int(pt[1])) * alto_piso, float(pt[2])))
				if not alcanzable(vi, gl, 0.6, 0.5, gl.y + 0.2, gl.y + 1.9):
					fuera.append("%s (%.1f, %.1f)" % [pt[3], float(pt[0]), float(pt[2])])
			info["puntos_clave_inalcanzables"] = fuera
			info["puntos_clave_total"] = pts.size()
			print("SHOT smart puntos clave ", pts.size(), " inalcanzables ", fuera.size(), " ", fuera)
		rep["interiores"][clave] = info
		await ctrl.salir()
		await get_tree().create_timer(0.5).timeout
	# salones: se entra por varias puertas y se comprueba que la salida y los asientos se alcanzan
	rep["salones"] = {}
	var sal_idx := [0, 60, 120, 180, 240, 300, 360, 420, 520, 640, 760, 880, 1000]
	for idx in sal_idx:
		if idx >= pl_total_guard(loc):
			continue
		var dd: Dictionary = loc.placas_aula.dato(idx)
		var pb: Vector3 = dd["base"]
		pj.global_position = pb + (dd["n"] as Vector3) * 1.0 + Vector3(0, 0.95, 0)
		pj.velocity = Vector3.ZERO
		await get_tree().create_timer(0.4).timeout
		await ctrl.entrar(idx)
		await get_tree().create_timer(0.5).timeout
		var si: InteriorBase = ctrl.interior if ctrl.interior != null else ctrl.salon
		recolectar_excluidos(ctrl.location)
		var lim2 := si.limites
		var vs := inundar([si.to_global(si.entrada_local() - Vector3(0, 0.95, 0))], si.global_position.x - lim2.x - 1.0, si.global_position.x + lim2.x + 1.0, si.global_position.z - lim2.z - 1.0, si.global_position.z + lim2.z + 1.0, 0.5)
		var malas_s := []
		var tot_s := 0
		for z in zonas_de(si, si.global_position.y - 0.5, si.global_position.y + 4.0):
			tot_s += 1
			var zs := (z as InteractionZone).zone_size
			var yc := (z as InteractionZone).global_position.y
			if not alcanzable(vs, z.global_position, maxf(zs.x, zs.z) / 2.0 + R, 0.5, yc - zs.y / 2.0 - 0.9, yc + zs.y / 2.0 + 0.9):
				malas_s.append("%s «%s» local(%.1f, %.1f)" % [z.name, (z as InteractionZone).prompt_text, si.to_local(z.global_position).x, si.to_local(z.global_position).z])
		rep["salones"][String(dd["texto"])] = {"celdas": vs.size(), "zonas": tot_s, "zonas_inalcanzables": malas_s}
		print("SHOT salon ", dd["texto"], " celdas ", vs.size(), " zonas ", tot_s, " malas ", malas_s.size())
		await ctrl.salir()
		await get_tree().create_timer(0.4).timeout
	var f := FileAccess.open(OS.get_environment("AUDITORIA_JSON") if OS.get_environment("AUDITORIA_JSON") != "" else "/tmp/auditoria_accesos.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rep, "\t"))
	f.close()
	print("SHOT auditoria lista")
	get_tree().quit()
