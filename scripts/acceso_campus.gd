class_name AccesoCampus
extends InteriorBase

## Acceso principal (andador techado, 5 m al norte del pórtico): fila de 6 torniquetes estilizados con barrera cerrada, lector luminoso (azul en
## espera, verde y "bip" agudo al pasar) y una caseta de vigilancia de vidrio con guardia y luz cálida. El jugador NO puede pasar caminando: la barrera
## solo se abre con su Credencial Digital de la app Lince (celular `O` › pestaña «Credencial», o `[E]`/`C` frente al lector). Los estudiantes NPC que
## entran o salen sí abren los torniquetes (visualmente) y cuentan. Dos muros de reja encierran la fila para que no se pueda rodear.

const SEPARACION := 1.3

## desplazamientos (x local) de los pasos y de los pedestales; se calculan con la cantidad de pasos del registro
var n_pasos := 6
var PASOS: Array[float] = []
var PED_IZQ: Array[float] = []
var PED_DER: Array[float] = []

var location: Location
var centro := Vector3.ZERO     # RegistroCampus.torniquetes()
var estudiantes: Estudiantes
var pases_jugador := 0
var pases_estudiantes := 0
var ultimo_paso := -1
var escaneos := 0              # credenciales aceptadas
var salidas_libres := 0        # cuadros en que el sensor de salida abrió una barrera para el jugador
var intentos_bloqueados := 0   # veces que el jugador chocó con una barrera cerrada
var zonas_lector: Array[InteractionZone] = []
var barreras: Array[StaticBody3D] = []
var segundos_abierto := 6.0
var _lectores: Array[StandardMaterial3D] = []
var _barras: Array[Node3D] = []
var _bips: Array[AudioStreamPlayer3D] = []
var _t_luz: Array[float] = []
var _t_jugador: Array[float] = []   # > 0: la barrera está abierta para el jugador (escaneó su credencial)
var _previo: Dictionary = {}     # id de objeto -> z anterior
var _z_jugador := 1.0e9
var _t_aviso := 0.0

## Desplazamientos (x local) del centro de cada paso, según el registro (6 pasos separados 1.3 m).
static func pasos_offsets() -> Array[float]:
	var cfg: Dictionary = RegistroCampus.acceso()
	var n := int(cfg["pasos"])
	var sep := float(cfg["separacion"])
	var res: Array[float] = []
	for i in n:
		res.append((float(i) + 0.5 - float(n) / 2.0) * sep)
	return res

func _ready() -> void:
	var cfg: Dictionary = RegistroCampus.acceso()
	n_pasos = int(cfg["pasos"])
	segundos_abierto = float(cfg["segundos_abierto"])
	centro = RegistroCampus.torniquetes()
	position = centro
	_rng.seed = 31
	if not InputMap.has_action("credencial"):
		InputMap.add_action("credencial")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_C
		InputMap.action_add_event("credencial", ev)
	var sep := float(cfg["separacion"])
	var ped_x: Array[float] = []
	for k in n_pasos + 1:
		ped_x.append((float(k) - float(n_pasos) / 2.0) * sep)
	for i in n_pasos:
		PASOS.append((ped_x[i] + ped_x[i + 1]) / 2.0)
		PED_IZQ.append(ped_x[i])
		PED_DER.append(ped_x[i + 1])
		_t_luz.append(0.0)
		_t_jugador.append(0.0)
	var acero := Color(0.58, 0.61, 0.66)
	var ancho_fila: float = ped_x[n_pasos] - ped_x[0]
	# plaza de acceso (adoquín) bajo la fila
	_caja("PlazaAcceso", Vector3(0, 0.03, 0.4), Vector3(ancho_fila + 0.8, 0.05, 7.0), Color(0.5, 0.45, 0.42), false, 0.0, 0.8)
	# pedestales a los lados de cada paso (caben 1.1 m libres)
	for px in ped_x:
		_caja("Pedestal", Vector3(px, 0.52, 0), Vector3(0.2, 1.04, 0.9), acero, true, 0.0, 0.35)
		_caja("PedestalTapa", Vector3(px, 1.06, 0), Vector3(0.24, 0.04, 0.95), Color(0.15, 0.17, 0.2), false)
	for i in n_pasos:
		var cx: float = PASOS[i]
		var ped_i: float = PED_IZQ[i]
		var ped_d: float = PED_DER[i]
		# lector luminoso en el pedestal de la izquierda del paso, y tira LED vertical
		var lector := _caja("Lector%d" % i, Vector3(ped_i, 1.12, 0.1), Vector3(0.16, 0.05, 0.22), Color(0.2, 0.5, 1.0), false, 1.6)
		_lectores.append(((lector as MeshInstance3D).material_override as StandardMaterial3D))
		var tira := _caja("TiraLED%d" % i, Vector3(ped_i + 0.12, 0.62, 0.0), Vector3(0.02, 0.8, 0.5), Color(0.2, 0.5, 1.0), false, 1.4)
		_lectores.append(((tira as MeshInstance3D).material_override as StandardMaterial3D))
		# barrera: barra que pivota en el pedestal izquierdo y sube al pasar (con la credencial)
		var pivote := Node3D.new()
		pivote.name = "Barrera%d" % i
		pivote.position = Vector3(ped_i + 0.11, 0.92, 0.0)
		add_child(pivote)
		var barra := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(ped_d - ped_i - 0.25, 0.05, 0.05)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.9, 0.92, 0.95)
		mat.emission_enabled = true
		mat.emission = Color(0.4, 0.6, 1.0)
		mat.emission_energy_multiplier = 0.5
		bm.material = mat
		barra.mesh = bm
		barra.position = Vector3((ped_d - ped_i - 0.25) / 2.0, 0, 0)
		pivote.add_child(barra)
		_barras.append(pivote)
		# cuerpo físico de la barrera cerrada (2.2 m de alto: no se salta); se desactiva mientras esté abierta para el jugador
		var cuerpo := StaticBody3D.new()
		cuerpo.name = "BloqueoPaso%d" % i
		cuerpo.position = Vector3(cx, 1.1, 0.0)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(ped_d - ped_i - 0.1, 2.2, 0.2)
		cs.shape = bs
		cuerpo.add_child(cs)
		add_child(cuerpo)
		barreras.append(cuerpo)
		var snd := AudioStreamPlayer3D.new()
		snd.stream = SonidoProcedural.bip()
		snd.bus = "Efectos"
		snd.volume_db = -10.0
		snd.unit_size = 5.0
		snd.max_distance = 22.0
		snd.position = Vector3(cx, 1.2, 0)
		add_child(snd)
		_bips.append(snd)
		# zona del lector: «[E] Escanear Credencial Lince» (abre la app) o tecla C
		var zl := InteractionZone.new()
		zl.name = "ZonaLector%d" % i
		zl.prompt_text = "Escanear Credencial Lince"
		zl.zone_size = Vector3(0.9, 2.0, 1.4)
		zl.position = Vector3(cx, 1.0, 1.0)
		add_child(zl)
		var idx := i
		zl.interacted.connect(func(_p): escanear_con_app(idx))
		zonas_lector.append(zl)
	# muros de reja a los lados: la fila no se puede rodear (del pórtico a un poco más allá de los torniquetes)
	for lado in [-1.0, 1.0]:
		_caja("RejaAcceso", Vector3(float(lado) * (ancho_fila / 2.0 + 0.2), 1.1, 1.3), Vector3(0.12, 2.2, 5.6), Color(0.9, 0.9, 0.92), true, 0.0, 0.5)
	_texto("Credencial Lince · app (O)", Vector3(0.0, 1.55, 0.52), 44, 0.0, Color(0.7, 0.9, 1.0), 0.0055).double_sided = false   # (no se ve al revés desde adentro)
	_texto("SALIDA LIBRE · el sensor abre la barrera", Vector3(0.0, 1.55, -0.52), 44, 180.0, Color(0.7, 1.0, 0.8), 0.0055).double_sided = false   # se lee desde adentro del campus
	_caja("LetreroAcceso", Vector3(0, 2.4, 0.0), Vector3(ancho_fila + 0.4, 0.4, 0.06), Color(0.05, 0.1, 0.28), false, 0.0)
	_texto("ACCESO CUCEA", Vector3(0, 2.4, 0.06), 56, 0.0, Color.WHITE, 0.006)
	_caja("LetreroAccesoPostW", Vector3(-ancho_fila / 2.0 - 0.1, 1.2, 0.0), Vector3(0.1, 2.4, 0.1), Color(0.3, 0.3, 0.33), false)
	_caja("LetreroAccesoPostE", Vector3(ancho_fila / 2.0 + 0.1, 1.2, 0.0), Vector3(0.1, 2.4, 0.1), Color(0.3, 0.3, 0.33), false)
	_caseta()

## Caseta de vigilancia (a la derecha de los torniquetes): paredes, ventanal de vidrio hacia el acceso, mostrador, guardia y luz cálida.
func _caseta() -> void:
	var c := Vector3(7.6, 0, 0)
	var beige := Color(0.86, 0.83, 0.76)
	_caja("CasetaPiso", c + Vector3(0, 0.03, 0), Vector3(2.6, 0.06, 2.4), Color(0.4, 0.4, 0.42), false)   # sin colisión: un escalón de 6 cm detiene al jugador
	_caja("CasetaFondo", c + Vector3(1.25, 1.3, 0), Vector3(0.1, 2.6, 2.4), beige)
	_caja("CasetaNorte", c + Vector3(0, 1.3, -1.15), Vector3(2.6, 2.6, 0.1), beige)
	_caja("CasetaSur", c + Vector3(0, 1.3, 1.15), Vector3(2.6, 2.6, 0.1), beige)
	_caja("CasetaTecho", c + Vector3(-0.15, 2.65, 0), Vector3(3.2, 0.14, 2.9), Color(0.1, 0.22, 0.5), true, 0.0, 0.6)
	var vid := _caja("CasetaVentanal", c + Vector3(-1.28, 1.55, 0), Vector3(0.05, 1.5, 2.2), Color(0.5, 0.75, 0.95, 0.18), true, 0.0, 0.05)
	for h_v in vid.get_children():
		if h_v is MeshInstance3D:
			var mv := (h_v as MeshInstance3D).material_override as StandardMaterial3D
			mv.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mv.metallic_specular = 1.0
	_caja("CasetaMostrador", c + Vector3(-1.15, 0.95, 0), Vector3(0.3, 0.06, 2.3), Color(0.25, 0.25, 0.28), false)
	_caja("CasetaPuertaFrente", c + Vector3(-1.28, 0.55, 0), Vector3(0.05, 1.0, 2.2), beige.darkened(0.1), false)
	_texto("VIGILANCIA", c + Vector3(-1.34, 2.3, 0), 60, -90.0, Color(1.0, 0.9, 0.5), 0.006)
	_caja("CasetaMonitor", c + Vector3(-0.4, 1.2, -0.85), Vector3(0.05, 0.3, 0.5), Color(0.25, 0.65, 1.0), false, 1.4)
	var guardia := _persona(c + Vector3(0.1, 0.1, 0.1), PI / 2.0, false, {"piel": 2, "pelo_estilo": 0, "pelo_color": 0, "complexion": 1, "estatura": 2, "camisa": 1, "pantalon": 1, "mochila": 0})
	guardia.colision(false)
	var luz := OmniLight3D.new()
	luz.position = c + Vector3(-0.2, 2.2, 0)
	luz.light_color = Color(1.0, 0.85, 0.6)
	luz.omni_range = 7.0
	luz.light_energy = 0.0
	luz.visible = false
	add_child(luz)
	if location.ciclo:
		location.ciclo.farolas.append(luz)

# ---------------------------------------------------------------- credencial

## ¿La credencial digital del jugador es válida? (estudiante con nombre y carrera en el perfil)
func credencial_valida() -> bool:
	return Profile.nombre != "" and Profile.carrera != ""

## Índice del lector más cercano al jugador a menos de `radio` m (−1 si ninguno).
func lector_cercano(radio := 3.2) -> int:
	if location == null or location.player == null:
		return -1
	var pj: Vector3 = location.player.global_position
	var mejor := -1
	var dmin := radio
	for i in n_pasos:
		var lp := to_global(Vector3(PED_IZQ[i], 1.0, 0.1))
		var d := Vector2(pj.x - lp.x, pj.z - lp.z).length()
		if d < dmin:
			dmin = d
			mejor = i
	return mejor

## Valida la credencial en el lector `i`: se pone verde, suena el bip y la barrera se abre para el jugador unos segundos.
func escanear(i: int) -> bool:
	if i < 0 or i >= n_pasos or not credencial_valida():
		return false
	escaneos += 1
	_t_luz[i] = maxf(_t_luz[i], segundos_abierto)
	_t_jugador[i] = segundos_abierto
	if not _bips[i].playing:
		_bips[i].play()
	GameUI.toast("🪪 Credencial Lince aceptada · pasa por el torniquete %d" % (i + 1), 2.5)
	return true

## Tecla C: escanea en el lector más cercano (con la app Lince en el bolsillo).
func escanear_cercano() -> bool:
	return escanear(lector_cercano())

## [E] en el lector: abre la app Lince en la pestaña Credencial, muestra el código QR y, tras acercarla al lector, valida el paso.
func escanear_con_app(i: int) -> void:
	var app = GameUI._lince
	if app == null or not app.has_method("abrir_credencial"):
		escanear(i)
		return
	app.abrir_credencial(func(): escanear(i))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("credencial") and not GameUI.input_locked and lector_cercano() >= 0:
		escanear_cercano()
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- proceso

func _process(delta: float) -> void:
	_t_aviso = maxf(_t_aviso - delta, 0.0)
	for i in n_pasos:
		_t_luz[i] = maxf(_t_luz[i] - delta, 0.0)
		_t_jugador[i] = maxf(_t_jugador[i] - delta, 0.0)
		var verde: bool = _t_luz[i] > 0.0
		var col := Color(0.25, 1.0, 0.45) if verde else Color(0.2, 0.5, 1.0)
		for k in 2:
			var m := _lectores[i * 2 + k]
			m.albedo_color = col
			m.emission = col
			m.emission_energy_multiplier = 3.2 if verde else 1.5
		_barras[i].rotation.z = lerpf(_barras[i].rotation.z, deg_to_rad(88.0) if verde else 0.0, clampf(delta * 12.0, 0.0, 1.0))
		(barreras[i].get_child(0) as CollisionShape3D).disabled = _t_jugador[i] > 0.0   # abierta solo con credencial
	if location.player != null:
		_salida_libre()
		_vigilar(location.player.global_position, -1, true)
		_aviso_bloqueo()
	if estudiantes != null:
		for g in estudiantes._grupos:
			if not g["activo"] or not g["visible"]:
				continue
			var gp: Vector3 = g["pos"]
			if absf(gp.z - centro.z) > 8.0 or absf(gp.x - centro.x) > 6.0:
				continue
			for m in g["miembros"]:
				_vigilar((m as AvatarNPC).global_position, (m as AvatarNPC).get_instance_id(), false)

## SALIDA LIBRE: desde adentro (lado norte de la fila) el sensor de salida abre la barrera del paso al que se acerca el jugador, sin credencial.
func _salida_libre() -> void:
	var p: Vector3 = location.player.global_position
	if p.z > centro.z - 0.2 or p.z < centro.z - 1.8 or absf(p.x - centro.x) > PED_DER[n_pasos - 1] + 0.2:
		return
	for i in n_pasos:
		if absf((p.x - centro.x) - float(PASOS[i])) < 0.8:
			_t_jugador[i] = maxf(_t_jugador[i], 1.0)
			_t_luz[i] = maxf(_t_luz[i], 1.0)
			salidas_libres += 1

## Si el jugador empuja una barrera cerrada, un aviso le recuerda usar la credencial.
func _aviso_bloqueo() -> void:
	var pj = location.player
	var p: Vector3 = pj.global_position
	if p.z < centro.z + 0.3 or p.z > centro.z + 1.6 or absf(p.x - centro.x) > (PED_DER[n_pasos - 1] + 0.3):
		return
	if pj.velocity.z < -0.3 and _t_aviso <= 0.0:
		var libre := false
		for t in _t_jugador:
			if t > 0.0:
				libre = true
		if not libre:
			intentos_bloqueados += 1
			_t_aviso = 4.0
			GameUI.toast("🪪 Torniquete cerrado: usa tu Credencial Lince ([E] en el lector, C o celular O › Credencial)", 3.5)

## Detecta el cruce de la línea de torniquetes (z = centro.z) y registra el pase.
func _vigilar(pos: Vector3, id: int, es_jugador: bool) -> void:
	if absf(pos.x - centro.x) > PED_DER[n_pasos - 1] + 0.6:
		if not es_jugador:
			_previo.erase(id)
		else:
			_z_jugador = 1.0e9
		return
	var antes: float = _z_jugador if es_jugador else float(_previo.get(id, 1.0e9))
	if antes < 1.0e8 and (antes - centro.z) * (pos.z - centro.z) < 0.0 and (not es_jugador or absf(pos.y - 0.9) < 2.0):
		var idx := 0
		var dmin := 1.0e9
		for i in n_pasos:
			var d := absf((pos.x - centro.x) - float(PASOS[i]))
			if d < dmin:
				dmin = d
				idx = i
		pasar(idx, es_jugador)
	if es_jugador:
		_z_jugador = pos.z
	else:
		_previo[id] = pos.z

func pasar(idx: int, es_jugador: bool) -> void:
	_t_luz[idx] = maxf(_t_luz[idx], 1.3)
	ultimo_paso = idx
	if es_jugador:
		pases_jugador += 1
		_t_jugador[idx] = minf(_t_jugador[idx], 0.8)    # tras pasar la barrera se cierra pronto: otra persona necesita su propia credencial
	else:
		pases_estudiantes += 1
	if not _bips[idx].playing:
		_bips[idx].play()
