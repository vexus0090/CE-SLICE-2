package funkin.backend.psych;

#if PSYCH_LUA
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import funkin.game.Note;
import funkin.game.PlayState;
import hscript.IHScriptCustomBehaviour;

using StringTools;

/** Traduce los nombres de propiedades de Psych a los objetos de Codename. */
class PsychProps {
	static var shaderCache:Map<String, funkin.backend.shaders.FunkinShader> = new Map();
	/** Un solo FunkinShader por nombre: compilar en el movil cuesta cientos de ms. */
	public static function shaderFor(n:String, ?tag:String):funkin.backend.shaders.FunkinShader {
		if (n == null || n == "") return null;
		var key = tag == null ? n : tag + "|" + n;
		var c = shaderCache.get(key);
		if (c != null) return c;
		var src:String = null;
		try src = openfl.utils.Assets.getText(Paths.fragShader(n)) catch (e) {}
		if (src == null) return null;
		c = new funkin.backend.shaders.FunkinShader(src);
		shaderCache.set(key, c);
		return c;
	}

	public static var objects:Map<String, Dynamic> = [];
	public static var vars:Map<String, Dynamic> = [];
	public static var camOther:FlxCamera;

	public static var game(get, never):PlayState;
	static inline function get_game() return PlayState.instance;

	/** downscroll real: opcion del motor, flag de la camara o strums del jugador en la mitad de abajo. */
	public static function isDownscroll():Bool {
		var g = game;
		if (g == null) return false;
		if (g.downscroll || funkin.options.Options.downscroll) return true;
		try {
			var st = g.strumLines.members[1].members[0];
			if (st != null && st.y > FlxG.height * 0.5) return true;
		} catch (e) {}
		return false;
	}

	public static function reset() {
		shaderCache = new Map();
		objects = [];
		vars = [];
		FlxG.cameras.add(camOther = new FlxCamera(), false);
		camOther.bgColor = 0;
	}

	static var notesCache:Array<Dynamic> = null;
	static var notesCacheTick:Float = -1;

	public static function group(name:String):Array<Dynamic> {
		if (name == "notes" || name == "unspawnNotes") {
			var t = FlxG.game.ticks;
			if (notesCache == null || t != notesCacheTick) {
				var all:Array<Dynamic> = [];
				for (s in game.strumLines.members) s.notes.forEach((n:Note) -> all.push(n));
				notesCache = all;
				notesCacheTick = t;
			}
			return notesCache;
		}
		return switch (name) {
			case "opponentStrums": cast game.strumLines.members[0].members;
			case "playerStrums": cast game.strumLines.members[1].members;
			case "strumLineNotes": (cast game.strumLines.members[0].members : Array<Dynamic>).concat(cast game.strumLines.members[1].members);
			case "notes" | "unspawnNotes":
				var all:Array<Dynamic> = [];
				for (s in game.strumLines.members) s.notes.forEach((n:Note) -> all.push(n));
				all;
			default:
				var o:Dynamic = object(name);
				o == null ? [] : ((o is Array) ? o : o.members);
		}
	}

	/** Objeto raiz a partir de su nombre en Psych. */
	public static function object(name:String):Dynamic {
		if (objects.exists(name)) return objects.get(name);
		if (vars.exists(name)) return vars.get(name);
		var g = game;
		return switch (name) {
			case "dad": g.strumLines.members[0].characters[0];
			case "boyfriend": g.strumLines.members[1].characters[0];
			case "gf": g.strumLines.members[2] != null ? g.strumLines.members[2].characters[0] : null;
			case "camOther": camOther;
			case "camGame": FlxG.camera;
			case "camFollowPos": FlxG.camera.scroll;
			case "timeBar": null;
			default: Reflect.getProperty(g, name);
		}
	}

	public static function noteProp(n:Note, field:String):Dynamic {
		return switch (field) {
			case "noteData": n.strumID;
			case "ignoreNote": n.avoid;
			case "noteType": n.noteType == null ? "" : n.noteType;
			default: n.extra.exists(field) ? n.extra.get(field) : Reflect.getProperty(n, field);
		}
	}

	static function step(o:Dynamic, part:String):Dynamic {
		if (o == null) return null;
		var i = part.indexOf("[");
		if (i >= 0) {
			var arr:Dynamic = step(o, part.substr(0, i));
			return arr == null ? null : arr[Std.parseInt(part.substr(i + 1))];
		}
		if (o is Note) return noteProp(o, part);
		if (o is funkin.game.Character) {
			var c:funkin.game.Character = o;
			switch (part) {
				case "healthColorArray":
					var col:flixel.util.FlxColor = c.iconColor != null ? c.iconColor : 0xFFA1A1A1;
					return [col.red, col.green, col.blue];
				case "imageFile":
					var s = c.sprite == null ? "" : c.sprite;
					return s.startsWith("../") ? s.substr(3) : "characters/" + s;
				case "specialAnim" | "stunned" | "heyTimer" | "danceIdle": return false;
				case "healthIcon": return c.getIcon();
			}
		}
		return Reflect.getProperty(o, part);
	}

	public static function get(path:String):Dynamic {
		var parts = path.split(".");
		switch (parts[0]) {
			// propiedades de Psych sin equivalente directo
			case "cameraSpeed": if (parts.length == 1) return vars.exists("cameraSpeed") ? vars.get("cameraSpeed") : 1;
			case "isCameraOnForcedPos": if (parts.length == 1) return vars.get(parts[0]);
			case "playbackRate": if (parts.length == 1) return 1;
			case "healthGain" | "healthLoss": if (parts.length == 1) return vars.exists(parts[0]) ? vars.get(parts[0]) : 1;
			case "grpNoteSplashes": if (parts.length == 2 && parts[1] == "length") return 0;
			case "cpuControlled": return game.strumLines.members[1].cpu;
		}
		switch (parts[0]) {
			case "notes" | "unspawnNotes" | "playerStrums" | "opponentStrums" | "strumLineNotes":
				if (parts.length == 2 && parts[1] == "length") return group(parts[0]).length;
		}
		var o:Dynamic = object(parts[0].split("[")[0]);
		if (parts[0].indexOf("[") >= 0) o = o == null ? null : o[Std.parseInt(parts[0].split("[")[1])];
		for (i in 1...parts.length) o = step(o, parts[i]);
		return o;
	}

	public static function set(path:String, value:Dynamic) {
		var i = path.lastIndexOf(".");
		if (i < 0) {
			switch (path) {
				case "cameraSpeed":
					vars.set(path, value);
					FlxG.camera.followLerp = 0.04 * (value : Float);
				case "isCameraOnForcedPos": vars.set(path, value);
				case "cpuControlled": game.strumLines.members[1].cpu = value;
				default:
					if (objects.exists(path) || vars.exists(path)) vars.set(path, value);
					else {
						try Reflect.setProperty(game, path, value) catch (e) {}
						vars.set(path, value);
					}
			}
			return;
		}
		setField(get(path.substr(0, i)), path.substr(i + 1), value);
	}

	public static function setField(o:Dynamic, field:String, value:Dynamic) {
		if (o == null) return;
		if (field == "color" && (value is String)) value = flixel.util.FlxColor.fromString(value);
		if (o is Note) {
			var n:Note = o;
			switch (field) {
				case "ignoreNote": n.avoid = value == true || value == "true";
				case "texture":
					n.extra.set(field, value);
					var angle = n.angle;
					n.frames = Paths.getFrames(value);
					var c = ["purple", "blue", "green", "red"][n.strumID % 4];
					n.animation.addByPrefix("scroll", c + "0");
					n.animation.addByPrefix("hold", c + " hold piece");
					n.animation.addByPrefix("holdend", c + " hold end");
					n.animation.play(n.isSustainNote ? (n.nextSustain == null ? "holdend" : "hold") : "scroll");
					n.angle = angle;
				default:
					if (Reflect.getProperty(n, field) != null) Reflect.setProperty(n, field, value);
					else n.extra.set(field, value);
			}
			return;
		}
		// cambio de skin de las flechas (eventos noteskinchange): se vuelven a cargar los cuadros y las animaciones
		if ((o is funkin.game.Strum) && field == "texture") {
			var st:funkin.game.Strum = o;
			var cur = st.animation.curAnim != null ? st.animation.curAnim.name : "static";
			var sx = st.scale.x, sy = st.scale.y;
			var fr = Paths.getFrames(value);
			if (fr == null) return;
			st.frames = fr;
			var dir = ["left", "down", "up", "right"][st.ID % 4];
			st.animation.addByPrefix("green", "arrowUP");
			st.animation.addByPrefix("blue", "arrowDOWN");
			st.animation.addByPrefix("purple", "arrowLEFT");
			st.animation.addByPrefix("red", "arrowRIGHT");
			st.animation.addByPrefix("static", "arrow" + dir.toUpperCase());
			st.animation.addByPrefix("pressed", dir + " press", 24, false);
			st.animation.addByPrefix("confirm", dir + " confirm", 24, false);
			st.scale.set(sx, sy);
			st.updateHitbox();
			st.playAnim(st.animation.exists(cur) ? cur : "static", true);
			return;
		}
		// campos de Psych que Codename no tiene: se ignoran en vez de dar error en cada cuadro
		if ((o is funkin.game.Character) && (field == "specialAnim" || field == "stunned" || field == "heyTimer")) return;
		if (field == "texture" && !(o is Note)) return;
		Reflect.setProperty(o, field, value);
	}

	/** Lee una propiedad de una clase, p. ej. "flixel.FlxG" + "scaleMode.scale.x". */
	public static function classProp(cls:String, path:String):Dynamic {
		var c = Type.resolveClass(cls);
		if (c == null) return null;
		var parts = path.split(".");
		var o:Dynamic = Reflect.getProperty(c, parts[0]);
		for (i in 1...parts.length) {
			if (o == null) return null;
			o = Reflect.getProperty(o, parts[i]);
		}
		return o;
	}

	public static function camera(name:String):FlxCamera {
		return switch (name == null ? "" : name.toLowerCase()) {
			case "camhud" | "hud": game.camHUD;
			case "camother" | "other": camOther;
			default: FlxG.camera;
		}
	}

	public static function insertSprite(o:FlxBasic, front:Bool) {
		if (front) { game.add(o); return; }
		var min = game.members.length;
		for (s in game.strumLines.members) for (c in s.characters) {
			var i = game.members.indexOf(c);
			if (i >= 0 && i < min) min = i;
		}
		game.insert(min, o);
	}
}

/** El `game` que ven los runHaxeCode de Psych. */
class PsychGame implements IHScriptCustomBehaviour {
	public function new() {}

	public function hget(name:String):Dynamic {
		return switch (name) {
			case "getLuaObject": (tag:String, ?a:Bool) -> PsychProps.objects.get(tag);
			case "callOnLuas": (f:String, ?args:Array<Dynamic>) -> PsychLuaScript.callAll(f, args);
			case "setOnLuas": (k:String, v:Dynamic) -> PsychLuaScript.setAll(k, v);
			case "initLuaShader": (n:String, ?v:Int) -> true;
			case "createRuntimeShader": function(n:String):Dynamic {
				return PsychProps.shaderFor(n);
			};
			case "camOther": PsychProps.camOther;
			case "add": (o:FlxBasic) -> PlayState.instance.add(o);
			case "remove": (o:FlxBasic) -> PlayState.instance.remove(o, true);
			case "insert": (i:Int, o:FlxBasic) -> PlayState.instance.insert(i, o);
			default: PsychProps.object(name);
		}
	}

	public function hset(name:String, val:Dynamic):Dynamic {
		PsychProps.set(name, val);
		return val;
	}
}
#end
