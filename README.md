# doa2-recomp

Port nativo para Windows de **Dead or Alive 2 (PlayStation 2)** mediante recompilación estática con [PS2Recomp](https://github.com/ran-j/PS2Recomp).

> **Estado: se puede entrar en un combate del modo Historia y golpear al rival, con personajes y escenario bien dibujados. Falta probarlo en Windows, comprobar el rendimiento, el sonido y el resto de modos.**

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
- [x] Compilación completa con el runtime (Linux; falta probar en Windows)
- [x] Arranque y primeras pantallas
- [x] Teclado, título y menú principal
- [x] Entrar en un combate
- [x] Personajes sin deformaciones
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

### Cambios en PS2Recomp

Aplica el parche sobre ese commit antes de compilar (cambia el recompilador y el runtime):

```
git apply ../doa2-recomp/patches/0001-ps2recomp-doa2.patch
```

- **Lecturas de disco:** el EE y el IOP comparten ahora las posiciones de los archivos. Sin esto, el driver de sonido no encontraba sus datos.
- **MFIFO:** búfer circular entre `fromSPR` y VIF1/GIF, que el juego usa para enviar los gráficos.
- **`sceCdGetReadPos`** en el IOP.
- **VIF0 y VU0:** ejecución de microprogramas desde VIF0 y todos los formatos de `UNPACK`. El juego los usa para mezclar la geometría de caras y cuerpos.
- **Instrucciones corregidas:** `vlqi`/`vsqi`/`vlqd`/`vsqd`/`vilwr`/`viswr` acceden a la memoria de la VU0, `vrsqrt` usa el numerador, y `cvt.w.s` trunca como en la PS2.
- **Vídeo entrelazado:** altura correcta del búfer e imagen en 4:3.

En la configuración se usan además las funciones gráficas originales del disco (`sceGs*`) y se declaran 25 funciones que el juego solo alcanza mediante punteros.

## Licencia

GPL-3.0. Consulta [LICENSE](LICENSE). La licencia no concede ningún derecho sobre el juego ni sus contenidos.
