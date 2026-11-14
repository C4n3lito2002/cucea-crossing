class_name Asientos
extends Node

## Servicio de asientos: cualquier banca, silla o mesabanco puede registrar una zona "[E] Sentarse"; al usarla el jugador se sienta
## (pose sentada, sin colisión, quieto) y se levanta con cualquier tecla de movimiento o con el salto. Emite `sentado_en(clave)`
## para que otros sistemas (Mi Horario CUCEA: asistencia) sepan dónde se sentó.

signal sentado_en(clave: String)
signal se_levanto

var location: Location
var sentado := false
var clave_actual := ""
var zonas: Array[Dictionary] = []     # {zona, padre, clave}
var _t_sentado := 0.0
var _de_pie := Vector3.ZERO
var _zona_usada: InteractionZone

## Registra un asiento. `pos_cadera` y `yaw` son locales a `padre` (yaw: hacia dónde mira quien se sienta).
func registrar(padre: Node3D, pos_cadera: Vector3, yaw: float, clave: String, prompt := "Sentarse") -> InteractionZone:
	var z := InteractionZone.new()
	z.name = "Asiento"
	z.prompt_text = prompt
	z.zone_size = Vector3(1.3, 2.2, 1.3)
	z.position = pos_cadera + Vector3(0, 0.3, 0)
	padre.add_child(z)
	z.interacted.connect(func(_p):
		sentar(padre.to_global(pos_cadera), padre.global_rotation.y + yaw, clave, z))
	zonas.append({"zona": z, "padre": padre, "clave": clave})
	return z

func zonas_de(padre: Node) -> Array[InteractionZone]:
	var res: Array[InteractionZone] = []
	for d in zonas:
		if is_instance_valid(d["zona"]) and d["padre"] == padre:
			res.append(d["zona"])
	return res

func sentar(pos_cadera: Vector3, yaw: float, clave: String, zona: InteractionZone = null) -> void:
	if sentado or location == null or location.player == null:
		return
	_zona_usada = zona
	if zona:
		zona.enabled = false   # mientras estás sentado no se ofrece "Sentarse" otra vez
	var jugador = location.player
	var sh: float = 1.0
	if jugador._avatar:
		sh = jugador._avatar.scale.y
	var adelante := Vector3(-sin(yaw), 0, -cos(yaw))
	_de_pie = pos_cadera - adelante * 0.9 + Vector3(0, 0.48, 0)
	jugador.global_position = Vector3(pos_cadera.x, pos_cadera.y + 0.9 - 0.82 * sh, pos_cadera.z)
	jugador.rotation.y = yaw
	jugador.velocity = Vector3.ZERO
	jugador.sentado = true
	var col := jugador.get_node_or_null("Colision") as CollisionShape3D
	if col:
		col.disabled = true
	sentado = true
	clave_actual = clave
	_t_sentado = 0.0
	GameUI.toast("Sentado · cualquier tecla de movimiento para levantarte", 2.5)
	sentado_en.emit(clave)

func levantar() -> void:
	if not sentado or location == null or location.player == null:
		return
	var jugador = location.player
	jugador.sentado = false
	var col := jugador.get_node_or_null("Colision") as CollisionShape3D
	if col:
		col.disabled = false
	jugador.global_position = _de_pie
	jugador.velocity = Vector3.ZERO
	if _zona_usada and is_instance_valid(_zona_usada):
		_zona_usada.enabled = true
	_zona_usada = null
	sentado = false
	clave_actual = ""
	se_levanto.emit()

func _process(delta: float) -> void:
	if not sentado:
		return
	_t_sentado += delta
	if _t_sentado > 0.6 and not GameUI.input_locked:
		if Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1 or Input.is_action_just_pressed("jump"):
			levantar()
