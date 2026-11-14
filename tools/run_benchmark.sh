#!/bin/bash
# Se relanza bajo caffeinate (pantalla despierta) para que macOS no deje de presentar la ventana a mitad de la corrida.
if [ -z "$CAFFEINADO" ] && command -v caffeinate >/dev/null; then CAFFEINADO=1 exec caffeinate -dimsu "$0" "$@"; fi
# Benchmark de rendimiento con el vsync apagado: copia el proyecto a un directorio temporal, inyecta tools/benchmark.gd como
# autoload y lo corre (ventana real, 1280x720) en calidad Baja, Media y Alta. Imprime las líneas "BENCH ...".
# Uso: tools/run_benchmark.sh [calidades...]   (por defecto: 0 1 2).  Variable GODOT para otra ruta del ejecutable.
# Mide ms REALES de CPU+GPU por cuadro (REAL=, vía force_draw+force_sync: no depende del vsync ni de que macOS presente la ventana); la ventana va --always-on-top y con caffeinate.
# Variables: CALENTAR=60 (carga la GPU 60 s antes de medir: máquina tibia), SOLO_CLIMA=1 (solo niebla/tormenta), MARGEN=1 (repite niebla/tormenta con 2.25x píxeles), ESPERA=300 (segundos máx. por corrida).
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
SRC="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)/cucea_bench"
mkdir -p "$TMP"
rsync -a --exclude .git --exclude .godot --exclude addons --exclude "mapas cucea" --exclude "fotos cucea" --exclude docs "$SRC/" "$TMP/"
python3 - "$TMP/project.godot" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
s = re.sub(r'\[editor_plugins\]\n.*?\n\n', '', s, flags=re.S)
s = s.replace('Mission="*res://scripts/mission_manager.gd"\n', 'Mission="*res://scripts/mission_manager.gd"\nBench="*res://tools/benchmark.gd"\n')
s = re.sub(r'config/name="[^"]*"', 'config/name="CUCEA BENCH"', s)
open(p, 'w').write(s)
PY
"$GODOT" --headless --path "$TMP" --import >/dev/null 2>&1 || true
for Q in $( [ "${SOLO_ESTRES:-0}" = "1" ] && echo "" || echo ${@:-0 1 2} ); do
  QUAL=$Q "$GODOT" --path "$TMP" --disable-vsync --always-on-top --resolution 1280x720 > "$TMP/q$Q.txt" 2>&1 &
  PID=$!
  for i in $(seq 1 ${ESPERA:-300}); do kill -0 $PID 2>/dev/null || break; sleep 1; done
  kill $PID 2>/dev/null || true
  grep -E "BENCH|SCRIPT ERROR" "$TMP/q$Q.txt"
done

# Escenarios de estrés a resolución real (≈2.25x y 4x píxeles que 1280x720), sin y con FSR 2.2. Pausa de enfriamiento de 3 s antes de cada uno:
# el MacBook Air M2 se calienta (thermal throttling pasivo) tras la suite y falsea las mediciones.
# Uso: ESTRES=0 tools/run_benchmark.sh  (omite estos escenarios)
if [ "${ESTRES:-1}" != "0" ]; then
  for RES in 1920x1080 2560x1440; do
    for F in no si; do
      sleep 3
      QUAL=2 BENCH_MODO=estres FSR=$F FSR_ESC=${FSR_ESC:-0.67} "$GODOT" --path "$TMP" --disable-vsync --always-on-top --resolution $RES > "$TMP/estres_${RES}_$F.txt" 2>&1 &
      PID=$!
      for i in $(seq 1 150); do kill -0 $PID 2>/dev/null || break; sleep 1; done
      kill $PID 2>/dev/null || true
      grep -E "BENCH|SCRIPT ERROR" "$TMP/estres_${RES}_$F.txt"
    done
  done
fi
