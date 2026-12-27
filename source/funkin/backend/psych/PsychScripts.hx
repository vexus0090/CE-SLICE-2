package funkin.backend.psych;

import funkin.game.PlayState;

using StringTools;

/** Carga los .lua del mod dentro de PlayState (solo en mods de Psych). */
class PsychScripts {
	public static function attach(game:PlayState) {
		#if MOD_SUPPORT
		if (!PsychFolderLibrary.anyLoaded) return;
		#if PSYCH_LUA
		Logs.warn("[Psych] attach: inicio");
		PsychLuaScript.all = [];
		PsychLuaAPI.clear();
		PsychProps.reset();
		PsychProps.bindGame();

		var song = PlayState.SONG.meta.name;
		var paths:Array<String> = [];
		var used:Map<String, Bool> = [];
		try {
			for (e in PlayState.SONG.events) {
				used.set(e.name.toLowerCase(), true);
				if (e.name == "Psych Event" && e.params != null && e.params[0] != null)
					used.set(Std.string(e.params[0]).toLowerCase(), true);
			}
		} catch (e) {}
		for (folder in ["scripts", 'data/$song', "custom_events"])
			for (f in Paths.getFolderContent(folder, true))
				if (f.toLowerCase().endsWith(".lua")) {
					var base = f.substr(f.lastIndexOf("/") + 1);
					base = base.substr(0, base.length - 4).toLowerCase();
					if (folder != "custom_events" || used.exists(base)) paths.push(f);
				}
		paths.push(Paths.file('stages/${PlayState.SONG.stage}.lua'));
		for (type in PlayState.SONG.noteTypes) paths.push(Paths.file('custom_notetypes/$type.lua'));

		for (p in paths) {
			var full = p.startsWith("assets/") ? p : Paths.file(p);
			if (!openfl.utils.Assets.exists(full)) continue;
			// reescribe a mano la matriz/zoom de las camaras (internos de Psych): aqui rompe el zoom del HUD
			if (full.toLowerCase().indexOf("zcamerafix") >= 0 || full.indexOf("Application Icon") >= 0 || full.toLowerCase().indexOf("childs-play/shadow.lua") >= 0) { Logs.warn("[Psych] omitido: " + full); continue; }
			Logs.warn("[Psych] cargando lua: " + full);
			PsychProps.active = true;
			var s = new PsychLuaScript(full);
			game.scripts.add(s);
		}
		Logs.warn("[Psych] attach: " + paths.length + " rutas");
		game.scripts.add(new PsychBuiltinEvents());
		PsychProps.warmShaders();
		#else
		Logs.warn("[Psych] compilado sin PSYCH_LUA: los .lua no se ejecutan");
		#end
		#end
	}
}
