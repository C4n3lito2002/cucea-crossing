class_name InteriorCeri
extends InteriorBase

## Interior accesible del CERI (Centro de Recursos Informativos, la biblioteca de CUCEA): lobby tecnológico con recepción y letrero
## luminoso, sala de cómputo con 20 estaciones (monitores con pantallas encendidas y estudiantes), centro de datos con racks de LEDs
## tras un cristal, señalética limpia, fluorescentes LED fríos y entorno de iluminación propio (ambiente frío y limpio).
## Local: x ∈ [-12, 12], z ∈ [-9, 9] (norte = −z), alto 4.5 m; la puerta está al sur (z = +9).

const ANCHO := 24.0
const FONDO := 18.0
const ALTO := 4.5

func entrada_local() -> Vector3:
	return Vector3(0, 0.95, 7.3)

func construir() -> void:
	name = "InteriorCERI"
	_rng.seed = 4242
	spring_largo = 3.0
	limites = Vector3(11.4, 4.3, 8.4)
	var blanco := Color(0.93, 0.95, 0.97)
	var azul := Color(0.08, 0.16, 0.38)
	# envolvente: piso pulido (reflejante), techo y paredes
	_caja("Piso", Vector3(0, -0.1, 0), Vector3(ANCHO + 0.4, 0.2, FONDO + 0.4), Color(0.5, 0.54, 0.6), true, 0.0, 0.22)
	_caja("Techo", Vector3(0, ALTO + 0.1, 0), Vector3(ANCHO + 0.4, 0.2, FONDO + 0.4), Color(0.9, 0.92, 0.94))
	_caja("ParedNorte", Vector3(0, ALTO / 2.0, -FONDO / 2.0 - 0.1), Vector3(ANCHO + 0.4, ALTO, 0.2), blanco)
	_caja("ParedSur", Vector3(0, ALTO / 2.0, FONDO / 2.0 + 0.1), Vector3(ANCHO + 0.4, ALTO, 0.2), blanco)
	_caja("ParedOeste", Vector3(-ANCHO / 2.0 - 0.1, ALTO / 2.0, 0), Vector3(0.2, ALTO, FONDO), blanco)
	_caja("ParedEste", Vector3(ANCHO / 2.0 + 0.1, ALTO / 2.0, 0), Vector3(0.2, ALTO, FONDO), blanco)
	_caja("ZocaloAzul", Vector3(0, 0.12, -FONDO / 2.0 + 0.03), Vector3(ANCHO, 0.24, 0.05), azul, false)
	# pared norte: panel azul con el logotipo luminoso
	_caja("PanelNorte", Vector3(0, 2.4, -FONDO / 2.0 + 0.04), Vector3(10.0, 2.6, 0.06), azul, false)
	_caja("LetreroLuz", Vector3(0, 3.35, -FONDO / 2.0 + 0.09), Vector3(9.0, 0.5, 0.04), Color(0.3, 0.8, 1.0), false, 1.6)
	_texto("CERI", Vector3(0, 2.55, -FONDO / 2.0 + 0.12), 220, 0.0, Color.WHITE, 0.01)
	_texto("Centro de Recursos Informativos", Vector3(0, 1.75, -FONDO / 2.0 + 0.12), 72, 0.0, Color(0.7, 0.9, 1.0), 0.008)
	# recepción (lobby tecnológico) con franja LED
	_caja("Recepcion", Vector3(0, 0.55, 3.2), Vector3(5.0, 1.1, 1.0), blanco)
	_caja("RecepcionTapa", Vector3(0, 1.12, 3.2), Vector3(5.2, 0.05, 1.2), Color(0.15, 0.17, 0.22), false, 0.0, 0.2)
	_caja("RecepcionLED", Vector3(0, 0.12, 3.72), Vector3(4.8, 0.06, 0.03), Color(0.3, 0.85, 1.0), false, 3.0)
	_caja("RecepcionMonitor", Vector3(-1.0, 1.4, 3.1), Vector3(0.6, 0.36, 0.03), Color(0.1, 0.12, 0.16), false)
	_caja("RecepcionPantalla", Vector3(-1.0, 1.4, 3.08), Vector3(0.54, 0.3, 0.01), Color(0.3, 0.7, 1.0), false, 1.4)
	_persona(Vector3(0.6, 0.0, 2.2), PI, false, {"piel": 2, "pelo_estilo": 1, "pelo_color": 1, "complexion": 1, "estatura": 1, "camisa": 1, "pantalon": 1, "mochila": 0})
	_texto("Información · Préstamo", Vector3(0.0, 0.62, 3.73), 56, 0.0, Color(0.2, 0.45, 0.7), 0.006)
	# terminal de tareas del CERI ("[E] Terminal del CERI": una tarea breve que cuenta para el Kardex)
	_caja("TerminalMesa", Vector3(-6.0, 0.55, 5.6), Vector3(1.4, 1.1, 0.7), blanco)
	_caja("TerminalMonitor", Vector3(-6.0, 1.45, 5.45), Vector3(0.7, 0.45, 0.04), Color(0.08, 0.09, 0.11), false)
	_caja("TerminalPantalla", Vector3(-6.0, 1.45, 5.42), Vector3(0.64, 0.39, 0.01), Color(0.3, 0.95, 0.6), false, 1.8)
	_texto("Terminal de tareas", Vector3(-6.0, 2.1, 5.7), 48, 180.0, Color(0.6, 1.0, 0.8), 0.005)
	var zt := InteractionZone.new()
	zt.name = "ZonaTerminal"
	zt.prompt_text = "Terminal del CERI: entregar tarea"
	zt.zone_size = Vector3(2.0, 2.2, 1.6)
	zt.position = Vector3(-6.0, 1.0, 4.6)
	add_child(zt)
	zt.interacted.connect(func(_p):
		var loc := get_parent()
		if loc != null and loc.get("horario") != null:
			(loc.get("horario") as Horario).abrir_reto("tarea", "Redes"))
	# señalética colgante
	_senal("Cómputo", Vector3(-6.5, 3.4, 1.4), 0.0)
	_senal("Centro de datos", Vector3(7.2, 3.4, 1.4), 0.0)
	_senal("Salida", Vector3(0, 3.6, FONDO / 2.0 - 0.3), 180.0, Color(0.2, 0.85, 0.4))
	# sala de cómputo: 4 filas x 5 estaciones, monitores encendidos
	var colores := [Color(0.25, 0.65, 1.0), Color(0.3, 0.9, 0.85), Color(0.6, 0.45, 1.0), Color(0.35, 0.8, 0.5), Color(0.9, 0.85, 0.5)]
	var sentados := 0
	for fila_i in 4:
		for col_i in 5:
			var x: float = -9.5 + col_i * 2.1
			var z: float = -0.4 - fila_i * 2.2
			_caja("Escritorio", Vector3(x, 0.74, z), Vector3(1.4, 0.04, 0.7), blanco)
			_caja("PataEscritorio", Vector3(x, 0.37, z - 0.02), Vector3(1.3, 0.72, 0.06), Color(0.7, 0.72, 0.76), false)
			_caja("Monitor", Vector3(x, 1.08, z - 0.2), Vector3(0.6, 0.36, 0.03), Color(0.08, 0.09, 0.11), false)
			_caja("Pantalla%d" % (fila_i * 5 + col_i), Vector3(x, 1.08, z - 0.18), Vector3(0.55, 0.31, 0.01), colores[(fila_i * 5 + col_i) % colores.size()], false, 1.5)
			_caja("Teclado", Vector3(x, 0.77, z + 0.12), Vector3(0.42, 0.015, 0.14), Color(0.15, 0.15, 0.18), false)
			_caja("Silla", Vector3(x, 0.45, z + 0.65), Vector3(0.45, 0.06, 0.45), Color(0.12, 0.13, 0.16), false)
			_caja("RespaldoSilla", Vector3(x, 0.75, z + 0.86), Vector3(0.45, 0.5, 0.05), Color(0.12, 0.13, 0.16), false)
			if _rng.randf() < 0.55:
				_persona(Vector3(x, 0.47, z + 0.6), 0.0, true)
				sentados += 1
			else:
				registrar_asiento(Vector3(x, 0.47, z + 0.62), 0.0, "CERI")
	# centro de datos tras un cristal (lado este): racks con LEDs
	_caja("PisoDatos", Vector3(7.5, 0.02, -4.8), Vector3(9.0, 0.04, 7.6), Color(0.25, 0.3, 0.36), false, 0.0, 0.3)
	for gz in [-8.5, -1.0]:
		_vidrio("CristalDatos", Vector3(7.5, 2.25, gz), Vector3(9.0, 4.4, 0.05))
	_vidrio("CristalDatosOeste", Vector3(3.0, 2.25, -4.75), Vector3(0.05, 4.4, 7.5))
	_texto("CENTRO DE DATOS · acceso restringido", Vector3(2.9, 3.4, -4.75), 56, 90.0, Color(1.0, 0.8, 0.4), 0.006)
	for rack_i in 5:
		for lado in [-1.0, 1.0]:
			var rx := 4.4 + rack_i * 1.6
			var rz: float = -4.75 + lado * 1.8
			_caja("Rack", Vector3(rx, 1.05, rz), Vector3(0.9, 2.1, 1.0), Color(0.06, 0.07, 0.09))
			for led_i in 8:
				var col2 := Color(0.2, 1.0, 0.4) if (led_i + rack_i) % 3 != 0 else Color(0.3, 0.6, 1.0)
				_caja("LED", Vector3(rx - lado * 0.0, 0.3 + led_i * 0.22, rz - lado * 0.51), Vector3(0.7, 0.025, 0.01), col2, false, 3.0)
	_luz(Vector3(7.5, 3.4, -4.8), Color(0.45, 0.65, 1.0), 1.3, 9.0)
	# techo: paneles LED fríos y luces
	for px in [-8.0, -2.6, 2.6, 8.0]:
		for pz in [-6.5, -1.0, 4.5]:
			_caja("PanelLED", Vector3(px, ALTO - 0.04, pz), Vector3(1.6, 0.05, 0.5), Color(0.92, 0.96, 1.0), false, 2.2)
	for lz in [-6.0, -1.0, 4.0]:
		for lx in [-7.0, 1.0, 8.0]:
			_luz(Vector3(lx, ALTO - 0.5, lz), Color(0.9, 0.95, 1.0), 1.1, 9.5)
	# salida
	_caja("PuertaSalida", Vector3(0, 1.1, FONDO / 2.0 - 0.04), Vector3(1.8, 2.2, 0.06), Color(0.55, 0.62, 0.7), false, 0.0, 0.3)
	salida = InteractionZone.new()
	salida.prompt_text = "Salir del CERI"
	salida.zone_size = Vector3(2.4, 2.4, 1.8)
	salida.position = Vector3(0, 1.2, FONDO / 2.0 - 0.9)
	add_child(salida)
	_zona_lectura()
	crear_entorno(Color(0.82, 0.9, 1.0), 0.42)
	_capa_recursiva(self)

## Zona de lectura / Zona de Silencio (lado este, al sur del centro de datos): libreros con libros de colores, cubículos individuales
## con lámpara y un letrero "Zona de Silencio". Dentro de ella `Settings.silencio` apaga el murmullo exterior y la música.
const ZONA_SILENCIO := Rect2(Vector2(3.0, 0.2), Vector2(8.9, 8.6))   # x, z locales
var en_silencio := false
var libros_total := 0
var cubiculos: Array[Vector3] = []
var libreros: Array[Node3D] = []
const PALETA_LIBROS := [Color(0.75, 0.2, 0.2), Color(0.2, 0.4, 0.75), Color(0.9, 0.75, 0.2), Color(0.25, 0.6, 0.35), Color(0.55, 0.3, 0.65), Color(0.9, 0.5, 0.2), Color(0.85, 0.85, 0.8), Color(0.15, 0.5, 0.55), Color(0.4, 0.25, 0.15)]

func _zona_lectura() -> void:
	var n0 := get_child_count()
	# alfombra que delimita la zona
	_caja("AlfombraLectura", Vector3(7.4, 0.012, 4.5), Vector3(8.6, 0.02, 8.4), Color(0.12, 0.26, 0.36), false, 0.0, 1.0)
	var transformaciones: Array[Transform3D] = []
	var colores: Array[Color] = []
	for z in [2.3, 4.6, 6.9]:
		libreros.append(_librero(Vector3(11.5, 0.0, z), 2.2, -90.0, false, transformaciones, colores))
	libreros.append(_librero(Vector3(7.8, 0.0, 2.2), 2.4, 0.0, true, transformaciones, colores))
	libreros.append(_librero(Vector3(7.8, 0.0, 4.6), 2.4, 0.0, true, transformaciones, colores))
	# todos los libros en un solo MultiMesh (una llamada de dibujo)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	var matl := StandardMaterial3D.new()
	matl.vertex_color_use_as_albedo = true
	matl.roughness = 0.85
	bm.material = matl
	mm.mesh = bm
	mm.instance_count = transformaciones.size()
	for i in transformaciones.size():
		mm.set_instance_transform(i, transformaciones[i])
		mm.set_instance_color(i, colores[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Libros"
	mmi.multimesh = mm
	add_child(mmi)
	DistanciaLOD.detalle(mmi, DistanciaLOD.MOBILIARIO)
	libros_total = transformaciones.size()
	# cubículos individuales junto a la pared sur: paneles, escritorio, lámpara y silla (asiento para estudiar)
	for k in 4:
		var cx := 4.2 + k * 1.7
		cubiculos.append(Vector3(cx, 0.0, 7.9))
		_caja("CubiculoPanelA", Vector3(cx - 0.75, 0.7, 7.9), Vector3(0.05, 1.4, 1.5), Color(0.35, 0.5, 0.62))
		_caja("CubiculoPanelB", Vector3(cx + 0.75, 0.7, 7.9), Vector3(0.05, 1.4, 1.5), Color(0.35, 0.5, 0.62))
		_caja("CubiculoFondo", Vector3(cx, 0.7, 8.62), Vector3(1.5, 1.4, 0.05), Color(0.3, 0.44, 0.56))
		_caja("CubiculoEscritorio", Vector3(cx, 0.74, 8.25), Vector3(1.4, 0.05, 0.6), Color(0.85, 0.78, 0.65))
		_caja("CubiculoLampara", Vector3(cx + 0.45, 1.0, 8.35), Vector3(0.1, 0.5, 0.1), Color(0.2, 0.2, 0.22), false)
		_caja("CubiculoLuz", Vector3(cx + 0.45, 1.27, 8.3), Vector3(0.25, 0.05, 0.14), Color(1.0, 0.9, 0.65), false, 2.0)
		_caja("CubiculoSilla", Vector3(cx, 0.45, 7.55), Vector3(0.45, 0.06, 0.45), Color(0.12, 0.13, 0.16), false)
		_caja("CubiculoRespaldo", Vector3(cx, 0.75, 7.33), Vector3(0.45, 0.5, 0.05), Color(0.12, 0.13, 0.16), false)
		if k == 1 or k == 3:
			_persona(Vector3(cx, 0.47, 7.6), PI, true)
		else:
			registrar_asiento(Vector3(cx, 0.47, 7.62), PI, "CERI_SILENCIO")   # estudiar aquí da el bono de concentración (×1.5)
	# letrero colgante de la zona (dos caras) y cartel en el librero de la pared
	for yaw in [0.0, 180.0]:
		var zc := 1.55 if yaw == 0.0 else 1.45
		_caja("ZonaSilencioLetrero", Vector3(7.4, 3.25, 1.5), Vector3(3.6, 0.8, 0.06), Color(0.07, 0.12, 0.2), false, 0.0, 0.4)
		_texto("🤫 Zona de Silencio", Vector3(7.4, 3.3, zc), 80, yaw, Color(1.0, 0.95, 0.7), 0.0065)
		_texto("Habla en voz baja · sin celular", Vector3(7.4, 3.08, zc), 40, yaw, Color(0.7, 0.85, 1.0), 0.005)
	_caja("ZonaSilencioVarilla", Vector3(6.2, 3.8, 1.5), Vector3(0.04, 1.0, 0.04), Color(0.6, 0.6, 0.65), false)
	_caja("ZonaSilencioVarillaB", Vector3(8.6, 3.8, 1.5), Vector3(0.04, 1.0, 0.04), Color(0.6, 0.6, 0.65), false)
	_luz(Vector3(7.4, 3.6, 4.6), Color(1.0, 0.92, 0.78), 1.0, 8.0)
	for i_c in range(n0, get_child_count()):   # libreros, cubículos, lámparas y letreros de la zona: se apagan si no estás cerca
		DistanciaLOD.detalle(get_child(i_c), DistanciaLOD.MOBILIARIO)

## Librero abierto: espalda, costados, tapa, repisas y libros de colores visibles; la colisión es un bloque invisible. Eje largo = x local
## girado `yaw_deg`; el frente mira a +z local (con yaw −90° mira a −x). `doble` = libros por ambas caras (librero isla).
func _librero(centro: Vector3, largo: float, yaw_deg: float, doble: bool, trans: Array[Transform3D], cols: Array[Color]) -> Node3D:
	var prof := 0.7 if doble else 0.45
	var rot := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var yaw := deg_to_rad(yaw_deg)
	var vertical := absf(yaw_deg) > 45.0
	var madera := Color(0.5, 0.36, 0.24)
	var cuerpo := _caja("LibreroCuerpo", centro + Vector3(0, 1.15, 0), Vector3(prof, 2.3, largo) if vertical else Vector3(largo, 2.3, prof), madera)
	(cuerpo.get_child(0) as MeshInstance3D).visible = false   # solo colisión; lo visible son los paneles de abajo
	_caja("LibreroEspalda", centro + rot * Vector3(0, 1.15, 0.0 if doble else -prof / 2.0 + 0.015), Vector3(largo, 2.3, 0.03), madera.darkened(0.1), false, 0.0, 0.9, yaw)
	for lado in [-1.0, 1.0]:
		_caja("LibreroCostado", centro + rot * Vector3(lado * (largo / 2.0 - 0.015), 1.15, 0), Vector3(0.03, 2.3, prof), madera, false, 0.0, 0.9, yaw)
	_caja("LibreroTapa", centro + Vector3(0, 2.3, 0), Vector3(largo, 0.04, prof), madera.lightened(0.05), false, 0.0, 0.9, yaw)
	for fila in 5:
		var y := 0.3 + fila * 0.42
		_caja("Repisa", centro + Vector3(0, y - 0.015, 0), Vector3(largo, 0.03, prof), Color(0.58, 0.43, 0.29), false, 0.0, 0.9, yaw)
		for cara in (2 if doble else 1):
			var signo := 1.0 if cara == 0 else -1.0
			var u := -largo / 2.0 + 0.05
			while u < largo / 2.0 - 0.1:
				var ancho := _rng.randf_range(0.03, 0.075)
				var alto := _rng.randf_range(0.19, 0.31)
				var fondo := _rng.randf_range(0.18, 0.26)
				if _rng.randf() < 0.07:   # hueco entre libros
					u += 0.12
					continue
				var zc := signo * (0.03 + fondo / 2.0) if doble else (-prof / 2.0 + 0.03 + fondo / 2.0)
				var local := Vector3(u + ancho / 2.0, y + alto / 2.0, zc)
				trans.append(Transform3D(rot * Basis.from_scale(Vector3(ancho, alto, fondo)), centro + rot * local))
				cols.append(PALETA_LIBROS[_rng.randi() % PALETA_LIBROS.size()])
				u += ancho + 0.004
	return cuerpo

func _process(_delta: float) -> void:
	var loc := get_parent() as Location
	if loc == null or loc.player == null:
		return
	var l := to_local(loc.player.global_position)
	var dentro := ZONA_SILENCIO.has_point(Vector2(l.x, l.z)) and l.y < 3.0
	if dentro != en_silencio:
		en_silencio = dentro
		Settings.set_silencio(dentro)
		if dentro:
			GameUI.toast("🤫 Zona de Silencio", 1.8)

func _exit_tree() -> void:
	if en_silencio:
		Settings.set_silencio(false)

func _senal(texto: String, pos: Vector3, yaw: float, color := Color(0.3, 0.8, 1.0)) -> void:
	_caja("Senal", pos, Vector3(2.4, 0.5, 0.05), Color(0.07, 0.1, 0.16), false, 0.0, 0.4, deg_to_rad(yaw))
	_caja("SenalVarilla", pos + Vector3(0, 0.55, 0), Vector3(0.04, 0.6, 0.04), Color(0.6, 0.6, 0.65), false)
	var l := _texto(texto, pos + Vector3(0, 0, 0.04 if yaw == 0.0 else -0.04), 60, yaw, color, 0.006)
	l.outline_size = 2

func _vidrio(nombre: String, pos: Vector3, size: Vector3) -> void:
	var cuerpo := _caja(nombre, pos, size, Color(0.5, 0.75, 0.95, 0.16), true, 0.0, 0.05)
	for h in cuerpo.get_children():
		if h is MeshInstance3D:
			var mat := (h as MeshInstance3D).material_override as StandardMaterial3D
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.metallic_specular = 1.0
