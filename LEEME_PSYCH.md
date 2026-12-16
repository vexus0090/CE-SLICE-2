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
