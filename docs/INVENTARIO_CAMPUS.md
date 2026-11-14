# Inventario del juego CUCEA Crossing (modo exploración libre)

Generado con `tools/generar_inventario.py` a partir de `data/campus_layout.json`, `data/campus_registro.json` y las cifras contadas en el campus vivo (`tools/captura_inventario.gd`, martes 12:00, despejado, calidad Alta). Coordenadas en metros: x = este, z = sur (−z = «arriba» del mapa oficial); origen en el eje del andador de H-N junto al Periférico.

**Cómo apagar o mover cualquier cosa:** `data/campus_registro.json › elementos` tiene un interruptor por evento/decoración (`autobus`, `feria`, `ensayo_musicos`, `cancha`, `cartas`, `encargos`, `tienda_lince`, `globos_charla`, `fotografos_npc`, `repartidores_scooter`, `letras_cucea`): pon `false` y el campus se arma sin él. Para moverlo, edita sus coordenadas `x`, `z`, `yaw` en su propia sección (todas leen de ahí a través de `RegistroCampus`).

## 1. Edificios, módulos y zonas

### Módulos de aulas A-N (3 pisos, alto de piso 3.6 m)

Solo existen los módulos **A a N** (14 barras, como en el campus real): A-G al este, H-N al oeste. No hay módulos O-Z (el «Módulo O» del mapa es Rectoría, punto 1). Todos tienen **3 pisos** (planta baja + 2), arcada en la espina, balcones-pasillo abiertos y escalera de patio. **1036 puertas de salón** en total.

| Módulo | Fila | x (m) | z centro (m) | Largo × fondo (m) | Pisos | Alto (m) |
|---|---|---|---|---|---|---|
| N | oeste | -128 a -18 | -277 | 110 × 16 | 3 | 10.8 |
| M | oeste | -128 a -18 | -252 | 110 × 16 | 3 | 10.8 |
| L | oeste | -128 a -18 | -221 | 110 × 16 | 3 | 10.8 |
| K | oeste | -128 a -18 | -194 | 110 × 16 | 3 | 10.8 |
| J | oeste | -128 a -18 | -166 | 110 × 16 | 3 | 10.8 |
| I | oeste | -128 a -18 | -137 | 110 × 16 | 3 | 10.8 |
| H | oeste | -128 a -18 | -110 | 110 × 16 | 3 | 10.8 |
| G | este | 102 a 218 | -218 | 115 × 16 | 3 | 10.8 |
| F | este | 102 a 218 | -191 | 115 × 16 | 3 | 10.8 |
| E | este | 102 a 218 | -163 | 115 × 16 | 3 | 10.8 |
| D | este | 102 a 218 | -136 | 115 × 16 | 3 | 10.8 |
| C | este | 102 a 218 | -108 | 115 × 16 | 3 | 10.8 |
| B | este | 102 a 218 | -80 | 115 × 16 | 3 | 10.8 |
| A | este | 102 a 218 | -52 | 115 × 16 | 3 | 10.8 |

### Edificios y puntos del mapa oficial

| # | Edificio / zona | x, z (m) | Huella (m) | Alto (m) | Forma / nota |
|---|---|---|---|---|---|
| 1 | Rectoría / Sala de Gobierno / Módulo O | 80, -318 | 25 × 21 | 9 | caja |
| 2 | Auditorio Lic. Raúl Padilla López / Módulo Smart Licenciatura | 42, -254 | 32 × 22 | 9 | caja |
| 3 | Centro de Recursos Informativos (CERI) — Biblioteca | 139, -272 | 55 × 40 | 9 | caja |
| 4 | Aulas Amplias | 154, -360 | 72 × 72 | 6 | anillo |
| 5 | Ciber Jardín | 30, -206 | 36 × 32 | — | zona abierta / pista |
| 6 | Torre Smart | 13, -146 | 27 × 22 | 16 | caja |
| 7 | Narnia | 229, -418 | 48 × 48 | — | zona abierta / pista |
| 8 | Coordinación de Servicios Generales | -150, -50 | 36 × 40 | 5 | caja |
| 9 | Coordinación de Tecnologías para el Aprendizaje (CTA) | 8, -318 | 32 × 19 | 5 | caja |
| 10 | Edificio de Posgrados | 204, -574 | 55 × 48 | 10 | U |
| 11 | CIADES | 258, -518 | 25 × 25 | 8 | caja |
| 12 | CARE, Gimnasio de Usos Múltiples | 94, -433 | 36 × 28 | 10 | caja |
| 13 | Restaurante Escuela | 50, -149 | 32 × 25 | 6 | caja |
| 14 | Canchas de Fútbol (3) | 22, -526 | 135 × 120 | — | zona abierta / pista |
| 15 | Canchas de Tenis y Basquetbol | 30, -397 | 72 × 36 | — | zona abierta / pista |

### Palapas, canchas, estacionamientos y accesos

**Palapas / cafeterías (4):** De Chef's (6, -123) r=7 m; Caffe O Le (6, -178) r=7 m; Palapa (75, -178) r=7 m; Palapa (75, -123) r=7 m.

**Canchas (6):** Cancha de fútbol (-33, -610) 68×105 m; Cancha de fútbol (3, -514) 68×105 m; Cancha de fútbol (71, -531) 68×105 m; Tenis (-4, -397) 18×36 m; Basquetbol (21, -397) 15×28 m; Basquetbol (45, -397) 15×28 m. La cancha de basquetbol «tenis_2» lleva la cancha interactiva de tiro (sección 2).

**Estacionamientos (5):** Estacionamiento SO (frente a H) (x -118 a -18, z -86 a -18); Estacionamiento central (x -6 a 86, z -70 a -18); Estacionamiento SE (x 214 a 310, z -121 a -22); Estacionamiento NE (junto a G-F) (x 218 a 302, z -322 a -121); Estacionamiento NO (junto a canchas) (x -106 a -34, z -556 a -406). Autos estacionados dibujados: 0 (`MOSTRAR_AUTOS` apagado por rendimiento).

**Accesos:** ENTRADA PRINCIPAL CUCEA PERIFÉRICO (peatonal) en (-11, 0); Puerta 6 (vehicular) en (-170, -2); Puerta 'La Grana' (peatonal+vehicular) en (-130, -710); Puerta Posgrados (vehicular) en (306, -654); Puerta 1 (vehicular) en (310, -202).

**Interiores accesibles:** CERI/Biblioteca (24 × 18 m, 1 nivel: lobby, sala de cómputo de 20 estaciones, centro de datos, Zona de Silencio con 5 libreros, ~1,190 libros y 4 cubículos), Edificio L / Aula Magna (30 × 14 m: lobby, aula magna inclinada con butacas, escenario) y cualquier salón de los módulos (10 × 8 m, 16 mesabancos, pizarrón, proyector).

**Vegetación y calles:** 1900 árboles (MultiMesh), Periférico (z 3 a 22), Av. Parres Arías (este), calle La Grana (oeste), terreno de tierra al noroeste. Farolas: 31.

## 2. Mobiliario y props

| Elemento | Cant. | Ubicación (x, z) | Notas |
|---|---|---|---|
| Torniquetes + caseta | 3 pasos (2 con barrera + 1 accesible) y 1 caseta con guardia | (-11.1, -5.0) | Acceso con credencial, 5 m al norte del pórtico |
| Pórtico y andador techado | 1 | (-11.1, 0) → módulo H | Bóveda de ≈100 m |
| Ciclopuertos | 2 con 12 slots | Ciclopuerto · Entrada (-23, -9); Ciclopuerto · Ciberjardín y CERI (52, -206) | 8 scooters eléctricos (+ 2 repartidores NPC) |
| Letras CUCEA | 1 (letras 3D de 9 m) + 2 fotógrafos NPC | (-1.5, -26.0) | `[E] Tomarse foto en letras` |
| Kiosco de café | 1 mostrador + 2 máquinas expendedoras + mesas | (46, -106) | Café +25 % velocidad 60 s (120 s con Termo) |
| Palapas | 4 | ver arriba | Bancas y mesas con laptops; 16 estudiantes sentados |
| Pérgolas del Ciberjardín | 4 | Ciber Jardín (30, -206) | 14 estudiantes sentados de día, 8 refugiados con lluvia, 10 asientos libres |
| Canchas | 6 en el layout + 1 cancha interactiva | tenis_2 (20.6, -397.4) | 2 tableros, voleibol, 4 postes de luz |
| Bebederos | 4 | (-5, -141); (-5, -205); (-5, -258); (89, -170) | `[E] Hidratarse` +10 % velocidad 90 s |
| Estaciones de reciclaje | 5 | (-5, -112); (-5, -162); (-5, -218); (-5, -268); (89, -150) | Orgánico / Inorgánico / PET; reciclar vaso +10 Puntos Lince |
| Gacetas informativas | 4 | (-5, -130); (-5, -190); (-5, -246); (89, -190) | `[E] Leer Gaceta` |
| Parada de transporte | 1 parabús + 1 autobús (RUTA 380 · CUCEA) | (-31.0, 1.7), carril z 7.6 | Cada 75 s, 06:00-22:00 |
| Tienda Lince | 1 stand | (57, -194) | 8 artículos |
| Mesa de Cartas Lince | 1 mesa, 2 compañeros sentados | (87, -178) junto a palapa_e | 09:00-20:00 |
| Mesa del Proyecto Integrador | 1 en el CERI y 1 en el Aula Magna (interior) | CERI (-9.6, 5.5) · Aula Magna (-12.6, 3.2) locales | Solo viernes con 3+ asistencias |

Zonas interactivas en el campus (conteo de `InteractionZone` por mensaje `[E]`):

| Mensaje | Cant. |
|---|---|
| Sentarse | 21 |
| Estacionar Scooter | 12 |
| Tomar asiento | 10 |
| Ver proyecto | 10 |
| Subir al scooter | 8 |
| Reciclaje (sin envases) | 5 |
| Hidratarse | 4 |
| Leer Gaceta | 4 |
| Hablar | 3 |
| Máquina expendedora (café frío) | 2 |
| Sincronizar nodo | 2 |
| Abrir Tienda Lince | 1 |
| Abrir puerta | 1 |
| Entrar a la biblioteca (CERI) | 1 |
| Entrar al Edificio L | 1 |
| Jugar partida rápida | 1 |
| Practicar tiro | 1 |
| Tomar un café | 1 |
| Tomarse foto en letras | 1 |

## 3. NPCs, eventos y vehículos

| Quién / qué | Cantidad | Dónde | Cuándo |
|---|---|---|---|
| Estudiantes caminando | 26 grupos (48 personas) a las 12:00; máximo 26 grupos | Andadores, arcadas, balcones y escaleras (grafo del campus) | 06:30-22:30; picos 08:00 y 13:00; ×0.55 con lluvia, ×1.3 tras la campana |
| Estudiantes sentados en palapas | 16 | Bancas y mesas de las 4 palapas | De día, sin lluvia |
| Estudiantes en el Ciberjardín | 14 sentados + 8 refugiados | Pérgolas | 07:00-21:00 (refugiados solo con lluvia) |
| Repartidores en scooter | 2 | Aristas del grafo (sin escaleras ni entrada) | De día sin lluvia |
| Guardia de la caseta | 1 | Caseta (-11.1+4.2, -5.0) | Siempre |
| Autobús + pasajeros | 1 autobús; 3 bajan y 2 suben por parada; 2 esperan | Parada afuera de los torniquetes (carril del Periférico) | Cada 75 s, 06:00-22:00 |
| Músicos del ensayo | 6 (2 violines, 2 violas, violonchelo, contrabajo) + 1 silla/atril del solista | Escenario del Aula Magna (Edificio L), interior | 16:00-18:30, todos los días; no si hay conferencia |
| Stands de la Feria | 10 (5 por lado) + 20 visitantes máx. | Cruce central del andador, x 24 a 78 | mar, mié, jue, 10:00-17:00 |
| Compañeros de encargos | 3 (Reportero de la Gaceta, Compañero en apuros, Asistente del CERI) + 2 nodos de sincronización | reportero (-3, -134); companero (38, -197); asistente_ceri (84, -262) | Siempre; un encargo a la vez, una vez por día cada uno |
| Fotógrafos NPC | 2 | Frente a las Letras CUCEA | Siempre (flash cada ~12 s) |
| Profesor y alumnos de salón | 1 profesor + hasta 16 alumnos | Interior de salones con clase | Según el horario del día |
| Compañeros de la mesa de cartas | 2 | Mesa junto a la palapa E | 09:00-20:00 |
| NPC totales en escena | 113 registrados, 58 visibles ahora | — | — |

**Clima y cielo:** despejado / nublado / lluvia / tormenta (automático por día y hora; octubre llueve más por la tarde), niebla matutina 06:30-08:30, arcoíris tras la lluvia (15 min de juego), sol y luna según el rumbo real de la cuadrícula (15°), estrellas 19:30-06:00.

## 4. Mecánicas, minijuegos e interfaz

### Teclas

| Tecla | Acción |
|---|---|
| W A S D / ratón | Mover / mirar |
| Shift | Correr |
| Espacio | Saltar |
| E | Interactuar ([E] en pantalla) |
| V | Cámara 1.ª / 3.ª persona (transición suave) |
| Esc | Pausa / opciones (clima, avanzar reloj) |
| O | Celular Lince: Horario, Académico, Mapa, Galería, Música, Estilo, Insignias |
| M / N | Minimapa: tamaño / rotar o norte fijo |
| B o Tab | Guía del campus (buscar destino y trazar ruta con migas) |
| J | Horario y Kardex (botón de Resumen semanal el viernes) |
| K | Trazar ruta a la próxima clase |
| R | Reto rápido de la materia / tarea del CERI |
| T | Estudiar o esperar hasta la siguiente clase |
| 1 / 2 / 3 | Responder retos; elegir decisiones del Proyecto Integrador |
| P | Modo Foto / Inspector (WASD vuela, Q/E bajan y suben, rueda = FOV, clic derecho mira, Espacio/Enter foto, H oculta interfaz) |
| R (en el Inspector) | Onion Skin: siguiente mapa/foto de `mapas cucea/` y `referencias_cucea/` (Shift+R anterior; `[` `]` opacidad 10-90 %) |
| 1-4 o A S D F (violín) | Notas La, Do, Re, Mi |
| A/D, W/S, Espacio (cancha) | Girar, ángulo, fuerza del tiro |
| Ratón (cartas) | Marcar cartas, cambiar, plantarse |

### Sistemas jugables

- **Horario y Kardex:** 9 materias en el horario de lunes a viernes (incluye clase nocturna 19:00 y conferencia del viernes en el Aula Magna); asistencia puntual, racha, retos, tareas del CERI, calificación por materia, promedio y Puntos Lince.
- **Salones, CERI y Aula Magna** como interiores con entorno de luz propio; Zona de Silencio con bono de estudio ×1.5.
- **Scooters eléctricos** (ciclopuertos, devolución, Pase Scooter Pro), **café** (kiosco, Termo Lince), **hidratación** (bebederos), **reciclaje**.
- **Tienda Lince y estilo del avatar:** lentes, sudadera CUCEA, chamarra, mochilas, Termo, Pase Scooter.
- **Encargos:** foto para la Gaceta, apuntes a un salón (K-101 / H-201 / B-301 según el día, 75-95 s, con scooter y escaleras), nodos del CERI.
- **Ensayo de cuerdas y violín** (2 piezas, 4 notas por tecla), **feria** (10 proyectos), **cancha** (tiro a la canasta), **Cartas Lince** (manos de 3 o 5 cartas: Tercia > Corrida > Color > Par > Carta alta, descarte de hasta 2), **Proyecto Integrador** (3 decisiones encadenadas).
- **Insignias Lince (7):** Primer Violín, Lince Sustentable, Reportero Oficial, Entrega Multimodal, Proyecto Sobresaliente, Cazador de Arcoíris, Excelencia CUCEA (+20 Puntos Lince cada una).
- **Resumen de la Semana** del viernes con la mejor foto; **portada 3D** con Continuar / Reiniciar Semestre / Opciones.
- **Modo Foto** con metadatos (zona, día, hora, clima, arcoíris), Galería en el celular, **Onion Skin** de mapas y fotos reales.
- **Guardado:** 3 ranuras + autoguardado; posición inválida → reaparece en la entrada.
- **Opciones:** calidad Baja/Media/Alta, FSR 2.2 (Nunca por defecto), volumen, sensibilidad, minimapa.

### Interfaz

Reloj y día, avisos, tarjeta de ubicación, recordatorio de la próxima clase, minimapa rotatorio con brújula (norte real), celular Lince, guía con flecha y migas luminosas, panel del Kardex (con insignias), HUD de encargos, indicador de hidratación/café, globos de charla sobre estudiantes, notificación dorada de insignias.

