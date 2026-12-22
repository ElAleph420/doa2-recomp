# doa2-recomp

Port nativo para Windows de **Dead or Alive 2 (PlayStation 2)** mediante recompilación estática con [PS2Recomp](https://github.com/ran-j/PS2Recomp).

> **Estado: análisis inicial. Todavía no es jugable.**

Este repositorio **no incluye ningún archivo del juego** ni el código C++ generado a partir de él. Necesitas tu propia copia. Proyecto sin relación con los titulares de los derechos del juego.

## Objetivos

1. Juego original completo, con su aspecto original a 60 Hz.
2. Modo mejorado: 1440p a 60 fps, 16:9, antialiasing y texturas HD opcionales.
3. Online 1 contra 1 con rollback.
4. Teclado y mandos de Xbox, PlayStation y Steam.

## Versiones del juego

| Versión | Ejecutable | Estado |
|---|---|---|
| PAL | `SCES_500.03` | En curso |
| NTSC-U | `SLUS_200.71` | Más adelante |

## Avance

- [x] Índice de los 1.655 archivos de `ROM_00.BIN`
- [x] Primera traducción del ejecutable a C++
- [ ] Compilación completa con el runtime
- [ ] Arranque y menús
- [ ] Un combate local completo
- [ ] Juego original completo
- [ ] Modo 1440p
- [ ] Online

## Uso (desarrollo)

Copia el contenido de tu disco en la carpeta `game/`. Git la ignora.

Ver o extraer los archivos del juego (Python 3.9 o posterior):

```
python tools/extract_rom.py game --list
python tools/extract_rom.py game --out extracted
```

Generar el C++ con `ps2_recomp`, desde la raíz del repositorio:

```
ps2_recomp config/sces_500.03.toml
```

Probado con PS2Recomp en el commit `d21b8ac6cdb50e76e9f5417619cc07d5b4b4dac9`.

## Licencia

GPL-3.0. Consulta [LICENSE](LICENSE). La licencia no concede ningún derecho sobre el juego ni sus contenidos.
