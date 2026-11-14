extends Node

## Autoload "Settings": opciones del jugador, guardadas en user://settings.cfg.
##  - calidad gráfica (0 Bajo, 1 Medio, 2 Alto): MSAA, escala 3D y sombras del sol
##  - volumen maestro / música / efectos (buses de audio; "Musica" y "Efectos" se crean si no existen)
##  - pantalla completa y sensibilidad del mouse

signal changed

const PATH := "user://settings.cfg"
const CALIDADES := ["Bajo", "Medio", "Alto"]

var calidad := 1
var pantalla_completa := false
var vol_master := 0.8
var vol_musica := 0.8
var vol_efectos := 0.8
var sens_mouse := 1.0
var minimapa_rotar := true      # minimapa: true = "arriba" es hacia donde miras; false = norte fijo arriba
## Escalado 3D: "auto" activa FSR 2.2 cuando la resolución de la ventana supera 1080p; "si" siempre; "no" nunca (escalado bilineal). La
## interfaz 2D siempre se dibuja a resolución nativa. Solo el render 3D se hace a menos píxeles y FSR 2.2 lo reconstruye.
const FSR_UMBRAL_PIXELES := 1920 * 1080
const FSR_OPCIONES := ["auto", "si", "no"]
## Calibración de pases de pantalla para el M2 (ver benchmark): SSR de tormenta con 10 pasos (20 antes) y niebla volumétrica en rejilla reducida.
const SSR_PASOS := 10
const FOG_VOL_TAMANO := 40
const FOG_VOL_PROFUNDIDAD := 32
## Guardia de cuadros (M2 caliente): si el tiempo por cuadro pasa de 18 ms (< 55 fps) durante 2.5 s con el SSR de tormenta o la niebla volumétrica
## encendidos, se apagan (primero el SSR, que es lo más caro: ~3x el cuadro con la máquina caliente, sin importar sus pasos). Se rearman al despejar.
const AHORRO_MS := 18.0
const AHORRO_SEG := 2.5
var ms_cuadro := 16.7
var ahorro_ssr := false
var ahorro_niebla := false
var _t_lento := 0.0
var fsr := "no"                 # por defecto "Nunca": en el M2 el compute temporal de FSR 2.2 no recupera tiempo de cuadro (ver NOTAS.md)
var fsr_escala := 0.67          # escala de render 3D con FSR 2.2 (0.67 ≈ modo "calidad": 1.5× de reconstrucción por eje)
var pixeles_forzados := 0       # pruebas: simula una resolución de ventana (0 = la real)
var camara_primera := false   # cámara por defecto: true = primera persona

func _ready() -> void:
	_asegurar_buses()
	load_config()
	apply_all()
	get_tree().root.size_changed.connect(func(): aplicar_escalado(get_viewport()))   # el modo "auto" depende del tamaño de la ventana

func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless" or delta <= 0.0 or Engine.time_scale <= 0.0:
		return
	evaluar_ahorro(delta / Engine.time_scale * 1000.0, delta / Engine.time_scale)

## Evalúa un cuadro de `ms` milisegundos (`dt` s de reloj real): apaga el SSR y luego la niebla volumétrica si el equipo no da 55 fps sostenidos.
func evaluar_ahorro(ms: float, dt: float) -> void:
	ms_cuadro = lerpf(ms_cuadro, ms, 0.08)
	if ms_cuadro > AHORRO_MS:
		_t_lento += dt
	else:
		_t_lento = maxf(_t_lento - dt * 2.0, 0.0)
	if _t_lento < AHORRO_SEG:
		return
	_t_lento = 0.0
	if not ahorro_ssr and calidad >= 2 and Clima.humedad > 0.25 and not Clima.interior:
		ahorro_ssr = true
		for we in get_tree().get_nodes_in_group("mundo_env"):
			(we as WorldEnvironment).environment.ssr_enabled = false
	elif not ahorro_niebla and calidad >= 2 and not Clima.interior and Clima.humedad <= 0.25:
		ahorro_niebla = true

func load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	calidad = clampi(int(cfg.get_value("grafico", "calidad", calidad)), 0, 2)
	pantalla_completa = bool(cfg.get_value("grafico", "pantalla_completa", pantalla_completa))
	vol_master = clampf(float(cfg.get_value("audio", "master", vol_master)), 0.0, 1.0)
	vol_musica = clampf(float(cfg.get_value("audio", "musica", vol_musica)), 0.0, 1.0)
	vol_efectos = clampf(float(cfg.get_value("audio", "efectos", vol_efectos)), 0.0, 1.0)
	sens_mouse = clampf(float(cfg.get_value("control", "sens_mouse", sens_mouse)), 0.25, 3.0)
	camara_primera = bool(cfg.get_value("control", "camara_primera", camara_primera))
	minimapa_rotar = bool(cfg.get_value("control", "minimapa_rotar", minimapa_rotar))
	fsr = String(cfg.get_value("grafico", "fsr", fsr))
	if not FSR_OPCIONES.has(fsr):
		fsr = "no"

func save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("grafico", "calidad", calidad)
	cfg.set_value("grafico", "pantalla_completa", pantalla_completa)
	cfg.set_value("audio", "master", vol_master)
	cfg.set_value("audio", "musica", vol_musica)
	cfg.set_value("audio", "efectos", vol_efectos)
	cfg.set_value("control", "sens_mouse", sens_mouse)
	cfg.set_value("control", "camara_primera", camara_primera)
	cfg.set_value("control", "minimapa_rotar", minimapa_rotar)
	cfg.set_value("grafico", "fsr", fsr)
	cfg.save(PATH)

## Cambia una opción por nombre (calidad, pantalla_completa, vol_master, vol_musica, vol_efectos, sens_mouse, camara_primera).
func set_value(clave: String, valor: Variant) -> void:
	set(clave, valor)
	apply_all()
	save_config()
	changed.emit()

func apply_all() -> void:
	_apply_audio()
	_apply_display()
	apply_graphics()

# ---------------------------------------------------------------- audio

func _asegurar_buses() -> void:
	for nombre in ["Musica", "Efectos"]:
		if AudioServer.get_bus_index(nombre) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, nombre)
			AudioServer.set_bus_send(idx, "Master")
	# "Exterior": lluvia, viento, tráfico, pájaros, campana y murmullo; sale por Efectos y se amortigua dentro de los salones
	if AudioServer.get_bus_index("Exterior") == -1:
		AudioServer.add_bus()
		var ie := AudioServer.bus_count - 1
		AudioServer.set_bus_name(ie, "Exterior")
		AudioServer.set_bus_send(ie, "Efectos")
		var lpf := AudioEffectLowPassFilter.new()
		lpf.cutoff_hz = 900.0
		AudioServer.add_bus_effect(ie, lpf)
		AudioServer.set_bus_effect_enabled(ie, 0, false)

	# "Musica": reverb (espacio cálido) y un pasa-bajos que se enciende en los momentos íntimos (lluvia, Ciberjardín)
	var im := AudioServer.get_bus_index("Musica")
	if im != -1 and AudioServer.get_bus_effect_count(im) == 0:
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.82
		rev.damping = 0.45
		rev.wet = 0.38
		rev.dry = 0.9
		AudioServer.add_bus_effect(im, rev)
		var lpf_m := AudioEffectLowPassFilter.new()
		lpf_m.cutoff_hz = 2800.0
		AudioServer.add_bus_effect(im, lpf_m)
		AudioServer.set_bus_effect_enabled(im, 1, false)
	# "Lluvia": la lluvia continua pasa por un pasa-bajos cuando estás bajo techo (Ciberjardín, arcadas) o en un interior
	if AudioServer.get_bus_index("Lluvia") == -1:
		AudioServer.add_bus()
		var il := AudioServer.bus_count - 1
		AudioServer.set_bus_name(il, "Lluvia")
		AudioServer.set_bus_send(il, "Exterior")
		var lpf_l := AudioEffectLowPassFilter.new()
		lpf_l.cutoff_hz = 1500.0
		AudioServer.add_bus_effect(il, lpf_l)
		AudioServer.set_bus_effect_enabled(il, 0, false)
	# "EnsayoSala" (ensayo de cuerdas oído dentro del Aula Magna: reverb de sala) y "EnsayoExt" (oído desde afuera: pasa-bajos y más bajo)
	if AudioServer.get_bus_index("EnsayoSala") == -1:
		AudioServer.add_bus()
		var is_ := AudioServer.bus_count - 1
		AudioServer.set_bus_name(is_, "EnsayoSala")
		AudioServer.set_bus_send(is_, "Efectos")
		var rev_s := AudioEffectReverb.new()
		rev_s.room_size = 0.9
		rev_s.damping = 0.4
		rev_s.wet = 0.5
		rev_s.dry = 0.85
		AudioServer.add_bus_effect(is_, rev_s)
	if AudioServer.get_bus_index("EnsayoExt") == -1:
		AudioServer.add_bus()
		var ix2 := AudioServer.bus_count - 1
		AudioServer.set_bus_name(ix2, "EnsayoExt")
		AudioServer.set_bus_send(ix2, "Efectos")
		var lpf_e := AudioEffectLowPassFilter.new()
		lpf_e.cutoff_hz = 1100.0
		AudioServer.add_bus_effect(ix2, lpf_e)
		AudioServer.set_bus_volume_db(ix2, -7.0)
	# "Clase": voz del profesor y ambiente del aula, adentro (limpio). "ClaseExterior": lo mismo oído desde la galería con la puerta
	# cerrada (pasa-bajos y más bajo); al abrir la puerta pasa a "Clase".
	if AudioServer.get_bus_index("Clase") == -1:
		AudioServer.add_bus()
		var ic := AudioServer.bus_count - 1
		AudioServer.set_bus_name(ic, "Clase")
		AudioServer.set_bus_send(ic, "Efectos")
	if AudioServer.get_bus_index("ClaseExterior") == -1:
		AudioServer.add_bus()
		var ix := AudioServer.bus_count - 1
		AudioServer.set_bus_name(ix, "ClaseExterior")
		AudioServer.set_bus_send(ix, "Efectos")
		var lpf2 := AudioEffectLowPassFilter.new()
		lpf2.cutoff_hz = 650.0
		AudioServer.add_bus_effect(ix, lpf2)
		AudioServer.set_bus_volume_db(ix, -9.0)

## Dentro de un salón el sonido exterior (bus "Exterior") se apaga con un pasa-bajos y baja de volumen.
var silencio := false      # Zona de Silencio de la biblioteca: el exterior se apaga por completo
var _dentro := false

func set_ambiente_interior(dentro: bool) -> void:
	_dentro = dentro
	var idx := AudioServer.get_bus_index("Exterior")
	if idx == -1:
		return
	AudioServer.set_bus_effect_enabled(idx, 0, dentro)
	_aplicar_exterior()

## Zona de Silencio (biblioteca): el murmullo y el ambiente exterior se apagan por completo (−80 dB) y la música casi no se oye.
func set_silencio(si: bool) -> void:
	silencio = si
	_aplicar_exterior()

func _aplicar_exterior() -> void:
	var idx := AudioServer.get_bus_index("Exterior")
	if idx != -1:
		AudioServer.set_bus_volume_db(idx, -80.0 if silencio else (-10.0 if _dentro else 0.0))

func _apply_audio() -> void:
	_set_bus("Master", vol_master)
	_set_bus("Musica", vol_musica)
	_set_bus("Efectos", vol_efectos)

func _set_bus(nombre: String, lineal: float) -> void:
	var idx := AudioServer.get_bus_index(nombre)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, lineal <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(lineal, 0.001)))

# ---------------------------------------------------------------- pantalla / gráficos

## Sombras según el clima: con lluvia fuerte/tormenta el cielo está cubierto (no hay sombras solares duras a distancia), así que la
## luz direccional pasa a UNA cascada ortogonal de 60 m (y se apagan las sombras de follaje y de las personas lejanas); al despejar
## vuelven las 2 cascadas (150/200 m). Con histéresis (entra con lluvia > 0.55, sale con < 0.35).
var sombras_tormenta := false

func actualizar_sombras_clima(forzar := false) -> void:
	if calidad <= 0:
		return
	var nuevo := sombras_tormenta
	if Clima.lluvia > 0.55:
		nuevo = true
	elif Clima.lluvia < 0.35:
		nuevo = false
	if nuevo == sombras_tormenta and not forzar:
		return
	sombras_tormenta = nuevo
	for luz in get_tree().get_nodes_in_group("sol"):
		if luz is DirectionalLight3D:
			if sombras_tormenta:
				luz.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				luz.directional_shadow_max_distance = 60.0
			else:
				luz.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				luz.directional_shadow_max_distance = 200.0 if calidad >= 2 else 150.0
	for n in get_tree().get_nodes_in_group("sombras_detalle"):
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if sombras_tormenta else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	get_tree().call_group("sombras_clima", "set_sombra_clima", not sombras_tormenta)

func _apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var modo := DisplayServer.WINDOW_MODE_FULLSCREEN if pantalla_completa else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != modo:
		DisplayServer.window_set_mode(modo)

## Aplica la calidad al viewport y a las luces del grupo "sol" (las crea Location). Se llama al cargar cada escena.
func apply_graphics() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	match calidad:
		0:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			vp.scaling_3d_scale = 0.75
		1:
			vp.msaa_3d = Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			vp.scaling_3d_scale = 1.0
		_:
			vp.msaa_3d = Viewport.MSAA_2X   # 4X costaba ≈2 ms por cuadro en el M2 y rompía los 60 FPS; Alta suma SSAO fuerte, SSR y 4 cascadas
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			vp.scaling_3d_scale = 1.0
	aplicar_escalado(vp)
	for luz in get_tree().get_nodes_in_group("sol"):
		if luz is DirectionalLight3D:
			luz.shadow_enabled = calidad > 0
			luz.directional_shadow_max_distance = 200.0 if calidad >= 2 else 150.0
			luz.shadow_blur = 1.6 if calidad >= 2 else 1.2          # sombras suaves (PCF)
			luz.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if calidad >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			luz.shadow_normal_bias = 1.2
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH if calidad >= 2 else (RenderingServer.SHADOW_QUALITY_SOFT_LOW if calidad == 1 else RenderingServer.SHADOW_QUALITY_HARD))
	# costo de SSR/SSAO: el SSR sin desenfoque por rugosidad y el SSAO a calidad baja bastan para el piso mojado y el contacto de muros
	RenderingServer.environment_set_ssr_roughness_quality(RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_DISABLED)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW if calidad < 2 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2.0, 50.0, 300.0)
	# niebla volumétrica calibrada para el M2: rejilla de 40x40x32 en vez de 64x64x64 (≈ 4x menos celdas) con el filtro activo para no ver bandas
	RenderingServer.environment_set_volumetric_fog_volume_size(FOG_VOL_TAMANO, FOG_VOL_PROFUNDIDAD)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	aplicar_postproceso()
	Texturas.refrescar(get_tree())
	actualizar_sombras_clima(true)

## Píxeles de la ventana (resolución efectiva de salida).
func pixeles_ventana() -> int:
	if pixeles_forzados > 0:
		return pixeles_forzados
	var sz := DisplayServer.window_get_size()
	return sz.x * sz.y

## ¿Se usa FSR 2.2 ahora? ("auto": solo por encima de 1080p)
func fsr_activo() -> bool:
	match fsr:
		"si":
			return true
		"no":
			return false
	return pixeles_ventana() > FSR_UMBRAL_PIXELES

## Elige el escalado 3D: con FSR 2.2 el 3D se renderiza a `fsr_escala` y se reconstruye a la resolución de la ventana; si no, bilineal con
## la escala de la calidad gráfica (`fsr_escala` = 0.67 por defecto). El 2D (interfaz) no se toca.
func aplicar_escalado(vp: Viewport) -> void:
	if fsr_activo():
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		vp.scaling_3d_scale = fsr_escala
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 0.75 if calidad == 0 else 1.0

## Post-procesado del WorldEnvironment: tonemap ACES siempre; SSAO y glow en calidad Media/Alta (apagados en Baja).
func aplicar_postproceso() -> void:
	for we in get_tree().get_nodes_in_group("mundo_env"):
		var env: Environment = (we as WorldEnvironment).environment
		if env == null:
			continue
		env.tonemap_mode = Environment.TONE_MAPPER_ACES if calidad > 0 else Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.0
		env.tonemap_white = 6.0
		env.ssao_enabled = calidad > 0
		env.ssao_radius = 1.4
		env.ssao_intensity = 1.5 if calidad >= 2 else 1.2
		env.ssao_power = 1.6
		env.ssao_detail = 0.5
		env.ssao_light_affect = 0.15
		env.glow_enabled = calidad > 0
		env.glow_intensity = 0.55
		env.glow_strength = 0.9
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 1.1
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		env.ssr_enabled = calidad >= 2 and Clima.humedad > 0.25 and not Clima.interior and not ahorro_ssr
		env.ssr_max_steps = SSR_PASOS
		env.ssr_fade_in = 0.2
		env.ssr_fade_out = 1.6
		env.ssr_depth_tolerance = 0.4
