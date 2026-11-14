extends Node

## Inventario del campus vivo (NO es parte del juego; se inyecta con tools/run_captura.sh). Cuenta lo que realmente existe en la escena y lo escribe en
## JSON (INVENTARIO_JSON) para que tools/generar_inventario.py arme docs/INVENTARIO_CAMPUS.md con cifras exactas.

func _contar_mm(loc: Node, patron: String) -> int:
	var total := 0
	for n in loc.find_children(patron, "MultiMeshInstance3D", false, false):
		total += (n as MultiMeshInstance3D).multimesh.instance_count
	return total

func _ready() -> void:
	PortadaCinematica.mostrada = true
	await get_tree().create_timer(1.0).timeout
	Profile.reset()
	Mission.iniciar_exploracion()
	Settings.calidad = 2
	await Mission.travel(Mission.SCENE_CAMPUS_LIBRE)
	await get_tree().create_timer(2.0).timeout
	var loc := get_tree().current_scene
	TimeManager.time_scale = 0.0
	TimeManager.day_of_week = 1
	TimeManager.hour = 12.0
	Clima.set_modo("despejado")
	Clima.forzar("despejado")
	await get_tree().create_timer(1.0).timeout
	var inv := {}
	var est: Estudiantes = loc.get_node("Estudiantes")
	var miembros := 0
	for g in est._grupos:
		miembros += (g["miembros"] as Array).size()
	inv["grupos_caminando"] = est._grupos.size()
	inv["estudiantes_caminando"] = miembros
	inv["estudiantes_sentados_palapas"] = est._sentados.size()
	inv["estudiantes_sentados_ciberjardin"] = loc.ciberjardin.sentados.size()
	inv["refugiados_lluvia_ciberjardin"] = loc.ciberjardin.refugiados.size()
	inv["pergolas_ciberjardin"] = loc.ciberjardin.pergolas.size()
	inv["asientos_libres_ciberjardin"] = loc.ciberjardin.asientos_libres
	inv["repartidores_scooter"] = loc.scooters.riders.size()
	var slots := 0
	for c in loc.scooters.ciclos:
		slots += (c["slots"] as Array).size()
	inv["ciclopuertos"] = loc.scooters.ciclos.size()
	inv["slots_ciclopuerto"] = slots
	inv["scooters"] = loc.scooters.scooters.size()
	inv["fotografos_npc"] = loc.mobiliario.fotografos.size()
	var por_tipo := {}
	for e in loc.mobiliario.elementos:
		por_tipo[e["tipo"]] = int(por_tipo.get(e["tipo"], 0)) + 1
	inv["mobiliario_por_tipo"] = por_tipo
	inv["stands_feria"] = loc.feria.stands.size() if loc.feria != null else 0
	inv["companeros_encargos"] = loc.encargos.companeros.size() if loc.encargos != null else 0
	inv["nodos_sync"] = loc.encargos.nodos.size() if loc.encargos != null else 0
	inv["farolas"] = loc.ciclo.farolas.size()
	inv["arboles"] = _contar_mm(loc, "Arboles*")
	inv["autos_estacionados"] = _contar_mm(loc, "Autos")
	inv["puertas_salon"] = loc.placas_aula.total()
	inv["npc_total_en_grupo_npc_vida"] = get_tree().get_nodes_in_group("npc_vida").size()
	inv["npc_visibles_ahora"] = get_tree().get_nodes_in_group("npc_vida").filter(func(n): return (n as Node3D).is_visible_in_tree()).size()
	# la hora del ensayo: músicos (existen al entrar al Aula Magna)
	inv["musicos_registro"] = RegistroCampus.ensayo()["musicos"].size()
	# Kiosco / interactuables
	var zonas := get_tree().get_nodes_in_group("zonas_interaccion")
	inv["zonas_interaccion"] = zonas.size()
	var prompts := {}
	for z in loc.find_children("*", "InteractionZone", true, false):
		var t := String((z as InteractionZone).prompt_text)
		prompts[t] = int(prompts.get(t, 0)) + 1
	inv["zonas_por_prompt"] = prompts
	var f := FileAccess.open(OS.get_environment("INVENTARIO_JSON") if OS.get_environment("INVENTARIO_JSON") != "" else "/tmp/inventario.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(inv, "\t"))
	f.close()
	print("SHOT inventario ", JSON.stringify(inv))
	get_tree().quit()
