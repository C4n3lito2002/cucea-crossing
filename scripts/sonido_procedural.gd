class_name SonidoProcedural
extends RefCounted

## Sonidos sintetizados por código (sin archivos de audio): viento, tráfico lejano, grillos, cantos de pájaro y pasos.
## Todo es gratis y se genera una sola vez (caché).

const RATE := 22050

static var _cache := {}

static func _wav(muestras: PackedFloat32Array, bucle := false, tasa := RATE) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(muestras.size() * 2)
	for i in muestras.size():
		bytes.encode_s16(i * 2, int(clampf(muestras[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = tasa
	w.stereo = false
	w.data = bytes
	if bucle:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = muestras.size()
	return w

## Une el final con el inicio con un fundido para que el bucle no suene a corte.
static func _bucle(s: PackedFloat32Array, n: int, fade: int) -> PackedFloat32Array:
	var salida := PackedFloat32Array()
	salida.resize(n)
	for i in n:
		salida[i] = s[i]
	for i in fade:
		var k := float(i) / fade
		salida[i] = s[i] * k + s[n + i] * (1.0 - k)
	return salida

static func _ruido_filtrado(segundos: float, alfa: float, lfo_hz: float, lfo_prof: float, semilla: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var n := int(segundos * RATE)
	var fade := int(0.25 * RATE)
	var s := PackedFloat32Array()
	s.resize(n + fade)
	var y := 0.0
	for i in n + fade:
		y += alfa * (rng.randf_range(-1.0, 1.0) - y)
		var lfo := 1.0 - lfo_prof * 0.5 * (1.0 + sin(TAU * lfo_hz * float(i) / RATE))
		s[i] = y * lfo
	# normalizar
	var m := 0.001
	for v in s:
		m = maxf(m, absf(v))
	for i in s.size():
		s[i] = s[i] / m * 0.8
	return _bucle(s, n, fade)

## Voz de profesor "estilizada" (síntesis por formantes, sin palabras): fuente glotal en diente de sierra filtrada por tres
## resonadores con los formantes de una vocal por sílaba, con entonación que baja al final de cada frase y pausas entre palabras y
## frases. 7 s a 11 kHz, en bucle.
static func voz_profesor() -> AudioStreamWAV:
	if _cache.has("voz_profesor"):
		return _cache["voz_profesor"]
	var tasa := 11025
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var total := int(7.0 * tasa)
	var s := PackedFloat32Array()
	s.resize(total)
	var vocales := [[800.0, 1200.0, 2500.0], [450.0, 1900.0, 2500.0], [300.0, 2200.0, 3000.0], [500.0, 900.0, 2400.0], [350.0, 700.0, 2300.0]]
	var y1 := [0.0, 0.0, 0.0]
	var y2 := [0.0, 0.0, 0.0]
	var fase := 0.0
	var pos := int(0.15 * tasa)
	var f0_frase := 118.0
	var silabas_frase := 0
	while pos < total - int(0.5 * tasa):
		if silabas_frase == 0:
			f0_frase = rng.randf_range(108.0, 135.0)
			silabas_frase = rng.randi_range(8, 16)
		var n_sil := rng.randi_range(1, 4)
		for k in n_sil:
			var dur := int(rng.randf_range(0.11, 0.21) * tasa)
			var v: Array = vocales[rng.randi() % vocales.size()]
			var f0 := f0_frase * (0.85 + 0.15 * float(silabas_frase) / 16.0) * (1.0 + rng.randf_range(-0.04, 0.06))
			var coef: Array = []
			for fi in 3:
				var r := 0.965
				var th := TAU * float(v[fi]) / tasa
				coef.append([2.0 * r * cos(th), -r * r, 1.0 - r])
			for i in dur:
				if pos + i >= total:
					break
				var env := sin(PI * float(i) / dur)
				env = pow(env, 0.6)
				fase += (f0 * (1.0 + 0.012 * sin(float(i) * 0.05))) / tasa
				fase -= floorf(fase)
				var x := (fase * 2.0 - 1.0) * 0.6 + rng.randf_range(-0.04, 0.04)
				var suma := 0.0
				for fi in 3:
					var c: Array = coef[fi]
					var y: float = c[2] * x + c[0] * y1[fi] + c[1] * y2[fi]
					y2[fi] = y1[fi]
					y1[fi] = y
					suma += y * [1.0, 0.75, 0.4][fi]
				s[pos + i] += suma * env * 3.0
			pos += dur
			silabas_frase -= 1
		pos += int(rng.randf_range(0.05, 0.13) * tasa)           # pausa entre palabras
		if rng.randf() < 0.2 or silabas_frase <= 0:
			pos += int(rng.randf_range(0.35, 0.7) * tasa)        # pausa entre frases
			silabas_frase = 0
	s = _normalizar(s, 0.8)
	var f_in := int(0.25 * tasa)
	for i in f_in:
		var k := float(i) / f_in
		s[i] *= k
		s[total - 1 - i] *= k
	_cache["voz_profesor"] = _wav(s, true, tasa)
	return _cache["voz_profesor"]

## Ambiente de aula: tecleo leve de laptops, pasar páginas, marcador/gis ocasional y un fondo de sala muy suave. 8 s a 11 kHz.
static func ambiente_clase() -> AudioStreamWAV:
	if _cache.has("ambiente_clase"):
		return _cache["ambiente_clase"]
	var tasa := 11025
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var total := int(8.0 * tasa)
	var s := PackedFloat32Array()
	s.resize(total)
	var y := 0.0
	for i in total:   # sala: ruido grave muy bajo
		y += 0.04 * (rng.randf_range(-1.0, 1.0) - y)
		s[i] = y * 0.25
	for b in 12:      # ráfagas de tecleo
		var t := rng.randf() * 7.0
		var clics := rng.randi_range(4, 9)
		for c in clics:
			var ini := int((t + c * rng.randf_range(0.07, 0.13)) * tasa)
			var amp := rng.randf_range(0.12, 0.3)
			var ruido_prev := 0.0
			for i in int(0.004 * tasa):
				if ini + i < total:
					var r := rng.randf_range(-1.0, 1.0)
					s[ini + i] += (r - ruido_prev) * amp * exp(-float(i) / (0.0012 * tasa))
					ruido_prev = r
	for pg in 3:      # pasar página
		var ini := int(rng.randf_range(0.5, 7.0) * tasa)
		var dur := int(0.28 * tasa)
		var prev := 0.0
		for i in dur:
			if ini + i < total:
				var r := rng.randf_range(-1.0, 1.0)
				s[ini + i] += (r - prev) * 0.35 * sin(PI * float(i) / dur) * 0.6
				prev = r
	for mk in 2:      # marcador sobre el pintarrón
		var ini := int(rng.randf_range(0.5, 6.5) * tasa)
		var dur := int(0.5 * tasa)
		var y1 := 0.0
		var y2 := 0.0
		var th := TAU * 1800.0 / tasa
		for i in dur:
			if ini + i < total:
				var x := rng.randf_range(-1.0, 1.0)
				var yy := (1.0 - 0.94) * x + 2.0 * 0.94 * cos(th) * y1 - 0.94 * 0.94 * y2
				y2 = y1
				y1 = yy
				s[ini + i] += yy * 1.3 * sin(PI * float(i) / dur) * (0.6 + 0.4 * sin(float(i) * 0.012))
	s = _normalizar(s, 0.7)
	_cache["ambiente_clase"] = _wav(s, true, tasa)
	return _cache["ambiente_clase"]

## Nota de piano eléctrico (Do central, 261.63 Hz, 4.5 s): tono cálido con ataque suave, parciales con caída distinta y un leve trémolo.
## Se toca con `pitch_scale = 2^((midi-60)/12)`.
static func piano_electrico() -> AudioStreamWAV:
	if _cache.has("piano_e"):
		return _cache["piano_e"]
	var n := int(4.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := 261.63
	for i in n:
		var t := float(i) / RATE
		var ataque := minf(1.0, t * 90.0)
		var cuerpo := sin(TAU * f * t) * exp(-t * 0.9) + 0.45 * sin(TAU * f * 2.0 * t) * exp(-t * 1.6) + 0.18 * sin(TAU * f * 3.0 * t) * exp(-t * 2.6)
		var campana := 0.22 * sin(TAU * f * 5.97 * t) * exp(-t * 9.0)     # el "tine" del piano eléctrico
		var tremolo := 1.0 - 0.12 * (0.5 + 0.5 * sin(TAU * 4.6 * t))
		s[i] = (cuerpo + campana) * ataque * tremolo
	_cache["piano_e"] = _wav(_normalizar(s, 0.8))
	return _cache["piano_e"]

## Colchón de cuerdas suaves (Do central, 6 s): tres voces ligeramente desafinadas, ataque lento y cola larga, sin armónicos agudos.
static func cuerdas_suaves() -> AudioStreamWAV:
	if _cache.has("cuerdas"):
		return _cache["cuerdas"]
	var n := int(6.0 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := 261.63
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 1.1) * exp(-maxf(t - 1.4, 0.0) * 0.55)
		var v := 0.0
		for d in [-0.004, 0.0, 0.0035]:
			var ph := fposmod(f * (1.0 + d) * t, 1.0)
			v += (ph * 2.0 - 1.0) * 0.5 + sin(TAU * f * (1.0 + d) * t) * 0.5
		y += 0.12 * (v / 3.0 - y)      # pasa-bajos: suaviza la sierra
		s[i] = y * env
	_cache["cuerdas"] = _wav(_normalizar(s, 0.7))
	return _cache["cuerdas"]

## Violín solista (Do central, 2.6 s): sierra suavizada con 9 armónicos que decaen, ataque de arco de 70 ms y vibrato que entra tras 0.3 s.
## Cálido y sin aspereza: pasa-bajos suave y una pequeña resonancia del cuerpo. Se transporta con pitch_scale.
static func violin_solista() -> AudioStreamWAV:
	if _cache.has("violin_solista"):
		return _cache["violin_solista"]
	var n := int(2.6 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := 261.63
	var fase := 0.0
	var y := 0.0
	var cuerpo := 0.0
	for i in n:
		var t := float(i) / RATE
		var vib := 1.0 + 0.0065 * sin(TAU * 5.4 * t) * minf(1.0, maxf(t - 0.3, 0.0) / 0.5)
		fase += TAU * f * vib / RATE
		var v := 0.0
		for h in range(1, 10):
			v += sin(float(h) * fase) / pow(float(h), 1.25)
		var env := minf(1.0, t / 0.07) * (1.0 if t < 1.7 else exp(-(t - 1.7) * 4.5))
		y += 0.30 * (v - y)
		cuerpo += 0.06 * (y - cuerpo)       # resonancia grave del cuerpo del violín
		s[i] = (y * 0.8 + cuerpo * 0.5) * env
	_cache["violin_solista"] = _wav(_normalizar(s, 0.8))
	return _cache["violin_solista"]

## Motor diésel grave de autobús (bucle de 2 s sin cortes: todas las frecuencias son múltiplos de 0.5 Hz): fundamental de 48 Hz, armónicos con vibración de los
## cilindros (12 Hz) y un ronroneo de ruido pasa-bajos reproducible. Se anima con pitch_scale y volumen según la velocidad.
static func motor_bus() -> AudioStreamWAV:
	if _cache.has("motor_bus"):
		return _cache["motor_bus"]
	var n := int(2.0 * RATE)
	var fade := int(0.05 * RATE)
	var s := PackedFloat32Array()
	s.resize(n + fade)
	var rng := RandomNumberGenerator.new()
	rng.seed = 380
	var y := 0.0
	for i in n + fade:
		var t := float(i) / RATE
		y += 0.07 * (rng.randf_range(-1.0, 1.0) - y)
		var pulso := 1.0 + 0.45 * sin(TAU * 12.0 * t) + 0.2 * sin(TAU * 24.0 * t)
		var v := sin(TAU * 48.0 * t) * 0.5 + sin(TAU * 96.0 * t + 0.8 * sin(TAU * 3.0 * t)) * 0.32 + sin(TAU * 144.0 * t) * 0.14
		s[i] = (v * pulso + y * 1.6) * 0.5
	_cache["motor_bus"] = _wav(_normalizar(_bucle(s, n, fade), 0.8), true)
	return _cache["motor_bus"]

## Freno neumático «psssh» (1.2 s): ráfaga de ruido filtrado con ataque rápido y una segunda purga más suave.
static func freno_neumatico() -> AudioStreamWAV:
	if _cache.has("freno_bus"):
		return _cache["freno_bus"]
	var n := int(1.2 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 381
	var lp := 0.0
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var r := rng.randf_range(-1.0, 1.0)
		lp += 0.55 * (r - lp)
		var alta := lp - prev * 0.2     # pasa-altas suave: siseo de aire
		prev = lp
		var env := minf(1.0, t / 0.02) * exp(-t * 4.2) + 0.45 * exp(-pow((t - 0.62) * 9.0, 2.0))
		s[i] = alta * env
	_cache["freno_bus"] = _wav(_normalizar(s, 0.75))
	return _cache["freno_bus"]

## Puerta del autobús (0.5 s): siseo neumático corto y un golpe sordo de 70 Hz al llegar al tope.
static func puerta_bus() -> AudioStreamWAV:
	if _cache.has("puerta_bus"):
		return _cache["puerta_bus"]
	var n := int(0.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 382
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += 0.4 * (rng.randf_range(-1.0, 1.0) - lp)
		var siseo := lp * exp(-t * 11.0) * minf(1.0, t / 0.01)
		var golpe := sin(TAU * 70.0 * t) * exp(-maxf(t - 0.22, 0.0) * 26.0) * smoothstep(0.2, 0.22, t) * 0.9
		s[i] = siseo * 0.7 + golpe
	_cache["puerta_bus"] = _wav(_normalizar(s, 0.8))
	return _cache["puerta_bus"]

## "Bip" agudo y agradable del lector de credenciales (dos tonos rápidos).
static func bip() -> AudioStreamWAV:
	if _cache.has("bip"):
		return _cache["bip"]
	var n := int(0.2 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 1760.0 if t < 0.08 else 2349.0
		var env := minf(1.0, t * 800.0) * (1.0 if t < 0.17 else (0.2 - t) / 0.03)
		s[i] = sin(TAU * f * t) * 0.6 * env
	_cache["bip"] = _wav(s)
	return _cache["bip"]

## Zumbido grave de un motor eléctrico pequeño (bucle de 0.5 s); el tono sube con la velocidad (pitch_scale).
static func zumbido() -> AudioStreamWAV:
	if _cache.has("zumbido"):
		return _cache["zumbido"]
	var n := int(0.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 110.0 * t) * 0.5 + sin(TAU * 220.0 * t) * 0.3 + sin(TAU * 330.0 * t) * 0.12) * (0.85 + 0.15 * sin(TAU * 8.0 * t))
	_cache["zumbido"] = _wav(s, true)
	return _cache["zumbido"]

## "Ding" corto y agradable (dos parciales de campana): feedback de café, asistencia registrada, etc.
static func ding() -> AudioStreamWAV:
	if _cache.has("ding"):
		return _cache["ding"]
	var n := int(0.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 880.0 * t) * exp(-t * 7.0) + 0.6 * sin(TAU * 1318.5 * t) * exp(-t * 9.0)) * minf(1.0, t * 300.0)
	_cache["ding"] = _wav(_normalizar(s, 0.7))
	return _cache["ding"]

## Campana de la escuela: tres golpes de bronce (parciales inarmónicos con caída exponencial), ≈5 s.
static func campana() -> AudioStreamWAV:
	if _cache.has("campana"):
		return _cache["campana"]
	var n := int(5.2 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var parciales := [[1.0, 1.0, 1.6], [2.0, 0.6, 1.2], [2.76, 0.5, 0.9], [4.07, 0.3, 0.6], [5.4, 0.18, 0.4], [8.9, 0.08, 0.25]]
	for golpe in 3:
		var t0 := int(golpe * 1.25 * RATE)
		for i in range(n - t0):
			var t := float(i) / RATE
			var v := 0.0
			for pr in parciales:
				v += sin(TAU * 523.0 * float(pr[0]) * t) * float(pr[1]) * exp(-t / float(pr[2]))
			s[t0 + i] += v * minf(1.0, t * 400.0) * (1.0 if golpe < 2 else 1.15)
	s = _normalizar(s, 0.8)
	_cache["campana"] = _wav(s)
	return _cache["campana"]

## Murmullo de gente platicando a lo lejos (ruido filtrado con ritmo silábico), en bucle.
static func murmullo() -> AudioStreamWAV:
	if not _cache.has("murmullo"):
		_cache["murmullo"] = _wav(_ruido_filtrado(4.0, 0.2, 3.7, 0.5, 11), true)
	return _cache["murmullo"]

static func viento() -> AudioStreamWAV:
	if not _cache.has("viento"):
		_cache["viento"] = _wav(_ruido_filtrado(4.0, 0.09, 0.23, 0.55, 3), true)
	return _cache["viento"]

static func trafico() -> AudioStreamWAV:
	if not _cache.has("trafico"):
		_cache["trafico"] = _wav(_ruido_filtrado(4.0, 0.018, 0.35, 0.3, 5), true)
	return _cache["trafico"]

## Grillos: dos insectos de ≈4.2 y 4.7 kHz con ráfagas de pulsos cortos.
static func grillos() -> AudioStreamWAV:
	if _cache.has("grillos"):
		return _cache["grillos"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var n := int(3.0 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for g in [{"f": 4200.0, "per": 0.42, "off": 0.0}, {"f": 4700.0, "per": 0.5, "off": 0.17}]:
		var t0: float = g["off"]
		while t0 < 3.0:
			for j in 4:
				var ini: float = t0 + j * 0.032
				var dur := 0.016
				var i0 := int(ini * RATE)
				var cnt := int(dur * RATE)
				for k in cnt:
					var idx := i0 + k
					if idx >= n:
						break
					var env := sin(PI * float(k) / cnt)
					s[idx] += sin(TAU * float(g["f"]) * float(k) / RATE) * env * 0.35
			t0 += float(g["per"]) * rng.randf_range(0.95, 1.05)
	_cache["grillos"] = _wav(s, true)
	# la fase de bucle ya es periódica a 3 s; no se normaliza para conservar el nivel
	return _cache["grillos"]

## Cantos de pájaro: 4 variantes (silbido, trino, descenso, tres píos).
static func pajaro(tipo: int) -> AudioStreamWAV:
	var clave := "pajaro%d" % (tipo % 4)
	if _cache.has(clave):
		return _cache[clave]
	var s := PackedFloat32Array()
	match tipo % 4:
		0:  # silbido de dos notas
			s = _barrido([[2800.0, 3600.0, 0.13], [0.04], [3300.0, 4000.0, 0.16]])
		1:  # trino: 12 pulsos con vibrato
			var partes: Array = []
			for i in 12:
				partes.append([3500.0 + 120.0 * sin(i * 1.3), 3700.0, 0.026])
				partes.append([0.012])
			s = _barrido(partes)
		2:  # descenso
			s = _barrido([[4300.0, 2500.0, 0.26]])
		_:  # tres píos ascendentes
			s = _barrido([[3000.0, 4000.0, 0.07], [0.05], [3100.0, 4100.0, 0.07], [0.05], [3200.0, 4200.0, 0.09]])
	_cache[clave] = _wav(s)
	return _cache[clave]

## partes: [f_ini, f_fin, dur] = nota con barrido; [dur] = silencio
static func _barrido(partes: Array) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	var fase := 0.0
	for p in partes:
		if p.size() == 1:
			var silencio := int(float(p[0]) * RATE)
			var a := s.size()
			s.resize(a + silencio)
			continue
		var n := int(float(p[2]) * RATE)
		var a2 := s.size()
		s.resize(a2 + n)
		for i in n:
			var u := float(i) / n
			var f := lerpf(float(p[0]), float(p[1]), u)
			fase += TAU * f / RATE
			s[a2 + i] = sin(fase) * sin(PI * u) * 0.5
	return s

const SUPERFICIES := ["concreto", "loseta", "adoquin", "pasto", "tierra", "madera", "agua", "interior"]
## Volumen relativo de los pasos por superficie (dB): el pasto suena suave, el agua se oye más.
const GANANCIA_DB := {"concreto": 0.0, "loseta": 1.0, "adoquin": 0.0, "pasto": -4.0, "tierra": -2.0, "madera": 1.0, "agua": 3.0, "interior": 0.0}
## Volumen de la capa de salpicadura (piso mojado al aire libre) respecto al paso (dB).
const SPLASH_DB := -9.0
static var _perfiles: Dictionary = {}

## Pasos: 3 variantes por superficie (concreto, loseta, adoquin, pasto, tierra, madera, agua). Se sintetizan por código.
static func pasos(superficie: String) -> Array:
	if not SUPERFICIES.has(superficie):
		superficie = "concreto"
	var clave := "pasos_" + superficie
	if _cache.has(clave):
		return _cache[clave]
	var lista: Array = []
	for v in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + v * 7 + SUPERFICIES.find(superficie) * 101
		var datos := _paso(superficie, v, rng)
		_acumular_perfil(superficie, datos)
		lista.append(_wav(datos))
	_cache[clave] = lista
	return lista

## Descriptores medidos de los pasos sintetizados (promedio de las variantes): "dur" (s), "brillo" (cruces por cero por segundo, ~frecuencia
## dominante: grave = pasto/tierra, agudo = concreto/loseta/salpicadura) y "rms". Para las pruebas y para depurar el timbre.
static func perfil_paso(superficie: String) -> Dictionary:
	if superficie == "salpicadura":
		salpicaduras()
	else:
		pasos(superficie)
	return _perfiles.get(superficie, {})

static func _acumular_perfil(clave: String, datos: PackedFloat32Array) -> void:
	var cruces := 0
	var energia := 0.0
	var util := 0
	for i in datos.size():
		energia += datos[i] * datos[i]
		if i > 0 and (datos[i] >= 0.0) != (datos[i - 1] >= 0.0):
			cruces += 1
		if absf(datos[i]) > 0.02:
			util = i
	var dur := float(util) / RATE
	var p: Dictionary = _perfiles.get(clave, {"dur": 0.0, "brillo": 0.0, "rms": 0.0, "n": 0})
	var n := int(p["n"]) + 1
	p["dur"] = (float(p["dur"]) * (n - 1) + dur) / n
	p["brillo"] = (float(p["brillo"]) * (n - 1) + float(cruces) / maxf(dur, 0.01)) / n
	p["rms"] = (float(p["rms"]) * (n - 1) + sqrt(energia / datos.size())) / n
	p["n"] = n
	_perfiles[clave] = p

## Capa de "brillo líquido" que se suma a cada paso sobre andadores mojados: gotitas y película de agua en frecuencias altas (3 variantes).
static func salpicaduras() -> Array:
	if _cache.has("salpicaduras"):
		return _cache["salpicaduras"]
	var lista: Array = []
	for v in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + v * 13
		var n := int(0.2 * RATE)
		var s := PackedFloat32Array()
		s.resize(n)
		var y := 0.0
		for i in n:
			var t := float(i) / RATE
			var r := rng.randf_range(-1.0, 1.0)
			var pasa_alto := r - y   # ruido filtrado pasa-altas: sisea
			y += 0.35 * (r - y)
			s[i] = pasa_alto * (1.0 - exp(-t * 400.0)) * exp(-t * 26.0) * 0.5
		for g in 4:   # gotitas: tics agudos descendentes
			var t0 := rng.randf_range(0.01, 0.13)
			var f0 := rng.randf_range(3200.0, 5200.0)
			var i0 := int(t0 * RATE)
			var cnt := int(0.012 * RATE)
			for k in cnt:
				var u := float(k) / cnt
				if i0 + k < n:
					s[i0 + k] += sin(TAU * f0 * (1.0 - 0.3 * u) * (float(k) / RATE)) * (1.0 - u) * 0.35
		s = _normalizar(s, 0.55)
		_acumular_perfil("salpicadura", s)
		lista.append(_wav(s))
	_cache["salpicaduras"] = lista
	return lista

static func _normalizar(s: PackedFloat32Array, pico: float) -> PackedFloat32Array:
	var m := 0.0001
	for v in s:
		m = maxf(m, absf(v))
	for i in s.size():
		s[i] = s[i] / m * pico
	return s

static func _paso(sup: String, v: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var dur := 0.12
	match sup:
		"pasto": dur = 0.22
		"tierra": dur = 0.17
		"madera": dur = 0.24
		"interior": dur = 0.2
		"agua": dur = 0.42
		"adoquin": dur = 0.14
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var y1 := 0.0   # filtros pasa-bajas para dar color al ruido
	var y2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var r := rng.randf_range(-1.0, 1.0)
		match sup:
			"concreto":    # golpe seco y sordo
				y1 += 0.28 * (r - y1)
				s[i] = y1 * exp(-t * 46.0) * 0.9 + sin(TAU * (105.0 + 12.0 * v) * t) * exp(-t * 55.0) * 0.5
			"loseta":      # golpe más claro, con chasquido de zapato
				y1 += 0.55 * (r - y1)
				s[i] = y1 * exp(-t * 58.0) * 0.8 + sin(TAU * 1900.0 * t) * exp(-t * 130.0) * 0.18 + sin(TAU * (135.0 + 10.0 * v) * t) * exp(-t * 48.0) * 0.4
			"adoquin":     # dos golpecitos rápidos y arenosos (piedra)
				y1 += 0.42 * (r - y1)
				var segundo := exp(-maxf(t - 0.024, 0.0) * 75.0) * (1.0 if t >= 0.024 else 0.0)
				var g := rng.randf() < 0.012
				s[i] = y1 * (exp(-t * 78.0) + segundo * 0.7) * 0.8 + (rng.randf_range(-0.6, 0.6) * exp(-t * 40.0) if g else 0.0) + sin(TAU * (120.0 + 10.0 * v) * t) * exp(-t * 60.0) * 0.35
			"pasto":       # roce suave de hojas: ruido de banda media con ataque lento y casi sin golpe
				y1 += 0.6 * (r - y1)
				y2 += 0.07 * (y1 - y2)
				var ataque := minf(t / 0.012, 1.0)
				s[i] = (y1 - y2) * ataque * exp(-t * 17.0) * 0.8 + sin(TAU * 85.0 * t) * exp(-t * 32.0) * 0.12
			"tierra":      # crujido apagado con granitos
				y1 += 0.22 * (r - y1)
				var grano := rng.randf() < 0.05
				s[i] = y1 * exp(-t * 27.0) * 0.8 + (rng.randf_range(-0.8, 0.8) * exp(-t * 26.0) if grano else 0.0) + sin(TAU * 95.0 * t) * exp(-t * 40.0) * 0.4
			"madera":      # tabla hueca: tres modos de resonancia cálidos que tardan en apagarse
				y1 += 0.3 * (r - y1)
				s[i] = sin(TAU * (170.0 + 10.0 * v) * t) * exp(-t * 20.0) * 0.7 + sin(TAU * (262.0 + 8.0 * v) * t) * exp(-t * 26.0) * 0.4 + sin(TAU * 415.0 * t) * exp(-t * 34.0) * 0.2 + y1 * exp(-t * 80.0) * 0.2
			"interior":    # loseta limpia: paso claro con una reflexión corta de la habitación
				y1 += 0.5 * (r - y1)
				var directo := y1 * exp(-t * 62.0) * 0.8 + sin(TAU * 1700.0 * t) * exp(-t * 140.0) * 0.14 + sin(TAU * (140.0 + 10.0 * v) * t) * exp(-t * 52.0) * 0.4
				var t2 := maxf(t - 0.034, 0.0)
				var eco := (sin(TAU * 1500.0 * t2) * exp(-t2 * 110.0) * 0.1 + sin(TAU * 130.0 * t2) * exp(-t2 * 55.0) * 0.18) if t >= 0.034 else 0.0
				s[i] = directo + eco
			_:             # agua: chapoteo con burbujas
				y1 += 0.45 * (r - y1)
				y2 += 0.04 * (y1 - y2)
				s[i] = (y1 - y2) * (1.0 - exp(-t * 90.0)) * exp(-t * 9.0) * 0.85
	if sup == "agua":   # burbujas: chirridos ascendentes cortos
		for b in 3:
			var t0 := rng.randf_range(0.03, 0.25)
			var f0 := rng.randf_range(450.0, 800.0)
			var i0 := int(t0 * RATE)
			var cnt := int(0.05 * RATE)
			var fase := 0.0
			for k in cnt:
				var u := float(k) / cnt
				fase += TAU * lerpf(f0, f0 * 2.3, u) / RATE
				if i0 + k < n:
					s[i0 + k] += sin(fase) * sin(PI * u) * 0.3
	return _normalizar(s, 0.7)

## Lluvia: siseo continuo de gotas (ruido filtrado) con goteo irregular; bucle de 4 s.
static func lluvia() -> AudioStreamWAV:
	if _cache.has("lluvia"):
		return _cache["lluvia"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var n := int(4.0 * RATE)
	var fade := int(0.25 * RATE)
	var s := PackedFloat32Array()
	s.resize(n + fade)
	var lp := 0.0
	var lp2 := 0.0
	var gota := 0.0
	for i in n + fade:
		var r := rng.randf_range(-1.0, 1.0)
		lp += 0.55 * (r - lp)       # quita lo más agudo
		lp2 += 0.04 * (lp - lp2)    # quita lo grave -> queda un siseo de banda media
		if rng.randf() < 0.0035:
			gota = rng.randf_range(0.4, 0.9)
		gota *= 0.985
		s[i] = (lp - lp2) * 0.55 + r * gota * 0.12
	_cache["lluvia"] = _wav(_normalizar(_bucle(s, n, fade), 0.8), true)
	return _cache["lluvia"]

## Trueno: chasquido inicial y estruendo grave que se apaga (≈4 s).
static func trueno() -> AudioStreamWAV:
	if _cache.has("trueno"):
		return _cache["trueno"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var n := int(4.2 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var r := rng.randf_range(-1.0, 1.0)
		lp += 0.03 * (r - lp)
		lp2 += 0.012 * (r - lp2)
		var crack := r * exp(-t * 28.0) * 0.8
		var retumbo := (lp * 1.6 + lp2 * 2.4) * (1.0 - exp(-t * 14.0)) * exp(-t * 0.95) * (0.75 + 0.25 * sin(TAU * 3.1 * t))
		s[i] = crack + retumbo
	_cache["trueno"] = _wav(_normalizar(s, 0.9))
	return _cache["trueno"]


## Agua fresca del bebedero: chorro suave (ruido filtrado con ataque lento) y burbujas que suben de tono (≈0.9 s).
static func agua_fresca() -> AudioStreamWAV:
	if _cache.has("agua_fresca"):
		return _cache["agua_fresca"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 321
	var n := int(0.9 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var y1 := 0.0
	var y2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var r := rng.randf_range(-1.0, 1.0)
		y1 += 0.5 * (r - y1)
		y2 += 0.06 * (y1 - y2)
		var env := minf(t / 0.08, 1.0) * clampf((0.9 - t) / 0.25, 0.0, 1.0)
		s[i] = (y1 - y2) * env * 0.5
	for b in 7:   # burbujas: glu-glu ascendente
		var t0 := rng.randf_range(0.08, 0.7)
		var f0 := rng.randf_range(380.0, 700.0)
		var i0 := int(t0 * RATE)
		var cnt := int(0.07 * RATE)
		var fase := 0.0
		for k in cnt:
			var u := float(k) / cnt
			fase += TAU * lerpf(f0, f0 * 2.2, u) / RATE
			if i0 + k < n:
				s[i0 + k] += sin(fase) * sin(PI * u) * 0.35
	_cache["agua_fresca"] = _wav(_normalizar(s, 0.7))
	return _cache["agua_fresca"]
