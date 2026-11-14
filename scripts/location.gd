class_name Location
extends Node3D

## Base de las escenas greybox del Lunes. Cada ubicación hereda de esta clase y
## sobreescribe _build() (geometría con cajas) y _start() (diálogos/objetivos).
## Provee helpers para cajas, letreros, zonas de interacción y NPCs placeholder.

const PLAYER_SCENE := preload("res://scenes/jugador.tscn")

@export var location_name: String = ""
## Interiores: techo y luz de ambiente baja.
@export var indoor: bool = false

var spawn_position := Vector3(0, 1.0, 0)
var spawn_yaw_deg := 0.0
var player: CharacterBody3D
var ciclo: CicloDia            # día/noche ligado al reloj del juego
var clima_visual: ClimaVisual   # lluvia, nubes y charcos (solo exteriores)
var ambiente: AmbienteSonoro   # viento, tráfico, pájaros/grillos, todo sintetizado
var _superficies: Array = []   # [{rect: Rect2 (x,z), tipo: String}] las últimas registradas tienen prioridad

func _ready() -> void:
	_setup_environment()
	_build()
	_spawn_player()
	ambiente = AmbienteSonoro.new()
	ambiente.name = "AmbienteSonoro"
	ambiente.indoor = indoor
	ambiente.player = player
	add_child(ambiente)
	Settings.apply_graphics()
	GameUI.show_location(location_name)
	await get_tree().create_timer(0.6).timeout
	await _start()

## Geometría de la ubicación (sobreescribir).
func _build() -> void:
	pass

## Lógica al empezar: diálogos, objetivos, zonas (sobreescribir).
func _start() -> void:
	pass

# ---------------------------------------------------------------- entorno y jugador

func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.45, 0.75)
	sky_mat.sky_horizon_color = Color(0.75, 0.8, 0.85)
	sky_mat.ground_bottom_color = Color(0.3, 0.3, 0.3)
	sky_mat.ground_horizon_color = Color(0.6, 0.6, 0.6)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL   # el cielo cambia cada 0.1 s: el mapa de radiancia se reparte entre cuadros
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var sky_shader := ShaderMaterial.new()
	sky_shader.shader = load("res://shaders/cielo_stylized.gdshader")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7 if indoor else 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_sky_affect = 0.25
	var we := WorldEnvironment.new()
	we.environment = env
	we.add_to_group("mundo_env")
	add_child(we)
	Texturas.reiniciar_escena()

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	sun.add_to_group("sol")
	add_child(sun)
	var luna := DirectionalLight3D.new()
	luna.name = "Luna"
	luna.light_color = Color(0.55, 0.65, 1.0)
	luna.rotation_degrees = Vector3(-55, 40, 0)
	luna.shadow_enabled = false
	luna.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(luna)

	# Ciclo de día y noche según el reloj del juego (sol, cielo, luna, estrellas, farolas y ventanas)
	ciclo = CicloDia.new()
	ciclo.name = "CicloDia"
	ciclo.sun = sun
	ciclo.luna = luna
	ciclo.env = env
	ciclo.sky_mat = sky_mat
	ciclo.sky_shader = sky_shader
	ciclo.sky = sky
	ciclo.indoor = indoor
	add_child(ciclo)
	Clima.interior = indoor
	if not indoor:
		ciclo.crear_estrellas(self)
		clima_visual = ClimaVisual.new()
		clima_visual.name = "ClimaVisual"
		add_child(clima_visual)
	ciclo.actualizar()

## Registra una zona del piso (rect en x,z) con su superficie para el sonido de los pasos: concreto, loseta, adoquin, pasto,
## tierra, madera o agua. Lo que no esté registrado usa la superficie por defecto de la escena.
func registrar_superficie(rect: Rect2, tipo: String) -> void:
	_superficies.append({"rect": rect, "tipo": tipo})

## Superficie bajo una posición del mundo (la usa el jugador para los pasos).
func superficie_en(pos: Vector3) -> String:
	if Clima.charco_en(pos):
		return "agua"
	var punto := Vector2(pos.x, pos.z)
	for i in range(_superficies.size() - 1, -1, -1):
		if _superficies[i]["rect"].has_point(punto):
			return _superficies[i]["tipo"]
	return superficie_defecto()

func superficie_defecto() -> String:
	return "loseta" if indoor else "concreto"

func set_spawn(pos: Vector3, yaw_deg := 0.0) -> void:
	spawn_position = pos
	spawn_yaw_deg = yaw_deg

func _spawn_player() -> void:
	var override: Variant = Mission.consume_spawn()
	if override != null:
		spawn_position = override["pos"]
		spawn_yaw_deg = override["yaw"]
	player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.position = spawn_position
	player.rotation_degrees.y = spawn_yaw_deg
	player.interior = indoor

# ---------------------------------------------------------------- helpers de greybox

## Caja sólida (o decorativa si collide=false). `pos` es el centro de la caja.
func box(node_name: String, pos: Vector3, size: Vector3, color: Color, collide := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	add_child(body)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	body.add_child(mesh)
	if collide:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
	return body

## Cilindro sólido (o decorativo si collide=false). `pos` es el centro.
func cylinder(node_name: String, pos: Vector3, radius: float, height: float, color: Color, collide := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	add_child(body)
	var mesh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mesh.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	body.add_child(mesh)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = radius
		sh.height = height
		cs.shape = sh
		body.add_child(cs)
	return body

## Letrero de texto 3D. yaw_deg gira el letrero (0 = mira hacia +Z).
func sign_text(text: String, pos: Vector3, yaw_deg := 0.0, font_size := 64, color := Color.WHITE, billboard := false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation_degrees.y = yaw_deg
	l.pixel_size = 0.01
	l.font_size = font_size
	l.modulate = color
	l.outline_size = 12
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(l)
	return l

## Zona de interacción lista para conectar: z.interacted.connect(...)
func zone(node_name: String, pos: Vector3, size: Vector3, prompt: String) -> InteractionZone:
	var z := InteractionZone.new()
	z.name = node_name
	z.position = pos
	z.zone_size = size
	z.prompt_text = prompt
	add_child(z)
	return z

## NPC placeholder: cápsula de color con su nombre encima.
func npc(npc_name: String, pos: Vector3, color: Color) -> Node3D:
	var n := Node3D.new()
	n.name = npc_name
	n.position = pos
	add_child(n)
	var mesh := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.4
	cm.height = 1.8
	mesh.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	n.add_child(mesh)
	var l := Label3D.new()
	l.text = npc_name
	l.position = Vector3(0, 1.3, 0)
	l.pixel_size = 0.01
	l.font_size = 48
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.add_child(l)
	return n

func add_light(pos: Vector3, energy := 1.2, light_range := 12.0) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_energy = energy
	o.omni_range = light_range
	add_child(o)
	return o

## Cuarto con piso, 4 muros y techo. `center` = centro del piso (y = nivel del piso).
func room(prefix: String, center: Vector3, size: Vector3, wall_color: Color, floor_color: Color) -> void:
	var t := 0.3
	box(prefix + "Piso", center + Vector3(0, -0.25, 0), Vector3(size.x, 0.5, size.z), floor_color)
	box(prefix + "MuroN", center + Vector3(0, size.y / 2, -size.z / 2), Vector3(size.x, size.y, t), wall_color)
	box(prefix + "MuroS", center + Vector3(0, size.y / 2, size.z / 2), Vector3(size.x, size.y, t), wall_color)
	box(prefix + "MuroE", center + Vector3(size.x / 2, size.y / 2, 0), Vector3(t, size.y, size.z), wall_color)
	box(prefix + "MuroO", center + Vector3(-size.x / 2, size.y / 2, 0), Vector3(t, size.y, size.z), wall_color)
	box(prefix + "Techo", center + Vector3(0, size.y + 0.15, 0), Vector3(size.x + t * 2, 0.3, size.z + t * 2), wall_color.darkened(0.25))

## Piso exterior grande + cerca perimetral para que el jugador no se caiga del mapa.
func outdoor_ground(size: Vector2, color: Color) -> void:
	box("Suelo", Vector3(0, -0.5, 0), Vector3(size.x, 1.0, size.y), color)
	var fence := Color(0.35, 0.35, 0.38)
	box("CercaN", Vector3(0, 1.0, -size.y / 2), Vector3(size.x, 2.0, 0.4), fence)
	box("CercaS", Vector3(0, 1.0, size.y / 2), Vector3(size.x, 2.0, 0.4), fence)
	box("CercaE", Vector3(size.x / 2, 1.0, 0), Vector3(0.4, 2.0, size.y), fence)
	box("CercaO", Vector3(-size.x / 2, 1.0, 0), Vector3(0.4, 2.0, size.y), fence)
