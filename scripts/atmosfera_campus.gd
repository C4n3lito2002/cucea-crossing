class_name AtmosferaCampus
extends Node3D

## Partículas ambientales (solo exploración libre, apagadas en calidad Baja y en interiores):
##  - HOJAS que caen suavemente de los árboles durante el día (más con viento; no con lluvia ni de noche).
##  - MOTAS DE LUZ / insectos nocturnos alrededor de las 4 farolas encendidas más cercanas (se apagan con lluvia).
## Siguen al jugador, así que el costo es fijo (≈150 hojas y ≈60 motas).

const N_MOTAS := 4

var location: Location
var hojas: GPUParticles3D
var motas: Array[GPUParticles3D] = []
var _t := 0.0

func _ready() -> void:
	hojas = GPUParticles3D.new()
	hojas.name = "HojasCayendo"
	hojas.amount = 150
	hojas.lifetime = 14.0
	hojas.visibility_aabb = AABB(Vector3(-30, -14, -30), Vector3(60, 16, 60))
	hojas.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 0.5, 24)
	pm.direction = Vector3(0.3, -1, 0.1)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.7
	pm.gravity = Vector3(0.12, -0.5, 0.05)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.4
	pm.turbulence_noise_scale = 3.0
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.angular_velocity_min = -90.0
	pm.angular_velocity_max = 90.0
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.35, 0.6, 0.25), Color(0.55, 0.7, 0.25), Color(0.85, 0.7, 0.2), Color(0.6, 0.38, 0.15)])
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	var rampa := GradientTexture1D.new()
	rampa.gradient = g
	pm.color_initial_ramp = rampa
	hojas.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.11)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.8
	qm.material = mat
	hojas.draw_pass_1 = qm
	hojas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hojas.emitting = false
	add_child(hojas)
	for i in N_MOTAS:
		var m := GPUParticles3D.new()
		m.name = "MotasLuz%d" % i
		m.amount = 15
		m.lifetime = 5.0
		m.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 6, 8))
		var pmm := ParticleProcessMaterial.new()
		pmm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pmm.emission_sphere_radius = 1.8
		pmm.direction = Vector3(0, 1, 0)
		pmm.spread = 180.0
		pmm.initial_velocity_min = 0.05
		pmm.initial_velocity_max = 0.3
		pmm.gravity = Vector3.ZERO
		pmm.turbulence_enabled = true
		pmm.turbulence_noise_strength = 0.9
		pmm.turbulence_noise_scale = 2.0
		pmm.scale_min = 0.5
		pmm.scale_max = 1.2
		m.process_material = pmm
		var qm2 := QuadMesh.new()
		qm2.size = Vector2(0.06, 0.06)
		var mat2 := StandardMaterial3D.new()
		mat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat2.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat2.albedo_color = Color(1.0, 0.92, 0.55)
		mat2.emission_enabled = true
		mat2.emission = Color(1.0, 0.85, 0.4)
		mat2.emission_energy_multiplier = 3.0
		qm2.material = mat2
		m.draw_pass_1 = qm2
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.emitting = false
		add_child(m)
		motas.append(m)

func _process(delta: float) -> void:
	var j: Node3D = location.player
	if j == null:
		return
	hojas.global_position = j.global_position + Vector3(0, 10.0, 0)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.6
	var h := TimeManager.hour
	var activo := Settings.calidad > 0 and not Clima.interior
	var llueve := Clima.estado == "lluvia" or Clima.estado == "tormenta"
	var dia := h >= 7.0 and h < 19.0 and not llueve
	hojas.emitting = activo and dia
	hojas.amount_ratio = clampf(0.25 + (Clima.viento - 0.1) * 2.0, 0.25, 1.0)
	var noche: bool = location.ciclo != null and location.ciclo.luz_artificial > 0.4
	var quiere := activo and noche and not llueve
	# las motas siguen a las farolas encendidas más cercanas
	var cand: Array = []
	if quiere and location.ciclo != null:
		for l in location.ciclo.farolas:
			if is_instance_valid(l) and (l as Node3D).visible:
				var d := (l as Node3D).global_position.distance_to(j.global_position)
				if d < 45.0:
					cand.append([d, (l as Node3D).global_position])
		cand.sort_custom(func(a, b): return a[0] < b[0])
	for i in motas.size():
		if i < cand.size():
			motas[i].global_position = (cand[i][1] as Vector3) - Vector3(0, 0.8, 0)
			motas[i].emitting = true
		else:
			motas[i].emitting = false
