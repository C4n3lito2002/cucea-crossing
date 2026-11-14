class_name SombrasNubes
extends Node3D

## Sombras de nubes sobre el suelo, sin geometría: dos Decals enormes (1400 × 60 × 1400 m) con la MISMA textura de ruido sin costuras, una al lado de la
## otra, oscurecen el terreno en manchas suaves que se desplazan con el viento. Al derivar un tamaño completo de textura (1400 m) el decal de
## atrás ocupa el lugar del de adelante y el reinicio es invisible. Solo de día y con el cielo poco cubierto (con nubosidad total la luz es difusa y no hay manchas);
## no hay manchas en interiores ni en calidad Baja.

const LADO := 1400.0
const ALTO := 60.0
const INTENSIDAD_MAX := 0.6

var location: Location
var decals: Array[Decal] = []
var intensidad := 0.0
var deriva := 0.0                 # metros desplazados (0..LADO)
var _centro := Vector3(90.0, 15.0, -350.0)
var _textura: NoiseTexture2D

func _ready() -> void:
	_textura = NoiseTexture2D.new()
	var ruido := FastNoiseLite.new()
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.frequency = 0.012
	ruido.fractal_octaves = 3
	ruido.seed = 77
	_textura.noise = ruido
	_textura.width = 512
	_textura.height = 512
	_textura.seamless = true
	_textura.seamless_blend_skirt = 0.3
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.44, 0.58, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.02, 0.03, 0.08, 1.0), Color(0.02, 0.03, 0.08, 1.0)])
	_textura.color_ramp = g
	for i in 2:
		var d := Decal.new()
		d.name = "SombraNubes%d" % i
		d.size = Vector3(LADO, ALTO, LADO)
		d.texture_albedo = _textura
		d.albedo_mix = 1.0
		d.normal_fade = 0.35            # las paredes casi no reciben la mancha
		d.upper_fade = 0.5
		d.lower_fade = 0.5
		d.cull_mask = 1                 # solo la capa del exterior (los interiores usan la capa 2)
		d.modulate = Color(1, 1, 1, 0.0)
		add_child(d)
		decals.append(d)
	_colocar()

func _colocar() -> void:
	decals[0].global_position = _centro + Vector3(deriva, 0, 0)
	decals[1].global_position = _centro + Vector3(deriva - LADO, 0, 0)

## Intensidad según la hora y el cielo: máxima con sol alto y pocas nubes; 0 de noche, con el cielo cubierto o en interiores.
func calcular_intensidad() -> float:
	var el := 0.0
	if location != null and location.get("ciclo") != null:
		el = (location.get("ciclo") as CicloDia).elevacion_deg
	var dia := smoothstep(6.0, 22.0, el)
	var despejado := clampf(1.0 - Clima.nubosidad * 1.25, 0.0, 1.0)
	return INTENSIDAD_MAX * dia * despejado * (0.0 if Clima.interior or Settings.calidad < 1 else 1.0)

func _process(delta: float) -> void:
	var viento := 0.5 + 2.0 * Clima.viento + Clima.nubosidad
	deriva = fmod(deriva + 1.4 * viento * delta, LADO)          # ≈ 0.7-4 m/s: el mismo sentido que las nubes del cielo
	_colocar()
	var obj := calcular_intensidad()
	intensidad = lerpf(intensidad, obj, clampf(delta * 1.5, 0.0, 1.0))
	for d in decals:
		d.visible = intensidad > 0.01
		d.modulate = Color(1, 1, 1, intensidad)
