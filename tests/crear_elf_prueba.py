#!/usr/bin/env python3
"""Crea game/PRUEBA.ELF: un ejecutable MIPS minimo, sin nada del juego.

Contiene las instrucciones cuya traduccion cambia nuestro parche, para comprobar en
GitHub Actions que el C++ resultante compila con Visual Studio.
"""
import struct
from pathlib import Path

BASE = 0x100000


def cop2(dest, ft, fs, fd, funct):
    return 0x4A000000 | dest << 21 | ft << 16 | fs << 11 | fd << 6 | funct


def special2(dest, ft, fs, op):
    """Instrucciones VU0 con codigo extendido (op de 7 bits)."""
    return cop2(dest, ft, fs, op >> 2, 0x3C | (op & 3))


JR_RA, NOP = 0x03E00008, 0
vectorial = [
    special2(0xF, 8, 4, 0x34),   # vlqi.xyzw  vf8, (vi4++)
    special2(0xF, 4, 8, 0x35),   # vsqi.xyzw  vf8, (vi4++)
    special2(0xF, 8, 4, 0x36),   # vlqd.xyzw  vf8, (--vi4)
    special2(0xE, 4, 8, 0x37),   # vsqd.xyz   vf8, (--vi4)
    special2(0x0, 2, 1, 0x38),   # vdiv       Q, vf1x, vf2x
    special2(0x0, 2, 0, 0x39),   # vsqrt      Q, vf2x
    special2(0xC, 10, 0, 0x3A),  # vrsqrt     Q, vf0x, vf10w
    special2(0x8, 3, 4, 0x3E),   # vilwr.x    vi3, (vi4)
    special2(0x4, 3, 4, 0x3F),   # viswr.y    vi3, (vi4)
    JR_RA, NOP,
]
escalar = [
    0x46000064,                  # cvt.w.s    f1, f0
    0x46010044,                  # sqrt.s     f1, f1
    0x44020800,                  # mfc1       v0, f1
    JR_RA, NOP,
]
principal = BASE
uno = principal + 4 * 8
dos = uno + 4 * len(vectorial)
codigo = [
    0x27BDFFF0,                  # addiu sp, sp, -16
    0xFFBF0000,                  # sd    ra, 0(sp)
    0x0C000000 | uno >> 2, NOP,  # jal   vectorial
    0x0C000000 | dos >> 2, NOP,  # jal   escalar
    0x1000FFFF, NOP,             # b     .
] + vectorial + escalar

texto = struct.pack(f"<{len(codigo)}I", *codigo)
nombres = b"\0.text\0.symtab\0.strtab\0.shstrtab\0"
cadenas = b"\0_start\0vectorial\0escalar\0"
simbolos = struct.pack("<IIIBBH", 0, 0, 0, 0, 0, 0)
for nombre, direccion, n in (("_start", principal, 8), ("vectorial", uno, len(vectorial)), ("escalar", dos, len(escalar))):
    simbolos += struct.pack("<IIIBBH", cadenas.index(nombre.encode()), direccion, n * 4, 0x12, 0, 1)

INICIO = 0x1000
o_sim = INICIO + len(texto) + (-len(texto) % 16)
o_cad = o_sim + len(simbolos)
o_nom = o_cad + len(cadenas)
o_sec = (o_nom + len(nombres) + 15) & ~15


def seccion(nombre, tipo, flags, direccion, posicion, tamano, enlace=0, info=0, alin=1, entrada=0):
    return struct.pack("<10I", nombres.index(nombre), tipo, flags, direccion, posicion, tamano, enlace, info, alin, entrada)


secciones = (
    bytes(40)
    + seccion(b".text", 1, 6, BASE, INICIO, len(texto), alin=16)
    + seccion(b".symtab", 2, 0, 0, o_sim, len(simbolos), 3, 1, 4, 16)
    + seccion(b".strtab", 3, 0, 0, o_cad, len(cadenas))
    + seccion(b".shstrtab", 3, 0, 0, o_nom, len(nombres))
)
cabecera = (
    b"\x7fELF\x01\x01\x01" + bytes(9)
    + struct.pack("<HHIIIIIHHHHHH", 2, 8, 1, BASE, 52, o_sec, 0x20924001, 52, 32, 1, 40, 5, 4)
    + struct.pack("<8I", 1, INICIO, BASE, BASE, len(texto), len(texto), 5, 0x1000)
)
elf = bytearray(o_sec + len(secciones))
for posicion, datos in ((0, cabecera), (INICIO, texto), (o_sim, simbolos), (o_cad, cadenas), (o_nom, nombres), (o_sec, secciones)):
    elf[posicion:posicion + len(datos)] = datos

destino = Path(__file__).resolve().parent.parent / "game" / "PRUEBA.ELF"
destino.parent.mkdir(exist_ok=True)
destino.write_bytes(elf)
print(f"Creado {destino} ({len(elf)} bytes)")
