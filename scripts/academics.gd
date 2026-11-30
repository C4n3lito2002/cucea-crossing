extends Node

## Autoload "Academics": sistema académico (PLACEHOLDER, reglas provisionales).
##  - Asistencia por sesión de clase según el reloj de juego al llegar al salón:
##      hasta 10 min después de la hora de inicio = asistencia; hasta 15 min = retardo; más tarde = falta.
##  - Tareas/participaciones por materia.
##  - Calificación parcial = 10 * (0.5 * asistencia + 0.5 * tareas). Riesgo de reprobar si < 6 o 2+ faltas.

signal attendance_recorded(session_id: String, status: String)

const STATUS_ASISTENCIA := "asistencia"
const STATUS_RETARDO := "retardo"
const STATUS_FALTA := "falta"

const ON_TIME_MARGIN := 10.0 / 60.0   # horas de juego
const DOOR_CLOSES := 15.0 / 60.0

const COURSES := {
	"alg": {
		"name": "Algoritmos y estructuras (materia de ejemplo)",
		"teacher": "Profa. Carmen",
		"tasks": {"participacion": "Participación en clase"},
	},
	"pro": {
		"name": "Introducción a la programación (materia de ejemplo)",
		"teacher": "Prof. Ramírez",
		"tasks": {"tarea_entregada": "Tarea de la biblioteca", "practica_lab": "Práctica de laboratorio"},
	},
}

## session_id -> {"course": String, "status": String}
var sessions: Dictionary = {}
var tasks_done: Dictionary = {}
var last_status := ""

func reset() -> void:
	sessions.clear()
	tasks_done.clear()
	last_status = ""

func to_dict() -> Dictionary:
	return {"sessions": sessions.duplicate(true), "tasks_done": tasks_done.duplicate(true), "last_status": last_status}

func from_dict(d: Dictionary) -> void:
	sessions = d["sessions"].duplicate(true)
	tasks_done = d["tasks_done"].duplicate(true)
	last_status = String(d["last_status"])

## Registra la llegada a una clase. Devuelve el estado (asistencia/retardo/falta).
## Si ya estaba registrada, devuelve el estado guardado sin cambiarlo.
func register_class(session_id: String, course: String, class_start_hour: float) -> String:
	if sessions.has(session_id):
		last_status = sessions[session_id]["status"]
		return last_status
	var delta: float = TimeManager.hour - class_start_hour
	var status := STATUS_ASISTENCIA
	if delta > DOOR_CLOSES + 0.001:
		status = STATUS_FALTA
	elif delta > ON_TIME_MARGIN:
		status = STATUS_RETARDO
	sessions[session_id] = {"course": course, "status": status}
	last_status = status
	# Si llegaste antes de la hora, el reloj espera a que empiece la clase.
	if TimeManager.hour < class_start_hour:
		TimeManager.hour = class_start_hour
	attendance_recorded.emit(session_id, status)
	GameUI.toast({
		STATUS_ASISTENCIA: "Asistencia registrada",
		STATUS_RETARDO: "Retardo registrado",
		STATUS_FALTA: "Falta registrada",
	}[status])
	return status

func complete_task(course: String, task: String) -> void:
	tasks_done[course + "/" + task] = true

func counts(course: String) -> Dictionary:
	var c := {STATUS_ASISTENCIA: 0, STATUS_RETARDO: 0, STATUS_FALTA: 0}
	for id in sessions:
		if sessions[id]["course"] == course:
			c[sessions[id]["status"]] += 1
	return c

func grade(course: String) -> float:
	var c := counts(course)
	var total: int = c[STATUS_ASISTENCIA] + c[STATUS_RETARDO] + c[STATUS_FALTA]
	var att := 1.0
	if total > 0:
		att = (c[STATUS_ASISTENCIA] + 0.5 * c[STATUS_RETARDO]) / float(total)
	var task_list: Dictionary = COURSES[course]["tasks"]
	var done := 0
	for t in task_list:
		if tasks_done.has(course + "/" + t):
			done += 1
	var task_ratio := 1.0 if task_list.is_empty() else done / float(task_list.size())
	return snappedf(10.0 * (0.5 * att + 0.5 * task_ratio), 0.1)

func at_risk(course: String) -> bool:
	return grade(course) < 6.0 or counts(course)[STATUS_FALTA] >= 2

## Texto de resumen por materia (Lince y pantalla final).
func summary_text() -> String:
	var lines: PackedStringArray = []
	for course in COURSES:
		var c := counts(course)
		var line := "%s (%s)\n   Asistencias: %d · Retardos: %d · Faltas: %d\n   Calificación parcial: %.1f" % [
			COURSES[course]["name"], COURSES[course]["teacher"],
			c[STATUS_ASISTENCIA], c[STATUS_RETARDO], c[STATUS_FALTA], grade(course)]
		if at_risk(course):
			line += "  ⚠ En riesgo de reprobar"
		lines.append(line)
	return "\n".join(lines)
