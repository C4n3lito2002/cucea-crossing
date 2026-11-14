class_name CartasPalapa
extends Node3D

## Mesa de juego amistoso junto a una palapa (registro: campus_registro.json › palapa_cartas), de 09:00 a 20:00 h: un mazo estilizado sobre la mesa,
## dos compañeros sentados y un asiento libre «[E] Jugar partida rápida». Minijuego «Cartas Lince» de 3 rondas (mano alta con un cambio opcional)
## contra los dos compañeros; se resuelve en 20-30 s. Ganar (2 de 3 rondas) da Puntos Lince y te relaja (+10 % de velocidad un rato).

const PALOS := ["♠", "♥", "♦", "♣"]
const NOMBRES := {11: "J", 12: "Q", 13: "K", 14: "A"}
const T_DECISION := 8.0       # si no decides, te plantas
const T_REVELADO := 2.2
const MAX_DESCARTES := 2
## Jerarquía de jugadas (de menor a mayor): Carta alta < Par < Color < Corrida/Escalera < Tercia.
const NOMBRES_CAT := ["Carta alta", "Par", "Color", "Corrida", "Tercia"]

var location: Location
var asientos: Asientos
var cfg: Dictionary
var zona: InteractionZone
var companeros: Array[AvatarNPC] = []
var activa := false              # hay partida abierta
var selector_abierto := false
var estado := ""                 # decision · revelando · fin
var ronda := 0
var rondas_total := 3
var rondas_ganadas := 0
var n_cartas := 5                # 3 o 5 cartas por mano
var manos: Array = []            # [jugador, comp_a, comp_b]: cada mano = Array de [valor 2..14, palo 0..3]
var seleccion: Array[bool] = []  # cartas del jugador marcadas para descartar
var mazo: Array = []
var cambio_usado := false
var resultado_ronda := ""
var jugadas: Array = []          # evaluación de cada mano en la ronda
var jugada_texto := ""
var gano := false
var partidas_ganadas := 0
var partidas_jugadas := 0
var manos_forzadas: Array = []   # (pruebas) por ronda: [mano_jugador, mano_a, mano_b] con cartas [valor, palo]; los compañeros no cambian cartas
var reposicion_forzada: Array = []   # (pruebas) cartas [valor, palo] que entran al descartar, en orden
var etq_mesa: Label3D
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _ui: CanvasLayer
var _titulo: Label
var _cols: Array[VBoxContainer] = []
var _filas: Array[HBoxContainer] = []
var _nombres_ui: Array[Label] = []
var _msg: Label
var _b_plantar: Button
var _b_cambiar: Button
var _selector_ui: CanvasLayer
var _raiz: Node3D

func _ready() -> void:
	if not RegistroCampus.activo("cartas"):
		set_process(false)
		set_process_input(false)
		return
	cfg = RegistroCampus.palapa_cartas()
	_rng.randomize()
	_raiz = Node3D.new()
	_raiz.name = "MesaCartas"
	_raiz.position = Vector3(float(cfg["x"]), 0.0, float(cfg["z"]))
	_raiz.rotation_degrees.y = float(cfg["yaw"])
	add_child(_raiz)
	_construir_mesa()
	DistanciaLOD.detalle(_raiz, DistanciaLOD.MOBILIARIO)
	etq_mesa = Label3D.new()
	etq_mesa.name = "JugadaMesa"
	etq_mesa.font_size = 44
	etq_mesa.pixel_size = 0.006
	etq_mesa.modulate = Color(1.0, 0.92, 0.5)
	etq_mesa.outline_size = 8
	etq_mesa.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etq_mesa.no_depth_test = true
	etq_mesa.position = Vector3(0, 1.45, 0)
	etq_mesa.visible = false
	_raiz.add_child(etq_mesa)
	_construir_ui()

func _caja(nombre: String, pos: Vector3, size: Vector3, color: Color, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nombre
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz.add_child(mi)
	return mi

## Mesa redonda de madera con mazo y cartas, tres asientos (uno para ti) y los dos compañeros sentados.
func _construir_mesa() -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "MesaCuerpo"
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.55
	sh.height = 0.75
	cs.shape = sh
	cuerpo.position = Vector3(0, 0.375, 0)
	cuerpo.add_child(cs)
	_raiz.add_child(cuerpo)
	var tapa := MeshInstance3D.new()
	tapa.name = "MesaTapa"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.7
	cm.bottom_radius = 0.7
	cm.height = 0.06
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.58, 0.42, 0.28)
	cm.material = mt
	tapa.mesh = cm
	tapa.position = Vector3(0, 0.75, 0)
	_raiz.add_child(tapa)
	_caja("MesaPie", Vector3(0, 0.37, 0), Vector3(0.12, 0.74, 0.12), Color(0.3, 0.28, 0.26))
	# mazo (pila de cartas azules) y 3 cartas abiertas
	_caja("Mazo", Vector3(0.0, 0.8, 0.0), Vector3(0.13, 0.05, 0.19), Color(0.15, 0.3, 0.75), 12.0)
	_caja("MazoBorde", Vector3(0.0, 0.83, 0.0), Vector3(0.11, 0.005, 0.17), Color(0.95, 0.95, 0.98), 12.0)
	for k in 3:
		var a := TAU * float(k) / 3.0
		_caja("CartaMesa", Vector3(cos(a) * 0.32, 0.785, sin(a) * 0.32), Vector3(0.09, 0.004, 0.13), Color(0.97, 0.97, 0.95), rad_to_deg(-a) + 20.0)
	# asientos: ángulos 90° (el tuyo, hacia +z local), 210° y 330° (compañeros)
	for k in 3:
		var a := deg_to_rad(90.0 + 120.0 * float(k))
		var dir := Vector3(cos(a), 0.0, sin(a))
		var pos := dir * 1.05
		_caja("Banquito", pos + Vector3(0, 0.22, 0), Vector3(0.42, 0.44, 0.42), Color(0.35, 0.3, 0.26))
		var yaw := atan2(-dir.x, -dir.z)          # mira hacia la mesa
		if k == 0:
			if asientos != null:
				zona = asientos.registrar(_raiz, pos + Vector3(0, 0.47, 0), yaw, "CARTAS", "Jugar partida rápida")
		else:
			var npc := AvatarNPC.new()
			npc.name = "Companero%d" % k
			_raiz.add_child(npc)
			npc.construir(Profile.aleatorio(_rng), _rng.randf() < 0.6, false)
			npc.position = pos + Vector3(0, 0.47, 0)
			npc.rotation.y = yaw
			npc.sentar()
			npc.position.y = 0.47 - 0.82 * npc.escala_y() + 0.45
			npc.colision(false)
			companeros.append(npc)

func en_horario() -> bool:
	return TimeManager.hour >= float(cfg["hora_ini"]) and TimeManager.hour < float(cfg["hora_fin"])

# ---------------------------------------------------------------- jugadas (evaluación de manos)

static func nombre_carta(c: Array) -> String:
	return "%s%s" % [NOMBRES.get(int(c[0]), str(int(c[0]))), PALOS[int(c[1])]]

static func _nombre_valor(v: int) -> String:
	return String(NOMBRES.get(v, str(v)))

## Evalúa una mano de 3 o 5 cartas ([valor 2..14, palo 0..3]). Jerarquía: Tercia > Corrida (escalera) > Color > Par > Carta alta. Devuelve
## {categoria 0-4, nombre, clave}; `clave` desempata (comparación lexicográfica). Póker y full cuentan como Tercia; la escalera de color, como Corrida;
## doble par, como Par. El As vale 14 (y 1 en A-2-3 / A-2-3-4-5).
static func evaluar(mano: Array) -> Dictionary:
	var vals: Array[int] = []
	var palos_m: Array[int] = []
	for c in mano:
		vals.append(int(c[0]))
		palos_m.append(int(c[1]))
	vals.sort()
	vals.reverse()
	var n := vals.size()
	var cuenta := {}
	for v in vals:
		cuenta[v] = int(cuenta.get(v, 0)) + 1
	# agrupa por (repeticiones desc, valor desc)
	var grupos: Array = []
	for v in cuenta:
		grupos.append([int(cuenta[v]), int(v)])
	grupos.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] > b[1]))
	var color := true
	for p in palos_m:
		if p != palos_m[0]:
			color = false
	var corrida := false
	var alta := vals[0]
	if grupos.size() == n:   # sin repetidas
		corrida = true
		for i in range(1, n):
			if vals[i - 1] - vals[i] != 1:
				corrida = false
		if not corrida and vals[0] == 14:   # A como 1: A-2-3 / A-2-3-4-5
			var bajos := vals.duplicate()
			bajos.remove_at(0)
			var ok := true
			for i in bajos.size():
				if bajos[i] != n - i:
					ok = false
			if ok:
				corrida = true
				alta = n
	var cat := 0
	var nombre := ""
	var clave: Array = []
	if int(grupos[0][0]) >= 3:
		cat = 4
		nombre = "Póker de %s" % _nombre_valor(int(grupos[0][1])) if int(grupos[0][0]) == 4 else ("Full de %ss" % _nombre_valor(int(grupos[0][1])) if grupos.size() > 1 and int(grupos[1][0]) == 2 else "Tercia de %s" % _nombre_valor(int(grupos[0][1])))
		clave = [int(grupos[0][0]), int(grupos[0][1])]
		for g in grupos.slice(1):
			clave.append(int(g[1]))
	elif corrida:
		cat = 3
		nombre = ("Corrida de color al %s" if color else "Corrida al %s") % _nombre_valor(alta)
		clave = [alta, 1 if color else 0]
	elif color:
		cat = 2
		nombre = "Color de %s" % PALOS[palos_m[0]]
		clave = vals.duplicate()
	elif int(grupos[0][0]) == 2:
		cat = 1
		var pares := 0
		for g in grupos:
			if int(g[0]) == 2:
				pares += 1
		nombre = ("Doble par de %s y %s" % [_nombre_valor(int(grupos[0][1])), _nombre_valor(int(grupos[1][1]))]) if pares >= 2 else "Par de %s" % _nombre_valor(int(grupos[0][1]))
		clave = [pares]
		for g in grupos:
			clave.append(int(g[1]))
	else:
		cat = 0
		nombre = "Carta alta %s" % _nombre_valor(vals[0])
		clave = vals.duplicate()
	return {"categoria": cat, "nombre": nombre, "clave": clave}

## 1 si `a` gana a `b`, −1 si pierde, 0 si empatan (misma jugada y mismas cartas de desempate).
static func comparar(a: Dictionary, b: Dictionary) -> int:
	if int(a["categoria"]) != int(b["categoria"]):
		return 1 if int(a["categoria"]) > int(b["categoria"]) else -1
	var ka: Array = a["clave"]
	var kb: Array = b["clave"]
	for i in mini(ka.size(), kb.size()):
		if int(ka[i]) != int(kb[i]):
			return 1 if int(ka[i]) > int(kb[i]) else -1
	return 0

# ---------------------------------------------------------------- minijuego

func _construir_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 46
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
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	cont.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	_titulo = UiStyle.label("", 24, Color(1.0, 0.9, 0.6))
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_titulo)
	var cuerpo := HBoxContainer.new()
	cuerpo.alignment = BoxContainer.ALIGNMENT_CENTER
	cuerpo.add_theme_constant_override("separation", 22)
	vb.add_child(cuerpo)
	for nombre in ["Compañera", "Tú", "Compañero"]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		cuerpo.add_child(col)
		_cols.append(col)
		var l := UiStyle.label(nombre, 16, Color(0.8, 0.9, 1.0))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
		var fila := HBoxContainer.new()
		fila.alignment = BoxContainer.ALIGNMENT_CENTER
		fila.add_theme_constant_override("separation", 4)
		col.add_child(fila)
		_filas.append(fila)
		var nj := UiStyle.label("", 15, Color(1.0, 0.92, 0.55))
		nj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nj.custom_minimum_size = Vector2(250, 40)
		col.add_child(nj)
		_nombres_ui.append(nj)
	_msg = UiStyle.label("", 18, Color.WHITE)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_msg)
	var fila_b := HBoxContainer.new()
	fila_b.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_b.add_theme_constant_override("separation", 14)
	vb.add_child(fila_b)
	_b_cambiar = UiStyle.button("Cambiar cartas marcadas", 280)
	_b_cambiar.pressed.connect(cambiar)
	fila_b.add_child(_b_cambiar)
	_b_plantar = UiStyle.button("Plantarme", 200)
	_b_plantar.pressed.connect(plantarse)
	fila_b.add_child(_b_plantar)
	vb.add_child(UiStyle.label("Tercia > Corrida > Color > Par > Carta alta. Marca hasta 2 cartas tuyas para cambiarlas (una vez por ronda). Esc: levantarte", 13, Color(1, 1, 1, 0.55)))
	# selector del tamaño de la mano
	_selector_ui = CanvasLayer.new()
	_selector_ui.layer = 47
	_selector_ui.visible = false
	add_child(_selector_ui)
	var c2 := CenterContainer.new()
	c2.set_anchors_preset(Control.PRESET_FULL_RECT)
	c2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selector_ui.add_child(c2)
	var p2 := PanelContainer.new()
	p2.add_theme_stylebox_override("panel", UiStyle.panel())
	c2.add_child(p2)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 10)
	p2.add_child(v2)
	v2.add_child(UiStyle.label("🃏 Cartas Lince: ¿con cuántas cartas?", 24, Color(1.0, 0.9, 0.6)))
	var b3 := UiStyle.button("3 · Mano de 3 cartas (rápida)", 420)
	b3.name = "Mano3"
	b3.pressed.connect(elegir_modo.bind(3))
	v2.add_child(b3)
	var b5 := UiStyle.button("5 · Mano de 5 cartas (clásica)", 420)
	b5.name = "Mano5"
	b5.pressed.connect(elegir_modo.bind(5))
	v2.add_child(b5)
	var bx := UiStyle.button("Levantarme (Esc)", 420)
	bx.pressed.connect(cerrar)
	v2.add_child(bx)

func _on_sentado(clave: String) -> void:
	if clave == "CARTAS":
		abrir_modo()

func abrir_modo() -> bool:
	if activa or selector_abierto or location.player == null:
		return false
	selector_abierto = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_selector_ui.visible = true
	return true

func elegir_modo(n: int) -> bool:
	if not selector_abierto or (n != 3 and n != 5):
		return false
	selector_abierto = false
	_selector_ui.visible = false
	return iniciar_partida(n)

func iniciar_partida(cartas := 5) -> bool:
	if activa or location.player == null:
		return false
	n_cartas = 3 if cartas == 3 else 5
	activa = true
	ronda = 0
	rondas_ganadas = 0
	gano = false
	partidas_jugadas += 1
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ui.visible = true
	_repartir()
	return true

func _barajar() -> void:
	mazo.clear()
	for v in range(2, 15):
		for p in 4:
			mazo.append([v, p])
	mazo.shuffle()

func _robar() -> Array:
	if not reposicion_forzada.is_empty():
		return (reposicion_forzada.pop_front() as Array).duplicate()
	if mazo.is_empty():
		_barajar()
	return mazo.pop_back()

func _repartir() -> void:
	ronda += 1
	cambio_usado = false
	_barajar()
	var forzada: Variant = manos_forzadas[ronda - 1] if ronda - 1 < manos_forzadas.size() else null
	manos.clear()
	if forzada != null:
		for m in (forzada as Array):
			manos.append((m as Array).duplicate(true))
	else:
		for k in 3:
			var m: Array = []
			for i in n_cartas:
				m.append(_robar())
			manos.append(m)
	seleccion.clear()
	for i in (manos[0] as Array).size():
		seleccion.append(false)
	estado = "decision"
	_t = T_DECISION
	resultado_ronda = ""
	jugadas = [evaluar(manos[0]), {}, {}]
	jugada_texto = ""
	etq_mesa.visible = false
	_titulo.text = "🃏 Cartas Lince · Ronda %d de %d · mano de %d" % [ronda, rondas_total, (manos[0] as Array).size()]
	_msg.text = "Marca hasta %d cartas para cambiarlas, o plántate. (%d s)" % [MAX_DESCARTES, int(T_DECISION)]
	_pintar(false)

## Marca o desmarca la carta `i` del jugador para descartarla (máximo 2). Devuelve si quedó marcada.
func marcar(i: int) -> bool:
	if estado != "decision" or cambio_usado or i < 0 or i >= seleccion.size():
		return false
	if not seleccion[i] and seleccion.count(true) >= MAX_DESCARTES:
		return false
	seleccion[i] = not seleccion[i]
	_pintar(false)
	return seleccion[i]

func _carta_ui(c: Array, oculta: bool, jugador_i := -1) -> Control:
	var rojo := (int(c[1]) in [1, 2]) and not oculta
	var texto := "🂠" if oculta else nombre_carta(c)
	var control: Control
	if jugador_i >= 0:
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = jugador_i < seleccion.size() and seleccion[jugador_i]
		b.text = texto
		b.custom_minimum_size = Vector2(66, 90)
		b.add_theme_font_size_override("font_size", 26)
		b.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35) if rojo else Color.WHITE)
		b.add_theme_color_override("font_pressed_color", Color(1.0, 0.8, 0.3))
		b.pressed.connect(marcar.bind(jugador_i))
		b.name = "CartaJugador%d" % jugador_i
		control = b
	else:
		var l := UiStyle.label(texto, 26, Color(1.0, 0.35, 0.35) if rojo else Color.WHITE)
		l.custom_minimum_size = Vector2(54, 90)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		control = l
	return control

func _pintar(revelar: bool) -> void:
	for col_i in 3:
		var mano_i: int = [1, 0, 2][col_i]    # columnas: Compañera (mano 1) · Tú (mano 0) · Compañero (mano 2)
		var fila := _filas[col_i]
		for h in fila.get_children():
			fila.remove_child(h)
			h.queue_free()
		var m: Array = manos[mano_i]
		for i in m.size():
			fila.add_child(_carta_ui(m[i], mano_i != 0 and not revelar, i if (mano_i == 0 and estado == "decision" and not cambio_usado) else -1))
		var ev := evaluar(m)
		_nombres_ui[col_i].text = String(ev["nombre"]) if (mano_i == 0 or revelar) else "?"
	_b_plantar.visible = estado == "decision"
	_b_cambiar.visible = estado == "decision"
	_b_cambiar.disabled = cambio_usado or seleccion.count(true) == 0

## Cambia las cartas marcadas (hasta 2) por otras nuevas; solo una vez por ronda.
func cambiar() -> bool:
	if estado != "decision" or cambio_usado or seleccion.count(true) == 0:
		return false
	var mano_j: Array = manos[0]
	for i in seleccion.size():
		if seleccion[i]:
			mano_j[i] = _robar()
	cambio_usado = true
	for i in seleccion.size():
		seleccion[i] = false
	jugadas[0] = evaluar(mano_j)
	_pintar(false)
	_msg.text = "Cambiaste tus cartas: %s. ¿Te plantas?" % String((jugadas[0] as Dictionary)["nombre"])
	return true

## Los compañeros descartan hasta 2 cartas que no forman su jugada (sus pares/tercias y cartas altas se conservan); no con manos forzadas.
func _decision_companeros() -> void:
	if not manos_forzadas.is_empty():
		return
	for k in [1, 2]:
		var m: Array = manos[k]
		var cuenta := {}
		for c in m:
			cuenta[int(c[0])] = int(cuenta.get(int(c[0]), 0)) + 1
		var candidatos: Array = []
		for i in m.size():
			if int(cuenta[int(m[i][0])]) == 1:
				candidatos.append(i)
		candidatos.sort_custom(func(a, b): return int(m[a][0]) < int(m[b][0]))
		var descartes := mini(MAX_DESCARTES, candidatos.size())
		if evaluar(m)["categoria"] >= 2:
			descartes = 0
		elif m.size() == 3 and descartes > 1:
			descartes = 1
		for d in descartes:
			m[candidatos[d]] = _robar()

func plantarse() -> bool:
	if estado != "decision":
		return false
	_decision_companeros()
	jugadas = [evaluar(manos[0]), evaluar(manos[1]), evaluar(manos[2])]
	var mejor: Dictionary = jugadas[0]
	var empatados := 1
	var mejor_i := 0
	for k in [1, 2]:
		var c := comparar(jugadas[k], mejor)
		if c > 0:
			mejor = jugadas[k]
			mejor_i = k
			empatados = 1
		elif c == 0:
			empatados += 1
	if mejor_i == 0 and empatados == 1:
		rondas_ganadas += 1
		resultado_ronda = "ganaste"
		_msg.text = "🎉 ¡Ganaste la ronda con %s!" % jugadas[0]["nombre"]
	elif comparar(jugadas[0], mejor) == 0:
		resultado_ronda = "empate"
		_msg.text = "🤝 Empate con %s" % jugadas[0]["nombre"]
	else:
		resultado_ronda = "perdiste"
		_msg.text = "Esta ronda se la llevó %s con %s" % ["tu compañera" if mejor_i == 1 else "tu compañero", mejor["nombre"]]
	jugada_texto = String(mejor["nombre"])
	etq_mesa.text = "%s\n%s" % [jugada_texto, "(ganó la ronda)" if resultado_ronda == "ganaste" else ""]
	etq_mesa.visible = true
	_titulo.text = "🃏 Cartas Lince · Ronda %d de %d" % [ronda, rondas_total]
	_nombres_ui[1].text = "%s\n(tu mano)" % jugadas[0]["nombre"]
	estado = "revelando"
	_t = T_REVELADO
	_pintar(true)
	return true

func _terminar() -> void:
	estado = "fin"
	gano = rondas_ganadas >= 2
	var k := Horario.kardex_completar(Horario.kardex_global)
	var j = location.player
	if gano:
		partidas_ganadas += 1
		var pts := int(cfg["puntos"])
		k["puntos_lince"] = int(k["puntos_lince"]) + pts
		k["cartas_ganadas"] = int(k["cartas_ganadas"]) + 1
		GameUI.toast("🃏 ¡Ganaste la partida (%d de %d)! +%d Puntos Lince · te sientes relajado" % [rondas_ganadas, rondas_total, pts], 4.0)
		if j != null:
			j.frescura_restante = minf(j.frescura_restante + 60.0, 270.0)   # relajado: +10 % de velocidad un rato
	else:
		k["puntos_lince"] = int(k["puntos_lince"]) + 2
		GameUI.toast("🃏 Perdiste %d a %d: buena partida · +2 Puntos Lince" % [rondas_ganadas, rondas_total - rondas_ganadas], 3.5)
	Insignias.revisar()
	cerrar()

func cerrar() -> void:
	var estaba := activa or selector_abierto
	activa = false
	selector_abierto = false
	estado = ""
	_ui.visible = false
	_selector_ui.visible = false
	etq_mesa.visible = false
	if not estaba:
		return
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if asientos != null and asientos.sentado:
		asientos.levantar()

func _process(delta: float) -> void:
	# mesa solo en horario: compañeros visibles y asiento disponible
	var h := en_horario()
	for c in companeros:
		if is_instance_valid(c) and c.visible != h:
			c.visible = h
	if zona != null and is_instance_valid(zona) and not (asientos != null and asientos.sentado):
		zona.enabled = h
	if not activa:
		return
	_t -= delta
	if estado == "decision":
		_msg.text = _msg.text.rsplit(" (", true, 1)[0] + (" (%d s)" % maxi(ceili(_t), 0)) if _msg.text.ends_with(" s)") else _msg.text
		if _t <= 0.0:
			plantarse()
	elif estado == "revelando" and _t <= 0.0:
		if ronda >= rondas_total:
			_terminar()
		else:
			_repartir()

func _input(event: InputEvent) -> void:
	if (activa or selector_abierto) and event.is_action_pressed("ui_cancel"):
		cerrar()
		get_viewport().set_input_as_handled()
