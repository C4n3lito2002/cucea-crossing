class_name InteractionZone
extends Area3D

## Zona de interacción genérica y reutilizable (objetos, puertas, NPCs).
## Cuando el jugador entra, GameUI muestra "[E] <prompt_text>"; al presionar E
## se emite `interacted`. Si hay varias zonas traslapadas, GameUI elige la más cercana.
##
## Uso en el editor: agregar un InteractionZone con un CollisionShape3D hijo y
## conectar la señal `interacted`. Uso desde código: ver Location.zone().

signal interacted(player: Node3D)

## Texto que aparece después de "[E]".
@export var prompt_text: String = "Interactuar"
## Si es true, se desactiva sola después de usarse una vez.
@export var one_shot: bool = false
## Tamaño del área cuando no hay un CollisionShape3D hijo (se crea una caja).
@export var zone_size: Vector3 = Vector3(2.5, 2.5, 2.5)
@export var enabled: bool = true:
	set = set_enabled

var _player: Node3D = null

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1  # capa del jugador (CharacterBody3D por defecto)
	monitoring = true
	monitorable = false
	if _find_shape() == null:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = zone_size
		cs.shape = box
		add_child(cs)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _exit_tree() -> void:
	_leave()

func set_enabled(value: bool) -> void:
	enabled = value
	if not is_inside_tree():
		return
	if enabled:
		for body in get_overlapping_bodies():
			if body.is_in_group("player"):
				_enter(body)
	else:
		_leave()

## Llamado por GameUI cuando el jugador presiona E con esta zona activa.
func interact() -> void:
	if not enabled:
		return
	var who := _player
	if one_shot:
		enabled = false
	interacted.emit(who)

func _find_shape() -> CollisionShape3D:
	for child in get_children():
		if child is CollisionShape3D:
			return child
	return null

func _on_body_entered(body: Node3D) -> void:
	if enabled and body.is_in_group("player"):
		_enter(body)

func _on_body_exited(body: Node3D) -> void:
	if body == _player:
		_leave()

func _enter(body: Node3D) -> void:
	_player = body
	GameUI.register_zone(self)

func _leave() -> void:
	_player = null
	GameUI.unregister_zone(self)
