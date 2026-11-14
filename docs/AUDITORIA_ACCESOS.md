# Auditoría de accesos, colisiones y fidelidad (14-nov-2026)

Herramienta: `tools/auditoria_accesos.gd` (se corre con `ESPERA=600 tools/run_captura.sh tools/auditoria_accesos.gd`; escribe `/tmp/auditoria_accesos.json`).
Usa **la cápsula real del jugador** (r 0.4 m, h 1.8 m) con la física de Godot: relleno por inundación **caminable** (celdas de 0.5 m, barrido continuo
`cast_motion` entre celdas para que una barandilla delgada también bloquee, escalones ≤ 0.45 m y rampas hasta 46°, NPC ignorados). Desde el inicio del jugador
(banqueta del Periférico) y desde el interior de los torniquetes comprueba qué puertas y zonas `[E]` se pueden **alcanzar caminando**, incluidos pisos altos por las
escaleras. `tools/captura_debug.gd` (`DEBUG_VISTAS`) toma capturas de depuración de un punto.

## Resultados (después de las correcciones)
| Prueba | Resultado |
|---|---|
| Nodos caminables del campus | 661 139 (37 311 en altura: balcones, galerías y descansos) |
| Puertas de salón de planta baja alcanzables | **356 / 356** (antes 353 / 366) |
| Puertas de salón en pisos 2 y 3 alcanzables por escalera | **670 / 670** |
| Zonas `[E]` del campus alcanzables | **todas** (incl. «Practicar tiro» de la cancha) |
| Salones (13 puertas de módulos distintos): salida, asientos y zonas alcanzables | **13 / 13** |
| CERI y Edificio L: zonas alcanzables | 13 / 13 y 22 / 22 |
| Edificio Smart: 6 pisos, zonas `[E]` alcanzables | 100 % (14, 4, 3, 3, 3 y 2 zonas) |
| Smart: 51 puntos clave (comedor, recepción, explanada, piano, salón vacío, terraza, balcones, 9 oficinas × 4 pisos) | 50 / 51 (el que falta es la franja de servicio detrás de la barra del comedor, que es de personal) |
| E2E | 877 comprobaciones en OK (ver NOTAS.md por el tiempo) |

## Problemas encontrados y qué se hizo
1. **Puertas tapiadas por las torres de escalera** (3 de planta baja inalcanzables: N-124, M-125, G-126; y otras 7 pegadas a la torre): la torre de escalera de cada
   barra ocupa el muro de la espina y el generador seguía poniendo ahí una puerta. Ahora no se genera puerta dentro de la huella de la torre (10 puertas menos; los
   códigos de planta baja de esas barras se recorren). Nueva prueba E2E: ninguna de las 1 026 puertas tiene la cápsula bloqueada en su punto de acceso.
2. **Smart, pisos 2-5**: las 10 oficinas eran inaccesibles (puerta de 1.1 m = apenas 0.3 m de holgura para una cápsula de 0.8 m) y la puerta del balcón quedaba
   dentro de dos oficinas, así que **los balcones de los pisos 2-5 no se podían pisar**. Ahora: puertas de 1.5 m, 6 oficinas al norte y 3 al sur de 3.8 m y un
   **pasillo central de 3.2 m que lleva a la puerta del balcón**. Prueba E2E que cruza caminando una puerta de oficina y el pasillo hasta el balcón.
3. Falsos positivos de mi propia auditoría (documentados por honestidad): al principio la rejilla de 1 m no podía subir las rampas (0.69 m de subida por metro), el
   límite oeste del relleno (x −75) dejaba fuera los módulos H-N, una costura exacta entre dos losas dejaba pasar el rayo y los puntos de oficina caían sobre el
   escritorio. Se corrigieron en la herramienta (no en el juego).
4. Mesas de las cafeterías sin patas (flotaban): se agregó la pata.
5. Colisiones sin malla visible en el campus (revisadas una por una): `BloqueoPaso`, `ColisionLetras`, `ColumnasArcada` (barandales/columnas), `MuroBanquetaE/O`,
   `MuroCalle` y `TaponAcceso` (muros invisibles de la banqueta y de la calle, intencionales). No se encontraron muros invisibles en andadores ni en puertas.

## Lo que dicen los mapas (`mapas cucea/`)
- **Torre Smart (6) y Restaurante Escuela (13)** se dibujan en el mapa oficial como **un solo bloque blanco, girado ≈20° (largo hacia el noreste)**, entre cuatro
  palapas, con dos iconos de **elevadores y rampas** en sus extremos. Se giraron ambos edificios 20° (`smart.giro_deg`, provisional, medido a ojo). Sus tamaños
  (27×22 y 32×25 m) siguen siendo los del layout: el bloque del mapa mide ≈31×12 m en conjunto, así que **probablemente están sobredimensionados** (sin cambiar).
- Las dos versiones del mapa (`images-2.jpeg`, `images-3.jpeg`) rotulan **«Torre CUCEA»** (6) y **«Comedor Universitario»** (junto al 13): el comedor oficial está en
  el Restaurante Escuela, pegado a la Torre; el comedor de la planta baja del Smart es decisión tuya y se conserva.
- **Accesos documentados**: Puerta 5 (peatonal, bicicleta y patín, Periférico Norte 799 — la entrada principal), Puerta 6 (vehicular, SO), Puerta 1 (Av. Parres
  Arias, ingreso vehicular), **Puerta 2** (Av. Parres Arias, solo en `images-4.jpeg` y `ubicacion_liga.png`), «La Grana» (peatonal + vehicular, NO) y Posgrados
  (vehicular, NE). Apple Maps (`captura_02.png`) además marca **«Puerta 3 CUCEA»**. El layout ya tiene Puerta 6, La Grana, Posgrados y Puerta 1; **Puerta 2 y
  Puerta 3 no tienen posición confirmada y no se construyeron**.
- **Cafeterías (Apple Maps, `captura_02.png`)**: Caffe O Le, **The Coffee** y Tacos Don Atlas. Faltaba «The Coffee»: se agregó en (61, −105), interpolada con las
  otras dos como anclas (≈1.49 m/px). PROVISIONAL.
- **6 niveles del Smart**: ningún archivo del proyecto confirma el número de pisos (solo la foto circular del mapa oficial). Se conservan 6 provisionales.
- **Coordinaciones del piso 3**: se alinearon con `data/carreras.json` (8 licenciaturas); se quitaron Turismo y Gestión y Economía Ambiental, que había agregado yo
  sin referencia. Sobra una oficina marcada «Oficina libre (provisional)». Pisos 2, 4 y 5: oficinas genéricas «Oficina N-NN», sin dependencias inventadas.

## Pendiente / no confirmado
- Edificios singulares (Rectoría, Auditorio, Aulas Amplias, Posgrados, CTA, CARE, Servicios Generales, Restaurante Escuela) siguen siendo volúmenes **no enterables**.
- Letras CUCEA: provisionales en (40, −187).
- Tamaño real del bloque Torre/Restaurante y posición de las puertas 2 y 3.
- Interiores de salón: todos comparten la misma plantilla (no hay pasillos entre salones; cada puerta lleva a su aula).
