extends CharacterBody3D

## Controlador del jugador: WASD para moverse, Shift para correr,
## Espacio para saltar, V para alternar cámara 1ra/3ra persona.

const WALK_SPEED := 4.0
const RUN_SPEED := 7.5
const JUMP_VELOCITY := 4.5
const MOUSE_SENSITIVITY := 0.0035
const ACCEL := 8.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var first_person: bool = false
var _backpack: Node3D = null
var _avatar: Avatar = null
var _pasos: AudioStreamPlayer
var _splash: AudioStreamPlayer
## true en interiores (los pasos suenan a loseta)
var interior := false
## Sentado en una banca/mesabanco (lo maneja Asientos): sin movimiento hasta levantarse.
var sentado := false
## Café del kiosco: multiplica la velocidad al caminar/correr mientras dura.
var boost_velocidad := 1.0
var boost_restante := 0.0
## Bebedero ("[E] Hidratarse"): +10 % de velocidad por 90 s, acumulable hasta 270 s; alternativo al café (cuenta el mayor de los dos).
const FRESCURA_FACTOR := 1.10
const FRESCURA_SORBO := 90.0
const FRESCURA_MAX := 270.0
var frescura_restante := 0.0
## Vaso del café del kiosco: se puede reciclar en las estaciones de reciclaje cuando termina el efecto del café.
var vaso_cafe := false
var _arm: SpringArm3D
var _largo_3ra := 4.0
var _largo_obj := 4.0
var _a_primera := false      # transición suave hacia primera persona en curso
var _trans := false
var _largo_normal := 4.0
## Sobre un scooter eléctrico (lo maneja ScootersCampus): aceleración suave, A/D giran y se inclina al virar.
var montado := false
var scooter_lean := 0.0
var _vel_scooter := 0.0
var _yaw_prev := 0.0
const SCOOTER_VEL := 8.5
const SCOOTER_VEL_CORRER := 11.0
const SCOOTER_ACEL := 3.2

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera_3rd: Camera3D = $CameraPivot.find_child("Camara3ra", true, false)
@onready var camera_1st: Camera3D = $CameraPivot/Camara1ra
@onready var mesh: MeshInstance3D = $Malla

func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 0.45        # pegarse al piso al bajar escaleras
	floor_max_angle = deg_to_rad(46.0)
	# Si la cámara 3ª cuelga de un SpringArm3D, que no choque con el propio jugador.
	var arm := $CameraPivot.find_child("SpringArm", true, false) as SpringArm3D
	if arm:
		arm.add_excluded_object(get_rid())
		_arm = arm
		_largo_3ra = arm.spring_length
		_largo_normal = _largo_3ra
		_largo_obj = _largo_3ra
		if arm.shape == null:
			var esfera := SphereShape3D.new()
			esfera.radius = 0.25
			arm.shape = esfera
	camera_3rd.h_offset = 0.32     # cámara de hombro: el personaje queda un poco a la izquierda y se ve hacia dónde vas
	camera_3rd.v_offset = 0.08
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# El avatar personalizable (Profile) reemplaza a la cápsula azul de relleno
	mesh.visible = false
	_avatar = Avatar.new()
	_avatar.name = "Avatar"
	add_child(_avatar)
	_avatar.position = Vector3(0, -0.9, 0)
	_avatar.build(Profile.apariencia)
	_pasos = AudioStreamPlayer.new()
	_pasos.name = "Pasos"
	_pasos.bus = "Efectos"
	add_child(_pasos)
	_splash = AudioStreamPlayer.new()
	_splash.name = "PasosSalpicadura"
	_splash.bus = "Efectos"
	add_child(_splash)
	_avatar.paso.connect(_on_paso)
	if Mission.backpack:
		equip_backpack()
	else:
		_backpack = _avatar.poner_mochila(Profile.apariencia)
	first_person = Settings.camara_primera
	_update_camera()

## Pone la mochila (placeholder: caja naranja) en la espalda del jugador.
func equip_backpack() -> void:
	if _backpack != null or _avatar == null:
		return
	_backpack = _avatar.poner_mochila(Profile.apariencia)   # la mochila estilizada del avatar (en el color elegido)
	_update_camera()

func superficie_actual() -> String:
	if Clima.interior or interior:
		return "interior"
	var esc := get_tree().current_scene
	if esc != null and esc.has_method("superficie_en"):
		if global_position.y > 2.2:
			return "madera"
		return esc.superficie_en(global_position)
	return "concreto"

## ¿Los pasos llevan la capa de salpicadura? Solo sobre andadores duros mojados y a cielo abierto.
func piso_mojado_exterior(sup: String) -> bool:
	return Clima.humedad > 0.5 and not Clima.interior and not Clima.bajo_techo and (sup == "concreto" or sup == "adoquin" or sup == "loseta")

## Parámetros de un paso: banco de variantes, volumen, tono y si lleva salpicadura. Público para poder compararlos.
func parametros_paso(sup: String, corriendo: bool) -> Dictionary:
	var db := (-17.0 if corriendo else -22.0) + float(SonidoProcedural.GANANCIA_DB.get(sup, 0.0))
	var pitch := 1.1 if corriendo else 1.0
	if Settings.silencio:
		db -= 7.0   # Zona de Silencio: se camina con cuidado
	return {"superficie": sup, "db": db, "pitch": pitch, "splash": piso_mojado_exterior(sup), "splash_db": db + SonidoProcedural.SPLASH_DB}

func _on_paso(corriendo: bool) -> void:
	_reproducir_paso(superficie_actual(), -22.0 if not corriendo else -17.0, 1.0 if not corriendo else 1.1)

func _reproducir_paso(sup: String, db_base: float, pitch_base: float) -> void:
	var variantes: Array = SonidoProcedural.pasos(sup)
	_pasos.stream = variantes[randi() % variantes.size()]
	_pasos.pitch_scale = randf_range(0.92, 1.08) * pitch_base
	_pasos.volume_db = db_base + float(SonidoProcedural.GANANCIA_DB.get(sup, 0.0)) - (7.0 if Settings.silencio else 0.0)
	_pasos.play()
	if piso_mojado_exterior(sup):
		var gotas: Array = SonidoProcedural.salpicaduras()
		_splash.stream = gotas[randi() % gotas.size()]
		_splash.pitch_scale = randf_range(0.95, 1.1)
		_splash.volume_db = _pasos.volume_db + SonidoProcedural.SPLASH_DB
		_splash.play()

## Movimiento sobre el scooter: W/S aceleran y frenan con suavidad, A/D giran (más cuanto más rápido), el mouse también orienta,
## y el cuerpo y el scooter se inclinan hacia el lado del giro.
func _mover_scooter(delta: float) -> void:
	var locked: bool = GameUI.input_locked
	if not is_on_floor():
		velocity.y -= gravity * delta
	var avance := 0.0 if locked else Input.get_axis("move_back", "move_forward")
	var giro := 0.0 if locked else Input.get_axis("move_left", "move_right")
	var meta: float = avance * (SCOOTER_VEL_CORRER if Input.is_action_pressed("run") else SCOOTER_VEL) * factor_velocidad() * factor_pase()
	var acel := (SCOOTER_ACEL if absf(meta) > absf(_vel_scooter) else SCOOTER_ACEL * 2.2) * factor_pase()
	_vel_scooter = move_toward(_vel_scooter, meta, acel * delta)
	rotate_y(-giro * 1.9 * delta * clampf(absf(_vel_scooter) / 3.0, 0.25, 1.0))
	var adelante := -transform.basis.z
	velocity.x = adelante.x * _vel_scooter
	velocity.z = adelante.z * _vel_scooter
	move_and_slide()
	var yaw_rate := wrapf(rotation.y - _yaw_prev, -PI, PI) / maxf(delta, 0.0001)
	_yaw_prev = rotation.y
	var objetivo := clampf(yaw_rate * 0.12 * clampf(absf(_vel_scooter) / 8.0, 0.0, 1.0), -0.35, 0.35)
	scooter_lean = lerpf(scooter_lean, objetivo, clampf(delta * 6.0, 0.0, 1.0))
	if _avatar:
		_avatar.en_scooter = true
		_avatar.rotation.z = scooter_lean
		_avatar.animar(delta, 0.0, true, false)

func velocidad_scooter() -> float:
	return _vel_scooter

func reiniciar_scooter() -> void:
	_vel_scooter = 0.0
	scooter_lean = 0.0

## Alterna entre primera y tercera persona (V) con una transición suave (el brazo de la cámara se acerca o se aleja) y recuerda la
## elección en las opciones. `inmediato` salta la transición (pruebas y modo foto).
func toggle_camera(inmediato := false) -> void:
	var quiere_primera := not (first_person or _a_primera)
	Settings.set_value("camara_primera", quiere_primera)
	if inmediato or _arm == null:
		set_first_person(quiere_primera)
		return
	if quiere_primera:
		if _arm.spring_length > 1.0:
			_largo_normal = _arm.spring_length
		_a_primera = true
		_trans = true
		_largo_obj = 0.25
	else:
		first_person = false
		_update_camera()
		if _arm.spring_length > 1.0:
			_largo_normal = _arm.spring_length
		_arm.spring_length = 0.25
		_largo_obj = _largo_normal
		_trans = true

func set_first_person(value: bool) -> void:
	_a_primera = false
	if _trans and _arm != null:
		_arm.spring_length = _largo_normal
	_trans = false
	first_person = value
	_update_camera()

## Hay una transición de cámara en curso (V).
func camara_en_transicion() -> bool:
	return _trans

func _process(delta: float) -> void:
	if not _trans or _arm == null:
		return
	_arm.spring_length = lerpf(_arm.spring_length, _largo_obj, clampf(1.0 - exp(-9.0 * delta), 0.0, 1.0))
	if _a_primera and _arm.spring_length < 0.45:
		_a_primera = false
		first_person = true
		_update_camera()
		_arm.spring_length = _largo_normal
		_trans = false
	elif not _a_primera and absf(_arm.spring_length - _largo_obj) < 0.03:
		_arm.spring_length = _largo_obj
		_trans = false

## Reconstruye el avatar con la apariencia actual (Estilo del celular / Tienda Lince) y le devuelve la mochila.
func refrescar_avatar() -> void:
	if _avatar == null:
		return
	_avatar.build(Profile.apariencia)
	_backpack = _avatar.poner_mochila(Profile.apariencia)
	_update_camera()

## Pase Scooter Pro (Tienda Lince): +15 % de velocidad máxima y de aceleración en los scooters.
func factor_pase() -> float:
	return 1.15 if Profile.tiene("pase_scooter") else 1.0

## Multiplicador de velocidad: el mayor entre el café y la frescura del bebedero.
func factor_velocidad() -> float:
	return maxf(boost_velocidad, FRESCURA_FACTOR if frescura_restante > 0.0 else 1.0)

## Bebedero: suma 90 s de frescura (acumulable hasta 270 s).
func beber() -> void:
	frescura_restante = minf(frescura_restante + FRESCURA_SORBO, FRESCURA_MAX)

func _unhandled_input(event: InputEvent) -> void:
	if GameUI.input_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY * Settings.sens_mouse)
		camera_pivot.rotate_x(-event.relative.y * MOUSE_SENSITIVITY * Settings.sens_mouse)
		camera_pivot.rotation.x = clamp(camera_pivot.rotation.x, deg_to_rad(-80), deg_to_rad(80))
	if event.is_action_pressed("toggle_camera"):
		toggle_camera()

func _update_camera() -> void:
	camera_3rd.current = not first_person
	camera_1st.current = first_person
	if _avatar:
		_avatar.visible = not first_person
	if _backpack:
		_backpack.visible = not first_person

func _physics_process(delta: float) -> void:
	if frescura_restante > 0.0:
		frescura_restante = maxf(frescura_restante - delta, 0.0)
	if _avatar:   # paraguas abierto con lluvia al aire libre (no sobre el scooter ni sentado)
		_avatar.paraguas_activo = Clima.lluvia > 0.3 and not Clima.interior and not Clima.bajo_techo and not montado and not sentado
	if boost_restante > 0.0:
		boost_restante -= delta
		if boost_restante <= 0.0:
			boost_velocidad = 1.0
	if sentado:
		velocity = Vector3.ZERO
		if _avatar:
			_avatar.sentado = true
			_avatar.animar(delta, 0.0, true, false)
		return
	if _avatar and _avatar.sentado:
		_avatar.sentado = false
	if montado:
		_mover_scooter(delta)
		return
	if _avatar and _avatar.en_scooter:
		_avatar.en_scooter = false
		_avatar.rotation.z = 0.0
	if not is_on_floor():
		velocity.y -= gravity * delta

	var locked: bool = GameUI.input_locked

	if not locked and Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var input_dir := Vector2.ZERO
	if not locked:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var speed: float = (RUN_SPEED if Input.is_action_pressed("run") else WALK_SPEED) * factor_velocidad()

	if direction:
		velocity.x = move_toward(velocity.x, direction.x * speed, ACCEL * delta * speed)
		velocity.z = move_toward(velocity.z, direction.z * speed, ACCEL * delta * speed)
	else:
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta * speed)
		velocity.z = move_toward(velocity.z, 0.0, ACCEL * delta * speed)

	var vel_y_antes := velocity.y
	var en_suelo_antes := is_on_floor()
	move_and_slide()
	if is_on_floor() and not en_suelo_antes and vel_y_antes < -3.0:   # aterrizaje de un salto o caída
		_reproducir_paso(superficie_actual(), -14.0, 0.8)
	if _avatar:
		_avatar.animar(delta, Vector2(velocity.x, velocity.z).length(), is_on_floor(), Input.is_action_pressed("run") and not locked)
