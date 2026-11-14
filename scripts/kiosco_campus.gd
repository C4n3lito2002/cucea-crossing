class_name KioscoCampus
extends InteriorBase

## Kiosco / cafetería exterior del campus (junto al cruce central): mostrador con barista y menú iluminado, dos máquinas expendedoras con
## emisión suave, toldo, mesas con sombrillas, una fila de estudiantes y otros tomando café. Interacciones: "[E] Tomar un café" en el
## mostrador y "[E] Máquina expendedora" (café frío) dan un café: +25 % de velocidad al caminar/correr durante 60 s (con cooldown), un
## aviso en pantalla con la cuenta regresiva y un "ding". Las sillas libres se pueden usar con "[E] Sentarse".

const DURACION_BOOST := 60.0
const FACTOR_BOOST := 1.25
const COOLDOWN := 12.0

var location: Location
var zona_mostrador: InteractionZone
var zonas_maquinas: Array[InteractionZone] = []
var cafes_tomados := 0
var _cooldown := 0.0
var _hud: CanvasLayer
var _etq: Label
var _tomadores: Array[AvatarNPC] = []

func _ready() -> void:
	position = RegistroCampus.kiosco()
	_rng.seed = 2024
	var teal := Color(0.1, 0.5, 0.5)
	var naranja := Color(0.95, 0.55, 0.2)
	# mostrador y barra de trabajo
	_caja("Mostrador", Vector3(0, 0.55, 0), Vector3(5.0, 1.1, 1.0), Color(0.5, 0.35, 0.22), true, 0.0, 0.6)
	_caja("MostradorTapa", Vector3(0, 1.12, 0), Vector3(5.2, 0.06, 1.2), Color(0.85, 0.82, 0.76), false, 0.0, 0.3)
	_caja("MostradorLuz", Vector3(0, 0.12, 0.52), Vector3(4.8, 0.05, 0.03), Color(1.0, 0.75, 0.4), false, 2.0)
	_caja("ParedTrasera", Vector3(0, 1.5, -1.5), Vector3(6.0, 3.0, 0.3), teal, true, 0.0, 0.7)
	for tz in [-0.4, 0.4]:
		_caja("Taza", Vector3(tz * 3.0, 1.2, 0.1), Vector3(0.1, 0.1, 0.1), Color(0.95, 0.95, 0.95), false)
	_caja("CafeteraMaquina", Vector3(-1.6, 1.4, -1.2), Vector3(0.6, 0.5, 0.4), Color(0.15, 0.15, 0.17), false)
	# toldo y postes
	_caja("Toldo", Vector3(0, 3.25, -0.2), Vector3(7.0, 0.16, 4.0), naranja, true, 0.0, 0.7)
	for px in [-3.3, 3.3]:
		for pz in [-1.3, 1.6]:
			_caja("Poste", Vector3(px, 1.6, pz), Vector3(0.14, 3.2, 0.14), Color(0.25, 0.25, 0.28))
	# menú iluminado
	_caja("MenuTablero", Vector3(0, 2.25, -1.32), Vector3(3.6, 1.2, 0.05), Color(0.08, 0.06, 0.05), false, 1.1)
	_texto(String(RegistroCampus.datos()["kiosco"].get("nombre", "KIOSCO CUCEA")), Vector3(0, 2.6, -1.28), 80, 0.0, Color(1.0, 0.82, 0.5), 0.006)
	_texto("Café 25 · Latte 35 · Té 20 · Torta 40", Vector3(0, 2.2, -1.28), 52, 0.0, Color(1.0, 0.95, 0.85), 0.0055)
	_texto("Café de olla · Capuchino · Frappé", Vector3(0, 1.9, -1.28), 44, 0.0, Color(0.9, 0.85, 0.7), 0.005)
	# máquinas expendedoras con emisión suave
	for lado in [-1.0, 1.0]:
		var mx: float = float(lado) * 4.4
		var color := Color(0.75, 0.15, 0.15) if lado < 0 else Color(0.15, 0.3, 0.75)
		_caja("Maquina", Vector3(mx, 1.0, -1.0), Vector3(1.0, 2.0, 0.9), color, true, 0.0, 0.4)
		_caja("MaquinaVitrina", Vector3(mx, 1.25, -0.53), Vector3(0.78, 1.15, 0.04), Color(1.0, 0.98, 0.9), false, 1.3)
		_caja("MaquinaBoton", Vector3(mx + 0.3, 0.45, -0.52), Vector3(0.2, 0.3, 0.04), Color(0.2, 0.9, 0.5), false, 1.6)
		var zm := InteractionZone.new()
		zm.name = "ZonaMaquina%d" % int(lado)
		zm.prompt_text = "Máquina expendedora (café frío)"
		zm.zone_size = Vector3(1.8, 2.2, 1.6)
		zm.position = Vector3(mx, 1.0, 0.3)
		add_child(zm)
		zm.interacted.connect(func(_p): tomar_cafe("maquina"))
		zonas_maquinas.append(zm)
	# mostrador interactivo
	zona_mostrador = InteractionZone.new()
	zona_mostrador.name = "ZonaMostrador"
	zona_mostrador.prompt_text = "Tomar un café"
	zona_mostrador.zone_size = Vector3(4.6, 2.2, 1.6)
	zona_mostrador.position = Vector3(0, 1.0, 1.3)
	add_child(zona_mostrador)
	zona_mostrador.interacted.connect(func(_p): tomar_cafe("mostrador"))
	# luz cálida de noche (se enciende con las farolas)
	var luz := OmniLight3D.new()
	luz.position = Vector3(0, 2.8, 0.6)
	luz.light_color = Color(1.0, 0.8, 0.5)
	luz.omni_range = 9.0
	luz.light_energy = 0.0
	luz.visible = false
	add_child(luz)
	if location.ciclo:
		location.ciclo.farolas.append(luz)
	# barista y fila
	_persona(Vector3(0.9, 0.0, -0.75), 0.0, false, {"piel": 2, "pelo_estilo": 4, "pelo_color": 1, "complexion": 1, "estatura": 1, "camisa": 3, "pantalon": 1, "mochila": 0})
	for k in 3:
		_tomadores.append(_persona(Vector3(-0.5 + 0.35 * (k % 2), 0.0, 1.9 + k * 0.85), 0.0))
	# mesas con sombrilla y sillas
	var mesas := [Vector3(-6.0, 0, 4.5), Vector3(0.5, 0, 6.5), Vector3(7.0, 0, 4.5)]
	for mi in mesas.size():
		var m: Vector3 = mesas[mi]
		_caja("Mesa", m + Vector3(0, 0.74, 0), Vector3(1.3, 0.06, 1.3), Color(0.9, 0.88, 0.82), true, 0.0, 0.5)
		_caja("MesaPie", m + Vector3(0, 0.37, 0), Vector3(0.12, 0.74, 0.12), Color(0.3, 0.3, 0.33), false)
		_caja("SombrillaPalo", m + Vector3(0, 1.4, 0), Vector3(0.06, 2.8, 0.06), Color(0.8, 0.8, 0.82), false)
		var cono := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.06
		cm.bottom_radius = 1.7
		cm.height = 0.55
		cm.radial_segments = 12
		var mat := StandardMaterial3D.new()
		mat.albedo_color = [naranja, teal, Color(0.85, 0.2, 0.25)][mi]
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		cm.material = mat
		cono.mesh = cm
		cono.position = m + Vector3(0, 2.6, 0)
		add_child(cono)
		for si in 3:
			var ang := TAU * (float(si) / 3.0) + 0.5
			var dir := Vector3(sin(ang), 0, cos(ang))
			var silla := m + dir * 1.0
			_caja("Silla", silla + Vector3(0, 0.44, 0), Vector3(0.44, 0.06, 0.44), Color(0.2, 0.25, 0.3), false)
			_caja("RespaldoSilla", silla + dir * 0.2 + Vector3(0, 0.72, 0), Vector3(0.44, 0.45, 0.05), Color(0.2, 0.25, 0.3), false, 0.0, 0.9, atan2(dir.x, dir.z))
			var yaw := atan2(dir.x, dir.z) + PI   # mira hacia la mesa
			if _rng.randf() < 0.35:
				_persona(silla + Vector3(0, 0.47, 0), yaw, true)
				_caja("TazaMesa", m + Vector3(0, 0.82, 0) + dir * 0.3, Vector3(0.1, 0.1, 0.1), Color(0.95, 0.95, 0.95), false)
			elif location.get("asientos") != null:
				(location.get("asientos") as Asientos).registrar(self, silla + Vector3(0, 0.47, 0), yaw, "kiosco")
	for n in find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).mesh is BoxMesh and ((n as MeshInstance3D).mesh as BoxMesh).size.length() < 0.35:
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # tazas y detalles: fuera del pase de sombras
			DistanciaLOD.detalle(n, DistanciaLOD.DETALLE_MENUDO)
	_hud = CanvasLayer.new()
	_hud.layer = 45
	add_child(_hud)
	_etq = UiStyle.label("", 22, Color(1.0, 0.85, 0.55))
	_etq.position = Vector2(24, 70)
	_etq.visible = false
	_hud.add_child(_etq)

func tomar_cafe(origen: String) -> bool:
	if _cooldown > 0.0 or location.player == null:
		GameUI.toast("Espera un momento…", 1.2)
		return false
	_cooldown = COOLDOWN
	cafes_tomados += 1
	var j = location.player
	j.boost_velocidad = FACTOR_BOOST
	var termo := Profile.tiene("termo")
	j.boost_restante = DURACION_BOOST * (2.0 if termo else 1.0)   # con el Termo Lince el café rinde el doble
	j.vaso_cafe = not termo   # al terminar el efecto, el vaso se puede reciclar (con termo no hay vaso desechable)
	if termo:
		var k := Horario.kardex_completar(Horario.kardex_global)
		k["puntos_lince"] = int(k["puntos_lince"]) + 5
		k["termo_usos"] = int(k["termo_usos"]) + 1
		Insignias.revisar()
	var snd := AudioStreamPlayer.new()
	snd.stream = SonidoProcedural.ding()
	snd.bus = "Efectos"
	snd.volume_db = -10.0
	add_child(snd)
	snd.play()
	snd.finished.connect(snd.queue_free)
	GameUI.toast("☕ %s · +25 %% de velocidad por %d s%s" % ["¡Café del mostrador!" if origen == "mostrador" else "Café frío de la máquina", int(j.boost_restante), " · 🌱 +5 Puntos Lince (Termo Lince)" if termo else ""], 3.0)
	return true

func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if location.player == null or _etq == null:
		return
	var j = location.player
	if j.boost_restante > 0.0:
		_etq.visible = true
		_etq.text = "☕ +25 %% velocidad · %d:%02d" % [int(j.boost_restante) / 60, int(j.boost_restante) % 60]
	else:
		_etq.visible = false
