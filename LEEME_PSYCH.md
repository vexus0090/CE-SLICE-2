# Mods de Psych Engine en CE-SLICE (primera version, SIN compilar ni probar)

## Instalar
1. `haxelib git linc_luajit https://github.com/superpowers04/linc_luajit`
   - En GitHub Actions: agrega esa linea donde tu workflow instala las librerias.
2. Copia `source/` y `project.xml` encima de tu proyecto.
3. Pon la carpeta del mod en `mods/` (descomprimida; los .zip de Psych no estan soportados) con `songs/` incluida.

Si linc_luajit te da problemas, borra `<define name="PSYCH_LUA" />` de project.xml:
el juego compila sin Lua (cargan charts, personajes y stages).

## Archivos
Nuevos: `source/funkin/backend/psych/**`
Compartidos (ojo si otro parche tambien los toca):
- ModsFolder.hx: detecta mods de Psych
- PlayState.hx: 1 linea, PsychScripts.attach
- Character.hx: 1 linea, voltea como Psych
- project.xml: linc_luajit

## Que falta
- Videos (MP4Handler) del mod.
- Stage: los sprites que arma el .lua quedan por capas aproximadas.
- Note splashes / hold covers de Psych (grpNoteSplashes).
- timeBar, keyPressed, listeners de teclado, callbacks poco comunes.
- Menu Freeplay/colores de week de Psych.
- Personajes con atlas de Adobe Animate.

## Android: LuaJIT y punteros etiquetados
LuaJIT de 64 bits se cae en Android 11+ si el sistema etiqueta los punteros del heap.
project.xml agrega `android:allowNativeHeapPointerTagging="false"` al <application>.

## Android: Lua 5.1 clasico en vez de LuaJIT
El motor de LuaJIT (ensamblador) se cae en el celular al compilar cualquier codigo Lua. En Android, la macro
`PsychLuaFix` cambia durante la compilacion la libreria de linc_luajit por Lua 5.1 compilado desde el codigo fuente
(`building/lua51`, C puro, licencia MIT). El codigo de Haxe es el mismo. En el log de Haxe debe salir
"[PsychLuaFix] Lua 5.1 incluido en ...". Los mods no pueden usar la libreria `jit` ni `ffi` (casi ninguno lo hace).

## Compatibilidad con varias versiones de Psych (0.6.3 / 0.7.x / 1.0.x)
- Variables que los mods consultan: `shadersEnabled`, `lowQuality`, `flashingLights`, `version`, etc.
- Camara: `isCameraOnForcedPos` y escribir `camFollow.x/y` bloquean el movimiento automatico de Codename hasta el siguiente cambio de seccion (como Psych).
- `unspawnNotes.length` devuelve el total de notas del chart; `texture` puesto sobre `unspawnNotes` se aplica como skin global y `onSpawnNote` se llama por cada nota creada.
- Funciones agregadas: addLuaScript, runHaxeFunction, luaSpriteExists, getMidpointX/Y, characterPlayAnim, soundFadeOut/In, screenCenter, callMethod, callMethodFromClass, precacheSound.
- Videos de inicio/fin (Psych 1.0): `startVideo(file, canSkip, forMidSong, loop, playOnLoad)`; el video queda como `videoCutscene`. Si `onStartCountdown`/`onEndSong` devuelven Function_Stop, al terminar el video (o con Atras/Esc) se vuelve a llamar a startCountdown()/endSong() como en Psych. `startCountdown()` ahora arranca de verdad la cuenta.
- Los scripts `.hx` sueltos de Psych 1.0 (p. ej. menus de pausa con CustomSubstate) NO se cargan: se usa la pausa de Codename.
- Mas funciones: addHealth, getShaderFloat, stringSplit/StartsWith/EndsWith/Trim, setGraphicSize, updateHitbox, getMouseX/Y, mousePressed/Clicked/Released, keyJustPressed/keyPressed/keyReleased; callback onSectionHit; cameraSetTarget ahora mantiene la camara.
