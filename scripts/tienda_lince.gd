class_name TiendaLince
extends Node3D

## Stand universitario "Tienda Lince" (registro: campus_registro.json › tienda_lince) donde se canjean los Puntos Lince del Kardex
## ([E] Abrir Tienda Lince). Ítems de estilo (lentes, sudadera CUCEA, chamarra, mochilas) que se equipan en el avatar y se ven en 3.ª
## persona, y ítems funcionales: Termo Lince (café de 120 s y +5 Puntos Lince) y Pase Scooter Pro (+15 % de velocidad y aceleración).
## Lo comprado queda en `Profile.inventario` y se elige en la pestaña "Estilo" del celular Lince.

const CATALOGO := [
	{"id": "lentes_opticos", "nombre": "Lentes ópticos modernos", "desc": "Armazón azul delgado, cristal claro.", "costo": 15, "campo": "lentes", "valor": 1},
	{"id": "lentes_sol", "nombre": "Lentes de sol", "desc": "Cristal oscuro y armazón grueso.", "costo": 25, "campo": "lentes", "valor": 2},
	{"id": "hoodie", "nombre": "Sudadera CUCEA", "desc": "Hoodie con capucha, franja dorada y letrero CUCEA.", "costo": 40, "campo": "prenda", "valor": 1},
	{"id": "chamarra", "nombre": "Chamarra para lluvia", "desc": "Cuello alto y franjas reflejantes.", "costo": 30, "campo": "prenda", "valor": 2},
	{"id": "mochila_alpinista", "nombre": "Mochila alpinista", "desc": "Alta, con tapa y bolsas laterales.", "costo": 20, "campo": "mochila_estilo", "valor": 1},
	{"id": "mochila_mini", "nombre": "Mochila mini", "desc": "Compacta, con bolsillo frontal.", "costo": 20, "campo": "mochila_estilo", "valor": 2},
	{"id": "termo", "nombre": "Termo Lince reutilizable", "desc": "Tu café rinde 120 s y ganas +5 Puntos Lince por no usar vaso.", "costo": 35, "campo": "", "valor": 0},
	{"id": "pase_scooter", "nombre": "Pase Scooter Pro", "desc": "+15 % de velocidad máxima y aceleración en los scooters.", "costo": 50, "campo": "", "valor": 0},
]

var location: Location
var abierta := false
var zona: InteractionZone
var cuerpos: Array[StaticBody3D] = []
var _panel: PanelContainer
var _puntos_lbl: Label
var _lista: VBoxContainer
var _aviso: Label

func _ready() -> void:
	if not RegistroCampus.activo("tienda_lince"):
		set_process(false)
		set_process_input(false)
		return
	var cfg: Dictionary = RegistroCampus.tienda_lince()
	position = Vector3(float(cfg["x"]), 0.0, float(cfg["z"]))
	rotation_degrees.y = float(cfg["yaw"])
	_construir_stand()
	_construir_ui()

static func item(id: String) -> Dictionary:
	for it in CATALOGO:
		if it["id"] == id:
			return it
	return {}

static func puntos() -> int:
	return int(Horario.kardex_completar(Horario.kardex_global)["puntos_lince"])

## ¿El jugador tiene disponible ese valor de estilo? (0 siempre es gratis: playera, sin lentes, mochila clásica)
static func disponible(campo: String, valor: int) -> bool:
	if valor == 0:
		return true
	for it in CATALOGO:
		if it["campo"] == campo and int(it["valor"]) == valor:
			return Profile.tiene(String(it["id"]))
	return false

## Canjea un ítem: descuenta los Puntos Lince, lo agrega al inventario y (si es de estilo) lo equipa al instante. Devuelve false si no alcanza o ya lo tienes.
func comprar(id: String) -> bool:
	var it := item(id)
	if it.is_empty() or Profile.tiene(id):
		return false
	var k := Horario.kardex_completar(Horario.kardex_global)
	if int(k["puntos_lince"]) < int(it["costo"]):
		_aviso.text = "Te faltan %d Puntos Lince para %s." % [int(it["costo"]) - int(k["puntos_lince"]), it["nombre"]]
		return false
	k["puntos_lince"] = int(k["puntos_lince"]) - int(it["costo"])
	Profile.agregar(id)
	if String(it["campo"]) != "":
		Profile.apariencia[it["campo"]] = int(it["valor"])
	var j = location.player if location != null else null
	if j != null:
		j.refrescar_avatar()
	GameUI.toast("🛍 ¡Canjeaste %s! (−%d Puntos Lince)" % [it["nombre"], it["costo"]], 3.0)
	if _panel != null:
		_refrescar()
		_aviso.text = "¡Listo! %s" % ("Equipado en tu avatar (V: tercera persona)." if String(it["campo"]) != "" else "Ya funciona.")
	return true

# ---------------------------------------------------------------- stand 3D

func _caja(nombre: String, pos: Vector3, size: Vector3, color: Color, colision := false, emision := 0.0) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = nombre
	cuerpo.position = pos
	add_child(cuerpo)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	if emision > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emision
	mi.material_override = mat
	cuerpo.add_child(mi)
	if colision:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cuerpo.add_child(cs)
		cuerpos.append(cuerpo)
	else:
		cuerpo.collision_layer = 0
	return cuerpo

func _rotulo(texto: String, pos: Vector3, tam: int, px: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = texto
	l.font_size = tam
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 3
	l.position = pos
	add_child(l)

func _construir_stand() -> void:
	var turquesa := Color(0.08, 0.5, 0.52)
	var naranja := Color(0.95, 0.55, 0.12)
	# mostrador, fondo con estantes y laterales (con colisión), toldo a rayas
	_caja("Mostrador", Vector3(0, 0.55, 0.9), Vector3(3.4, 1.1, 0.9), turquesa.lightened(0.15), true)
	_caja("MostradorTapa", Vector3(0, 1.12, 0.9), Vector3(3.5, 0.06, 1.0), Color(0.95, 0.93, 0.88))
	_caja("FondoTienda", Vector3(0, 1.4, -0.9), Vector3(3.6, 2.8, 0.12), turquesa, true)
	for lado in [-1.0, 1.0]:
		_caja("LateralTienda", Vector3(lado * 1.75, 1.2, 0.0), Vector3(0.1, 2.4, 1.8), turquesa.darkened(0.1), true)
	for k in 6:
		_caja("ToldoRayas", Vector3(-1.5 + k * 0.6, 2.55, 0.35), Vector3(0.6, 0.06, 2.1), naranja if k % 2 == 0 else Color(0.97, 0.97, 0.95))
	_caja("LetreroTienda", Vector3(0, 2.4, 1.38), Vector3(3.2, 0.5, 0.06), Color(0.05, 0.2, 0.22), false, 0.0)
	_rotulo("TIENDA LINCE", Vector3(0, 2.4, 1.42), 110, 0.0055, Color(1.0, 0.85, 0.35))
	# emblema del lince (rombo naranja) y estantes con artículos
	var emb := _caja("EmblemaLince", Vector3(0, 1.75, -0.82), Vector3(0.6, 0.6, 0.04), naranja, false, 0.6)
	emb.rotation_degrees.z = 45.0
	_rotulo("LINCE", Vector3(0, 1.75, -0.78), 50, 0.005, Color.WHITE)
	for y in [1.2, 2.0]:
		_caja("Estante", Vector3(0, y, -0.7), Vector3(3.2, 0.05, 0.35), Color(0.85, 0.8, 0.7))
	var cols := [Color(0.15, 0.25, 0.6), Color(0.6, 0.15, 0.25), Color(0.2, 0.55, 0.35), Color(0.9, 0.7, 0.15)]
	for k in 6:   # sudaderas dobladas
		_caja("Sudadera", Vector3(-1.4 + k * 0.5, 1.33, -0.68), Vector3(0.38, 0.14, 0.28), cols[k % cols.size()])
	for k in 5:   # termos
		var t := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.05
		cm.height = 0.28
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.1, 0.6, 0.62) if k % 2 == 0 else naranja
		cm.material = mat
		t.mesh = cm
		t.position = Vector3(-1.2 + k * 0.6, 2.17, -0.68)
		add_child(t)
	_rotulo("Canjea tus Puntos Lince", Vector3(0, 1.13 + 0.12, 1.42), 36, 0.004, Color(0.2, 0.2, 0.25))
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.3, 0.6)
	l.light_color = Color(1.0, 0.92, 0.75)
	l.light_energy = 0.0
	l.omni_range = 6.0
	l.shadow_enabled = false
	l.visible = false
	l.name = "LuzTienda"
	add_child(l)
	zona = InteractionZone.new()
	zona.name = "ZonaTiendaLince"
	zona.prompt_text = "Abrir Tienda Lince"
	zona.zone_size = Vector3(3.8, 2.2, 3.0)
	zona.position = Vector3(0, 1.0, 2.6)
	add_child(zona)
	zona.interacted.connect(func(_p): abrir())

func _process(_delta: float) -> void:   # de noche se enciende la luz del stand
	var noche: bool = location != null and location.ciclo != null and location.ciclo.luz_artificial > 0.3
	var luz := get_node("LuzTienda") as OmniLight3D
	if luz.visible != noche:
		luz.visible = noche
		luz.light_energy = 1.6 if noche else 0.0

# ---------------------------------------------------------------- UI

func _construir_ui() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 42
	add_child(cl)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(centro)
	_panel = PanelContainer.new()
	var sb := UiStyle.panel()
	sb.bg_color = Color(0.04, 0.12, 0.14, 0.96)
	sb.border_color = Color(0.95, 0.6, 0.15)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.visible = false
	centro.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_panel.add_child(vb)
	vb.add_child(UiStyle.label("🛍 TIENDA LINCE", 26, Color(1.0, 0.85, 0.35)))
	_puntos_lbl = UiStyle.label("", 20, Color(0.6, 0.95, 0.95))
	vb.add_child(_puntos_lbl)
	var sc := UiStyle.scroll(250.0, 600.0)
	vb.add_child(sc)
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 6)
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_lista)
	_aviso = UiStyle.label("", 15, Color(1.0, 0.9, 0.6))
	vb.add_child(_aviso)
	var b := UiStyle.button("Cerrar (E / Esc)", 200)
	b.pressed.connect(cerrar)
	vb.add_child(b)

func _refrescar() -> void:
	for h in _lista.get_children():
		h.queue_free()
	_puntos_lbl.text = "Tus Puntos Lince: %d" % puntos()
	for it in CATALOGO:
		var fila := HBoxContainer.new()
		fila.name = "Fila_" + String(it["id"])
		fila.add_theme_constant_override("separation", 10)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UiStyle.label(String(it["nombre"]), 17, Color.WHITE))
		var d := UiStyle.label(String(it["desc"]), 12, Color(1, 1, 1, 0.65))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(380, 0)
		v.add_child(d)
		fila.add_child(v)
		var b := UiStyle.button("", 150)
		b.name = "Comprar_" + String(it["id"])
		b.add_theme_font_size_override("font_size", 16)
		if Profile.tiene(String(it["id"])):
			b.text = "✔ Tuyo"
			b.disabled = true
		else:
			b.text = "%d pts" % int(it["costo"])
			b.disabled = puntos() < int(it["costo"])
			b.pressed.connect(comprar.bind(String(it["id"])))
		fila.add_child(b)
		_lista.add_child(fila)

func abrir() -> void:
	if abierta or GameUI.input_locked:
		return
	abierta = true
	_aviso.text = "Ganas Puntos Lince reciclando, en la feria, estudiando, ensayando y con encargos."
	_refrescar()
	_panel.visible = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func cerrar() -> void:
	if not abierta:
		return
	abierta = false
	_panel.visible = false
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if abierta and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
		cerrar()
		get_viewport().set_input_as_handled()
