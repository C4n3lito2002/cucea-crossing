class_name DistanciaLOD
extends RefCounted

## Recorte por distancia (`visibility_range_end`) de la micro-geometría: manijas y marcos de puertas, laptops, tazas, folletos, bebederos,
## libros y mobiliario interior. Fuera del rango el motor ni siquiera envía la malla al render. Rangos escalonados de 25 a 45 m:
const FOLLETOS := 25.0
const DETALLE_MENUDO := 30.0     # laptops, cuadernos, tazas
const PUERTAS := 35.0            # manijas, marcos y placas de las puertas
const MOBILIARIO := 45.0         # bebederos, botes de reciclaje, libros, instrumentos
const CELDA := 24.0              # tamaño de la celda con que se agrupan los MultiMesh (el rango se mide al centro de su AABB)
const MARGEN := 3.0

## Aplica el rango a `nodo` y a todo lo que cuelga de él (MeshInstance3D, Label3D, MultiMeshInstance3D...). Devuelve cuántas geometrías tocó.
static func detalle(nodo: Node, fin: float, margen := MARGEN) -> int:
	var n := 0
	if nodo is GeometryInstance3D:
		_poner(nodo as GeometryInstance3D, fin, margen)
		n += 1
	for h in nodo.find_children("*", "GeometryInstance3D", true, false):
		_poner(h as GeometryInstance3D, fin, margen)
		n += 1
	return n

static func _poner(g: GeometryInstance3D, fin: float, margen: float) -> void:
	g.visibility_range_end = fin
	g.visibility_range_end_margin = margen
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

## Cuántas geometrías con rango (≥ 1 m) hay bajo `nodo`; y el mayor rango (pruebas).
static func contar(nodo: Node) -> Dictionary:
	var c := 0
	var mayor := 0.0
	var todos := nodo.find_children("*", "GeometryInstance3D", true, false)
	if nodo is GeometryInstance3D:
		todos.append(nodo)
	for h in todos:
		var f := (h as GeometryInstance3D).visibility_range_end
		if f > 0.0:
			c += 1
			mayor = maxf(mayor, f)
	return {"con_rango": c, "total": todos.size(), "mayor": mayor}
