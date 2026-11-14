extends Control

## Creador de personaje por pasos (nombre y carrera -> look -> ropa) con vista previa 3D giratoria.
## Al terminar guarda todo en Profile y empieza la partida en la ranura elegida (SaveGame.slot_pendiente).

const PASOS := ["Paso 1 de 3 · Tu nombre y carrera", "Paso 2 de 3 · Tu look", "Paso 3 de 3 · Tu ropa"]

var _paso := 0
var _app: Dictionary = {}
var _carreras: Array = []
var _avatar: Avatar
var _pivot: Node3D
var _arrastrando := false
var _caminar := false
var _giro_tween: Tween
var _titulo: Label
var _aviso: Label
var _nombre: LineEdit
var _carrera: OptionButton
var _paneles: Array = []
var _atras: Button
var _siguiente: Button
var _selecciones := {}   # clave -> Array de botones (paleta) para marcar el elegido

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameUI.reset_state()
	Settings.apply_graphics()
	_app = Profile.APARIENCIA_BASE.duplicate()
	_cargar_carreras()
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.06, 0.1, 0.2), Color(0.12, 0.3, 0.35)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	var fondo := TextureRect.new()
	fondo.texture = tex
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(fondo)

	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 40)
	add_child(margen)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 30)
	margen.add_child(fila)

	_vista_previa(fila)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel())
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.custom_minimum_size = Vector2(560, 0)
	panel.add_child(vb)
	vb.add_child(UiStyle.label("Crea a tu estudiante", 34, Color(1.0, 0.85, 0.4)))
	_titulo = UiStyle.label("", 20, Color(1, 1, 1, 0.8))
	vb.add_child(_titulo)
	_paneles = [_panel_nombre(), _panel_look(), _panel_ropa()]
	for p in _paneles:
		vb.add_child(p)
	_aviso = UiStyle.label("", 16, Color(1.0, 0.5, 0.5))
	vb.add_child(_aviso)
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 12)
	_atras = UiStyle.button("Cancelar", 150)
	_atras.name = "Atras"
	_atras.pressed.connect(_on_atras)
	botones.add_child(_atras)
	var azar := UiStyle.button("Aleatorio", 150)
	azar.name = "Aleatorio"
	azar.pressed.connect(_on_aleatorio)
	botones.add_child(azar)
	_siguiente = UiStyle.button("Siguiente", 170)
	_siguiente.name = "Siguiente"
	_siguiente.pressed.connect(_on_siguiente)
	botones.add_child(_siguiente)
	vb.add_child(botones)
	_mostrar_paso()
	_refrescar_avatar()

func _process(delta: float) -> void:
	# La vista previa se queda QUIETA: solo gira cuando la arrastras o usas los botones de giro.
	if _avatar:
		_avatar.animar(delta, 4.0 if _caminar else 0.0, true, false)

func _input(ev: InputEvent) -> void:
	# soltar el clic en cualquier lugar termina el arrastre (si no, seguía girando al pasar el mouse por encima)
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		_arrastrando = false

func _cargar_carreras() -> void:
	var f := FileAccess.open("res://data/carreras.json", FileAccess.READ)
	if f:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			_carreras = d["carreras"]

# ---------------------------------------------------------------- vista previa 3D

func _vista_previa(padre: Control) -> void:
	var contenedor := SubViewportContainer.new()
	contenedor.stretch = true
	contenedor.custom_minimum_size = Vector2(460, 600)
	contenedor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenedor.gui_input.connect(_on_preview_input)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 10)
	padre.add_child(columna)
	columna.add_child(contenedor)
	var controles := HBoxContainer.new()
	controles.alignment = BoxContainer.ALIGNMENT_CENTER
	controles.add_theme_constant_override("separation", 10)
	var izq := UiStyle.button("◀ Girar", 130)
	izq.name = "GirarIzq"
	izq.pressed.connect(_girar.bind(-PI / 4.0))
	controles.add_child(izq)
	var der := UiStyle.button("Girar ▶", 130)
	der.name = "GirarDer"
	der.pressed.connect(_girar.bind(PI / 4.0))
	controles.add_child(der)
	var cam := CheckButton.new()
	cam.name = "Caminar"
	cam.text = "Probar caminata"
	cam.add_theme_font_size_override("font_size", 18)
	cam.toggled.connect(func(v): _caminar = v)
	controles.add_child(cam)
	columna.add_child(controles)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	contenedor.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.17, 0.24)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.88, 0.95)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-35, -30, 0)
	luz.light_energy = 1.1
	vp.add_child(luz)
	var camara := Camera3D.new()
	camara.position = Vector3(0, 1.1, 2.75)
	vp.add_child(camara)
	camara.look_at(Vector3(0, 0.95, 0))
	var suelo := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 0.9
	cm.height = 0.06
	suelo.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.32, 0.36)
	suelo.material_override = mat
	suelo.position.y = -0.03
	vp.add_child(suelo)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	_avatar = Avatar.new()
	_pivot.add_child(_avatar)

func _on_preview_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_arrastrando = ev.pressed
	elif ev is InputEventMouseMotion and _arrastrando and _pivot:
		_pivot.rotate_y(ev.relative.x * 0.01)

func _girar(angulo: float) -> void:
	if _giro_tween:
		_giro_tween.kill()
	_giro_tween = create_tween()
	_giro_tween.tween_property(_pivot, "rotation:y", _pivot.rotation.y + angulo, 0.25)

func _refrescar_avatar() -> void:
	_avatar.build(_app)

# ---------------------------------------------------------------- paneles

func _panel_nombre() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.add_child(UiStyle.label("Nombre de usuario", 20))
	_nombre = LineEdit.new()
	_nombre.name = "Nombre"
	_nombre.placeholder_text = "Escribe tu nombre (2-16 letras)"
	_nombre.max_length = 16
	_nombre.custom_minimum_size = Vector2(0, 44)
	_nombre.add_theme_font_size_override("font_size", 22)
	vb.add_child(_nombre)
	vb.add_child(UiStyle.label("Carrera", 20))
	_carrera = OptionButton.new()
	_carrera.name = "Carrera"
	_carrera.custom_minimum_size = Vector2(0, 40)
	for i in _carreras.size():
		_carrera.add_item(_carreras[i]["nombre"] + ("" if _carreras[i]["disponible"] else "  (próximamente)"), i)
		_carrera.set_item_disabled(i, not _carreras[i]["disponible"])
	_carrera.selected = 0
	vb.add_child(_carrera)
	vb.add_child(UiStyle.label("Tu personaje es mudo: tu nombre de usuario es cómo te conocerán en el campus.", 16, Color(1, 1, 1, 0.65)))
	return vb

func _panel_look() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_paleta(vb, "Tono de piel", "piel", Avatar.PIEL)
	_opcion(vb, "Estilo de pelo", "pelo_estilo", Avatar.ESTILOS_PELO)
	_paleta(vb, "Color de pelo", "pelo_color", Avatar.PELO)
	_opcion(vb, "Complexión", "complexion", Avatar.COMPLEXIONES)
	_opcion(vb, "Estatura", "estatura", Avatar.ESTATURAS)
	_opcion(vb, "Lentes", "lentes", Avatar.LENTES)
	return vb

func _panel_ropa() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_paleta(vb, "Camisa", "camisa", Avatar.CAMISA)
	_paleta(vb, "Pantalón", "pantalon", Avatar.PANTALON)
	_paleta(vb, "Mochila", "mochila", Avatar.MOCHILA)
	return vb

func _paleta(vb: VBoxContainer, titulo: String, clave: String, colores: Array) -> void:
	vb.add_child(UiStyle.label(titulo, 20))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var botones: Array = []
	for i in colores.size():
		var b := Button.new()
		b.name = "%s_%d" % [clave, i]
		b.custom_minimum_size = Vector2(44, 44)
		b.pressed.connect(_elegir.bind(clave, i))
		fila.add_child(b)
		botones.append(b)
	_selecciones[clave] = botones
	vb.add_child(fila)
	_marcar(clave, colores)

func _marcar(clave: String, colores: Array) -> void:
	var botones: Array = _selecciones[clave]
	for i in botones.size():
		var sb := StyleBoxFlat.new()
		sb.bg_color = colores[i]
		sb.set_corner_radius_all(6)
		var elegido: bool = int(_app[clave]) == i
		sb.set_border_width_all(4 if elegido else 1)
		sb.border_color = Color.WHITE if elegido else Color(0, 0, 0, 0.5)
		for estado in ["normal", "hover", "pressed", "focus"]:
			botones[i].add_theme_stylebox_override(estado, sb)

func _paleta_de(clave: String) -> Array:
	match clave:
		"piel": return Avatar.PIEL
		"pelo_color": return Avatar.PELO
		"camisa": return Avatar.CAMISA
		"pantalon": return Avatar.PANTALON
		_: return Avatar.MOCHILA

func _elegir(clave: String, i: int) -> void:
	_app[clave] = i
	_marcar(clave, _paleta_de(clave))
	_refrescar_avatar()

func _opcion(vb: VBoxContainer, titulo: String, clave: String, items: Array) -> void:
	var fila := HBoxContainer.new()
	var l := UiStyle.label(titulo, 20)
	l.custom_minimum_size = Vector2(200, 0)
	fila.add_child(l)
	var ob := OptionButton.new()
	ob.name = "Op_" + clave
	ob.custom_minimum_size = Vector2(200, 38)
	for i in items.size():
		ob.add_item(items[i], i)
	ob.selected = int(_app[clave])
	ob.item_selected.connect(func(i):
		_app[clave] = i
		_refrescar_avatar())
	fila.add_child(ob)
	vb.add_child(fila)

# ---------------------------------------------------------------- navegación

func _mostrar_paso() -> void:
	for i in _paneles.size():
		_paneles[i].visible = i == _paso
	_titulo.text = PASOS[_paso]
	_atras.text = "Cancelar" if _paso == 0 else "Atrás"
	_siguiente.text = "Siguiente" if _paso < PASOS.size() - 1 else "Empezar"
	_aviso.text = ""

func _on_atras() -> void:
	if _paso == 0:
		Mission.travel(Mission.SCENE_MENU)
	else:
		_paso -= 1
		_mostrar_paso()

func _on_siguiente() -> void:
	if _paso == 0:
		var n := _nombre.text.strip_edges()
		if n.length() < 2:
			_aviso.text = "Escribe un nombre de al menos 2 letras."
			return
	if _paso < PASOS.size() - 1:
		_paso += 1
		_mostrar_paso()
		return
	_terminar()

func _on_aleatorio() -> void:
	_app = Profile.aleatorio()
	for clave in _selecciones:
		_marcar(clave, _paleta_de(clave))
	for clave in ["pelo_estilo", "complexion", "estatura", "lentes"]:
		(find_child("Op_" + clave, true, false) as OptionButton).selected = int(_app[clave])
	_refrescar_avatar()

func _terminar() -> void:
	Profile.nombre = _nombre.text.strip_edges()
	Profile.carrera = String(_carreras[_carrera.selected]["id"]) if _carrera.selected >= 0 and _carrera.selected < _carreras.size() else "ti"
	Profile.apariencia = _app.duplicate()
	SaveGame.start_new(SaveGame.slot_pendiente)
