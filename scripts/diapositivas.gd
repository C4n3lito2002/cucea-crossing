class_name Diapositivas
extends RefCounted

## Diapositivas estilizadas generadas por código (sin archivos): gráfica de barras, red de nodos, diagrama de flujo y gráfica de línea,
## con una paleta azul de CUCEA. Se usan en la pantalla de proyección del salón y en la pantalla grande del Aula Magna; el salón las
## cambia cada pocos segundos. 512×288 px, sin texto (el título va aparte como Label3D).

const W := 512
const H := 288

static var _cache: Dictionary = {}      # dia*10+i -> ImageTexture

static func total() -> int:
	return 4

## Diapositiva `i` (0-3) del día de la semana `dia` (0 lunes ... 4 viernes): cada día tiene su color de acento y sus propios datos.
static func textura(i: int, dia := 0) -> ImageTexture:
	var d := posmod(dia, 5)
	var k := d * 10 + (i % total())
	if not _cache.has(k):
		_cache[k] = ImageTexture.create_from_image(_generar(i % total(), d))
	return _cache[k]

static func _fondo(img: Image, a: Color, b: Color) -> void:
	for y in H:
		var c := a.lerp(b, float(y) / H)
		for x in W:
			img.set_pixel(x, y, c)

static func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	img.fill_rect(Rect2i(x0, y0, maxi(x1 - x0, 1), maxi(y1 - y0, 1)), c)

static func _linea(img: Image, a: Vector2, b: Vector2, c: Color, grosor := 2) -> void:
	var n := int(a.distance_to(b))
	for i in n + 1:
		var p := a.lerp(b, float(i) / maxf(n, 1))
		_rect(img, int(p.x) - grosor / 2, int(p.y) - grosor / 2, int(p.x) + grosor, int(p.y) + grosor, c)

static func _disco(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if x >= 0 and y >= 0 and x < W and y < H and (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
				img.set_pixel(x, y, c)

static func _generar(i: int, dia: int) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 500 + i + dia * 37
	var acentos := [Color(0.12, 0.3, 0.7), Color(0.1, 0.5, 0.35), Color(0.4, 0.22, 0.65), Color(0.78, 0.4, 0.1), Color(0.7, 0.16, 0.3)]
	var azul: Color = acentos[dia]
	var cian := Color(0.3, 0.8, 0.95).lerp(azul.lightened(0.4), 0.35)
	var ambar := Color(1.0, 0.75, 0.3)
	_fondo(img, Color(0.04, 0.09, 0.2), Color(0.08, 0.16, 0.34))
	_rect(img, 0, 0, W, 34, azul)                  # barra de título
	_rect(img, 18, 12, 150, 22, Color(1, 1, 1, 1))
	match i:
		0:   # gráfica de barras
			_linea(img, Vector2(50, 250), Vector2(480, 250), Color(0.7, 0.8, 1.0), 2)
			_linea(img, Vector2(50, 60), Vector2(50, 250), Color(0.7, 0.8, 1.0), 2)
			for k in 7:
				var alto := rng.randi_range(50, 170)
				_rect(img, 70 + k * 58, 250 - alto, 70 + k * 58 + 40, 250, cian if k % 2 == 0 else ambar)
		1:   # red de nodos
			var nodos: Array[Vector2] = []
			for k in 9:
				nodos.append(Vector2(rng.randi_range(60, 450), rng.randi_range(70, 250)))
			for k in nodos.size():
				for j in range(k + 1, nodos.size()):
					if nodos[k].distance_to(nodos[j]) < 150:
						_linea(img, nodos[k], nodos[j], Color(0.45, 0.65, 1.0), 2)
			for n in nodos:
				_disco(img, int(n.x), int(n.y), 14, ambar)
				_disco(img, int(n.x), int(n.y), 8, Color(1, 0.95, 0.8))
		2:   # diagrama de flujo
			for k in 4:
				var x := 40 + k * 118
				_rect(img, x, 120, x + 90, 180, azul.lightened(0.15 * k))
				_rect(img, x + 4, 124, x + 86, 128, cian)
				if k < 3:
					_linea(img, Vector2(x + 92, 150), Vector2(x + 114, 150), Color.WHITE, 3)
					_rect(img, x + 106, 144, x + 116, 156, Color.WHITE)
			_rect(img, 40, 210, 470, 222, Color(0.3, 0.45, 0.8))
			_rect(img, 40, 210, 40 + rng.randi_range(150, 380), 222, ambar)
		_:   # gráfica de línea con puntos
			var prev := Vector2(60, 200)
			_linea(img, Vector2(50, 250), Vector2(480, 250), Color(0.7, 0.8, 1.0), 2)
			for k in 8:
				var p := Vector2(60 + k * 58, rng.randi_range(80, 220))
				if k > 0:
					_linea(img, prev, p, cian, 3)
				_disco(img, int(p.x), int(p.y), 7, ambar)
				prev = p
	return img

## Garabatos de marcador sobre el pintarrón (1 textura 256×96 en blanco con trazos de colores).
static func pintarron() -> ImageTexture:
	var img := Image.create(256, 96, false, Image.FORMAT_RGB8)
	img.fill(Color(0.97, 0.97, 0.98))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for fila in 4:
		var y := 16 + fila * 20
		var x := 14
		var col: Color = [Color(0.1, 0.15, 0.6), Color(0.1, 0.1, 0.12), Color(0.75, 0.15, 0.15), Color(0.1, 0.5, 0.25)][fila]
		for k in rng.randi_range(5, 9):
			var largo := rng.randi_range(14, 36)
			_linea(img, Vector2(x, y + rng.randi_range(-2, 2)), Vector2(x + largo, y + rng.randi_range(-3, 3)), col, 2)
			x += largo + rng.randi_range(6, 12)
			if x > 230:
				break
	_linea(img, Vector2(150, 84), Vector2(238, 40), Color(0.1, 0.15, 0.6), 2)
	return ImageTexture.create_from_image(img)
