class_name Texturas
extends RefCounted

## Materiales procedurales estilizados (sin archivos del juego): para cada tipo se generan TRES mapas a partir de un mismo
## campo de alturas: albedo (detalle en gris que MULTIPLICA el color del material, así se conservan los colores del
## campus), normal (juntas hundidas, relieve del adoquín, veta de la madera, micro-relieve del pasto) y rugosidad. Se
## proyectan en coordenadas del mundo (triplanar), por lo que sirven en cajas de cualquier tamaño y en MultiMesh.
## Los mapas se guardan en caché de disco (user://texcache) y en memoria; se omiten en calidad Baja.
## Los materiales "mojables" (andadores, adoquín, asfalto) reducen su rugosidad y se oscurecen cuando llueve.

const TAM := 256
const VERSION := 3
## metros del mundo que cubre una repetición de cada textura
const METROS := {"pasto": 7.0, "concreto": 4.0, "loseta": 3.0, "adoquin": 2.0, "madera": 2.0, "tierra": 5.0, "asfalto": 3.0}
## intensidad del relieve de cada tipo
const RELIEVE := {"pasto": 2.2, "concreto": 3.0, "loseta": 4.0, "adoquin": 5.0, "madera": 3.0, "tierra": 4.5, "asfalto": 1.5}

static var _cache: Dictionary = {}      # tipo -> {albedo, normal, rough} (ImageTexture)
static var _mojables: Array = []        # StandardMaterial3D que reaccionan a la lluvia
static var _registro: Array = []        # {mat, tipo}: todos los materiales con textura, para el cambio de calidad en caliente
static var _mojado := -1.0

static func activas() -> bool:
	return Settings.calidad > 0

static func mapas(tipo: String) -> Dictionary:
	if _cache.has(tipo):
		return _cache[tipo]
	var imgs := _cargar_o_generar(tipo)
	var res := {}
	for k in imgs:
		var im: Image = imgs[k]
		im.generate_mipmaps()
		res[k] = ImageTexture.create_from_image(im)
	_cache[tipo] = res
	return res

## Aplica el material `tipo` al StandardMaterial3D con proyección triplanar en el mundo. Se registra siempre: al cambiar la
## calidad en Opciones, `refrescar()` pone o quita las texturas de todos los materiales registrados al instante.
static func aplicar_material(mat: StandardMaterial3D, tipo: String, mojable := false) -> void:
	if not METROS.has(tipo):
		return
	_registro.append({"mat": mat, "tipo": tipo})
	if mojable:
		mat.set_meta("base_color", mat.albedo_color)
		_mojables.append(mat)
	_poner(mat, tipo, activas())

static func _poner(mat: StandardMaterial3D, tipo: String, act: bool) -> void:
	if act:
		var m := mapas(tipo)
		mat.albedo_texture = m["albedo"]
		mat.normal_enabled = true
		mat.normal_texture = m["normal"]
		mat.normal_scale = 1.0
		mat.roughness_texture = m["rough"]
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE / float(METROS[tipo])
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if not mat.has_meta("base_color"):
			mat.roughness = 1.0
	else:
		mat.albedo_texture = null
		mat.normal_enabled = false
		mat.normal_texture = null
		mat.roughness_texture = null
		mat.uv1_triplanar = false
		mat.uv1_world_triplanar = false
		mat.uv1_scale = Vector3.ONE
		if not mat.has_meta("base_color"):
			mat.roughness = 1.0

## Pone o quita las texturas PBR de todos los materiales registrados y de los parches de tierra según la calidad actual.
static func refrescar(arbol: SceneTree) -> void:
	var act := activas()
	var vivos: Array = []
	for r in _registro:
		if is_instance_valid(r["mat"]):
			vivos.append(r)
			_poner(r["mat"], r["tipo"], act)
	_registro = vivos
	if arbol != null:
		for mi in arbol.get_nodes_in_group("parche_tierra"):
			preparar_parche(mi)

static func n_registrados() -> int:
	return _registro.size()

## Parche de tierra: se crea siempre pero solo se ve (y genera sus mapas) si las texturas están activas.
static func preparar_parche(mi: MeshInstance3D) -> void:
	var act := activas()
	if act and (mi.mesh as PlaneMesh).material == null:
		(mi.mesh as PlaneMesh).material = material_tierra(mi.get_meta("rect"), float(mi.get_meta("desvanece")))
	mi.visible = act

## Aplica la textura a la malla de un cuerpo creado con Location.box().
static func aplicar(cuerpo: Node, tipo: String, mojable := false) -> void:
	for h in cuerpo.get_children():
		if h is MeshInstance3D and h.material_override is StandardMaterial3D:
			aplicar_material(h.material_override as StandardMaterial3D, tipo, mojable)

## Piso mojado: 0 seco .. 1 empapado. Baja la rugosidad, sube el brillo especular y oscurece el color.
static func set_mojado(h: float) -> void:
	if absf(h - _mojado) < 0.01:
		return
	_mojado = h
	var vivos: Array = []
	for m in _mojables:
		if is_instance_valid(m):
			vivos.append(m)
			var base: Color = m.get_meta("base_color", Color.WHITE)
			m.roughness = lerpf(1.0, 0.5, h)   # concreto húmedo: brillo suave con el reflejo del cielo; los espejos son los charcos (rugosidad 0.04)
			m.metallic_specular = lerpf(0.5, 0.95, h)
			m.albedo_color = base.lerp(base * Color(0.72, 0.74, 0.78), h)
	_mojables = vivos

static func reiniciar_escena() -> void:
	_mojables.clear()
	_mojado = -1.0

static func rugosidad_mojable_media() -> float:
	var s := 0.0
	var n := 0
	for m in _mojables:
		if is_instance_valid(m):
			s += (m as StandardMaterial3D).roughness
			n += 1
	return s / float(n) if n > 0 else 1.0

static func n_mojables() -> int:
	return _mojables.size()

# ---------------------------------------------------------------- viento en la vegetación

const SHADER_ARBOL := """
shader_type spatial;
global uniform float viento;
global uniform float sol_bajo;     // 0 sol alto o noche .. 1 sol rasante: lo calcula CicloDia
uniform vec3 color_base : source_color = vec3(1.0);
uniform float rugosidad = 0.9;
varying vec3 vcolor;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float altura = clamp(wp.y / 7.0, 0.0, 1.0);
	float fase = wp.x * 0.21 + wp.z * 0.17;
	float t = TIME * (1.1 + viento * 2.2);
	float amp = (0.04 + 0.5 * viento) * altura * altura * 2.0;
	vec3 off = vec3(sin(t + fase) + 0.4 * sin(t * 2.3 + fase * 1.7), 0.0, 0.6 * cos(t * 0.9 + fase * 1.3)) * amp;
	VERTEX += (vec4(off, 0.0) * MODEL_MATRIX).xyz;
	vcolor = COLOR.rgb;
}
void fragment() {
	ALBEDO = color_base * vcolor;
	ROUGHNESS = rugosidad;
	// follaje traslúcido: con el sol rasante las hojas dejan pasar la luz cálida y brilla el borde (contraluz)
	BACKLIGHT = color_base * vcolor * vec3(1.0, 0.72, 0.38) * (0.18 + 1.5 * sol_bajo);
	RIM = 0.75 * sol_bajo;
	RIM_TINT = 0.9;
}
"""

const SHADER_SETO := """
shader_type spatial;
global uniform float viento;
global uniform float sol_bajo;
uniform vec3 color_base : source_color = vec3(0.16, 0.38, 0.2);
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float arriba = smoothstep(0.0, 0.45, VERTEX.y);
	float fase = wp.x * 0.5 + wp.z * 0.7;
	float t = TIME * (2.0 + viento * 3.0);
	float amp = (0.015 + 0.12 * viento) * arriba;
	VERTEX += vec3(sin(t + fase) + 0.5 * sin(t * 2.7 + fase * 2.1), 0.0, cos(t * 1.3 + fase)) * amp;
}
void fragment() {
	ALBEDO = color_base;
	ROUGHNESS = 0.95;
	BACKLIGHT = color_base * vec3(1.0, 0.75, 0.4) * (0.15 + 1.2 * sol_bajo);
	RIM = 0.55 * sol_bajo;
	RIM_TINT = 0.9;
}
"""

const SHADER_PALAPA := """
shader_type spatial;
global uniform float viento;
uniform vec3 color_base : source_color = vec3(0.72, 0.25, 0.15);
void vertex() {
	float borde = smoothstep(0.2, -1.0, VERTEX.y);
	float ang = atan(VERTEX.z, VERTEX.x);
	float t = TIME * (1.6 + viento * 2.5);
	float amp = (0.02 + 0.12 * viento) * borde;
	VERTEX.y += sin(t + ang * 4.0) * amp;
	VERTEX.xz *= 1.0 + 0.012 * sin(t * 0.8 + ang * 3.0) * borde * (1.0 + 4.0 * viento);
}
void fragment() {
	ALBEDO = color_base;
	ROUGHNESS = 0.9;
}
"""

static var _shader_seto: Shader
static var _shader_palapa: Shader

static func material_seto(color: Color) -> ShaderMaterial:
	if _shader_seto == null:
		_shader_seto = Shader.new()
		_shader_seto.code = SHADER_SETO
	var m := ShaderMaterial.new()
	m.shader = _shader_seto
	m.set_shader_parameter("color_base", color)
	return m

static func material_palapa(color: Color) -> ShaderMaterial:
	if _shader_palapa == null:
		_shader_palapa = Shader.new()
		_shader_palapa.code = SHADER_PALAPA
	var m := ShaderMaterial.new()
	m.shader = _shader_palapa
	m.set_shader_parameter("color_base", color)
	return m

static var _shader_arbol: Shader

## Material de árbol (tronco o copa) que se mece con el viento global (`Clima` actualiza el parámetro "viento").
static func material_arbol(color_base: Color) -> ShaderMaterial:
	if _shader_arbol == null:
		_shader_arbol = Shader.new()
		_shader_arbol.code = SHADER_ARBOL
	var m := ShaderMaterial.new()
	m.shader = _shader_arbol
	m.set_shader_parameter("color_base", color_base)
	return m

# ---------------------------------------------------------------- terreno de tierra con borde suave

const SHADER_TIERRA := """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 rect;          // x0, z0, x1, z1 (mundo)
uniform float desvanece = 6.0;
uniform float metros = 5.0;
uniform vec3 tinte : source_color = vec3(0.78, 0.62, 0.45);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = wp.xz / metros;
	vec2 uv2 = wp.xz / (metros * 2.7) + vec2(0.37, 0.61);
	vec3 a = texture(albedo_tex, uv).rgb * texture(albedo_tex, uv2).rgb * 1.5;
	ALBEDO = a * tinte;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	ROUGHNESS = texture(rough_tex, uv).r;
	float e = min(min(wp.x - rect.x, rect.z - wp.x), min(wp.z - rect.y, rect.w - wp.z));
	ALPHA = smoothstep(0.0, desvanece, e);
}
"""

static var _shader_tierra: Shader

## Material del terreno de tierra/grava con mapa de normales y transición suave (alfa) hacia el terreno vecino.
static func material_tierra(rect: Rect2, desvanece := 6.0) -> ShaderMaterial:
	if _shader_tierra == null:
		_shader_tierra = Shader.new()
		_shader_tierra.code = SHADER_TIERRA
	var m := ShaderMaterial.new()
	m.shader = _shader_tierra
	var mp := mapas("tierra")
	m.set_shader_parameter("albedo_tex", mp["albedo"])
	m.set_shader_parameter("normal_tex", mp["normal"])
	m.set_shader_parameter("rough_tex", mp["rough"])
	m.set_shader_parameter("rect", Vector4(rect.position.x, rect.position.y, rect.end.x, rect.end.y))
	m.set_shader_parameter("desvanece", desvanece)
	m.set_shader_parameter("metros", float(METROS["tierra"]))
	return m

# ---------------------------------------------------------------- generación

static func _ruido(freq: float, semilla: int) -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.seed = semilla
	n.fractal_octaves = 3
	return n.get_seamless_image(TAM, TAM)

static func _cargar_o_generar(tipo: String) -> Dictionary:
	var dir := "user://texcache_v%d" % VERSION
	var res := {}
	var ok := true
	for k in ["albedo", "normal", "rough"]:
		var ruta := "%s/%s_%s.png" % [dir, tipo, k]
		var im := Image.load_from_file(ruta) if FileAccess.file_exists(ruta) else null
		if im == null or im.get_width() != TAM:
			ok = false
			break
		res[k] = im
	if ok:
		return res
	res = _generar(tipo)
	DirAccess.make_dir_recursive_absolute(dir)
	for k in res:
		(res[k] as Image).save_png("%s/%s_%s.png" % [dir, tipo, k])
	return res

static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func _generar(tipo: String) -> Dictionary:
	var grande := _ruido(0.012, 3)
	var fino := _ruido(0.09, 7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + tipo.length() * 7
	var azar: Array[float] = []
	for i in 256:
		azar.append(rng.randf())
	var alb := Image.create(TAM, TAM, false, Image.FORMAT_RGB8)
	var rug := Image.create(TAM, TAM, false, Image.FORMAT_RGB8)
	var alt := PackedFloat32Array()
	alt.resize(TAM * TAM)
	for y in TAM:
		for x in TAM:
			var g := grande.get_pixel(x, y).r
			var f := fino.get_pixel(x, y).r
			var c := Color.WHITE
			var r := 0.9
			var h := 0.5
			match tipo:
				"pasto":
					var v := 0.74 + 0.16 * g + 0.2 * (f - 0.5)
					c = Color(v * 0.97, v * 1.03, v * 0.9)
					h = f * 0.8 + 0.2 * g
					r = 1.0
				"concreto":
					var v2 := 0.86 + 0.09 * g + 0.07 * (f - 0.5)
					var d := mini(x % 128, y % 128)    # juntas de dilatación cada 2 m
					var surco := _smooth(0.0, 3.5, float(d))
					v2 *= lerpf(0.7, 1.0, surco)
					c = Color(v2, v2, v2)
					h = surco * 0.85 + 0.1 * f
					r = lerpf(1.0, 0.82 + 0.08 * f, surco)
				"loseta":
					var tx := x / 64
					var ty := y / 64
					var d3 := mini(x % 64, y % 64)     # losetas de 0.75 m
					var surco3 := _smooth(0.0, 3.5, float(d3))
					var v3 := (0.88 + 0.06 * g + 0.04 * (f - 0.5) + (azar[(tx * 5 + ty * 11) % 256] - 0.5) * 0.1) * lerpf(0.7, 1.0, surco3)
					c = Color(v3, v3, v3 * 0.99)
					h = surco3 * 0.8 + 0.08 * g
					r = lerpf(0.95, 0.5 + 0.12 * f + 0.1 * azar[(tx * 3 + ty * 7) % 256], surco3)
				"adoquin":
					var fila := y / 32
					var xo := (x + (fila % 2) * 32) % TAM
					var col := xo / 64
					var dx := mini(xo % 64, 64 - xo % 64)
					var dy := mini(y % 32, 32 - y % 32)
					var borde := _smooth(0.0, 5.0, float(mini(dx, dy)))   # cada adoquín es un domo suave
					var ale := azar[(fila * 13 + col * 7) % 256]
					var v4 := (0.82 + (ale - 0.5) * 0.3 + 0.08 * (f - 0.5)) * lerpf(0.55, 1.0, borde)
					c = Color(v4, v4 * 0.97, v4 * 0.94)
					h = borde * (0.75 + 0.2 * ale) + 0.05 * f
					r = lerpf(1.0, 0.8 + 0.15 * ale, borde)
				"madera":
					var tabla := y / 32
					var veta := 0.5 + 0.5 * sin(float(y) * 0.5 + 6.0 * g + float(x) * 0.015)
					var gap := _smooth(0.0, 2.5, float(y % 32))
					var v5 := (0.78 + (azar[(tabla * 17) % 256] - 0.5) * 0.18 + 0.1 * veta * (f * 0.6 + 0.4)) * lerpf(0.5, 1.0, gap)
					c = Color(v5, v5 * 0.95, v5 * 0.9)
					h = gap * 0.7 + veta * 0.25
					r = 0.68 + 0.1 * veta + 0.1 * azar[(tabla * 5) % 256]
					r = lerpf(1.0, r, gap)
				"tierra":
					var v6 := 0.62 + 0.28 * g + 0.25 * (f - 0.5)
					var guijarro := azar[(x / 6 * 7 + y / 6 * 13) % 256]
					var lx := float(x % 6) - 2.5
					var ly := float(y % 6) - 2.5
					var bump := 0.0
					if guijarro > 0.72:
						bump = maxf(0.0, 1.0 - (lx * lx + ly * ly) / 6.5)
						v6 = lerpf(v6, 0.8 + 0.15 * guijarro, bump * 0.6)
					c = Color(v6, v6 * 0.95, v6 * 0.9)
					h = 0.5 * f + 0.3 * g + 0.5 * bump
					r = 1.0 - 0.15 * bump
				"asfalto":
					var v7 := 0.6 + 0.1 * g + 0.22 * (f - 0.5)
					if azar[(x * 3 + y * 5) % 256] > 0.93:
						v7 += 0.12   # grava suelta
					c = Color(v7, v7, v7 * 1.02)
					h = f * 0.7 + 0.3 * g
					r = 0.85 + 0.1 * f
			alb.set_pixel(x, y, c)
			rug.set_pixel(x, y, Color(r, r, r))
			alt[y * TAM + x] = h
	var nor := Image.create(TAM, TAM, false, Image.FORMAT_RGB8)
	var s: float = float(RELIEVE.get(tipo, 2.0))
	for y in TAM:
		var ym := ((y - 1 + TAM) % TAM) * TAM
		var yp := ((y + 1) % TAM) * TAM
		for x in TAM:
			var xm := (x - 1 + TAM) % TAM
			var xp := (x + 1) % TAM
			var nx := (alt[y * TAM + xm] - alt[y * TAM + xp]) * s
			var ny := (alt[yp + x] - alt[ym + x]) * s
			var n := Vector3(nx, ny, 1.0).normalized()
			nor.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	return {"albedo": alb, "normal": nor, "rough": rug}
