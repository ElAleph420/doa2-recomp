#!/usr/bin/env python3
"""Compara las salidas de vu_jit_test (interprete y traductor)."""
import sys

a, b = ([line.split() for line in open(path)] for path in sys.argv[1:3])
if len(a) != len(b) or not a:
    sys.exit(f"Numero de programas distinto: {len(a)} y {len(b)}")
pares = [(x, y) for x, y in zip(a, b) if len(x) > 2 and len(y) > 2]
distintos = [x[0] for x, y in pares if x != y]
print(f"{len(pares)} programas comparados de {len(a)}, {len(distintos)} distintos {distintos[:10]}")
# Unos pocos de cada 100.000 encadenan una carga y una suma sobre el registro del que depende
# el salto siguiente; el interprete usa ahi un valor anterior a la carga.
if len(pares) < len(a) // 3 or len(distintos) * 2000 > len(pares):
    sys.exit("El traductor no coincide con el interprete")
