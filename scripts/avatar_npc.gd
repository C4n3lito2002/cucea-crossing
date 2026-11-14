class_name AvatarNPC
extends Node3D

## Estudiante NPC ligero: mismo aspecto que Avatar (piel, pelo, ropa, mochila) pero con solo 5 mallas (cuerpo+cabeza+pelo,
## dos piernas, dos brazos, cada una fusionada con colores por vértice) para poder poblar el campus sin disparar los
## draw calls. Camina con balanceo de piernas/brazos, emite `paso` y puede llevar un paraguas cuando llueve.

signal paso

var _piernas: Array[Node3D] = []
var _brazos: Array[Node3D] = []
var _cuerpo: Node3D
var _paraguas: Node3D
var _cuerpo_fisico: StaticBody3D
var _fase := 0.0
var _vel_anim := 0.0
var app: Dictionary = {}

static var _material: StandardMaterial3D

func construir(apariencia: Dictionary, con_mochila: bool, con_paraguas: bool) -> void:
	add_to_group("npc_vida")
	app = apariencia
	for c in get_children():
		c.queue_free()
	add_to_group("sombras_clima")
	_piernas.clear()
	_brazos.clear()
	_cuerpo_fisico = null
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
	var piel: Color = Avatar.PIEL[clampi(int(app.get("piel", 1)), 0, Avatar.PIEL.size() - 1)]
	var pelo: Color = Avatar.PELO[clampi(int(app.get("pelo_color", 1)), 0, Avatar.PELO.size() - 1)]
	var camisa: Color = Avatar.CAMISA[clampi(int(app.get("camisa", 1)), 0, Avatar.CAMISA.size() - 1)]
	var pantalon: Color = Avatar.PANTALON[clampi(int(app.get("pantalon", 0)), 0, Avatar.PANTALON.size() - 1)]
	var sw: float = [0.9, 1.0, 1.15][clampi(int(app.get("complexion", 1)), 0, 2)]
	var sh: float = [0.94, 1.0, 1.06][clampi(int(app.get("estatura", 1)), 0, 2)]
	_cuerpo = Node3D.new()
	_cuerpo.scale = Vector3(sw, sh, sw)   # solo el cuerpo se escala (la colisión Jolt exige escala uniforme)
	add_child(_cuerpo)

	# Cuerpo: torso, cabeza, pelo y (opcional) mochila en una sola malla
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_caja(st, Vector3(0, 1.13, 0), Vector3(0.5, 0.62, 0.3), camisa)
	_caja(st, Vector3(0, 1.47, 0), Vector3(0.1, 0.1, 0.1), piel)
	_caja(st, Vector3(0, 1.63, 0), Vector3(0.27, 0.29, 0.27), piel)
	_pelo(st, int(app.get("pelo_estilo", 0)), pelo)
	if con_mochila:
		var cm: Color = Avatar.color_mochila(app)
		_caja(st, Vector3(0, 1.17, 0.26), Vector3(0.42, 0.5, 0.22), cm)
		_caja(st, Vector3(0, 1.45, 0.26), Vector3(0.36, 0.1, 0.2), cm.darkened(0.2))         # tapa
		_caja(st, Vector3(0, 1.05, 0.38), Vector3(0.3, 0.22, 0.05), cm.lightened(0.18))       # bolsa frontal
		_caja(st, Vector3(-0.14, 1.28, -0.16), Vector3(0.06, 0.4, 0.04), cm.darkened(0.45))   # tirantes
		_caja(st, Vector3(0.14, 1.28, -0.16), Vector3(0.06, 0.4, 0.04), cm.darkened(0.45))
	_agregar_malla(_cuerpo, st, Vector3.ZERO)

	for lado in [-1.0, 1.0]:
		var cadera := Node3D.new()
		cadera.position = Vector3(lado * 0.11, 0.82, 0)
		_cuerpo.add_child(cadera)
		var sp := SurfaceTool.new()
		sp.begin(Mesh.PRIMITIVE_TRIANGLES)
		_caja(sp, Vector3(0, -0.39, 0), Vector3(0.17, 0.78, 0.2), pantalon)
		_caja(sp, Vector3(0, -0.78, -0.03), Vector3(0.19, 0.08, 0.3), Color(0.1, 0.1, 0.1))
		_agregar_malla(cadera, sp, Vector3.ZERO)
		_piernas.append(cadera)
		var hombro := Node3D.new()
		hombro.position = Vector3(lado * 0.31, 1.42, 0)
		_cuerpo.add_child(hombro)
		var sb := SurfaceTool.new()
		sb.begin(Mesh.PRIMITIVE_TRIANGLES)
		_caja(sb, Vector3(0, -0.15, 0), Vector3(0.12, 0.3, 0.14), camisa)
		_caja(sb, Vector3(0, -0.45, 0), Vector3(0.11, 0.3, 0.13), piel)
		_agregar_malla(hombro, sb, Vector3.ZERO)
		_brazos.append(hombro)

	# Paraguas (solo para los que lo llevan; se muestra cuando llueve)
	if con_paraguas:
		_paraguas = Node3D.new()
		_paraguas.position = Vector3(0.28, 1.9, -0.05)
		_paraguas.visible = false
		_cuerpo.add_child(_paraguas)
		var cono := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.6
		cm.height = 0.22
		cm.radial_segments = 10
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.from_hsv(float(int(app.get("camisa", 0)) * 53 % 100) / 100.0, 0.7, 0.75)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		cm.material = mat
		cono.mesh = cm
		cono.position = Vector3(0, 0.3, 0)
		cono.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # accesorio pequeño: no entra al pase de sombras
		_paraguas.add_child(cono)
		var palo := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.012
		pm.bottom_radius = 0.012
		pm.height = 0.8
		pm.material = _material
		palo.mesh = pm
		palo.position = Vector3(0, -0.1, 0)
		palo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_paraguas.add_child(palo)

## Pose de manubrio: de pie sobre un scooter, brazos al frente y piernas casi juntas.
func pose_scooter() -> void:
	if _piernas.size() < 2:
		return
	_piernas[0].rotation.x = 0.1
	_piernas[1].rotation.x = -0.14
	for b in _brazos:
		b.rotation.x = 1.15

## Músico de cuerdas: brazo izquierdo sosteniendo el instrumento y brazo derecho con el arco (barrido lateral). `animar_arco` lo mueve.
var tocando := false
var _inst_tocado := "violin"
var _arco: MeshInstance3D

func pose_tocar(si: bool, inst := "violin") -> void:
	tocando = si
	_inst_tocado = inst
	if _brazos.size() < 2:
		return
	if si and _arco == null:
		_arco = MeshInstance3D.new()
		_arco.name = "Arco"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 0.02, 0.025)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.85, 0.75, 0.55)
		bm.material = mat
		_arco.mesh = bm
		_arco.position = Vector3(0, -0.5, 0.0)
		_arco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_brazos[1].add_child(_arco)
	if _arco != null:
		_arco.visible = si
	if not si:
		for b in _brazos:
			b.rotation = Vector3.ZERO

## Mueve el arco: `fase` (rad) avanza con la música y `energia` (0-1) es cuánto suena el ensamble.
func animar_arco(fase: float, energia: float) -> void:
	if not tocando or _brazos.size() < 2:
		return
	var grave := _inst_tocado == "violonchelo" or _inst_tocado == "contrabajo"
	_brazos[0].rotation = Vector3(0.9 if grave else 1.4, 0.0, 0.12 if grave else 0.3)    # sostiene el mástil
	_brazos[1].rotation = Vector3(1.0 if grave else 1.2, 0.0, sin(fase) * 0.4 * energia)  # arco: vaivén lateral al compás

## Pose de fotografía con el celular: los dos brazos al frente a la altura de la cara (`si` = false los baja).
func pose_foto(si: bool) -> void:
	for b in _brazos:
		b.rotation.x = 1.55 if si else 0.0

## Pose sentada (piernas al frente, brazos sobre las piernas); el llamador baja el origen a la altura del asiento.
## Altura relativa del cuerpo (estatura) para colocar la cadera a la altura del asiento.
func escala_y() -> float:
	return _cuerpo.scale.y

func sentar() -> void:
	for pierna in _piernas:
		pierna.rotation.x = 1.4
	for brazo in _brazos:
		brazo.rotation.x = -0.55

## Cuerpo sólido para que el jugador no lo atraviese (solo se activa cuando está cerca).
func colision(activa: bool) -> void:
	if activa and _cuerpo_fisico == null:
		_cuerpo_fisico = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.3
		cap.height = 1.8
		cs.shape = cap
		cs.position = Vector3(0, 0.9, 0)
		_cuerpo_fisico.add_child(cs)
		add_child(_cuerpo_fisico)
	if _cuerpo_fisico:
		_cuerpo_fisico.get_child(0).disabled = not activa

## Sombras de la persona: se apagan si está lejos del jugador o en tormenta (la sombra de personas lejanas no se aprecia).
var _sombra_dist := true
var _sombra_clima := true

func set_sombra_dist(on: bool) -> void:
	if on != _sombra_dist:
		_sombra_dist = on
		_aplicar_sombra()

func set_sombra_clima(on: bool) -> void:
	if on != _sombra_clima:
		_sombra_clima = on
		_aplicar_sombra()

func _aplicar_sombra() -> void:
	var modo := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (_sombra_dist and _sombra_clima) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for h in _cuerpo.find_children("*", "MeshInstance3D", true, false):
		if _paraguas == null or not _paraguas.is_ancestor_of(h):
			(h as MeshInstance3D).cast_shadow = modo

func mostrar_paraguas(v: bool) -> void:
	if _paraguas:
		_paraguas.visible = v

## Anima la caminata (como Avatar.animar pero con piernas/brazos rígidos). `vel` en m/s.
func animar(delta: float, vel: float) -> void:
	if _piernas.size() < 2:
		return
	_vel_anim = lerpf(_vel_anim, clampf(vel / 2.5, 0.0, 1.0), clampf(delta * 8.0, 0.0, 1.0))
	if vel > 0.2:
		var prev := _fase
		_fase += delta * (4.5 + vel * 1.2)
		if floori((prev - PI / 2.0) / PI) != floori((_fase - PI / 2.0) / PI):
			paso.emit()
	var amp := 0.55 * _vel_anim
	for i in 2:
		var signo := 1.0 if i == 0 else -1.0
		_piernas[i].rotation.x = sin(_fase) * amp * signo
		_brazos[i].rotation.x = -sin(_fase) * amp * signo * 0.8
	_cuerpo.position.y = absf(sin(_fase)) * 0.03 * _vel_anim

# ---------------------------------------------------------------- geometría fusionada

func _pelo(st: SurfaceTool, estilo: int, c: Color) -> void:
	match estilo:
		0: _caja(st, Vector3(0, 1.77, 0.01), Vector3(0.3, 0.1, 0.3), c)
		1:
			_caja(st, Vector3(0, 1.77, 0.01), Vector3(0.3, 0.1, 0.3), c)
			_caja(st, Vector3(0, 1.5, 0.13), Vector3(0.3, 0.42, 0.08), c)
		2: _caja(st, Vector3(0, 1.8, 0.01), Vector3(0.36, 0.2, 0.36), c)
		4:
			_caja(st, Vector3(0, 1.77, 0.01), Vector3(0.3, 0.1, 0.3), c)
			_caja(st, Vector3(0, 1.47, 0.2), Vector3(0.07, 0.34, 0.07), c)
		5:
			_caja(st, Vector3(0, 1.77, 0.01), Vector3(0.31, 0.11, 0.31), c)
			_caja(st, Vector3(0, 1.74, -0.14), Vector3(0.3, 0.05, 0.05), c)
			_caja(st, Vector3(-0.15, 1.58, 0.0), Vector3(0.06, 0.24, 0.3), c)
			_caja(st, Vector3(0.15, 1.58, 0.0), Vector3(0.06, 0.24, 0.3), c)
			_caja(st, Vector3(0, 1.58, 0.15), Vector3(0.32, 0.22, 0.08), c)
		_: pass

func _agregar_malla(padre: Node3D, st: SurfaceTool, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _material
	mi.position = pos
	padre.add_child(mi)

## Añade una caja con color por vértice (36 vértices, normales hacia afuera).
static func _caja(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	for eje in 3:
		var u_i := (eje + 1) % 3
		var v_i := (eje + 2) % 3
		for signo in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[eje] = signo
			var d := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			var esq := [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
			for k in 4:
				var p := c
				p[eje] += signo * h[eje]
				p[u_i] += esq[k][0] * h[u_i]
				p[v_i] += esq[k][1] * h[v_i]
				d[k] = p
			var orden := [0, 1, 2, 0, 2, 3] if signo > 0.0 else [0, 2, 1, 0, 3, 2]
			for idx in orden:
				st.set_normal(n)
				st.set_color(col)
				st.add_vertex(d[idx])
