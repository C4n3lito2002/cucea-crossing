#!/bin/bash
# Extrae fotogramas clave (1 cada 2 s, JPG de hasta 1600 px de ancho) de los videos de referencias_cucea/ y los deja en
# referencias_cucea/frames_extraidos/<carpeta>/<video>/frame_0001.jpg ... con un INDICE.md.
# Uso:  tools/procesar_referencias.sh                 -> todos los .mp4/.mov/.m4v de referencias_cucea/*
#       tools/procesar_referencias.sh video.mov ...   -> solo esos videos
# Usa ffmpeg si está instalado (brew install ffmpeg); si no, la herramienta de macOS tools/fotogramas.sh (AVFoundation).
# Un video ya procesado (mismo tamaño y fecha) se omite. Variable INTERVALO=2 cambia los segundos entre fotogramas.
set -u
AQUI="$(cd "$(dirname "$0")/.." && pwd)"
REF="$AQUI/referencias_cucea"
SALIDA="$REF/frames_extraidos"
INTERVALO="${INTERVALO:-2}"
mkdir -p "$SALIDA"

if command -v ffmpeg >/dev/null 2>&1; then
  MOTOR="ffmpeg"
else
  MOTOR="avfoundation"
  echo "⚠️  ffmpeg no está instalado (instálalo con: brew install ffmpeg)."
  echo "    Mientras tanto uso la herramienta de macOS (AVFoundation) de tools/fotogramas.sh."
fi

# lista de videos
VIDEOS=()
if [ $# -gt 0 ]; then
  for v in "$@"; do VIDEOS+=("$v"); done
else
  while IFS= read -r -d '' v; do VIDEOS+=("$v"); done < <(find "$REF" -path "$SALIDA" -prune -o -type f \( -iname '*.mp4' -o -iname '*.mov' -o -iname '*.m4v' \) -print0)
fi
if [ ${#VIDEOS[@]} -eq 0 ]; then
  echo "No hay videos en $REF (deposita .mp4/.mov/.m4v en la carpeta que corresponda; ver referencias_cucea/README.md)."
  exit 0
fi

TOTAL=0
INDICE="$SALIDA/INDICE.md"
[ -f "$INDICE" ] || printf '# Fotogramas extraídos\n\n| Video | Fotogramas | Carpeta |\n|---|---|---|\n' > "$INDICE"

for V in "${VIDEOS[@]}"; do
  [ -f "$V" ] || { echo "no existe: $V"; continue; }
  V="$(cd "$(dirname "$V")" && pwd)/$(basename "$V")"
  case "$V" in
    "$REF"/*) REL="${V#$REF/}"; CARPETA="$(dirname "$REL")" ;;
    *) REL="$V"; CARPETA="sin_clasificar" ;;   # video fuera de referencias_cucea/
  esac
  [ "$CARPETA" = "." ] && CARPETA="sin_clasificar"
  NOMBRE="$(basename "${V%.*}" | tr -c 'A-Za-z0-9._-\n' '_')"
  OUT="$SALIDA/$CARPETA/$NOMBRE"
  SELLO="$(stat -f '%z-%m' "$V" 2>/dev/null || stat -c '%s-%Y' "$V")"
  if [ -f "$OUT/.listo" ] && [ "$(cat "$OUT/.listo")" = "$SELLO" ]; then
    echo "ya procesado: $REL"
    continue
  fi
  rm -rf "$OUT"; mkdir -p "$OUT"
  echo "→ $REL  ($MOTOR, 1 fotograma cada ${INTERVALO} s)"
  if [ "$MOTOR" = "ffmpeg" ]; then
    ffmpeg -hide_banner -loglevel error -y -i "$V" -vf "fps=1/${INTERVALO},scale='min(1600,iw)':-2" -q:v 3 "$OUT/frame_%04d.jpg"
  else
    SEG="$(mdls -raw -name kMDItemDurationSeconds "$V" 2>/dev/null)"
    case "$SEG" in ''|'(null)') SEG=60 ;; esac
    N="$(python3 -c "import math,sys; print(max(2, math.ceil(float('$SEG')/float('$INTERVALO'))))")"
    OUT_BASE="$OUT.tmp" "$AQUI/tools/fotogramas.sh" "$V" "$N" >/dev/null
    i=1
    for f in $(find "$OUT.tmp" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) | sort); do
      sips -s format jpeg -Z 1600 "$f" --out "$OUT/$(printf 'frame_%04d.jpg' $i)" >/dev/null 2>&1 || cp "$f" "$OUT/$(printf 'frame_%04d.jpg' $i)"
      i=$((i+1))
    done
    rm -rf "$OUT.tmp"
  fi
  CUANTOS="$(find "$OUT" -name 'frame_*.jpg' | wc -l | tr -d ' ')"
  printf '%s' "$SELLO" > "$OUT/.listo"
  printf '| %s | %s | `%s` |\n' "$REL" "$CUANTOS" "frames_extraidos/$CARPETA/$NOMBRE" >> "$INDICE"
  echo "   $CUANTOS fotogramas en referencias_cucea/frames_extraidos/$CARPETA/$NOMBRE"
  TOTAL=$((TOTAL + CUANTOS))
done
echo "Listo: $TOTAL fotogramas nuevos. Índice: referencias_cucea/frames_extraidos/INDICE.md"
