class_name ControladorSalones
extends Node

## Interiores del campus libre: puertas de salón ("[E] Abrir puerta H-123"), el CERI y el Edificio L. Al entrar se genera el interior
## (InteriorBase) en un lugar vacío debajo del campus y el jugador pasa a él. Dentro: entorno de iluminación PROPIO asignado a la cámara
## (luz ambiental del interior, no la del cielo), cámara en 3ª persona con brazo más corto para no atravesar paredes, el sonido exterior
## (bus "Exterior") amortiguado y, en salones con clase, la voz del profesor. Al salir el interior se destruye. Mientras el jugador está
## dentro el guardado conserva su posición de afuera.

const ORIGEN := Vector3(0, -300, 0)

var location: Location
var placas: PlacasAula
var zona: InteractionZone
var dentro := false
var interior: InteriorBase
var salon: SalonInterior      # el interior actual si es un salón (si no, null)
var lugar_actual := ""        # "", "salon", "ceri", "edificio_l"
var puerta_actual := -1
var _idx_zona := -1
var _ocupado := false
var _t := 0.0
var _retorno := {}
var _hoja: Node3D
var _pid_abierto := -1
var _cam_guardado := {}
var _tween_luz: Tween

func _ready() -> void:
	zona = InteractionZone.new()
	zona.name = "ZonaPuertaSalon"
	zona.prompt_text = "Abrir puerta"
	zona.zone_size = Vector3(1.8, 2.4, 1.4)
	zona.enabled = false
	location.add_child(zona)
	zona.interacted.connect(_on_interactuar)
	placas = location.placas_aula
	placas.es_clase = hay_clase
	# el sol y la luna del campus (capa 1) no alumbran los interiores (capa 2)
	for l in location.get_tree().get_nodes_in_group("sol"):
		(l as Light3D).light_cull_mask = 1
	if location.ciclo and location.ciclo.luna:
		location.ciclo.luna.light_cull_mask = 1
	# las voces se sintetizan una vez al cargar (≈0.4 s) para no trabar el juego al acercarse a un salón
	SonidoProcedural.voz_profesor()
	SonidoProcedural.ambiente_clase()

func _exit_tree() -> void:
	if dentro:
		_restaurar_flags()

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.2
	if dentro or _ocupado or location.player == null:
		zona.enabled = false
		_idx_zona = -1
		return
	var idx := placas.cercana(location.player.global_position)
	if idx < 0:
		zona.enabled = false
		_idx_zona = -1
		return
	if idx != _idx_zona:
		_idx_zona = idx
		var d := placas.dato(idx)
		var n: Vector3 = d["n"]
		zona.global_position = (d["base"] as Vector3) + n * 0.8 + Vector3(0, 1.2, 0)
		zona.rotation.y = atan2(n.x, n.z)
		zona.prompt_text = "Abrir puerta %s" % d["texto"]
	zona.enabled = true

func _on_interactuar(_p) -> void:
	if dentro or _ocupado or _idx_zona < 0:
		return
	entrar(_idx_zona)

## Callable(codigo) -> bool: clase del horario del jugador en ese salón (Horario la pone).
var clase_horario := Callable()

func hay_clase(codigo: String) -> bool:
	if clase_horario.is_valid() and bool(clase_horario.call(codigo)):
		return true
	var h := TimeManager.hour
	return h >= 7.0 and h < 21.0 and ("%s%d" % [codigo, int(h)]).hash() % 100 < 70

# ---------------------------------------------------------------- entrar y salir

func entrar(idx: int) -> void:
	_ocupado = true
	var d := placas.dato(idx)
	puerta_actual = idx
	var jugador := location.player
	_retorno = {"pos": jugador.global_position, "yaw": jugador.rotation.y}
	GameUI.transitioning = true
	placas.puerta_abierta = idx          # su voz suena clara al abrir
	placas.actualizar(jugador.global_position)
	await _abrir_hoja(idx)
	await GameUI.fade_out(0.3)
	var s := SalonInterior.new()
	s.position = ORIGEN
	location.add_child(s)
	s.construir(String(d["texto"]), d["base"], d["n"], hay_clase(String(d["texto"])))
	salon = s
	lugar_actual = "salon"
	await _pasar_adentro(s)
	GameUI.toast("Aula %s" % d["texto"], 2.0)

## CERI o Edificio L (clave "ceri" / "edificio_l"): se entra desde la puerta del campus.
func entrar_lugar(clave: String) -> void:
	if dentro or _ocupado:
		return
	_ocupado = true
	var jugador := location.player
	_retorno = {"pos": jugador.global_position, "yaw": jugador.rotation.y}
	GameUI.transitioning = true
	await GameUI.fade_out(0.3)
	var it: InteriorBase = InteriorCeri.new() if clave == "ceri" else (InteriorSmart.new() if clave == "smart" else InteriorEdificioL.new())
	it.position = ORIGEN
	location.add_child(it)
	it.call("construir")
	if location.get("proyecto") != null:   # mesa del Proyecto Integrador (viernes, con 3+ asistencias)
		(location.get("proyecto") as ProyectoIntegrador).montar_zona(it, clave)
	salon = null
	lugar_actual = clave
	await _pasar_adentro(it)
	GameUI.toast("Centro de Recursos Informativos (CERI)" if clave == "ceri" else ("Edificio Smart · Planta baja" if clave == "smart" else "Edificio L"), 2.5)

func _pasar_adentro(it: InteriorBase) -> void:
	interior = it
	var jugador := location.player
	it.salida.interacted.connect(func(_p): salir())
	jugador.set_meta("pos_retorno", {"pos": _retorno["pos"], "yaw": _retorno["yaw"]})
	jugador.global_position = it.to_global(it.entrada_local())
	jugador.velocity = Vector3.ZERO
	jugador.rotation.y = it.yaw_entrada()
	dentro = true
	Clima.interior = true
	if location.ciclo:
		location.ciclo.indoor = true
		location.ciclo.actualizar()
	if location.ambiente:
		location.ambiente.indoor = true
	Settings.set_ambiente_interior(true)
	_camara_interior(it, true)
	await get_tree().process_frame
	await GameUI.fade_in(0.4)
	GameUI.transitioning = false
	_ocupado = false

func salir() -> void:
	if not dentro or _ocupado:
		return
	_ocupado = true
	GameUI.transitioning = true
	await GameUI.fade_out(0.3)
	var jugador := location.player
	if lugar_actual == "salon":
		var d := placas.dato(puerta_actual)
		var n: Vector3 = d["n"]
		jugador.global_position = (d["base"] as Vector3) + n * 1.3 + Vector3(0, 0.95, 0)
		jugador.rotation.y = atan2(-n.x, -n.z)
	else:
		jugador.global_position = _retorno["pos"]
		jugador.rotation.y = float(_retorno["yaw"]) + PI   # sale mirando hacia afuera de la puerta
	jugador.velocity = Vector3.ZERO
	jugador.remove_meta("pos_retorno")
	_camara_interior(interior, false)
	if interior:
		interior.queue_free()
		interior = null
	salon = null
	_restaurar_flags()
	dentro = false
	lugar_actual = ""
	placas.puerta_abierta = -1
	_cerrar_hoja()
	await get_tree().process_frame
	await GameUI.fade_in(0.4)
	GameUI.transitioning = false
	_ocupado = false

func _restaurar_flags() -> void:
	Clima.interior = false
	if location.ciclo:
		location.ciclo.indoor = false
		location.ciclo.actualizar()
	if location.ambiente:
		location.ambiente.indoor = false
	Settings.set_ambiente_interior(false)
	if location.player != null:
		_camara_interior(null, false)

## Cámara dentro de un interior: entorno propio (luz ambiental del lugar; transición suave desde la del exterior), brazo de la
## 3ª persona más corto (SpringArm3D con colisión) y FOV mayor, para no atravesar paredes, pintarrón ni mesabancos.
func _camara_interior(it: InteriorBase, entrando: bool) -> void:
	var jugador := location.player
	if jugador == null:
		return
	var arm := jugador.get_node_or_null("CameraPivot/SpringArm") as SpringArm3D
	var cams: Array[Camera3D] = [jugador.camera_3rd, jugador.camera_1st]
	if entrando and it != null:
		if _cam_guardado.is_empty() and arm:
			_cam_guardado = {"largo": arm.spring_length, "margen": arm.margin, "fov": jugador.camera_3rd.fov}
		var env := it.entorno
		var objetivo := env.ambient_light_energy
		var inicio := 1.0
		if location.ciclo and location.ciclo.env:
			inicio = clampf(location.ciclo.env.ambient_light_energy, objetivo, 2.5)
		env.ambient_light_energy = inicio
		for c in cams:
			c.environment = env
			c.fov = it.cam_fov
		if arm:
			arm.spring_length = it.spring_largo
			arm.margin = 0.3
			# con una esfera (no un rayo) el brazo respeta el margen: la cámara queda a ≈0.3 m de paredes y muebles
			_cam_guardado["forma"] = arm.shape
			var esfera := SphereShape3D.new()
			esfera.radius = 0.3
			arm.shape = esfera
		if _tween_luz:
			_tween_luz.kill()
		_tween_luz = create_tween()
		_tween_luz.tween_property(env, "ambient_light_energy", objetivo, 1.0).set_trans(Tween.TRANS_SINE)
	else:
		for c in cams:
			if c:
				c.environment = null
		if not _cam_guardado.is_empty() and arm:
			arm.spring_length = _cam_guardado["largo"]
			arm.margin = _cam_guardado["margen"]
			arm.shape = _cam_guardado.get("forma", null)
			jugador.camera_3rd.fov = _cam_guardado["fov"]
			jugador.camera_1st.fov = _cam_guardado["fov"]
		_cam_guardado = {}

## La hoja original (instancia del MultiMesh) se esconde y una hoja suelta gira sobre su bisagra.
func _abrir_hoja(idx: int) -> void:
	var pm: Dictionary = location.puertas_mm.get(idx, {})
	if pm.is_empty():
		return
	var d := placas.dato(idx)
	var xf: Transform3D = pm["xf"]
	var mm := (pm["mm"] as MultiMeshInstance3D).multimesh
	mm.set_instance_transform(int(pm["i"]), Transform3D(Basis.from_scale(Vector3.ZERO), xf.origin))
	_pid_abierto = idx
	var u: Vector3 = d["u"]
	var n: Vector3 = d["n"]
	var tam := xf.basis.get_scale()
	var bisagra := xf.origin - u * 0.475
	_hoja = Node3D.new()
	_hoja.position = bisagra
	location.add_child(_hoja)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.34, 0.23, 0.14)
	bm.material = mat
	mi.mesh = bm
	mi.position = xf.origin - bisagra
	_hoja.add_child(mi)
	var signo := signf(n.dot(Vector3.UP.cross(u)))
	var tw := create_tween()
	tw.tween_property(_hoja, "rotation:y", deg_to_rad(85.0) * signo, 0.4).set_trans(Tween.TRANS_SINE)
	await tw.finished

func _cerrar_hoja() -> void:
	if _hoja:
		_hoja.queue_free()
		_hoja = null
	if _pid_abierto >= 0:
		var pm: Dictionary = location.puertas_mm.get(_pid_abierto, {})
		if not pm.is_empty():
			(pm["mm"] as MultiMeshInstance3D).multimesh.set_instance_transform(int(pm["i"]), pm["xf"])
	_pid_abierto = -1
