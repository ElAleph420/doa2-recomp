#!/bin/bash
# Copia a PS2Recomp solo los .cpp generados que han cambiado, para no recompilar todo.
# Uso: tools/sync_generated.sh generated RUTA_PS2RECOMP
set -e
src="$1"; dst="$2/ps2xRuntime/src/runner"; n=0
for f in "$src"/*.cpp; do
  t="$dst/$(basename "$f")"
  cmp -s "$f" "$t" || { cp "$f" "$t"; n=$((n+1)); }
done
echo "$n archivos actualizados"
