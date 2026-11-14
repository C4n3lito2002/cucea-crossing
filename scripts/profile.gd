extends Node

## Autoload "Profile": datos del personaje del jugador (nombre, carrera, apariencia). Se guardan con la partida.

const APARIENCIA_BASE := {
	"piel": 1, "pelo_estilo": 0, "pelo_color": 1, "complexion": 1, "estatura": 1,
	"lentes": 0, "camisa": 1, "pantalon": 0, "mochila": 0, "prenda": 0, "mochila_estilo": 0,
}

## Ítems de la Tienda Lince que el jugador ya canjeó (estilo y funcionales); se guardan con el perfil.
var inventario: Array[String] = []

func tiene(id: String) -> bool:
	return inventario.has(id)

func agregar(id: String) -> void:
	if not inventario.has(id):
		inventario.append(id)

var nombre := "Estudiante"
var carrera := "ti"
var apariencia: Dictionary = APARIENCIA_BASE.duplicate()

func reset() -> void:
	nombre = "Estudiante"
	carrera = "ti"
	apariencia = APARIENCIA_BASE.duplicate()
	inventario.clear()

func aleatorio(rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	return {
		"piel": r.randi_range(0, Avatar.PIEL.size() - 1), "pelo_estilo": r.randi_range(0, Avatar.ESTILOS_PELO.size() - 1),
		"pelo_color": r.randi_range(0, Avatar.PELO.size() - 1), "complexion": r.randi_range(0, 2), "estatura": r.randi_range(0, 2),
		"lentes": (r.randi_range(1, 2) if r.randf() < 0.4 else 0), "camisa": r.randi_range(0, Avatar.CAMISA.size() - 1),
		"pantalon": r.randi_range(0, Avatar.PANTALON.size() - 1), "mochila": r.randi_range(0, Avatar.MOCHILA.size() - 1),
	}

func to_dict() -> Dictionary:
	return {"nombre": nombre, "carrera": carrera, "apariencia": apariencia.duplicate(), "inventario": inventario.duplicate()}

func from_dict(d: Dictionary) -> void:
	nombre = String(d.get("nombre", "Estudiante"))
	carrera = String(d.get("carrera", "ti"))
	inventario.clear()
	for id in d.get("inventario", []):
		inventario.append(String(id))
	apariencia = APARIENCIA_BASE.duplicate()
	var a: Dictionary = d.get("apariencia", {})
	for k in a:
		apariencia[k] = a[k]
	if typeof(apariencia["lentes"]) == TYPE_BOOL:   # partidas viejas guardaban un booleano (lentes oscuros)
		apariencia["lentes"] = 2 if apariencia["lentes"] else 0
