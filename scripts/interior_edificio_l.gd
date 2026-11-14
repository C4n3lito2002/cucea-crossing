class_name InteriorEdificioL
extends InteriorBase

## Interior accesible del Edificio L (distinto de los módulos estándar): un lobby administrativo cálido (recepción de madera y mármol,
## bancas, plantas, lámparas colgantes, columnas biseladas, muro de tablillas de madera) que da por una abertura a un AULA MAGNA con
## piso inclinado hacia el escenario, butacas guinda, podio, pantalla grande y cortinas. Paleta cálida, materiales limpios y entorno de
## iluminación propio. Local: x ∈ [-15, 15], z ∈ [-7, 7]; el lobby es x < -2 y el aula magna x > -2; la puerta está al sur del lobby.

const ANCHO := 30.0
const FONDO := 14.0
const ALTO := 4.4
const PENDIENTE := 0.13        # el piso del aula magna baja 0.13 m por metro hacia el escenario (≈7.4°)

var _mat_pantalla: StandardMaterial3D
var diapositiva := 0
var _t_slide := 0.0

func entrada_local() -> Vector3:
	return Vector3(-9.0, 0.95, 5.4)

## Conferencia en curso: la pantalla grande cambia de diapositiva cada 8 s.
func _process(delta: float) -> void:
	if _mat_pantalla == null:
		return
	_t_slide += delta
	if _t_slide >= 8.0:
		_t_slide = 0.0
		diapositiva = (diapositiva + 1) % Diapositivas.total()
		_mat_pantalla.albedo_texture = Diapositivas.textura(diapositiva, posmod(TimeManager.day_of_week, 5))

## Altura del piso del aula magna en x (local).
static func piso_aula(x: float) -> float:
	return -maxf(x + 1.0, 0.0) * PENDIENTE

func construir() -> void:
	name = "InteriorEdificioL"
	_rng.seed = 777
	spring_largo = 3.0
	limites = Vector3(14.4, 5.0, 6.4)
	var crema := Color(0.95, 0.9, 0.8)
	var madera := Color(0.6, 0.42, 0.28)
	var oscuro := Color(0.32, 0.22, 0.15)
	# envolvente
	var piso_lobby := _caja("PisoLobby", Vector3(-8.5, -0.1, 0), Vector3(13.4, 0.2, FONDO + 0.4), madera, true, 0.0, 0.45)
	Texturas.aplicar(piso_lobby, "madera")
	_caja("TechoLobby", Vector3(-8.5, ALTO + 0.1, 0), Vector3(13.4, 0.2, FONDO + 0.4), crema)
	_caja("TechoAula", Vector3(7.5, ALTO + 0.9, 0), Vector3(17.4, 0.2, FONDO + 0.4), Color(0.88, 0.84, 0.76))
	_caja("ParedNorte", Vector3(0, ALTO / 2.0 + 0.4, -FONDO / 2.0 - 0.1), Vector3(ANCHO + 0.4, ALTO + 0.8, 0.2), crema)
	_caja("ParedSur", Vector3(0, ALTO / 2.0 + 0.4, FONDO / 2.0 + 0.1), Vector3(ANCHO + 0.4, ALTO + 0.8, 0.2), crema)
	_caja("ParedOeste", Vector3(-ANCHO / 2.0 - 0.1, ALTO / 2.0, 0), Vector3(0.2, ALTO, FONDO), crema)
	_caja("ParedEste", Vector3(ANCHO / 2.0 + 0.1, ALTO / 2.0 - 1.0, 0), Vector3(0.2, ALTO + 2.0, FONDO), crema)
	# muro divisorio lobby / aula magna con abertura de 3.6 m (z de -1.2 a 2.4)
	_caja("DivisionN", Vector3(-2.0, ALTO / 2.0, -4.1), Vector3(0.4, ALTO, 5.8), crema)
	_caja("DivisionS", Vector3(-2.0, ALTO / 2.0, 4.7), Vector3(0.4, ALTO, 4.6), crema)
	_caja("DinteldAbertura", Vector3(-2.0, ALTO - 0.4, 0.6), Vector3(0.4, 0.8, 3.6), madera)
	_texto("AULA MAGNA  →", Vector3(-2.25, 3.3, 0.6), 60, -90.0, Color(1.0, 0.9, 0.7), 0.007)
	# muro de tablillas de madera (norte del lobby) y letrero
	for i in 22:
		_caja("Tablilla", Vector3(-14.4 + i * 0.5, 2.0, -FONDO / 2.0 + 0.05), Vector3(0.28, 3.6, 0.08), madera.lightened(0.08 * float(i % 3)), false, 0.0, 0.55)
	_caja("LetreroEdificio", Vector3(-8.5, 3.55, -FONDO / 2.0 + 0.14), Vector3(5.2, 0.7, 0.04), Color(0.1, 0.1, 0.12), false, 0.0, 0.5)
	_texto("EDIFICIO L", Vector3(-8.5, 3.65, -FONDO / 2.0 + 0.18), 130, 0.0, Color(1.0, 0.85, 0.55), 0.007)
	_texto("Administración · Aula Magna", Vector3(-8.5, 3.3, -FONDO / 2.0 + 0.18), 48, 0.0, Color(0.95, 0.92, 0.85), 0.006)
	# recepción de madera con tapa de mármol
	_caja("RecepcionCuerpo", Vector3(-8.5, 0.55, -3.0), Vector3(4.6, 1.1, 1.0), oscuro, true, 0.0, 0.5)
	_caja("RecepcionMarmol", Vector3(-8.5, 1.12, -3.0), Vector3(4.8, 0.06, 1.2), Color(0.92, 0.92, 0.9), false, 0.0, 0.15)
	_caja("RecepcionLuz", Vector3(-8.5, 0.15, -2.48), Vector3(4.4, 0.05, 0.03), Color(1.0, 0.75, 0.4), false, 2.5)
	_persona(Vector3(-8.0, 0.0, -4.0), 0.0, false, {"piel": 1, "pelo_estilo": 4, "pelo_color": 2, "complexion": 1, "estatura": 1, "camisa": 1, "pantalon": 1, "mochila": 0})
	# columnas biseladas del lobby
	for cx in [-13.0, -4.5]:
		for cz in [-2.0, 3.0]:
			_columna_biselada("Columna", Vector3(cx, 0, cz), 0.7, ALTO, crema)
	# bancas, plantas y personas del lobby
	for bx in [-12.0, -6.0]:
		_caja("Banca", Vector3(bx, 0.25, 5.2), Vector3(2.4, 0.5, 0.7), oscuro)
		_caja("BancaCojin", Vector3(bx, 0.55, 5.2), Vector3(2.2, 0.1, 0.6), Color(0.55, 0.15, 0.18), false)
	for pp in [Vector3(-14.0, 0, -5.5), Vector3(-3.4, 0, -5.8), Vector3(-14.0, 0, 5.5)]:
		_caja("Maceta", pp + Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.6), Color(0.85, 0.82, 0.75))
		_esfera("Planta", pp + Vector3(0, 1.1, 0), 0.65, Color(0.2, 0.5, 0.25))
	_persona(Vector3(-11.5, 0.0, 2.0), 1.3)
	_persona(Vector3(-5.5, 0.0, 1.0), -2.0)
	_persona(Vector3(-6.2, 0.0, 1.8), 2.4)
	_texto("Control Escolar", Vector3(-14.85, 2.6, 2.0), 52, 90.0, Color(1.0, 0.9, 0.7), 0.006)
	_texto("Coordinación", Vector3(-14.85, 2.6, -2.5), 52, 90.0, Color(1.0, 0.9, 0.7), 0.006)
	_texto("Salida", Vector3(-9.0, 3.5, FONDO / 2.0 - 0.1), 56, 180.0, Color(0.3, 0.9, 0.5), 0.006)
	# lámparas colgantes cálidas del lobby
	for lx in [-12.0, -8.5, -5.0]:
		_caja("Cable", Vector3(lx, ALTO - 0.45, 0.5), Vector3(0.02, 0.9, 0.02), Color(0.1, 0.1, 0.1), false)
		_esfera("Pendiente", Vector3(lx, ALTO - 1.0, 0.5), 0.3, Color(1.0, 0.85, 0.55), 2.6)
		_luz(Vector3(lx, ALTO - 1.2, 0.5), Color(1.0, 0.82, 0.55), 1.4, 9.0)
	# AULA MAGNA: piso inclinado hacia el escenario
	var ang := atan(PENDIENTE)
	var largo := 13.4 / cos(ang)
	var pc := _caja("PisoAula", Vector3(5.0 + 0.0, piso_aula(5.0) - 0.1 / cos(ang), 0), Vector3(largo, 0.2, FONDO + 0.4), Color(0.45, 0.36, 0.3), true, 0.0, 0.6)
	pc.rotation.z = -ang
	_caja("PisoEscenarioBase", Vector3(13.0, piso_aula(11.0) - 0.1, 0), Vector3(4.2, 0.2, FONDO + 0.4), Color(0.45, 0.36, 0.3))
	_caja("Escenario", Vector3(13.2, piso_aula(11.0) + 0.2, 0), Vector3(3.6, 0.4, FONDO - 1.0), Color(0.55, 0.38, 0.25), true, 0.0, 0.45)
	var y_esc: float = piso_aula(11.0) + 0.4
	_mat_pantalla = _pantalla_quad("PantallaGrande", Vector3(14.76, y_esc + 2.3, 0), Vector2(9.0, 3.4), -90.0, Diapositivas.textura(0, posmod(TimeManager.day_of_week, 5)))
	var loc_l := get_parent()
	if loc_l != null and loc_l.get("horario") != null:
		var mat_l: String = (loc_l.get("horario") as Horario).materia_de_clave("EDIFICIO_L")
		if mat_l != "":
			_texto("%s · %s" % [mat_l, Horario.tema_de(mat_l, TimeManager.day_of_week)], Vector3(14.7, y_esc + 0.55, 0), 60, -90.0, Color(1.0, 0.95, 0.8), 0.008)
	_texto("CUCEA · Universidad de Guadalajara", Vector3(14.7, y_esc + 2.4, 0), 90, -90.0, Color(1, 1, 1), 0.009)
	for cz in [-5.6, 5.6]:
		_caja("Cortina", Vector3(14.6, y_esc + 1.8, cz), Vector3(0.3, 3.6, 1.6), Color(0.5, 0.1, 0.14), false, 0.0, 0.9)
	_caja("Podio", Vector3(12.4, y_esc + 0.55, -2.4), Vector3(0.8, 1.1, 0.6), oscuro)
	# (el ensayo de cuerdas se mudó al Piso 1 del Edificio Smart: aquí queda el ponente de las conferencias)
	_persona(Vector3(12.9, y_esc, -2.4), PI / 2.0)
	# butacas: 6 filas (pasillo central), mirando al escenario (+x)
	for fila_i in 6:
		var bx2: float = 1.0 + fila_i * 1.75
		var yb: float = piso_aula(bx2)
		for bz in [-4.4, -3.3, -2.2, -1.1, 1.1, 2.2, 3.3, 4.4]:
			var asiento := _caja("Butaca", Vector3(bx2, yb + 0.42, bz), Vector3(0.5, 0.08, 0.5), Color(0.55, 0.12, 0.16), false)
			asiento.rotation.z = -ang
			var resp := _caja("RespaldoButaca", Vector3(bx2 - 0.27, yb + 0.78, bz), Vector3(0.08, 0.7, 0.5), Color(0.5, 0.1, 0.14), false)
			resp.rotation.z = -ang
			if _rng.randf() < 0.55:
				_persona(Vector3(bx2 + 0.05, yb + 0.46, bz), -PI / 2.0, true)
			else:
				registrar_asiento(Vector3(bx2 + 0.05, yb + 0.46, bz), -PI / 2.0, "EDIFICIO_L")
	# luces del aula magna y del escenario
	for lx2 in [2.5, 6.0, 9.5]:
		for lz in [-3.5, 3.5]:
			_caja("PanelCalido", Vector3(lx2, ALTO + 0.8, lz), Vector3(1.4, 0.05, 0.4), Color(1.0, 0.9, 0.7), false, 2.0)
			_luz(Vector3(lx2, ALTO + 0.1, lz), Color(1.0, 0.88, 0.68), 1.5, 9.5)
	_luz(Vector3(12.5, y_esc + 3.2, 0), Color(1.0, 0.95, 0.85), 2.2, 8.0)
	# salida (sur del lobby)
	_caja("PuertaSalida", Vector3(-9.0, 1.1, FONDO / 2.0 - 0.04), Vector3(1.8, 2.2, 0.06), oscuro, false)
	salida = InteractionZone.new()
	salida.prompt_text = "Salir del Edificio L"
	salida.zone_size = Vector3(2.4, 2.4, 1.8)
	salida.position = Vector3(-9.0, 1.2, FONDO / 2.0 - 0.9)
	add_child(salida)
	crear_entorno(Color(1.0, 0.92, 0.8), 0.4)
	_capa_recursiva(self)
