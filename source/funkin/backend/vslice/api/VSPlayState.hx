package funkin.backend.vslice.api;

import flixel.FlxCamera;
import flixel.FlxSprite;
import funkin.game.Character;
import funkin.game.PlayState;

/**
 * V-Slice `PlayState.instance` look-alike. Only forwards the commonly used members to Codename's PlayState.
 */
class VSPlayState {
	public static var instance(get, never):VSPlayState;
	static var __inst:VSPlayState;

	static function get_instance():VSPlayState {
		if (PlayState.instance == null) return null;
		if (__inst == null) __inst = new VSPlayState();
		return __inst;
	}

	public static var isInPracticeMode:Bool = false;
	public static var isInStoryMode(get, never):Bool;
	static function get_isInStoryMode():Bool return PlayState.isStoryMode;

	public function new() {}

	/** V-Slice: modo bot (autoplay). En Codename es el `cpu` de la strumline del jugador. */
	public var isBotPlayMode(get, set):Bool;
	function get_isBotPlayMode():Bool {
		try return PlayState.instance.playerStrums.cpu == true catch (e:Dynamic) {}
		return false;
	}
	function set_isBotPlayMode(v:Bool):Bool {
		try PlayState.instance.playerStrums.cpu = v catch (e:Dynamic) {}
		return v;
	}

	public var currentStage(get, never):Dynamic;
	var __stage:VSStage;
	var __stageRef:VSStageRef;
	function get_currentStage():Dynamic {
		var stage:Dynamic = VSStage.active;
		if (stage == null) {
			if (__stage == null) __stage = new VSStage(PlayState.SONG.stage);
			stage = __stage;
		}
		if (__stageRef == null || __stageRef.target != stage) __stageRef = new VSStageRef(stage);
		return __stageRef;
	}

	public var camGame(get, never):FlxCamera;
	public var camHUD(get, never):FlxCamera;
	public var camCutscene(get, never):FlxCamera;
	function get_camGame():FlxCamera return PlayState.instance.camGame;
	function get_camHUD():FlxCamera return PlayState.instance.camHUD;
	/** camara de arriba (V-Slice): se crea una sola vez por PlayState, transparente, por encima del HUD. */
	public var camOther(get, never):FlxCamera;
	static var __cut:FlxCamera;
	static var __cutOwner:PlayState;
	function get_camCutscene():FlxCamera {
		var ps = PlayState.instance;
		if (ps == null) return null;
		if (__cut == null || __cutOwner != ps) {
			__cut = new FlxCamera();
			__cut.bgColor = 0;
			flixel.FlxG.cameras.add(__cut, false);
			__cutOwner = ps;
		}
		return __cut;
	}
	function get_camOther():FlxCamera return get_camCutscene();

	/** Punto al que mira la camara (`camFollow` en Codename). */
	public var cameraFollowPoint(get, never):Dynamic;
	function get_cameraFollowPoint():Dynamic return PlayState.instance.camFollow;
	public var currentStep(get, never):Int;
	function get_currentStep():Int return funkin.backend.system.Conductor.curStep;
	public var isGamePaused(get, never):Bool;
	function get_isGamePaused():Bool return PlayState.instance.paused;
	/** En Codename no hay forma simple de bloquear el teclado: se guarda el valor para que los scripts no fallen. */
	public var disableKeys:Bool = false;
	public function refresh():Void VSHudFix.raiseIcons();
	public function startCountdown():Void PlayState.instance.startCountdown();

	public var health(get, set):Float;
	function get_health():Float return PlayState.instance.health;
	function set_health(v:Float):Float return PlayState.instance.health = v;

	public var songScore(get, set):Int;
	function get_songScore():Int return PlayState.instance.songScore;
	function set_songScore(v:Int):Int return PlayState.instance.songScore = v;

	public var iconP1(get, never):Dynamic;
	public var iconP2(get, never):Dynamic;
	function get_iconP1():Dynamic return PlayState.instance.iconP1;
	function get_iconP2():Dynamic return PlayState.instance.iconP2;

	// ---- HUD (Creisimix V2 y otros HUDs personalizados) ----
	public var healthBar(get, never):Dynamic;
	public var healthBarBG(get, never):Dynamic;
	/** `scoreText` de V-Slice = `scoreTxt` de Codename. */
	public var scoreText(get, never):Dynamic;
	public var members(get, never):Array<flixel.FlxBasic>;
	function get_healthBar():Dynamic return PlayState.instance.healthBar;
	function get_healthBarBG():Dynamic return PlayState.instance.healthBarBG;
	function get_scoreText():Dynamic return PlayState.instance.scoreTxt;
	function get_members():Array<flixel.FlxBasic> return PlayState.instance.members;

	public var cameraBopMultiplier:Float = 1.0;
	public var playbackRate(get, never):Float;
	function get_playbackRate():Float return 1.0;
	public var songEvents:Array<Dynamic> = [];

	public var isMinimalMode:Bool = false;
	public var isInCutscene:Bool = false;
	public var mayPauseGame:Bool = true;
	public function togglePauseButton(?visible:Bool):Void {}
	/** La cancion arranca sola al terminar la cuenta. */
	public function startSong():Void {}

	public function tweenCameraToPosition(?x:Float, ?y:Float, ?duration:Float, ?ease:Float->Float):Void {
		var ps = PlayState.instance;
		if (ps == null || ps.camFollow == null) return;
		flixel.tweens.FlxTween.cancelTweensOf(ps.camFollow);
		if (duration == null || duration <= 0.01) ps.camFollow.setPosition(x == null ? 0 : x, y == null ? 0 : y);
		else flixel.tweens.FlxTween.tween(ps.camFollow, {x: x == null ? 0 : x, y: y == null ? 0 : y}, duration, {ease: ease});
	}

	/** V-Slice suaviza la vida para la barra; aqui se usa el valor directo. */
	public var healthLerp(get, never):Float;
	function get_healthLerp():Float return PlayState.instance.health;

	public var currentCameraZoom(get, set):Float;
	function get_currentCameraZoom():Float return PlayState.instance.defaultCamZoom;
	function set_currentCameraZoom(v:Float):Float return PlayState.instance.defaultCamZoom = v;

	var zoomTween:flixel.tweens.FlxTween;

	public function tweenCameraZoom(?zoom:Float, ?duration:Float, ?direct:Bool, ?ease:Float->Float):Void {
		var ps = PlayState.instance;
		if (ps == null) return;
		var target:Float = zoom == null ? 1 : zoom;
		if (direct != true && ps.stage != null && ps.stage.stageXML != null) {
			var base = Std.parseFloat(ps.stage.stageXML.x.get("zoom"));
			if (!Math.isNaN(base)) target *= base;
		}
		if (zoomTween != null) zoomTween.cancel();
		if (duration == null || duration <= 0) ps.defaultCamZoom = target;
		else zoomTween = flixel.tweens.FlxTween.num(ps.defaultCamZoom, target, duration, {ease: ease}, function(v:Float) ps.defaultCamZoom = v);
	}
	public var isInCountdown:Bool = false;
	public var isChartingMode:Bool = false;
	public var cutscenePlayer:funkin.backend.vslice.api.VSCutscenes.VSCutscenePlayer = new funkin.backend.vslice.api.VSCutscenes.VSCutscenePlayer();

	public var startingSong(get, set):Bool;
	function get_startingSong():Bool return PlayState.instance.startingSong;
	function set_startingSong(v:Bool):Bool return PlayState.instance.startingSong = v;

	public function endSong(?skipTransition:Bool):Void PlayState.instance.endSong();

	/** Variacion de la cancion ("default", "pico", ...). */
	public var currentVariation:String = "default";

	/** Contenedor para `comboPopUps.offsets = [x, y]` (los stages de V-Slice lo ajustan). */
	public var comboPopUps:Dynamic = {offsets: [0.0, 0.0], cameras: null, noteStyle: null, memberAdded: {add: function(_:Dynamic) {}}};
	public var currentDifficulty(get, never):String;
	function get_currentDifficulty():String return PlayState.difficulty;

	public var currentSong(get, never):Dynamic;
	static var __loggedSong:Bool = false;
	function get_currentSong():Dynamic {
		if (!__loggedSong) { __loggedSong = true; Logs.trace('[V-Slice] currentSong.id = "${PlayState.instance.curSong}"', VERBOSE); }
		return {id: PlayState.instance.curSong, songName: PlayState.SONG.meta.displayName};
	}

	public var currentChart(get, never):Dynamic;
	function get_currentChart():Dynamic return {scrollSpeed: PlayState.SONG.scrollSpeed};

	public var playerStrumline(get, never):Dynamic;
	public var opponentStrumline(get, never):Dynamic;
	function get_playerStrumline():Dynamic return wrapStrumline(PlayState.instance.player);
	function get_opponentStrumline():Dynamic return wrapStrumline(PlayState.instance.cpu);

	/** Los scripts de V-Slice leen `strumline.strumlineNotes` / `notes`: se exponen las flechas de Codename con esos nombres. */
	static function wrapStrumline(sl:Dynamic):Dynamic {
		if (sl == null) return null;
		return new VSStrumline(cast sl);
	}

	/** Escape hatch to reach anything not mirrored here. */
	public var codename(get, never):PlayState;
	function get_codename():PlayState return PlayState.instance;

	public function add(o:flixel.FlxBasic):flixel.FlxBasic {
		var cams:Dynamic = Reflect.getProperty(o, "cameras");
		Logs.trace('[V-Slice] PlayState.add: ${Type.getClassName(Type.getClass(o))} camaras=${cams == null ? "null" : Std.string(cams.length)}', VERBOSE);
		VSHudFix.mark(o);
		var ps = PlayState.instance;
		// V-Slice ordena por zIndex: lo que se anade en camGame con zIndex bajo queda detras de los personajes
		var z:Float = 0;
		try { var zz:Dynamic = Reflect.getProperty(o, "zIndex"); if (zz != null) z = Std.parseFloat(Std.string(zz)); } catch (e) {}
		var onGame = cams == null || cams.length == 0 || cams.indexOf(ps.camGame) != -1;
		if (!onGame && cams.indexOf(ps.camHUD) != -1 && !Math.isNaN(z) && z < 850) VSHudFix.addUnder(o);
		if (onGame && !Math.isNaN(z) && z < 100) {
			var first:Int = -1;
			for (c in [ps.gf, ps.dad, ps.boyfriend]) {
				if (c == null) continue;
				var i = ps.members.indexOf(c);
				if (i >= 0 && (first < 0 || i < first)) first = i;
			}
			if (first >= 0) return ps.insert(first, o);
		}
		return ps.add(o);
	}
	public function insert(i:Int, o:flixel.FlxBasic):flixel.FlxBasic {
		VSHudFix.mark(o);
		return PlayState.instance.insert(i, o);
	}
	public function remove(o:flixel.FlxBasic, splice:Bool = false):flixel.FlxBasic return PlayState.instance.remove(o, splice);
}

/**
 * V-Slice `Stage` look-alike. `currentStage` returns one, and scripted stages (`class X extends Stage`) extend it.
 */
class VSStage {
	public var stageId:String;
	/** Instancia del script del stage activo (la que crea el .hxc con `class X extends Stage`). */
	public static var active:VSStage = null;

	// `stage.scriptCall("metodo", [args])` desde otros scripts
	public function scriptGet(name:String):Dynamic {
		var d:Dynamic = this;
		try { return d.hget(name); } catch (e:Dynamic) {}
		try { return Reflect.getProperty(this, name); } catch (e:Dynamic) {}
		return null;
	}
	public function scriptSet(name:String, value:Dynamic):Dynamic {
		var d:Dynamic = this;
		try { return d.hset(name, value); } catch (e:Dynamic) {}
		try { Reflect.setProperty(this, name, value); } catch (e:Dynamic) {}
		return value;
	}
	public function scriptCall(name:String, ?args:Array<Dynamic>):Dynamic {
		var f:Dynamic = scriptGet(name);
		if (f == null || !Reflect.isFunction(f)) return null;
		return Reflect.callMethod(null, f, args == null ? [] : args);
	}

	/** `getCharacter("bf" | "dad" | "gf")` de V-Slice. */
	public function getCharacter(id:String):Character {
		switch (id) {
			case "bf", "boyfriend", "player": return getBoyfriend();
			case "dad", "opponent": return getDad();
			case "gf", "girlfriend": return getGirlfriend();
		}
		return null;
	}

	/** `addProp(prop, nombre)`: lo registra con nombre y lo pone en el juego. */
	public function addProp(prop:FlxSprite, ?name:String):Void {
		if (prop == null) return;
		if (name != null) {
			try Reflect.setProperty(prop, "propName", name) catch (e:Dynamic) {}
			try Reflect.setProperty(prop, "name", name) catch (e:Dynamic) {}
			namedProps.set(name, prop);
		}
		add(prop);
	}

	public var stage(get, never):funkin.game.Stage;
	function get_stage():funkin.game.Stage return PlayState.instance == null ? null : PlayState.instance.stage;

	public function new(?stageId:String) {
		this.stageId = stageId;
	}

	/** V-Slice: `insert` dentro de un stage. */
	public function insert(position:Int, o:flixel.FlxBasic):flixel.FlxBasic
		return PlayState.instance == null ? o : PlayState.instance.insert(position, o);

	public function forEachAlive(f:flixel.FlxBasic->Void):Void {
		var members = PlayState.instance.members.copy();
		for (m in members) if (m != null && m.exists && m.alive) f(m);
	}

	static var __loggedDad:Bool = false;
	public function getBoyfriend(?pop:Bool):Character {
		var c = PlayState.instance.boyfriend;
		// getBoyfriend(true) de V-Slice lo saca del escenario; aqui lo quita addCharacter al poner el nuevo,
		// asi nunca queda el hueco si el nuevo no llega a crearse
		return c;
	}
	public function getDad():Character {
		var d = PlayState.instance.dad;
		if (!__loggedDad) { __loggedDad = true; Logs.trace('[V-Slice] getDad() -> ${d == null ? "null" : d.curCharacter + " x=" + d.x}', VERBOSE); }
		return d;
	}
	public function getGirlfriend():Character return PlayState.instance.gf;
	public function getPlayer(i:Int):Character return i == 0 ? getBoyfriend() : (i == 1 ? getDad() : getGirlfriend());

	var __missing:Map<String, FlxSprite> = [];

	/** `stage.characters` de V-Slice (mapa id -> personaje). Los scripts lo recorren para teñir/mover a todos. */
	public var characters(get, never):Map<String, Character>;
	function get_characters():Map<String, Character> {
		var m:Map<String, Character> = [];
		var ps = PlayState.instance;
		if (ps == null) return m;
		if (ps.boyfriend != null) m.set("bf", ps.boyfriend);
		if (ps.dad != null) m.set("dad", ps.dad);
		if (ps.gf != null) m.set("gf", ps.gf);
		try {
			var i:Int = 0;
			for (sl in ps.strumLines.members) for (c in sl.characters) {
				if (c == null) continue;
				var dup:Bool = false;
				for (o in m) if (o == c) { dup = true; break; }
				if (!dup) m.set("extra" + (i++), c);
			}
		} catch (e:Dynamic) {}
		return m;
	}

	/** Props que agregan los scripts (`stage.namedProps.set(...)`). */
	public var namedProps:Map<String, FlxSprite> = [];

	/** Prop con nombre del stage. Si no existe devuelve un sprite suelto (invisible) para que el script no se corte a la mitad. */
	public function getNamedProp(name:String):FlxSprite {
		var s:FlxSprite = namedProps.get(name);
		if (s != null) return s;
		s = stage == null ? null : stage.stageSprites.get(name);
		if (s != null) return s;
		// los scripts preguntan por props que ellos mismos crean (p. ej. "dadGhost") y esperan null si aun no existen
		if (name.toLowerCase().indexOf("ghost") != -1) return null;
		s = __missing.get(name);
		if (s == null) {
			Logs.warn('[V-Slice] el stage no tiene el prop "$name" (se usa uno vacio)');
			s = new VSFunkinSprite();
			s.makeGraphic(1, 1, 0x00000000);
			s.visible = false;
			__missing.set(name, s);
		}
		return s;
	}

	/** Datos del stage de V-Slice. El stage ya viene construido desde el .xml convertido; esto solo evita errores al leerlos. */
	public var _data:Dynamic = {
		props: [],
		characters: {bf: {position: [0.0, 0.0]}, dad: {position: [0.0, 0.0]}, gf: {position: [0.0, 0.0]}}
	};

	/** V-Slice construye aqui los props. En Codename el stage ya esta construido, asi que no hace nada. */
	public function buildStage():Void {}
	public function refresh():Void {}
	public function fetchAssetPaths():Array<String> return [];

	/** Se llama con cada personaje que entra al escenario (type: "bf" | "dad" | "gf"). */
	public function addCharacter(character:Dynamic, charType:Dynamic):Void {
		var ps = PlayState.instance;
		if (ps == null || ps.stage == null || !(character is Character)) return;
		var next:Character = character;
		var type = Std.string(charType).toUpperCase();
		var line = type == "DAD" ? 0 : (type == "GF" ? 2 : 1);
		var strum = ps.strumLines.members[line];
		if (strum == null || strum.characters == null) return;
		var old = strum.characters[0];
		if (old == next) {
			if (ps.members.indexOf(old) < 0) ps.stage.applyCharStuff(old, line == 0 ? "dad" : (line == 2 ? "girlfriend" : "boyfriend"), 0);
			return;
		}
		if (old != null) ps.remove(old, true);
		next.visible = true;
		ps.stage.applyCharStuff(next, line == 0 ? "dad" : (line == 2 ? "girlfriend" : "boyfriend"), 0);
		strum.characters[0] = next;
	}

	/** Anade un objeto al juego, por detras de los personajes salvo que el script pida un zIndex alto. */
	public function add(o:flixel.FlxBasic):flixel.FlxBasic {
		var ps = PlayState.instance;
		if (ps == null) return o;
		var z:Float = 0;
		try z = Std.parseFloat(Std.string(Reflect.getProperty(o, "zIndex"))) catch (e) {}
		if (Math.isNaN(z) || z >= 100) return ps.add(o);
		var first:Int = -1;
		for (c in [ps.gf, ps.dad, ps.boyfriend]) {
			if (c == null) continue;
			var i = ps.members.indexOf(c);
			if (i >= 0 && (first < 0 || i < first)) first = i;
		}
		return first < 0 ? ps.add(o) : ps.insert(first, o);
	}

	public function remove(o:flixel.FlxBasic, splice:Bool = false):flixel.FlxBasic
		return PlayState.instance == null ? o : PlayState.instance.remove(o, splice);

	/** Props del stage (para scripts que iteran `stage.members`). */
	public var members(get, never):Array<FlxSprite>;
	function get_members():Array<FlxSprite> {
		var out:Array<FlxSprite> = [];
		if (stage != null) for (k => v in stage.stageSprites) out.push(v);
		return out;
	}

	public function getProp(name:String):FlxSprite
		return getNamedProp(name);

	// Stage handlers (same events as modules)
	public function onCreate(event:ScriptEvent):Void {}
	public function onDestroy(event:ScriptEvent):Void {}
	public function onUpdate(event:ScriptEvent):Void {}
	public function onSongStart(event:ScriptEvent):Void {}
	public function onSongEnd(event:ScriptEvent):Void {}
	public function onBeatHit(event:ScriptEvent):Void {}
	public function onStepHit(event:ScriptEvent):Void {}
	public function onNoteHit(event:ScriptEvent):Void {}
	public function onNoteMiss(event:ScriptEvent):Void {}
	public function onCountdownStart(event:ScriptEvent):Void {}
	public function onCountdownStep(event:ScriptEvent):Void {}
	public function onCountdownEnd(event:ScriptEvent):Void {}
	public function onGameOver(event:ScriptEvent):Void {}
	public function onSongLoaded(event:ScriptEvent):Void {}
	public function onSongRetry(event:ScriptEvent):Void {}
	public function onSongEvent(event:ScriptEvent):Void {}
	public function onPause(event:ScriptEvent):Void {}
	public function onResume(event:ScriptEvent):Void {}
	public function onNoteIncoming(event:ScriptEvent):Void {}
	public function onNoteGhostMiss(event:ScriptEvent):Void {}
}
