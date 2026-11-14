class_name ResumenSemana
extends CanvasLayer

## Corte de Viernes: tarjeta de «Resumen de la Semana» con las asistencias logradas, los Puntos Lince ganados, las insignias desbloqueadas
## y la mejor foto de la semana. Está disponible el viernes cuando termina la última clase (o ya de noche) desde el Kardex (J).
## La base de la semana se guarda en el Kardex (`semana_base`) cada lunes; los datos son la diferencia con lo acumulado.

const HORA_NOCHE := 20.5

var horario: Horario
var abierto := false
var _panel: PanelContainer
var _stats: VBoxContainer
var _insignias_fila: HBoxContainer
var _foto: TextureRect
var _pie_foto: Label
var _sin_foto: Label
var _titulo: Label
var ultimo_dato: Dictionary = {}

func _ready() -> void:
	layer = 62
	_construir()
	_panel.visible = false

## Foto del contador del Kardex en este momento (la base de la semana).
static func instantanea() -> Dictionary:
	var k := Horario.kardex_completar(Horario.kardex_global)
	return {"asistencias": int(k["asistencias"]), "faltas": int(k["faltas"]), "puntos_lince": int(k["puntos_lince"]),
		"insignias": (k["insignias"] as Array).size(), "encargos": int(k["encargos"]), "unix": Time.get_unix_time_from_system()}

## ¿Se puede ver el resumen? Viernes con todas las clases ya resueltas, o a partir de las 20:30.
func disponible() -> bool:
	if TimeManager.day_of_week != 4:
		return false
	if TimeManager.hour >= HORA_NOCHE:
		return true
	if horario == null or horario.clases.is_empty():
		return false
	for c in horario.clases:
		if String(c["estado"]) == "pendiente":
			return false
	return true

## Datos de la semana: diferencias con la base, insignias nuevas y la mejor foto.
func datos() -> Dictionary:
	var k := Horario.kardex_completar(Horario.kardex_global)
	var base: Dictionary = k["semana_base"]
	var d_asis := int(k["asistencias"]) - int(base.get("asistencias", 0))
	var d_falt := int(k["faltas"]) - int(base.get("faltas", 0))
	var ins: Array = k["insignias"]
	var n0 := int(base.get("insignias", 0))
	var nuevas: Array = ins.slice(mini(n0, ins.size()))
	return {
		"asistencias": d_asis,
		"clases": d_asis + d_falt,
		"puntos": int(k["puntos_lince"]) - int(base.get("puntos_lince", 0)),
		"encargos": int(k["encargos"]) - int(base.get("encargos", 0)),
		"insignias_nuevas": nuevas,
		"insignias_total": ins.size(),
		"promedio": Horario.promedio_de(k),
		"foto": mejor_foto(float(base.get("unix", 0.0))),
	}

## Mejor foto de la semana (posterior a la base): puntúa lluvia/tormenta, hora dorada y lugares con nombre; a igualdad, la más reciente.
static func mejor_foto(desde_unix: float) -> Dictionary:
	var da := DirAccess.open(FotoMeta.CARPETA)
	var mejor := {}
	var p_mejor := -1.0
	if da == null:
		return mejor
	for f in da.get_files():
		if not f.ends_with(".png"):
			continue
		var ruta := "%s/%s" % [FotoMeta.CARPETA, f]
		var meta := FotoMeta.leer(ruta)
		var t := float(meta.get("unix", 0.0))
		if meta.is_empty() or t < desde_unix:
			continue
		var p := 0.0
		if ["Lluvia", "Tormenta"].has(String(meta.get("clima", ""))):
			p += 2.0
		var hh := String(meta.get("hora", "00:00")).split(":")
		var hora := float(hh[0]) + float(hh[1]) / 60.0 if hh.size() == 2 else 0.0
		if hora >= 17.0 and hora <= 19.0:
			p += 2.0
		if String(meta.get("zona", "")) not in ["", "CUCEA"]:
			p += 1.0
		p += t / 1.0e12   # desempate: la más reciente
		if p > p_mejor:
			p_mejor = p
			mejor = {"ruta": ProjectSettings.globalize_path(ruta), "meta": meta, "puntaje": p}
	return mejor

func _construir() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.55)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	fondo.name = "Fondo"
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)
	_panel = PanelContainer.new()
	var sb := UiStyle.panel()
	sb.bg_color = Color(0.07, 0.09, 0.14, 0.97)
	sb.border_color = Color(1.0, 0.8, 0.28)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", sb)
	centro.add_child(_panel)
	fondo.visible = false
	fondo.name = "Fondo"
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_panel.add_child(vb)
	_titulo = UiStyle.label("📋 Resumen de la Semana", 28, Color(1.0, 0.85, 0.35))
	vb.add_child(_titulo)
	vb.add_child(UiStyle.label("Corte de viernes · CUCEA Crossing", 15, Color(0.7, 0.85, 1.0)))
	var cuerpo := HBoxContainer.new()
	cuerpo.add_theme_constant_override("separation", 22)
	vb.add_child(cuerpo)
	var izq := VBoxContainer.new()
	izq.custom_minimum_size = Vector2(330, 0)
	izq.add_theme_constant_override("separation", 6)
	cuerpo.add_child(izq)
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 4)
	izq.add_child(_stats)
	izq.add_child(UiStyle.label("Insignias desbloqueadas", 16, Color(1.0, 0.9, 0.6)))
	_insignias_fila = HBoxContainer.new()
	_insignias_fila.add_theme_constant_override("separation", 10)
	izq.add_child(_insignias_fila)
	var der := VBoxContainer.new()
	der.add_theme_constant_override("separation", 4)
	cuerpo.add_child(der)
	der.add_child(UiStyle.label("Mejor foto de la semana", 16, Color(1.0, 0.9, 0.6)))
	_foto = TextureRect.new()
	_foto.custom_minimum_size = Vector2(300, 170)
	_foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	der.add_child(_foto)
	_sin_foto = UiStyle.label("Aún no tomaste fotos esta semana.\nUsa el Modo Foto (P) la próxima.", 14, Color(1, 1, 1, 0.6))
	der.add_child(_sin_foto)
	_pie_foto = UiStyle.label("", 13, Color(0.8, 0.9, 1.0))
	_pie_foto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pie_foto.custom_minimum_size = Vector2(300, 0)
	der.add_child(_pie_foto)
	var cerrar := UiStyle.button("Cerrar", 140)
	cerrar.pressed.connect(cerrar_resumen)
	vb.add_child(cerrar)

## Llena la tarjeta con los datos actuales.
func refrescar() -> Dictionary:
	var d := datos()
	ultimo_dato = d
	for h in _stats.get_children():
		_stats.remove_child(h)
		h.queue_free()
	var filas := [
		["✅ Asistencias", "%d de %d clases" % [int(d["asistencias"]), int(d["clases"])]],
		["⭐ Puntos Lince ganados", "+%d" % int(d["puntos"])],
		["📋 Encargos completados", "%d" % int(d["encargos"])],
		["🎓 Promedio general", "%d / 100" % int(d["promedio"])],
	]
	for f in filas:
		var h := HBoxContainer.new()
		var a := UiStyle.label(String(f[0]), 17, Color(0.85, 0.92, 1.0))
		a.custom_minimum_size = Vector2(200, 0)
		h.add_child(a)
		h.add_child(UiStyle.label(String(f[1]), 18, Color(1.0, 0.95, 0.7)))
		_stats.add_child(h)
	for h in _insignias_fila.get_children():
		_insignias_fila.remove_child(h)
		h.queue_free()
	var nuevas: Array = d["insignias_nuevas"]
	if nuevas.is_empty():
		_insignias_fila.add_child(UiStyle.label("Ninguna nueva (%d en total)" % int(d["insignias_total"]), 14, Color(1, 1, 1, 0.6)))
	for id in nuevas:
		var c := Insignias.info(String(id))
		if c.is_empty():
			continue
		var l := UiStyle.label("%s %s" % [c["icono"], c["nombre"]], 15, Color(1.0, 0.85, 0.4))
		_insignias_fila.add_child(l)
	var foto: Dictionary = d["foto"]
	_foto.texture = null
	_pie_foto.text = ""
	_sin_foto.visible = foto.is_empty()
	_foto.visible = not foto.is_empty()
	if not foto.is_empty():
		var img := Image.load_from_file(String(foto["ruta"]))
		if img != null:
			_foto.texture = ImageTexture.create_from_image(img)
		_pie_foto.text = FotoMeta.pie(foto["meta"])
	return d

func abrir() -> bool:
	if abierto or not disponible():
		return false
	refrescar()
	abierto = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(get_node("Fondo") as Control).visible = true
	_panel.visible = true
	return true

func cerrar_resumen() -> void:
	if not abierto:
		return
	abierto = false
	(get_node("Fondo") as Control).visible = false
	_panel.visible = false
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if abierto and event.is_action_pressed("ui_cancel"):
		cerrar_resumen()
		get_viewport().set_input_as_handled()
