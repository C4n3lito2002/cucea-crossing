class_name MapaCampus
extends Control

## Vista del campus dibujada por código a partir de los datos (RegistroCampus.mapa(): campus_layout.json + campus_registro.json):
## módulos, edificios, andadores, estacionamientos, canchas, palapas, ciclopuertos, torniquetes y kiosco. Sin texturas fijas: al
## cambiar el layout con las fotos reales, el mapa se actualiza solo. Dos modos:
##  - "mini": minimapa que sigue al jugador (norte arriba) con su cono de visión, la ruta activa (migas luminosas) y la siguiente clase.
##  - "completo": mapa del campus con zoom (rueda) y desplazamiento (arrastrar); un clic en un módulo, edificio, palapa o ciclopuerto
##    traza la ruta con la guía del campus.

signal destino_elegido(dest: Dictionary)

var modo := "mini"
var centro := Vector2.ZERO
var ancho_m := 150.0              # metros visibles a lo ancho (zoom)
var jugador: Node3D
var guia: GuiaCampus
var horario: Horario
var rotar := false                # minimapa: el mapa gira para que "arriba" sea hacia donde mira el jugador
var rotacion := 0.0               # ángulo actual del mapa (rad), suavizado
var etiqueta_hover := ""
var dibujos := 0                  # número de cuadros dibujados (pruebas)
var ultimo_destino: Dictionary = {}

var _datos: Dictionary
var _t := 0.0
var _arrastre := Vector2.ZERO
var _arrastrando := false
var _sigue := true
var _ajuste_auto := true         # mientras no se haga zoom o arrastre, el mapa completo se reajusta al cambiar de tamaño

const COL_FONDO := Color(0.07, 0.11, 0.15)
const COL_CAMPUS := Color(0.13, 0.22, 0.2)
const COL_ESTAC := Color(0.27, 0.3, 0.36)
const COL_ANDADOR := Color(0.62, 0.66, 0.72)
const COL_MODULO := Color(0.86, 0.88, 0.92)
const COL_EDIFICIO := Color(0.95, 0.86, 0.68)
const COL_JARDIN := Color(0.3, 0.62, 0.38)
const COL_PALAPA := Color(0.9, 0.62, 0.32)
const COL_CICLO := Color(0.3, 0.95, 0.95)
const COL_RUTA := Color(0.45, 0.92, 1.0)
const COL_CLASE := Color(1.0, 0.82, 0.3)

func _ready() -> void:
	clip_contents = true
	_datos = RegistroCampus.mapa()
	resized.connect(func():
		if modo == "completo" and _ajuste_auto:
			ver_todo())
	if modo == "completo":
		mouse_filter = Control.MOUSE_FILTER_STOP
		ver_todo()
	else:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

## Ajusta el zoom y el centro para ver todo el campus.
func ver_todo() -> void:
	var l: Rect2 = RegistroCampus.mapa()["limites"]
	centro = l.get_center()
	var por_alto := l.size.y * size.x / maxf(size.y, 1.0)
	ancho_m = maxf(l.size.x, por_alto) * 1.04
	_sigue = false
	_ajuste_auto = true
	queue_redraw()

## Metros → píxeles del control.
func escala() -> float:
	return size.x / ancho_m

func mundo_a_pantalla(p: Vector2) -> Vector2:
	return (p - centro) * escala() + size / 2.0

func pantalla_a_mundo(p: Vector2) -> Vector2:
	return (p - size / 2.0) / escala() + centro

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if modo == "mini":
		if jugador != null and is_instance_valid(jugador):
			centro = Vector2(jugador.global_position.x, jugador.global_position.z)
		var objetivo := angulo_objetivo()
		rotacion = lerp_angle(rotacion, objetivo, clampf(1.0 - exp(-9.0 * delta), 0.0, 1.0))
		_t -= delta
		if _t <= 0.0 or absf(angle_difference(rotacion, objetivo)) > 0.002:   # redibuja mientras gira; quieto, 10 veces por segundo
			_t = 0.0 if absf(angle_difference(rotacion, objetivo)) > 0.002 else 0.1
			queue_redraw()
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	queue_redraw()

## Ángulo del mapa para que "arriba" sea hacia donde mira el jugador (0 = norte fijo arriba).
func angulo_objetivo() -> float:
	if not rotar or jugador == null or not is_instance_valid(jugador):
		return 0.0
	var yaw := jugador.rotation.y
	var f := Vector2(-sin(yaw), -cos(yaw))
	return -PI / 2.0 - atan2(f.y, f.x)

# ---------------------------------------------------------------- dibujo

func _rect_px(r: Rect2) -> Rect2:
	return Rect2(mundo_a_pantalla(r.position), r.size * escala())

var _base := Transform2D()

## Texto que no gira con el mapa: se ubica donde caería en el mapa girado, pero siempre derecho.
func _txt(fuente: Font, pos: Vector2, texto: String, tam: int, color: Color, ancho := -1.0) -> void:
	if rotacion == 0.0 or modo != "mini":
		draw_string(fuente, pos, texto, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam, color)
		return
	draw_set_transform_matrix(Transform2D())
	draw_string(fuente, _base * pos, texto, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam, color)
	draw_set_transform_matrix(_base)

func _draw() -> void:
	dibujos += 1
	var c0 := size / 2.0
	_base = Transform2D(rotacion, c0) * Transform2D(0.0, -c0) if modo == "mini" else Transform2D()
	draw_set_transform_matrix(_base)
	if _datos.is_empty():
		_datos = RegistroCampus.mapa()
	var e := escala()
	draw_rect(Rect2(Vector2.ZERO, size), COL_FONDO)
	draw_rect(_rect_px(_datos["limites"]), COL_CAMPUS)
	for r in _datos["estacionamientos"]:
		draw_rect(_rect_px(r), COL_ESTAC)
	for c in _datos["canchas"]:
		draw_rect(_rect_px(c["rect"]), (c["color"] as Color).darkened(0.45))
	for a in _datos["andadores"]:
		draw_rect(_rect_px(a["rect"]), COL_ANDADOR if not a["techado"] else COL_ANDADOR.lightened(0.12))
	for ed in _datos["edificios"]:
		var col := COL_EDIFICIO
		if ed["tipo"] == "jardin":
			col = COL_JARDIN
		elif ed["tipo"] == "cancha":
			col = COL_JARDIN.darkened(0.25)
		draw_rect(_rect_px(ed["rect"]), col)
	for pl in _datos["palapas"]:
		draw_circle(mundo_a_pantalla(pl["centro"]), float(pl["r"]) * e, COL_PALAPA)
	var fuente := ThemeDB.fallback_font
	for mo in _datos["modulos"]:
		var rp := _rect_px(mo["rect"])
		draw_rect(rp, COL_MODULO)
		draw_rect(rp, COL_MODULO.darkened(0.45), false, 1.0)
		if rp.size.y >= 8.0:
			var tam := clampi(int(rp.size.y * 0.72), 8, 15)
			_txt(fuente, rp.position + Vector2(rp.size.x * 0.5 - tam * 0.3, rp.size.y * 0.5 + tam * 0.36), String(mo["id"]), tam, Color(0.1, 0.14, 0.2))
	# en el minimapa pequeño (escala baja) los nombres se encimaban y se salían del marco: solo se dibujan si hay espacio
	if modo == "completo" or (modo == "mini" and e >= 1.4) or (modo != "mini" and e > 0.9):
		for ed2 in _datos["edificios"]:
			var tam2 := 10 if modo == "completo" else 11
			var nombre := String(ed2["nombre"]).split(" — ")[0].split(" / ")[0]
			var pp := mundo_a_pantalla(ed2["centro"])
			if modo == "completo" and e < 0.9:
				nombre = String(ed2["id"])
			_txt(fuente, pp - Vector2(minf(nombre.length() * tam2 * 0.25, 60.0), -3.0), nombre, tam2, Color(0.12, 0.12, 0.16), 120.0)
	# ciclopuertos, torniquetes y kiosco
	for c2 in _datos["ciclopuertos"]:
		var cp := mundo_a_pantalla(Vector2((c2["centro"] as Vector3).x, (c2["centro"] as Vector3).z))
		draw_circle(cp, maxf(4.0, 3.5 * e), COL_CICLO)
		_txt(fuente, cp + Vector2(-3, 4), "S", 9, Color(0.02, 0.2, 0.22))
	var tq := mundo_a_pantalla(_datos["torniquetes"])
	draw_rect(Rect2(tq - Vector2(4, 2), Vector2(8, 4)), Color(0.35, 0.8, 1.0))
	var tl_p := mundo_a_pantalla(_datos["tienda"])
	draw_rect(Rect2(tl_p - Vector2(4, 4), Vector2(8, 8)), COL_PALAPA)
	draw_rect(Rect2(tl_p - Vector2(4, 4), Vector2(8, 8)), Color(0.3, 0.15, 0.0), false, 1.0)
	if RegistroCampus.activo("autobus"):    # parada de transporte: cuadro azul con «B»
		var pa := mundo_a_pantalla(_datos["parada"])
		draw_rect(Rect2(pa - Vector2(4, 4), Vector2(8, 8)), Color(0.2, 0.45, 0.95))
		_txt(fuente, pa + Vector2(-3, 4), "B", 9, Color.WHITE)
	if RegistroCampus.activo("cancha"):     # cancha de tiro: círculo naranja
		var ct := mundo_a_pantalla(_datos["cancha_tiro"])
		draw_circle(ct, maxf(3.5, 3.0 * e), Color(0.95, 0.5, 0.15))
	var ks := mundo_a_pantalla(_datos["kiosco"])
	draw_circle(ks, 3.5, Color(1.0, 0.6, 0.7))
	# ruta activa: migas luminosas a lo largo de la polilínea
	if guia != null and guia.ruta.size() >= 2:
		var fase := fmod(Time.get_ticks_msec() / 1000.0 * 12.0, 8.0)
		var acum := fase
		for i in range(1, guia.ruta.size()):
			var a := mundo_a_pantalla(Vector2(guia.ruta[i - 1].x, guia.ruta[i - 1].z))
			var b := mundo_a_pantalla(Vector2(guia.ruta[i].x, guia.ruta[i].z))
			draw_line(a, b, Color(COL_RUTA, 0.32), 5.0)
			var largo := a.distance_to(b)
			var t := 0.0
			while acum + t < largo + 8.0 and t < largo:
				var pt := a.lerp(b, t / maxf(largo, 0.001))
				draw_circle(pt, 2.2, COL_RUTA)
				t += 8.0
			acum = fmod(acum + largo, 8.0)
		var fin := guia.objetivo.get("pos", Vector3.ZERO) as Vector3
		var pf := mundo_a_pantalla(Vector2(fin.x, fin.z))
		draw_circle(pf, 6.0, Color(COL_RUTA, 0.35))
		draw_circle(pf, 3.5, COL_RUTA)
	# siguiente clase
	if horario != null:
		var d := horario.destino_siguiente()
		if not d.is_empty():
			var pc := mundo_a_pantalla(Vector2((d["pos"] as Vector3).x, (d["pos"] as Vector3).z))
			var rombo := PackedVector2Array([pc + Vector2(0, -8), pc + Vector2(7, 0), pc + Vector2(0, 8), pc + Vector2(-7, 0)])
			draw_colored_polygon(rombo, COL_CLASE)
			draw_polyline(rombo + PackedVector2Array([rombo[0]]), Color(0.3, 0.2, 0.0), 1.5)
			_txt(fuente, pc + Vector2(9, 4), "Clase", 11, COL_CLASE)
	# a partir de aquí todo se dibuja derecho (sin la rotación del mapa)
	draw_set_transform_matrix(Transform2D())
	# jugador: cono de visión y flecha (con el mapa girado, siempre apuntan hacia arriba)
	if jugador != null and is_instance_valid(jugador):
		var pj := _base * mundo_a_pantalla(Vector2(jugador.global_position.x, jugador.global_position.z))
		var yaw := jugador.rotation.y
		var adelante := _base.basis_xform(Vector2(-sin(yaw), -cos(yaw)))
		var cono := PackedVector2Array([pj])
		for k in 9:
			var ang := lerpf(-0.6, 0.6, float(k) / 8.0)
			cono.append(pj + adelante.rotated(ang) * 26.0)
		draw_colored_polygon(cono, Color(1.0, 0.95, 0.5, 0.28))
		var flecha := PackedVector2Array([pj + adelante * 7.0, pj + adelante.rotated(2.5) * 5.5, pj + adelante.rotated(-2.5) * 5.5])
		draw_colored_polygon(flecha, Color(1.0, 0.95, 0.4))
		draw_polyline(flecha + PackedVector2Array([flecha[0]]), Color(0.1, 0.1, 0.1), 1.2)
	# brújula: anillo exterior con marcas y la "N" que siempre señala el norte real
	if modo == "mini":
		var r_anillo := minf(size.x, size.y) / 2.0 - 11.0
		draw_arc(c0, r_anillo, 0.0, TAU, 56, Color(1, 1, 1, 0.22), 2.0, true)
		var rb := deg_to_rad(RegistroCampus.rumbo_cuadricula())    # el norte real está girado respecto a «arriba» del mapa
		var dirs := {"E": Vector2(cos(rb), -sin(rb)), "S": Vector2(sin(rb), cos(rb)), "O": Vector2(-cos(rb), sin(rb))}
		for k in dirs:
			var dv := _base.basis_xform(dirs[k] as Vector2)
			draw_line(c0 + dv * (r_anillo - 4.0), c0 + dv * (r_anillo + 4.0), Color(1, 1, 1, 0.45), 2.0)
			draw_string(fuente, c0 + dv * (r_anillo - 12.0) - Vector2(3.5, -4.0), String(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.5))
		var nv := _base.basis_xform(Vector2(-sin(rb), -cos(rb)))
		var pn := c0 + nv * r_anillo
		draw_circle(pn, 9.0, Color(0.85, 0.15, 0.15))
		draw_arc(pn, 9.0, 0.0, TAU, 20, Color(1, 1, 1, 0.9), 1.5, true)
		draw_string(fuente, pn - Vector2(4.2, -4.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	# norte y escala
	if modo != "mini":
		var rbf := deg_to_rad(RegistroCampus.rumbo_cuadricula())
		var cn := Vector2(size.x - 24, 28)
		var fn := Vector2(-sin(rbf), -cos(rbf))
		draw_line(cn - fn * 10.0, cn + fn * 12.0, Color(1, 1, 1, 0.85), 2.0)
		draw_colored_polygon(PackedVector2Array([cn + fn * 15.0, cn + fn * 6.0 + fn.orthogonal() * 4.0, cn + fn * 6.0 - fn.orthogonal() * 4.0]), Color(0.9, 0.2, 0.2))
		draw_string(fuente, cn + fn * 24.0 - Vector2(4.0, -4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.9))
	var barra := 50.0 * e
	if barra < 30.0:
		barra = 100.0 * e
	draw_line(Vector2(8, size.y - 8), Vector2(8 + barra, size.y - 8), Color(1, 1, 1, 0.8), 2.0)
	draw_string(fuente, Vector2(10, size.y - 12), "%d m" % roundi(barra / e), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.8))
	if modo == "completo" and etiqueta_hover != "":
		draw_string(fuente, Vector2(10, 16), etiqueta_hover, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.95))

# ---------------------------------------------------------------- interacción (mapa completo)

## Elige el destino bajo un punto del mundo: lo manda a la guía (traza la ruta) y avisa por la señal. Devuelve el destino ({} si no hay nada).
func elegir(p: Vector2) -> Dictionary:
	var d := RegistroCampus.destino_en(p, 2.5 / maxf(escala(), 0.01))
	if d.is_empty():
		return d
	ultimo_destino = d
	if guia != null:
		guia.ir_a(d)
	destino_elegido.emit(d)
	return d

func _gui_input(event: InputEvent) -> void:
	if modo != "completo":
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom(0.85, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom(1.0 / 0.85, mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_arrastrando = true
				_arrastre = Vector2.ZERO
			else:
				_arrastrando = false
				if _arrastre.length() < 6.0:
					elegir(pantalla_a_mundo(mb.position))
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _arrastrando and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_arrastre += mm.relative.abs()
			if _arrastre.length() >= 6.0:
				_ajuste_auto = false
				centro -= mm.relative / escala()
				queue_redraw()
		else:
			var d := RegistroCampus.destino_en(pantalla_a_mundo(mm.position), 2.5 / maxf(escala(), 0.01))
			var t := String(d.get("texto", ""))
			if t != etiqueta_hover:
				etiqueta_hover = t
				queue_redraw()

func _zoom(factor: float, ancla: Vector2) -> void:
	var antes := pantalla_a_mundo(ancla)
	_ajuste_auto = false
	ancho_m = clampf(ancho_m * factor, 60.0, 800.0)
	centro += antes - pantalla_a_mundo(ancla)
	queue_redraw()
