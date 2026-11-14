class_name CiberjardinCampus
extends InteriorBase

## Ciberjardín (zona de estudio al aire libre, alrededor del hongo de concreto del jardín): 4 pérgolas con techo ligero (cubren de la
## lluvia), mesas de trabajo con bancas, regletas y contactos con LED, un poste "Wi-Fi · CUCEA Libre" con barras de señal luminosas e
## iluminación cálida por la noche. De día hay estudiantes trabajando con laptops y cuadernos; cuando llueve aparecen más personas
## refugiadas bajo las pérgolas. Las bancas libres se pueden usar con "[E] Sentarse".

var location: Location
var centro := Vector3.ZERO
var sentados: Array[AvatarNPC] = []      # de día (7-21 h), también con lluvia
var refugiados: Array[AvatarNPC] = []    # solo con lluvia
var pergolas: Array[Vector3] = []
var asientos_libres := 0

func _ready() -> void:
	centro = RegistroCampus.ciberjardin()
	position = centro
	_rng.seed = 55
	var madera := Color(0.55, 0.4, 0.27)
	var verde := Color(0.15, 0.45, 0.3)
	var posiciones := [Vector3(-8.0, 0, -5.5), Vector3(8.0, 0, -5.5), Vector3(-8.0, 0, 5.5), Vector3(8.0, 0, 5.5)]
	for pi in posiciones.size():
		var c: Vector3 = posiciones[pi]
		pergolas.append(centro + c)
		location.registrar_superficie(Rect2(Vector2(centro.x + c.x - 3.4, centro.z + c.z - 2.5), Vector2(6.8, 5.0)), "madera")   # tarima bajo la pérgola
		# pérgola: 4 columnas, techo ligero con colisión (cubre de la lluvia) y tablillas debajo
		for cx in [-3.0, 3.0]:
			for cz in [-2.2, 2.2]:
				_caja("PergolaColumna", c + Vector3(cx, 1.6, cz), Vector3(0.24, 3.2, 0.24), Color(0.85, 0.85, 0.82))
				_caja("Contacto", c + Vector3(cx * 0.97, 0.9, cz * 0.92), Vector3(0.08, 0.14, 0.05), Color(0.1, 0.1, 0.1), false)
				_caja("ContactoLED", c + Vector3(cx * 0.97, 0.95, cz * 0.92 + signf(cz) * -0.03), Vector3(0.025, 0.025, 0.02), Color(0.3, 1.0, 0.5), false, 3.0)
		_caja("PergolaTecho", c + Vector3(0, 3.28, 0), Vector3(6.8, 0.1, 5.0), verde, true, 0.0, 0.8)
		for k in 13:
			_caja("Tablilla", c + Vector3(-3.0 + k * 0.5, 3.17, 0), Vector3(0.14, 0.1, 5.0), madera, false)
		# mesa de trabajo con regleta y bancas
		_caja("Mesa", c + Vector3(0, 0.75, 0), Vector3(3.4, 0.06, 0.95), Color(0.9, 0.88, 0.82), true, 0.0, 0.5)
		_caja("MesaPataA", c + Vector3(-1.5, 0.37, 0), Vector3(0.08, 0.74, 0.8), Color(0.3, 0.3, 0.33), false)
		_caja("MesaPataB", c + Vector3(1.5, 0.37, 0), Vector3(0.08, 0.74, 0.8), Color(0.3, 0.3, 0.33), false)
		_caja("Regleta", c + Vector3(0, 0.79, 0), Vector3(0.9, 0.04, 0.12), Color(0.08, 0.08, 0.1), false)
		for led in 4:
			_caja("RegletaLED", c + Vector3(-0.3 + led * 0.2, 0.815, 0), Vector3(0.03, 0.012, 0.03), Color(0.3, 1.0, 0.5), false, 3.0)
		# lámpara cálida colgante (se enciende con las farolas)
		_caja("LamparaCable", c + Vector3(0, 2.95, 0), Vector3(0.02, 0.5, 0.02), Color(0.1, 0.1, 0.1), false)
		var bulbo := _esfera("Lampara", c + Vector3(0, 2.65, 0), 0.2, Color(1.0, 0.85, 0.55), 0.0)
		var matb := bulbo.material_override as StandardMaterial3D
		matb.emission_enabled = true
		matb.emission = Color(1.0, 0.8, 0.5)
		matb.emission_energy_multiplier = 0.0
		var luz := OmniLight3D.new()
		luz.position = c + Vector3(0, 2.4, 0)
		luz.light_color = Color(1.0, 0.8, 0.5)
		luz.omni_range = 8.0
		luz.light_energy = 0.0
		luz.visible = false
		add_child(luz)
		if location.ciclo:
			location.ciclo.farolas.append(luz)
			location.ciclo.registrar_emisivo(matb, 2.4)
		# bancas (2 por mesa, 3 asientos cada una): estudiantes con laptops y cuadernos; las libres son asientos del jugador
		for lado in [-1.0, 1.0]:
			_caja("Banca", c + Vector3(0, 0.22, lado * 0.95), Vector3(3.0, 0.44, 0.4), madera, true, 0.0, 0.6)
			for sx in [-1.0, 0.0, 1.0]:
				var cadera := c + Vector3(sx, 0.47, lado * 0.95)
				var yaw := 0.0 if lado > 0.0 else PI          # mira hacia la mesa
				if _rng.randf() < 0.62:
					var m := _persona(cadera, yaw, true)
					sentados.append(m)
					var pos_obj := c + Vector3(sx, 0.0, lado * 0.3)
					if _rng.randf() < 0.65:
						var base := _caja("Laptop", pos_obj + Vector3(0, 0.79, 0), Vector3(0.32, 0.02, 0.22), Color(0.72, 0.74, 0.77), false)
						var pant := _caja("LaptopPantalla", pos_obj + Vector3(0, 0.9, lado * 0.1), Vector3(0.32, 0.2, 0.015), Color(0.15, 0.3, 0.5), false, 0.6)
						pant.rotation.y = 0.0 if lado > 0.0 else PI
						pant.rotation_degrees.x = -12.0 * lado
						Estudiantes.sin_sombra(base)
						Estudiantes.sin_sombra(pant)
					else:
						Estudiantes.sin_sombra(_caja("Cuaderno", pos_obj + Vector3(0, 0.78, 0), Vector3(0.2, 0.02, 0.28), Color.from_hsv(_rng.randf(), 0.5, 0.85), false))
				else:
					asientos_libres += 1
					registrar_asiento(cadera, yaw, "ciber")
		# refugiados de la lluvia (de pie junto a las columnas)
		for k in 2:
			refugiados.append(_persona(c + Vector3(-2.6 + k * 5.2, 0.0, 1.9 * (1.0 if k == 0 else -1.0)), _rng.randf_range(-3.0, 3.0)))
	for m in refugiados:
		m.visible = false
		m.colision(false)
	# poste Wi-Fi con barras de señal luminosas
	var wp := Vector3(0.0, 0.0, 9.2)
	_caja("WifiPoste", wp + Vector3(0, 1.3, 0), Vector3(0.12, 2.6, 0.12), Color(0.3, 0.3, 0.33))
	_caja("WifiTablero", wp + Vector3(0, 2.7, 0), Vector3(2.2, 0.9, 0.08), Color(0.05, 0.15, 0.4), false, 0.5)
	for bi in 4:
		_caja("WifiBarra", wp + Vector3(-0.85 + bi * 0.14, 2.52 + bi * 0.07, 0.06), Vector3(0.08, 0.14 + bi * 0.14, 0.03), Color(0.4, 0.9, 1.0), false, 2.2)
	_texto("Wi-Fi · CUCEA Libre", wp + Vector3(0.28, 2.78, 0.07), 52, 0.0, Color.WHITE, 0.0045)
	_texto("Zona de estudio · contactos en mesas", wp + Vector3(0.28, 2.5, 0.07), 34, 0.0, Color(0.7, 0.9, 1.0), 0.004)
	for n in find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).mesh is BoxMesh and ((n as MeshInstance3D).mesh as BoxMesh).size.length() < 0.5:
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(_delta: float) -> void:
	var h := TimeManager.hour
	var dia := h >= 7.0 and h < 21.0
	var llueve := Clima.estado == "lluvia" or Clima.estado == "tormenta"
	for m in sentados:
		if m.visible != dia:
			m.visible = dia
			m.colision(dia)
	for m in refugiados:
		var v := dia and llueve
		if m.visible != v:
			m.visible = v
			m.colision(v)
