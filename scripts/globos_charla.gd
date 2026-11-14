class_name GlobosCharla
extends Node3D

## Globos de charla: cuando pasas a menos de 5 m de estudiantes platicando (palapas, Ciberjardín, andadores) aparece de vez en cuando una burbuja
## de texto flotante sobre uno de ellos, con comentarios de la vida en CUCEA (exámenes, el clima, el café del kiosco, Big Data/Redes, el ensayo
## del Aula Magna...). Dura 4 s, hay una sola a la vez y una pausa entre globos. No aparecen dentro de edificios.

const RADIO := 5.0
const VIDA := 4.0
const PAUSA := 7.0
const SEPARACION_GRUPO := 3.2    # otro estudiante a menos de esto = están platicando

const GENERAL := [
	"¿Ya hiciste la tarea de Big Data? Yo ni empiezo.",
	"Dicen que el examen de Redes viene pesado.",
	"¿Vamos por un café al kiosco?",
	"El Wi-Fi del Ciberjardín va rápido hoy.",
	"Me faltan puntos Lince para el termo.",
	"Mañana entrego el Proyecto integrador...",
	"¿Sabes dónde queda el salón J-301?",
	"Tengo Arquitectura de TI en el K-201, ¡qué escaleras!",
	"En el CERI hay lugar en los cubículos de silencio.",
	"¿Estudiaste para Seguridad de la Información?",
	"En el Comedor Universitario del Smart hay mesas de sobra.",
	"Esa palapa siempre está llena a la hora de comer.",
]
const LLUVIA := [
	"Qué lluvia... ¿trajiste paraguas?",
	"Con este clima mejor me quedo en el CERI.",
	"Los charcos de la explanada están enormes.",
	"Dicen que viene tormenta por la tarde.",
]
const SOL := [
	"Qué buen clima para estudiar afuera.",
	"Hace un solazo, vámonos a la sombra de la palapa.",
	"Con este cielo da hasta ganas de tomar fotos.",
]
const MANANA := [
	"Sin mi café de la mañana no sobrevivo.",
	"La neblina estaba pesada hoy, casi no veía el andador.",
]
const NOCHE := [
	"Ya casi sale la clase nocturna, qué flojera.",
	"De noche el campus se ve bien chido con las luces.",
]
const ENSAYO := [
	"¿Escuchaste el ensayo del Smart? Qué bonito suenan las cuerdas.",
	"Subí al Piso 1 del Smart a ver a la orquesta, tocan increíble.",
]
const ARCOIRIS := [
	"¡Mira, un arcoíris! Hay que tomarle foto.",
	"¿Viste el arcoíris? Salió después de la lluvia.",
]
const LUNES := ["Otro lunes... ¿quién estudió para Big Data?"]
const VIERNES := ["¡Viernes! Ya casi termina la semana.", "¿Qué hacen este fin? Yo duermo todo el sábado."]

var location: Location
var estudiantes: Estudiantes
var hablando: Node3D = null
var burbuja: Node3D
var etiqueta: Label3D
var fondo: Sprite3D
var mostradas := 0
var ultimo_texto := ""
var _t_vida := 0.0
var _t_pausa := 3.0
var _t_scan := 0.0
var _rng := RandomNumberGenerator.new()
static var _tex: ImageTexture

func _ready() -> void:
	if not RegistroCampus.activo("globos_charla"):
		set_process(false)
		set_process_input(false)
		return
	_rng.randomize()
	burbuja = Node3D.new()
	burbuja.name = "Burbuja"
	burbuja.visible = false
	add_child(burbuja)
	fondo = Sprite3D.new()
	fondo.texture = _textura()
	fondo.pixel_size = 0.0052
	fondo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fondo.shaded = false
	fondo.no_depth_test = true
	fondo.render_priority = 10
	fondo.name = "Fondo"
	burbuja.add_child(fondo)
	etiqueta = Label3D.new()
	etiqueta.name = "Texto"
	etiqueta.font_size = 26
	etiqueta.pixel_size = 0.0052
	etiqueta.modulate = Color(0.08, 0.1, 0.16)
	etiqueta.outline_size = 0
	etiqueta.width = 320.0
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.no_depth_test = true
	etiqueta.render_priority = 11
	etiqueta.position = Vector3(0, 0.03, 0)
	burbuja.add_child(etiqueta)

## Fondo de la burbuja: rectángulo redondeado blanco con borde azul y una colita (una sola textura compartida).
static func _textura() -> ImageTexture:
	if _tex != null:
		return _tex
	var w := 360
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := 26.0
	for y in h:
		for x in w:
			var cuerpo_h := 104.0
			var px := float(x)
			var py := float(y)
			var dx := maxf(absf(px - w / 2.0) - (w / 2.0 - r - 3.0), 0.0)
			var dy := maxf(absf(py - cuerpo_h / 2.0) - (cuerpo_h / 2.0 - r - 3.0), 0.0)
			var d := sqrt(dx * dx + dy * dy)
			var dentro := d <= r
			# colita triangular hacia abajo, en el centro
			var cola := py >= cuerpo_h - 4.0 and py < h - 3.0 and absf(px - w / 2.0) < (h - 3.0 - py) * 0.7 + 1.0
			if dentro or cola:
				var borde := d > r - 3.5 and not cola
				img.set_pixel(x, y, Color(0.12, 0.3, 0.7, 0.95) if borde else Color(0.99, 0.99, 1.0, 0.95))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	_tex = ImageTexture.create_from_image(img)
	return _tex

## Comentario según el contexto: clima, hora, día de la semana, ensayo y arcoíris. Nunca repite el último.
func elegir_comentario() -> String:
	var pool: Array = GENERAL.duplicate()
	var h := TimeManager.hour
	if Clima.lluvia > 0.2:
		pool.append_array(LLUVIA)
		pool.append_array(LLUVIA)
	elif Clima.nubosidad < 0.3:
		pool.append_array(SOL)
	if h < 10.0:
		pool.append_array(MANANA)
	if h >= 18.0:
		pool.append_array(NOCHE)
	if location != null and location.get("ensayo") != null and (location.get("ensayo") as EnsayoCuerdas).en_horario():
		pool.append_array(ENSAYO)
	if CicloDia.arcoiris_intensidad > 0.15:
		for _i in 4:
			pool.append_array(ARCOIRIS)
	if TimeManager.day_of_week == 0:
		pool.append_array(LUNES)
	elif TimeManager.day_of_week == 4:
		pool.append_array(VIERNES)
	var txt := String(pool[_rng.randi() % pool.size()])
	var intentos := 0
	while txt == ultimo_texto and intentos < 8:
		txt = String(pool[_rng.randi() % pool.size()])
		intentos += 1
	return txt

## Estudiantes platicando cerca de `pos`: visibles, al aire libre, con otro estudiante a menos de SEPARACION_GRUPO y a ≤ RADIO del jugador.
func candidatos(pos: Vector3) -> Array[Node3D]:
	var res: Array[Node3D] = []
	var todos := get_tree().get_nodes_in_group("npc_vida")
	for n in todos:
		var a := n as Node3D
		if a == null or not a.is_visible_in_tree() or a.global_position.y > 8.0 or a.global_position.y < -2.0:
			continue
		if a.global_position.distance_to(pos) > RADIO:
			continue
		for m in todos:
			var b := m as Node3D
			if b != a and b != null and b.is_visible_in_tree() and a.global_position.distance_to(b.global_position) < SEPARACION_GRUPO:
				res.append(a)
				break
	return res

func mostrar(npc: Node3D, texto: String) -> void:
	hablando = npc
	etiqueta.text = texto
	ultimo_texto = texto
	_t_vida = VIDA
	mostradas += 1
	burbuja.visible = true
	burbuja.global_position = npc.global_position + Vector3(0, 2.45, 0)
	fondo.modulate.a = 1.0
	etiqueta.modulate.a = 1.0

func ocultar() -> void:
	burbuja.visible = false
	hablando = null
	_t_pausa = PAUSA

func _process(delta: float) -> void:
	if location == null or location.player == null:
		return
	if burbuja.visible:
		_t_vida -= delta
		if hablando == null or not is_instance_valid(hablando) or not hablando.is_visible_in_tree() or Clima.interior:
			ocultar()
			return
		burbuja.global_position = hablando.global_position + Vector3(0, 2.45 + 0.04 * sin(_t_vida * 3.0), 0)
		var a := clampf(_t_vida / 0.5, 0.0, 1.0)     # se desvanece el último medio segundo
		fondo.modulate.a = a
		etiqueta.modulate.a = a
		if _t_vida <= 0.0:
			ocultar()
		return
	_t_pausa -= delta
	_t_scan -= delta
	if _t_pausa > 0.0 or _t_scan > 0.0 or Clima.interior or GameUI.input_locked:
		return
	_t_scan = 0.8
	var cand := candidatos(location.player.global_position)
	if not cand.is_empty() and _rng.randf() < 0.55:
		mostrar(cand[_rng.randi() % cand.size()], elegir_comentario())
