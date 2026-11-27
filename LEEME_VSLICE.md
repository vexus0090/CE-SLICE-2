# Compatibilidad con mods FNF V-Slice para Codename Engine (Mobile)

Copia la carpeta `source/` de este zip encima de la de tu proyecto (reemplaza archivos) y compila normal.
Mete el mod V-Slice (carpeta o .zip) en `mods/` como cualquier mod de Codename.

## Que hace
- Detecta mods V-Slice (`_polymod_meta.json` o `data/songs|levels|characters|stages` con json) y los carga "virtualmente".
- .zip de V-Slice: se extraen a `./.vslice_cache/<mod>/src` (solo si cambia el zip).
- Convierte al vuelo (a `./.vslice_cache/<mod>/gen`): chart+metadata (con tu VSliceParser), personajes json->xml, stages json->xml, levels->weeks.
- Renombra rutas: `shared/`, `weekN/`, `songs/<id>/Inst|Voices*.ogg` -> `songs/<id>/song/`, `icons/icon-x` -> `icons/x`.
- Scripts `.hxc`: se cargan como scripts de Codename. Clases base disponibles: Module, SongEvent (+SongEventData), NoteKind, Stage, ScriptEvent, PlayState.instance, Conductor.instance, FunkinSprite, Paths.
- Eventos de chart V-Slice desconocidos pasan como evento "VSlice Event" y llaman `handleEvent` del SongEvent con ese id.

## Archivos
Nuevos: `source/funkin/backend/vslice/**`
Modificados: StoryMenuState.hx (oculta weeks solo-freeplay), ModsFolder.hx, VSliceParser.hx (eventos custom), HScript.hx (imports V-Slice), Script.hx (extension hxc), Character.hx (camara V-Slice), Stage.hx (posicion por los pies), PlayState.hx (1 linea: VSliceScript.attach).

## Estado / limites (importante)
- Verificado: compila (typecheck con Haxe 4.3.7 contra tu codigo, sin errores nuevos) y los conversores json->xml probados con bf/dad/mainStage/week1 reales de V-Slice.
- NO probado en ejecucion (no pude correr el juego aqui). Esperen ajustes en: posiciones por los pies, camara, offsets con escala, animate atlas.
- La API V-Slice emulada es un subconjunto. Si un .hxc usa algo no cubierto (Save, Preferences, FunkinSound, shaders propios, UI states, NoteStyles, dialogos...) dara error en consola y se salta.
- Pendiente: notestyles, freeplay/menus V-Slice, `data/players`, stages con scripts que construyen props por codigo, personajes `ScriptedCharacter`, characters multianimateatlas.
