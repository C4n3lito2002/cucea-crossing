class_name EncargosCampus
extends Node3D

## Compañeros de campus con encargos rápidos (registro: campus_registro.json › encargos). Tres personajes con un indicador flotante
## discreto (❗ disponible · … en curso · ✓ hecho hoy) con los que se habla ([E] Hablar):
##  - Reportero de la Gaceta (junto a las gacetas de la explanada): una foto con el Modo Foto (P) de las Letras CUCEA, la Feria Estudiantil
##    o bajo la lluvia; se valida el JSON de la última captura (zona/clima y que sea posterior a aceptar el encargo).
##  - Compañero en apuros (Ciberjardín): llevar sus apuntes a un salón (destino del registro, con migas luminosas) en 75 s.
##  - Asistente del CERI: sincronizar 2 nodos repartidos por el campus.
## Un encargo a la vez; cada uno se puede completar una vez por día. Premian con Puntos Lince y suman al Kardex.

var location: Location
var companeros: Dictionary = {}     # id -> {npc, zona, indicador, nombre, cfg}
var nodos: Array[Dictionary] = []   # {id, nombre, raiz, zona, luz, hecho}
var activo: Dictionary = {}         # {} o {id, estado, ...}
var completados: Dictionary = {}    # id -> día de la semana en que se completó
var tiempo_restante := 0.0
var progreso_sync := 0
var objetivo_foto: Dictionary = {}
var dialogo_abierto := false
var ultimo_mensaje := ""
var _hud: PanelContainer
var _hud_txt: Label
var _panel: PanelContainer
var _d_nombre: Label
var _d_texto: Label
var _d_botones: HBoxContainer
var _t_anim := 0.0

func _ready() -> void:
	if not RegistroCampus.activo("encargos"):
		set_process(false)
		set_process_input(false)
		return
	var cfg: Dictionary = RegistroCampus.encargos()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for c in cfg["companeros"]:
		_companero(c, rng)
	for n in cfg["nodos_sync"]:
		_nodo(n)
	_construir_ui()
	TimeManager.day_changed.connect(func(_d): completados.clear())

func _pos(c: Dictionary) -> Vector3:
	return Vector3(float(c["x"]), 0.0, float(c["z"]))

func _companero(c: Dictionary, rng: RandomNumberGenerator) -> void:
	var npc := AvatarNPC.new()
	npc.name = "Companero_" + String(c["id"])
	add_child(npc)
	npc.construir(Profile.aleatorio(rng), true, false)
	npc.position = _pos(c)
	npc.rotation_degrees.y = float(c["yaw"])
	npc.colision(true)
	var ind := Label3D.new()
	ind.name = "Indicador"
	ind.text = "!"
	ind.font_size = 72
	ind.pixel_size = 0.006
	ind.modulate = Color(1.0, 0.85, 0.25, 0.9)
	ind.outline_size = 6
	ind.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ind.position = npc.position + Vector3(0, 2.25, 0)
	add_child(ind)
	var nom := Label3D.new()
	nom.text = String(c["nombre"])
	nom.font_size = 30
	nom.pixel_size = 0.004
	nom.modulate = Color(1, 1, 1, 0.85)
	nom.outline_size = 4
	nom.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nom.position = npc.position + Vector3(0, 2.0, 0)
	nom.visibility_range_end = 14.0
	add_child(nom)
	var z := InteractionZone.new()
	z.name = "ZonaHablar_" + String(c["id"])
	z.prompt_text = "Hablar"
	z.zone_size = Vector3(2.6, 2.2, 2.6)
	z.position = npc.position + Vector3(0, 1.0, 0)
	add_child(z)
	var id := String(c["id"])
	z.interacted.connect(func(_p): hablar(id))
	companeros[id] = {"npc": npc, "zona": z, "indicador": ind, "nombre": String(c["nombre"]), "cfg": c}

func _nodo(n: Dictionary) -> void:
	var raiz := Node3D.new()
	raiz.name = String(n["id"])
	raiz.position = _pos(n)
	raiz.visible = false
	add_child(raiz)
	var poste := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 1.3, 0.3)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.17, 0.22)
	bm.material = mat
	poste.mesh = bm
	poste.position = Vector3(0, 0.65, 0)
	raiz.add_child(poste)
	var cabeza := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	var mat2 := StandardMaterial3D.new()
	mat2.albedo_color = Color(0.3, 0.9, 1.0)
	mat2.emission_enabled = true
	mat2.emission = Color(0.3, 0.9, 1.0)
	mat2.emission_energy_multiplier = 2.2
	sm.material = mat2
	cabeza.mesh = sm
	cabeza.position = Vector3(0, 1.5, 0)
	raiz.add_child(cabeza)
	var cuerpo := StaticBody3D.new()
	cuerpo.position = Vector3(0, 0.65, 0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.4, 1.3, 0.4)
	cs.shape = sh
	cuerpo.add_child(cs)
	raiz.add_child(cuerpo)
	var l := Label3D.new()
	l.text = String(n["nombre"])
	l.font_size = 30
	l.pixel_size = 0.004
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 2.0, 0)
	l.modulate = Color(0.6, 1.0, 1.0)
	raiz.add_child(l)
	var z := InteractionZone.new()
	z.name = "ZonaNodo_" + String(n["id"])
	z.prompt_text = "Sincronizar nodo"
	z.zone_size = Vector3(2.4, 2.2, 2.4)
	z.position = Vector3(0, 1.0, 0)
	z.enabled = false
	raiz.add_child(z)
	var idx := nodos.size()
	z.interacted.connect(func(_p): sincronizar(idx))
	nodos.append({"id": String(n["id"]), "nombre": String(n["nombre"]), "raiz": raiz, "zona": z, "luz": mat2, "hecho": false})

# ---------------------------------------------------------------- diálogo y estado

func _construir_ui() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 41
	add_child(cl)
	_hud = PanelContainer.new()
	var sb := UiStyle.panel()
	sb.set_content_margin_all(10)
	sb.bg_color = Color(0.04, 0.07, 0.1, 0.8)
	sb.border_color = Color(0.5, 0.9, 1.0, 0.5)
	_hud.add_theme_stylebox_override("panel", sb)
	_hud.position = Vector2(24, 150)
	_hud.visible = false
	cl.add_child(_hud)
	_hud_txt = UiStyle.label("", 17, Color(0.8, 0.95, 1.0))
	_hud.add_child(_hud_txt)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(centro)
	_panel = PanelContainer.new()
	var sb2 := UiStyle.panel()
	sb2.border_color = Color(0.5, 0.9, 1.0, 0.7)
	sb2.set_border_width_all(2)
	_panel.add_theme_stylebox_override("panel", sb2)
	_panel.visible = false
	centro.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(480, 0)
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)
	_d_nombre = UiStyle.label("", 22, Color(0.55, 0.9, 1.0))
	vb.add_child(_d_nombre)
	_d_texto = UiStyle.label("", 18, Color.WHITE)
	_d_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_d_texto)
	_d_botones = HBoxContainer.new()
	_d_botones.add_theme_constant_override("separation", 10)
	vb.add_child(_d_botones)

func _dialogo(id: String, texto: String, botones: Array) -> void:
	_d_nombre.text = String(companeros[id]["nombre"])
	_d_texto.text = texto
	ultimo_mensaje = texto
	for h in _d_botones.get_children():
		h.queue_free()
	for b in botones:   # [[texto, Callable]]
		var bt := UiStyle.button(String(b[0]), 190)
		bt.pressed.connect(func():
			cerrar_dialogo()
			(b[1] as Callable).call())
		_d_botones.add_child(bt)
	var cerrar := UiStyle.button("Cerrar", 120)
	cerrar.pressed.connect(cerrar_dialogo)
	_d_botones.add_child(cerrar)
	_panel.visible = true
	dialogo_abierto = true
	GameUI.guia_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func cerrar_dialogo() -> void:
	if not dialogo_abierto:
		return
	dialogo_abierto = false
	_panel.visible = false
	GameUI.guia_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if dialogo_abierto and event.is_action_pressed("ui_cancel"):
		cerrar_dialogo()
		get_viewport().set_input_as_handled()

## Destino de «Compañero en apuros» de hoy: rota con el día entre planta baja (K-101) y los pisos 2 (H-201) y 3 (B-301); los pisos altos dan 95 s.
func entrega_hoy() -> Dictionary:
	var e: Dictionary = RegistroCampus.encargos()["entrega"]
	var rot: Array = e.get("rotacion", [])
	var r: Dictionary = rot[TimeManager.day_of_week % rot.size()] if not rot.is_empty() else {"destino": e["destino"], "segundos": e["segundos"], "nota": ""}
	var cod := String(r["destino"])
	return {"destino": cod, "segundos": float(r["segundos"]), "piso": int(cod.substr(2, 1)), "modulo": cod.substr(0, 1), "nota": String(r.get("nota", "")), "radio": float(e["radio"])}

func hecho_hoy(id: String) -> bool:
	return completados.has(id) and int(completados[id]) == TimeManager.day_of_week

## [E] Hablar: ofrece el encargo, pregunta por su avance o agradece.
func hablar(id: String) -> void:
	if dialogo_abierto or GameUI.input_locked or not companeros.has(id):
		return
	if hecho_hoy(id):
		_dialogo(id, "¡Gracias por tu ayuda de hoy! Vuelve mañana, quizá tenga otro encargo.", [])
		return
	if not activo.is_empty() and activo["id"] != id:
		_dialogo(id, "Veo que ya tienes otro encargo en curso. Termínalo y luego platicamos.", [])
		return
	match id:
		"reportero":
			if activo.is_empty():
				var ob := _elegir_objetivo_foto()
				_dialogo(id, "Soy de la Gaceta y me falta una imagen. %s\nLa reviso con los datos de tu última captura. Pago %d Puntos Lince." % [ob["texto"], int(RegistroCampus.encargos()["recompensas"]["foto"])], [["Aceptar encargo", aceptar.bind(id)]])
			else:
				_dialogo(id, "¿Ya tienes la foto? %s" % objetivo_foto["texto"], [["Entregar mi última foto", entregar_foto]])
		"companero":
			var e := entrega_hoy()
			var ruta_txt := "Está en planta baja: el scooter te deja casi en la puerta." if int(e["piso"]) == 1 else "Está en el piso %d del módulo %s: usa el scooter por el andador hasta el pie del módulo, bájate en la zona peatonal y sube por la escalera del patio." % [e["piso"], e["modulo"]]
			if activo.is_empty():
				_dialogo(id, "¡Auxilio! Olvidé mis apuntes en la mochila y tengo que entregarlos en el salón %s. %s ¿Los llevas por mí? Tienes %d segundos." % [e["destino"], ruta_txt, int(e["segundos"])], [["Aceptar encargo", aceptar.bind(id)]])
			else:
				_dialogo(id, "¡Corre! Quedan %d segundos para llegar al salón %s." % [int(tiempo_restante), activo.get("destino", e["destino"])], [])
		"asistente_ceri":
			if activo.is_empty():
				_dialogo(id, "Necesito sincronizar 2 nodos de red repartidos por el campus (los verás brillar). ¿Me ayudas? Pago %d Puntos Lince." % int(RegistroCampus.encargos()["recompensas"]["sync"]), [["Aceptar encargo", aceptar.bind(id)]])
			else:
				_dialogo(id, "Llevas %d de 2 nodos sincronizados. Busca los que brillan en cian." % progreso_sync, [])

func _elegir_objetivo_foto() -> Dictionary:
	var feria_activa := RegistroCampus.evento_activo(RegistroCampus.feria(), TimeManager.day_of_week, TimeManager.hour)
	var opciones: Array[Dictionary] = [
		{"clave": "letras", "contiene": "Letras", "texto": "Toma una foto de las Letras CUCEA con el Modo Foto (P)."},
		{"clave": "feria", "contiene": "Feria", "texto": "Toma una foto de la Feria Estudiantil con el Modo Foto (P)."},
		{"clave": "lluvia", "clima": ["Lluvia", "Tormenta"], "texto": "Toma una foto del campus bajo la lluvia con el Modo Foto (P)."},
	]
	var i := TimeManager.day_of_week % 3
	if i == 1 and not feria_activa:
		i = 0
	return opciones[i]

func aceptar(id: String) -> bool:
	if not activo.is_empty() or hecho_hoy(id):
		return false
	match id:
		"reportero":
			objetivo_foto = _elegir_objetivo_foto()
			activo = {"id": id, "estado": "foto", "t0": Time.get_unix_time_from_system()}
		"companero":
			var e := entrega_hoy()
			var guia: GuiaCampus = location.get("guia")
			var dest := guia.destino_por_texto(String(e["destino"])) if guia != null else {}
			activo = {"id": id, "estado": "entrega", "dest": dest, "total": float(e["segundos"]), "destino": String(e["destino"]), "piso": int(e["piso"]), "radio": float(e["radio"])}
			tiempo_restante = float(e["segundos"])
			if guia != null and not dest.is_empty():
				guia.ir_a(dest)
		"asistente_ceri":
			activo = {"id": id, "estado": "sync"}
			progreso_sync = 0
			for n in nodos:
				n["hecho"] = false
				(n["raiz"] as Node3D).visible = true
				(n["zona"] as InteractionZone).enabled = true
				(n["luz"] as StandardMaterial3D).emission_energy_multiplier = 2.2
	GameUI.toast("📋 Encargo aceptado", 2.0)
	_actualizar_indicadores()
	return true

func _premiar(pts: int, extra: String) -> void:
	var k := Horario.kardex_completar(Horario.kardex_global)
	k["puntos_lince"] = int(k["puntos_lince"]) + pts
	k["encargos"] = int(k["encargos"]) + 1
	if extra != "":
		k[extra] = int(k[extra]) + 1

func _terminar(ok: bool, mensaje: String) -> void:
	var id := String(activo.get("id", ""))
	if ok:
		completados[id] = TimeManager.day_of_week
	activo = {}
	tiempo_restante = 0.0
	for n in nodos:
		(n["raiz"] as Node3D).visible = false
		(n["zona"] as InteractionZone).enabled = false
	ultimo_mensaje = mensaje
	GameUI.toast(mensaje, 3.5)
	_actualizar_indicadores()

## Reportero: valida el JSON de la última captura (posterior a aceptar el encargo, zona o clima pedidos).
func entregar_foto() -> bool:
	if activo.get("id", "") != "reportero":
		return false
	var u := FotoMeta.ultima()
	var pts := int(RegistroCampus.encargos()["recompensas"]["foto"])
	if u.is_empty() or float(u["meta"].get("unix", 0.0)) < float(activo["t0"]):
		ultimo_mensaje = "Todavía no veo ninguna foto nueva. Usa el Modo Foto (P) y vuelve."
		GameUI.toast("📷 " + ultimo_mensaje, 3.0)
		return false
	var meta: Dictionary = u["meta"]
	var ok := false
	if objetivo_foto.has("contiene"):
		ok = String(meta.get("zona", "")).contains(String(objetivo_foto["contiene"]))
	elif objetivo_foto.has("clima"):
		ok = (objetivo_foto["clima"] as Array).has(String(meta.get("clima", "")))
	if not ok:
		ultimo_mensaje = "Esa foto es de «%s» (%s), no es lo que necesito. %s" % [meta.get("zona", "?"), meta.get("clima", "?"), objetivo_foto["texto"]]
		GameUI.toast("📷 " + ultimo_mensaje, 4.0)
		return false
	_premiar(pts, "extracurricular")
	var kf := Horario.kardex_completar(Horario.kardex_global)
	kf["encargos_foto"] = int(kf["encargos_foto"]) + 1
	_terminar(true, "📰 ¡Foto publicada en la Gaceta! +%d Puntos Lince" % pts)
	Insignias.revisar()
	return true

func sincronizar(i: int) -> bool:
	if activo.get("estado", "") != "sync" or i < 0 or i >= nodos.size() or nodos[i]["hecho"]:
		return false
	nodos[i]["hecho"] = true
	(nodos[i]["zona"] as InteractionZone).enabled = false
	(nodos[i]["luz"] as StandardMaterial3D).albedo_color = Color(0.4, 1.0, 0.5)
	(nodos[i]["luz"] as StandardMaterial3D).emission = Color(0.4, 1.0, 0.5)
	progreso_sync += 1
	GameUI.toast("🔗 Nodo sincronizado (%d/2)" % progreso_sync, 2.0)
	if progreso_sync >= nodos.size():
		var pts := int(RegistroCampus.encargos()["recompensas"]["sync"])
		_premiar(pts, "")
		_terminar(true, "💻 ¡Nodos sincronizados! +%d Puntos Lince" % pts)
		for n in nodos:
			(n["luz"] as StandardMaterial3D).albedo_color = Color(0.3, 0.9, 1.0)
			(n["luz"] as StandardMaterial3D).emission = Color(0.3, 0.9, 1.0)
	return true

func _actualizar_indicadores() -> void:
	for id in companeros:
		var ind: Label3D = companeros[id]["indicador"]
		if hecho_hoy(id):
			ind.text = "✓"
			ind.modulate = Color(0.4, 1.0, 0.5, 0.85)
		elif activo.get("id", "") == id:
			ind.text = "…"
			ind.modulate = Color(0.5, 0.9, 1.0, 0.9)
		else:
			ind.text = "!"
			ind.modulate = Color(1.0, 0.85, 0.25, 0.9)

func _process(delta: float) -> void:
	_t_anim += delta
	for id in companeros:   # el indicador flota suavemente
		var ind: Label3D = companeros[id]["indicador"]
		ind.position.y = (companeros[id]["npc"] as Node3D).position.y + 2.25 + sin(_t_anim * 2.0) * 0.06
	if activo.get("estado", "") == "entrega":
		tiempo_restante -= delta
		var j = location.player
		var dest: Dictionary = activo.get("dest", {})
		if j != null and not dest.is_empty():
			var dp: Vector3 = dest["pos"]
			var plano := Vector2(j.global_position.x - dp.x, j.global_position.z - dp.z).length()
			if plano <= float(activo["radio"]) and absf((j.global_position.y - 0.9) - dp.y) < 1.8:
				var pts := int(RegistroCampus.encargos()["recompensas"]["entrega"])
				var rapido := tiempo_restante > 0.4 * float(activo["total"])
				if rapido:
					pts += int(RegistroCampus.encargos()["recompensas"]["entrega_rapida"])
				_premiar(pts, "")
				var ka := Horario.kardex_completar(Horario.kardex_global)
				ka["encargos_apuntes"] = int(ka["encargos_apuntes"]) + 1
				var guia: GuiaCampus = location.get("guia")
				if guia != null:
					guia.cancelar()
				_terminar(true, "📚 ¡Apuntes entregados%s! +%d Puntos Lince" % [" a tiempo récord" if rapido else "", pts])
				Insignias.revisar()
				return
		if tiempo_restante <= 0.0:
			var guia2: GuiaCampus = location.get("guia")
			if guia2 != null:
				guia2.cancelar()
			_terminar(false, "⏱ Se acabó el tiempo: tu compañero entregó tarde. Inténtalo otro día.")
	# HUD del encargo activo
	if activo.is_empty():
		_hud.visible = false
	else:
		_hud.visible = not Clima.interior
		match String(activo["estado"]):
			"foto":
				_hud_txt.text = "📋 Gaceta: " + String(objetivo_foto["texto"])
			"entrega":
				_hud_txt.text = "📋 Apuntes → %s%s · ⏱ %d s" % [activo["destino"], " (piso %d)" % int(activo["piso"]) if int(activo["piso"]) > 1 else "", maxi(int(tiempo_restante), 0)]
			"sync":
				_hud_txt.text = "📋 Sincroniza los nodos: %d/2" % progreso_sync
