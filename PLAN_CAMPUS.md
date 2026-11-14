# Plan del campus CUCEA completo (greybox → modelos finales)

> Generado el 19-oct-2026 a partir de `mapas cucea/` (oficial + Apple Maps 3D). **Todo son estimaciones visuales**: la escala NO está verificada. Datos en `data/campus_layout.json`; vista aérea del greybox generado en `docs/campus_fase1_aerea.png` (comparar contra `mapa-cucea-optimizado.png`).

## 1. Qué fuentes se usaron y para qué
| Fuente | Aporta |
|---|---|
| `mapa-cucea-optimizado.png` / `Mapa CUCEA.pdf` (oficial) | Posición RELATIVA de todo: módulos A–N, 15 puntos numerados, estacionamientos, canchas, 6 accesos, Periférico al sur. Norte arriba. |
| `Nombres edificios .png` + `captura_01..49` + `costado_01..29` (Apple Maps 3D) | Forma de los edificios (volumetría), tipología de los módulos, techos, vegetación, nombres de comercios (De Chef's, Caffe O Le, Cafetería de los cholos, Ulises pizzas, Tacos Don Atlas, Santander, Proulex…), entrada del Periférico marcada por Cris. |
| `edificio_l_01..04.png` | Azotea de L en planta (AA en fila, patio techado de techo rojo en un extremo, baños junto al edificio). |
| `captura_02/05` (mapa 2D de Apple) | Huellas de edificios en planta (útil para trazar siluetas en Blender). |
| **NO hay** | Fotos de fachada a pie de calle, interiores, alturas medidas, escala métrica confiable, planos de aulas. |

## 2. Sistema de coordenadas y escala
- **x = este (+), z = sur (+)** (el norte es −z; el jugador camina hacia −z). Origen = eje del andador de los módulos del oeste en el borde del Periférico (px 662,1648 del mapa oficial).
- **Escala CALIBRADA: 0.80 m/px** del mapa oficial (antes era 0.62, una suposición). Método: el predio de CUCEA mide ≈**299,000 m²** (Numeralia CUCEA / autoevaluación UdeG: ≈300 mil m²) y el polígono del campus en el mapa oficial ocupa ≈442,700 px² → 0.82 m/px; las canchas de fútbol del mapa (≈135×82 px) dan 0.78-0.83 m/px si son de tamaño FIFA (105×68 m). Los íconos de canchas de tenis/basquetbol del mapa sugerían ≈0.6, pero están exagerados y no se usaron. **Incertidumbre ≈ ±10 %.** Resultado: el campus mide ≈ **444 m (E–O) × 715 m (N–S)** (caja envolvente).
- Con esta escala: paso entre módulos 27 m (cara de 20 m + 7 m de andador), barras de ≈80 m de largo, de la entrada a la puerta de L ≈ **250 m** y a la biblioteca CERI ≈ 330 m.
- Greybox anterior (Fase 1 con 0.62): ya no aplica; todo se regeneró desde el JSON.

## 3. Estructura del campus (lo que dicen los mapas)
- **Periférico** (Manuel Gómez Morín) corre por todo el borde SUR. **Av. José Parres Arías** por el ESTE. **Calle La Grana** por el OESTE/NO.
- **Dos filas de módulos tipo barra**, ejes largos E–O: **oeste H→N** (de sur a norte) y **este A→G**. Entre ambas queda una **plaza/jardín central de ≈95 m** de ancho con Ciber Jardín, Torre Smart, Restaurante Escuela, palapas de techo rojo (los 4 puntos naranjas del mapa oficial) y el viejo edificio "UdeG – Centro Universitario…". Las caras angostas de los módulos oeste miran a esa plaza (andador techado que corre N–S).
- **Eje norte**: Auditorio (2), Rectoría/Sala de Gobierno (1), CTA (9), CERI/Biblioteca (3, techo rojo con rotonda), Aulas Amplias (4, edificio "flor" de cilindros blancos con patio verde), CARE (12), canchas (14, 15), Narnia (7, zona arbolada).
- **Noreste**: Posgrados (10, barra curva en U + barra larga), CIADES (11), acceso Posgrados.
- **Estacionamientos grandes**: SO frente a H (el que cruza el jugador), central pequeño, SE, NE junto a G–F (muy grande), NO junto a las canchas.
- **Vegetación**: hileras densas de árboles altos oscuros (tipo eucalipto) separan estacionamientos, rodean canchas y cierran el campus; mucho pasto en el norte (zona abierta con arbolado disperso y tierra seca hacia el NO/N).

## 4. Datos (metros, escala calibrada 0.80 m/px; ver JSON)
**Módulos** (cara 20 m en z; alto ≈10.5 m, L ≈11.5 m, 3 niveles)
| Módulo | Fila | x (m) | z centro (m) | alto |
|---|---|---|---|---|
| A | este | 102 a 174 | -52 | 10.5 |
| B | este | 102 a 174 | -80 | 10.5 |
| C | este | 102 a 174 | -108 | 10.5 |
| D | este | 102 a 174 | -136 | 10.5 |
| E | este | 102 a 174 | -163 | 10.5 |
| F | este | 102 a 174 | -191 | 10.5 |
| G | este | 102 a 174 | -218 | 10.5 |
| H | oeste | -98 a -18 | -110 | 10.5 |
| I | oeste | -98 a -18 | -137 | 10.5 |
| J | oeste | -98 a -18 | -166 | 10.5 |
| K | oeste | -98 a -18 | -194 | 10.5 |
| L | oeste | -98 a -18 | -221 | 11.5 |
| M | oeste | -98 a -18 | -252 | 10.5 |
| N | oeste | -98 a -18 | -277 | 10.5 |

**Puntos numerados del mapa oficial**
| # | Nombre | x | z | huella aprox. (m) |
|---|---|---|---|---|
| 1 | Rectoría / Sala de Gobierno / Módulo O | 80 | -318 | 25x21 |
| 2 | Auditorio Lic. Raúl Padilla López / Módulo Smart Licenciatura | 42 | -254 | 32x22 |
| 3 | Centro de Recursos Informativos (CERI) — Biblioteca | 139 | -272 | 55x40 |
| 4 | Aulas Amplias | 154 | -360 | 72x72 |
| 5 | Ciber Jardín | 30 | -206 | 36x32 |
| 6 | Torre Smart | 13 | -146 | 27x22 |
| 7 | Narnia | 229 | -418 | 48x48 |
| 8 | Coordinación de Servicios Generales | -150 | -50 | 36x40 |
| 9 | Coordinación de Tecnologías para el Aprendizaje (CTA) | 8 | -318 | 32x19 |
| 10 | Edificio de Posgrados | 204 | -574 | 55x48 |
| 11 | CIADES | 258 | -518 | 25x25 |
| 12 | CARE, Gimnasio de Usos Múltiples | 94 | -433 | 36x28 |
| 13 | Restaurante Escuela | 50 | -149 | 32x25 |
| 14 | Canchas de Fútbol (3) | 22 | -526 | 135x120 |
| 15 | Canchas de Tenis y Basquetbol | 30 | -397 | 72x36 |

**Accesos** (la entrada principal se fijó por la marca de Cris)
| Acceso | Tipo | x | z |
|---|---|---|---|
| ENTRADA PRINCIPAL CUCEA PERIFÉRICO (la marcada por Cris en 'Nombres edificios .png'; probablemente coincide con Puerta 5) | peatonal | 19 | 0 |
| Puerta 6 | vehicular | -170 | -2 |
| Puerta 'La Grana' | peatonal+vehicular | -130 | -710 |
| Puerta Posgrados | vehicular | 306 | -654 |
| Puerta 1 (Av. Parres Arías, ingreso) | vehicular | 310 | -202 |

**Estacionamientos**
| Nombre | x | z |
|---|---|---|
| Estacionamiento SO (frente a H) | -118 a 22 | -86 a -18 |
| Estacionamiento central | 22 a 86 | -70 a -18 |
| Estacionamiento SE | 214 a 310 | -166 a -22 |
| Estacionamiento NE (junto a G-F) | 194 a 302 | -322 a -166 |
| Estacionamiento NO (junto a canchas) | -106 a 14 | -566 a -406 |

## 5. Arquitectura observada (para modelar)
- **Módulos A–N** (medido en capturas con barra de escala: barras de ≈105-117 m de largo × 15-19 m de fondo, patios de ≈11 m, espina N-S junto al andador): concreto claro, azoteas planas blancas con remates de A/C, **3 niveles con corredores abiertos con barandal** hacia patios interiores ajardinados. Planta en peine/"H"/"E": columna larga + alas perpendiculares formando patios con árboles (visible en `costado_02/03/17`). L es del grupo "bloque azulado" resaltado por Apple; techo rojo en un extremo (patio techado).
- **CERI**: gran volumen de **techo de teja roja** con rotonda de fachada curva (`captura_20`, `costado_18`).
- **Aulas Amplias**: composición de cilindros blancos con cubiertas verdes alrededor de un patio (`costado_19-21`).
- **Posgrados**: barra blanca curva en "U" + barra recta paralela (`costado_22/28`).
- **Rectoría/Sala de Gobierno**: bloques blancos escalonados en T (`costado_11`, mapa 2D).
- **Auditorio**: bloque blanco con cubiertas naranja (`Nombres edificios.png`).
- **Torre Smart / Restaurante Escuela / CTA / Servicios Generales / CARE**: fotos del mapa oficial; volúmenes blancos modernos (cubos) con grandes cristales. Servicios Generales y CTA son bajos.
- **Palapas**: techos circulares de teja roja en el jardín central (4 en simetría).

## 5b. Referencia a pie de calle: video de la entrada (Google Street View, jun-2014, grabado por Cris el 21-oct)
Primer material a nivel de calle. 24 fotogramas recortados en `fotos cucea/entrada_streetview2014_NN.jpg` (carpeta ignorada por git; **solo referencia, no usar como textura**: son capturas de Google). Lo que muestra:
- **Pórtico**: muro ancho de concreto gris con juntas de paneles verticales, escudo UdeG arriba a la izquierda y letras corridas "CENTRO UNIVERSITARIO DE CIENCIAS ECONÓMICO ADMINISTRATIVAS"; abertura central (≈8 m) con **torniquetes** (3) y caseta; **reja blanca** con lanzas a ambos lados (≈2.4 m), anuncios/mantas pegados.
- **Andador techado**: techo **abovedado** (cañón) de láminas translúcidas grises sobre **postes tubulares verdes** cada ≈5-6 m; piso de **loseta/adoquín** rojizo-gris de ≈4 m de ancho; bordillo de piedra con **bolardos amarillos**; franjas de pasto con **árboles de sombra** (ficus/laurel) a ambos lados; **estacionamiento de adoquín gris con bordillos amarillos** y jardineras a los dos lados (autos por todos lados).
- **Llegada al módulo H**: el techo abovedado conecta con la **arcada de planta baja** del módulo (locales/papelería, bote de reciclaje de 3 colores, letreros "PROHIBIDO FUMAR"), **escalera exterior con barandal azul** en el extremo, **setos recortados** junto al andador y una **palapa de techo rojo** al fondo.
Aplicado al greybox (21-oct): pórtico con letrero, torniquetes y caseta; reja blanca; andador con bóveda de 6 segmentos, postes verdes, bolardos amarillos, franjas verdes con árboles; estacionamientos en gris adoquín. Pendiente: arcada y escalera de H, setos, bordillo de piedra, letreros reales, escudo.

## 6. Plan de implementación (fases)
**Fase 0 — decisiones** (escala ✅ calibrada el 21-oct)
1. ✅ **Entrada principal = la marcada por Cris en `Nombres edificios .png`** ("ENTRADA PRINCIPAL CUCEA PERIFÉRICO"), no necesariamente "Puerta 5" aunque probablemente coincide. Queda al pie de un **andador techado** (con rejas) que sube hacia el norte entre el estacionamiento SO (oeste) y el central (este) y llega al extremo oriente de los módulos H–N. Se fija en x≈+15 m del eje de H–N (tolerancia ±20 m: el mapa oficial es esquemático y la captura de Apple tiene perspectiva).
2. ✅ Escala calibrada (ver §2).
3. ¿Se reconstruye todo el campus o solo el "corredor jugable"? Recomiendo **todo en volúmenes simples** (barato) + **detalle solo donde se juegue**.

**Fase 1 — `CampusFull` por datos** ✅ HECHA el 19-oct (ver `docs/campus_fase1_aerea.png`) (sin arte): un generador que lea `data/campus_layout.json` y levante terreno, Periférico, calles, estacionamientos, módulos A–N como volúmenes con letrero, edificios numerados con su huella y altura, canchas, accesos y vallas; reemplaza al `CampusReal` actual (que quedaría como subconjunto). Colisiones solo en lo transitable. ≈1 sesión.
**Fase 2 — tipología de módulo** ✅ HECHA el 21-oct (ver `docs/campus_fase2_modulos_aerea.png`): un generador de "módulo peine" (columna + alas + patios + corredores con barandal + escaleras) parametrizado por módulo, para que A–N se vean como módulos y no como cajas. Entradas/puertas reales por módulo para interiores. ≈1–2 sesiones.
**Fase 3 — vegetación y suelo**: árboles por MultiMesh en hileras (estacionamientos, cercos, canchas), pasto/tierra por zonas, caminos (andadores) con textura plana. Presupuesto: ≤ 5 000 instancias; probar en MacBook Air.
**Fase 4 — edificios singulares** (los que se visiten): CERI, Rectoría, Aulas Amplias, Auditorio, Torre Smart, Restaurante Escuela, Posgrados. Cada uno primero como bloque con silueta de la huella 2D, luego modelo en Blender (glTF).
**Fase 5 — interiores**: L completo (planta tipo, aulas, escaleras, baños), luego el resto según misiones (biblioteca, cafetería, laboratorio).
**Fase 6 — LOD/streaming**: con ≈344×554 m todo cabe en una escena de volúmenes; para los modelos finales usar visibilidad por rangos (`visibility_range`) y cargar interiores como escenas aparte (ya es así).

## 7. Qué falta para hacerlo fiel
- **Fotos a pie** (celular, de pie): fachadas de los 4 costados de **L** y de un módulo "tipo" (corredores, barandales, puertas, letreros), **entrada/Puerta 5**, **CERI**, **Aulas Amplias**, **Torre Smart**, **Restaurante Escuela**. Orden sugerido: L → módulo tipo → entrada → CERI.
- **Alturas** reales de los módulos y una medida directa (p. ej. largo de un módulo en pasos o en Maps) para afinar la escala (±10 %).
- **Números de aula reales** de L y horario real.
- Modelos 3D: no hay; Apple Maps no se puede exportar. Se modelará en Blender a partir de huellas 2D (capturas 2D y cenitales) + fotos.

## 8. Riesgos
- Escala calibrada con área del predio y canchas (±10 %); una medida directa en campo/Maps la afinaría.
- Mapas oficiales sin escala gráfica; Apple 3D con perspectiva (las distancias en `Nombres edificios.png` NO son lineales).
- El `mapas cucea/` pesa ≈700 MB y Godot lo importaba (177 PNG): se agregó `mapas cucea/.gdignore` para que el editor lo ignore.
