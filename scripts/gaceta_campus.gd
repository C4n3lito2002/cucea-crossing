class_name GacetaCampus
extends CanvasLayer

## Panel de la Gaceta Universitaria ("[E] Leer Gaceta"): una hoja estilo gaceta impresa con las noticias del campus del día de la semana
## (convocatorias, eventos en el Auditorio, tips para exámenes y recordatorios de tus materias de hoy). Esc / E / el botón la cierran.
## Las noticias son ilustrativas del juego.

const NOTICIAS := {
	0: [["CONVOCATORIA", "Servicio social: registro abierto", "La Coordinación de Extensión recibe solicitudes hasta el viernes. Lleva tu credencial y tu Kardex."],
		["AUDITORIO", "Cine-debate · 18:00 h", "Proyección y charla sobre economía digital en el Auditorio Raúl Padilla. Entrada libre."],
		["TIP DE EXAMEN", "Divide y vencerás", "Estudia en bloques de 45 min con 10 de descanso y repasa primero lo que menos dominas."]],
	1: [["CONVOCATORIA", "Becas de movilidad estudiantil", "Convocatoria para intercambio nacional: promedio mínimo de 80 y carta de motivos."],
		["AUDITORIO", "Feria de proyectos · explanada, 10:00-17:00", "Stands de proyectos estudiantiles e innovación. Pasa a ver al menos tres."],
		["TIP DE EXAMEN", "Practica con reactivos", "Resolver exámenes anteriores a tiempo reduce los nervios y muestra tus huecos."]],
	2: [["CONVOCATORIA", "Hackatón de datos CUCEA", "Equipos de 3 a 5 personas. Inscripción en el CERI hasta el jueves a mediodía."],
		["AUDITORIO", "Conferencia: IA en las organizaciones · 13:00 h", "Aula Magna del Edificio L. Se pasa lista y hay reto rápido para el Kardex."],
		["TIP DE EXAMEN", "Duerme bien", "Dormir 7-8 horas la noche anterior rinde más que una trasnochada de repaso."]],
	3: [["CONVOCATORIA", "Talleres de idiomas", "Cupo limitado en inglés y francés. Registro en la Coordinación de Servicios Académicos."],
		["AUDITORIO", "Ensayo abierto de cuerdas · 16:00-18:30", "El ensamble de la universidad ensaya en el Aula Magna por las tardes; se escucha desde afuera."],
		["TIP DE EXAMEN", "Explícalo en voz alta", "Si puedes explicarle el tema a alguien más, ya lo entiendes. Prueba con tus compañeros."]],
	4: [["CONVOCATORIA", "Prácticas profesionales", "Vacantes de TI y análisis de datos para el próximo semestre. Sube tu CV en el CERI."],
		["AUDITORIO", "Egresados cuentan su historia · 11:00 h", "Conferencia en el Aula Magna con egresadas y egresados de Tecnologías de la Información."],
		["TIP DE EXAMEN", "Cuida la hidratación", "Toma agua en los bebederos: te ayuda a concentrarte y a mantener el ritmo."]],
	5: [["AVISO", "Fin de semana tranquilo", "Los salones están cerrados. El CERI abre en horario reducido y la Zona de Silencio sigue disponible."]],
	6: [["AVISO", "Descansa y repasa", "Mañana inicia la semana: revisa tu horario con J y planea tu ruta con B."]],
}

var abierto := false
var dia_mostrado := -1
var tarjetas := 0
var _panel: PanelContainer
var _titulo: Label
var _lista: VBoxContainer
var _scroll: ScrollContainer

func _ready() -> void:
	layer = 40
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.94, 0.88)   # papel
	sb.border_color = Color(0.2, 0.18, 0.15)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(18)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 12
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.visible = false
	centro.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_panel.add_child(vb)
	vb.add_child(_texto("GACETA UNIVERSITARIA · CUCEA", 26, Color(0.1, 0.12, 0.25)))
	_titulo = _texto("", 15, Color(0.35, 0.3, 0.25))
	vb.add_child(_titulo)
	vb.add_child(HSeparator.new())
	_scroll = UiStyle.scroll(300.0, 580.0)
	vb.add_child(_scroll)
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 8)
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_lista)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(fila)
	var b := UiStyle.button("Cerrar (E / Esc)", 200)
	b.pressed.connect(cerrar)
	fila.add_child(b)

func _texto(t: String, tam: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

## Noticias del día (índice 0 = lunes … 6 = domingo), con el recordatorio de las materias de hoy al final.
static func contenido(dia: int) -> Array:
	var res: Array = (NOTICIAS[clampi(dia, 0, 6)] as Array).duplicate(true)
	if dia < 5:
		var partes: Array[String] = []
		for c in Horario.HORARIO[dia]:
			partes.append("%s %s (%s) · %s" % [c[0], c[2], c[3], Horario.tema_de(String(c[2]), dia)])
		res.append(["RECORDATORIO", "Tus materias de hoy", "\n".join(partes)])
	return res

func abrir() -> void:
	if abierto or GameUI.input_locked:
		return
	dia_mostrado = TimeManager.day_of_week
	for h in _lista.get_children():
		h.queue_free()
	var cols := {"CONVOCATORIA": Color(0.7, 0.2, 0.15), "AUDITORIO": Color(0.15, 0.35, 0.65), "TIP DE EXAMEN": Color(0.2, 0.5, 0.25), "RECORDATORIO": Color(0.6, 0.4, 0.05), "AVISO": Color(0.4, 0.3, 0.5)}
	var items := contenido(dia_mostrado)
	tarjetas = items.size()
	for it in items:
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 1)
		card.add_child(_texto(String(it[0]), 12, cols.get(it[0], Color(0.3, 0.3, 0.3))))
		card.add_child(_texto(String(it[1]), 19, Color(0.08, 0.08, 0.12)))
		card.add_child(_texto(String(it[2]), 15, Color(0.2, 0.2, 0.22)))
		card.add_child(HSeparator.new())
		_lista.add_child(card)
	_titulo.text = "Edición del %s · %s" % [Horario.DIAS[dia_mostrado] if dia_mostrado < 5 else ["Sábado", "Domingo"][dia_mostrado - 5], "%02d:%02d" % [int(TimeManager.hour), int((TimeManager.hour - int(TimeManager.hour)) * 60.0)]]
	_scroll.scroll_vertical = 0
	_panel.visible = true
	abierto = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	_panel.visible = false
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if not abierto:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		cerrar()
		get_viewport().set_input_as_handled()
	elif UiStyle.tecla_desplazar(_scroll, event):
		get_viewport().set_input_as_handled()
