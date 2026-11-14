extends CanvasLayer

## Celular "Lince" (tecla P en la historia, O en la exploración libre). Pestañas:
##  - Horario y Académico (asistencia y calificaciones; los datos del horario de la historia son PLACEHOLDER).
##  - Mapa: mapa completo del campus dibujado desde los datos (RegistroCampus); clic en un módulo, edificio, palapa o ciclopuerto
##    traza la ruta con la guía del campus.
##  - Galería: miniaturas y visor de las capturas del Modo Foto (user://fotos/).
##  - Música: Automático (según clima y hora) o forzar Día luminoso, Noche contemplativa o Lluvia íntima.
## Todo cabe en 1280×720: el contenido de cada pestaña tiene alto acotado y se desplaza si hace falta.

const HORARIO := {
	"Lunes": ["08:00  Aula L-104  ·  Algoritmos (placeholder)"],
	"Martes": ["08:00  Aula L-104  ·  Profa. Carmen (placeholder)"],
	"Miércoles": ["10:00  Aula L-104  ·  Prof. Ramírez (placeholder)"],
	"Jueves": ["09:00  Laboratorio L-106  ·  Práctica (placeholder)"],
	"Viernes": ["Sin clases · Proyecto de equipo (placeholder)"],
}
const CARPETA_FOTOS := "user://fotos"
const MAX_FOTOS := 48
const MODOS_MUSICA := [["auto", "Automático (clima y hora)"], ["luminosa", "Día luminoso"], ["noche", "Noche contemplativa"], ["intima", "Lluvia íntima"]]

var _panel: PanelContainer
var _academico_label: Label
var tabs: TabContainer
var mapa: MapaCampus
var _aviso_mapa: Label
var _rejilla: GridContainer
var _scroll_galeria: ScrollContainer
var _visor: Control
var _visor_img: TextureRect
var _visor_txt: Label
var _etq_galeria: Label
var _etq_musica: Label
var _botones_musica: Dictionary = {}
var fotos: Array[String] = []          # rutas de las capturas listadas (más recientes primero)
var pies: Array[String] = []           # pie de foto de cada captura (zona · día y hora · clima)
var foto_abierta := -1
var opciones_estilo: Dictionary = {}    # campo del perfil -> OptionButton (pestaña Estilo)
var _etq_estilo: Label

func _ready() -> void:
	layer = 15
	_build()
	_panel.visible = false
	GameUI.foto_guardada.connect(_on_foto_guardada)

## Una captura nueva (Modo Foto o letras CUCEA) aparece al instante en la Galería, aunque el celular esté abierto.
func _on_foto_guardada(_ruta: String) -> void:
	refrescar_galeria()
	if _panel.visible and tabs != null and foto_abierta >= 0:
		cerrar_foto()

func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.11, 0.15, 0.96)
	st.border_color = Color(0.9, 0.7, 0.2)
	st.set_border_width_all(3)
	st.set_corner_radius_all(28)
	st.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", st)
	_panel.custom_minimum_size = Vector2(660, 0)
	center.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_panel.add_child(vb)
	vb.add_child(_label("Lince", 26, Color(0.95, 0.75, 0.25)))

	tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(620, 400)
	tabs.add_theme_font_size_override("font_size", 14)
	vb.add_child(tabs)

	var horario_sc := UiStyle.scroll(0.0)
	horario_sc.name = "Horario"
	var horario := VBoxContainer.new()
	horario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for dia in HORARIO:
		horario.add_child(_label(dia, 20))
		for clase in HORARIO[dia]:
			horario.add_child(_label("   " + clase, 16, Color(1, 1, 1, 0.75)))
	horario_sc.add_child(horario)
	tabs.add_child(horario_sc)

	var acad_sc := UiStyle.scroll(0.0)
	acad_sc.name = "Académico"
	_academico_label = _label("", 16, Color(1, 1, 1, 0.85))
	_academico_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acad_sc.add_child(_academico_label)
	tabs.add_child(acad_sc)

	_construir_mapa()
	_construir_galeria()
	_construir_musica()
	_construir_estilo()
	_construir_insignias()
	_construir_credencial()
	vb.add_child(_label("P / O: cerrar · rueda: zoom del mapa · arrastra para moverlo", 13, Color(1, 1, 1, 0.5)))

# ---------------------------------------------------------------- mapa

func _construir_mapa() -> void:
	var pagina := VBoxContainer.new()
	pagina.name = "Mapa"
	pagina.add_theme_constant_override("separation", 4)
	_aviso_mapa = _label("Toca un módulo, edificio, palapa o ciclopuerto para trazar la ruta.", 14, Color(0.7, 0.9, 1.0))
	pagina.add_child(_aviso_mapa)
	var marco := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.12)
	sb.border_color = Color(0.45, 0.85, 1.0, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	marco.add_theme_stylebox_override("panel", sb)
	marco.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	marco.custom_minimum_size = Vector2(610, 330)
	marco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pagina.add_child(marco)
	mapa = MapaCampus.new()
	mapa.name = "MapaCompleto"
	mapa.modo = "completo"
	mapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	mapa.destino_elegido.connect(_on_destino)
	marco.add_child(mapa)
	tabs.add_child(pagina)

func _on_destino(d: Dictionary) -> void:
	GameUI.toast("Ruta hacia %s" % d["texto"], 2.5)
	if _panel.visible:
		toggle.call_deferred()

func _escena() -> Node:
	return get_tree().current_scene

func _enlazar_mapa() -> void:
	var esc := _escena()
	var jug := get_tree().get_first_node_in_group("player") as Node3D
	var guia: Variant = esc.get("guia") if esc != null else null
	mapa.jugador = jug
	mapa.guia = guia as GuiaCampus
	mapa.horario = (esc.get("horario") as Horario) if esc != null and esc.get("horario") != null else null
	_aviso_mapa.text = "Toca un módulo, edificio, palapa o ciclopuerto para trazar la ruta." if mapa.guia != null else "El mapa se ve aquí; para trazar rutas abre el celular en la exploración del campus."
	mapa.ver_todo()

# ---------------------------------------------------------------- galería

func _construir_galeria() -> void:
	var pagina := VBoxContainer.new()
	pagina.name = "Galería"
	pagina.add_theme_constant_override("separation", 4)
	_etq_galeria = _label("", 14, Color(0.7, 0.9, 1.0))
	pagina.add_child(_etq_galeria)
	_scroll_galeria = UiStyle.scroll(300.0, 610.0)
	pagina.add_child(_scroll_galeria)
	_rejilla = GridContainer.new()
	_rejilla.columns = 4
	_rejilla.add_theme_constant_override("h_separation", 8)
	_rejilla.add_theme_constant_override("v_separation", 8)
	_scroll_galeria.add_child(_rejilla)
	# visor a pantalla completa de la pestaña
	_visor = PanelContainer.new()
	var sbv := StyleBoxFlat.new()
	sbv.bg_color = Color(0.02, 0.03, 0.05, 0.98)
	sbv.set_corner_radius_all(12)
	sbv.set_content_margin_all(8)
	(_visor as PanelContainer).add_theme_stylebox_override("panel", sbv)
	_visor.visible = false
	_visor.custom_minimum_size = Vector2(610, 330)
	var vbv := VBoxContainer.new()
	_visor.add_child(vbv)
	_visor_img = TextureRect.new()
	_visor_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_visor_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_visor_img.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_visor_img.custom_minimum_size = Vector2(590, 270)
	vbv.add_child(_visor_img)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	vbv.add_child(fila)
	var b_ant := UiStyle.button("◀", 70)
	var b_sig := UiStyle.button("▶", 70)
	var b_cer := UiStyle.button("Cerrar", 120)
	b_ant.pressed.connect(func(): abrir_foto(posmod(foto_abierta - 1, maxi(fotos.size(), 1))))
	b_sig.pressed.connect(func(): abrir_foto(posmod(foto_abierta + 1, maxi(fotos.size(), 1))))
	b_cer.pressed.connect(cerrar_foto)
	_visor_txt = _label("", 13, Color(1, 1, 1, 0.6))
	fila.add_child(b_ant)
	fila.add_child(b_cer)
	fila.add_child(b_sig)
	fila.add_child(_visor_txt)
	pagina.add_child(_visor)
	tabs.add_child(pagina)

## Vuelve a listar las capturas del Modo Foto (las más recientes primero) y arma las miniaturas con su pie de foto (metadatos).
func refrescar_galeria() -> void:
	for h in _rejilla.get_children():
		h.queue_free()
	fotos.clear()
	pies.clear()
	var da := DirAccess.open(CARPETA_FOTOS)
	var lista: Array = []
	if da != null:
		for f in da.get_files():
			if f.to_lower().ends_with(".png") or f.to_lower().ends_with(".jpg"):
				var ruta := CARPETA_FOTOS + "/" + f
				lista.append([FileAccess.get_modified_time(ruta), ruta])
	lista.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else String(a[1]) > String(b[1]))
	for i in mini(lista.size(), MAX_FOTOS):
		fotos.append(String(lista[i][1]))
		pies.append(FotoMeta.pie(FotoMeta.leer(String(lista[i][1]))))
	_etq_galeria.text = "Capturas del Modo Foto (P): %d" % fotos.size() if not fotos.is_empty() else "Aún no hay capturas. Toma fotos con el Modo Foto (P)."
	for i in fotos.size():
		var img := Image.load_from_file(ProjectSettings.globalize_path(fotos[i]))
		if img == null or img.is_empty():
			continue
		img.resize(138, 78, Image.INTERPOLATE_BILINEAR)
		var celda := VBoxContainer.new()
		celda.add_theme_constant_override("separation", 1)
		var b := TextureButton.new()
		b.texture_normal = ImageTexture.create_from_image(img)
		b.custom_minimum_size = Vector2(138, 78)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.tooltip_text = pies[i] if pies[i] != "" else fotos[i].get_file()
		b.pressed.connect(abrir_foto.bind(i))
		celda.add_child(b)
		var pie := Label.new()
		pie.name = "Pie"
		pie.text = pies[i] if pies[i] != "" else fotos[i].get_file()
		pie.custom_minimum_size = Vector2(138, 0)
		pie.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pie.max_lines_visible = 2
		pie.add_theme_font_size_override("font_size", 10)
		pie.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0, 0.9))
		celda.add_child(pie)
		_rejilla.add_child(celda)

func abrir_foto(i: int) -> void:
	if i < 0 or i >= fotos.size():
		return
	var img := Image.load_from_file(ProjectSettings.globalize_path(fotos[i]))
	if img == null or img.is_empty():
		return
	foto_abierta = i
	_visor_img.texture = ImageTexture.create_from_image(img)
	_visor_txt.text = "  %s  (%d/%d)" % [pies[i] if pies[i] != "" else fotos[i].get_file(), i + 1, fotos.size()]
	_visor.visible = true
	_scroll_galeria.visible = false

func cerrar_foto() -> void:
	foto_abierta = -1
	_visor.visible = false
	_scroll_galeria.visible = true

# ---------------------------------------------------------------- música

func _construir_musica() -> void:
	var pagina := VBoxContainer.new()
	pagina.name = "Música"
	pagina.add_theme_constant_override("separation", 8)
	pagina.add_child(_label("Música ambiental", 20, Color(1.0, 0.9, 0.6)))
	pagina.add_child(_label("Elige el ambiente musical del campus o déjalo en automático (cambia solo con el clima y la hora).", 14, Color(1, 1, 1, 0.7)))
	for m in MODOS_MUSICA:
		var b := UiStyle.button(String(m[1]), 360)
		b.toggle_mode = true
		b.pressed.connect(elegir_musica.bind(String(m[0])))
		pagina.add_child(b)
		_botones_musica[m[0]] = b
	_etq_musica = _label("", 16, Color(0.7, 0.95, 1.0))
	pagina.add_child(_etq_musica)
	tabs.add_child(pagina)

func _musica() -> MusicaAmbiental:
	var esc := _escena()
	if esc != null and esc.get("musica") != null:
		return esc.get("musica") as MusicaAmbiental
	return null

## Fija el ambiente musical: "auto", "luminosa", "noche" o "intima" (aplica enseguida y toca un acorde).
func elegir_musica(clave: String) -> void:
	var mus := _musica()
	if mus != null:
		mus.preferencia = clave
		mus._t_modo = 0.0
		mus.modo = mus._calcular_modo()
		mus.duck_objetivo = mus._calcular_duck()
		mus.forzar_acorde()
	_refrescar_musica()

func _refrescar_musica() -> void:
	var mus := _musica()
	var pref := mus.preferencia if mus != null else "auto"
	for k in _botones_musica:
		(_botones_musica[k] as Button).button_pressed = (k == pref)
	if mus == null:
		_etq_musica.text = "La música ambiental solo está disponible en la exploración del campus."
		return
	var nombres := {"luminosa": "Día luminoso", "noche": "Noche contemplativa", "intima": "Lluvia íntima"}
	_etq_musica.text = "Sonando: %s%s" % [nombres.get(mus.modo, mus.modo), "  (automático)" if pref == "auto" else ""]

# ---------------------------------------------------------------- estilo del avatar

const ESTILOS := [
	["lentes", "Lentes", ["Sin lentes", "Ópticos modernos", "De sol"]],
	["prenda", "Prenda superior", ["Playera casual", "Sudadera CUCEA", "Chamarra para lluvia"]],
	["camisa", "Color de la prenda", ["Blanco", "Azul marino", "Rojo", "Verde", "Amarillo", "Morado", "Turquesa", "Negro"]],
	["mochila_estilo", "Mochila: diseño", ["Clásica", "Alpinista", "Mini"]],
	["mochila", "Mochila: color", ["Naranja", "Negro", "Azul", "Guinda", "Verde", "Gris"]],
]

func _construir_estilo() -> void:
	var sc := UiStyle.scroll(0.0)
	sc.name = "Estilo"
	var pagina := VBoxContainer.new()
	pagina.add_theme_constant_override("separation", 8)
	pagina.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(pagina)
	pagina.add_child(_label("Estilo de tu avatar", 20, Color(1.0, 0.9, 0.6)))
	_etq_estilo = _label("", 14, Color(0.7, 0.95, 1.0))
	pagina.add_child(_etq_estilo)
	for e in ESTILOS:
		var fila := HBoxContainer.new()
		var l := _label(String(e[1]), 17)
		l.custom_minimum_size = Vector2(210, 0)
		fila.add_child(l)
		var ob := OptionButton.new()
		ob.name = "Estilo_" + String(e[0])
		ob.custom_minimum_size = Vector2(300, 38)
		for i in (e[2] as Array).size():
			ob.add_item(String((e[2] as Array)[i]), i)
		ob.item_selected.connect(_elegir_estilo.bind(String(e[0]), ob))
		fila.add_child(ob)
		pagina.add_child(fila)
		opciones_estilo[e[0]] = ob
	pagina.add_child(_label("Los lentes, la sudadera, la chamarra y las mochilas nuevas se canjean con Puntos Lince en la Tienda Lince. Cambia a tercera persona con V para verte.", 13, Color(1, 1, 1, 0.6)))
	tabs.add_child(sc)

# ---------------------------------------------------------------- credencial digital (acceso a los torniquetes)

var qr: CredencialLince
var _cred_estado: Label
var _cred_nombre: Label
var _cred_datos: Label
var _cred_cb := Callable()
var _cred_t := 0.0
var _cred_total := 1.2
var _cred_cierra := 0.0
var credencial_aceptada := false

func _construir_credencial() -> void:
	var sc := UiStyle.scroll(0.0)
	sc.name = "Credencial"
	var pag := VBoxContainer.new()
	pag.add_theme_constant_override("separation", 8)
	pag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(pag)
	pag.add_child(_label("Credencial Lince · QR", 20, Color(1.0, 0.9, 0.6)))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 16)
	pag.add_child(fila)
	qr = CredencialLince.new()
	qr.name = "QR"
	fila.add_child(qr)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	fila.add_child(col)
	_cred_nombre = _label("", 22, Color.WHITE)
	col.add_child(_cred_nombre)
	_cred_datos = _label("", 15, Color(0.75, 0.9, 1.0))
	col.add_child(_cred_datos)
	_cred_estado = _label("Acerca el celular al lector de un torniquete.", 15, Color(1.0, 0.9, 0.6))
	_cred_estado.name = "EstadoCredencial"
	col.add_child(_cred_estado)
	var b := UiStyle.button("Escanear en el lector cercano (C)", 330)
	b.name = "BotonEscanear"
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(_escanear_cercano)
	col.add_child(b)
	pag.add_child(_label("Los 6 torniquetes del acceso solo se abren con esta credencial: [E] en el lector, la tecla C frente a él, o este botón.", 13, Color(1, 1, 1, 0.6)))
	tabs.add_child(sc)

func refrescar_credencial() -> void:
	qr.configurar(Profile.nombre, Profile.carrera)
	_cred_nombre.text = Profile.nombre
	_cred_datos.text = "Lic. en %s\nCódigo %s\nUniversidad de Guadalajara · CUCEA" % [CredencialLince.carrera_larga(Profile.carrera), CredencialLince.codigo_de(Profile.nombre, Profile.carrera)]

func _escanear_cercano() -> void:
	var acc: Variant = _escena().get("acceso") if _escena() != null else null
	if acc != null and (acc as AccesoCampus).lector_cercano() >= 0:
		var i := (acc as AccesoCampus).lector_cercano()
		abrir_credencial(func(): (acc as AccesoCampus).escanear(i))
	else:
		_cred_estado.text = "No hay un lector cerca: acércate a un torniquete."

## Abre el celular en la pestaña Credencial, muestra el QR y simula el escaneo: tras `seg` s llama a `cb` (que abre la barrera) y cierra el celular.
func abrir_credencial(cb: Callable, seg := 1.2) -> void:
	if not _panel.visible:
		toggle()
	tabs.current_tab = tabs.get_tab_idx_from_control(tabs.get_node("Credencial"))
	refrescar_credencial()
	_cred_cb = cb
	_cred_total = seg
	_cred_t = seg
	_cred_cierra = 0.0
	credencial_aceptada = false
	qr.aceptada = false
	qr.progreso = 0.0
	_cred_estado.text = "Escaneando… acerca la pantalla al lector"

func _process(delta: float) -> void:
	if _cred_t > 0.0:
		_cred_t -= delta
		qr.progreso = clampf(1.0 - _cred_t / _cred_total, 0.0, 1.0)
		qr.queue_redraw()
		if _cred_t <= 0.0:
			qr.progreso = -1.0
			qr.aceptada = true
			credencial_aceptada = true
			_cred_estado.text = "✔ Credencial aceptada"
			if _cred_cb.is_valid():
				_cred_cb.call()
			_cred_cb = Callable()
			_cred_cierra = 0.5
			qr.queue_redraw()
	elif _cred_cierra > 0.0:
		_cred_cierra -= delta
		if _cred_cierra <= 0.0 and _panel.visible:
			toggle()

# ---------------------------------------------------------------- insignias

var _pagina_insignias: VBoxContainer
var _etq_insignias: Label

func _construir_insignias() -> void:
	var sc := UiStyle.scroll(0.0)
	sc.name = "Insignias"
	_pagina_insignias = VBoxContainer.new()
	_pagina_insignias.add_theme_constant_override("separation", 8)
	_pagina_insignias.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_pagina_insignias)
	tabs.add_child(sc)

## Tarjetas de las 5 Insignias Lince: icono, nombre, requisito y avance (las desbloqueadas brillan en dorado).
func refrescar_insignias() -> void:
	for h in _pagina_insignias.get_children():
		_pagina_insignias.remove_child(h)
		h.queue_free()
	_etq_insignias = _label("Insignias Lince: %d de %d · cada una da +%d Puntos Lince" % [Insignias.cuantas(), Insignias.CATALOGO.size(), Insignias.BONO], 18, Color(1.0, 0.9, 0.6))
	_pagina_insignias.add_child(_etq_insignias)
	for c in Insignias.CATALOGO:
		var id := String(c["id"])
		var logro := Insignias.tiene(id)
		var tarjeta := PanelContainer.new()
		tarjeta.name = "Insignia_" + id
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.22, 0.17, 0.05, 0.95) if logro else Color(0.13, 0.14, 0.18, 0.95)
		sb.border_color = Color(1.0, 0.8, 0.28) if logro else Color(1, 1, 1, 0.12)
		sb.set_border_width_all(2 if logro else 1)
		sb.set_corner_radius_all(12)
		sb.set_content_margin_all(10)
		tarjeta.add_theme_stylebox_override("panel", sb)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 14)
		tarjeta.add_child(fila)
		var ico := _label(String(c["icono"]) if logro else "🔒", 38)
		ico.custom_minimum_size = Vector2(54, 0)
		ico.modulate = Color.WHITE if logro else Color(1, 1, 1, 0.55)
		fila.add_child(ico)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 1)
		fila.add_child(col)
		col.add_child(_label(String(c["nombre"]) + ("  ✓" if logro else ""), 19, Color(1.0, 0.88, 0.45) if logro else Color(1, 1, 1, 0.85)))
		col.add_child(_label(String(c["desc"]), 13, Color(1, 1, 1, 0.7)))
		col.add_child(_label(Insignias.progreso(id), 12, Color(0.6, 0.95, 0.75) if logro else Color(0.7, 0.85, 1.0, 0.8)))
		_pagina_insignias.add_child(tarjeta)

func refrescar_estilo() -> void:
	_etq_estilo.text = "Puntos Lince: %d" % TiendaLince.puntos()
	for e in ESTILOS:
		var ob: OptionButton = opciones_estilo[e[0]]
		for i in ob.item_count:
			var libre := TiendaLince.disponible(String(e[0]), i) if e[0] in ["lentes", "prenda", "mochila_estilo"] else true
			ob.set_item_disabled(i, not libre)
			var base := String((e[2] as Array)[i])
			ob.set_item_text(i, base if libre else base + "  🔒 Tienda Lince")
		ob.select(clampi(int(Profile.apariencia.get(e[0], 0)), 0, ob.item_count - 1))

## Aplica una opción de estilo al perfil y reconstruye el avatar del jugador (se ve en 3.ª persona, Modo Foto y letras).
func elegir_estilo(campo: String, valor: int) -> bool:
	if campo in ["lentes", "prenda", "mochila_estilo"] and not TiendaLince.disponible(campo, valor):
		return false
	Profile.apariencia[campo] = valor
	var j := get_tree().get_first_node_in_group("player")
	if j != null and j.has_method("refrescar_avatar"):
		j.refrescar_avatar()
	if opciones_estilo.has(campo):
		(opciones_estilo[campo] as OptionButton).select(valor)
	return true

func _elegir_estilo(i: int, campo: String, ob: OptionButton) -> void:
	if not elegir_estilo(campo, ob.get_item_id(i)):
		refrescar_estilo()

# ---------------------------------------------------------------- abrir / cerrar

func toggle() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		_academico_label.text = Academics.summary_text()
		# alto de las pestañas acotado para que el celular cabra en 1280×720
		tabs.custom_minimum_size.y = clampf(UiStyle.alto_pantalla(self) - 170.0, 260.0, 400.0)
		_enlazar_mapa()
		cerrar_foto()
		refrescar_galeria()
		_refrescar_musica()
		refrescar_estilo()
		refrescar_insignias()
		refrescar_credencial()
	GameUI.phone_open = _panel.visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _panel.visible else Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if _panel.visible and foto_abierta >= 0 and event.is_action_pressed("ui_cancel"):
		cerrar_foto()
		get_viewport().set_input_as_handled()
