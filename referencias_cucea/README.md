# Referencias reales de CUCEA

Aquí se depositan los **videos (.mp4, .mov, .m4v) y fotos** del campus real para reemplazar el diseño imaginado por el CUCEA verdadero.
Godot ignora esta carpeta (`.gdignore`) y git ignora los videos y fotogramas (solo se versionan este README y la estructura).

## Dónde poner cada cosa

| Carpeta | Qué grabar / fotografiar |
|---|---|
| `mapa_aereo/` | Vistas aéreas, capturas de mapas (Google Maps, planos oficiales), con una barra de escala visible si es posible |
| `entrada_y_rectoria/` | Pórtico y entrada principal, torniquetes, caseta, andador techado, Rectoría, Auditorio de la entrada |
| `modulos_y_andadores/` | Módulos A–N por fuera (fachadas, balcones, escaleras, arcadas), andadores, patios entre barras, estacionamientos |
| `ciberjardin_y_ceri/` | Ciberjardín, palapas y cafeterías, CERI (biblioteca) por fuera y por dentro, Edificio L |
| `auditorio_y_otros/` | Auditorio, canchas, Narnia, Aulas Amplias, Posgrados, salones por dentro, cualquier otro rincón |

## Cómo grabar para que sirva

- Camina **despacio** y a la altura de los ojos; gira el celular poco a poco (nada de movimientos bruscos).
- Un recorrido por tramo (por ejemplo "módulo H de la entrada al fondo"), horizontal y de 30–90 s.
- Incluye elementos de **escala**: una puerta (≈2.1 m), un auto, personas, bancas. Menciona en el nombre del archivo qué es
  (`modulo_H_fachada_norte.mov`).
- Si puedes, graba también en la **mañana** y al **atardecer** para ver cómo cambia la luz.

## Procesar los videos

```bash
tools/procesar_referencias.sh            # todos los videos de referencias_cucea/*
tools/procesar_referencias.sh referencias_cucea/modulos_y_andadores/modulo_H.mov   # uno solo
```

El script saca **1 fotograma cada 2 segundos** (JPG, hasta 1600 px de ancho) y los deja en
`referencias_cucea/frames_extraidos/<carpeta>/<video>/frame_0001.jpg…` junto con un `INDICE.md`.
Usa `ffmpeg` (instalado y probado: `brew install ffmpeg`); si no estuviera, usa la herramienta de macOS (AVFoundation) de `tools/fotogramas.sh`.
Un video ya procesado se omite (para rehacerlo: borra su carpeta en `frames_extraidos/`).

## Cómo se usan después en el juego

Las posiciones del campus viven en dos archivos, y **todo** (juego y pruebas E2E) las consulta a través de `RegistroCampus`:

- `data/campus_layout.json`: módulos, andadores, edificios, palapas, canchas, estacionamientos, vegetación.
- `data/campus_registro.json`: torniquetes, kiosco, ciclopuertos, jardín abierto y puntos de prueba por superficie.

Al reubicar un edificio o un punto basta editar esos archivos; la suite (`tools/run_e2e.sh`) se adapta sola al nuevo layout.
