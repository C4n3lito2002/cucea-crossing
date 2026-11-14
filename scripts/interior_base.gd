class_name InteriorBase
extends Node3D

## Base de los interiores que se generan al entrar (salones, CERI, Edificio L): se construyen debajo del campus
## (ControladorSalones los coloca en (0,-300,0)), en la capa 2 (el sol y la luna del campus no los alumbran) y con su PROPIO
## entorno de iluminación (`entorno`), que ControladorSalones asigna a la cámara del jugador mientras está dentro: luz ambiental
## propia (no la del cielo) y fondo oscuro. Al salir se destruyen.

const CAPA_INTERIOR := 2

var salida: InteractionZone
var personas: Array[AvatarNPC] = []
var lamparas: Array[OmniLight3D] = []
var entorno: Environment
var spring_largo := 2.4          # distancia de la cámara en 3ª persona dentro de este interior
var cam_fov := 72.0
var limites := Vector3(4.45, 3.1, 3.95)   # semiancho x, alto máx y semifondo z (pruebas de la cámara)
var _rng := RandomNumberGenerator.new()

func entrada_local() -> Vector3:
	return Vector3(0, 0.95, 0)

## Orientación del jugador al entrar (0 = mira a −z local).
func yaw_entrada() -> float:
	return 0.0

## Entorno de iluminación propio: ambiente de color (no del cielo), sin reflejos del cielo, ACES, SSAO y glow suaves.
func crear_entorno(color_ambiente: Color, energia: float) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.03, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = color_ambiente
	env.ambient_light_energy = energia
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = Settings.calidad > 0
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.8
	env.ssao_light_affect = 0.2
	env.glow_enabled = Settings.calidad > 0
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	entorno = env
	return env

func _caja(nombre: String, pos: Vector3, size: Vector3, color: Color, colision := true, emision := 0.0, rugosidad := 0.9, rot_y := 0.0) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rugosidad
	if emision > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emision
	mi.mesh = bm
	mi.material_override = mat
	if colision:
		var cuerpo := StaticBody3D.new()
		cuerpo.name = nombre
		cuerpo.position = pos
		cuerpo.rotation.y = rot_y
		cuerpo.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cuerpo.add_child(cs)
		add_child(cuerpo)
		return cuerpo
	mi.name = nombre
	mi.position = pos
	mi.rotation.y = rot_y
	add_child(mi)
	return mi

## Columna o esquina con biseles: un prisma y cuatro tiras a 45° que le quitan lo agresivo a la arista.
func _columna_biselada(nombre: String, pos: Vector3, lado: float, alto: float, color: Color) -> void:
	_caja(nombre, pos + Vector3(0, alto / 2.0, 0), Vector3(lado, alto, lado), color)
	var d := lado * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var t := _caja(nombre + "Bisel", pos + Vector3(sx * d, alto / 2.0, sz * d), Vector3(lado * 0.28, alto, lado * 0.28), color.lightened(0.05), false, 0.0, 0.7)
			t.rotation.y = PI / 4.0

func _luz(pos: Vector3, color: Color, energia: float, rango: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = color
	o.light_energy = energia
	o.omni_range = rango
	o.light_cull_mask = 1 << (CAPA_INTERIOR - 1)
	o.shadow_enabled = false
	add_child(o)
	lamparas.append(o)
	return o

func _texto(texto: String, pos: Vector3, tam: int, rot_y_deg := 0.0, color := Color.WHITE, px := 0.004) -> Label3D:
	var l := Label3D.new()
	l.text = texto
	l.font_size = tam
	l.pixel_size = px
	l.outline_size = 6
	l.modulate = color
	l.position = pos
	l.rotation_degrees.y = rot_y_deg
	add_child(l)
	return l

func _capa(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = 1 << (CAPA_INTERIOR - 1)

func _capa_recursiva(n: Node) -> void:
	_capa(n)
	for h in n.get_children():
		if h is SubViewport:
			continue
		_capa_recursiva(h)

func _esfera(nombre: String, pos: Vector3, radio: float, color: Color, emision := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radio
	sm.height = radio * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if emision > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emision
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.name = nombre
	add_child(mi)
	return mi

## Persona del interior. `pos` = pies (de pie) o la cadera sobre el asiento (sentada, ya con la altura del asiento).
func _persona(pos: Vector3, yaw: float, sentada := false, app: Dictionary = {}) -> AvatarNPC:
	var m := AvatarNPC.new()
	m.name = "Persona"
	add_child(m)
	m.construir(app if not app.is_empty() else Profile.aleatorio(_rng), _rng.randf() < 0.6, false)
	m.position = Vector3(pos.x, pos.y - (0.82 * m.escala_y() if sentada else 0.0), pos.z)
	m.rotation.y = yaw
	if sentada:
		m.sentar()
	m.colision(true)
	personas.append(m)
	return m

## Asiento libre para el jugador ("[E] Tomar asiento"): `pos_cadera` y `yaw` locales a este interior; `clave` identifica el lugar
## (código del salón, "CERI", "EDIFICIO_L") para la asistencia de Mi Horario CUCEA.
func registrar_asiento(pos_cadera: Vector3, yaw: float, clave: String) -> void:
	var loc := get_parent()
	if loc != null and loc.get("asientos") != null:
		(loc.get("asientos") as Asientos).registrar(self, pos_cadera, yaw, clave, "Tomar asiento")

## Pantalla plana (QuadMesh, UV completo 0..1; un BoxMesh usa un atlas y mostraría solo un pedazo de la textura). Sin sombreado.
func _pantalla_quad(nombre: String, pos: Vector3, tam: Vector2, rot_y_deg: float, textura: Texture2D) -> StandardMaterial3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = tam
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = textura
	qm.material = mat
	mi.mesh = qm
	mi.position = pos
	mi.rotation_degrees.y = rot_y_deg
	mi.name = nombre
	add_child(mi)
	return mat
