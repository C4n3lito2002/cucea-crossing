class_name ProyectoIntegrador
extends Node

## Proyecto Integrador del viernes (materia «Proyecto integrador», 19:00 en el CERI): con 3 o más asistencias en la semana y en viernes, en el CERI o en el
## Aula Magna aparece una mesa de presentación «[E] Presentar Proyecto Integrador». Son 3 decisiones técnicas encadenadas (Arquitectura → Big Data → Redes),
## cada una condicionada por la anterior y con una respuesta sólida (2 puntos), una aceptable (1) y una mala (0). Con 5 o más de 6 el proyecto es
## SOBRESALIENTE: +5 al promedio del Kardex, +30 Puntos Lince y la insignia «Proyecto Sobresaliente». Se presenta una vez por semana.

const ASISTENCIAS_MIN := 3
const DIA_VIERNES := 4
const PUNTOS := 30
const BONO_PROMEDIO := 5
const MIN_SOBRESALIENTE := 5

## [titulo, contexto(plantilla; %s = tu elección anterior), [[opción, puntos, consecuencia], ...]]
const DECISIONES := [
	{"area": "Arquitectura", "texto": "Tu plataforma de rutas del campus debe crecer sin romperse. ¿Cómo la estructuras?",
		"opciones": [["Servicios independientes (API REST) con base de datos propia", 2, "servicios desacoplados"],
			["Un monolito con capas bien separadas", 1, "un monolito en capas"],
			["Todo en un solo archivo y una hoja de cálculo", 0, "un archivo único"]]},
	{"area": "Big Data", "texto": "Con %s, llegan millones de lecturas de sensores de salones y accesos. ¿Cómo las procesas?",
		"opciones": [["Ingesta por lotes → limpieza → almacén columnar y tablero", 2, "un pipeline por lotes"],
			["Una consulta SQL nocturna sobre la tabla completa", 1, "consultas nocturnas"],
			["Copiar los archivos a mano cada semana", 0, "copias manuales"]]},
	{"area": "Redes", "texto": "Con %s sobre %s, ¿cómo proteges y conectas todo?",
		"opciones": [["VLAN por función, HTTPS/TLS y balanceador de carga", 2, "red segmentada y cifrada"],
			["Una red plana con contraseña compartida", 1, "red plana"],
			["Base de datos expuesta a Internet sin cifrado", 0, "base expuesta"]]},
]

var location: Location
var activa := false
var decision := 0                  # 0..2 (3 = resultado)
var elecciones: Array[int] = []
var puntaje := 0
var presentados := 0
var resultado := ""                # "sobresaliente" | "aprobado" | "por_mejorar"
var zonas: Array = []
var _ui: CanvasLayer
var _titulo: Label
var _texto: Label
var _botones: VBoxContainer
var _t := 0.0

func _ready() -> void:
	_construir_ui()

## Asistencias logradas en la semana en curso (Kardex menos la base del lunes).
static func asistencias_semana() -> int:
	var k := Horario.kardex_completar(Horario.kardex_global)
	var base: Dictionary = k["semana_base"]
	return int(k["asistencias"]) - int(base.get("asistencias", 0))

static func marca_semana() -> float:
	return float(Horario.kardex_completar(Horario.kardex_global)["semana_base"].get("unix", 0.0))

## Motivo por el que no se puede presentar ahora ("" si se puede).
func motivo_no_disponible() -> String:
	var k := Horario.kardex_completar(Horario.kardex_global)
	if TimeManager.day_of_week != DIA_VIERNES:
		return "Solo se presenta los viernes"
	if asistencias_semana() < ASISTENCIAS_MIN:
		return "Necesitas %d asistencias en la semana (llevas %d)" % [ASISTENCIAS_MIN, asistencias_semana()]
	if float(k["proyecto_semana"]) >= 0.0 and is_equal_approx(float(k["proyecto_semana"]), marca_semana()):
		return "Ya presentaste el proyecto esta semana"
	return ""

func disponible() -> bool:
	return motivo_no_disponible() == ""

## Mesa de presentación en el interior (CERI o Aula Magna) con su zona «[E] Presentar Proyecto Integrador».
func montar_zona(it: InteriorBase, clave: String) -> InteractionZone:
	var pos := Vector3(-9.6, 0.0, 5.5) if clave == "ceri" else Vector3(-12.6, 0.0, 3.2)
	var yaw := 0.0 if clave == "ceri" else 90.0
	it.call("_caja", "MesaProyecto", pos + Vector3(0, 0.55, 0), Vector3(1.6, 1.1, 0.7), Color(0.93, 0.95, 0.97), false, 0.0, 0.5, deg_to_rad(yaw))
	it.call("_caja", "PantallaProyecto", pos + Vector3(0, 1.55, -0.25), Vector3(1.3, 0.75, 0.04), Color(1.0, 0.85, 0.3), false, 1.5, 0.5, deg_to_rad(yaw))
	it.call("_texto", "Proyecto Integrador", pos + Vector3(0, 2.2, 0.0), 44, yaw, Color(1.0, 0.9, 0.5), 0.0055)
	var z := InteractionZone.new()
	z.name = "ZonaProyecto"
	z.prompt_text = "Presentar Proyecto Integrador"
	z.zone_size = Vector3(2.4, 2.2, 2.0)
	z.position = pos + Vector3(0, 1.0, 0.9)
	z.enabled = disponible()
	it.add_child(z)
	z.interacted.connect(func(_p): abrir())
	zonas.append(z)
	return z

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var ok := disponible()
	zonas = zonas.filter(func(z): return is_instance_valid(z))
	for z in zonas:
		if z.enabled != ok:
			z.enabled = ok

# ---------------------------------------------------------------- UI

func _construir_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 47
	_ui.visible = false
	add_child(_ui)
	var cont := CenterContainer.new()
	cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(cont)
	var panel := PanelContainer.new()
	var sb := UiStyle.panel()
	sb.border_color = Color(1.0, 0.8, 0.3, 0.8)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	cont.add_child(panel)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(620, 0)
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	_titulo = UiStyle.label("", 24, Color(1.0, 0.9, 0.6))
	vb.add_child(_titulo)
	_texto = UiStyle.label("", 18, Color.WHITE)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_texto)
	_botones = VBoxContainer.new()
	_botones.add_theme_constant_override("separation", 8)
	vb.add_child(_botones)
	vb.add_child(UiStyle.label("1 / 2 / 3: elegir · Esc: salir sin presentar", 13, Color(1, 1, 1, 0.55)))

func abrir() -> bool:
	if activa or not disponible() or GameUI.input_locked:
		return false
	activa = true
	decision = 0
	puntaje = 0
	resultado = ""
	elecciones.clear()
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ui.visible = true
	_mostrar()
	return true

func _contexto() -> String:
	var d: Dictionary = DECISIONES[mini(decision, 2)]
	match decision:
		1:
			return String(d["texto"]) % String(DECISIONES[0]["opciones"][elecciones[0]][2])
		2:
			return String(d["texto"]) % [String(DECISIONES[1]["opciones"][elecciones[1]][2]), String(DECISIONES[0]["opciones"][elecciones[0]][2])]
	return String(d["texto"])

func _mostrar() -> void:
	for h in _botones.get_children():
		_botones.remove_child(h)
		h.queue_free()
	if decision >= 3:
		_titulo.text = "🎓 Proyecto Integrador · Evaluación"
		var nota := {"sobresaliente": "¡SOBRESALIENTE! El comité aplaude tu propuesta.", "aprobado": "Aprobado: buena base, pero el comité detectó huecos técnicos.", "por_mejorar": "Por mejorar: revisa arquitectura, datos y redes y vuelve a intentarlo la próxima semana."}
		_texto.text = "%s\nPuntaje técnico: %d de 6." % [nota[resultado], puntaje]
		var b := UiStyle.button("Cerrar", 200)
		b.pressed.connect(cerrar)
		_botones.add_child(b)
		return
	var d: Dictionary = DECISIONES[decision]
	_titulo.text = "🎓 Proyecto Integrador · Decisión %d de 3 · %s" % [decision + 1, d["area"]]
	_texto.text = _contexto()
	for i in (d["opciones"] as Array).size():
		var b := UiStyle.button("%d · %s" % [i + 1, d["opciones"][i][0]], 600)
		b.name = "Opcion%d" % i
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(elegir.bind(i))
		_botones.add_child(b)

## Elige la opción `i` (0-2) de la decisión actual; tras la tercera se evalúa el proyecto.
func elegir(i: int) -> bool:
	if not activa or decision >= 3 or i < 0 or i > 2:
		return false
	elecciones.append(i)
	puntaje += int(DECISIONES[decision]["opciones"][i][1])
	decision += 1
	if decision >= 3:
		_evaluar()
	_mostrar()
	return true

func _evaluar() -> void:
	presentados += 1
	var k := Horario.kardex_completar(Horario.kardex_global)
	k["proyecto_semana"] = marca_semana()
	if puntaje >= MIN_SOBRESALIENTE:
		resultado = "sobresaliente"
		k["bono_promedio"] = int(k["bono_promedio"]) + BONO_PROMEDIO
		k["puntos_lince"] = int(k["puntos_lince"]) + PUNTOS
		k["proyecto_sobresaliente"] = int(k["proyecto_sobresaliente"]) + 1
		GameUI.toast("🎓 ¡Proyecto sobresaliente! +%d Puntos Lince · +%d al promedio" % [PUNTOS, BONO_PROMEDIO], 4.5)
		Insignias.revisar()
	elif puntaje >= 3:
		resultado = "aprobado"
		k["puntos_lince"] = int(k["puntos_lince"]) + 10
		GameUI.toast("🎓 Proyecto aprobado · +10 Puntos Lince", 3.5)
	else:
		resultado = "por_mejorar"
		GameUI.toast("🎓 Proyecto por mejorar: otra semana lo intentas", 3.5)

func cerrar() -> void:
	if not activa:
		return
	activa = false
	_ui.visible = false
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if not activa:
		return
	if event.is_action_pressed("ui_cancel"):
		cerrar()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not (event as InputEventKey).echo and decision < 3:
		var kc := (event as InputEventKey).physical_keycode
		var idx := [KEY_1, KEY_2, KEY_3].find(kc)
		if idx >= 0:
			elegir(idx)
			get_viewport().set_input_as_handled()
