class_name Horario
extends CanvasLayer

## "Mi Horario CUCEA" (tecla J): calendario de lunes a viernes con clases por la mañana, en el CERI, en el Aula Magna y UNA CLASE NOCTURNA
## A LAS 19:00 h cada día (Visualización de Datos, Seguridad de la Información, Proyecto integrador), para vivir el campus iluminado al
## atardecer y de noche. Pestaña KARDEX con asistencias, faltas, racha puntual, tareas del CERI, retos y promedio general (0-100).
##  - Recordatorio arriba a la izquierda cuando faltan ≤20 min; K o "Trazar ruta" dibujan las migas luminosas hasta el lugar.
##  - Sentarte ("[E] Tomar asiento") en el lugar correcto durante la clase registra la asistencia (puntual si es en los primeros 10 min);
##    luego puedes adelantar la clase (E), contestar un RETO RÁPIDO de 1 pregunta de la materia (R) o quedarte escuchando.
##  - En una estación del CERI (o en la terminal del CERI) R abre una TAREA breve que cuenta para el Kardex.
##  - Sentado en una banca del Ciberjardín, una palapa, el kiosco o el CERI, T estudia / espera hasta la siguiente clase.

const DIAS := ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes"]
const HORARIO := {
	0: [["09:00", 1.5, "Big Data", "Aula H-201", "H-201", "salon"], ["11:00", 1.5, "Redes", "CERI", "CERI", "ceri"],
		["13:00", 1.5, "Conferencia", "Edificio L · Aula Magna", "EDIFICIO_L", "edificio_l"], ["19:00", 1.5, "Visualización de Datos", "Aula J-301", "J-301", "salon"]],
	1: [["09:00", 1.5, "Arquitectura de TI", "Aula K-201", "K-201", "salon"], ["11:00", 1.5, "Laboratorio de Redes", "CERI", "CERI", "ceri"],
		["19:00", 1.5, "Seguridad de la Información", "Aula J-301", "J-301", "salon"]],
	2: [["09:00", 1.5, "Big Data", "Aula H-201", "H-201", "salon"], ["13:00", 1.5, "Taller de Datos", "CERI", "CERI", "ceri"],
		["19:00", 1.5, "Visualización de Datos", "Aula J-301", "J-301", "salon"]],
	3: [["09:00", 1.5, "Arquitectura de TI", "Aula K-201", "K-201", "salon"], ["11:00", 1.5, "Redes", "CERI", "CERI", "ceri"],
		["19:00", 1.5, "Seguridad de la Información", "Aula J-301", "J-301", "salon"]],
	4: [["09:00", 1.5, "Big Data", "Aula H-201", "H-201", "salon"], ["11:00", 1.5, "Conferencia", "Edificio L · Aula Magna", "EDIFICIO_L", "edificio_l"],
		["19:00", 1.5, "Proyecto integrador", "CERI", "CERI", "ceri"]],
}
## Un reto o tarea de 1 pregunta por materia (se elige una según el día): {q, o: [3 opciones], ok: índice correcto}
const PREGUNTAS := {
	"Big Data": [{"q": "¿Cuáles son las 3 V clásicas del Big Data?", "o": ["Volumen, Velocidad y Variedad", "Valor, Verdad y Visión", "Voltaje, Vector y Vínculo"], "ok": 0},
		{"q": "¿Qué herramienta distribuye el procesamiento de datos masivos en un clúster?", "o": ["Hoja de cálculo", "Hadoop / Spark", "Un editor de texto"], "ok": 1},
		{"q": "¿Qué problema resuelve la limpieza de datos?", "o": ["Errores y duplicados que sesgan el análisis", "Falta de espacio en pantalla", "El color de los gráficos"], "ok": 0}],
	"Redes": [{"q": "¿Qué protocolo traduce nombres de dominio a direcciones IP?", "o": ["DHCP", "FTP", "DNS"], "ok": 2},
		{"q": "¿Cuántos bits tiene una dirección IPv4?", "o": ["32", "64", "128"], "ok": 0},
		{"q": "¿Cuántas capas tiene el modelo OSI?", "o": ["4", "7", "9"], "ok": 1},
		{"q": "¿Qué protocolo asigna direcciones IP automáticamente?", "o": ["DHCP", "SMTP", "SSH"], "ok": 0}],
	"Laboratorio de Redes": [{"q": "¿Qué comando comprueba si un equipo responde en la red?", "o": ["ping", "echo", "mkdir"], "ok": 0}],
	"Taller de Datos": [{"q": "En SQL, ¿qué cláusula filtra filas?", "o": ["GROUP", "WHERE", "ORDER"], "ok": 1}],
	"Arquitectura de TI": [{"q": "¿Qué patrón separa presentación, lógica y datos?", "o": ["MVC", "FIFO", "RAID"], "ok": 0},
		{"q": "¿Qué ventaja da una arquitectura en capas?", "o": ["Todo en un solo archivo", "Cambiar una capa sin romper las demás", "Menos seguridad"], "ok": 1},
		{"q": "¿Qué es un microservicio?", "o": ["Un servicio pequeño e independiente con una sola responsabilidad", "Un virus muy pequeño", "Una computadora de bolsillo"], "ok": 0}],
	"Seguridad de la Información": [{"q": "¿Cómo se llama el ataque que engaña con correos falsos para robar credenciales?", "o": ["Phishing", "Overclocking", "Streaming"], "ok": 0},
		{"q": "¿Qué factor extra suma la autenticación en dos pasos?", "o": ["Un segundo factor (código o llave)", "Una contraseña más corta", "Desactivar el antivirus"], "ok": 0},
		{"q": "¿Qué propiedad garantiza que solo las personas autorizadas vean la información?", "o": ["Confidencialidad", "Disponibilidad", "Velocidad"], "ok": 0},
		{"q": "¿Para qué sirve cifrar un archivo?", "o": ["Para que sea ilegible sin la llave", "Para que pese menos", "Para borrarlo"], "ok": 0}],
	"Visualización de Datos": [{"q": "¿Qué gráfico muestra mejor la distribución de una variable numérica?", "o": ["Histograma", "Gráfico de pastel de 30 rebanadas", "Tabla sin formato"], "ok": 0},
		{"q": "¿Qué gráfico compara cómo cambia un valor a lo largo del tiempo?", "o": ["Gráfica de línea", "Mapa de calor sin ejes", "Diagrama de Venn"], "ok": 0},
		{"q": "¿Por qué importa la accesibilidad del color?", "o": ["Para que personas con daltonismo entiendan el gráfico", "Para gastar menos tinta", "Para que se vea más brillante"], "ok": 0}],
	"Conferencia": [{"q": "¿Qué significa API?", "o": ["Interfaz de programación de aplicaciones", "Archivo de programa interno", "Acceso a Internet público"], "ok": 0},
		{"q": "¿Qué significan las siglas IA?", "o": ["Inteligencia artificial", "Internet avanzado", "Interfaz analógica"], "ok": 0},
		{"q": "¿Qué es la transformación digital?", "o": ["Usar tecnología para cambiar cómo opera una organización", "Cambiar de computadora cada año", "Escanear papeles"], "ok": 0}],
	"Proyecto integrador": [{"q": "¿Qué metodología entrega avances en ciclos cortos (sprints)?", "o": ["Cascada", "Scrum", "Big bang"], "ok": 1},
		{"q": "¿Qué es un MVP?", "o": ["La versión mínima que ya aporta valor", "Un premio al mejor jugador", "Un lenguaje de programación"], "ok": 0}],
}
## Tema del día de cada materia (lunes a viernes): se muestra bajo la pantalla del salón y cambia las diapositivas y el reto.
const TEMAS := {
	"Big Data": ["Introducción a Hadoop", "Almacenes de datos", "Spark y procesamiento en memoria", "Calidad y limpieza de datos", "Casos de estudio"],
	"Redes": ["Modelo OSI", "Direccionamiento IP", "Enrutamiento", "DNS y DHCP", "Seguridad en redes"],
	"Laboratorio de Redes": ["Cableado y switches", "Configuración de VLAN", "Prueba de conectividad", "Wireshark", "Práctica integradora"],
	"Taller de Datos": ["Consultas SQL", "Joins y agregaciones", "Modelado relacional", "Índices", "Proyecto final"],
	"Arquitectura de TI": ["Capas y servicios", "Patrón MVC", "Microservicios", "Nube y contenedores", "Gobierno de TI"],
	"Seguridad de la Información": ["Amenazas y riesgos", "Criptografía básica", "Phishing e ingeniería social", "Autenticación", "Respuesta a incidentes"],
	"Visualización de Datos": ["Elegir el gráfico", "Color y accesibilidad", "Tableros", "Narrativa con datos", "Presentación"],
	"Conferencia": ["Transformación digital", "Inteligencia artificial", "Ciberseguridad", "Emprendimiento", "Egresados"],
	"Proyecto integrador": ["Alcance y equipo", "Diseño", "Sprint 1", "Sprint 2", "Demostración"],
}

const LUGARES_ESTUDIO := ["ciber", "palapa", "kiosco", "CERI", "CERI_SILENCIO", "COMEDOR"]

static func es_ceri(clave: String) -> bool:
	return clave == "CERI" or clave == "CERI_SILENCIO"

## Kardex del jugador: persiste entre escenas y se guarda con la partida.
static var kardex_global: Dictionary = {}

static func kardex_nuevo() -> Dictionary:
	return {"asistencias": 0, "faltas": 0, "racha": 0, "mejor_racha": 0, "tareas_ceri": 0, "retos_ok": 0, "retos_total": 0, "horas_estudio": 0.0, "materias": {},
		"puntos_lince": 0, "envases": 0, "hidrataciones": 0, "gacetas": 0, "extracurricular": 0, "fotos_letras": 0, "bonos_cubiculo": 0, "cultura": 0, "encargos": 0, "deporte": 0, "cartas_ganadas": 0, "fotos_arcoiris": 0,
		"insignias": [], "termo_usos": 0, "violin_6": 0, "encargos_foto": 0, "encargos_apuntes": 0, "semana_base": {}, "bono_promedio": 0, "proyecto_semana": -1.0, "proyecto_sobresaliente": 0}

## Rellena las claves que falten (partidas guardadas con una versión anterior del Kardex).
static func kardex_completar(k: Dictionary) -> Dictionary:
	var base := kardex_nuevo()
	for clave in base:
		if not k.has(clave):
			k[clave] = base[clave]
	return k

## Contadores de una materia (se crean al usarla): asistencias, faltas, retos y tareas.
static func _mat(materia: String) -> Dictionary:
	if not kardex_global.has("materias"):
		kardex_global["materias"] = {}
	var m: Dictionary = kardex_global["materias"]
	if not m.has(materia):
		m[materia] = {"asis": 0, "faltas": 0, "retos_ok": 0, "retos_total": 0, "tareas": 0}
	return m[materia]

## Porcentaje de asistencia de una materia (−1 si todavía no hay clases registradas).
static func asistencia_materia(materia: String) -> int:
	var m := _mat(materia)
	var total := int(m["asis"]) + int(m["faltas"])
	return roundi(100.0 * float(m["asis"]) / float(total)) if total > 0 else -1

## Calificación de la materia (0-100; −1 sin datos): 60 % asistencia + 30 % retos acertados (o asistencia si no hubo retos) + 10 % tareas.
static func calificacion_materia(materia: String) -> int:
	var m := _mat(materia)
	var total := int(m["asis"]) + int(m["faltas"])
	if total == 0 and int(m["retos_total"]) == 0:
		return -1
	var asist := 100.0 * float(m["asis"]) / maxf(float(total), 1.0)
	var retos := 100.0 * float(m["retos_ok"]) / float(m["retos_total"]) if int(m["retos_total"]) > 0 else asist
	return clampi(roundi(0.6 * asist + 0.3 * retos + 0.1 * minf(100.0, float(m["tareas"]) * 50.0) + float(m.get("bonus", 0))), 0, 100)

static func tema_de(materia: String, dia: int) -> String:
	var t: Array = TEMAS.get(materia, [])
	return String(t[posmod(dia, 5)]) if not t.is_empty() else ""

## Materias distintas de la semana, en orden de aparición.
static func materias_semana() -> Array[String]:
	var res: Array[String] = []
	for d in range(5):
		for c in HORARIO[d]:
			if not res.has(String(c[2])):
				res.append(String(c[2]))
	return res

var location: Location
var guia: GuiaCampus
var asientos: Asientos
var controlador: ControladorSalones
var clases: Array[Dictionary] = []     # clases de HOY: {hora, dur, materia, lugar, clave, tipo, estado, reto, puntual}
var abierto := false
var recordatorio := ""
var puede_adelantar := -1              # índice de la clase actual con asistencia registrada (para "adelantar")
var dia_actual := -1
var reto_actual: Dictionary = {}
var reto_abierto := false
var tareas_hoy := 0

var _raiz: Control
var _panel: PanelContainer
var _vista_horario: VBoxContainer
var _vista_kardex: VBoxContainer
var _filas: VBoxContainer
var _kardex_lbl: Label
var _kardex_barra: ProgressBar
var _kardex_materias: VBoxContainer
var _kardex_scroll: ScrollContainer
var resumen: ResumenSemana
var _btn_resumen: Button
var _resumen_avisado := -1
var _dia_lbl: Label
var _dia_vista := 0
var _hud: PanelContainer
var _hud_txt: Label
var _reto_panel: PanelContainer
var _reto_titulo: Label
var _reto_pregunta: Label
var _reto_botones: Array[Button] = []
var _reto_resultado: Label
var _avisadas: Dictionary = {}
var _t := 0.0
var _rng := RandomNumberGenerator.new()

func get_kardex() -> Dictionary:
	return kardex_global

func _ready() -> void:
	layer = 58
	add_to_group("horario")
	_rng.randomize()
	if kardex_global.is_empty():
		kardex_global = kardex_nuevo()
	if not kardex_global.has("materias"):
		kardex_global["materias"] = {}
	for ac in [["horario", KEY_J], ["ruta_clase", KEY_K], ["reto", KEY_R], ["estudiar", KEY_T]]:
		if not InputMap.has_action(ac[0]):
			InputMap.add_action(ac[0])
			var ev := InputEventKey.new()
			ev.physical_keycode = ac[1]
			InputMap.action_add_event(ac[0], ev)
	controlador.clase_horario = clase_activa_en
	asientos.sentado_en.connect(on_sentado)
	TimeManager.day_changed.connect(func(_d): _cargar_dia())
	_construir_ui()
	_cargar_dia()
	resumen = ResumenSemana.new()
	resumen.name = "ResumenSemana"
	resumen.horario = self
	add_child(resumen)

# ---------------------------------------------------------------- lógica

static func hora_texto(h: float) -> String:
	return "%02d:%02d" % [int(h), int(round((h - floorf(h)) * 60.0)) % 60]

static func hora_de(texto: String) -> float:
	var p := texto.split(":")
	return float(p[0]) + float(p[1]) / 60.0

## Arma las clases de hoy según el día de la semana (sábado y domingo no hay clases).
func _cargar_dia() -> void:
	# lo que quedó pendiente del día anterior cuenta como falta
	for c in clases:
		if c["estado"] == "pendiente":
			c["estado"] = "falto"
			kardex_global["faltas"] += 1
			Horario._mat(String(c["materia"]))["faltas"] += 1
			kardex_global["racha"] = 0
	dia_actual = TimeManager.day_of_week
	if dia_actual == 0:   # cada lunes arranca la semana del Resumen de Viernes
		Horario.kardex_completar(kardex_global)["semana_base"] = ResumenSemana.instantanea()
	clases.clear()
	_avisadas.clear()
	puede_adelantar = -1
	tareas_hoy = 0
	_dia_vista = mini(dia_actual, 4)
	for d in HORARIO.get(dia_actual, []):
		clases.append({"hora": hora_de(d[0]), "dur": d[1], "materia": d[2], "lugar": d[3], "clave": d[4], "tipo": d[5], "estado": "pendiente", "reto": false, "puntual": false})

## Materia de la clase de hoy cuyo lugar es `clave` ("" si hoy no hay).
func materia_de_clave(clave: String) -> String:
	for c in clases:
		if c["clave"] == clave:
			return String(c["materia"])
	return ""

func clase_actual() -> int:
	var h := TimeManager.hour
	for i in clases.size():
		if h >= float(clases[i]["hora"]) and h < float(clases[i]["hora"]) + float(clases[i]["dur"]):
			return i
	return -1

## ¿Hay una clase del horario ahora en el salón con este código? (ControladorSalones la usa para poner profesor y alumnos).
func clase_activa_en(codigo: String) -> bool:
	var i := clase_actual()
	return i >= 0 and clases[i]["tipo"] == "salon" and clases[i]["clave"] == codigo

## Primera clase de hoy que todavía no termina y no tiene asistencia.
func siguiente() -> int:
	var h := TimeManager.hour
	for i in clases.size():
		if clases[i]["estado"] == "pendiente" and h < float(clases[i]["hora"]) + float(clases[i]["dur"]):
			return i
	return -1

func estado_texto(c: Dictionary) -> String:
	match String(c["estado"]):
		"asistio":
			return "✔ Asististe" + (" (puntual)" if c["puntual"] else " (tarde)")
		"falto":
			return "✖ Faltaste"
	var h := TimeManager.hour
	if h >= float(c["hora"]):
		return "En curso"
	return "Pendiente (en %d min)" % roundi((float(c["hora"]) - h) * 60.0)

func promedio() -> int:
	return promedio_de(kardex_global)

static func promedio_de(k: Dictionary) -> int:
	var total := int(k["asistencias"]) + int(k["faltas"])
	if total == 0 and int(k["retos_total"]) == 0 and int(k["tareas_ceri"]) == 0:
		return 0
	var asist := 100.0 * float(k["asistencias"]) / maxf(float(total), 1.0)
	var punt := minf(100.0, float(k["racha"]) * 20.0)
	var tareas := minf(100.0, float(k["tareas_ceri"]) * 25.0)
	var retos := 100.0 * float(k["retos_ok"]) / maxf(float(k["retos_total"]), 1.0)
	return clampi(roundi(0.4 * asist + 0.2 * punt + 0.2 * tareas + 0.2 * retos) + int(k.get("bono_promedio", 0)), 0, 100)

func _actualizar_estados() -> void:
	if dia_actual != TimeManager.day_of_week:
		_cargar_dia()
	Insignias.revisar()
	if resumen != null and resumen.disponible() and _resumen_avisado != TimeManager.day_of_week:
		_resumen_avisado = TimeManager.day_of_week
		GameUI.toast("📋 Fin de semana de clases: abre el Kardex (J) para ver tu Resumen de la Semana", 4.0)
	var h := TimeManager.hour
	for c in clases:
		if c["estado"] == "pendiente" and h >= float(c["hora"]) + float(c["dur"]):
			c["estado"] = "falto"
			kardex_global["faltas"] += 1
			Horario._mat(String(c["materia"]))["faltas"] += 1
			kardex_global["racha"] = 0
	var s := siguiente()
	recordatorio = ""
	if s >= 0:
		var c: Dictionary = clases[s]
		var faltan := (float(c["hora"]) - h) * 60.0
		if faltan <= 20.0:
			if faltan > 0.0:
				recordatorio = "%s · %s · %s (en %d min)" % [c["materia"], c["lugar"], hora_texto(float(c["hora"])), maxi(1, roundi(faltan))]
			else:
				recordatorio = "%s · %s · ¡en curso!" % [c["materia"], c["lugar"]]
			if faltan <= 15.0 and not _avisadas.has(s):
				_avisadas[s] = true
				GameUI.toast("📅 Próxima clase: %s en %s · K: trazar ruta · J: horario" % [c["materia"], c["lugar"]], 4.0)
	if puede_adelantar >= 0 and (asientos == null or not asientos.sentado or clase_actual() != puede_adelantar):
		puede_adelantar = -1
	if _hud:
		var texto := recordatorio
		var ci := clase_actual()
		if puede_adelantar >= 0:
			texto = "✔ Asistencia registrada · E: adelantar la clase · R: reto rápido"
		elif asientos != null and asientos.sentado and Horario.es_ceri(asientos.clave_actual):
			texto = "💻 CERI: R tarea del CERI" + (" · T: esperar a la siguiente clase" if siguiente() >= 0 else "")
		elif asientos != null and asientos.sentado and LUGARES_ESTUDIO.has(asientos.clave_actual):
			texto = "📚 T: estudiar / esperar hasta la siguiente clase" + (" (en %s)" % _en_tiempo(s) if s >= 0 else "")
		elif ci >= 0 and clases[ci]["estado"] == "asistio" and not clases[ci]["reto"]:
			texto = "R: reto rápido de %s" % clases[ci]["materia"]
		_hud_txt.text = "📅 " + texto if texto != "" else ""
		_hud.visible = texto != "" and not abierto and not reto_abierto

func _en_tiempo(i: int) -> String:
	var h := (float(clases[i]["hora"]) - TimeManager.hour)
	return "%d min" % roundi(h * 60.0) if h < 1.0 else "%.1f h" % h

func _destino(i: int) -> Dictionary:
	var c: Dictionary = clases[i]
	match String(c["tipo"]):
		"salon":
			var d := guia.destino_por_texto(String(c["clave"]))
			if not d.is_empty():
				return d
		"ceri":
			return {"texto": "CERI (%s)" % c["materia"], "pos": RegistroCampus.ceri_exterior()}
		"edificio_l":
			return {"texto": "Edificio L · Aula Magna", "pos": RegistroCampus.edificio_l_acceso()}
	return {}

func trazar_ruta(i: int) -> bool:
	if i < 0 or i >= clases.size():
		return false
	var d := _destino(i)
	if d.is_empty():
		return false
	guia.ir_a(d)
	return true

## Destino de la siguiente clase ({} si no hay): el minimapa lo marca.
func destino_siguiente() -> Dictionary:
	var i := siguiente()
	if i < 0 or guia == null:
		return {}
	return _destino(i)

func trazar_ruta_siguiente() -> bool:
	return trazar_ruta(siguiente())

func on_sentado(clave: String) -> void:
	if clave == "CERI_SILENCIO":
		clave = "CERI"   # un cubículo del CERI cuenta como estar en el CERI
	var i := clase_actual()
	if i < 0 or clases[i]["estado"] != "pendiente" or String(clases[i]["clave"]) != clave:
		return
	var c: Dictionary = clases[i]
	c["estado"] = "asistio"
	c["puntual"] = TimeManager.hour <= float(c["hora"]) + 10.0 / 60.0
	kardex_global["asistencias"] += 1
	Horario._mat(String(c["materia"]))["asis"] += 1
	if c["puntual"]:
		kardex_global["racha"] += 1
		kardex_global["mejor_racha"] = maxi(int(kardex_global["mejor_racha"]), int(kardex_global["racha"]))
	else:
		kardex_global["racha"] = 0
	puede_adelantar = i
	_ding(-8.0)
	GameUI.toast("✔ Asistencia registrada%s · %s" % [" (puntual)" if c["puntual"] else " (tarde)", c["materia"]], 3.0)
	_actualizar_estados()
	_refrescar()

func _ding(db: float) -> void:
	var snd := AudioStreamPlayer.new()
	snd.stream = SonidoProcedural.ding()
	snd.bus = "Efectos"
	snd.volume_db = db
	add_child(snd)
	snd.play()
	snd.finished.connect(snd.queue_free)

## Salta al final de la clase de la que se registró asistencia.
func adelantar() -> bool:
	if puede_adelantar < 0:
		return false
	var c: Dictionary = clases[puede_adelantar]
	TimeManager.hour = float(c["hora"]) + float(c["dur"])
	GameUI.toast("La clase de %s terminó" % c["materia"], 2.5)
	puede_adelantar = -1
	_actualizar_estados()
	_refrescar()
	return true

## Estudiar / esperar sentado en un lugar de estudio hasta 9 min antes de la siguiente clase (o hasta mañana si ya no hay más hoy).
## Materia con la calificación más baja del Kardex (solo entre las que ya tienen datos); "" si no hay ninguna.
func materia_mas_baja() -> String:
	var peor := ""
	var cal_peor := 1000
	for mat in Horario.materias_semana():
		var cal := Horario.calificacion_materia(mat)
		if cal >= 0 and cal < cal_peor:
			cal_peor = cal
			peor = mat
	return peor

func estudiar_hasta_siguiente() -> bool:
	if asientos == null or not asientos.sentado or not LUGARES_ESTUDIO.has(asientos.clave_actual):
		return false
	var s := siguiente()
	var antes := TimeManager.hour
	if s >= 0 and float(clases[s]["hora"]) > antes + 0.2:
		TimeManager.hour = float(clases[s]["hora"]) - 0.15
	elif s < 0 and dia_actual < 6:
		TimeManager.day_of_week = (TimeManager.day_of_week + 1) % 7
		TimeManager.hour = 8.5
		_cargar_dia()
	else:
		GameUI.toast("Ya casi es hora de tu clase", 2.0)
		return false
	var horas := TimeManager.hour - antes if TimeManager.hour > antes else 24.0 - antes + TimeManager.hour
	var en_cubiculo := asientos.clave_actual == "CERI_SILENCIO"
	var bono_txt := ""
	if en_cubiculo:   # Zona de Silencio: bono de concentración ×1.5 en horas y recuperación en la materia más baja
		horas *= 1.5
		var baja := materia_mas_baja()
		if baja != "":
			var pts := maxi(1, roundi(horas * 2.0))
			Horario._mat(baja)["bonus"] = int(Horario._mat(baja).get("bonus", 0)) + pts
			bono_txt = " · 🤫 concentración ×1.5 · +%d en %s" % [pts, baja]
		kardex_global["bonos_cubiculo"] = int(kardex_global.get("bonos_cubiculo", 0)) + 1
	kardex_global["horas_estudio"] = float(kardex_global["horas_estudio"]) + horas
	var extra := bono_txt
	if s < 0 and TimeManager.day_of_week < 5:
		extra = " · Nuevo día: " + DIAS[TimeManager.day_of_week]
	GameUI.toast("📚 Estudiaste %.1f h%s" % [horas, extra], 3.0)
	_actualizar_estados()
	return true

# ---------------------------------------------------------------- retos y tareas

## `tipo`: "reto" (pregunta de la clase en curso) o "tarea" (tarea breve del CERI). Devuelve false si no se puede.
func abrir_reto(tipo: String, materia: String) -> bool:
	if reto_abierto or abierto or not PREGUNTAS.has(materia):
		return false
	if tipo == "tarea" and tareas_hoy >= 3:
		GameUI.toast("Ya entregaste las 3 tareas de hoy en el CERI", 2.5)
		return false
	var banco: Array = PREGUNTAS[materia]
	var q: Dictionary = banco[(TimeManager.day_of_week + materia.length()) % banco.size()]   # el reto cambia con el día de la semana
	reto_actual = {"tipo": tipo, "materia": materia, "q": q["q"], "o": q["o"], "ok": q["ok"], "respondido": false, "correcto": false}
	reto_abierto = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_reto_titulo.text = ("💻 Tarea del CERI · %s" if tipo == "tarea" else "Reto rápido · %s") % materia
	_reto_pregunta.text = String(q["q"])
	_reto_resultado.text = ""
	for k in 3:
		_reto_botones[k].text = "%d) %s" % [k + 1, q["o"][k]]
		_reto_botones[k].disabled = false
	_reto_panel.visible = true
	return true

func responder(i: int) -> bool:
	if not reto_abierto or reto_actual.get("respondido", true):
		return false
	var correcto := i == int(reto_actual["ok"])
	reto_actual["respondido"] = true
	reto_actual["correcto"] = correcto
	kardex_global["retos_total"] += 1
	var mm := Horario._mat(String(reto_actual["materia"]))
	mm["retos_total"] += 1
	if correcto:
		kardex_global["retos_ok"] += 1
		mm["retos_ok"] += 1
		if reto_actual["tipo"] == "tarea":
			kardex_global["tareas_ceri"] += 1
			mm["tareas"] += 1
			tareas_hoy += 1
		_ding(-6.0)
	var ci := clase_actual()
	if ci >= 0 and reto_actual["tipo"] == "reto":
		clases[ci]["reto"] = true
	_reto_resultado.text = "✔ ¡Correcto!" if correcto else "✖ Respuesta: %s" % reto_actual["o"][int(reto_actual["ok"])]
	_reto_resultado.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6) if correcto else Color(1.0, 0.55, 0.5))
	for b in _reto_botones:
		b.disabled = true
	get_tree().create_timer(1.8).timeout.connect(cerrar_reto)
	return true

func cerrar_reto() -> void:
	if not reto_abierto:
		return
	reto_abierto = false
	GameUI.guia_open = false
	_reto_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_actualizar_estados()

## R: reto de la clase en curso (si ya tienes asistencia) o tarea del CERI (sentado en una estación del CERI).
func _pedir_reto() -> void:
	if asientos != null and asientos.sentado and Horario.es_ceri(asientos.clave_actual):
		var ci := clase_actual()
		var mat := "Redes"
		if ci >= 0 and clases[ci]["clave"] == "CERI":
			mat = String(clases[ci]["materia"])
		if not PREGUNTAS.has(mat) or mat == "Proyecto integrador":
			mat = "Redes"
		abrir_reto("tarea", mat)
		return
	var c := clase_actual()
	if c >= 0 and clases[c]["estado"] == "asistio" and not clases[c]["reto"] and asientos != null and asientos.sentado:
		abrir_reto("reto", String(clases[c]["materia"]))
	elif c >= 0 and clases[c]["reto"]:
		GameUI.toast("Ya contestaste el reto de hoy en esta clase", 2.0)

# ---------------------------------------------------------------- UI

func _construir_ui() -> void:
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiStyle.panel())
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.visible = false
	_raiz.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_panel.add_child(vb)
	vb.add_child(UiStyle.label("Mi horario CUCEA", 28, Color(0.55, 0.9, 1.0)))
	vb.add_child(UiStyle.label("Credencial de estudiante · Licenciatura en Tecnologías de la Información", 15, Color(1, 1, 1, 0.6)))
	var tabs := HBoxContainer.new()
	var b_h := UiStyle.button("Horario", 150)
	var b_k := UiStyle.button("Kardex", 150)
	b_h.pressed.connect(func(): _mostrar_pestana(true))
	b_k.pressed.connect(func(): _mostrar_pestana(false))
	tabs.add_child(b_h)
	tabs.add_child(b_k)
	vb.add_child(tabs)
	_vista_horario = VBoxContainer.new()
	_vista_horario.add_theme_constant_override("separation", 10)
	vb.add_child(_vista_horario)
	var nav := HBoxContainer.new()
	var b_ant := UiStyle.button("◀", 60)
	var b_sig := UiStyle.button("▶", 60)
	_dia_lbl = UiStyle.label("", 22, Color(1.0, 0.9, 0.6))
	_dia_lbl.custom_minimum_size = Vector2(240, 0)
	_dia_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_ant.pressed.connect(func():
		_dia_vista = posmod(_dia_vista - 1, 5)
		_refrescar())
	b_sig.pressed.connect(func():
		_dia_vista = posmod(_dia_vista + 1, 5)
		_refrescar())
	nav.add_child(b_ant)
	nav.add_child(_dia_lbl)
	nav.add_child(b_sig)
	_vista_horario.add_child(nav)
	_filas = VBoxContainer.new()
	_filas.add_theme_constant_override("separation", 10)
	_vista_horario.add_child(_filas)
	_vista_kardex = VBoxContainer.new()
	_vista_kardex.add_theme_constant_override("separation", 10)
	_vista_kardex.visible = false
	vb.add_child(_vista_kardex)
	_vista_kardex.add_theme_constant_override("separation", 6)
	_kardex_lbl = UiStyle.label("", 17, Color(0.9, 0.95, 1.0))
	_vista_kardex.add_child(_kardex_lbl)
	var fila_barra := HBoxContainer.new()
	fila_barra.add_theme_constant_override("separation", 10)
	_vista_kardex.add_child(fila_barra)
	_kardex_barra = ProgressBar.new()
	_kardex_barra.custom_minimum_size = Vector2(250, 22)
	_kardex_barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kardex_barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_kardex_barra.max_value = 100.0
	fila_barra.add_child(_kardex_barra)
	_btn_resumen = UiStyle.button("📋 Resumen semanal", 290)
	_btn_resumen.name = "BotonResumen"
	_btn_resumen.pressed.connect(abrir_resumen)
	fila_barra.add_child(_btn_resumen)
	_vista_kardex.add_child(UiStyle.label("Calificación por materia", 18, Color(1.0, 0.9, 0.6)))
	_kardex_scroll = UiStyle.scroll(190.0, 560.0)
	_vista_kardex.add_child(_kardex_scroll)
	_kardex_materias = VBoxContainer.new()
	_kardex_materias.add_theme_constant_override("separation", 3)
	_kardex_materias.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kardex_scroll.add_child(_kardex_materias)
	vb.add_child(UiStyle.label("J: cerrar · K: ruta a la siguiente clase · R: reto o tarea · T: estudiar hasta la siguiente clase", 14, Color(1, 1, 1, 0.55)))
	_hud = PanelContainer.new()
	var sb := UiStyle.panel()
	sb.set_content_margin_all(10)
	sb.bg_color = Color(0.04, 0.07, 0.1, 0.75)
	sb.border_color = Color(1.0, 0.8, 0.4, 0.5)
	_hud.add_theme_stylebox_override("panel", sb)
	_hud.position = Vector2(20, 20)
	_hud.visible = false
	_raiz.add_child(_hud)
	_hud_txt = UiStyle.label("", 17, Color(1.0, 0.9, 0.7))
	_hud.add_child(_hud_txt)
	# panel del reto / tarea
	_reto_panel = PanelContainer.new()
	_reto_panel.add_theme_stylebox_override("panel", UiStyle.panel())
	_reto_panel.set_anchors_preset(Control.PRESET_CENTER)
	_reto_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_reto_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_reto_panel.visible = false
	_raiz.add_child(_reto_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	_reto_panel.add_child(rv)
	_reto_titulo = UiStyle.label("", 24, Color(0.55, 0.9, 1.0))
	rv.add_child(_reto_titulo)
	_reto_pregunta = UiStyle.label("", 21, Color.WHITE)
	_reto_pregunta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reto_pregunta.custom_minimum_size = Vector2(620, 0)
	rv.add_child(_reto_pregunta)
	for k in 3:
		var b := UiStyle.button("", 620)
		b.pressed.connect(func(): responder(k))
		rv.add_child(b)
		_reto_botones.append(b)
	_reto_resultado = UiStyle.label("", 20, Color.WHITE)
	rv.add_child(_reto_resultado)
	rv.add_child(UiStyle.label("1 / 2 / 3: responder · Esc: cerrar", 14, Color(1, 1, 1, 0.55)))

func _mostrar_pestana(horario: bool) -> void:
	_vista_horario.visible = horario
	_vista_kardex.visible = not horario
	_refrescar()
	_ajustar_altura()

func _refrescar() -> void:
	if _filas == null:
		return
	for h in _filas.get_children():
		h.queue_free()
	var hoy := _dia_vista == mini(dia_actual, 4) and dia_actual < 5
	_dia_lbl.text = DIAS[_dia_vista] + (" (hoy)" if hoy else "")
	var lista: Array = clases if hoy else []
	if not hoy:
		for d in HORARIO.get(_dia_vista, []):
			lista.append({"hora": hora_de(d[0]), "dur": d[1], "materia": d[2], "lugar": d[3], "clave": d[4], "tipo": d[5], "estado": "futuro", "puntual": false})
	if dia_actual >= 5 and _dia_vista == 4:
		_filas.add_child(UiStyle.label("Hoy es fin de semana: no hay clases.", 18, Color(0.8, 0.9, 1.0)))
	for i in lista.size():
		var c: Dictionary = lista[i]
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 14)
		var color := Color(1, 1, 1)
		match String(c["estado"]):
			"asistio":
				color = Color(0.5, 1.0, 0.6)
			"falto":
				color = Color(1.0, 0.5, 0.5)
		var l1 := UiStyle.label("%s–%s" % [hora_texto(float(c["hora"])), hora_texto(float(c["hora"]) + float(c["dur"]))], 20, Color(0.8, 0.9, 1.0))
		l1.custom_minimum_size = Vector2(130, 0)
		var l2 := UiStyle.label("%s · %s" % [c["materia"], c["lugar"]], 20, color)
		l2.custom_minimum_size = Vector2(430, 0)
		fila.add_child(l1)
		fila.add_child(l2)
		if hoy:
			var l3 := UiStyle.label(estado_texto(c), 17, color)
			l3.custom_minimum_size = Vector2(210, 0)
			var b := UiStyle.button("Trazar ruta", 140)
			b.pressed.connect(func():
				trazar_ruta(i)
				cerrar())
			fila.add_child(l3)
			fila.add_child(b)
		else:
			fila.add_child(UiStyle.label("19:00 · nocturna" if float(c["hora"]) >= 19.0 else "", 16, Color(1.0, 0.85, 0.5)))
		_filas.add_child(fila)
	var k := kardex_global
	var total := int(k["asistencias"]) + int(k["faltas"])
	_kardex_lbl.text = "Asistencias: %d de %d clases\nFaltas: %d\nRacha puntual: %d (mejor: %d)\nTareas del CERI: %d\nRetos contestados: %d de %d\nHoras de estudio: %.1f h\nPuntos Lince: %d · Envases: %d · Extracurricular: %d · Cultura: %d\nPromedio general: %d / 100" % [
		k["asistencias"], total, k["faltas"], k["racha"], k["mejor_racha"], k["tareas_ceri"], k["retos_ok"], k["retos_total"], float(k["horas_estudio"]), int(k.get("puntos_lince", 0)), int(k.get("envases", 0)), int(k.get("extracurricular", 0)), int(k.get("cultura", 0)), promedio()]
	var ins_txt := ""
	for c in Insignias.CATALOGO:
		ins_txt += (String(c["icono"]) + " ") if Insignias.tiene(String(c["id"])) else "▫ "
	_kardex_lbl.text += "\nInsignias Lince: %s (%d/%d)" % [ins_txt, Insignias.cuantas(), Insignias.CATALOGO.size()]
	_kardex_barra.value = promedio()
	var disp := resumen != null and resumen.disponible()
	_btn_resumen.disabled = not disp
	_btn_resumen.text = "📋 Resumen semanal" if disp else "📋 Resumen (viernes)"
	for h in _kardex_materias.get_children():
		h.queue_free()
	for mat in Horario.materias_semana():
		var cal := Horario.calificacion_materia(mat)
		var asis := Horario.asistencia_materia(mat)
		var txt := "%s  ·  asistencia %s  ·  calificación %s" % [mat, "—" if asis < 0 else "%d %%" % asis, "—" if cal < 0 else "%d" % cal]
		var col := Color(0.8, 0.85, 0.9) if cal < 0 else (Color(0.5, 1.0, 0.6) if cal >= 80 else (Color(1.0, 0.85, 0.5) if cal >= 60 else Color(1.0, 0.55, 0.5)))
		_kardex_materias.add_child(UiStyle.label(txt, 15, col))

func abrir() -> void:
	if abierto or reto_abierto or GameUI.input_locked:
		return
	if guia and guia.abierto:
		guia.cerrar()
	abierto = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_actualizar_estados()
	_dia_vista = mini(dia_actual, 4)
	_refrescar()
	_ajustar_altura()
	_panel.visible = true

## La lista de materias del Kardex se acorta (y se desplaza) para que el panel nunca pase de la pantalla (1280×720 incluido).
func _ajustar_altura() -> void:
	if _kardex_scroll == null:
		return
	var libre := UiStyle.alto_pantalla(self) - 640.0
	# alto en múltiplos exactos de fila: así ninguna materia queda cortada a la mitad en el borde de la lista
	var fila := 28.0
	if _kardex_materias.get_child_count() > 0:
		fila = (_kardex_materias.get_child(0) as Control).get_combined_minimum_size().y + 3.0
	_kardex_scroll.custom_minimum_size.y = maxf(floorf(clampf(libre, 90.0, 230.0) / fila), 3.0) * fila

## Cierra el Kardex y abre la tarjeta del Resumen de la Semana (solo el viernes al terminar las clases).
func abrir_resumen() -> bool:
	if resumen == null or not resumen.disponible():
		return false
	if abierto:
		cerrar()
	return resumen.abrir()

func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	GameUI.guia_open = false
	_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if reto_abierto:
		if event is InputEventKey and event.pressed and not event.echo:
			var k := event as InputEventKey
			if k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_3:
				responder(int(k.physical_keycode) - int(KEY_1))
				get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("horario"):
		if abierto:
			cerrar()
		else:
			abrir()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ruta_clase") and not abierto and not GameUI.input_locked:
		if trazar_ruta_siguiente():
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and puede_adelantar >= 0 and asientos.sentado:
		adelantar()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("reto") and not abierto:
		_pedir_reto()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("estudiar") and not abierto:
		estudiar_hasta_siguiente()
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	# flechas / Re Pág / Av Pág desplazan la lista de materias del Kardex (antes de que el foco de los botones las use)
	if abierto and _vista_kardex.visible and UiStyle.tecla_desplazar(_kardex_scroll, event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if reto_abierto:
			cerrar_reto()
			get_viewport().set_input_as_handled()
		elif abierto:
			cerrar()
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	_actualizar_estados()
	if abierto:
		_refrescar()
