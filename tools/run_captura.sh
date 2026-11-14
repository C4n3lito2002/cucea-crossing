#!/bin/bash
# Corre un script de captura en ventana (1280x720): copia el proyecto a un directorio temporal, lo inyecta como autoload "Shot" y lo ejecuta.
# NO toca tu proyecto ni tu editor abierto. Uso: tools/run_captura.sh tools/captura_cenital.gd   (variable GODOT para otra ruta)
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
SRC="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
TMP="$(mktemp -d)/captura"
mkdir -p "$TMP"
rsync -a --exclude .git --exclude .godot --exclude addons --exclude "mapas cucea" --exclude "fotos cucea" --exclude docs --exclude referencias_cucea "$SRC/" "$TMP/"
cp "$SCRIPT" "$TMP/tools/shot.gd"
python3 - "$TMP/project.godot" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
s = re.sub(r'\[editor_plugins\]\n.*?\n\n', '', s, flags=re.S)
s = s.replace('Mission="*res://scripts/mission_manager.gd"\n', 'Mission="*res://scripts/mission_manager.gd"\nShot="*res://tools/shot.gd"\n')
s = re.sub(r'config/name="[^"]*"', 'config/name="CUCEA CAPTURA"', s)
open(p, 'w').write(s)
PY
"$GODOT" --headless --path "$TMP" --import >/dev/null 2>&1
caffeinate -dimsu "$GODOT" --path "$TMP" --resolution 1280x720 --always-on-top > "$TMP/salida.txt" 2>&1 &
PID=$!
for i in $(seq 1 ${ESPERA:-240}); do kill -0 $PID 2>/dev/null || break; sleep 1; done
kill $PID 2>/dev/null
grep -E "SCRIPT ERROR|Parse Error|^ERROR|^SHOT" -A2 "$TMP/salida.txt" | head -30
