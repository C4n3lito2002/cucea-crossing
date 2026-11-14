# Guía de fotos a pie del CUCEA (punto 3)

Objetivo: tener lo mínimo para pasar de volúmenes (cajas) a **modelos con la arquitectura real** y para **afinar la escala**.
Los mapas ya nos dieron la planta; las fotos dan: **fachadas, materiales, alturas, puertas/ventanas, señalética, interiores**.
Todo se hace con tu celular (gratis). No hace falta fotogrametría ni equipo.

## 1. Cómo tomar las fotos (reglas rápidas)
1. **Lente 1× (normal)**, horizontal, **sin modo retrato, sin filtros, sin zoom digital, sin panorámica**.
2. **Celular a la altura del pecho/ojos (≈1.5 m) y nivelado** (que el horizonte no se incline).
3. **Fachadas de frente**: párate lo más lejos que puedas (al otro lado del andador), de frente, que entre **todo el edificio de piso a azotea**. Si no cabe, 2-3 fotos con **30 % de traslape** de izquierda a derecha.
4. Cada edificio importante: **las 4 caras** (o las que se puedan) + **2 esquinas en diagonal** (para ver volumen).
5. **Detalles en primer plano** (a 0.5-1 m): barandal, columna, puerta, ventana, letrero, piso, pared, escalón. Una **moneda/mano/cuaderno** al lado ayuda a dar escala.
6. **Interiores**: de pie en el centro mirando a cada extremo; luego puerta, pizarrón, ventanas, techo/lámparas, piso.
7. **Luz**: mañana o nublado (sin sombras duras ni contraluz). **Evita caras de personas** (sal cuando haya poca gente o encuadra sin ellas).
8. Guarda en **JPG/HEIC original** (yo convierto). Nombra como en `fotos cucea/LEEME.txt`, o pásame la carpeta tal cual y yo las clasifico viéndolas.
9. **Anota la dirección**: en el nombre pon hacia dónde miras si lo sabes (norte/sur/este/oeste; la brújula del celular sirve). Ej.: `L_fachada_este_01`.

## 2. Qué fotografiar (en orden de prioridad)
### P0 — Medidas para calibrar la escala (≈ 10 min, lo MÁS valioso)
No son fotos, son **pasos**. Tu paso medio se calibra caminando una distancia conocida (p. ej. 10 m medidos con cinta, o 20 baldosas de 50 cm que mides con una regla). Luego cuenta pasos de:
- **Entrada principal → puerta del Edificio L** (por el camino real que usas).
- **Largo de una barra** de módulo (p. ej. el módulo L o J, de la espina al extremo libre).
- **Ancho del andador** frente a L y **ancho de un patio** entre dos barras.
- **Entrada principal → inicio del andador techado → fin del andador techado.**
Con esto corrijo la escala (hoy ±15 %) a ≈ ±5 %.

### P1 — Edificio L (el salón de la misión)
Exterior (≈ 12-15 fotos): fachada **este** (lado del andador con el pasillo de techo rojo) de frente y en diagonal; fachada **oeste** (extremo libre) y las dos **caras largas** hacia los patios (norte/sur); **esquinas**; el **patio techado de techo rojo** y los **baños**; **escaleras**; **puerta de entrada** (de frente y de cerca) y su **letrero "EDIFICIO L"**; **azotea** si se puede ver desde un piso alto (o desde otro edificio).
Interior (≈ 12-15): **pasillo de planta baja** (a lo largo, ambos sentidos), **pasillo/galería de piso 2 y 3**, **escalera**, **un aula tipo** (desde la puerta, desde el fondo, pizarrón, ventanas, techo, pupitres, puerta de cerca con su **número de aula**), **baños**, **letreros** de aulas y su tipografía.
> Además dime **el número de aula real** de tus clases de TI.

### P2 — Un módulo tipo (p. ej. el I o J, cualquiera cercano a L) (≈ 12)
**Patio** completo (desde un extremo), **galería abierta con barandal** (de frente y en escorzo), **columnas**, **escalera**, **ventanas/celosías**, **piso de la galería**, **puerta de aula** de cerca, **espina N-S** y su arcada, y el **techo/alero** visto desde abajo.

### P3 — Entrada principal del Periférico (≈ 12)
**Portón/reja y caseta** (de frente, desde la calle y desde adentro), **andador techado** (inicio, mitad y final; techo, columnas, rejas laterales), **estacionamiento** (rayas, árboles, reja con los autos), **Mi Bici**, **letreros** de entrada, y la **primera vista** hacia los módulos al salir del andador.

### P4 — Plaza/andador central (≈ 15)
**Palapas** (techo rojo, columnas), **De Chef's** y **Caffe O Le** (fachada), **Ciber Jardín** (la sombrilla/"hongo"), **Torre Smart**, **Restaurante Escuela**, **bancas, botes, luminarias, pisos del andador**, árboles característicos (tipo y tamaño).

### P5 — Edificios singulares (exteriores, 4-6 cada uno según lo que alcances)
**CERI/Biblioteca** (rotonda y techo rojo, entrada), **Aulas Amplias** (cilindros), **Auditorio**, **Rectoría/Sala de Gobierno**, **Posgrados**, **CARE/Gimnasio**, **CTA**.

## 3. Mínimo viable (≈ 25 fotos + pasos, ~40 min)
P0 completo + **P1 exterior (8)** + **P1 interior: pasillo y 1 aula (6)** + **P2 patio y galería (5)** + **P3 portón y andador techado (5)**.
Con eso reemplazo las cajas de **L, un módulo tipo y la entrada** por modelos mucho más fieles y calibro la escala.

## 4. Qué voy a hacer con ellas
1. Calibrar la escala con tus pasos (P0).
2. Dimensionar alturas/ventanas/puertas por **proporción con la persona/puerta** (las puertas miden ≈ 2.1 m).
3. Modelar en **Blender** (gratis) L y el módulo tipo, exportar **glTF** y reemplazar los volúmenes del generador.
4. Sacar **texturas** (concreto, pintura, piso) de los primeros planos, y **letras** de los rótulos.
5. Seguir con P4/P5 por orden de uso en las misiones.

## 5. Cómo me las pasas
Copia las fotos a `fotos cucea/` dentro del proyecto (la carpeta ya existe, no se sube a git y Godot la ignora) y avísame; yo las reviso, las clasifico y las voy usando. Puedes pasarlas por tandas (P0 y P1 primero).

## 6. Videos de Google Street View (el método más eficiente)
Un video de pantalla de Street View sirve mucho: de cada **fotograma** saco fachadas, alturas y proporciones, y de la **barra de direcciones** (Google Maps escribe ahí `@latitud,longitud`) saco **coordenadas GPS reales de cada punto** → distancias exactas en metros para corregir el campus (ver `tools/gps_a_metros.py`).
**Cómo grabarlo (que me sirva al máximo):**
1. Graba la pantalla con la **barra de direcciones de Chrome visible** (para leer las coordenadas) y sin tapar la imagen.
2. Avanza **despacio**, un clic a la vez, y en cada punto de interés **gira la cámara 360°** (frente, lados y espalda) quedándote **2-3 s** en cada vista. Si puedes, acércate al edificio (Street View permite entrar por los andadores).
3. Cubre, en este orden: **Edificio L** (los 4 costados, la puerta, el pasillo techado de techo rojo y los baños), **un módulo tipo** (patios, corredores abiertos, escaleras, aulas hacia el exterior), **andador entre módulos**, **plaza central** (palapas, Ciber Jardín, Torre Smart, Restaurante Escuela), **CERI**, **Aulas Amplias**, **Auditorio**, **Rectoría**, **Posgrados**, **estacionamientos y accesos**.
4. Si Street View tiene varias fechas, anota cuál usas (la de 2014 puede estar desactualizada).
5. Pásame el `.mov`/`.mp4` (puede ser un video por zona). Yo corro `tools/fotogramas.sh "<video>" 40` (extrae fotogramas + recortes de la URL), los reviso uno por uno y corrijo el juego.
Lo que Street View NO muestra (interiores de aulas, patios cerrados) lo cubren las fotos a pie (secciones 1-3).
