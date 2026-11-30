class_name GuiaCampus
extends CanvasLayer

## Guía del campus (B o Tab): buscador de salones (A-101 … N-3xx) y lugares (CERI, Rectoría, Auditorio, Biblioteca, palapas...).
## Al elegir un destino muestra un indicador discreto (nombre, distancia por la ruta y una flecha hacia el siguiente tramo) y una
## línea de "migas" luminosas en el piso que sigue la ruta real por andadores, arcadas, escaleras, balcones, pasos y galerías hasta
## la puerta exacta. La ruta sale de GrafoCampus (AStar3D) y se recalcula cada ~0.8 s mientras caminas.

const ESPACIO_MIGAS := 1.7
const MAX_MIGAS := 48
const ALCANCE_MIGAS := 75.0

var location: Location
var grafo: GrafoCampus
var placas: PlacasAula
var destinos: Array[Dictionary] = []     # {texto, detalle, pos (pies), clave}
var objetivo: Dictionary = {}
var ruta := PackedVector3Array()
var distancia_ruta := 0.0
var abierto := false

var _raiz: Control
var _panel: PanelContainer
var _campo: LineEdit
var _lista: ItemList
var _hud: PanelContainer
var _hud_titulo: Label
var _hud_dist: Label
var _flecha: Control
var _resultados: Array[Dictionary] = []
var _migas: MultiMeshInstance3D
var _t_ruta := 0.0
var _fase := 0.0
var _rel := 0.0

func _ready() -> void:
	layer = 60
	if not InputMap.has_action("guia_campus"):
		InputMap.add_action("guia_campus")
		for k in [KEY_B, KEY_TAB]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event("guia_campus", ev)
	grafo = GrafoCampus.compartido()
	placas = location.placas_aula
	_construir_destinos()
	_construir_ui()
	_construir_migas()

# ---------------------------------------------------------------- destinos

func _construir_destinos() -> void:
	var lay := CampusReal.layout()
	destinos.clear()
	for i in placas.total():
		var d := placas.dato(i)
		var cod: String = d["texto"]
		var piso := int(cod.substr(2, 1))
		var det := "Aula · Edificio %s · %s" % [cod.substr(0, 1), "Planta baja" if piso == 1 else "Piso %d" % piso]
		var base: Vector3 = d["base"]
		destinos.append({"texto": cod, "detalle": det, "pos": base + (d["n"] as Vector3) * 0.9, "clave": cod.replace("-", ""), "tipo": "salon"})
	var lugares := [["Entrada principal (Periférico)", RegistroCampus.entrada()], ["Edificio L (Administración y Aula Magna)", RegistroCampus.edificio_l_acceso()]]
	for p in lay["puntos"]:
		lugares.append([String(p["nombre"]), Vector3(float(p["x"]), 0.0, float(p["z"]))])
	for pal in lay["palapas"]:
		lugares.append([String(pal["nombre"]) + (" (" + String(pal["id"]) + ")" if pal["nombre"] == "Palapa" else ""), Vector3(float(pal["x"]) + float(pal["r"]) + 2.0, 0.0, float(pal["z"]))])
	for l in lugares:
		destinos.append({"texto": l[0], "detalle": "Lugar del campus", "pos": l[1], "clave": String(l[0]).to_upper().replace(" ", ""), "tipo": "lugar"})

func buscar(consulta: String) -> Array[Dictionary]:
	var q := consulta.strip_edges().to_upper().replace("-", "").replace(" ", "")
	var res: Array[Dictionary] = []
	if q == "":
		for d in destinos:
			if d["tipo"] == "lugar":
				res.append(d)
		return res.slice(0, 12)
	var prefijo: Array[Dictionary] = []
	var contiene: Array[Dictionary] = []
	for d in destinos:
		var c: String = d["clave"]
		var t: String = String(d["texto"]).to_upper()
		if c.begins_with(q) or t.begins_with(consulta.strip_edges().to_upper()):
			prefijo.append(d)
		elif c.contains(q) or t.contains(consulta.strip_edges().to_upper()):
			contiene.append(d)
	prefijo.append_array(contiene)
	return prefijo.slice(0, 12)

func destino_por_texto(texto: String) -> Dictionary:
	for d in destinos:
		if d["texto"] == texto:
			return d
	return {}

# ---------------------------------------------------------------- UI

func _construir_ui() -> void:
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	# panel de búsqueda
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiStyle.panel())
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.visible = false
	_raiz.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)
	vb.add_child(UiStyle.label("Guía del campus", 26, Color(0.55, 0.9, 1.0)))
	_campo = LineEdit.new()
	_campo.placeholder_text = "Salón (H-201) o lugar (CERI, Auditorio, Rectoría…)"
	_campo.custom_minimum_size = Vector2(520, 42)
	_campo.add_theme_font_size_override("font_size", 20)
	_campo.text_changed.connect(func(t): _llenar(t))
	_campo.text_submitted.connect(func(_t): _elegir_indice(0))
	vb.add_child(_campo)
	_lista = ItemList.new()
	_lista.custom_minimum_size = Vector2(520, 330)
	_lista.add_theme_font_size_override("font_size", 18)
	_lista.item_activated.connect(_elegir_indice)
	vb.add_child(_lista)
	vb.add_child(UiStyle.label("Enter: ir al destino · Esc / B: cerrar", 15, Color(1, 1, 1, 0.55)))
	# indicador flotante (arriba al centro): flecha + nombre + distancia
	_hud = PanelContainer.new()
	var sb := UiStyle.panel()
	sb.set_content_margin_all(10)
	sb.bg_color = Color(0.04, 0.07, 0.1, 0.78)
	sb.border_color = Color(0.4, 0.85, 1.0, 0.45)
	_hud.add_theme_stylebox_override("panel", sb)
	_hud.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hud.position = Vector2(0, 14)
	_hud.visible = false
	_raiz.add_child(_hud)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	_hud.add_child(hb)
	_flecha = Control.new()
	_flecha.custom_minimum_size = Vector2(44, 44)
	_flecha.draw.connect(_dibujar_flecha)
	hb.add_child(_flecha)
	var vb2 := VBoxContainer.new()
	hb.add_child(vb2)
	_hud_titulo = UiStyle.label("", 20, Color(0.75, 0.95, 1.0))
	# nombres largos (p. ej. "Centro de Recursos Informativos (CERI) — Biblioteca") se parten en dos líneas en vez de salirse de la pantalla
	_hud_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_dist = UiStyle.label("", 16, Color(1, 1, 1, 0.8))
	vb2.add_child(_hud_titulo)
	vb2.add_child(_hud_dist)

func _dibujar_flecha() -> void:
	var c := Vector2(22, 22)
	var rot := -_rel
	var pts := PackedVector2Array([Vector2(0, -18), Vector2(14, 14), Vector2(0, 7), Vector2(-14, 14)])
	for i in pts.size():
		pts[i] = c + pts[i].rotated(rot)
	_flecha.draw_colored_polygon(pts, Color(0.45, 0.9, 1.0))
	_flecha.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.8), 2.0)

func _llenar(consulta: String) -> void:
	_resultados = buscar(consulta)
	_lista.clear()
	if not objetivo.is_empty():
		_resultados.push_front({"texto": "Cancelar guía", "detalle": "Quitar la ruta actual", "clave": "", "tipo": "cancelar", "pos": Vector3.ZERO})
	for d in _resultados:
		_lista.add_item("%s    ·  %s" % [d["texto"], d["detalle"]])
	if _lista.item_count > 0:
		_lista.select(0)

func abrir() -> void:
	var hor = location.get("horario")
	if hor != null and hor.abierto:
		hor.cerrar()
	if abierto or Clima.interior or GameUI.input_locked:
		return
	abierto = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_panel.visible = true
	_campo.clear()
	_llenar("")
	_campo.grab_focus()

func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	GameUI.guia_open = false
	_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _elegir_indice(i: int) -> void:
	if i < 0 or i >= _resultados.size():
		return
	var d := _resultados[i]
	if d["tipo"] == "cancelar":
		cancelar()
	else:
		ir_a(d)
	cerrar()

func ir_a(dest: Dictionary) -> void:
	objetivo = dest
	_t_ruta = 0.0
	GameUI.toast("Guía hacia %s" % dest["texto"], 2.0)
	_recalcular()

func cancelar() -> void:
	objetivo = {}
	ruta = PackedVector3Array()
	_hud.visible = false
	if _migas:
		_migas.multimesh.visible_instance_count = 0

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("guia_campus"):
		if abierto:
			cerrar()
		else:
			abrir()
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if abierto and event.is_action_pressed("ui_cancel"):
		cerrar()
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- ruta y migas

func _construir_migas() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var disco := CylinderMesh.new()
	disco.top_radius = 0.16
	disco.bottom_radius = 0.16
	disco.height = 0.02
	disco.radial_segments = 14
	disco.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 0.9, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.35, 0.85, 1.0)
	mat.emission_energy_multiplier = 2.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disco.material = mat
	mm.mesh = disco
	mm.instance_count = MAX_MIGAS
	mm.visible_instance_count = 0
	_migas = MultiMeshInstance3D.new()
	_migas.name = "MigasGuia"
	_migas.multimesh = mm
	_migas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	location.add_child(_migas)

func _pies() -> Vector3:
	var p := location.player.global_position
	return Vector3(p.x, p.y - 0.9, p.z)

func _recalcular() -> void:
	if objetivo.is_empty() or location.player == null:
		return
	ruta = grafo.ruta(_pies(), objetivo["pos"])
	distancia_ruta = GrafoCampus.longitud(ruta)

func _process(delta: float) -> void:
	if objetivo.is_empty() or location.player == null or Clima.interior:
		_hud.visible = false
		if _migas:
			_migas.multimesh.visible_instance_count = 0
		return
	_t_ruta -= delta
	if _t_ruta <= 0.0:
		_t_ruta = 0.8
		_recalcular()
	var pies := _pies()
	var dest: Vector3 = objetivo["pos"]
	var plano := Vector2(dest.x - pies.x, dest.z - pies.z).length()
	if plano < 1.8 and absf(dest.y - pies.y) < 1.6:
		GameUI.toast("Llegaste a %s" % objetivo["texto"], 2.5)
		cancelar()
		return
	# siguiente punto de la ruta a más de 3 m (en planta) del jugador: hacia ahí apunta la flecha
	var sig := dest
	for i in range(1, ruta.size()):
		if Vector2(ruta[i].x - pies.x, ruta[i].z - pies.z).length() > 3.0:
			sig = ruta[i]
			break
	var dir := Vector3(sig.x - pies.x, 0, sig.z - pies.z)
	if dir.length() > 0.01:
		_rel = wrapf(atan2(-dir.x, -dir.z) - location.player.rotation.y, -PI, PI)
	_flecha.queue_redraw()
	_hud.visible = not abierto
	var nuevo_titulo := "%s" % objetivo["texto"]
	if _hud_titulo.text != nuevo_titulo:
		_hud_titulo.text = nuevo_titulo
		# ancho = el del texto, con tope para no llegar al reloj (arriba a la derecha)
		var fuente := _hud_titulo.get_theme_font("font")
		var tam := _hud_titulo.get_theme_font_size("font_size")
		var ancho := fuente.get_string_size(nuevo_titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		var tope := maxf(180.0, get_viewport().get_visible_rect().size.x * 0.5 - 266.0)
		_hud_titulo.custom_minimum_size.x = minf(ceilf(ancho) + 4.0, tope)
	var nota := ""
	if sig.y > pies.y + 1.0:
		nota = "  ▲ sube"
	elif sig.y < pies.y - 1.0:
		nota = "  ▼ baja"
	# sin ruta calculada (el grafo no conecta al jugador con el destino) se muestra la distancia en línea recta
	if ruta.size() < 2:
		_hud_dist.text = "%d m en línea recta%s" % [roundi(plano), nota]
	else:
		_hud_dist.text = "%d m%s" % [roundi(distancia_ruta), nota]
	_actualizar_migas(delta, pies)

func _actualizar_migas(delta: float, pies: Vector3) -> void:
	_fase = fmod(_fase + delta * 1.4, ESPACIO_MIGAS)
	var mm := _migas.multimesh
	var n := 0
	if ruta.size() >= 2:
		var recorrido := -_fase
		var objetivo_dist := ESPACIO_MIGAS - _fase
		var acum := 0.0
		for i in range(ruta.size() - 1):
			var a := ruta[i]
			var b := ruta[i + 1]
			var seg := a.distance_to(b)
			if seg < 0.001:
				continue
			while objetivo_dist <= acum + seg and n < MAX_MIGAS:
				var t := (objetivo_dist - acum) / seg
				var p := a.lerp(b, t)
				var pulso := 1.0 + 0.25 * sin((objetivo_dist - _fase) * 1.3 + Time.get_ticks_msec() * 0.004)
				mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(pulso, 1.0, pulso)), p + Vector3(0, 0.075, 0)))
				n += 1
				objetivo_dist += ESPACIO_MIGAS
			acum += seg
			if acum > ALCANCE_MIGAS or n >= MAX_MIGAS:
				break
		recorrido = acum
	mm.visible_instance_count = n
