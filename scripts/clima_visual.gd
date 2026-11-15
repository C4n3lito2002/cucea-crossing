class_name ClimaVisual
extends Node3D

## Efectos visuales del clima en una escena exterior: gotas de lluvia (partículas que siguen al jugador), capa de nubes,
## charcos en el piso. No llueve bajo techo (andador techado, arcadas y balcones): ahí caen muy pocas gotas.

var player: Node3D
var techos: Array[Rect2] = []   # zonas cubiertas sin colisión de techo (p. ej. la bóveda del andador): rect en x,z
var cubierto := false

var _gotas: GPUParticles3D
var _techo_lluvia: GPUParticlesCollisionHeightField3D   # mapa de alturas del escenario: las gotas que llegan a un techo (o al piso) desaparecen
var _techo_pos := Vector3(1.0e9, 0.0, 0.0)
var _nubes: MultiMeshInstance3D
var _mat_nubes: StandardMaterial3D
var _charcos: MultiMeshInstance3D
var _mat_charcos: StandardMaterial3D

func _ready() -> void:
	Clima.charcos.clear()
	_crear_gotas()
	_crear_nubes()

func _crear_gotas() -> void:
	_gotas = GPUParticles3D.new()
	_gotas.name = "Gotas"
	_gotas.amount = 3800
	_gotas.lifetime = 0.9
	_gotas.preprocess = 0.9
	_gotas.local_coords = false
	_gotas.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	_gotas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18, 0.5, 18)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 2.5
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 28.0
	pm.gravity = Vector3(0, -6, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT   # la lluvia no atraviesa techos, balcones, copas ni sombrillas
	_gotas.process_material = pm
	var gota := BoxMesh.new()
	gota.size = Vector3(0.008, 0.5, 0.008)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.8, 0.86, 0.97, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gota.material = mat
	_gotas.draw_pass_1 = gota
	_gotas.emitting = false
	add_child(_gotas)
	# Colisión con TODO lo que tenga malla visible (techos de módulos, bóveda del andador, palapas, pérgolas, aleros...). Se centra en el jugador
	# y solo se re-renderiza al saltar de celda de 2 m (el campo de gotas es ±18 m).
	_techo_lluvia = GPUParticlesCollisionHeightField3D.new()
	_techo_lluvia.name = "TechosLluvia"
	_techo_lluvia.size = Vector3(44, 70, 44)
	_techo_lluvia.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_1024
	_techo_lluvia.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	_techo_lluvia.follow_camera_enabled = false
	add_child(_techo_lluvia)

func _crear_nubes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var esfera := SphereMesh.new()
	esfera.radius = 1.0
	esfera.height = 2.0
	esfera.radial_segments = 10
	esfera.rings = 5
	_mat_nubes = StandardMaterial3D.new()
	_mat_nubes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_nubes.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_nubes.albedo_color = Color(1, 1, 1, 0.0)
	esfera.material = _mat_nubes
	mm.mesh = esfera
	mm.instance_count = 90
	for i in 90:
		var ang := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * 1700.0
		var pos := Vector3(cos(ang) * dist, rng.randf_range(330.0, 470.0), sin(ang) * dist)
		var esc := Vector3(rng.randf_range(90.0, 230.0), rng.randf_range(24.0, 46.0), rng.randf_range(70.0, 170.0))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(esc), pos))
	_nubes = MultiMeshInstance3D.new()
	_nubes.name = "Nubes"
	_nubes.multimesh = mm
	_nubes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nubes.visible = false
	add_child(_nubes)

## Charcos del piso: transforms ya escalados + círculos (x, z, radio) para los pasos de agua.
func agregar_charcos(transformaciones: Array, circulos: Array) -> void:
	if transformaciones.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var disco := CylinderMesh.new()
	disco.top_radius = 1.0
	disco.bottom_radius = 1.0
	disco.height = 0.02
	disco.radial_segments = 16
	_mat_charcos = StandardMaterial3D.new()
	_mat_charcos.albedo_color = Color(0.1, 0.13, 0.18, 0.0)
	_mat_charcos.roughness = 0.04
	_mat_charcos.metallic = 0.0
	_mat_charcos.metallic_specular = 1.0
	_mat_charcos.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disco.material = _mat_charcos
	mm.mesh = disco
	mm.instance_count = transformaciones.size()
	for i in transformaciones.size():
		mm.set_instance_transform(i, transformaciones[i])
	_charcos = MultiMeshInstance3D.new()
	_charcos.name = "Charcos"
	_charcos.multimesh = mm
	_charcos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_charcos.visible = false
	add_child(_charcos)
	for c in circulos:
		Clima.charcos.append(c)

func _process(_delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Node3D
		if player == null:
			return
	var p := player.global_position
	_gotas.global_position = Vector3(p.x, p.y + 14.0, p.z)
	var celda := Vector3(snappedf(p.x, 2.0), snappedf(p.y, 4.0) + 20.0, snappedf(p.z, 2.0))
	if celda != _techo_pos:   # el mapa de alturas se re-dibuja solo cuando cambia la celda
		_techo_pos = celda
		_techo_lluvia.global_position = celda
	cubierto = _esta_cubierto(p)
	Clima.bajo_techo = cubierto
	_gotas.emitting = Clima.lluvia > 0.03 and not Clima.interior
	Settings.actualizar_sombras_clima()
	var we := get_tree().get_first_node_in_group("mundo_env")
	if we != null and (we as WorldEnvironment).environment != null:
		if Clima.humedad < 0.1:
			Settings.ahorro_ssr = false    # se rearma al despejar
		(we as WorldEnvironment).environment.ssr_enabled = Settings.calidad >= 2 and Clima.humedad > 0.25 and not Clima.interior and not Settings.ahorro_ssr
	_gotas.amount_ratio = clampf(Clima.lluvia, 0.05, 1.0)
	# nubes siguen al jugador; color según lluvia y hora; la opacidad crece con la nubosidad
	_nubes.visible = Clima.nubosidad > 0.03
	_nubes.global_position = Vector3(p.x, 0.0, p.z)
	_nubes.rotation.y += _delta * 0.003
	var noche := 0.0
	var padre := get_parent()
	if padre != null and padre.get("ciclo") != null:
		noche = padre.ciclo.noche
	var tono := Color(0.92, 0.94, 0.97).lerp(Color(0.34, 0.36, 0.41), Clima.lluvia)
	tono = tono * lerpf(1.0, 0.18, noche)
	_mat_nubes.albedo_color = Color(tono.r, tono.g, tono.b, clampf(Clima.nubosidad * 1.05, 0.0, 0.92))
	if _charcos != null:
		_charcos.visible = Clima.humedad > 0.12
		_mat_charcos.albedo_color = Color(0.1, 0.13, 0.18, clampf((Clima.humedad - 0.1) * 1.05, 0.0, 0.88))

func _esta_cubierto(p: Vector3) -> bool:
	var punto := Vector2(p.x, p.z)
	if p.y < 3.5:
		for r in techos:
			if r.has_point(punto):
				return true
	var espacio := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p + Vector3(0, 14.0, 0))
	return not espacio.intersect_ray(q).is_empty()
