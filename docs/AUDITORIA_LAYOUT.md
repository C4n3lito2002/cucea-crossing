# Auditoría del layout contra el mapa oficial

Generado por `tools/auditar_layout.py` (lecturas manuales de píxeles sobre `mapas cucea/mapa-cucea-optimizado.png`, escala 0.80 m/px, origen px (662,1648), arriba = −z). Umbral de aviso: 6 m (≈ 8 px de lectura).

| Elemento | Mapa (x, z) m | Juego (x, z) m | Δ m | Nota |
|---|---|---|---|---|
| Punto 1 · Rectoría / Sala de Gobierno / Módu | (80, -318) | (80, -318) | 0.1 |  |
| Punto 2 · Auditorio Lic. Raúl Padilla López  | (42, -255) | (42, -254) | 0.7 |  |
| Punto 3 · Centro de Recursos Informativos (C | (139, -272) | (139, -272) | 0.0 |  |
| Punto 4 · Aulas Amplias | (154, -360) | (154, -360) | 0.1 |  |
| Punto 5 · Ciber Jardín | (30, -206) | (30, -206) | 0.1 |  |
| Punto 6 · Torre Smart | (13, -146) | (13, -146) | 0.1 |  |
| Punto 7 · Narnia | (229, -418) | (229, -418) | 0.9 |  |
| Punto 8 · Coordinación de Servicios Generale | (-150, -50) | (-150, -50) | 0.1 |  |
| Punto 9 · Coordinación de Tecnologías para e | (8, -318) | (8, -318) | 0.1 |  |
| Punto 10 · Edificio de Posgrados | (204, -574) | (204, -574) | 0.1 |  |
| Punto 11 · CIADES | (258, -518) | (258, -518) | 0.1 |  |
| Punto 12 · CARE, Gimnasio de Usos Múltiples | (94, -434) | (94, -433) | 0.8 |  |
| Punto 13 · Restaurante Escuela | (50, -150) | (50, -149) | 0.8 |  |
| Punto 15 · Canchas de Tenis y Basquetbol | (21, -400) | (30, -397) | 10.2 ⚠ |  |
| Cancha futbol_1 | (-34, -610) | (-33, -610) | 0.7 | en el mapa está girada ≈15° |
| Cancha futbol_2 | (3, -514) | (3, -514) | 0.4 | en el mapa está girada ≈15° |
| Cancha futbol_3 | (71, -531) | (71, -531) | 0.3 | en el mapa está girada ≈15° |
| Módulo N (z del centro) | (0, -277) | (0, -277) | 0.0 |  |
| Módulo M (z del centro) | (0, -252) | (0, -252) | 0.0 |  |
| Módulo L (z del centro) | (0, -221) | (0, -221) | 0.0 |  |
| Módulo K (z del centro) | (0, -194) | (0, -194) | 0.1 |  |
| Módulo J (z del centro) | (0, -166) | (0, -166) | 0.1 |  |
| Módulo I (z del centro) | (0, -138) | (0, -137) | 1.6 |  |
| Módulo H (z del centro) | (0, -110) | (0, -110) | 0.1 |  |
| Módulo G (z del centro) | (0, -218) | (0, -218) | 0.1 |  |
| Módulo F (z del centro) | (0, -191) | (0, -191) | 0.0 |  |
| Módulo E (z del centro) | (0, -163) | (0, -163) | 0.0 |  |
| Módulo D (z del centro) | (0, -136) | (0, -136) | 0.0 |  |
| Módulo C (z del centro) | (0, -108) | (0, -108) | 0.0 |  |
| Módulo B (z del centro) | (0, -80) | (0, -80) | 0.0 |  |
| Módulo A (z del centro) | (0, -52) | (0, -52) | 0.0 |  |
| Palapa de_chefs | (5, -122) | (6, -123) | 1.7 |  |
| Palapa caffe_o_le | (6, -178) | (6, -178) | 0.3 |  |
| Palapa palapa_e | (76, -178) | (75, -178) | 1.3 |  |
| Palapa palapa_f | (76, -123) | (75, -123) | 1.3 |  |
| Centro de Estacionamiento SO (frente a H) | (-68, -52) | (-68, -52) | 0.1 |  |
| Centro de Estacionamiento central | (38, -46) | (40, -44) | 2.7 |  |
| Centro de Estacionamiento SE | (264, -74) | (262, -72) | 3.3 |  |
| Centro de Estacionamiento NE (junto a G-F) | (248, -222) | (260, -222) | 11.9 ⚠ |  |
| Centro de Estacionamiento NO (junto a canchas) | (-74, -482) | (-70, -481) | 4.0 |  |

**40 elementos comparados · Δ promedio 1.1 m · 2 sobre el umbral.**

## Longitud de las barras de módulos

- Fila oeste: ícono del mapa ≈ 80 m; en el juego 110 m (medidas con la barra de escala de las capturas de Apple Maps 3D: 105-117 m). Los íconos del mapa oficial son esquemáticos y más cortos; se conserva la medida directa.
- Fila este: ícono del mapa ≈ 78 m; en el juego 115 m (medidas con la barra de escala de las capturas de Apple Maps 3D: 105-117 m). Los íconos del mapa oficial son esquemáticos y más cortos; se conserva la medida directa.

## Orientación

- La brújula del mapa oficial tiene la «N» inclinada ≈ 15-20° a la izquierda de «arriba»; el GPS del video de Street View da `rumbo_cuadricula_grados = 15°` (la cuadrícula del campus está girada ese ángulo al este del norte real). Desde esta versión el sol, la luna, el arcoíris y la «N» de la brújula del minimapa usan ese rumbo (`RegistroCampus.dir_geo_a_juego`).

## Módulos

- El campus real tiene módulos **A a N** (14 barras: A-G al este, H-N al oeste); no existen módulos O-Z (el «Módulo O» del mapa es Rectoría/Sala de Gobierno, punto 1).

## Correcciones de esta auditoría

- Estacionamiento NO: terminaba en x = +14.5 m (se metía bajo la cancha de fútbol 2); el mapa lo limita a x ≈ −22 m. Corregido.
- Estacionamiento SO y central se solapaban 28 m (SO llegaba a x = +22.5 m; en el mapa termina en x ≈ −18 m y el central empieza en x ≈ −6 m): corregidos. La frontera entre los estacionamientos NE y SE estaba en z = −166 m y el mapa la pone en z ≈ −121 m: corregida.
- Sobre el umbral quedan los estacionamientos NE/NO y las canchas de fútbol giradas: se debe a que sus bordes en el mapa son irregulares/girados y a que las barras largas (110 m medidos) recortan el estacionamiento NE por el oeste; Δ ≤ 12 m.
- Las canchas de fútbol 1 y 3 aparecen giradas ≈ ±15° en el mapa; el juego las deja alineadas con la cuadrícula (sin diferencia práctica para el jugador).
