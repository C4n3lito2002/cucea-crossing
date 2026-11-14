class_name Insignias
extends RefCounted

## Insignias Lince: logros que se desbloquean solos al cumplir hitos (con notificación estilizada y bono de +20 Puntos Lince).
## Se guardan en el Kardex (`kardex["insignias"]`, lista de ids) y se derivan de contadores del mismo Kardex, así que sobreviven a guardar/cargar.
## Se muestran en el celular Lince (pestaña «Insignias»), en el Kardex (J) y en el Resumen de la Semana.

const BONO := 20
const CATALOGO := [
	{"id": "primer_violin", "nombre": "Primer Violín", "icono": "🎻", "desc": "Completa un ensayo en el Aula Magna con 6 o más aciertos."},
	{"id": "lince_sustentable", "nombre": "Lince Sustentable", "icono": "🌿", "desc": "Usa el Termo Lince o recicla 3 envases."},
	{"id": "reportero_oficial", "nombre": "Reportero Oficial", "icono": "📰", "desc": "Completa un encargo fotográfico de la Gaceta."},
	{"id": "entrega_multimodal", "nombre": "Entrega Multimodal", "icono": "🛴", "desc": "Completa un encargo de apuntes a tiempo."},
	{"id": "proyecto_sobresaliente", "nombre": "Proyecto Sobresaliente", "icono": "🎓", "desc": "Presenta el Proyecto Integrador del viernes con nota sobresaliente."},
	{"id": "cazador_arcoiris", "nombre": "Cazador de Arcoíris", "icono": "🌈", "desc": "Toma con el Modo Foto (P) una foto del arcoíris que sale tras la lluvia."},
	{"id": "excelencia_cucea", "nombre": "Excelencia CUCEA", "icono": "🏅", "desc": "Alcanza un promedio de 95 o más en el Kardex."},
]
const PROMEDIO_EXCELENCIA := 95

static var ultimo_banner: Control = null     # (pruebas) la última notificación creada
static var desbloqueadas_sesion := 0
static var suspendidas := false              # (pruebas) congela la revisión para no mover contadores de Puntos Lince en otras pruebas

static func _kardex() -> Dictionary:
	return Horario.kardex_completar(Horario.kardex_global)

static func info(id: String) -> Dictionary:
	for c in CATALOGO:
		if c["id"] == id:
			return c
	return {}

static func tiene(id: String) -> bool:
	return (_kardex()["insignias"] as Array).has(id)

static func lista() -> Array:
	return (_kardex()["insignias"] as Array).duplicate()

static func cuantas() -> int:
	return (_kardex()["insignias"] as Array).size()

## ¿Se cumple hoy el hito de la insignia `id`? (según los contadores del Kardex)
static func cumple(id: String) -> bool:
	var k := _kardex()
	match id:
		"primer_violin":
			return int(k["violin_6"]) >= 1
		"lince_sustentable":
			return int(k["termo_usos"]) >= 1 or int(k["envases"]) >= 3
		"reportero_oficial":
			return int(k["encargos_foto"]) >= 1
		"entrega_multimodal":
			return int(k["encargos_apuntes"]) >= 1
		"cazador_arcoiris":
			return int(k["fotos_arcoiris"]) >= 1
		"proyecto_sobresaliente":
			return int(k["proyecto_sobresaliente"]) >= 1
		"excelencia_cucea":
			return Horario.promedio_de(k) >= PROMEDIO_EXCELENCIA
	return false

## Texto de avance hacia el hito (para el celular Lince y el Kardex).
static func progreso(id: String) -> String:
	var k := _kardex()
	match id:
		"primer_violin":
			return "Hecho" if int(k["violin_6"]) >= 1 else "Aún sin un ensayo de 6+ aciertos"
		"lince_sustentable":
			return "Termo: %s · Envases: %d/3" % ["usado" if int(k["termo_usos"]) >= 1 else "sin usar", mini(int(k["envases"]), 3)]
		"reportero_oficial":
			return "Hecho" if int(k["encargos_foto"]) >= 1 else "Sin encargo fotográfico completado"
		"entrega_multimodal":
			return "Hecho" if int(k["encargos_apuntes"]) >= 1 else "Sin entrega de apuntes completada"
		"cazador_arcoiris":
			return "Hecho" if int(k["fotos_arcoiris"]) >= 1 else "Espera a que pare la lluvia y fotografía el arcoíris"
		"proyecto_sobresaliente":
			return "Hecho" if int(k["proyecto_sobresaliente"]) >= 1 else "Viernes: 3+ asistencias y una buena presentación (CERI o Aula Magna)"
		"excelencia_cucea":
			return "Promedio: %d / %d" % [Horario.promedio_de(k), PROMEDIO_EXCELENCIA]
	return ""

## Desbloquea las insignias cuyo hito ya se cumplió. Devuelve los ids recién desbloqueados.
static func revisar() -> Array[String]:
	var nuevas: Array[String] = []
	if suspendidas:
		return nuevas
	for c in CATALOGO:
		var id := String(c["id"])
		if not tiene(id) and cumple(id):
			if desbloquear(id):
				nuevas.append(id)
	return nuevas

static func desbloquear(id: String) -> bool:
	if info(id).is_empty() or tiene(id):
		return false
	var k := _kardex()
	(k["insignias"] as Array).append(id)
	k["puntos_lince"] = int(k["puntos_lince"]) + BONO
	desbloqueadas_sesion += 1
	_notificar(info(id))
	return true

## Notificación estilizada: una tarjeta dorada que baja desde arriba, con el icono, el nombre y el bono; se retira sola.
static func _notificar(c: Dictionary) -> void:
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol == null or arbol.root == null:
		return
	var capa := CanvasLayer.new()
	capa.name = "InsigniaBanner"
	capa.layer = 90
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(raiz)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_TOP_WIDE)
	centro.offset_top = 22.0
	centro.offset_bottom = 120.0
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(centro)
	var panel := PanelContainer.new()
	var sb := UiStyle.panel()
	sb.bg_color = Color(0.1, 0.09, 0.05, 0.94)
	sb.border_color = Color(1.0, 0.8, 0.28)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	centro.add_child(panel)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	panel.add_child(fila)
	var ico := UiStyle.label(String(c["icono"]), 44)
	fila.add_child(ico)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	fila.add_child(col)
	col.add_child(UiStyle.label("INSIGNIA LINCE DESBLOQUEADA", 13, Color(1.0, 0.8, 0.28)))
	col.add_child(UiStyle.label(String(c["nombre"]), 24, Color.WHITE))
	col.add_child(UiStyle.label("+%d Puntos Lince" % BONO, 15, Color(0.55, 1.0, 0.7)))
	arbol.root.add_child(capa)
	ultimo_banner = panel
	raiz.modulate.a = 0.0
	centro.position.y = -60.0
	var tw := capa.create_tween()
	tw.tween_property(raiz, "modulate:a", 1.0, 0.35)
	tw.tween_interval(3.6)
	tw.tween_property(raiz, "modulate:a", 0.0, 0.5)
	tw.tween_callback(capa.queue_free)
	GameUI.toast("🏅 Insignia Lince: %s · +%d Puntos Lince" % [c["nombre"], BONO], 3.0)
