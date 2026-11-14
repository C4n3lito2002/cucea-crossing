class_name SalonInterior
extends InteriorBase

## Salón estándar de CUCEA generado al abrir una puerta: loseta, pintarrón con plumones, pantalla de proyección y proyector, escritorio
## y silla del profesor, filas de mesabancos, lámparas de techo y tres ventanas que muestran el exterior REAL (una cámara en la
## puerta del salón dentro del mismo mundo, vista en un SubViewport). Durante clases hay un profesor y estudiantes sentados.
## Se construye debajo del campus (ControladorSalones lo pone lejos de todo) y se destruye al salir. Sus mallas van en la capa 2:
## el sol y la luna del campus (capa 1) no lo alumbran; solo sus propias lámparas.

const ANCHO := 9.0
const FONDO := 8.0
const ALTO := 3.2

var codigo := ""
var hay_clase := false
var asientos: Array[Vector3] = []     # posiciones locales (cadera) de las sillas de los alumnos
var ventana_vp: SubViewport
var voz: AudioStreamPlayer3D
var ambiente_aula: AudioStreamPlayer3D
var energia_objetivo := 0.5
var _mat_pantalla: StandardMaterial3D
var dia_semana := 0
var tema := ""
var diapositiva := 0
var _t_slide := 0.0
var _ocupados: Array = []
var _t_vista := 0.0

func entrada_local() -> Vector3:
	return Vector3(-3.3, 0.95, 2.7)

func construir(cod: String, ext_base: Vector3, ext_n: Vector3, con_clase: bool) -> void:
	codigo = cod
	hay_clase = con_clase
	_rng.seed = cod.hash()
	dia_semana = posmod(TimeManager.day_of_week, 5)
	name = "Salon_" + cod
	var madera := Color(0.55, 0.4, 0.28)
	var pared := Color(0.93, 0.91, 0.85)
	# envolvente
	var piso := _caja("Piso", Vector3(0, -0.1, 0), Vector3(ANCHO + 0.4, 0.2, FONDO + 0.4), Color(0.84, 0.82, 0.78))
	Texturas.aplicar(piso, "loseta")
	_caja("Techo", Vector3(0, ALTO + 0.1, 0), Vector3(ANCHO + 0.4, 0.2, FONDO + 0.4), Color(0.94, 0.94, 0.93))
	_caja("ParedFrente", Vector3(0, ALTO / 2.0, -FONDO / 2.0 - 0.1), Vector3(ANCHO + 0.4, ALTO, 0.2), pared)
	_caja("ParedFondo", Vector3(0, ALTO / 2.0, FONDO / 2.0 + 0.1), Vector3(ANCHO + 0.4, ALTO, 0.2), pared)
	_caja("ParedOeste", Vector3(-ANCHO / 2.0 - 0.1, ALTO / 2.0, 0), Vector3(0.2, ALTO, FONDO), pared)
	_caja("ParedEste", Vector3(ANCHO / 2.0 + 0.1, ALTO / 2.0, 0), Vector3(0.2, ALTO, FONDO), pared)
	_caja("Rodapie", Vector3(0, 0.08, -FONDO / 2.0 + 0.02), Vector3(ANCHO, 0.16, 0.04), Color(0.25, 0.25, 0.3), false)
	_caja("FranjaAzul", Vector3(-ANCHO / 2.0 + 0.02, 0.9, 0), Vector3(0.04, 0.12, FONDO), Color(0.1, 0.22, 0.6), false)
	# puerta de salida (pared del fondo, a la izquierda)
	_caja("PuertaSalida", Vector3(-3.3, 1.05, FONDO / 2.0 - 0.04), Vector3(1.0, 2.1, 0.06), Color(0.34, 0.23, 0.14), false)
	_caja("MarcoPuerta", Vector3(-3.3, 1.1, FONDO / 2.0 - 0.02), Vector3(1.2, 2.2, 0.03), Color(0.26, 0.24, 0.22), false)
	var etiqueta := Label3D.new()
	etiqueta.text = "Aula " + cod
	etiqueta.font_size = 72
	etiqueta.pixel_size = 0.004
	etiqueta.outline_size = 8
	etiqueta.position = Vector3(-3.3, 2.55, FONDO / 2.0 - 0.05)
	etiqueta.rotation_degrees.y = 180
	_capa(etiqueta)
	add_child(etiqueta)
	# pintarrón con bandeja y plumones
	_caja("MarcoPintarron", Vector3(-1.2, 1.55, -FONDO / 2.0 + 0.03), Vector3(3.6, 1.3, 0.03), Color(0.62, 0.64, 0.68), false)
	var pintarron := _caja("Pintarron", Vector3(-1.2, 1.55, -FONDO / 2.0 + 0.06), Vector3(3.4, 1.15, 0.03), Color(0.97, 0.97, 0.98), false, 0.15)
	if hay_clase:   # garabatos de marcador de la clase (un quad: el BoxMesh usa un atlas de UV)
		_pantalla_quad("PintarronTrazos", Vector3(-1.2, 1.55, -FONDO / 2.0 + 0.085), Vector2(3.4, 1.15), 0.0, Diapositivas.pintarron())
	_caja("BandejaPlumones", Vector3(-1.2, 0.9, -FONDO / 2.0 + 0.12), Vector3(3.2, 0.04, 0.12), Color(0.62, 0.64, 0.68), false)
	for i in 4:
		var col: Color = [Color(0.85, 0.15, 0.15), Color(0.15, 0.25, 0.8), Color(0.1, 0.1, 0.12), Color(0.15, 0.6, 0.25)][i]
		_caja("Plumon", Vector3(-1.9 + i * 0.22, 0.94, -FONDO / 2.0 + 0.12), Vector3(0.13, 0.025, 0.025), col, false)
	# pantalla de proyección (a la derecha del pintarrón) y proyector
	_caja("TuboPantalla", Vector3(2.7, 2.62, -FONDO / 2.0 + 0.12), Vector3(2.2, 0.09, 0.09), Color(0.75, 0.75, 0.78), false)
	# pantalla de proyección: blanca si no hay clase; con clase proyecta diapositivas que cambian cada 7 s
	_mat_pantalla = _pantalla_quad("Pantalla", Vector3(2.7, 1.8, -FONDO / 2.0 + 0.1), Vector2(2.1, 1.6), 0.0, Diapositivas.textura(0, dia_semana) if hay_clase else null)
	if not hay_clase:
		_mat_pantalla.albedo_color = Color(0.96, 0.96, 0.93)
	if hay_clase:   # tema del día de la materia, bajo la pantalla
		var loc := get_parent()
		var mat: String = ""
		if loc != null and loc.get("horario") != null:
			mat = (loc.get("horario") as Horario).materia_de_clave(cod)
		tema = Horario.tema_de(mat, dia_semana)
		if mat != "":
			_texto("%s · %s" % [mat, tema], Vector3(2.7, 0.88, -FONDO / 2.0 + 0.12), 40, 0.0, Color(1.0, 0.95, 0.8), 0.0045)
	_caja("Proyector", Vector3(0.6, ALTO - 0.12, 0.6), Vector3(0.42, 0.14, 0.36), Color(0.3, 0.3, 0.33), false)
	_caja("SoporteProyector", Vector3(0.6, ALTO - 0.03, 0.6), Vector3(0.06, 0.06, 0.06), Color(0.2, 0.2, 0.2), false)
	# escritorio y silla del profesor
	_caja("EscritorioProf", Vector3(-1.2, 0.75, -2.7), Vector3(1.6, 0.05, 0.7), madera)
	_caja("CuerpoEscritorio", Vector3(-1.2, 0.37, -2.7), Vector3(1.5, 0.74, 0.6), madera.darkened(0.2))
	_caja("SillaProfAsiento", Vector3(-1.2, 0.46, -3.35), Vector3(0.48, 0.06, 0.46), Color(0.15, 0.15, 0.18), false)
	_caja("SillaProfRespaldo", Vector3(-1.2, 0.8, -3.58), Vector3(0.48, 0.55, 0.05), Color(0.15, 0.15, 0.18), false)
	# mesabancos: 4 filas x 4 columnas, pasillo libre hacia la puerta
	var n0_mesas := get_child_count()
	for fila_i in 4:
		for col_i in 4:
			var x: float = [-2.4, -0.8, 0.8, 2.4][col_i]
			var z: float = [-1.2, 0.0, 1.2, 2.4][fila_i]
			_caja("Mesa", Vector3(x, 0.74, z), Vector3(0.7, 0.04, 0.45), madera)
			_caja("PataMesa", Vector3(x, 0.37, z), Vector3(0.62, 0.72, 0.05), Color(0.35, 0.35, 0.4), false)
			_caja("Asiento", Vector3(x, 0.44, z + 0.55), Vector3(0.42, 0.05, 0.4), Color(0.2, 0.3, 0.55), false)
			_caja("Respaldo", Vector3(x, 0.72, z + 0.76), Vector3(0.42, 0.42, 0.05), Color(0.2, 0.3, 0.55), false)
			asientos.append(Vector3(x, 0.47, z + 0.5))
	for i_c in range(n0_mesas, get_child_count()):   # mobiliario interior de las bancas: recorte por distancia (al salir del salón se destruye todo)
		DistanciaLOD.detalle(get_child(i_c), DistanciaLOD.MOBILIARIO)
	# lámparas de techo: encendidas durante la clase (paneles emisivos + luces cálidas)
	for lx in [-2.4, 2.4]:
		for lz in [-2.2, 0.4, 2.8]:
			_caja("Lampara", Vector3(lx, ALTO - 0.04, lz), Vector3(1.3, 0.05, 0.3), Color(0.95, 0.95, 0.9), false, 2.4 if hay_clase else 0.0)
	for lz in [-2.2, 0.4, 2.8]:
		var o := OmniLight3D.new()
		o.position = Vector3(0, ALTO - 0.4, lz)
		o.light_color = Color(1.0, 0.93, 0.8)
		o.omni_range = 7.0
		o.light_energy = 1.6 if hay_clase else 0.0
		o.light_cull_mask = 1 << (CAPA_INTERIOR - 1)
		o.shadow_enabled = false
		o.visible = hay_clase
		add_child(o)
		lamparas.append(o)
	# luz tenue de ambiente aunque no haya clase (para poder ver por la puerta)
	var tenue := OmniLight3D.new()
	tenue.position = Vector3(0, ALTO - 0.5, 0)
	tenue.omni_range = 9.0
	tenue.light_energy = 0.35
	tenue.light_cull_mask = 1 << (CAPA_INTERIOR - 1)
	add_child(tenue)
	_ventanas(ext_base, ext_n)
	# salida
	salida = InteractionZone.new()
	salida.prompt_text = "Salir del salón"
	salida.zone_size = Vector3(1.8, 2.4, 1.8)
	salida.position = Vector3(-3.3, 1.2, FONDO / 2.0 - 0.9)
	add_child(salida)
	if hay_clase:
		_poblar()
	# asientos libres para el jugador ("[E] Tomar asiento": registra la asistencia si es su clase)
	for k in asientos.size():
		if not _ocupados.has(k):
			registrar_asiento(asientos[k], 0.0, codigo)
	# iluminación propia: fluorescentes (cálido-neutro) con clase; penumbra azulada y baja sin clase
	energia_objetivo = 0.55 if hay_clase else 0.14
	crear_entorno(Color(1.0, 0.96, 0.88) if hay_clase else Color(0.42, 0.46, 0.56), energia_objetivo)
	_audio()
	_capa_recursiva(self)

## Voz del profesor (síntesis por formantes) y ambiente de aula, espacializados en el bus "Clase".
func _audio() -> void:
	if not hay_clase:
		return
	voz = AudioStreamPlayer3D.new()
	voz.name = "VozProfesor"
	voz.stream = SonidoProcedural.voz_profesor()
	voz.bus = "Clase"
	voz.volume_db = -9.0
	voz.unit_size = 5.0
	voz.max_distance = 18.0
	voz.position = Vector3(-2.3, 1.6, -3.1)
	add_child(voz)
	voz.play(_rng.randf() * 6.0)
	ambiente_aula = AudioStreamPlayer3D.new()
	ambiente_aula.name = "AmbienteAula"
	ambiente_aula.stream = SonidoProcedural.ambiente_clase()
	ambiente_aula.bus = "Clase"
	ambiente_aula.volume_db = -14.0
	ambiente_aula.unit_size = 6.0
	ambiente_aula.max_distance = 18.0
	ambiente_aula.position = Vector3(0.5, 1.5, 0.5)
	add_child(ambiente_aula)
	ambiente_aula.play(_rng.randf() * 7.0)

## La vista de las ventanas se actualiza a ≈8 Hz y solo cuando el jugador mira hacia ellas (pared este).
func _process(delta: float) -> void:
	if hay_clase and _mat_pantalla != null:
		_t_slide += delta
		if _t_slide >= 7.0:
			_t_slide = 0.0
			diapositiva = (diapositiva + 1) % Diapositivas.total()
			_mat_pantalla.albedo_texture = Diapositivas.textura(diapositiva, dia_semana)
	if ventana_vp == null:
		return
	_t_vista -= delta
	if _t_vista > 0.0:
		return
	_t_vista = 0.12
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var adelante := -cam.global_transform.basis.z
		if adelante.dot(global_transform.basis.x) > 0.15:
			ventana_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

## Tres ventanas en la pared este que muestran el exterior real desde la puerta del salón.
func _ventanas(ext_base: Vector3, ext_n: Vector3) -> void:
	ventana_vp = SubViewport.new()
	ventana_vp.size = Vector2i(1024, 256) if Settings.calidad > 0 else Vector2i(512, 128)
	ventana_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	ventana_vp.own_world_3d = false
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.cull_mask = 1                       # no ve el propio salón (capa 2)
	cam.far = 600.0
	ventana_vp.add_child(cam)
	add_child(ventana_vp)
	var pos := ext_base + ext_n * 0.7 + Vector3(0, 1.6, 0)
	cam.look_at_from_position(pos, pos + ext_n * 10.0, Vector3.UP)
	var tex := ventana_vp.get_texture()
	for i in 3:
		var zc: float = [-2.4, 0.0, 2.4][i]
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.9, 1.3)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = tex
		mat.uv1_scale = Vector3(1.0 / 3.0, 1.0, 1.0)
		mat.uv1_offset = Vector3(float(i) / 3.0, 0.0, 0.0)
		mat.albedo_color = Color(0.84, 0.92, 0.97)   # tinte de vidrio
		qm.material = mat
		q.mesh = qm
		q.position = Vector3(ANCHO / 2.0 - 0.01, 1.8, zc)
		q.rotation_degrees.y = -90.0
		q.name = "VentanaVista%d" % i
		add_child(q)
		# vidrio estilizado: capa azulada translúcida y un destello diagonal
		var vidrio := MeshInstance3D.new()
		var vm := QuadMesh.new()
		vm.size = Vector2(1.9, 1.3)
		var vmat := StandardMaterial3D.new()
		vmat.albedo_color = Color(0.55, 0.75, 0.9, 0.14)
		vmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		vmat.roughness = 0.05
		vmat.metallic_specular = 1.0
		vm.material = vmat
		vidrio.mesh = vm
		vidrio.position = Vector3(ANCHO / 2.0 - 0.03, 1.8, zc)
		vidrio.rotation_degrees.y = -90.0
		add_child(vidrio)
		var brillo := MeshInstance3D.new()
		var bm2 := QuadMesh.new()
		bm2.size = Vector2(0.16, 1.5)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(1, 1, 1, 0.1)
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm2.material = bmat
		brillo.mesh = bm2
		brillo.position = Vector3(ANCHO / 2.0 - 0.035, 1.8, zc - 0.25)
		brillo.rotation_degrees = Vector3(0, -90.0, 24.0)
		add_child(brillo)
		# marco y travesaño
		_caja("MarcoV%d" % i, Vector3(ANCHO / 2.0 - 0.02, 1.8, zc - 0.97), Vector3(0.05, 1.4, 0.07), Color(0.3, 0.32, 0.36), false)
		_caja("MarcoV%db" % i, Vector3(ANCHO / 2.0 - 0.02, 1.8, zc + 0.97), Vector3(0.05, 1.4, 0.07), Color(0.3, 0.32, 0.36), false)
		_caja("MarcoH%d" % i, Vector3(ANCHO / 2.0 - 0.02, 2.5, zc), Vector3(0.05, 0.07, 2.0), Color(0.3, 0.32, 0.36), false)
		_caja("MarcoH%db" % i, Vector3(ANCHO / 2.0 - 0.02, 1.1, zc), Vector3(0.05, 0.07, 2.0), Color(0.3, 0.32, 0.36), false)
		_caja("Repisa%d" % i, Vector3(ANCHO / 2.0 - 0.08, 1.08, zc), Vector3(0.18, 0.04, 2.0), Color(0.85, 0.85, 0.82), false)

func _poblar() -> void:
	# profesor al frente, mirando a los alumnos
	var prof := AvatarNPC.new()
	prof.name = "Profesor"
	add_child(prof)
	prof.construir({"piel": _rng.randi_range(0, 3), "pelo_estilo": _rng.randi_range(0, 2), "pelo_color": _rng.randi_range(0, 4), "complexion": 1, "estatura": 2,
		"camisa": 0 if _rng.randf() < 0.5 else 5, "pantalon": 1, "mochila": 0}, false, false)
	prof.position = Vector3(-2.3, 0.0, -3.1)
	prof.rotation.y = PI * 0.85
	prof.colision(true)
	personas.append(prof)
	# alumnos sentados en una parte de las sillas
	var idx: Array = range(asientos.size())
	for i in range(idx.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = idx[i]
		idx[i] = idx[j]
		idx[j] = tmp
	var n := _rng.randi_range(6, 13)
	for k in n:
		_ocupados.append(idx[k])
		var a: Vector3 = asientos[idx[k]]
		var m := AvatarNPC.new()
		m.name = "Alumno"
		add_child(m)
		m.construir(Profile.aleatorio(_rng), _rng.randf() < 0.7, false)
		m.position = Vector3(a.x, a.y - 0.82 * m.escala_y(), a.z)
		m.rotation.y = _rng.randf_range(-0.15, 0.15)
		m.sentar()
		m.colision(true)
		personas.append(m)
