extends PlazaCampus

## Martes, escena 1: plaza del campus. Diego te enseña 3 lugares antes de la clase.

const LUGARES := {
	"dechefs": "De Chef's: aquí venden los mejores chilaquiles. Ojo, a las 10 se llena.",
	"caffe": "Caffe O Le: el café que salva cualquier examen. Los viernes hay fila.",
	"cyber": "El Ciber Jardín: donde todos se sientan entre clases. Si ves a alguien dormido, es normal.",
}

var _visitados := 0

func _init() -> void:
	location_name = "CUCEA · Plaza · Martes"

func _populate() -> void:
	zona_edificio.enabled = false  # se habilita al terminar el tour
	var pos := cerca_entrada()
	npc("Diego", pos, Color(0.95, 0.65, 0.2))
	var zd := zone("ZonaDiego", pos + Vector3(0, 0.3, 0), Vector3(3.0, 2.5, 3.0), "Hablar con Diego")
	zd.interacted.connect(_on_diego)

	# Los tres lugares del tour están sobre la ruta al Edificio L
	var chefs := palapa("de_chefs")
	var caffe := palapa("caffe_o_le")
	var cyber := punto("5")
	_lugar("dechefs", Vector3(chefs["x"] - 9.0, 1.2, chefs["z"]), "Ver De Chef's")
	_lugar("caffe", Vector3(caffe["x"] - 9.0, 1.2, caffe["z"]), "Ver Caffe O Le")
	_lugar("cyber", Vector3(cyber["x"] - 12.0, 1.2, cyber["z"]), "Ver el Ciber Jardín")
	# partida cargada: restaura los lugares ya visitados
	for id in ["dechefs", "caffe", "cyber"]:
		if Mission.has_flag("tour_" + id):
			_visitados += 1
			(get_node("Zona_" + id) as InteractionZone).enabled = false

func _lugar(id: String, pos: Vector3, prompt: String) -> void:
	var z := zone("Zona_" + id, pos, Vector3(6.0, 2.5, 8.0), prompt)
	z.one_shot = true
	z.interacted.connect(_on_lugar.bind(id))

func _start() -> void:
	if not Mission.has_flag("intro_martes"):
		Mission.set_flag("intro_martes")
		await GameUI.show_dialogue([
			"Martes, 7:15. Tengo hasta las 8:00 para llegar a la clase de la Profa. Carmen.",
			{"who": "Diego", "text": "¡Eh, el nuevo! Tenemos media hora antes de clase. Te enseño tres lugares que debes conocer."},
		])
	_actualizar_objetivo()

func _actualizar_objetivo() -> void:
	if _visitados < 3:
		Mission.set_objective("Conoce los 3 lugares con Diego (%d/3). Clase a las 8:00 en el L-104" % _visitados)
	else:
		Mission.set_objective("Ve al Edificio L, aula L-104 (la clase empieza a las 8:00)")
		zona_edificio.enabled = true

func _on_diego(_p) -> void:
	await GameUI.show_dialogue([{"who": "Diego", "text": "Del otro lado del andador están De Chef's, Caffe O Le y el Cyberjardín. ¡Ve a verlos de camino al Edificio L!"}])

func _on_lugar(_p, id: String) -> void:
	_visitados += 1
	Mission.set_flag("tour_" + id)
	await GameUI.show_dialogue([{"who": "Diego", "text": LUGARES[id]}])
	_actualizar_objetivo()
	if _visitados == 3:
		await GameUI.show_dialogue([{"who": "Diego", "text": "Listo, ya conoces lo básico. Ahora a clase: la Profa. Carmen es muy puntual."}])

func _on_entrar_edificio() -> void:
	Mission.set_pasillo("L", "L-104", Mission.SCENE_MARTES_SALON, Mission.SCENE_MARTES_CAMPUS, salida_modulo("L"))
	Mission.travel(Mission.SCENE_PASILLO)
