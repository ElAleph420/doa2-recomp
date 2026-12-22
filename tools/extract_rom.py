#!/usr/bin/env python3
"""Lista o extrae los archivos de ROM_00.BIN de Dead or Alive 2 (PS2, PAL).

El indice (nombre, posicion, tamano) esta dentro del ejecutable SCES_500.03,
asi que hacen falta los dos archivos de tu propia copia del juego.

  python tools/extract_rom.py game --list
  python tools/extract_rom.py game --out extracted [--only tgs]
"""
import argparse
import hashlib
import struct
import sys
from pathlib import Path, PurePosixPath

ELF_NAME = "SCES_500.03"
ROM_NAME = "ROM_00.BIN"
ELF_SHA256 = "3905b7cdcc305c370245e3a795f40b073986b88be938588ad5df3d529546a8a7"
ROM_SIZE = 1291034624

COUNT = 1655
LOAD_DELTA = 0x200000 - 0x1000        # direccion virtual - posicion en el archivo
TABLE_OFFSET = 0x305DA8 - COUNT * 8   # pares (posicion, tamano)
NAMES_OFFSET = TABLE_OFFSET - COUNT * 8  # pares (0, puntero al nombre)


def read_index(elf: bytes):
    """Devuelve una lista de (ruta relativa, posicion, tamano)."""
    entries = []
    for i in range(COUNT):
        _, pointer = struct.unpack_from("<2I", elf, NAMES_OFFSET + 8 * i)
        offset, size = struct.unpack_from("<2I", elf, TABLE_OFFSET + 8 * i)
        start = pointer - LOAD_DELTA
        name = elf[start:elf.index(b"\0", start)].decode("ascii")
        path = PurePosixPath(name.removeprefix("host0:").replace("\\", "/"))
        if path.is_absolute() or ".." in path.parts or ":" in str(path):
            raise ValueError(f"ruta no valida en el indice: {name!r}")
        if offset % 2048 or offset + size > ROM_SIZE:
            raise ValueError(f"entrada {i} fuera de rango")
        entries.append((path, offset, size))
    return entries


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("game", type=Path, help=f"carpeta con {ELF_NAME} y {ROM_NAME}")
    ap.add_argument("--list", action="store_true", help="solo muestra el indice")
    ap.add_argument("--out", type=Path, default=Path("extracted"))
    ap.add_argument("--only", metavar="EXT", help="extrae solo esta extension")
    args = ap.parse_args()

    elf = (args.game / ELF_NAME).read_bytes()
    if hashlib.sha256(elf).hexdigest() != ELF_SHA256:
        print(f"Error: {ELF_NAME} no es la version PAL admitida.", file=sys.stderr)
        return 1

    entries = read_index(elf)
    if args.only:
        ext = "." + args.only.lower().lstrip(".")
        entries = [e for e in entries if e[0].suffix.lower() == ext]
    if args.list:
        for path, offset, size in entries:
            print(f"{offset:#010x} {size:>10} {path}")
        return 0

    rom_path = args.game / ROM_NAME
    if rom_path.stat().st_size != ROM_SIZE:
        print(f"Error: {ROM_NAME} no tiene el tamano esperado.", file=sys.stderr)
        return 1
    seen = {}
    with rom_path.open("rb") as rom:
        for path, offset, size in entries:
            key = str(path).lower()
            if seen.setdefault(key, (offset, size)) != (offset, size):
                print(f"Error: nombre repetido con datos distintos: {path}", file=sys.stderr)
                return 1
            target = args.out / path
            target.parent.mkdir(parents=True, exist_ok=True)
            rom.seek(offset)
            data = rom.read(size)
            if len(data) != size:
                print(f"Error: lectura incompleta en {path}", file=sys.stderr)
                return 1
            target.write_bytes(data)
    print(f"{len(entries)} archivos extraidos en {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
