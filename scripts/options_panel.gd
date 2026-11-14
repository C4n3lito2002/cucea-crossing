class_name OptionsPanel
extends PanelContainer

## Panel de opciones (calidad gráfica, volumen, pantalla completa, sensibilidad). Lo usan el menú principal y la pausa.

signal cerrar

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", UiStyle.panel())
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(520, 0)
	add_child(vb)
	vb.add_child(UiStyle.label("Opciones", 34, Color(1.0, 0.85, 0.4)))

	# Calidad gráfica
	var fila := HBoxContainer.new()
	fila.add_child(UiStyle.label("Calidad gráfica", 20))
	var esp := Control.new()
	esp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(esp)
	var ob := OptionButton.new()
	ob.name = "Calidad"
	ob.custom_minimum_size = Vector2(160, 40)
	for i in Settings.CALIDADES.size():
		ob.add_item(Settings.CALIDADES[i], i)
	ob.selected = Settings.calidad
	ob.item_selected.connect(func(i): Settings.set_value("calidad", i))
	fila.add_child(ob)
	vb.add_child(fila)

	# Cámara por defecto
	var fila_cam := HBoxContainer.new()
	fila_cam.add_child(UiStyle.label("Cámara", 20))
	var esp_cam := Control.new()
	esp_cam.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_cam.add_child(esp_cam)
	var ob_cam := OptionButton.new()
	ob_cam.name = "Camara"
	ob_cam.custom_minimum_size = Vector2(200, 40)
	ob_cam.add_item("Tercera persona", 0)
	ob_cam.add_item("Primera persona", 1)
	ob_cam.selected = 1 if Settings.camara_primera else 0
	ob_cam.item_selected.connect(func(i): Settings.set_value("camara_primera", i == 1))
	fila_cam.add_child(ob_cam)
	vb.add_child(fila_cam)

	# Escalado 3D: FSR 2.2 automático (por encima de 1080p), siempre o nunca
	var fila_fsr := HBoxContainer.new()
	fila_fsr.add_child(UiStyle.label("Escalado FSR 2.2", 20))
	var esp_fsr := Control.new()
	esp_fsr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_fsr.add_child(esp_fsr)
	var ob_fsr := OptionButton.new()
	ob_fsr.name = "FSR"
	ob_fsr.custom_minimum_size = Vector2(230, 40)
	ob_fsr.add_item("Automático (>1080p)", 0)
	ob_fsr.add_item("Siempre", 1)
	ob_fsr.add_item("Nunca", 2)
	ob_fsr.selected = maxi(Settings.FSR_OPCIONES.find(Settings.fsr), 0)
	ob_fsr.item_selected.connect(func(i): Settings.set_value("fsr", Settings.FSR_OPCIONES[i]))
	fila_fsr.add_child(ob_fsr)
	vb.add_child(fila_fsr)

	# Minimapa: rotar con el jugador o norte fijo
	var mr := CheckButton.new()
	mr.name = "MinimapaRotar"
	mr.text = "Minimapa: rotar con el jugador"
	mr.add_theme_font_size_override("font_size", 20)
	mr.button_pressed = Settings.minimapa_rotar
	mr.toggled.connect(func(v): Settings.set_value("minimapa_rotar", v))
	vb.add_child(mr)

	# Pantalla completa
	var fs := CheckButton.new()
	fs.name = "PantallaCompleta"
	fs.text = "Pantalla completa"
	fs.add_theme_font_size_override("font_size", 20)
	fs.button_pressed = Settings.pantalla_completa
	fs.toggled.connect(func(v): Settings.set_value("pantalla_completa", v))
	vb.add_child(fs)

	_slider(vb, "Volumen general", "vol_master", 0.0, 1.0, "VolMaster")
	_slider(vb, "Música", "vol_musica", 0.0, 1.0, "VolMusica")
	_slider(vb, "Efectos", "vol_efectos", 0.0, 1.0, "VolEfectos")
	_slider(vb, "Sensibilidad del mouse", "sens_mouse", 0.25, 3.0, "SensMouse")

	var volver := UiStyle.button("Volver", 200)
	volver.name = "Volver"
	volver.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	volver.pressed.connect(func(): cerrar.emit())
	vb.add_child(volver)

func _slider(vb: VBoxContainer, titulo: String, clave: String, minimo: float, maximo: float, nombre: String) -> void:
	var fila := HBoxContainer.new()
	var l := UiStyle.label(titulo, 20)
	l.custom_minimum_size = Vector2(230, 0)
	fila.add_child(l)
	var s := HSlider.new()
	s.name = nombre
	s.min_value = minimo
	s.max_value = maximo
	s.step = 0.05
	s.value = Settings.get(clave)
	s.custom_minimum_size = Vector2(190, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(s)
	var v := UiStyle.label("", 18, Color(1, 1, 1, 0.8))
	v.custom_minimum_size = Vector2(60, 0)
	v.text = _fmt(clave, s.value)
	fila.add_child(v)
	s.value_changed.connect(func(x):
		Settings.set_value(clave, x)
		v.text = _fmt(clave, x))
	vb.add_child(fila)

func _fmt(clave: String, valor: float) -> String:
	if clave == "sens_mouse":
		return "%.2fx" % valor
	return "%d%%" % int(round(valor * 100.0))
