package funkin.backend.psych;

#if PSYCH_LUA
import funkin.backend.scripting.Script;
import funkin.backend.system.Conductor;
import funkin.game.PlayState;
import llua.Convert;
import llua.Lua;
import llua.LuaL;
import llua.State;

/** Un script .lua de Psych dentro del ScriptPack de Codename: traduce los callbacks. */
class PsychLuaScript extends Script {
	public static var all:Array<PsychLuaScript> = [];
	/** Script que esta ejecutando Lua en este momento. */
	public static var running:PsychLuaScript;

	static var callbacksReady:Bool = false;
	static var vmProbed:Bool = false;
	var lua:State;
	public var hs:funkin.backend.scripting.HScript;

	public static function callAll(f:String, ?args:Array<Dynamic>)
		for (s in all.copy()) s.lcall(f, args);

	public static function setAll(k:String, v:Dynamic)
		for (s in all) s.setVar(k, v);

	/** Prueba la maquina virtual de Lua paso a paso; la ultima marca del log dice donde se cae. */
	static function probeVM() {
		#if PSYCH_LUA51
		Logs.warn("[Psych] probe: Lua 5.1 clasico compilado desde codigo fuente");
		#else
		Logs.warn("[Psych] probe: LuaJIT de linc_luajit (NO se aplico el cambio a Lua 5.1)");
		#end
		Logs.warn("[Psych] probe: " + Lua.versionJIT());
		var l = LuaL.newstate();
		Logs.warn("[Psych] p1 gettop=" + Lua.gettop(l));
		Lua.pushnumber(l, 42);
		Logs.warn("[Psych] p2 push ok, gettop=" + Lua.gettop(l) + " valor=" + Lua.tonumber(l, -1));
		Lua.settop(l, 0);
		Logs.warn("[Psych] p3 loadstring (sin libs)");
		var r = LuaL.loadstring(l, "return 1");
		Logs.warn("[Psych] p4 loadstring=" + r + ", haciendo pcall");
		r = Lua.pcall(l, 0, 1, 0);
		Logs.warn("[Psych] p5 pcall=" + r + " resultado=" + Lua.tonumber(l, -1));
		LuaL.openlibs(l);
		Logs.warn("[Psych] p6 openlibs ok, loadstring con libs");
		LuaL.loadstring(l, "local a = math.floor(1.5) return a");
		Logs.warn("[Psych] p7 pcall con libs");
		r = Lua.pcall(l, 0, 1, 0);
		Logs.warn("[Psych] p8 pcall=" + r + " resultado=" + Lua.tonumber(l, -1));
		Lua.close(l);
		Logs.warn("[Psych] p9 prueba de la VM terminada");
	}

	public override function onCreate(path:String) {}

	public function setVar(k:String, v:Dynamic) {
		if (lua == null) return;
		Convert.toLua(lua, v);
		Lua.setglobal(lua, k);
	}

	public override function onLoad() {
		Logs.warn("[Psych] 1 newstate: " + fileName);
		lua = LuaL.newstate();
		Logs.warn("[Psych] 2 openlibs");
		LuaL.openlibs(lua);
		Logs.warn("[Psych] 3 init_callbacks");
		if (!callbacksReady) {
			callbacksReady = true;
			Lua.init_callbacks(lua); // puente oficial de linc_luajit (es global, basta una vez)
		}
		Logs.warn("[Psych] 4 callbacks ok");
		all.push(this);
		var old = running;
		running = this;
		Logs.warn("[Psych] 5 registrando API");
		PsychLuaAPI.register(lua);
		Logs.warn("[Psych] 6 API ok");
		setVar("Function_Stop", "##FUNCTION_STOP");
		setVar("Function_Continue", "##FUNCTION_CONTINUE");
		setVar("screenWidth", 1280);
		setVar("screenHeight", flixel.FlxG.height);
		setVar("playbackRate", 1);
		setVar("shadersEnabled", true);
		setVar("lowQuality", false);
		setVar("flashingLights", true);
		setVar("cameraZoomOnBeat", true);
		setVar("middlescroll", false);
		setVar("framerate", 60);
		setVar("version", "0.7.3");
		setVar("luaDebugMode", false);
		setVar("buildTarget", #if android "android" #else "linux" #end);
		setVar("songName", PlayState.SONG.meta.name);
		Logs.warn("[Psych] 7 variables ok");
		refresh();
		Logs.warn("[Psych] 8 ejecutando: " + fileName);
		var src:String = null;
		try { src = openfl.utils.Assets.getText(rawPath); } catch (e) { Logs.warn("[Psych] error leyendo: " + e); }
		if (src == null) {
			Logs.warn("[Psych] 8a no se pudo leer el texto de: " + rawPath);
		} else {
			Logs.warn("[Psych] 8a texto leido, " + src.length + " caracteres");
			PsychProps.collectShaders(src);
			if (!vmProbed) {
				vmProbed = true;
				probeVM();
			}
			Logs.warn("[Psych] 8d loadstring");
			var loadRes = LuaL.loadstring(lua, src);
			if (loadRes != 0 && Std.string(Lua.tostring(lua, -1)).indexOf("nesting of [[") >= 0) {
				// Lua 5.1 no permite "[[" dentro de un comentario largo "--[[ ... ]]" (LuaJIT si): se separa para que compile
				Lua.pop(lua, 1);
				var out = new StringBuf();
				var pos = 0;
				while (true) {
					var a = src.indexOf("--[[", pos);
					if (a < 0) { out.add(src.substr(pos)); break; }
					var e = src.indexOf("]]", a + 4);
					if (e < 0) { out.add(src.substr(pos)); break; }
					out.add(src.substr(pos, a + 4 - pos));
					out.add(StringTools.replace(src.substr(a + 4, e - a - 4), "[[", "[ ["));
					pos = e;
				}
				src = out.toString();
				loadRes = LuaL.loadstring(lua, src);
			}
			if (loadRes != 0) luaError("compilar");
			else {
				Logs.warn("[Psych] 8e pcall");
				if (Lua.pcall(lua, 0, 0, 0) != 0) luaError("ejecutar");
				Logs.warn("[Psych] 9 script ok: " + fileName);
			}
		}
		running = old;
	}

	function refresh() {
		setVar("curBeat", Conductor.curBeat);
		setVar("curStep", Conductor.curStep);
		setVar("noteOffset", 0);
		try setVar("curSection", Conductor.curMeasure) catch (e) {}
		setVar("crochet", Conductor.crochet);
		setVar("stepCrochet", Conductor.stepCrochet);
		setVar("curBpm", Conductor.bpm);
		try {
			var g = PlayState.instance;
			if (g != null && g.strumLines != null) {
				setVar("dadName", g.strumLines.members[0].characters[0].curCharacter);
				setVar("boyfriendName", g.strumLines.members[1].characters[0].curCharacter);
				if (g.strumLines.members[2] != null) setVar("gfName", g.strumLines.members[2].characters[0].curCharacter);
			}
		} catch (e) {}
		if (PlayState.instance != null && PlayState.instance.camHUD != null)
			setVar("downscroll", PsychProps.isDownscroll());
	}

	static var errorCount:Map<String, Int> = [];

	/** Un error que se repite en cada cuadro se escribe la 1.a vez y luego cada 1000, para no llenar el log ni causar lag. */
	function luaError(where:String) {
		var msg = '[Psych Lua] $fileName ($where): ${Lua.tostring(lua, -1)}';
		Lua.pop(lua, 1);
		var n = (errorCount.exists(msg) ? errorCount.get(msg) : 0) + 1;
		errorCount.set(msg, n);
		if (n == 1) Logs.warn(msg);
		else if (n % 1000 == 0) Logs.warn(msg + " (x" + n + ")");
	}

	/** Psych define defaultPlayerStrumX0.. y defaultOpponentStrumX0.. al crear el juego. */
	function setDefaultStrums() {
		var g = PlayState.instance;
		if (g == null || g.strumLines == null) return;
		var sides:Array<{n:String, i:Int}> = [{n: "Opponent", i: 0}, {n: "Player", i: 1}];
		for (side in sides) {
			var sl = g.strumLines.members[side.i];
			if (sl == null) continue;
			for (i in 0...sl.members.length) {
				setVar("default" + side.n + "StrumX" + i, sl.members[i].x);
				setVar("default" + side.n + "StrumY" + i, sl.members[i].y);
			}
		}
	}

	public function lcall(f:String, ?args:Array<Dynamic>) {
		if (lua == null || !active) return;
		Lua.getglobal(lua, f);
		if (Lua.type(lua, -1) != Lua.LUA_TFUNCTION) {
			Lua.pop(lua, 1);
			return;
		}
		Lua.pop(lua, 1);
		var old = running;
		running = this;
		refresh();
		Lua.getglobal(lua, f);
		if (args != null) for (a in args) Convert.toLua(lua, a);
		if (Lua.pcall(lua, args == null ? 0 : args.length, 0, 0) != 0) luaError(f);
		running = old;
	}

	/** Como lcall, pero devuelve lo que la funcion de Lua retorno si fue un texto (p. ej. Function_Stop). */
	public function lcallRet(f:String, ?args:Array<Dynamic>):String {
		if (lua == null || !active) return null;
		Lua.getglobal(lua, f);
		if (Lua.type(lua, -1) != Lua.LUA_TFUNCTION) {
			Lua.pop(lua, 1);
			return null;
		}
		var old = running;
		running = this;
		refresh();
		if (args != null) for (a in args) Convert.toLua(lua, a);
		var res:String = null;
		if (Lua.pcall(lua, args == null ? 0 : args.length, 1, 0) != 0) luaError(f);
		else {
			if (Lua.type(lua, -1) == Lua.LUA_TSTRING) res = Lua.tostring(lua, -1);
			Lua.pop(lua, 1);
		}
		running = old;
		return res;
	}

	static inline var STOP = "##FUNCTION_STOP";

	/** startCountdown() de Psych: vuelve a preguntar a los scripts (onStartCountdown) y solo arranca si nadie lo frena. */
	public static function doStartCountdown():Bool {
		var stop = false;
		for (s in all.copy()) if (s.lcallRet("onStartCountdown") == STOP) stop = true;
		if (stop) return false;
		callAll("onCountdownStarted");
		PlayState.instance.startCountdown();
		return true;
	}

	/** Lo que Psych hace al terminar un video de inicio/fin de cancion. */
	public static function resumeAfterVideo() {
		if (PsychProps.pendingEnd) {
			PsychProps.pendingEnd = false;
			PlayState.instance.endSong();
		} else {
			// si la cancion ya empezo (video a mitad de cancion) no se repite la cuenta regresiva
			var g = PlayState.instance;
			if (g != null && (g.startedCountdown || !g.startingSong)) return;
			doStartCountdown();
		}
	}

	/** Codename llama con sus nombres; aqui se convierten a los de Psych. */
	override function onCall(func:String, p:Array<Dynamic>):Dynamic {
		var e:Dynamic = p != null && p.length > 0 ? p[0] : null;
		switch (func) {
			case "create": lcall("onCreate");
			case "postCreate":
				setDefaultStrums();
				lcall("onCreatePost");
			case "update": lcall("onUpdate", [e]);
			case "postUpdate": lcall("onUpdatePost", [e]);
			case "beatHit": lcall("onBeatHit");
			case "stepHit": lcall("onStepHit");
			case "measureHit": lcall("onSectionHit");
			case "onStartCountdown":
				if (lcallRet("onStartCountdown") == STOP) { if (e != null) e.cancel(); }
				else lcall("onCountdownStarted");
			case "onCountdown": lcall("onCountdownTick", [e.swagCounter]);
			case "onSongStart": lcall("onSongStart");
			case "onSongEnd":
				if (lcallRet("onEndSong") == STOP) {
					PsychProps.pendingEnd = true;
					if (e != null) e.cancel();
				}
			case "onGamePause": lcall("onPause");
			case "onSubstateClose": lcall("onResume");
			case "onGameOver": lcall("onGameOverStart");
			case "onEvent":
				var name:String = e.event.name;
				var params:Array<Dynamic> = e.event.params;
				if (name == "Psych Event")
					lcall("onEvent", [params[0], params[1] == null ? "" : params[1], params[2] == null ? "" : params[2]]);
				else if (name == "Camera Movement") {
					var t = params[0] == 1 ? "boyfriend" : (params[0] == 2 ? "gf" : "dad");
					setVar("mustHitSection", params[0] == 1);
					setVar("gfSection", params[0] == 2);
					lcall("onMoveCamera", [t]);
				}
			case "onPlayerHit" | "onDadHit":
				var n:funkin.game.Note = e.note;
				PsychProps.animCalled = false;
				lcall(func == "onPlayerHit" ? "goodNoteHit" : "opponentNoteHit",
					[PsychProps.group("notes").indexOf(n), n.strumID, n.noteType == null ? "" : n.noteType, n.isSustainNote]);
				// characterPlayAnim en Psych deja specialAnim: la animacion de cantar normal no la pisa
				if (PsychProps.animCalled) e.animCancelled = true;
			case "onPlayerMiss":
				var n:funkin.game.Note = e.note;
				if (n == null) lcall("noteMissPress", [e.direction]);
				else lcall("noteMiss", [PsychProps.group("notes").indexOf(n), n.strumID, n.noteType == null ? "" : n.noteType, n.isSustainNote]);
			case "destroy": lcall("onDestroy");
		}
		return null;
	}

	public override function destroy() {
		PsychDiag.save();
		super.destroy();
		all.remove(this);
		if (lua != null) Lua.close(lua);
		lua = null;
		if (hs != null) hs.destroy();
		hs = null;
	}
}
#end
