package funkin.backend.vslice;

import funkin.backend.scripting.HScript;
import funkin.backend.scripting.Script;
import funkin.backend.scripting.events.CancellableEvent;
import funkin.backend.vslice.api.*;
import funkin.backend.vslice.api.VSPlayState;
import funkin.backend.vslice.api.VSMisc;
import funkin.backend.vslice.api.VSPlayState.VSStage;
import funkin.backend.vslice.api.SongEvent.SongEventData;
import funkin.game.PlayState;
import haxe.Json;
import hscript.CustomClassHandler;
import hscript.IHScriptCustomClassBehaviour;

using StringTools;

/**
 * Runtime of V-Slice `.hxc` scripts. It's added to PlayState's script pack and translates Codename's script callbacks
 * into V-Slice handler calls on every `Module`, `Stage`, `SongEvent` and `NoteKind` found in the loaded mods.
 */
class VSliceScript extends Script {
	var modules:Array<Dynamic> = [];
	var stages:Array<Dynamic> = [];
	var songEvents:Map<String, Dynamic> = [];
	var noteKinds:Map<String, Dynamic> = [];
	var files:Array<HScript> = [];
	var loaded:Bool = false;

	/**
	 * Adds the V-Slice runtime to a PlayState if any mod has `.hxc` scripts.
	 */
	public static function attach(state:PlayState):Void {
		VSliceReport.reset();
		var mod = funkin.backend.assets.ModsFolder.currentModFolder;
		if (mod != null && VSliceMod.isVSliceFolder(funkin.backend.assets.ModsFolder.modsPath + mod)) {
			funkin.backend.system.FunkinRatioScaleMode.forceVSlice = true;
			funkin.backend.system.FunkinRatioScaleMode.refreshQuiet();
		}
		try VSNoteSkinScript.attach(state) catch (e:Dynamic) {}
		var paths:Array<String> = [];
		collect("scripts", paths);
		if (paths.length == 0) return;

		Preferences.sync(state);
		Logs.trace('[V-Slice] downscroll=' + Preferences.downscroll + ' (Options=' + funkin.options.Options.downscroll + ')', VERBOSE);
		var s = new VSliceScript("assets/scripts/__vslice_runtime__.hx");
		s.loadScripts(paths);
		ModuleHandler.modules = s.modules;
		state.scripts.add(s);
	}

	static function collect(dir:String, out:Array<String>) {
		for (f in Paths.getFolderContent(dir, false))
			if (f.toLowerCase().endsWith(".hxc")) out.push('assets/$dir/$f');
		for (d in Paths.getFolderDirectories(dir, false))
			collect('$dir/$d', out);
	}

	function loadScripts(paths:Array<String>) {
		var variant = PlayState.variation == null ? "" : PlayState.variation.toLowerCase();
		var lower = [for (p in paths) p.toLowerCase()];
		for (p in paths) {
			var low = p.toLowerCase();
			if (low.indexOf("/songs/") >= 0) {
				var stem = low.substr(0, low.length - 4);
				var slash = stem.lastIndexOf("/");
				var dash = stem.lastIndexOf("-");
				// "cancion-pico.hxc" junto a "cancion.hxc" es el script de la variacion "pico"
				if (dash > slash && lower.indexOf(stem.substr(0, dash) + ".hxc") >= 0 && stem.substr(dash + 1) != variant) continue;
				if (variant != "" && lower.indexOf('$stem-$variant.hxc') >= 0) continue;
			}
			var script = new HScript(p);
			files.push(script);
			script.load();
			for (name => handler in script.interp.customClasses) {
				var kind = baseKind(handler, script);
				if (kind == null) continue;
				var inst:Dynamic = null;
				try inst = handler.hnew([]) catch (e) {
					VSliceReport.error(p, 'no se pudo crear $name: ' + Std.string(e));
					Logs.error('[V-Slice] Could not create "$name" (${p}): ${Std.string(e)}');
					continue;
				}
				switch (kind) {
					case "Module": modules.push(inst);
					case "Stage": stages.push(inst);
					case "SongEvent": songEvents.set(Std.string(fieldOf(inst, "id")), inst);
					case "NoteKind": noteKinds.set(Std.string(fieldOf(inst, "noteKind")), inst);
				}
			}
		}
		modules.sort((a, b) -> Std.int(fieldOf(a, "priority")) - Std.int(fieldOf(b, "priority")));
		for (m in modules) Logs.trace('[V-Slice] modulo "${fieldOf(m, "moduleId")}" songId=${fieldOf(m, "songId")}', VERBOSE);
		Logs.trace('[V-Slice] Loaded ${files.length} script(s): ${modules.length} module(s), ${stages.length} stage(s), ${Lambda.count(songEvents)} song event(s), ${Lambda.count(noteKinds)} note kind(s).', VERBOSE);
	}

	/** Which V-Slice base class (Module/Stage/SongEvent/NoteKind) a script class derives from, following script-to-script inheritance. */
	function baseKind(handler:CustomClassHandler, script:HScript):Null<String> {
		var ext = handler.extend;
		var guard = 0;
		while (ext != null && guard++ < 16) {
			var short = ext.substr(ext.lastIndexOf(".") + 1);
			if (short == "Module" || short == "Song" || short == "Stage" || short == "VSStage" || short == "SongEvent" || short == "NoteKind" || short == "SparrowCharacter" || short == "MultiSparrowCharacter" || short == "PackerCharacter" || short == "AnimateAtlasCharacter")
				return short == "VSStage" ? "Stage" : (short == "Song" || short.indexOf("Character") != -1 ? "Module" : short);
			var parent = script.interp.customClasses.get(short);
			ext = parent == null ? null : parent.extend;
		}
		return null;
	}

	static function fieldOf(o:Dynamic, field:String):Dynamic {
		try {
			if (o is IHScriptCustomClassBehaviour) return cast(o, IHScriptCustomClassBehaviour).hget(field);
		} catch (e) {}
		return Reflect.getProperty(o, field);
	}

	static var __seen:Map<String, Bool> = [];

	static function invoke(o:Dynamic, name:String, args:Array<Dynamic>):Void {
		try {
			var f:Dynamic = null;
			if (o is IHScriptCustomClassBehaviour) f = cast(o, IHScriptCustomClassBehaviour).hget(name);
			if (!Reflect.isFunction(f)) f = Reflect.field(o, name);
			if (Reflect.isFunction(f)) {
				var key = Std.string(fieldOf(o, "moduleId")) + "." + name;
				if (!__seen.exists(key)) {
					__seen.set(key, true);
					Logs.trace('[V-Slice] primera llamada: $key', VERBOSE);
				}
				Reflect.callMethod(o, f, args);
			}
		} catch (e) {
			var __m = Std.string(e);
			if (__m.indexOf("does not exist in custom class") >= 0) return; // el script no define ese evento: normal
			VSliceReport.error(Std.string(fieldOf(o, "moduleId")) + "." + name, __m);
			Logs.error('[V-Slice] Error in $name: $__m');
		}
	}

	function songMatches(m:Dynamic):Bool {
		var sid:Dynamic = fieldOf(m, "songId");
		if (sid == null) return true;
		var ps = PlayState.instance;
		if (ps == null) return true;
		var want = slug(Std.string(sid));
		var ok = want == slug(ps.curSongID) || want == slug(ps.curSong);
		if (!ok && PlayState.SONG != null && PlayState.SONG.meta != null) {
			var sm = PlayState.SONG.meta;
			ok = (sm.name != null && want == slug(sm.name)) || (sm.displayName != null && want == slug(sm.displayName));
		}
		if (!ok) {
			// una sola vez por modulo: esto se llama en cada evento y llenaba el log (decenas de miles de lineas)
			var key = Std.string(fieldOf(m, "moduleId")) + "|" + Std.string(sid);
			if (!__omitLogged.exists(key)) {
				__omitLogged.set(key, true);
				Logs.trace('[V-Slice] modulo "${fieldOf(m, "moduleId")}" omitido: songId="$sid", cancion actual="${ps.curSongID}"', VERBOSE);
			}
		}
		return ok;
	}

	static function slug(s:String):String
		return s == null ? "" : s.toLowerCase().replace(" ", "-").replace("_", "-");

	function stageActive(stage:Dynamic):Bool {
		var id = fieldOf(stage, "stageId");
		return id == null || PlayState.SONG == null || slug(Std.string(id)) == slug(Std.string(PlayState.SONG.stage));
	}

	/** Calls a handler on every module and the stage scripts of the current stage. */
	function broadcast(handler:String, e:ScriptEvent) {
		for (m in modules) if (fieldOf(m, "active") != false && songMatches(m)) invoke(m, handler, [e]);
		for (s in stages) if (stageActive(s)) invoke(s, handler, [e]);
	}

	static var __omitLogged:Map<String, Bool> = [];

	/** diagnostico: donde queda cada personaje y hacia donde mira la camara */
	function logCameras() {
		try {
			var ps = PlayState.instance;
			for (sl in ps.strumLines.members) for (c in sl.characters) {
				var cp = c.getCameraPosition();
				Logs.trace('[V-Slice] camara ${c.curCharacter}: x=${c.x} y=${c.y} atlas=${c.isAnimate} marco=${c.frame == null ? "?" : (c.frame.sourceSize.x + "x" + c.frame.sourceSize.y)} escala=${c.scale.x} cam=(${cp.x}, ${cp.y}) camOffset=(${c.cameraOffset.x}, ${c.cameraOffset.y})', VERBOSE);
			}
		} catch (e) {}
	}

	function noteOf(codenameNote:Dynamic):Dynamic {
		if (codenameNote == null) return null;
		return new VSNoteProxy(cast codenameNote);
	}

	function noteEvent(type:String, e:Dynamic):ScriptEvent {
		var ev = new ScriptEvent(type);
		ev.raw = e;
		ev.note = noteOf(Reflect.field(e, "note"));
		return ev;
	}

	function finish(ev:ScriptEvent, original:Dynamic) {
		if (ev.eventCanceled && original is CancellableEvent) cast(original, CancellableEvent).cancel();
	}

	function dispatchNote(handler:String, type:String, e:Dynamic) {
		// V-Slice solo avisa de la cabeza de la nota; Codename tambien avisa de cada trozo del sustain
		var cn:Dynamic = e == null ? null : Reflect.field(e, "note");
		if (cn != null && Reflect.field(cn, "isSustainNote") == true) return;
		var ev = noteEvent(type, e);
		// los scripts de personaje de V-Slice pueden anular el canto sin llamar a `super.onNoteHit` (p. ej. notas "GF Sing"): se detecta aqui
		var charFlag:String = handler == "onNoteHit" ? "noteHitSuper" : (handler == "onNoteMiss" ? "noteMissSuper" : null);
		var charMods:Array<Dynamic> = [];
		if (charFlag != null) {
			for (m in modules) {
				if (fieldOf(m, "characterId") == null || fieldOf(m, "active") == false || !songMatches(m)) continue;
				try { cast(m, IHScriptCustomClassBehaviour).hset(charFlag, false); charMods.push(m); } catch (ex) {}
			}
		}
		broadcast(handler, ev);
		if (charMods.length > 0) {
			try {
				var skip:Array<String> = [];
				for (m in charMods) if (fieldOf(m, charFlag) == false) skip.push(Std.string(fieldOf(m, "characterId")));
				var chars:Array<Dynamic> = skip.length == 0 ? null : Reflect.getProperty(e, "characters");
				if (chars != null) {
					// la lista de la strumline se comparte: se asigna una copia sin esos personajes
					var keep:Array<Dynamic> = [for (c in chars) if (skip.indexOf(Std.string(Reflect.getProperty(c, "curCharacter"))) < 0) c];
					if (keep.length != chars.length) Reflect.setProperty(e, "characters", keep);
				}
			} catch (ex) {}
		}
		var kind:String = ev.note == null ? null : ev.note.kind;
		if (kind != null && noteKinds.exists(kind)) invoke(noteKinds.get(kind), handler, [ev]);
		finish(ev, e);
	}

	override function onCall(func:String, parameters:Array<Dynamic>):Dynamic {
		var arg:Dynamic = parameters != null && parameters.length > 0 ? parameters[0] : null;
		switch (func) {
			case "create":
				__seen = [];
				VSHighscore.reset();
				VSStage.active = null;
				for (st in stages) if (stageActive(st)) { VSStage.active = cast st; break; }
				broadcast("onCreate", new ScriptEvent("CREATE"));
			case "postCreate":
				VSHudFix.apply();
				preloadChanges();
				buildStages();
				var sle = new ScriptEvent("SONG_LOADED");
				try {
					for (ev in PlayState.SONG.events) {
						var ek:String = ev.name;
						var ev_v:Dynamic = ev.params;
						// los eventos de V-Slice viajan como "VSlice Event" [tipo, json]: los scripts esperan el tipo real y el valor ya leido
						if (ev.name == "VSlice Event" && ev.params != null && ev.params.length >= 2) {
							ek = Std.string(ev.params[0]);
							try ev_v = Json.parse(Std.string(ev.params[1])) catch (e:Dynamic) ev_v = {};
						}
						sle.events.push({eventKind: ek, time: ev.time, value: ev_v});
					}
				} catch (e:Dynamic) {}
				broadcast("onSongLoaded", sle);
			case "destroy":
				broadcast("onDestroy", new ScriptEvent("DESTROY"));
			case "postUpdate":
				checkStuck(arg);
				dropDeadCameras();
				// V-Slice lanza UPDATE al final de PlayState.update: los HUDs personalizados reposicionan los iconos aqui
				var ev = new ScriptEvent("UPDATE");
				ev.elapsed = arg;
				broadcast("onUpdate", ev);
			case "stepHit":
				var ev = new ScriptEvent("SONG_STEP_HIT");
				ev.step = arg;
				ev.beat = funkin.backend.system.Conductor.curBeat;
				if (arg == 632 || arg == 639) Logs.trace('[V-Slice] stepHit $arg -> ${modules.length} modulo(s)', VERBOSE);
				broadcast("onStepHit", ev);
			case "beatHit":
				VSHudFix.raiseIcons();
				var ev = new ScriptEvent("SONG_BEAT_HIT");
				ev.beat = arg;
				ev.step = funkin.backend.system.Conductor.curStep;
				broadcast("onBeatHit", ev);
			case "onSongStart":
				Logs.trace('[V-Slice] onSongStart: ${modules.length} modulo(s), cancion "${PlayState.instance.curSongID}"', VERBOSE);
				broadcast("onSongStart", new ScriptEvent("SONG_START"));
				VSHudFix.raiseIcons();
			case "onSongEnd":
				var ev = new ScriptEvent("SONG_END");
				broadcast("onSongEnd", ev);
				finish(ev, arg);
			case "onStartCountdown":
				logCameras();
				var cev = new ScriptEvent("COUNTDOWN_START");
				broadcast("onCountdownStart", cev);
				finish(cev, arg); // los .hxc pueden cancelar la cuenta (p. ej. para poner un video antes)
			case "onCountdown":
				var ev = new ScriptEvent("COUNTDOWN_STEP");
				ev.raw = arg;
				broadcast("onCountdownStep", ev);
			case "onGamePause":
				broadcast("onPause", new ScriptEvent("PAUSE"));
			case "onFocus":
				broadcast("onFocusGained", new ScriptEvent("FOCUS_GAINED"));
			case "onFocusLost":
				broadcast("onFocusLost", new ScriptEvent("FOCUS_LOST"));
			case "onGameOver":
				broadcast("onGameOver", new ScriptEvent("GAME_OVER"));
			case "onPlayerHit" | "onDadHit":
				if (func == "onPlayerHit" && arg != null && arg.note != null && !arg.note.isSustainNote) VSHighscore.hit(arg.rating);
				dispatchNote("onNoteHit", "NOTE_HIT", arg);
			case "onPlayerMiss":
				if (arg != null && (arg.note == null || !arg.note.isSustainNote)) VSHighscore.miss();
				dispatchNote("onNoteMiss", "NOTE_MISS", arg);
			case "onPostNoteCreation":
				// despues de que Codename puso el skin: asi los NoteKind pueden cambiar frames/animaciones sin que se las pisen
				dispatchNote("onNoteIncoming", "NOTE_INCOMING", arg);
			case "onEvent":
				var chartEvent:Dynamic = Reflect.field(arg, "event");
				if (chartEvent != null && chartEvent.name == "VSlice Event") {
					var params:Array<Dynamic> = chartEvent.params;
					var kind = Std.string(params[0]);
					var handler = songEvents.get(kind);
					if (kind == "VXchange_character" || kind == "ChangeCharacter") {
						// cambio de personaje nativo (los .hxc usan CharacterDataParser, que aqui no existe)
						try {
							var vv:Dynamic = Json.parse(Std.string(params[1]));
							changeCharacter(Std.string(Reflect.field(vv, "character")), Std.string(Reflect.field(vv, "newchar")),
								Std.parseFloat(Std.string(Reflect.field(vv, "offsetX"))), Std.parseFloat(Std.string(Reflect.field(vv, "offsetY"))),
								Reflect.field(vv, "flipX") == true);
							var cdata = new SongEventData(chartEvent.time, kind == "ChangeCharacter" ? "ChangeCharacter" : "ChangeCharacterEvent", vv); // el stage de Child's Play reacciona a "ChangeCharacter"
							var cev = new ScriptEvent("SONG_EVENT");
							cev.data = cdata; cev.eventData = cdata; cev.event = cdata;
							broadcast("onSongEvent", cev);
						} catch (e) Logs.error('[V-Slice] change character: ${Std.string(e)}');
					} else if (handler != null || VSliceEvents.native.contains(kind)) {
						var value:Dynamic = null;
						try value = Json.parse(Std.string(params[1])) catch (e) value = {};
						Logs.trace('[V-Slice] evento "$kind" (script=${handler != null})', VERBOSE);
						var data = new SongEventData(chartEvent.time, kind, value);
						var ev = new ScriptEvent("SONG_EVENT");
						ev.data = data;
						ev.eventData = data;
						ev.event = data;
						broadcast("onSongEvent", ev);
						if (kind == "BlackBarsEvent") try {
							var steps:Float = Std.parseFloat(Std.string(value.v2));
							VSBars.tween(Std.parseFloat(Std.string(value.v1)), steps * funkin.backend.system.Conductor.stepCrochet / 1000,
								Reflect.field(flixel.tweens.FlxEase, Std.string(value.v3) + Std.string(value.v4)));
						} catch (e:Dynamic) VSliceReport.error("BlackBarsEvent", Std.string(e));
						if (!VSliceEvents.handle(kind, data)) invoke(handler, "handleEvent", [data]);
					}
				}
		}
		return null;
	}

	/** Una camara destruida por un script pero aun en la lista cierra el juego al volver a la app. */
	static function dropDeadCameras() {
		var list = flixel.FlxG.cameras.list;
		var i = list.length;
		while (i-- > 0) if (list[i] == null || list[i].flashSprite == null) list.splice(i, 1);
	}

	var stuckTime:Float = 0;

	/** Si un script cancelo la cuenta regresiva y nadie la retoma, se arranca igual. */
	@:access(funkin.game.PlayState)
	function checkStuck(elapsed:Float) {
		var ps = PlayState.instance;
		if (ps == null || ps.startedCountdown || !ps._startCountdownCalled || ps.inCutscene || ps.subState != null
			|| (VSPlayState.instance != null && VSPlayState.instance.isInCutscene)) {
			stuckTime = 0;
			return;
		}
		stuckTime += elapsed;
		if (stuckTime < 5) return;
		stuckTime = 0;
		VSliceReport.error("cuenta regresiva", "un script la cancelo y no la retomo; se forzo el inicio");
		ps.startCountdown();
	}

	var preloaded:Map<String, funkin.game.Character> = [];

	/** Los stages de V-Slice arman sus props en `buildStage()`; aqui el stage ya viene hecho, asi que solo se llama para que el script ajuste props y personajes. */
	function buildStages() {
		var ps = PlayState.instance;
		for (s in stages) {
			var id = fieldOf(s, "stageId");
			var on = stageActive(s);
			Logs.trace('[V-Slice] stage script "$id" activo=$on (stage actual: ${PlayState.SONG == null ? "?" : PlayState.SONG.stage})', VERBOSE);
			if (!on) continue;
			invoke(s, "buildStage", []);
			var list:Array<Array<Dynamic>> = [[ps.boyfriend, "bf"], [ps.dad, "dad"], [ps.gf, "gf"]];
			for (pair in list) {
				if (pair[0] != null) invoke(s, "addCharacter", [pair[0], pair[1]]);
			}
		}
	}

	function findLine(slot:String):Int {
		var ps = PlayState.instance;
		var wanted = switch (slot.toLowerCase()) {
			case "gf" | "girlfriend": "girlfriend";
			case "dad" | "opponent": "dad";
			default: "boyfriend";
		}
		for (i in 0...ps.strumLines.members.length) {
			var sl = ps.strumLines.members[i];
			if (sl != null && sl.data != null && sl.data.position == wanted) return i;
		}
		return -1;
	}

	/** Crea de antemano los personajes de los cambios para que no haya tirones al cambiar. */
	function preloadChanges() {
		var ps = PlayState.instance;
		try {
			for (e in PlayState.SONG.events) {
				if (e.name != "VSlice Event") continue;
				var p:Array<Dynamic> = e.params;
				var kind = Std.string(p[0]);
				if (kind != "VXchange_character" && kind != "ChangeCharacter") continue;
				var vv:Dynamic = Json.parse(Std.string(p[1]));
				var name = Std.string(Reflect.field(vv, "newchar")).toLowerCase();
				var idx = findLine(Std.string(Reflect.field(vv, "character")));
				if (idx < 0 || !Assets.exists(Paths.xml('characters/$name'))) continue;
				var line = ps.strumLines.members[idx];
				var cur = line.characters.length > 0 ? line.characters[0] : null;
				if (cur != null && cur.curCharacter == name) continue;
				var key = name + "|" + idx;
				if (preloaded.exists(key)) continue;
				try funkin.game.Character.cacheCharacter(name) catch (e) {}
				var c = new funkin.game.Character(0, 0, name, line.data.type == 1);
				if (cur != null) {
					c.kill();
					var pool:Array<Dynamic> = ps.characterChangePool.get(name);
					if (pool == null) { pool = []; ps.characterChangePool.set(name, pool); }
					pool.push(c);
				}
				preloaded.set(key, c);
			}
		} catch (e) Logs.error('[V-Slice] preload: ${Std.string(e)}');
	}

	function changeCharacter(slot:String, name:String, ox:Float, oy:Float, flip:Bool) {
		var ps = PlayState.instance;
		if (ps == null || name == null || name == "null" || name == "") return;
		name = name.toLowerCase();
		var wanted = switch (slot.toLowerCase()) {
			case "gf" | "girlfriend": "girlfriend";
			case "dad" | "opponent": "dad";
			default: "boyfriend";
		}
		var idx = -1;
		for (i in 0...ps.strumLines.members.length) {
			var sl = ps.strumLines.members[i];
			if (sl != null && sl.data != null && sl.data.position == wanted) { idx = i; break; }
		}
		if (idx < 0) return;
		if (!Assets.exists(Paths.xml('characters/$name'))) {
			Logs.warn('[V-Slice] character "$name" not found, change skipped');
			return;
		}
		if (Math.isNaN(ox)) ox = 0;
		if (Math.isNaN(oy)) oy = 0;
		var line = ps.strumLines.members[idx];
		var newChar:funkin.game.Character = null;
		if (line.characters.length > 0 && line.characters[0] != null) {
			ps.executeEvent({name: "Character Change", time: funkin.backend.system.Conductor.songPosition, params: [idx, 0, name, false, ox, oy, false, false]});
			newChar = line.characters[0];
		} else {
			// la strumline estaba vacia (personaje "" en el metadata): se crea el personaje en la posicion del stage
			var pre = preloaded.get(name + "|" + idx);
			newChar = pre != null ? pre : new funkin.game.Character(0, 0, name, line.data.type == 1);
			var stagePos = ps.stage.getCharPos(newChar, wanted, true);
			if (stagePos != null) stagePos.prepareCharacter(newChar, 0);
			newChar.x += ox;
			newChar.y += oy;
			ps.add(newChar);
			line.characters.push(newChar);
		}
		if (flip && newChar != null) newChar.flipX = !newChar.flipX;
	}

	override function destroy() {
		VSStage.active = null;
		VSliceEvents.clear();
		dropDeadCameras();
		for (f in files) f.destroy();
		VSliceReport.save();
		super.destroy();
	}
}
