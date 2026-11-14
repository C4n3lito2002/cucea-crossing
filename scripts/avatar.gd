class_name Avatar
extends Node3D

## Personaje del jugador: figura low-poly hecha con primitivas, personalizable y ANIMADA (caminar/correr/saltar con
## piernas de dos segmentos y brazos). Placeholder hasta tener el modelo final de MPFB2/Blender.
## El frente es -Z; el origen está en los pies. Parámetros en un Dictionary (ver Profile).

const PIEL := [Color(0.98, 0.84, 0.72), Color(0.92, 0.74, 0.58), Color(0.80, 0.60, 0.43), Color(0.66, 0.46, 0.32), Color(0.5, 0.33, 0.22), Color(0.34, 0.22, 0.15)]
const PELO := [Color(0.08, 0.07, 0.07), Color(0.28, 0.17, 0.1), Color(0.5, 0.32, 0.15), Color(0.85, 0.7, 0.35), Color(0.62, 0.62, 0.64), Color(0.7, 0.18, 0.12)]
const CAMISA := [Color(0.9, 0.9, 0.92), Color(0.15, 0.2, 0.35), Color(0.75, 0.15, 0.15), Color(0.2, 0.55, 0.3), Color(0.95, 0.75, 0.15), Color(0.5, 0.25, 0.6), Color(0.2, 0.6, 0.8), Color(0.1, 0.1, 0.12)]
const PANTALON := [Color(0.18, 0.22, 0.4), Color(0.1, 0.1, 0.12), Color(0.45, 0.4, 0.3), Color(0.35, 0.35, 0.38), Color(0.55, 0.35, 0.2), Color(0.8, 0.8, 0.82)]
const MOCHILA := [Color(0.95, 0.5, 0.15), Color(0.1, 0.1, 0.12), Color(0.2, 0.35, 0.7), Color(0.7, 0.15, 0.2), Color(0.2, 0.55, 0.35), Color(0.55, 0.55, 0.58)]
const ESTILOS_PELO := ["Corto", "Largo", "Rizado", "Calvo", "Cola de caballo (mujer)", "Media melena con fleco (mujer)"]
const COMPLEXIONES := ["Delgada", "Media", "Robusta"]
const ESTATURAS := ["Baja", "Media", "Alta"]
const LENTES := ["Sin lentes", "Anteojos", "Lentes oscuros"]

const MUSLO := 0.41
const PANTORRILLA := 0.41
const CADERA_Y := 0.82
const HOMBRO_Y := 1.42

signal paso(corriendo: bool)

var _cuerpo: Node3D
var _pierna: Array[Node3D] = []   # [izquierda, derecha] (cadera)
var _rodilla: Array[Node3D] = []
var _brazo: Array[Node3D] = []    # (hombro)
var _codo: Array[Node3D] = []
var _fase := 0.0
var _vel_anim := 0.0   # 0 quieto .. 1 corriendo (suavizado)

static func color_mochila(app: Dictionary) -> Color:
	return MOCHILA[clampi(int(app.get("mochila", 0)), 0, MOCHILA.size() - 1)]

func build(app: Dictionary) -> void:
	_mochila = null
	_paraguas = null
	_violin = null
	_arco_jugador = null
	for c in get_children():
		remove_child(c)   # se quitan al instante (queue_free solo los dejaría hasta el final del cuadro y find_child encontraría los viejos)
		c.queue_free()
	_pierna.clear()
	_rodilla.clear()
	_brazo.clear()
	_codo.clear()
	var piel: Color = PIEL[clampi(int(app.get("piel", 1)), 0, PIEL.size() - 1)]
	var pelo: Color = PELO[clampi(int(app.get("pelo_color", 1)), 0, PELO.size() - 1)]
	var camisa: Color = CAMISA[clampi(int(app.get("camisa", 1)), 0, CAMISA.size() - 1)]
	var pantalon: Color = PANTALON[clampi(int(app.get("pantalon", 0)), 0, PANTALON.size() - 1)]
	var sw: float = [0.9, 1.0, 1.15][clampi(int(app.get("complexion", 1)), 0, 2)]
	var sh: float = [0.94, 1.0, 1.06][clampi(int(app.get("estatura", 1)), 0, 2)]
	scale = Vector3(sw, sh, sw)
	_cuerpo = Node3D.new()
	_cuerpo.name = "Cuerpo"
	add_child(_cuerpo)

	# Piernas de dos segmentos (cadera -> rodilla -> pie)
	for lado in [-1.0, 1.0]:
		var cadera := Node3D.new()
		cadera.position = Vector3(lado * 0.11, CADERA_Y, 0.0)
		_cuerpo.add_child(cadera)
		_caja(cadera, Vector3(0.17, MUSLO, 0.2), Vector3(0.0, -MUSLO / 2.0, 0.0), pantalon)
		var rodilla := Node3D.new()
		rodilla.position = Vector3(0.0, -MUSLO, 0.0)
		cadera.add_child(rodilla)
		_caja(rodilla, Vector3(0.16, PANTORRILLA - 0.04, 0.19), Vector3(0.0, -(PANTORRILLA - 0.04) / 2.0, 0.0), pantalon)
		_caja(rodilla, Vector3(0.19, 0.08, 0.3), Vector3(0.0, -PANTORRILLA + 0.04, -0.03), Color(0.1, 0.1, 0.1))
		_pierna.append(cadera)
		_rodilla.append(rodilla)
	# Torso y prenda superior: 0 playera casual, 1 sudadera (hoodie) CUCEA, 2 chamarra para lluvia
	var prenda := clampi(int(app.get("prenda", 0)), 0, 2)
	var ropa := Node3D.new()
	ropa.name = ["Playera", "Hoodie", "Chamarra"][prenda]
	_cuerpo.add_child(ropa)
	if prenda == 0:
		_caja(ropa, Vector3(0.5, 0.62, 0.3), Vector3(0.0, 1.13, 0.0), camisa)
	elif prenda == 1:
		_caja(ropa, Vector3(0.54, 0.66, 0.34), Vector3(0.0, 1.12, 0.0), camisa)
		_caja(ropa, Vector3(0.36, 0.16, 0.16), Vector3(0.0, 1.5, 0.14), camisa.darkened(0.12))              # capucha
		_caja(ropa, Vector3(0.34, 0.14, 0.02), Vector3(0.0, 0.93, -0.18), camisa.darkened(0.15))            # bolsillo canguro
		for lado in [-1.0, 1.0]:
			_caja(ropa, Vector3(0.012, 0.12, 0.01), Vector3(lado * 0.05, 1.4, -0.175), Color(0.95, 0.95, 0.92))   # cordones
		_caja(ropa, Vector3(0.4, 0.035, 0.006), Vector3(0.0, 1.07, -0.172), Color(0.95, 0.72, 0.15))       # franja dorada (Lince)
		var et := Label3D.new()
		et.name = "LetreroCUCEA"
		et.text = "CUCEA"
		et.font_size = 64
		et.pixel_size = 0.0016
		et.modulate = Color(1, 1, 1)
		et.outline_size = 3
		et.outline_modulate = camisa.darkened(0.5)
		et.position = Vector3(0.0, 1.2, -0.177)
		et.rotation_degrees.y = 180.0
		ropa.add_child(et)
	else:
		_caja(ropa, Vector3(0.54, 0.66, 0.34), Vector3(0.0, 1.12, 0.0), camisa.lightened(0.1))
		_caja(ropa, Vector3(0.32, 0.12, 0.24), Vector3(0.0, 1.47, 0.02), camisa.darkened(0.1))              # cuello alto
		for yy in [0.95, 1.22]:
			_caja(ropa, Vector3(0.56, 0.04, 0.36), Vector3(0.0, yy, 0.0), Color(0.92, 0.95, 0.6))           # franjas reflejantes
		_caja(ropa, Vector3(0.015, 0.6, 0.01), Vector3(0.0, 1.12, -0.175), Color(0.2, 0.2, 0.22))           # cierre
	# Brazos (hombro -> codo): manga en color de camisa, antebrazo en piel
	for lado in [-1.0, 1.0]:
		var hombro := Node3D.new()
		hombro.position = Vector3(lado * 0.31, HOMBRO_Y, 0.0)
		_cuerpo.add_child(hombro)
		_caja(hombro, Vector3(0.12, 0.3, 0.14), Vector3(0.0, -0.15, 0.0), camisa.lightened(0.1) if prenda == 2 else camisa)
		var codo := Node3D.new()
		codo.position = Vector3(0.0, -0.3, 0.0)
		hombro.add_child(codo)
		_caja(codo, Vector3(0.11, 0.3, 0.13), Vector3(0.0, -0.15, 0.0), piel)
		_brazo.append(hombro)
		_codo.append(codo)
	# Cuello y cabeza
	_cilindro(_cuerpo, 0.06, 0.1, Vector3(0.0, 1.47, 0.0), piel)
	_esfera(_cuerpo, 0.15, Vector3(0.0, 1.63, 0.0), piel)
	for lado in [-1.0, 1.0]:
		_esfera(_cuerpo, 0.02, Vector3(lado * 0.055, 1.65, -0.14), Color(0.05, 0.05, 0.05))
	_caja(_cuerpo, Vector3(0.05, 0.02, 0.02), Vector3(0.0, 1.57, -0.15), Color(0.6, 0.3, 0.3))
	_lentes(int(_a_int(app.get("lentes", 0))))
	_pelo(int(app.get("pelo_estilo", 0)), pelo)

# ---------------------------------------------------------------- animación

## Anima la caminata. `vel` es la velocidad horizontal en m/s (0 = quieto); `corriendo` y `en_suelo` ajustan el estilo.
## Pose sentada (muslos al frente y piernas colgando, brazos sobre las piernas); `animar` la mantiene mientras `sentado`.
var sentado := false
## De pie sobre un scooter: piernas casi juntas y brazos al manubrio (sin caminar ni pasos).
var en_scooter := false

func _pose_scooter() -> void:
	_pierna[0].rotation.x = 0.12
	_pierna[1].rotation.x = -0.16
	_rodilla[0].rotation.x = -0.1
	_rodilla[1].rotation.x = -0.15
	for i in 2:
		_brazo[i].rotation.x = 1.15
		_codo[i].rotation.x = 0.25
	_cuerpo.position.y = 0.0
	_cuerpo.rotation.y = 0.0

func _pose_violin() -> void:
	if _violin == null:
		_violin = Node3D.new()
		_violin.name = "Violin"
		_cuerpo.add_child(_violin)
		_caja(_violin, Vector3(0.14, 0.06, 0.34), Vector3(-0.18, 1.42, -0.24), Color(0.62, 0.3, 0.1))
		_caja(_violin, Vector3(0.04, 0.04, 0.3), Vector3(-0.2, 1.42, -0.5), Color(0.15, 0.1, 0.08))   # mástil
		_arco_jugador = MeshInstance3D.new()
		_arco_jugador.name = "ArcoViolin"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 0.02, 0.025)
		bm.material = _material(Color(0.85, 0.75, 0.55))
		_arco_jugador.mesh = bm
		_arco_jugador.position = Vector3(0, -0.5, 0)
		_brazo[1].add_child(_arco_jugador)
	_violin.visible = true
	_arco_jugador.visible = true
	_brazo[0].rotation = Vector3(1.4, 0.0, 0.3)
	_codo[0].rotation.x = 0.6
	_brazo[1].rotation = Vector3(1.2, 0.0, sin(arco_fase) * 0.4 * arco_energia)
	_codo[1].rotation.x = 0.7

func _pose_sentado() -> void:
	for i in 2:
		_pierna[i].rotation.x = 1.45
		_rodilla[i].rotation.x = -1.45
		_brazo[i].rotation.x = -0.55
		_codo[i].rotation.x = 0.9
	_cuerpo.position.y = 0.0
	_cuerpo.rotation.y = 0.0

## Posa para una foto (mano en alto saludando, la otra en la cintura); el cuerpo respira un poco.
var posando := false
## Tocando el violín sentado (ensayo con la orquesta): brazo izquierdo al mástil, brazo derecho con el arco (`arco_fase`/`arco_energia` los fija el ensayo).
var tocando_violin := false
var arco_fase := 0.0
var arco_energia := 0.0
var _violin: Node3D
var _arco_jugador: MeshInstance3D
## Paraguas abierto sobre el jugador (lluvia al aire libre): lo sostiene el brazo derecho.
var paraguas_activo := false
var _paraguas: Node3D
var _mochila: Node3D
var _t_pose := 0.0

func _pose_posar(delta: float) -> void:
	_t_pose += delta
	for i in 2:
		_pierna[i].rotation.x = 0.04 * (1.0 if i == 0 else -1.0)
		_rodilla[i].rotation.x = 0.0
	_brazo[1].rotation.x = -2.75 + sin(_t_pose * 6.0) * 0.12   # saluda con la mano derecha
	_brazo[1].rotation.z = -0.25
	_codo[1].rotation.x = -0.35 + sin(_t_pose * 6.0) * 0.25
	_brazo[0].rotation.x = 0.0
	_brazo[0].rotation.z = 0.5       # mano izquierda en la cintura
	_codo[0].rotation.x = 1.1
	_cuerpo.position.y = 0.0
	_cuerpo.rotation.y = 0.0

## Mochila estilizada (cuerpo, bolsillo frontal, correas y franja reflejante) en el color elegido en el creador de personaje.
func poner_mochila(app: Dictionary) -> Node3D:
	if _mochila != null or _cuerpo == null:
		return _mochila
	var col := color_mochila(app)
	var estilo := clampi(int(app.get("mochila_estilo", 0)), 0, 2)
	_mochila = Node3D.new()
	_mochila.name = "MochilaEspalda"
	_cuerpo.add_child(_mochila)
	match estilo:
		1:   # alpinista: alta, con tapa y bolsas laterales
			_caja(_mochila, Vector3(0.42, 0.66, 0.22), Vector3(0.0, 1.2, 0.26), col)
			_caja(_mochila, Vector3(0.38, 0.12, 0.26), Vector3(0.0, 1.55, 0.26), col.darkened(0.25))
			for lado in [-1.0, 1.0]:
				_caja(_mochila, Vector3(0.08, 0.3, 0.16), Vector3(lado * 0.25, 1.05, 0.26), col.lightened(0.12))
			_caja(_mochila, Vector3(0.3, 0.2, 0.06), Vector3(0.0, 1.0, 0.39), col.darkened(0.2))
		2:   # mini: compacta, con bolsillo y franja
			_caja(_mochila, Vector3(0.34, 0.36, 0.16), Vector3(0.0, 1.2, 0.23), col)
			_caja(_mochila, Vector3(0.26, 0.14, 0.05), Vector3(0.0, 1.12, 0.33), col.lightened(0.2))
		_:   # clásica
			_caja(_mochila, Vector3(0.42, 0.52, 0.2), Vector3(0.0, 1.16, 0.25), col)
			_caja(_mochila, Vector3(0.3, 0.2, 0.08), Vector3(0.0, 1.0, 0.37), col.darkened(0.25))
			_caja(_mochila, Vector3(0.36, 0.05, 0.02), Vector3(0.0, 1.24, 0.36), Color(0.95, 0.95, 0.7))
	for lado in [-1.0, 1.0]:
		_caja(_mochila, Vector3(0.06, 0.5, 0.04), Vector3(lado * 0.15, 1.18, -0.17), col.darkened(0.4))
	if Profile.tiene("termo"):   # Termo Lince en el bolsillo lateral
		var t := Node3D.new()
		t.name = "TermoLince"
		_mochila.add_child(t)
		_cilindro(t, 0.045, 0.28, Vector3(-0.27, 1.02, 0.28), Color(0.1, 0.6, 0.62))
		_cilindro(t, 0.05, 0.05, Vector3(-0.27, 1.18, 0.28), Color(0.95, 0.7, 0.15))
	return _mochila

## Paraguas: mango, varilla y copa plana de color; se muestra con `paraguas_activo`.
func _construir_paraguas() -> void:
	_paraguas = Node3D.new()
	_paraguas.name = "Paraguas"
	_cuerpo.add_child(_paraguas)
	_cilindro(_paraguas, 0.015, 1.15, Vector3(0.38, 1.55, -0.18), Color(0.2, 0.2, 0.22))
	var copa := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.62
	sm.height = 0.5
	sm.radial_segments = 14
	sm.rings = 6
	copa.mesh = sm
	copa.material_override = _material(Color(0.12, 0.22, 0.55))
	copa.position = Vector3(0.38, 2.1, -0.18)
	copa.scale = Vector3(1.0, 0.55, 1.0)
	_paraguas.add_child(copa)
	_paraguas.visible = false

func animar(delta: float, vel: float, en_suelo: bool, corriendo: bool) -> void:
	if _pierna.size() < 2:
		return
	if _paraguas == null and _cuerpo != null:
		_construir_paraguas()
	var con_paraguas := paraguas_activo and not sentado and not en_scooter and not posando
	if _paraguas != null:
		_paraguas.visible = con_paraguas
	if posando:
		_pose_posar(delta)
		return
	if sentado:
		_pose_sentado()
		if tocando_violin:
			_pose_violin()
		elif _violin != null:
			_violin.visible = false
			_arco_jugador.visible = false
		return
	if en_scooter:
		_pose_scooter()
		return
	var objetivo := clampf(vel / 7.5, 0.0, 1.0) if en_suelo else 0.0
	_vel_anim = lerpf(_vel_anim, objetivo, clampf(delta * 10.0, 0.0, 1.0))
	if en_suelo and vel > 0.2:
		var prev := _fase
		_fase += delta * (5.0 + vel * 0.9)
		# cada pie toca el suelo cuando la cadera llega al máximo adelante (fase = π/2 + nπ)
		if floori((prev - PI / 2.0) / PI) != floori((_fase - PI / 2.0) / PI):
			paso.emit(corriendo)
	var amp: float = lerpf(0.0, 0.9 if corriendo else 0.62, _vel_anim)
	var rodilla_max: float = lerpf(0.0, 1.5 if corriendo else 0.95, _vel_anim)
	for i in 2:
		var signo := 1.0 if i == 0 else -1.0
		var ang := sin(_fase) * amp * signo
		var flex := maxf(0.0, cos(_fase) * signo) * rodilla_max
		if not en_suelo:   # en el aire: una pierna adelante y otra atrás, rodillas dobladas
			ang = 0.5 * signo
			flex = 0.7 if i == 0 else 0.2
		_pierna[i].rotation.x = ang
		_rodilla[i].rotation.x = -flex
		_brazo[i].rotation.x = -ang * 0.85
		_codo[i].rotation.x = 0.05 + (0.3 + (0.6 if corriendo else 0.2)) * _vel_anim
	_cuerpo.position.y = absf(sin(_fase)) * 0.035 * _vel_anim
	_cuerpo.rotation.y = sin(_fase) * 0.06 * _vel_anim
	_brazo[1].rotation.z = 0.0
	_brazo[0].rotation.z = 0.0
	if con_paraguas:   # el brazo derecho sostiene el paraguas al frente
		_brazo[1].rotation.x = 0.55
		_codo[1].rotation.x = 0.9

# ---------------------------------------------------------------- accesorios

func _a_int(v: Variant) -> int:
	if typeof(v) == TYPE_BOOL:
		return 2 if v else 0
	return int(v)

func _lentes(tipo: int) -> void:
	if tipo <= 0:
		return
	var g := Node3D.new()
	g.name = "LentesSol" if tipo == 2 else "LentesOpticos"
	_cuerpo.add_child(g)
	var marco := Color(0.1, 0.1, 0.12) if tipo == 2 else Color(0.15, 0.25, 0.45)
	for lado in [-1.0, 1.0]:
		if tipo == 2:   # lentes oscuros: cristal opaco y grueso
			_caja(g, Vector3(0.095, 0.065, 0.014), Vector3(lado * 0.058, 1.655, -0.153), Color(0.03, 0.03, 0.04))
		else:           # anteojos: marco fino y cristal transparente
			var vidrio := Color(0.75, 0.88, 1.0, 0.3)
			var m := _caja(g, Vector3(0.085, 0.06, 0.006), Vector3(lado * 0.056, 1.655, -0.153), vidrio)
			(m.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_caja(g, Vector3(0.09, 0.008, 0.012), Vector3(lado * 0.056, 1.688, -0.153), marco)
			_caja(g, Vector3(0.09, 0.008, 0.012), Vector3(lado * 0.056, 1.622, -0.153), marco)
			_caja(g, Vector3(0.008, 0.06, 0.012), Vector3(lado * 0.0985, 1.655, -0.153), marco)
			_caja(g, Vector3(0.008, 0.06, 0.012), Vector3(lado * 0.0135, 1.655, -0.153), marco)
		_caja(g, Vector3(0.012, 0.012, 0.15), Vector3(lado * 0.104, 1.665, -0.085), marco)   # patilla hacia la oreja
	_caja(g, Vector3(0.03, 0.01, 0.012), Vector3(0.0, 1.668, -0.153), marco)                # puente

func _pelo(estilo: int, color: Color) -> void:
	match estilo:
		0:  # corto
			_esfera(_cuerpo, 0.158, Vector3(0.0, 1.69, 0.01), color, Vector3(1.0, 0.62, 1.0))
		1:  # largo
			_esfera(_cuerpo, 0.16, Vector3(0.0, 1.69, 0.01), color, Vector3(1.0, 0.65, 1.0))
			_caja(_cuerpo, Vector3(0.32, 0.42, 0.1), Vector3(0.0, 1.5, 0.12), color)
		2:  # rizado
			for p in [Vector3(0, 1.78, 0), Vector3(-0.1, 1.74, 0.02), Vector3(0.1, 1.74, 0.02), Vector3(0, 1.72, 0.09), Vector3(-0.08, 1.72, -0.07), Vector3(0.08, 1.72, -0.07)]:
				_esfera(_cuerpo, 0.085, p, color)
		4:  # cola de caballo (mujer): casquete, liga y cola que cuelga
			_esfera(_cuerpo, 0.16, Vector3(0.0, 1.69, 0.01), color, Vector3(1.0, 0.66, 1.0))
			_esfera(_cuerpo, 0.05, Vector3(0.0, 1.66, 0.165), color)
			_caja(_cuerpo, Vector3(0.015, 0.02, 0.06), Vector3(0.0, 1.66, 0.16), Color(0.85, 0.2, 0.3))
			_caja(_cuerpo, Vector3(0.07, 0.34, 0.07), Vector3(0.0, 1.47, 0.2), color)
		5:  # media melena con fleco (mujer)
			_esfera(_cuerpo, 0.165, Vector3(0.0, 1.68, 0.01), color, Vector3(1.0, 0.7, 1.0))
			_caja(_cuerpo, Vector3(0.3, 0.05, 0.05), Vector3(0.0, 1.745, -0.115), color)   # fleco
			for lado in [-1.0, 1.0]:
				_caja(_cuerpo, Vector3(0.06, 0.24, 0.3), Vector3(lado * 0.15, 1.58, 0.0), color)
			_caja(_cuerpo, Vector3(0.32, 0.22, 0.08), Vector3(0.0, 1.58, 0.15), color)
		_:  # calvo
			pass

# ---------------------------------------------------------------- primitivas

func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m

func _caja(padre: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _material(color)
	mi.position = pos
	padre.add_child(mi)
	return mi

func _esfera(padre: Node3D, radio: float, pos: Vector3, color: Color, escala := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radio
	sm.height = radio * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = _material(color)
	mi.position = pos
	mi.scale = escala
	padre.add_child(mi)

func _cilindro(padre: Node3D, radio: float, alto: float, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radio
	cm.bottom_radius = radio
	cm.height = alto
	mi.mesh = cm
	mi.material_override = _material(color)
	mi.position = pos
	padre.add_child(mi)
