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

## LuaJIT nueva en Android
La libluajit de linc_luajit para Android ARM64 es muy vieja y hace crashear el celular en cuanto
ejecuta Lua. `building/luajit/libluajit-64.a` (LuaJIT 2.1.1720049189, la misma que usa FNF-PlusEngine en Android; MIT) la reemplaza
durante la compilacion (macro `PsychLuaFix`). En el log de Haxe debe salir "[PsychLuaFix] libluajit de Android reemplazada".
