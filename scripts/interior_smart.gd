class_name InteriorSmart
extends InteriorBase

## Interior del Edificio Smart (Torre Smart, punto 6 del mapa oficial): 6 niveles de 3.6 m sobre una planta de 26 × 20 m. Se entra por la puerta de vidrio
## (frente al Ciber Jardín); el elevador y las escaleras están en el frente-derecha, la parte trasera (a espaldas del edificio) tiene la terraza o los balcones.
## Convención de lados: al entrar (puerta al SUR local, mirando a −z) la IZQUIERDA es −x y la DERECHA es +x.
##  - Planta baja: a la izquierda el Comedor Universitario (barra de comida y muchas mesas), a la derecha la Recepción y el vestíbulo del elevador.
##  - Piso 1 · Arte y Cultura: al salir del elevador, la explanada grande donde ensaya la orquesta (16:00-18:30; `[E]` para tocar el violín), al fondo a la
##    izquierda un piano y al fondo a la derecha un salón vacío; atrás, una terraza grande con barandal.
##  - Pisos 2 a 5: oficinas con pasillo central; en el Piso 3 están las Coordinaciones de Carreras (coordinadores en horario laboral).
##  - Balcones traseros: de 5 m de fondo en el Piso 1 y de 1.5 m en los pisos 2 a 5.
## Elevador funcional («[E] Usar elevador - Elegir piso») y escaleras («[E] Subir/Bajar escaleras»): ambos mueven al jugador entre pisos con un fundido.

const ANCHO := 26.0
const FONDO := 20.0
const PISO := 3.6
const N_PISOS := 6
const ALTO_UTIL := 3.3
const ELEV_X := 10.0
const ELEV_Z := 7.6
const ESC_X := 5.2
const NOMBRES_PISO := ["Planta baja · Comedor y Recepción", "Piso 1 · Arte y Cultura", "Piso 2 · Oficinas (distribución provisional)", "Piso 3 · Coordinaciones de Carreras", "Piso 4 · Oficinas (distribución provisional)", "Piso 5 · Oficinas (distribución provisional)"]
## Los pisos 2, 4 y 5 NO tienen información oficial: oficinas genéricas numeradas, sin inventar dependencias.
const N_OFICINAS_GENERICAS := 9

var zonas_elevador: Array[InteractionZone] = []
var zonas_subir: Array[InteractionZone] = []
var zonas_bajar: Array[InteractionZone] = []
var coordinaciones: Array[Dictionary] = []     # {nombre, coordinador, rotulo, estado, npc, puerta}
var recepcionista: AvatarNPC
var zona_piano: InteractionZone
var acordes_tocados := 0
var ultimo_acorde := ""
var mesas_comedor := 0
var asientos_comedor := 0
var en_transito := false
var elevador_abierto := false
var _ui_elev: CanvasLayer
var _t := 0.0
var _piano: Array[AudioStreamPlayer3D] = []
var _pos_piano := Vector3.ZERO
var _acordes := [[60, 64, 67], [65, 69, 72], [67, 71, 74], [57, 60, 64]]
var _nombre_acordes := ["Do mayor", "Fa mayor", "Sol mayor", "La menor"]

func entrada_local() -> Vector3:
	return Vector3(0, 0.95, FONDO / 2.0 - 1.8)

## Piso actual del jugador (0 = planta baja, 1 = Arte y Cultura...) según su altura dentro del interior.
func piso_actual() -> int:
	var loc := get_parent()
	if loc == null or loc.get("player") == null:
		return 0
	var y: float = to_local((loc.get("player") as Node3D).global_position).y
	return clampi(int(floorf((y + 0.2) / PISO)), 0, N_PISOS - 1)

func construir() -> void:
	name = "InteriorSmart"
	_rng.seed = 6060
	spring_largo = 2.8
	limites = Vector3(13.4, 22.0, 10.4)
	var blanco := Color(0.93, 0.94, 0.96)
	for k in N_PISOS:
		_envolvente_piso(k)
		_nucleo(k, blanco)
		_luces_piso(k)
	_techo()
	_planta_baja()
	_piso_arte()
	_piso_oficinas(3, [], true)
	for k in [2, 4, 5]:
		var genericas: Array = []
		for n in N_OFICINAS_GENERICAS:
			genericas.append("Oficina %d-%02d" % [k, n + 1])
		_piso_oficinas(k, genericas, false)
	_balcones_traseros()
	_fondo_exterior()
	crear_entorno(Color(0.9, 0.92, 0.96), 0.55)
	_capa_recursiva(self)

# ---------------------------------------------------------------- envolvente, núcleo y luces

func _envolvente_piso(k: int) -> void:
	var y0 := float(k) * PISO
	var crema := Color(0.9, 0.9, 0.92)
	var suelo := Color(0.62, 0.62, 0.64) if k != 1 else Color(0.55, 0.38, 0.26)
	var losa := _caja("Losa%d" % k, Vector3(0, y0 - 0.15, 0), Vector3(ANCHO + 0.4, 0.3, FONDO + 0.4), suelo, true, 0.0, 0.4)
	if k == 1:
		Texturas.aplicar(losa, "madera")
	var yc := y0 + ALTO_UTIL / 2.0
	# paredes oeste y este
	_caja("ParedOeste%d" % k, Vector3(-ANCHO / 2.0 - 0.1, yc, 0), Vector3(0.2, ALTO_UTIL, FONDO + 0.4), crema)
	_caja("ParedEste%d" % k, Vector3(ANCHO / 2.0 + 0.1, yc, 0), Vector3(0.2, ALTO_UTIL, FONDO + 0.4), crema)
	# pared sur (frente): planta baja con la puerta principal (hueco de 3 m)
	if k == 0:
		_caja("ParedSurO", Vector3(-8.25, yc, FONDO / 2.0 + 0.1), Vector3(9.5, ALTO_UTIL, 0.2), crema)
		_caja("ParedSurE", Vector3(8.25, yc, FONDO / 2.0 + 0.1), Vector3(9.5, ALTO_UTIL, 0.2), crema)
		_caja("DinteldPuerta", Vector3(0, y0 + 3.0, FONDO / 2.0 + 0.1), Vector3(3.0, 0.6, 0.2), crema)
		_caja("VidrioPuerta", Vector3(0, y0 + 1.2, FONDO / 2.0 + 0.1), Vector3(3.0, 2.4, 0.05), Color(0.5, 0.75, 0.95, 0.3), false, 0.0, 0.05)
		_caja("MarcoPuerta", Vector3(0, y0 + 2.45, FONDO / 2.0 + 0.1), Vector3(3.2, 0.1, 0.12), Color(0.3, 0.32, 0.36), false)
		_texto("EDIFICIO SMART", Vector3(0, y0 + 3.0, FONDO / 2.0 - 0.05), 90, 180.0, Color(1.0, 0.9, 0.6), 0.008)
	else:
		_caja("ParedSur%d" % k, Vector3(0, yc, FONDO / 2.0 + 0.1), Vector3(ANCHO + 0.4, ALTO_UTIL, 0.2), crema)
	# pared norte (fondo): desde el Piso 1 lleva una puerta de 3 m a la terraza o al balcón
	if k == 0:
		_caja("ParedNorte%d" % k, Vector3(0, yc, -FONDO / 2.0 - 0.1), Vector3(ANCHO + 0.4, ALTO_UTIL, 0.2), crema)
	else:
		_caja("ParedNorteO%d" % k, Vector3(-8.25, yc, -FONDO / 2.0 - 0.1), Vector3(9.5, ALTO_UTIL, 0.2), crema)
		_caja("ParedNorteE%d" % k, Vector3(8.25, yc, -FONDO / 2.0 - 0.1), Vector3(9.5, ALTO_UTIL, 0.2), crema)
		_caja("DinteldNorte%d" % k, Vector3(0, y0 + 3.0, -FONDO / 2.0 - 0.1), Vector3(3.0, 0.6, 0.2), crema)
		_caja("VidrioNorte%d" % k, Vector3(0, y0 + 1.2, -FONDO / 2.0 - 0.1), Vector3(3.0, 2.4, 0.04), Color(0.5, 0.75, 0.95, 0.25), false, 0.0, 0.05)
	# ventanales laterales luminosos (decoración)
	for lado in [-1.0, 1.0]:
		for zz in [-6.0, 0.0, 6.0]:
			_caja("Ventana", Vector3(float(lado) * (ANCHO / 2.0 - 0.02), y0 + 1.9, zz), Vector3(0.05, 1.4, 3.2), Color(0.75, 0.88, 1.0), false, 0.6)
	_texto("PISO %d" % k if k > 0 else "PLANTA BAJA", Vector3(ELEV_X, y0 + 2.9, ELEV_Z - 2.07), 60, 180.0, Color(0.7, 0.95, 1.0), 0.006)

func _techo() -> void:
	var y := float(N_PISOS) * PISO
	_caja("LosaTecho", Vector3(0, y - 0.15, 0), Vector3(ANCHO + 0.4, 0.3, FONDO + 0.4), Color(0.85, 0.86, 0.88))

func _luces_piso(k: int) -> void:
	var y0 := float(k) * PISO
	_luz(Vector3(-6.0, y0 + 3.0, 0.0), Color(1.0, 0.96, 0.9), 1.2, 11.0)
	_luz(Vector3(6.0, y0 + 3.0, 0.0), Color(1.0, 0.96, 0.9), 1.2, 11.0)
	for xx in [-9.0, -3.0, 3.0, 9.0]:
		_caja("PanelLED", Vector3(xx, y0 + ALTO_UTIL - 0.04, -4.0), Vector3(1.6, 0.05, 0.5), Color(0.95, 0.97, 1.0), false, 2.0)
		_caja("PanelLED", Vector3(xx, y0 + ALTO_UTIL - 0.04, 4.0), Vector3(1.6, 0.05, 0.5), Color(0.95, 0.97, 1.0), false, 2.0)

## Cubo del elevador (con puertas hacia el norte y letrero luminoso) y caja de escaleras en cada piso, con sus zonas «[E]».
func _nucleo(k: int, color: Color) -> void:
	var y0 := float(k) * PISO
	_caja("CuboElevador%d" % k, Vector3(ELEV_X, y0 + ALTO_UTIL / 2.0, ELEV_Z + 0.2), Vector3(4.0, ALTO_UTIL, 3.6), Color(0.78, 0.8, 0.85))
	for lado in [-0.5, 0.5]:
		_caja("PuertaElevador%d" % k, Vector3(ELEV_X + float(lado) * 0.55, y0 + 1.1, ELEV_Z - 1.62), Vector3(1.0, 2.2, 0.06), Color(0.6, 0.62, 0.68), false, 0.0, 0.2)
	_caja("IndicadorElevador%d" % k, Vector3(ELEV_X, y0 + 2.45, ELEV_Z - 1.64), Vector3(0.6, 0.18, 0.04), Color(0.3, 0.9, 1.0), false, 2.0)
	var ze := InteractionZone.new()
	ze.name = "ZonaElevador%d" % k
	ze.prompt_text = "Usar elevador - Elegir piso"
	ze.zone_size = Vector3(2.8, 2.2, 1.8)
	ze.position = Vector3(ELEV_X, y0 + 1.0, ELEV_Z - 2.6)
	add_child(ze)
	ze.interacted.connect(func(_p): abrir_elevador())
	zonas_elevador.append(ze)
	# escaleras: caja con escalones decorativos y las dos zonas (subir y bajar) al pie
	_caja("CajaEscaleras%d" % k, Vector3(ESC_X + 1.0, y0 + ALTO_UTIL / 2.0, ELEV_Z + 0.2), Vector3(3.6, ALTO_UTIL, 3.6), color)
	for i in 9:
		_caja("Escalon", Vector3(ESC_X + 1.0, y0 + 0.18 + float(i) * 0.14, ELEV_Z - 1.55 + float(i) * 0.06), Vector3(2.8, 0.12, 0.34), Color(0.45, 0.45, 0.5), false)
	_texto("ESCALERAS", Vector3(ESC_X + 1.0, y0 + 2.7, ELEV_Z - 1.62), 52, 180.0, Color(1.0, 0.9, 0.6), 0.005)
	if k < N_PISOS - 1:
		var zs := InteractionZone.new()
		zs.name = "ZonaSubir%d" % k
		zs.prompt_text = "Subir escaleras"
		zs.zone_size = Vector3(1.6, 2.2, 1.6)
		zs.position = Vector3(ESC_X + 0.2, y0 + 1.0, ELEV_Z - 2.6)
		add_child(zs)
		zs.interacted.connect(func(_p): ir_a_piso(k + 1, "escalera"))
		zonas_subir.append(zs)
	if k > 0:
		var zb := InteractionZone.new()
		zb.name = "ZonaBajar%d" % k
		zb.prompt_text = "Bajar escaleras"
		zb.zone_size = Vector3(1.6, 2.2, 1.6)
		zb.position = Vector3(ESC_X + 1.9, y0 + 1.0, ELEV_Z - 2.6)
		add_child(zb)
		zb.interacted.connect(func(_p): ir_a_piso(k - 1, "escalera"))
		zonas_bajar.append(zb)

# ---------------------------------------------------------------- elevador y escaleras

func abrir_elevador() -> bool:
	if elevador_abierto or en_transito or GameUI.input_locked:
		return false
	elevador_abierto = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _ui_elev == null:
		_ui_elev = CanvasLayer.new()
		_ui_elev.layer = 48
		add_child(_ui_elev)
		var cont := CenterContainer.new()
		cont.set_anchors_preset(Control.PRESET_FULL_RECT)
		cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui_elev.add_child(cont)
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UiStyle.panel())
		cont.add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		panel.add_child(vb)
		vb.add_child(UiStyle.label("🛗 Elevador · Elige piso", 24, Color(0.7, 0.95, 1.0)))
		for k in range(N_PISOS - 1, -1, -1):
			var b := UiStyle.button(NOMBRES_PISO[k], 430)
			b.name = "Piso%d" % k
			b.pressed.connect(elegir_piso.bind(k))
			vb.add_child(b)
		var c := UiStyle.button("Cerrar (Esc)", 430)
		c.pressed.connect(cerrar_elevador)
		vb.add_child(c)
	_ui_elev.visible = true
	return true

func cerrar_elevador() -> void:
	if not elevador_abierto:
		return
	elevador_abierto = false
	_ui_elev.visible = false
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func elegir_piso(k: int) -> void:
	cerrar_elevador()
	await ir_a_piso(k, "elevador")

## Lleva al jugador al piso `k` (fundido): por elevador aparece frente a sus puertas; por escalera, al pie de las escaleras.
func ir_a_piso(k: int, via := "elevador") -> void:
	var loc := get_parent()
	if en_transito or k < 0 or k >= N_PISOS or loc == null or loc.get("player") == null:
		return
	en_transito = true
	GameUI.transitioning = true
	await GameUI.fade_out(0.25)
	var j := loc.get("player") as CharacterBody3D
	var x := ELEV_X if via == "elevador" else ESC_X + 1.0
	j.global_position = to_global(Vector3(x, float(k) * PISO + 0.95, ELEV_Z - 3.7))
	j.velocity = Vector3.ZERO
	j.rotation.y = 0.0
	await get_tree().process_frame
	await GameUI.fade_in(0.25)
	GameUI.transitioning = false
	en_transito = false
	GameUI.toast("%s" % NOMBRES_PISO[k], 2.0)

func _input(event: InputEvent) -> void:
	if elevador_abierto and event.is_action_pressed("ui_cancel"):
		cerrar_elevador()
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- planta baja: comedor y recepción

func _planta_baja() -> void:
	var madera := Color(0.6, 0.42, 0.28)
	var blanco := Color(0.94, 0.94, 0.95)
	# salida (puerta principal)
	salida = InteractionZone.new()
	salida.prompt_text = "Salir del Edificio Smart"
	salida.zone_size = Vector3(3.4, 2.4, 2.0)
	salida.position = Vector3(0, 1.2, FONDO / 2.0 - 1.0)
	add_child(salida)
	# --- comedor universitario (izquierda, x < 0)
	_texto("COMEDOR UNIVERSITARIO", Vector3(-ANCHO / 2.0 + 0.25, 2.8, 0), 110, 90.0, Color(1.0, 0.85, 0.5), 0.009)
	_caja("BarraComida", Vector3(-12.0, 0.55, -0.5), Vector3(0.9, 1.1, 15.0), Color(0.82, 0.8, 0.76))
	_caja("BarraComidaTapa", Vector3(-12.0, 1.12, -0.5), Vector3(1.1, 0.05, 15.2), Color(0.2, 0.22, 0.26), false, 0.0, 0.3)
	_caja("CristalBarra", Vector3(-11.75, 1.55, -0.5), Vector3(0.04, 0.8, 15.0), Color(0.7, 0.9, 1.0, 0.25), false, 0.0, 0.05)
	for i in 5:
		_caja("Charola", Vector3(-12.0, 1.17, -6.5 + float(i) * 3.0), Vector3(0.6, 0.06, 1.6), Color(0.85, 0.6, 0.25), false, 0.4)
	_caja("MenuComedor", Vector3(-12.55, 2.2, -0.5), Vector3(0.05, 1.0, 7.0), Color(0.08, 0.06, 0.05), false, 1.0)
	_texto("Comida corrida · Guisados · Ensaladas · Aguas frescas", Vector3(-12.48, 2.2, -0.5), 40, 90.0, Color(1.0, 0.95, 0.85), 0.005)
	var cocinero := _persona(Vector3(-12.9, 0.0, -2.0), -PI / 2.0 + PI)
	cocinero.rotation.y = PI / 2.0
	_persona(Vector3(-12.9, 0.0, 2.5), PI / 2.0)
	var xs := [-9.6, -7.0, -4.4, -1.8]
	var zs := [-7.6, -4.2, -0.8, 2.6, 6.0]
	var n_mesa := 0
	for xm in xs:
		for zm in zs:
			_mesa_comedor(Vector3(float(xm), 0.0, float(zm)), n_mesa)
			n_mesa += 1
	mesas_comedor = n_mesa
	# --- recepción (derecha, x > 0)
	_caja("Recepcion", Vector3(5.5, 0.55, -2.0), Vector3(5.5, 1.1, 1.0), blanco)
	_caja("RecepcionTapa", Vector3(5.5, 1.12, -2.0), Vector3(5.7, 0.05, 1.2), Color(0.15, 0.17, 0.22), false, 0.0, 0.2)
	_caja("RecepcionLED", Vector3(5.5, 0.12, -1.48), Vector3(5.3, 0.06, 0.03), Color(0.3, 0.85, 1.0), false, 3.0)
	_caja("RecepcionMonitor", Vector3(4.2, 1.45, -2.1), Vector3(0.6, 0.36, 0.03), Color(0.1, 0.12, 0.16), false)
	_caja("RecepcionPantalla", Vector3(4.2, 1.45, -2.08), Vector3(0.54, 0.3, 0.01), Color(0.3, 0.7, 1.0), false, 1.4)
	recepcionista = _persona(Vector3(5.5, 0.0, -3.0), PI, false, {"piel": 2, "pelo_estilo": 1, "pelo_color": 1, "complexion": 1, "estatura": 1, "camisa": 1, "pantalon": 1, "mochila": 0})
	_caja("PanelRecepcion", Vector3(5.5, 2.4, -FONDO / 2.0 + 0.06), Vector3(7.0, 1.0, 0.06), Color(0.08, 0.16, 0.38), false)
	_texto("RECEPCIÓN", Vector3(5.5, 2.4, -FONDO / 2.0 + 0.12), 120, 0.0, Color.WHITE, 0.009)
	_texto("Información · Visitas · Elevador", Vector3(5.5, 1.8, -FONDO / 2.0 + 0.12), 40, 0.0, Color(0.7, 0.9, 1.0), 0.005)
	# vestíbulo del elevador: bancas, plantas y pantalla informativa
	_caja("BancaVestibulo", Vector3(11.4, 0.25, -5.0), Vector3(0.7, 0.5, 3.0), Color(0.15, 0.25, 0.5))
	_caja("BancaVestibulo", Vector3(8.2, 0.25, -6.5), Vector3(2.4, 0.5, 0.7), Color(0.15, 0.25, 0.5))
	for pos in [Vector3(12.0, 0.0, 1.0), Vector3(1.4, 0.0, -9.0), Vector3(12.0, 0.0, -9.0)]:
		_caja("Maceta", pos + Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.7), Color(0.62, 0.6, 0.57))
		_esfera("Planta", pos + Vector3(0, 1.0, 0), 0.5, Color(0.2, 0.5, 0.25))
	_caja("PantallaInfo", Vector3(12.85, 1.8, -3.0), Vector3(0.05, 1.1, 1.9), Color(0.1, 0.2, 0.35), false, 1.0)
	_texto("Hoy en Smart", Vector3(12.8, 2.2, -3.0), 40, -90.0, Color(1.0, 0.9, 0.5), 0.005)
	_texto("P1 Arte y Cultura · P3 Coordinaciones", Vector3(12.8, 1.8, -3.0), 30, -90.0, Color.WHITE, 0.0045)
	_persona(Vector3(9.5, 0.0, -2.5), 0.5)
	_persona(Vector3(7.5, 0.0, -4.5), -1.0)

func _mesa_comedor(c: Vector3, n: int) -> void:
	_caja("MesaComedor", c + Vector3(0, 0.74, 0), Vector3(1.6, 0.05, 0.8), Color(0.78, 0.66, 0.5))
	_caja("PataMesaComedor", c + Vector3(0, 0.37, 0), Vector3(0.12, 0.72, 0.12), Color(0.3, 0.3, 0.33), false)
	for lado in [-1.0, 1.0]:
		var pb := c + Vector3(0, 0.22, float(lado) * 0.66)
		_caja("BancoComedor", pb, Vector3(1.6, 0.44, 0.34), Color(0.2, 0.3, 0.55))
		var cadera := pb + Vector3(0.4, 0.25, 0)
		var yaw := PI if lado < 0.0 else 0.0     # mira hacia la mesa
		if _rng.randf() < 0.4 and personas.size() < 40:
			_persona(cadera, yaw, true)
		elif n % 3 == 0:
			registrar_asiento(cadera, yaw, "COMEDOR")
			asientos_comedor += 1

# ---------------------------------------------------------------- piso 1: arte y cultura

func _piso_arte() -> void:
	var y0 := PISO
	var azul := Color(0.08, 0.16, 0.38)
	var madera := Color(0.6, 0.42, 0.28)
	# rótulo y banderas del área
	_caja("PanelArte", Vector3(0, y0 + 2.5, -FONDO / 2.0 + 0.06), Vector3(9.0, 1.1, 0.06), azul, false)
	_texto("ARTE Y CULTURA CUCEA", Vector3(0, y0 + 2.5, -FONDO / 2.0 + 0.12), 90, 0.0, Color(1.0, 0.9, 0.55), 0.008)
	for xb in [-11.0, 11.0]:
		_caja("Bandera", Vector3(float(xb), y0 + 2.0, -FONDO / 2.0 + 0.06), Vector3(1.2, 2.4, 0.04), Color(0.55, 0.12, 0.16), false)
	# tarima baja bajo la orquesta (explanada principal)
	_caja("Tarima", Vector3(-3.0, y0 + 0.07, -1.0), Vector3(9.0, 0.14, 3.6), madera.darkened(0.2), true, 0.0, 0.5)
	_caja("AlfombraExplanada", Vector3(-3.0, y0 + 0.01, 3.0), Vector3(14.0, 0.02, 7.0), Color(0.45, 0.1, 0.14), false, 0.0, 0.95)
	_texto("Explanada de Arte y Cultura · Orquesta de cuerdas", Vector3(-3.0, y0 + 3.0, 3.0), 50, 0.0, Color(1.0, 0.95, 0.8), 0.006)
	# orquesta y violín del jugador (registro: ensayo)
	var loc := get_parent()
	var ens: Variant = loc.get("ensayo") if loc != null else null
	if ens != null:
		(ens as EnsayoCuerdas).montar_interior(self, y0)
	# fondo izquierdo: piano de cola
	_pos_piano = Vector3(-9.5, y0, -6.8)
	_caja("CuerpoPiano", _pos_piano + Vector3(0, 0.75, 0), Vector3(2.0, 0.25, 1.5), Color(0.03, 0.03, 0.04), true, 0.0, 0.15)
	_caja("TapaPiano", _pos_piano + Vector3(0.2, 1.15, -0.3), Vector3(1.7, 0.05, 1.0), Color(0.03, 0.03, 0.04), false, 0.0, 0.15, 0.25)
	for pp in [Vector3(-0.8, 0.37, -0.6), Vector3(-0.8, 0.37, 0.6), Vector3(0.8, 0.37, 0.0)]:
		_caja("PataPiano", _pos_piano + pp, Vector3(0.12, 0.74, 0.12), Color(0.03, 0.03, 0.04), false)
	_caja("TeclasPiano", _pos_piano + Vector3(0, 0.89, 0.62), Vector3(1.9, 0.04, 0.3), Color(0.97, 0.97, 0.95), false)
	_caja("TeclasNegras", _pos_piano + Vector3(0, 0.91, 0.58), Vector3(1.5, 0.03, 0.16), Color(0.05, 0.05, 0.06), false)
	_caja("BancoPiano", _pos_piano + Vector3(0, 0.25, 1.35), Vector3(0.9, 0.5, 0.4), Color(0.2, 0.1, 0.08))
	_texto("Piano · Arte y Cultura", _pos_piano + Vector3(0, 2.3, 0), 44, 0.0, Color(1.0, 0.95, 0.8), 0.005)
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.name = "NotaPiano%d" % i
		p.stream = SonidoProcedural.piano_electrico()
		p.bus = "Musica"
		p.unit_size = 6.0
		p.max_distance = 30.0
		p.volume_db = -10.0
		add_child(p)
		p.position = _pos_piano + Vector3(0, 1.0, 0)
		_piano.append(p)
	zona_piano = InteractionZone.new()
	zona_piano.name = "ZonaPiano"
	zona_piano.prompt_text = "Tocar el piano"
	zona_piano.zone_size = Vector3(2.6, 2.2, 1.8)
	zona_piano.position = _pos_piano + Vector3(0, 1.0, 2.0)
	add_child(zona_piano)
	zona_piano.interacted.connect(func(_p): tocar_piano())
	# fondo derecho: salón vacío (usos múltiples / ensayo)
	var sx0 := 5.0
	var sx1 := ANCHO / 2.0
	_caja("SalonLibreOeste", Vector3(sx0, y0 + ALTO_UTIL / 2.0, -6.4), Vector3(0.2, ALTO_UTIL, 6.8), Color(0.9, 0.9, 0.92))
	_caja("SalonLibreSurA", Vector3(sx0 + 1.2, y0 + ALTO_UTIL / 2.0, -3.0), Vector3(2.4, ALTO_UTIL, 0.2), Color(0.9, 0.9, 0.92))
	_caja("SalonLibreSurB", Vector3((sx0 + 4.4 + sx1) / 2.0, y0 + ALTO_UTIL / 2.0, -3.0), Vector3(sx1 - sx0 - 4.4, ALTO_UTIL, 0.2), Color(0.9, 0.9, 0.92))
	_caja("SalonLibreDintel", Vector3(sx0 + 3.2, y0 + 3.0, -3.0), Vector3(1.6, 0.6, 0.2), Color(0.9, 0.9, 0.92))
	_caja("PisoSalonLibre", Vector3((sx0 + sx1) / 2.0, y0 + 0.01, -6.4), Vector3(sx1 - sx0 - 0.2, 0.02, 6.6), Color(0.72, 0.58, 0.42), false, 0.0, 0.5)
	_texto("SALÓN LIBRE · Ensayos y usos múltiples", Vector3(sx0 + 3.2, y0 + 3.3, -2.85), 44, 0.0, Color(0.7, 0.95, 0.8), 0.005)
	_texto("(vacío)", Vector3(sx0 + 3.2, y0 + 2.7, -2.85), 40, 0.0, Color(1, 1, 1, 0.8), 0.005)
	_caja("SillasApiladas", Vector3(sx1 - 1.0, y0 + 0.5, -9.0), Vector3(0.8, 1.0, 0.8), Color(0.35, 0.35, 0.4))
	_luz(Vector3((sx0 + sx1) / 2.0, y0 + 3.0, -6.4), Color(1.0, 0.97, 0.9), 0.9, 8.0)
	_luz(Vector3(-9.0, y0 + 3.0, -7.0), Color(1.0, 0.9, 0.75), 0.9, 8.0)

## Toca un acorde (3 notas de piano con atenuación 3D); se alternan Do mayor, Fa mayor, Sol mayor y La menor.
func tocar_piano() -> String:
	var i := acordes_tocados % _acordes.size()
	ultimo_acorde = String(_nombre_acordes[i])
	acordes_tocados += 1
	for k in 3:
		var midi: int = int(_acordes[i][k])
		_piano[k].pitch_scale = pow(2.0, float(midi - 60) / 12.0)
		_piano[k].volume_db = -9.0 - 1.5 * float(k)
		_piano[k].play()
	GameUI.toast("🎹 Acorde de %s" % ultimo_acorde, 2.0)
	return ultimo_acorde

# ---------------------------------------------------------------- oficinas (pisos 2 a 5; el 3 = coordinaciones)

## Pasillo central con oficinas a los dos lados: 6 al norte y 4 al sur (el sur-este lo ocupan el elevador y las escaleras).
func _piso_oficinas(k: int, nombres: Array, coordinaciones_carreras: bool) -> void:
	var y0 := float(k) * PISO
	var lista: Array = []
	if coordinaciones_carreras:
		for c in RegistroCampus.smart()["coordinaciones"]:   # las licenciaturas de data/carreras.json
			lista.append({"nombre": "Coordinación de " + String(c["nombre"]), "coordinador": String(c["coordinador"])})
		while lista.size() < N_OFICINAS_GENERICAS:           # sobran 2 oficinas: provisionales, sin asignar
			lista.append({"nombre": "Oficina libre (provisional)", "coordinador": ""})
	else:
		for nm in nombres:
			lista.append({"nombre": String(nm), "coordinador": ""})
	var crema := Color(0.9, 0.9, 0.92)
	var vidrio := Color(0.6, 0.82, 0.95, 0.25)
	var azul := Color(0.1, 0.2, 0.5)
	_texto(NOMBRES_PISO[k], Vector3(0, y0 + 3.05, 0.0), 60, 0.0, Color(0.8, 0.95, 1.0), 0.006)
	# 6 oficinas al norte y 3 al sur de 3.8 m; entre las dos mitades queda el pasillo de 3.2 m (x -1.6..1.6) que lleva a la puerta del balcón
	var ow := 3.8
	var xs_n := [-11.1, -7.3, -3.5, 3.5, 7.3, 11.1]
	var xs_s := [-11.1, -7.3, -3.5]
	_caja("TabiqueSurFondo%d" % k, Vector3(-4.5, y0 + ALTO_UTIL / 2.0, 5.6), Vector3(16.0, ALTO_UTIL, 0.2), crema)
	var idx := 0
	for lado in 2:
		var xs: Array = xs_n if lado == 0 else xs_s
		for xc_v in xs:
			if idx >= lista.size():
				break
			var xc: float = float(xc_v)
			var norte := lado == 0
			var z_front := -1.45 if norte else 1.45
			var z_fondo := -9.7 if norte else 5.5
			var z_centro := (z_front + z_fondo) / 2.0
			var prof := absf(z_front - z_fondo)
			# tabiques laterales de la oficina y frente de cristal con puerta
			_caja("TabiqueOficina", Vector3(xc - ow / 2.0, y0 + ALTO_UTIL / 2.0, z_centro), Vector3(0.12, ALTO_UTIL, prof), crema)
			if is_equal_approx(xc, -3.5) or is_equal_approx(xc, 11.1):   # último de cada bloque: cierra su lado hacia el pasillo / la pared
				_caja("TabiqueOficina", Vector3(xc + ow / 2.0, y0 + ALTO_UTIL / 2.0, z_centro), Vector3(0.12, ALTO_UTIL, prof), crema)
			_caja("CristalOficinaA", Vector3(xc - 1.225, y0 + 1.4, z_front), Vector3(1.35, 2.4, 0.06), vidrio, true, 0.0, 0.05)
			_caja("CristalOficinaB", Vector3(xc + 1.425, y0 + 1.4, z_front), Vector3(0.95, 2.4, 0.06), vidrio, true, 0.0, 0.05)
			_caja("MarcoPuertaOficina", Vector3(xc + 0.2, y0 + 2.5, z_front), Vector3(1.5, 0.2, 0.1), azul, false)   # puerta de 1.5 m (el jugador mide 0.8)
			var yaw_rot := 0.0 if norte else 180.0
			var rot_z := z_front + (0.1 if norte else -0.1)
			var rotulo := _texto(String(lista[idx]["nombre"]), Vector3(xc - 0.3, y0 + 2.95, rot_z), 30, yaw_rot, Color(1.0, 0.95, 0.75), 0.0048)
			rotulo.width = 500.0
			rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var estado := _texto("", Vector3(xc + 0.3, y0 + 2.62, rot_z), 28, yaw_rot, Color(0.6, 1.0, 0.7), 0.0042)
			# escritorio, silla de visita y coordinador sentado de cara a la puerta
			var z_esc := z_fondo + (1.6 if norte else -1.6)
			_caja("EscritorioOficina", Vector3(xc, y0 + 0.4, z_esc), Vector3(1.8, 0.8, 0.8), Color(0.62, 0.5, 0.38))
			_caja("LaptopOficina", Vector3(xc, y0 + 0.85, z_esc), Vector3(0.4, 0.03, 0.28), Color(0.7, 0.72, 0.75), false)
			_caja("SillaVisita", Vector3(xc, y0 + 0.25, z_esc + (1.1 if norte else -1.1)), Vector3(0.45, 0.5, 0.45), Color(0.2, 0.3, 0.55))
			var npc: AvatarNPC = null
			if coordinaciones_carreras and String(lista[idx]["coordinador"]) != "":
				var z_npc := z_fondo + (0.7 if norte else -0.7)
				npc = _persona(Vector3(xc, y0 + 0.47, z_npc), PI if norte else 0.0, true)
				_caja("SillaCoordinador", Vector3(xc, y0 + 0.25, z_npc), Vector3(0.5, 0.5, 0.5), Color(0.15, 0.15, 0.18), false)
				coordinaciones.append({"nombre": String(lista[idx]["nombre"]), "coordinador": String(lista[idx]["coordinador"]), "rotulo": rotulo, "estado": estado, "npc": npc, "piso": k})
				_texto(String(lista[idx]["coordinador"]), Vector3(xc, y0 + 1.7, z_fondo + (0.12 if norte else -0.12)), 26, 0.0 if norte else 180.0, Color(0.8, 0.9, 1.0, 0.9), 0.004)
			else:
				estado.text = ""
			idx += 1
	_actualizar_coordinadores()

## Los coordinadores están en su oficina en horario laboral (lun-vie 08:00-18:00); fuera de él la oficina está vacía y el rótulo dice «Cerrado».
func coordinadores_en_horario() -> bool:
	var cfg: Dictionary = RegistroCampus.smart()["coordinadores"]
	var dia_ok := false
	for d in cfg["dias"]:
		if int(d) == int(TimeManager.day_of_week):
			dia_ok = true
	return dia_ok and TimeManager.hour >= float(cfg["hora_ini"]) and TimeManager.hour < float(cfg["hora_fin"])

func _actualizar_coordinadores() -> void:
	var presentes := coordinadores_en_horario()
	for c in coordinaciones:
		var npc: AvatarNPC = c["npc"]
		if npc != null and is_instance_valid(npc):
			npc.visible = presentes
			npc.colision(presentes)
		(c["estado"] as Label3D).text = "● Atiende" if presentes else "● Cerrado"
		(c["estado"] as Label3D).modulate = Color(0.6, 1.0, 0.7) if presentes else Color(1.0, 0.6, 0.5)

func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_actualizar_coordinadores()

# ---------------------------------------------------------------- balcones traseros y fondo

## Terraza grande del Piso 1 (5 m de fondo) y balcones chicos de 1.5 m en los pisos 2 a 5, todos con barandal.
func _balcones_traseros() -> void:
	var azul := Color(0.16, 0.2, 0.3)
	for k in range(1, N_PISOS):
		var y0 := float(k) * PISO
		var fondo := 5.0 if k == 1 else 1.5
		_caja("BalconPiso%d" % k, Vector3(0, y0 - 0.12, -FONDO / 2.0 - fondo / 2.0 - 0.2), Vector3(ANCHO, 0.24, fondo), Color(0.72, 0.72, 0.7))
		_caja("BarandalBalcon%d" % k, Vector3(0, y0 + 0.7, -FONDO / 2.0 - fondo - 0.2), Vector3(ANCHO, 1.4, 0.08), azul)
		for lado in [-1.0, 1.0]:
			_caja("BarandalLateral%d" % k, Vector3(float(lado) * ANCHO / 2.0, y0 + 0.7, -FONDO / 2.0 - fondo / 2.0 - 0.2), Vector3(0.08, 1.4, fondo), azul)
	var yt := PISO
	_texto("Terraza de Arte y Cultura", Vector3(0, yt + 2.2, -FONDO / 2.0 - 5.0), 60, 0.0, Color(1.0, 0.95, 0.8), 0.007)
	for xm in [-9.0, -4.0, 4.0, 9.0]:
		_caja("BancaTerraza", Vector3(float(xm), yt + 0.25, -FONDO / 2.0 - 4.0), Vector3(2.0, 0.5, 0.5), Color(0.5, 0.36, 0.22))
		_caja("MacetaTerraza", Vector3(float(xm) + 1.6, yt + 0.4, -FONDO / 2.0 - 4.4), Vector3(0.8, 0.8, 0.8), Color(0.62, 0.6, 0.57))
		_esfera("PlantaTerraza", Vector3(float(xm) + 1.6, yt + 1.1, -FONDO / 2.0 - 4.4), 0.55, Color(0.22, 0.52, 0.27))
	_luz(Vector3(0, yt + 3.0, -FONDO / 2.0 - 2.5), Color(1.0, 0.97, 0.92), 1.0, 12.0)

## Cielo y suelo lejanos detrás del edificio (el interior es una caja aparte: así la terraza no da a un vacío negro).
func _fondo_exterior() -> void:
	_caja("CieloFondo", Vector3(0, 12.0, -95.0), Vector3(260.0, 70.0, 0.3), Color(0.55, 0.75, 0.95), false, 0.9)
	_caja("SueloFondo", Vector3(0, -0.4, -60.0), Vector3(260.0, 0.2, 100.0), Color(0.3, 0.55, 0.3), false, 0.35)
	for i in 14:
		var tx := -50.0 + float(i) * 8.0 + _rng.randf_range(-2.0, 2.0)
		var tz := -26.0 - _rng.randf_range(0.0, 22.0)
		_caja("TroncoFondo", Vector3(tx, 1.5, tz), Vector3(0.5, 3.0, 0.5), Color(0.35, 0.22, 0.14), false, 0.1)
		_esfera("CopaFondo", Vector3(tx, 4.6, tz), 2.6, Color(0.22, 0.5, 0.25), 0.3)
