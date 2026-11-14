extends CampusReal

## Exploración libre del campus (sin historia ni misiones): el jugador entra por el pórtico del Periférico y
## recorre el campus. Interiores: salones (cualquier puerta), el CERI y el Edificio L (ControladorSalones).
## La historia (escenas del Lunes-Viernes) sigue intacta en el repo y se reactiva con Mission.historia_activa.

func _init() -> void:
	location_name = "CUCEA · Exploración libre"

var salones: ControladorSalones
var asientos: Asientos
var horario: Horario
var kiosco: KioscoCampus
var ciberjardin: CiberjardinCampus
var acceso: AccesoCampus
var scooters: ScootersCampus
var musica: MusicaAmbiental
var modo_foto: ModoFoto
var atmosfera: AtmosferaCampus
var guia: GuiaCampus
var minimapa: MinimapaCampus
var mobiliario: MobiliarioCampus
var feria: FeriaCampus
var tienda: TiendaLince
var encargos: EncargosCampus
var ensayo: EnsayoCuerdas
var portada: PortadaCinematica
var parada: ParadaTransporte
var cancha: CanchaDeportiva
var cartas: CartasPalapa
var globos: GlobosCharla
var sombras_nubes: SombrasNubes
var proyecto: ProyectoIntegrador
var _celular_original: Array = []

func _populate() -> void:
	zona_edificio.enabled = true
	zona_biblioteca.enabled = true
	asientos = Asientos.new()
	asientos.name = "Asientos"
	asientos.location = self
	add_child(asientos)
	salones = ControladorSalones.new()
	salones.name = "ControladorSalones"
	salones.location = self
	add_child(salones)
	guia = GuiaCampus.new()
	guia.name = "GuiaCampus"
	guia.location = self
	add_child(guia)
	horario = Horario.new()
	horario.name = "Horario"
	horario.location = self
	horario.guia = guia
	horario.asientos = asientos
	horario.controlador = salones
	add_child(horario)
	kiosco = KioscoCampus.new()
	kiosco.name = "Kiosco"
	kiosco.location = self
	add_child(kiosco)
	ciberjardin = CiberjardinCampus.new()
	ciberjardin.name = "Ciberjardin"
	ciberjardin.location = self
	add_child(ciberjardin)
	var est := Estudiantes.new()
	est.name = "Estudiantes"
	est.location = self
	add_child(est)
	# torniquetes y caseta propios: reemplazan los marcadores del pórtico
	for viejo in ["Torniquete0", "Torniquete1", "Torniquete2", "CasetaEntrada"]:
		var n := get_node_or_null(viejo)
		if n:
			n.queue_free()
	acceso = AccesoCampus.new()
	acceso.name = "AccesoCampus"
	acceso.location = self
	acceso.estudiantes = est
	add_child(acceso)
	scooters = ScootersCampus.new()
	scooters.name = "Scooters"
	scooters.location = self
	add_child(scooters)
	musica = MusicaAmbiental.new()
	musica.name = "MusicaAmbiental"
	musica.location = self
	musica.controlador = salones
	musica.asientos = asientos
	musica.estudiantes = est
	add_child(musica)
	atmosfera = AtmosferaCampus.new()
	atmosfera.name = "Atmosfera"
	atmosfera.location = self
	add_child(atmosfera)
	mobiliario = MobiliarioCampus.new()
	mobiliario.name = "Mobiliario"
	mobiliario.location = self
	add_child(mobiliario)
	feria = FeriaCampus.new()
	feria.name = "Feria"
	feria.location = self
	add_child(feria)
	ensayo = EnsayoCuerdas.new()
	ensayo.name = "EnsayoCuerdas"
	ensayo.location = self
	ensayo.controlador = salones
	ensayo.horario = horario
	ensayo.asientos = asientos
	asientos.sentado_en.connect(ensayo._on_sentado)
	add_child(ensayo)
	tienda = TiendaLince.new()
	tienda.name = "TiendaLince"
	tienda.location = self
	add_child(tienda)
	parada = ParadaTransporte.new()
	parada.name = "ParadaTransporte"
	parada.location = self
	add_child(parada)
	cancha = CanchaDeportiva.new()
	cancha.name = "CanchaDeportiva"
	cancha.location = self
	add_child(cancha)
	cartas = CartasPalapa.new()
	cartas.name = "CartasPalapa"
	cartas.location = self
	cartas.asientos = asientos
	asientos.sentado_en.connect(cartas._on_sentado)
	add_child(cartas)
	encargos = EncargosCampus.new()
	encargos.name = "Encargos"
	encargos.location = self
	add_child(encargos)
	globos = GlobosCharla.new()
	globos.name = "GlobosCharla"
	globos.location = self
	globos.estudiantes = est
	add_child(globos)
	sombras_nubes = SombrasNubes.new()
	sombras_nubes.name = "SombrasNubes"
	sombras_nubes.location = self
	add_child(sombras_nubes)
	proyecto = ProyectoIntegrador.new()
	proyecto.name = "ProyectoIntegrador"
	proyecto.location = self
	add_child(proyecto)
	minimapa = MinimapaCampus.new()
	minimapa.name = "Minimapa"
	minimapa.location = self
	add_child(minimapa)
	modo_foto = ModoFoto.new()
	modo_foto.name = "ModoFoto"
	modo_foto.location = self
	add_child(modo_foto)
	# en exploración libre P es el modo foto: el celular pasa a la tecla O (se restaura al salir de la escena)
	_celular_original = InputMap.action_get_events("phone")
	InputMap.action_erase_events("phone")
	var ev_o := InputEventKey.new()
	ev_o.physical_keycode = KEY_O
	InputMap.action_add_event("phone", ev_o)

func _exit_tree() -> void:
	if not _celular_original.is_empty():
		InputMap.action_erase_events("phone")
		for ev in _celular_original:
			InputMap.action_add_event("phone", ev)

func _on_entrar_edificio() -> void:
	salones.entrar_lugar("edificio_l")

func _on_entrar_biblioteca() -> void:
	salones.entrar_lugar("ceri")

func _on_entrar_smart() -> void:
	salones.entrar_lugar("smart")

func _start() -> void:
	if PortadaCinematica.debe_mostrarse():   # arranque normal: portada 3D en vivo con el menú encima (nunca en headless/E2E)
		portada = PortadaCinematica.montar(self)
		if portada != null:
			return
	GameUI.toast("Explora el campus · Esc: pausa · O: celular · B: guía · J: horario · M: minimapa · P: modo foto", 5.0)
