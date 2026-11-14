extends Node

## Autoload: controla el tiempo de juego y el ciclo día/noche.
## 1 hora de juego = 150 segundos reales (1 día de juego ≈ 1 hora real).

const SECONDS_PER_GAME_HOUR := 150.0
const GAME_HOURS_PER_REAL_SECOND := 1.0 / SECONDS_PER_GAME_HOUR

const DAY_NAMES := ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado", "Domingo"]

## Hora del día en formato 0.0 - 24.0
var hour: float = 7.25  # 07:15, inicio del Capítulo 1
## 0 = Lunes ... 6 = Domingo
var day_of_week: int = 0
## Multiplicador de velocidad del tiempo (1.0 = normal)
var time_scale: float = 1.0

signal time_changed(hour: float, day_of_week: int)
signal day_changed(day_of_week: int)

func _process(delta: float) -> void:
	if time_scale <= 0.0:
		return
	var previous_day := day_of_week
	hour += delta * GAME_HOURS_PER_REAL_SECOND * time_scale
	if hour >= 24.0:
		hour = fmod(hour, 24.0)
		day_of_week = (day_of_week + 1) % 7
	time_changed.emit(hour, day_of_week)
	if day_of_week != previous_day:
		day_changed.emit(day_of_week)

func get_time_string() -> String:
	var h := int(hour)
	var m := int((hour - h) * 60.0)
	return "%02d:%02d" % [h, m]

func get_day_name() -> String:
	return DAY_NAMES[day_of_week]
