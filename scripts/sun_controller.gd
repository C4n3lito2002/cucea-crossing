extends DirectionalLight3D

## Mueve el sol según TimeManager y ajusta intensidad/color por hora del día.

@export var sunrise_hour: float = 6.5
@export var sunset_hour: float = 19.5

func _ready() -> void:
	TimeManager.time_changed.connect(_on_time_changed)
	_on_time_changed(TimeManager.hour, TimeManager.day_of_week)

func _on_time_changed(hour: float, _day: int) -> void:
	# 0h -> sol en el horizonte este; 12h -> sol arriba; 24h -> horizonte oeste otra vez.
	var angle_deg: float = (hour / 24.0) * 360.0 - 90.0
	rotation_degrees.x = angle_deg

	var fade_in: float = clamp(inverse_lerp(sunrise_hour, sunrise_hour + 1.0, hour), 0.0, 1.0)
	var fade_out: float = clamp(inverse_lerp(sunset_hour, sunset_hour - 1.0, hour), 0.0, 1.0)
	var daylight: float = min(fade_in, fade_out)

	light_energy = lerp(0.05, 1.1, daylight)
	var dawn_color := Color(1.0, 0.6, 0.35)
	var day_color := Color(1.0, 0.97, 0.9)
	light_color = dawn_color.lerp(day_color, daylight)
