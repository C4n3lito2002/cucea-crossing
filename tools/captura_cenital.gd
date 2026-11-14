extends Node

## Captura cenital de comprobación (NO es parte del juego; se inyecta con tools/run_captura.sh): cámara ortogonal desde el cielo con el mismo encuadre
## y escala (0.80 m/px) que el mapa oficial `mapas cucea/mapa-cucea-optimizado.png`, y genera
##   docs/comparativa_mapa_cenital_3d.png  (mapa oficial | maqueta 3D, lado a lado)
##   docs/comparativa_mapa_overlay.png     (los dos superpuestos al 50 %)
## Marcas: origen del mapa oficial (px 662,1648) = (0,0) del mundo; arriba = −z.

const ORIGEN_PX := Vector2(662, 1648)
const ESCALA := 0.8
const W := 1494
const H := 2000

func _ready() -> void:
	PortadaCinematica.mostrada = true
	await get_tree().create_timer(1.0).timeout
	Profile.reset()
	Mission.iniciar_exploracion()
	Settings.calidad = 2
	await Mission.travel(Mission.SCENE_CAMPUS_LIBRE)
	await get_tree().create_timer(1.5).timeout
	var loc := get_tree().current_scene
	TimeManager.time_scale = 0.0
	TimeManager.hour = 12.0
	Clima.set_modo("despejado")
	Clima.forzar("despejado")
	Clima.nubosidad = 0.0
	loc.ciclo.actualizar()
	var we := get_tree().get_first_node_in_group("mundo_env") as WorldEnvironment
	we.environment.fog_enabled = false
	we.environment.volumetric_fog_enabled = false
	we.environment.ssao_enabled = false
	we.environment.glow_enabled = false
	GameUI.visible = false
	loc.minimapa.visible = false
	loc.player.visible = false
	var sv := SubViewport.new()
	sv.size = Vector2i(W, H)
	sv.own_world_3d = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.msaa_3d = Viewport.MSAA_2X
	add_child(sv)
	var cam := Camera3D.new()
	sv.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = float(H) * ESCALA
	cam.far = 4000.0
	var centro_px := Vector2(W, H) / 2.0
	var cx := (centro_px.x - ORIGEN_PX.x) * ESCALA
	var cz := (centro_px.y - ORIGEN_PX.y) * ESCALA
	cam.global_position = Vector3(cx, 1200.0, cz)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.current = true
	for i in 12:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	var img3d := sv.get_texture().get_image()
	img3d.convert(Image.FORMAT_RGBA8)
	var mapa := Image.load_from_file("/Users/cris/Desktop/cucea-crossing-claude/mapas cucea/mapa-cucea-optimizado.png")
	mapa.resize(W, H, Image.INTERPOLATE_LANCZOS)
	mapa.convert(Image.FORMAT_RGBA8)
	img3d.save_png("/Users/cris/Desktop/cucea-crossing-claude/docs/cenital_3d_solo.png")
	var lado := Image.create(W * 2, H, false, Image.FORMAT_RGBA8)
	lado.blit_rect(mapa, Rect2i(0, 0, W, H), Vector2i(0, 0))
	lado.blit_rect(img3d, Rect2i(0, 0, W, H), Vector2i(W, 0))
	lado.save_png("/Users/cris/Desktop/cucea-crossing-claude/docs/comparativa_mapa_cenital_3d.png")
	var ov := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			ov.set_pixel(x, y, mapa.get_pixel(x, y).lerp(img3d.get_pixel(x, y), 0.5))
	ov.save_png("/Users/cris/Desktop/cucea-crossing-claude/docs/comparativa_mapa_overlay.png")
	print("SHOT listo")
	get_tree().quit()
