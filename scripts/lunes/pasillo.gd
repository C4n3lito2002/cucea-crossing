extends Location

## Pasillo de un edificio con 8 puertas (101-108). Reutilizable: Mission.pasillo_* dice qué edificio es,
## cuál puerta es la correcta, a dónde lleva y a dónde se sale. Solo la puerta correcta abre el salón.

const WRONG_DOOR_LINES := {
	101: "Aula %s: una clase de Contabilidad. No es la mía.",
	102: "Aula %s: está cerrada con llave.",
	103: "Aula %s: dan una clase de Mercadotecnia. Me equivoqué.",
	104: "Aula %s: está vacía, con las sillas apiladas.",
	105: "Aula %s: está vacía, con las sillas apiladas.",
	106: "Aula %s: hay un examen en curso. Mejor salgo en silencio.",
	107: "Aula %s: es un laboratorio de física. Mi salón no es.",
	108: "Aula %s: es la sala de maestros. Definitivamente no.",
}

var _edificio := "L"
var _correcta := "L-104"

func _init() -> void:
	indoor = true

func _build() -> void:
	_edificio = Mission.pasillo_edificio
	_correcta = Mission.pasillo_puerta
	location_name = "Edificio %s · Pasillo" % _edificio
	set_spawn(Vector3(0, 1.0, 16.5), 0.0)
	room("Pasillo", Vector3.ZERO, Vector3(6, 3.2, 40), Color(0.82, 0.8, 0.75), Color(0.55, 0.55, 0.58))
	for z in [15.0, 5.0, -5.0, -15.0]:
		add_light(Vector3(0, 2.8, z), 1.0, 11.0)
	sign_text("EDIFICIO %s\nAulas %s-101 a %s-108" % [_edificio, _edificio, _edificio], Vector3(0, 2.4, -19.5), 0, 40)

	# Puerta de salida (extremo sur): regresa al exterior
	box("PuertaSalida", Vector3(0, 1.1, 19.85), Vector3(1.6, 2.2, 0.12), Color(0.3, 0.2, 0.12), false)
	sign_text("SALIDA", Vector3(0, 2.6, 19.7), 180.0, 48)
	var zs := zone("ZonaSalida", Vector3(0, 1.2, 19.2), Vector3(3.0, 2.5, 1.4), "Salir del edificio")
	zs.interacted.connect(_on_salir)

	# Andrés (NPC opcional): el rival académico
	npc("Andrés", Vector3(-1.5, 0.9, 10.0), Color(0.3, 0.35, 0.45))
	var za := zone("ZonaAndres", Vector3(-1.5, 1.2, 10.0), Vector3(3.0, 2.5, 3.0), "Hablar con Andrés")
	za.interacted.connect(_on_andres)

	# Puertas: pares izquierda/derecha por cada z (101/102 cerca de la entrada, 107/108 al fondo)
	var n := 101
	for zp in [14.0, 4.0, -6.0, -16.0]:
		_door(n, -1, zp)     # izquierda (pared oeste)
		_door(n + 1, 1, zp)  # derecha (pared este)
		n += 2

func _door(number: int, side: int, zp: float) -> void:
	var code := "%s-%d" % [_edificio, number]
	var x := side * 2.78
	box("Puerta" + code, Vector3(x, 1.1, zp), Vector3(0.12, 2.2, 1.3), Color(0.4, 0.28, 0.16), false)
	sign_text(code, Vector3(x - side * 0.1, 2.6, zp), -90.0 * side, 64)
	var zn := zone("Zona" + code, Vector3(side * 1.9, 1.2, zp), Vector3(2.2, 2.4, 2.4), "Abrir puerta " + code)
	zn.interacted.connect(_on_door.bind(code, number))

func _start() -> void:
	GameUI.toast("Busca el aula %s" % _correcta)

func _on_door(_p, code: String, number: int) -> void:
	if code == _correcta:
		Mission.travel(Mission.pasillo_escena)
	else:
		await GameUI.show_dialogue([WRONG_DOOR_LINES.get(number, "No es mi salón (%s).") % code])

func _on_salir(_p) -> void:
	Mission.travel_to(Mission.pasillo_salida, Mission.pasillo_salida_spawn, 180.0)

func _on_andres(_p) -> void:
	await GameUI.show_dialogue([
		{"who": "Andrés", "text": "¿Apenas llegas? Yo ya estoy aquí desde las 7:30. Así se gana el primer lugar."},
		{"who": "Andrés", "text": "La %s está más adelante. Si es que alcanzas a entrar." % _correcta},
	])
