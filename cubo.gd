extends Node3D

@export var velocidad_giro: float = 1.0

func _process(delta: float) -> void:
	rotate_y(velocidad_giro * delta)
