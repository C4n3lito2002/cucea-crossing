class_name CredencialLince
extends Control

## Credencial Digital Lince (pestaña «Credencial» del celular): tarjeta de estudiante con foto estilizada, nombre, carrera, código y un código QR
## generado a partir del código del estudiante (determinista: el mismo alumno siempre da el mismo QR). `progreso` (0..1) dibuja la línea verde del escaneo.

const N := 25

var semilla := 1
var progreso := -1.0         # < 0 = sin escaneo en curso
var aceptada := false

static func codigo_de(nombre: String, carrera: String) -> String:
	var h := absi(("%s|%s" % [nombre, carrera]).hash())
	return "2%08d" % (h % 100000000)

static func carrera_larga(c: String) -> String:
	return {"ti": "Tecnologías de Información", "adm": "Administración", "cp": "Contaduría Pública", "eco": "Economía", "mkt": "Mercadotecnia"}.get(c, "Tecnologías de Información")

func configurar(nombre: String, carrera: String) -> void:
	semilla = absi(codigo_de(nombre, carrera).hash())
	custom_minimum_size = Vector2(210, 210)
	queue_redraw()

func _en_buscador(x: int, y: int) -> bool:
	return (x < 8 and y < 8) or (x >= N - 8 and y < 8) or (x < 8 and y >= N - 8)

func _draw() -> void:
	var m := minf(size.x, size.y) / float(N)
	draw_rect(Rect2(Vector2.ZERO, Vector2(m * N, m * N)), Color.WHITE)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for y in N:
		for x in N:
			var oscuro := rng.randf() < 0.48
			if not _en_buscador(x, y) and oscuro:
				draw_rect(Rect2(Vector2(x, y) * m, Vector2(m, m)), Color(0.05, 0.05, 0.08))
	for esq in [Vector2i(0, 0), Vector2i(N - 7, 0), Vector2i(0, N - 7)]:
		draw_rect(Rect2(Vector2(esq) * m, Vector2(7, 7) * m), Color(0.05, 0.05, 0.08))
		draw_rect(Rect2((Vector2(esq) + Vector2(1, 1)) * m, Vector2(5, 5) * m), Color.WHITE)
		draw_rect(Rect2((Vector2(esq) + Vector2(2, 2)) * m, Vector2(3, 3) * m), Color(0.05, 0.05, 0.08))
	if progreso >= 0.0:
		var y_l := progreso * m * N
		draw_rect(Rect2(Vector2(0, y_l - 2), Vector2(m * N, 4)), Color(0.2, 1.0, 0.45, 0.85))
	if aceptada:
		draw_rect(Rect2(Vector2.ZERO, Vector2(m * N, m * N)), Color(0.2, 1.0, 0.45, 0.35))
