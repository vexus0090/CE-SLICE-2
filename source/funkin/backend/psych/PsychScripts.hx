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
			if (full.toLowerCase().indexOf("zcamerafix") >= 0 || full.indexOf("Application Icon") >= 0 || full.toLowerCase().indexOf("childs-play/shadow.lua") >= 0 || full.indexOf("opponentGlitchNote.lua") >= 0) { Logs.warn("[Psych] omitido: " + full); continue; }
			Logs.warn("[Psych] cargando lua: " + full);
			PsychProps.active = true;
			var s = new PsychLuaScript(full);
			game.scripts.add(s);
		}
		// scripts de HScript (.hx) de Psych: se cargan con el sistema de scripts de Codename y se traducen los nombres de las funciones
		var hxNames:Map<String, String> = [
			"onCreate" => "create", "onCreatePost" => "postCreate", "onUpdate" => "update", "onUpdatePost" => "postUpdate",
			"onBeatHit" => "beatHit", "onStepHit" => "stepHit", "onSectionHit" => "measureHit", "onDestroy" => "destroy"
		];
		for (folder in ["scripts", 'data/$song'])
			for (f in Paths.getFolderContent(folder, true)) {
				if (!f.toLowerCase().endsWith(".hx")) continue;
				var low = f.toLowerCase();
				if (low.indexOf("fpscounter") >= 0) { Logs.warn("[Psych] omitido: " + f); continue; }
				try {
					var full = f.startsWith("assets/") ? f : Paths.file(f);
					if (!openfl.utils.Assets.exists(full)) continue;
					var code = openfl.utils.Assets.getText(full);
					if (code == null) continue;
					code = code.split("curSection").join("curMeasure");
					code = ~/^\s*import\s+(backend|psychlua|states|objects|shaders|options)\.[^;]*;/gm.replace(code, "");
					var hs = funkin.backend.scripting.Script.fromString(code, full);
					game.scripts.add(hs);
					hs.set("game", game);
					hs.load();
					for (pn in hxNames.keys()) {
						var fn:Dynamic = hs.get(pn);
						if (fn != null) hs.set(hxNames.get(pn), fn);
					}
					Logs.warn("[Psych] cargando hx: " + full);
				} catch (e) { Logs.warn("[Psych] error en hx " + f + ": " + e); }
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
