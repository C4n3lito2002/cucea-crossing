#!/bin/bash
# Uso: tools/fotogramas.sh "<video.mov>" <cuantos> [inicio_s] [fin_s]
# Deja los fotogramas en "fotos cucea/video_<nombre>/" (carpeta ignorada por git y por Godot).
set -e
AQUI="$(cd "$(dirname "$0")/.." && pwd)"
VIDEO="$1"; N="${2:-24}"
[ -f "$VIDEO" ] || { echo "no existe: $VIDEO"; exit 1; }
BIN="${TMPDIR:-/tmp}/cucea_fotogramas"
[ -x "$BIN" ] && [ "$BIN" -nt "$AQUI/tools/fotogramas.swift" ] || swiftc -O "$AQUI/tools/fotogramas.swift" -o "$BIN" 2>/dev/null
NOMBRE="$(basename "$VIDEO" | tr -c 'A-Za-z0-9._-\n' '_' | cut -c1-24)_$(printf %s "$VIDEO" | shasum | cut -c1-6)"   # el sufijo evita mezclar videos de nombre parecido
OUT="${OUT_BASE:-$AQUI/fotos cucea}/video_${NOMBRE%.*}"
mkdir -p "$(dirname "$OUT")"
"$BIN" "$VIDEO" "$OUT" "$N" "${3:-0}" "${4:-}"
echo "fotogramas en: $OUT"
