class_name CicloDia
extends Node

## Ciclo de día y noche ligado al reloj del juego (TimeManager: 1 h de juego = 150 s reales).
## Mueve el sol (sale 7:00 por el este, pasa por el sur y se pone 19:00 por el oeste; octubre en Guadalajara),
## cambia colores del cielo y de la luz ambiente, enciende la luna, las estrellas, las farolas y las ventanas.
## Lo crea Location (Location.ciclo); el campus le registra sus farolas y ventanas.

const SALIDA := 7.0
const PUESTA := 19.0
const ELEVACION_MAX := 60.0

var sun: DirectionalLight3D
var luna: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sky_shader: ShaderMaterial       # cielo "Stylized Premium" (Media y Alta); en Baja se usa el procedural
var sky: Sky
var estrellas: MultiMeshInstance3D
var indoor := false

## Luz nocturna: OmniLight3D de farolas y materiales emisivos (ventanas, cabezas de farola) con su energía base.
var farolas: Array = []
var luces_emisivas: Array = []   # [{"mat": StandardMaterial3D, "energia": float}]

var elevacion_deg := 0.0
var noche := 0.0
var luz_artificial := 0.0   # 0 de día .. 1 de noche (farolas y ventanas)
var neblina := 0.0          # 0..1 neblina matutina (06:30-08:30)
var sol_bajo := 0.0         # 0..1 sol rasante (contraluz del follaje)
var _sol_bajo_enviado := -1.0
var luz_aulas := 0.0        # 0..1 luz cálida de los salones (turno nocturno 18:00-21:30)
var luces_aulas: Array = []
var _acum := 1.0
## Cielo estilizado: viento integrado (desplaza las nubes), arcoíris tras la lluvia y datos para las pruebas/fotos.
const ARCOIRIS_HORAS := 0.25              # ~15 minutos del juego
const ARCOIRIS_NUBLADO := 0.65            # opacidad máxima al pasar de lluvia a nublado
static var arcoiris_intensidad := 0.0     # 0..1 (lo lee FotoMeta para la insignia del arcoíris)
static var arcoiris_dir := Vector3.ZERO   # hacia el centro del arco (opuesto al sol)
var arcoiris_restante := 0.0              # horas de juego que le quedan
var arcoiris := 0.0                       # intensidad actual 0..1
var arcoiris_max := 1.0                   # tope de la ocasión actual (1.0 despejado, 0.65 nublado)
var _viento_off := Vector2.ZERO
var _estado_previo := ""
var _hora_prev := -1.0
var nubes_cobertura := 0.0
var estrellas_vis := 0.0
var luna_vis := 0.0
var luna_pos := Vector3.UP

func _ready() -> void:
	_estado_previo = Clima.estado
	Clima.estado_cambiado.connect(_on_clima)
	actualizar()

## Lluvia/Tormenta → Despejado de día: aparece un arcoíris que dura ~15 minutos del juego.
func _on_clima(nuevo: String) -> void:
	if ["lluvia", "tormenta"].has(_estado_previo) and elevacion_deg > 4.0:
		if nuevo == "despejado":
			disparar_arcoiris(1.0)
		elif nuevo == "nublado":
			disparar_arcoiris(ARCOIRIS_NUBLADO)    # entre nubes se ve más tenue (65 %)
	_estado_previo = nuevo

func disparar_arcoiris(maximo := 1.0) -> void:
	arcoiris_restante = ARCOIRIS_HORAS
	arcoiris_max = maximo

func _process(delta: float) -> void:
	_viento_off += Vector2(0.0042, 0.0011) * (0.5 + 2.0 * Clima.viento + Clima.nubosidad) * delta
	_acum += delta
	if _acum >= 0.1 or Clima.destello > 0.0:
		_acum = 0.0
		actualizar()

func registrar_emisivo(mat: StandardMaterial3D, energia: float) -> void:
	luces_emisivas.append({"mat": mat, "energia": energia})

## Ventanas y vidrios de puertas de los salones: se encienden de 18:00 a 21:30 (y de día si llueve fuerte), no con las farolas.
func registrar_aula(mat: StandardMaterial3D, energia: float) -> void:
	luces_aulas.append({"mat": mat, "energia": energia})

func crear_estrellas(padre: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var punto := SphereMesh.new()
	punto.radius = 4.0
	punto.height = 8.0
	punto.radial_segments = 4
	punto.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 1, 0.92)
	punto.material = mat
	mm.mesh = punto
	mm.instance_count = 420
	for i in 420:
		var az := rng.randf() * TAU
		var el := rng.randf_range(deg_to_rad(6.0), deg_to_rad(88.0))
		var dir := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
		var s := rng.randf_range(0.5, 1.4)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), dir * 2500.0))
	estrellas = MultiMeshInstance3D.new()
	estrellas.name = "Estrellas"
	estrellas.multimesh = mm
	estrellas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(estrellas)
	estrellas.visible = false

func actualizar() -> void:
	if sun == null or env == null:
		return
	var h: float = TimeManager.hour
	var t: float = PI * (h - SALIDA) / (PUESTA - SALIDA)   # 0 al salir, PI al ponerse; fuera de [0, PI] el sol está bajo el horizonte
	var el: float = ELEVACION_MAX * sin(t)
	elevacion_deg = el
	var e := deg_to_rad(el)
	var sol_pos := RegistroCampus.dir_geo_a_juego(Vector3(cos(t) * cos(e), sin(e), sin(t) * cos(e)).normalized()) if not indoor else Vector3(cos(t) * cos(e), sin(e), sin(t) * cos(e)).normalized()
	sun.basis = Basis.looking_at(-sol_pos, Vector3.UP if absf(sol_pos.y) < 0.99 else Vector3.RIGHT)

	var dia := smoothstep(-4.0, 10.0, el)
	noche = 1.0 - dia
	luz_artificial = 1.0 - smoothstep(-4.0, 9.0, el)
	var crepusculo := clampf(1.0 - absf(el - 1.0) / 15.0, 0.0, 1.0)

	var nub: float = Clima.nubosidad
	sun.light_energy = 1.15 * clampf(el / 18.0, 0.0, 1.0) * (1.0 - 0.75 * nub) + Clima.destello * 1.4
	sun.light_color = Color(1.0, 0.55, 0.3).lerp(Color(1.0, 0.97, 0.9), clampf(el / 35.0, 0.0, 1.0))
	sun.shadow_enabled = Settings.calidad > 0 and sun.light_energy > 0.05
	luna.light_energy = 0.3 * noche
	luna.visible = noche > 0.02

	var cielo_dia := Color(0.25, 0.45, 0.75)
	var cielo_noche := Color(0.012, 0.02, 0.06)
	var hor_dia := Color(0.75, 0.8, 0.85)
	var hor_noche := Color(0.035, 0.05, 0.1)
	var top := cielo_noche.lerp(cielo_dia, dia).lerp(Color(0.3, 0.3, 0.55), crepusculo * 0.45)
	var hor := hor_noche.lerp(hor_dia, dia).lerp(Color(1.0, 0.55, 0.32), crepusculo * 0.85)
	# nubosidad: el cielo se apaga hacia un gris (más oscuro de noche)
	var luz_cielo := lerpf(0.14, 1.0, dia)
	top = top.lerp(Color(0.40, 0.42, 0.47) * luz_cielo, nub * 0.8)
	hor = hor.lerp(Color(0.56, 0.58, 0.62) * luz_cielo, nub * 0.85)
	if sky_shader != null:
		sky_shader.set_shader_parameter("sky_top_color", top)
		sky_shader.set_shader_parameter("sky_horizon_color", hor)
		sky_shader.set_shader_parameter("ground_horizon_color", hor * 0.8)
		sky_shader.set_shader_parameter("ground_bottom_color", Color(0.01, 0.012, 0.02).lerp(Color(0.3, 0.3, 0.3), dia))
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor * 0.8
	sky_mat.ground_bottom_color = Color(0.01, 0.012, 0.02).lerp(Color(0.3, 0.3, 0.3), dia)
	env.ambient_light_energy = (0.7 if indoor else 1.0) * lerpf(2.6, 1.0, dia) * (1.0 - 0.15 * nub) + Clima.destello * 3.0
	env.fog_light_color = hor
	# neblina matutina (06:30-08:30, con bordes suaves) y de tormenta: más densidad, neblina baja de horizonte y, en Alta, volumétrica
	neblina = smoothstep(6.2, 6.9, h) * (1.0 - smoothstep(8.0, 8.8, h))
	var bruma := clampf(maxf(neblina, Clima.lluvia * 0.8), 0.0, 1.0)
	env.fog_density = 0.0006 + 0.0006 * crepusculo + 0.0012 * nub + 0.0016 * Clima.lluvia + 0.0014 * neblina
	env.fog_light_color = hor.lerp(Color(0.82, 0.84, 0.86) * lerpf(0.4, 1.0, dia), neblina * 0.6)
	env.fog_height = 7.0
	env.fog_height_density = 0.14 * bruma
	env.fog_aerial_perspective = 0.55 * bruma
	if neblina < 0.02:
		Settings.ahorro_niebla = false     # se rearma al terminar la neblina matutina
	env.volumetric_fog_enabled = Settings.calidad >= 2 and not indoor and neblina > 0.08 and not Settings.ahorro_niebla
	env.volumetric_fog_density = 0.012 * neblina
	env.volumetric_fog_albedo = Color(0.88, 0.9, 0.92)
	env.volumetric_fog_length = 56.0
	env.volumetric_fog_sky_affect = 0.2
	# follaje a contraluz: 0 con el sol alto o de noche, 1 con el sol rasante
	sol_bajo = clampf((30.0 - el) / 22.0, 0.0, 1.0) if el > -3.0 else 0.0
	sol_bajo *= (1.0 - 0.8 * nub)
	if absf(sol_bajo - _sol_bajo_enviado) > 0.02:
		_sol_bajo_enviado = sol_bajo
		RenderingServer.global_shader_parameter_set("sol_bajo", sol_bajo)

	_actualizar_cielo(h, dia, crepusculo, nub, sol_pos)
	if estrellas:
		estrellas.visible = Settings.calidad == 0 and noche > 0.35 and Clima.nubosidad < 0.8
		var a := clampf((noche - 0.35) / 0.4, 0.0, 1.0)
		((estrellas.multimesh.mesh as SphereMesh).material as StandardMaterial3D).albedo_color = Color(1, 1, 0.92, 1) * a
	for l in farolas:
		if is_instance_valid(l):
			l.visible = luz_artificial > 0.02
			l.light_energy = 2.4 * luz_artificial
	for r in luces_emisivas:
		(r["mat"] as StandardMaterial3D).emission_energy_multiplier = float(r["energia"]) * luz_artificial
	var h_a: float = TimeManager.hour
	var turno := smoothstep(17.3, 18.0, h_a) * (1.0 - smoothstep(21.5, 21.8, h_a))
	var clases := smoothstep(6.5, 7.5, h_a) * (1.0 - smoothstep(21.5, 21.8, h_a))
	luz_aulas = maxf(turno, 0.7 * Clima.lluvia * clases)
	for r in luces_aulas:
		(r["mat"] as StandardMaterial3D).emission_energy_multiplier = float(r["energia"]) * luz_aulas

## Parámetros del cielo estilizado: nubes (cobertura, viento, tinte de atardecer, gris de lluvia), estrellas y luna de 19:30 a 06:00 con el
## cielo despejado, luna opuesta al sol, y el arcoíris posterior a la lluvia (intensidad con entrada y salida suaves).
func _actualizar_cielo(h: float, dia: float, crepusculo: float, nub: float, sol_pos: Vector3) -> void:
	# arcoíris: descuenta tiempo de juego (los saltos de reloj grandes no cuentan)
	if _hora_prev >= 0.0:
		var dh := fposmod(h - _hora_prev, 24.0)
		if dh < 1.0 and arcoiris_restante > 0.0:
			arcoiris_restante = maxf(arcoiris_restante - dh, 0.0)
	_hora_prev = h
	var frac := arcoiris_restante / ARCOIRIS_HORAS
	arcoiris = smoothstep(0.0, 0.18, 1.0 - frac) * smoothstep(0.0, 0.3, frac) if arcoiris_restante > 0.0 else 0.0
	arcoiris *= arcoiris_max * smoothstep(2.0, 6.0, elevacion_deg) * (1.0 - clampf(Clima.lluvia * 2.0, 0.0, 1.0))
	# antisolar con elevación acotada (el arco se ve sobre el horizonte aunque el sol esté alto)
	var anti := Vector3(-sol_pos.x, 0.0, -sol_pos.z)
	anti = anti.normalized() if anti.length() > 0.001 else Vector3.FORWARD
	var el_anti := -minf(maxf(elevacion_deg, 0.0), 16.0)
	arcoiris_dir = (anti * cos(deg_to_rad(el_anti)) + Vector3.UP * sin(deg_to_rad(el_anti))).normalized()
	arcoiris_intensidad = arcoiris
	# luna opuesta al sol; la luz azulada de la luna sale de su posición en el cielo
	luna_pos = (-sol_pos).normalized()
	if luna != null and luna_pos.y > 0.02:
		luna.basis = Basis.looking_at(-luna_pos, Vector3.UP if absf(luna_pos.y) < 0.99 else Vector3.RIGHT)
	# estrellas y luna: de 19:30 a 06:00 y con poca nube
	var ventana := smoothstep(19.0, 19.8, h) if h >= 12.0 else 1.0 - smoothstep(5.4, 6.2, h)
	estrellas_vis = ventana * noche * (1.0 - clampf(nub * 1.5, 0.0, 1.0))
	luna_vis = noche * (1.0 - clampf(nub * 0.9, 0.0, 1.0)) * smoothstep(-0.02, 0.1, luna_pos.y)
	# nubes
	nubes_cobertura = clampf(0.4 + 0.55 * nub, 0.0, 1.0)
	var atardecer := smoothstep(17.5, 18.1, h) * (1.0 - smoothstep(18.8, 19.3, h))
	var amanecer := smoothstep(6.4, 6.9, h) * (1.0 - smoothstep(7.3, 7.9, h))
	var tinte := Color(1.0, 0.52, 0.28).lerp(Color(0.72, 0.45, 0.88), smoothstep(18.3, 19.0, h))
	var tinte_cant := maxf(atardecer, amanecer * 0.6) * (1.0 - 0.7 * nub)
	var luz_n := lerpf(0.0, 1.0, dia)
	# material de cielo: estilizado en Media/Alta, procedural en Baja
	if sky != null and sky_shader != null:
		var objetivo: Material = sky_shader if Settings.calidad >= 1 else sky_mat
		if sky.sky_material != objetivo:
			sky.sky_material = objetivo
	var sm := sky_shader
	if sm == null:
		return
	sm.set_shader_parameter("sol_dir", sol_pos)
	sm.set_shader_parameter("sol_color", Color(1.0, 0.7, 0.45).lerp(Color(1.0, 0.96, 0.88), clampf(elevacion_deg / 30.0, 0.0, 1.0)))
	sm.set_shader_parameter("luna_dir", luna_pos)
	sm.set_shader_parameter("antisol_dir", arcoiris_dir)
	sm.set_shader_parameter("cobertura", nubes_cobertura)
	sm.set_shader_parameter("oscuridad_nubes", clampf(Clima.lluvia * 0.75 + nub * 0.25, 0.0, 1.0))
	sm.set_shader_parameter("luz_nubes", luz_n)
	sm.set_shader_parameter("tinte_nubes", tinte)
	sm.set_shader_parameter("tinte_cant", tinte_cant)
	sm.set_shader_parameter("estrellas_vis", estrellas_vis)
	sm.set_shader_parameter("luna_vis", luna_vis)
	sm.set_shader_parameter("arcoiris", arcoiris)
	sm.set_shader_parameter("viento", _viento_off)
	sm.set_shader_parameter("fase", fmod(Time.get_ticks_msec() * 0.0008, TAU))
