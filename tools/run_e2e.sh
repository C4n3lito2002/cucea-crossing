#!/bin/bash
# Prueba E2E headless: copia el proyecto a un directorio temporal, inyecta tools/e2e_flow.gd como autoload
# (sin el addon godot_mcp ni la carpeta de mapas) y la corre. NO toca tu proyecto ni tu editor abierto.
# Uso: tools/run_e2e.sh        (variable GODOT para otra ruta del ejecutable)
set -e
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
SRC="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)/cucea_e2e"
mkdir -p "$TMP"
rsync -a --exclude .git --exclude .godot --exclude addons --exclude "mapas cucea" --exclude docs "$SRC/" "$TMP/"
python3 - "$TMP/project.godot" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
s = re.sub(r'\[editor_plugins\]\n.*?\n\n', '', s, flags=re.S)
s = s.replace('Mission="*res://scripts/mission_manager.gd"\n', 'Mission="*res://scripts/mission_manager.gd"\nE2E="*res://tools/e2e_flow.gd"\n')
s = re.sub(r'config/name="[^"]*"', 'config/name="CUCEA E2E"', s)   # user:// aparte: no toca tus partidas ni opciones reales
open(p, 'w').write(s)
PY
"$GODOT" --headless --path "$TMP" --import >/dev/null 2>&1 || true
# Corre con tope de tiempo (si la prueba no termina o no compila, se corta y falla)
"$GODOT" --headless --path "$TMP" > "$TMP/crudo.txt" 2>&1 &
PID=$!
for i in $(seq 1 1500); do
  kill -0 $PID 2>/dev/null || break
  grep -qE "Parse Error|Failed to load script|SCRIPT ERROR" "$TMP/crudo.txt" 2>/dev/null && break   # no compila: corta de inmediato
  sleep 1
done
kill $PID 2>/dev/null || true
grep -vE "^   cam|^$" "$TMP/crudo.txt" | tee "$TMP/resultado.txt"
grep -q "RESULTADO: OK" "$TMP/resultado.txt"
