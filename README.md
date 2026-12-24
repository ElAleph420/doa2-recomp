# doa2-recomp

Port nativo para Windows de **Dead or Alive 2 (PlayStation 2)** mediante recompilación estática con [PS2Recomp](https://github.com/ran-j/PS2Recomp).

> **Estado: se puede entrar en un combate del modo Historia y golpear al rival, con personajes y escenario bien dibujados. Ya se ha compilado y arrancado en un PC con Windows 11, con sonido; los combates van a 60 imágenes por segundo. El guardado y los dos jugadores funcionan. Faltan por comprobar los mandos físicos y el resto de modos.**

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
- [x] Compilación completa con el runtime (Linux)
- [x] Compilación del runtime y de código de prueba con Visual Studio 2022
- [x] Juego completo compilado y arrancado en Windows, con sonido
- [x] 60 imágenes por segundo en combate
- [x] Arranque y primeras pantallas
- [x] Teclado, título y menú principal
- [x] Entrar en un combate
- [x] Personajes sin deformaciones
- [x] Guardar y cargar la partida
- [x] Sticks y dos jugadores
- [ ] Mandos físicos y vibración
- [ ] Un combate local completo
- [ ] Juego original completo
- [ ] Modo 1440p
- [ ] Online

## Compilar y jugar en Windows

Necesitas Windows 10 u 11 de 64 bits, un procesador con AVX2, Git, unos 8 GB libres y Visual Studio 2022 con «Desarrollo para el escritorio con C++».

1. Copia el contenido de tu disco PAL (`SCES_500.03`, `ROM_00.BIN` y `MODULES`) en una carpeta `Extraido`, junto a la de este repositorio.
2. Abre `COMPILAR.bat`. Descarga PS2Recomp, traduce el juego a C++ en tu PC y lo compila. Si el juego está en otra carpeta: `COMPILAR.bat -Juego "C:\ruta\Extraido"`.
3. Abre `JUGAR.bat`. El registro queda en `registros\ultimo.log`. Las partidas se guardan en `mc0`, dentro de la carpeta del juego.

| PS2 | Teclado |
|---|---|
| Cruceta | Flechas |
| Stick izquierdo | W A S D |
| Cuadrado, equis, círculo, triángulo | Z, X, C, V |
| L1, R1, L2, R2 | Q, E, 1, 3 |
| Start, Select | Intro, Mayús derecha |

**Mandos.** Sirven los de Xbox y los demás que Windows reconozca como mando de juego. El primero es el jugador 1 y el segundo, el jugador 2; se pueden conectar con el juego abierto. El stick izquierdo mueve al personaje en combate, pero los menús solo responden a la cruceta. La vibración viene apagada: se activa en OPTIONS > CONTROLLER SETTING, y solo funciona con mandos compatibles con XInput (los de Xbox).

**Guardar.** OPTIONS > MEMORY CARD (PS2) > SAVE DATA, y Start dos veces. Con AUTO SAVE activado (viene así) también guarda al volver al título, no al cerrar la ventana. La partida se carga sola al abrir el juego.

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
- **Indicadores MAC de la VU0:** el EE los lee para descartar caras ocultas (por ejemplo, la capa interior del pelo).
- **Temporizadores antiguos del IOP** (`SetTimerMode` con manejador propio): sin ellos no sonaba ningún efecto.
- **Mandos** (`ps2_pad.cpp`): el teclado y el primer mando solo llegan al jugador 1; el segundo mando es el jugador 2. Los dispositivos que no son mandos de juego no ocupan sitio. El mando emulado arranca en modo analógico, porque en el digital el juego descarta los sticks, y las órdenes de vibración llegan a XInput. El mando se consulta cuando el juego lo lee, no una vez por imagen, para no añadir retraso. Además, el bucle del juego lee los mandos después de esperar al refresco y no antes (`game_overrides.cpp`), así que cada imagen usa una lectura más reciente.
- **50 y 60 Hz:** el refresco sigue al modo de vídeo que pide el juego (`GsSetCrt`): 50 por segundo en PAL y 60 en NTSC. Antes iba siempre a 60 y, como el juego europeo compensa los 50 Hz avanzando un 20 % más por imagen, todo iba un 20 % más rápido de lo debido. El juego arranca ahora en 60 Hz, y su pregunta inicial (TV SETTINGS) sale con 60 Hz marcado; se puede elegir 50 ahí o en OPTIONS (`game_overrides.cpp`).
- **Pruebas sin manos:** `PS2X_PAD_SCRIPT=archivo` maneja el juego con órdenes de texto (`press`, `release`, `stick`, `wait`, `shot`, `port`, `quit`). `PS2X_PAD_LOG=1` y `PS2X_MC_LOG=1` anotan la vibración y la tarjeta de memoria.
- **Cola de dibujo por lotes:** los triángulos se entregan al hilo de dibujo en grupos.
- **Dibujado en la tarjeta gráfica** (`gs_gpu_raster.cpp`, `gs_gpu_shaders.h`): la memoria de vídeo de la PS2 vive en la tarjeta y un programa de cálculo de OpenGL 4.5 hace las mismas operaciones, píxel a píxel, que el dibujado por procesador, con el que se compara. Si la tarjeta no puede, o con `PS2X_GS_GPU=0`, dibuja el procesador.
- **VU1 en su propio hilo** (`ps2_graphics_stream.cpp`): lo que el juego envía a VIF1 y al GIF se procesa en otro núcleo, en orden, y el procesador emulado solo espera cuando lee un resultado. `PS2X_VU_THREAD=0` lo desactiva.
- **Traductor de VU1 a código x86-64** (`ps2_vu_jit.cpp`, con [Xbyak](https://github.com/herumi/xbyak)): unas 50 veces más rápido que el intérprete y comprobado contra él. `PS2X_VU_JIT=0` lo desactiva.
- **Dibujo con AVX2:** cobertura, texturas, color y mezcla de 8 en 8 píxeles.
- **Texturas a distancia:** niveles de detalle (mipmaps) elegidos por profundidad y mezclados como en la GS.
- **Recorte de polígonos:** `VCLIP` del coprocesador devolvía los bits cambiados y estropeaba suelos, cielos y muros cercanos a la cámara. Revisadas las 597 instrucciones de COP2 distintas que usa el juego.
- **Bloqueo en El Koku An:** faltaba un punto de entrada cuando una función queda cortada justo tras un salto.
- **Cobertura exacta:** triángulos y sprites se calculan en dieciseisavos de píxel, como la GS. Antes se perdía media línea y la barra de vida tapaba los nombres.
- **Vídeo entrelazado:** los dos campos se unen para mostrar las 448 líneas; donde hay movimiento se interpola. Imagen en 4:3.

En la configuración se usan además las funciones gráficas originales del disco (`sceGs*`) y se declaran 25 funciones que el juego solo alcanza mediante punteros.

## Licencia

GPL-3.0. Consulta [LICENSE](LICENSE). La licencia no concede ningún derecho sobre el juego ni sus contenidos.
