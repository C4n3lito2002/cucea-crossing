shader_type sky;

// Cielo "Stylized Premium" (calidad Media y Alta): 0 primitivas, todo en el shader del Sky.
//  - Nubes estilizadas (fbm de 4 octavas, bordes nítidos) que se desplazan con el viento (`viento` lo integra CicloDia), con borde plateado
//    (silver lining) hacia el sol y teñidas de naranja/violeta al atardecer; densas y grises con lluvia/tormenta.
//  - Estrellas nítidas y luna estilizada (con cráteres suaves y halo azulado) de noche con el cielo despejado.
//  - Arcoíris después de la lluvia (arco opuesto al sol; `arcoiris` 0..1).
// No usa TIME ni LIGHTn: así Godot no regenera el mapa de radiancia en cada cuadro (solo cuando CicloDia cambia los parámetros).

uniform vec3 sky_top_color : source_color = vec3(0.25, 0.45, 0.75);
uniform vec3 sky_horizon_color : source_color = vec3(0.75, 0.8, 0.85);
uniform vec3 ground_horizon_color : source_color = vec3(0.6, 0.6, 0.6);
uniform vec3 ground_bottom_color : source_color = vec3(0.3, 0.3, 0.3);
uniform vec3 sol_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sol_color : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 luna_dir = vec3(0.0, -1.0, 0.0);
uniform vec3 antisol_dir = vec3(0.0, -0.4, -1.0);
uniform float cobertura : hint_range(0.0, 1.0) = 0.3;
uniform float oscuridad_nubes : hint_range(0.0, 1.0) = 0.0;
uniform float luz_nubes : hint_range(0.0, 1.0) = 1.0;
uniform vec3 tinte_nubes : source_color = vec3(1.0, 0.55, 0.3);
uniform float tinte_cant : hint_range(0.0, 1.0) = 0.0;
uniform float estrellas_vis : hint_range(0.0, 1.0) = 0.0;
uniform float luna_vis : hint_range(0.0, 1.0) = 0.0;
uniform float arcoiris : hint_range(0.0, 1.0) = 0.0;
uniform vec2 viento = vec2(0.0);
uniform float fase = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return s;
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	float t = pow(clamp(abs(h), 0.0, 1.0), 0.45);
	vec3 col = h >= 0.0 ? mix(sky_horizon_color, sky_top_color, t) : mix(ground_horizon_color, ground_bottom_color, t);

	float sd = max(dot(d, sol_dir), 0.0);
	float dia = smoothstep(-0.05, 0.15, sol_dir.y);
	col += sol_color * pow(sd, 24.0) * 0.18 * dia;

	// arcoíris: arco opuesto al sol, violeta por dentro y rojo por fuera
	if (arcoiris > 0.001 && h > -0.02) {
		float ang = acos(clamp(dot(d, normalize(antisol_dir)), -1.0, 1.0));
		float b = (ang - 0.64) / 0.13;
		float banda = smoothstep(0.0, 0.14, b) * (1.0 - smoothstep(0.86, 1.0, b));
		vec3 arco = hsv2rgb(vec3(0.76 * (1.0 - clamp(b, 0.0, 1.0)), 0.75, 1.0));
		col += arco * banda * arcoiris * 0.95 * smoothstep(-0.02, 0.05, h);
	}

	// nubes
	float dens = 0.0;
	if (h > 0.0) {
		vec2 uv = d.xz / (h * 0.9 + 0.22) * 0.55 + viento;
		float n = fbm(uv);
		float umbral = mix(0.74, 0.3, cobertura);
		dens = smoothstep(umbral, umbral + 0.11, n);
		float nucleo = smoothstep(umbral + 0.11, umbral + 0.34, n);
		float borde = dens - nucleo;
		vec3 nb = mix(vec3(0.97, 0.98, 1.0), vec3(0.72, 0.77, 0.88), nucleo * 0.7);
		nb = mix(nb, vec3(0.27, 0.29, 0.34), oscuridad_nubes);
		nb *= mix(0.06, 1.0, luz_nubes);
		nb = mix(nb, tinte_nubes * mix(0.55, 1.0, 1.0 - nucleo), tinte_cant * (0.45 + 0.55 * (1.0 - nucleo)));
		nb += sol_color * borde * pow(sd, 5.0) * 1.3 * dia * (1.0 - oscuridad_nubes);
		nb += vec3(0.45, 0.58, 1.0) * borde * pow(max(dot(d, normalize(luna_dir)), 0.0), 6.0) * 0.55 * luna_vis;
		float velo = smoothstep(0.0, 0.22, h);
		nb = mix(sky_horizon_color, nb, velo);
		col = mix(col, nb, dens * smoothstep(0.0, 0.07, h));
	}

	// estrellas (dos capas) solo con el cielo despejado de noche
	if (estrellas_vis > 0.001 && h > 0.0) {
		float brillo = 0.0;
		for (int k = 0; k < 2; k++) {
			float esc = k == 0 ? 120.0 : 230.0;
			vec3 p = d * esc;
			vec3 ip = floor(p);
			vec3 fp = fract(p) - 0.5;
			float hh = hash31(ip + float(k) * 7.0);
			float umb = k == 0 ? 0.985 : 0.992;
			float s = step(umb, hh) * smoothstep(0.36, 0.0, length(fp));
			float tw = 0.75 + 0.25 * sin(hh * 80.0 + fase);
			brillo += s * tw * (k == 0 ? 1.0 : 0.7);
		}
		col += vec3(1.0, 0.97, 0.88) * brillo * estrellas_vis * smoothstep(0.0, 0.2, h) * (1.0 - dens);
	}

	// disco del sol (tras las nubes)
	if (dia > 0.01) {
		float disco_sol = smoothstep(0.99935, 0.99965, dot(d, sol_dir));
		col = mix(col, sol_color * 2.4, disco_sol * dia * (1.0 - dens) * (1.0 - oscuridad_nubes));
	}

	// luna estilizada
	if (luna_vis > 0.001) {
		vec3 ld = normalize(luna_dir);
		float md = dot(d, ld);
		float halo = pow(max(md, 0.0), 90.0) * 0.3;
		col += vec3(0.45, 0.58, 1.0) * halo * luna_vis * (1.0 - dens * 0.8);
		float disco = smoothstep(0.9984, 0.9988, md);
		vec3 q = d - ld * md;
		float cr = fbm(q.xz * 140.0 + vec2(q.y * 91.0, q.y * 57.0));
		vec3 lc = mix(vec3(0.93, 0.95, 1.0), vec3(0.66, 0.7, 0.82), smoothstep(0.4, 0.75, cr));
		col = mix(col, lc * 1.6, disco * luna_vis * (1.0 - dens));
	}

	COLOR = col;
}
