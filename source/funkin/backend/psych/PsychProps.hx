package funkin.backend.psych;

#if PSYCH_LUA
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import funkin.game.Note;
import funkin.game.PlayState;
import hscript.IHScriptCustomBehaviour;

using StringTools;

/** Traduce los nombres de propiedades de Psych a los objetos de Codename. */
class PsychProps {
	static var shaderCache:Map<String, funkin.backend.shaders.FunkinShader> = new Map();
	static var shaderSrc:Map<String, String> = new Map();
	/** etiquetas de objetos que comparten el shader por nombre (se clona al darles uniforms propios) */
	public static var sharedTags:Map<String, String> = new Map();

	/** Un solo FunkinShader por nombre: compilar en el movil cuesta ~100 ms cada vez, asi que se comparte y se precalienta. */
	public static function shaderFor(n:String, ?tag:String):funkin.backend.shaders.FunkinShader {
		if (n == null || n == "") return null;
		var c = shaderCache.get(n);
		if (c != null) return c;
		var src:String = null;
		try src = openfl.utils.Assets.getText(Paths.fragShader(n)) catch (e) {}
		if (src == null) return null;
		c = new funkin.backend.shaders.FunkinShader(src);
		shaderCache.set(n, c);
		shaderSrc.set(n, src);
		prewarm(c);
		return c;
	}

	static var wanted:Array<String> = [];
	static var shaderRe = new EReg("(?:initLuaShader|createRuntimeShader|setSpriteShader)\\s*\\(\\s*(?:[^,'\"()]+,\\s*)?['\"]([A-Za-z0-9_\\- ]+)['\"]", "g");

	/** Busca en el texto de un script los nombres de shaders que va a usar, para compilarlos al inicio. */
	public static function collectShaders(src:String):Void {
		var pos = 0;
		while (shaderRe.matchSub(src, pos)) {
			var n = shaderRe.matched(1);
			if (n != "" && wanted.indexOf(n) < 0) wanted.push(n);
			var mp = shaderRe.matchedPos();
			pos = mp.pos + mp.len;
		}
	}

	/** Compila (precalienta) ya los shaders que los scripts usaran. */
	public static function warmShaders():Void {
		var list = wanted;
		wanted = [];
		for (n in list) shaderFor(n);
	}

	/** Si el objeto comparte shader con otros y un script le pone un uniform, se le da su propia copia. */
	public static function ownShader(tag:String, o:Dynamic):Void {
		var n = sharedTags.get(tag);
		if (n == null || o == null) return;
		sharedTags.remove(tag);
		var src = shaderSrc.get(n);
		if (src != null && o.shader == shaderCache.get(n)) o.shader = new funkin.backend.shaders.FunkinShader(src);
	}

	/** Dibuja un sprite casi invisible con el shader un instante para que se compile ahora y no a mitad de cancion. */
	static function prewarm(sh:funkin.backend.shaders.FunkinShader):Void {
		try {
			if (game == null || camOther == null) return;
			var s = new FlxSprite(0, 0);
			s.makeGraphic(2, 2, 0x01FFFFFF);
			s.scrollFactor.set(0, 0);
			s.shader = sh;
			s.cameras = [camOther];
			var g = game;
			g.add(s);
			new flixel.util.FlxTimer().start(0.4, function(_) { g.remove(s, true); s.destroy(); });
		} catch (e) {}
	}

	public static var objects:Map<String, Dynamic> = [];
	public static var vars:Map<String, Dynamic> = [];
	public static var camOther:FlxCamera;

	public static var game(get, never):PlayState;
	static inline function get_game() return PlayState.instance;

	/** camera_boyfriend/opponent/girlfriend del stage de Psych (la parte del stage dentro de Character.cameraOffset). */
	static function stageCamOffset(root:String):Array<Float> {
		try {
			var c:funkin.game.Character = null;
			if (root == "boyfriendCameraOffset") c = game.strumLines.members[1].characters[0];
			else if (root == "opponentCameraOffset") c = game.strumLines.members[0].characters[0];
			else for (sl in game.strumLines.members)
				if (sl != null && sl.data != null && sl.data.position == "girlfriend" && sl.characters.length > 0) c = sl.characters[0];
			if (c != null && c.__psy) return [c.cameraOffset.x - c.__psyCamX, c.cameraOffset.y - c.__psyCamY];
			if (c != null) return [0.0, 0.0];
		} catch (e) {}
		return null;
	}

	/** downscroll real: opcion del motor, flag de la camara o strums del jugador en la mitad de abajo. */
	public static function isDownscroll():Bool {
		var g = game;
		if (g == null) return false;
		if (g.downscroll || funkin.options.Options.downscroll) return true;
		#if mobile
		if (funkin.options.Options.controlStyle == "V-Slice") return true;
		#end
		try {
			var st = g.strumLines.members[1].members[0];
			if (st != null && st.y > FlxG.height * 0.5) return true;
		} catch (e) {}
		return false;
	}

	/** true cuando la cancion carga scripts de un mod de Psych. */
	public static var active:Bool = false;

	/** Hace que PlayState.modchartSprites/Texts apunten al mismo mapa que usa el Lua. */
	public static function bindGame() {
		var g = PlayState.instance;
		if (g != null) {
			g.modchartSprites = objects;
			g.modchartTexts = objects;
			// en Psych el zoom de camara vuelve solo a defaultCamZoom; en Codename solo con camZooming
			g.camZooming = true;
		}
	}

	public static function reset() {
		active = false;
		camTaken = false;
		noteSkin = null;
		pendingEnd = false;
		spawned = [];
		shaderCache = new Map();
		shaderSrc = new Map();
		sharedTags = new Map();
		objects = [];
		vars = [];
		bindGame();
		vnotes = null;
		noteOv = [];
		typeOv = [];
		FlxG.cameras.add(camOther = new FlxCamera(), false);
		camOther.bgColor = 0;
	}

	static var notesCache:Array<Dynamic> = null;
	static var notesCacheTick:Float = -1;

	/** Notas del chart aun sin crear (Psych `unspawnNotes`): se leen/escriben aqui y se aplican al crearse la nota real. */
	static var vnotes:Array<Dynamic> = null;
	public static var noteOv:Map<String, Dynamic> = [];
	/** Respaldo: cambios de Lua agrupados por tipo de nota (si la clave exacta no coincide). */
	public static var typeOv:Map<String, Dynamic> = [];

	public static function noteKey(sl:Int, time:Float, id:Int):String
		return sl + ":" + Std.int(time * 10) + ":" + id;

	static function buildVNotes():Array<Dynamic> {
		var list:Array<VNote> = [];
		try {
			var sls = PlayState.SONG.strumLines;
			for (i in 0...sls.length) {
				var sl = sls[i];
				if (sl.notes == null) continue;
				for (cn in sl.notes) {
					var tname:String = cn.type > 0 ? PlayState.SONG.noteTypes[cn.type - 1] : "";
					var t:Int = cast sl.type;
					list.push(new VNote(noteKey(i, cn.time, cn.id), tname == null ? "" : tname, t == 1, t == 2 || tname == "GF Sing", cn.id % 4, cn.time, cn.sLen, i));
				}
			}
		} catch (e) {}
		list.sort((a, b) -> a.strumTime < b.strumTime ? -1 : (a.strumTime > b.strumTime ? 1 : 0));
		return cast list;
	}

	public static function group(name:String):Array<Dynamic> {
		if (name == "unspawnNotes") {
			if (vnotes == null) vnotes = buildVNotes();
			return vnotes;
		}
		if (name == "notes") {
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
			case "eventNotes":
				var evs:Array<Dynamic> = [];
				if (PlayState.SONG != null && PlayState.SONG.events != null)
					for (e in PlayState.SONG.events) {
						var ps:Array<Dynamic> = e.params == null ? [] : e.params;
						evs.push({event: e.name, value1: ps.length > 0 ? Std.string(ps[0]) : "", value2: ps.length > 1 ? Std.string(ps[1]) : "", strumTime: e.time});
					}
				evs;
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
			case "dadGroup": g.strumLines.members[0].characters[0];
			case "boyfriendGroup": g.strumLines.members[1].characters[0];
			case "gfGroup": g.strumLines.members[2] != null ? g.strumLines.members[2].characters[0] : null;
			case "camOther": camOther;
			case "camGame": FlxG.camera;
			case "camFollowPos": FlxG.camera.scroll;
			case "timeBar": null;
			case "botplayTxt": { var t = objects.get("botplayTxt"); if (t == null) { t = new flixel.text.FlxText(0, 0, 0, ""); t.visible = false; objects.set("botplayTxt", t); } t; }
			default: Reflect.getProperty(g, name);
		}
	}

	public static function noteProp(n:Note, field:String):Dynamic {
		return switch (field) {
			case "noteData": n.strumID;
			case "ignoreNote": n.avoid;
			case "noteType": n.noteType == null ? "" : n.noteType;
			case "animSuffix": n.extra.exists("animSuffix") ? n.extra.get("animSuffix") : "";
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
		if (o is flixel.FlxCamera && part == "alpha") { try return (o : flixel.FlxCamera).flashSprite.alpha catch (e) { return 1.0; } }
		if (o is Note) return noteProp(o, part);
		if (o is VNote) return (o : VNote).get(part);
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
				case "cameraPosition": return c.__psy ? [c.__psyCamX, c.__psyCamY] : [c.cameraOffset.x, c.cameraOffset.y];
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
			case "songLength": if (parts.length == 1) return FlxG.sound.music != null ? FlxG.sound.music.length : 0;

			case "healthGain" | "healthLoss": if (parts.length == 1) return vars.exists(parts[0]) ? vars.get(parts[0]) : 1;
			case "grpNoteSplashes": if (parts.length == 2 && parts[1] == "length") return 0;
			case "cpuControlled": return game.strumLines.members[1].cpu;
			case "songMisses": if (parts.length == 1) return Reflect.getProperty(game, "misses") ?? 0;
			case "songScore": if (parts.length == 1) return Reflect.getProperty(game, "songScore") ?? 0;
			case "songHits": if (parts.length == 1) return Reflect.getProperty(game, "songHits") ?? 0;
		}
		var root = parts[0].split("[")[0];
		if ((root == "boyfriendCameraOffset" || root == "opponentCameraOffset" || root == "girlfriendCameraOffset") && !vars.exists(root))
		{
			var so = stageCamOffset(root);
			if (so != null) vars.set(root, so);
			else return 0.0;
		}
		switch (parts[0]) {
			case "notes" | "unspawnNotes" | "playerStrums" | "opponentStrums" | "strumLineNotes" | "eventNotes":
				if (parts.length == 2 && parts[1] == "length") {
					var len = group(parts[0]).length;
					return parts[0] == "unspawnNotes" ? Std.int(Math.max(len, totalNotes())) : len;
				}
		}
		if (parts.length == 2 && parts[1] == "x" && (parts[0] == "iconP1" || parts[0] == "iconP2" || parts[0] == "healthBar" || parts[0] == "healthBarBG")) {
			var ic:Dynamic = object(parts[0]);
			return ic == null ? null : ic.x - PsychShift.offset();
		}
		var o:Dynamic = object(parts[0].split("[")[0]);
		if (o == null && parts.length == 2 && (parts[1] == "x" || parts[1] == "y")) return 0.0;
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
						var has = false;
						try has = Reflect.getProperty(game, path) != null catch (e) {}
						if (has) { try Reflect.setProperty(game, path, value) catch (e) {} }
						else vars.set(path, value);
					}
			}
			return;
		}
		// los mods asumen 1280 de ancho: los iconos se centran en la pantalla ancha
		if ((path == "iconP1.x" || path == "iconP2.x" || path == "healthBar.x" || path == "healthBarBG.x") && (value is Float || value is Int))
			value = (value : Float) + PsychShift.offset();
		setField(get(path.substr(0, i)), path.substr(i + 1), value);
	}

	/** Un script de Lua movio camFollow: Codename no debe recolocarlo cada cuadro (en Psych solo cambia al cambiar de seccion). */
	public static var camTaken:Bool = false;
	/** Skin global de notas que un mod puso sobre `unspawnNotes` (todas las notas aun no creadas). */
	public static var noteSkin:String = null;
	/** onEndSong devolvio Function_Stop (video de final): al terminar se vuelve a llamar endSong(). */
	public static var pendingEnd:Bool = false;
	/** un script llamo characterPlayAnim durante el golpe de una nota */
	public static var animCalled:Bool = false;
	/** Notas recien creadas que esperan su onSpawnNote de Lua. */
	public static var spawned:Array<Note> = [];

	public static function totalNotes():Int {
		var n = 0;
		try {
			for (sl in PlayState.SONG.strumLines) if (sl.notes != null) n += sl.notes.length;
		} catch (e) {}
		return n;
	}

	/** arrowSkin del chart (Psych) de la cancion actual, ya resuelto a una ruta que existe. */
	public static function songSkin():Null<String> {
		try {
			var k = PsychMod.skins.get(PlayState.SONG.meta.name.toLowerCase());
			if (k == null) return null;
			var r = resolveSkin(k);
			return skinExists(r) ? r : null;
		} catch (e) {}
		return null;
	}

	static function skinExists(k:String):Bool {
		try {
			var p = Paths.image(k, null, false);
			return p != null && openfl.utils.Assets.exists(p);
		} catch (e) {}
		return false;
	}

	/** Psych acepta skins en images/ o en images/noteSkins/; Codename necesita la ruta exacta. */
	public static function resolveSkin(v:String):String {
		if (v == null || skinExists(v)) return v;
		var b = v.substr(v.lastIndexOf("/") + 1);
		for (c in [b, "noteSkins/" + b]) if (skinExists(c)) return c;
		return v;
	}

	/** Cambios de Lua pendientes para una nota real (las piezas de hold usan los de su nota padre). */
	public static function overridesOf(n:Note, strumLineID:Int):Dynamic {
		var p:Note = (n.isSustainNote && n.sustainParent != null) ? n.sustainParent : n;
		return noteOv.get(noteKey(strumLineID, p.strumTime, p.noteData));
	}

	public static function setField(o:Dynamic, field:String, value:Dynamic) {
		if (o == null) return;
		if (o is VNote) { (o : VNote).set(field, value); return; }
		if (o is flixel.FlxCamera && field == "alpha") { try (o : flixel.FlxCamera).flashSprite.alpha = value catch (e) {} return; }
		if (game != null && o == game.camFollow) camTaken = true;
		if (field == "color" && (value is String)) value = flixel.util.FlxColor.fromString(value);
		if (o is Note) {
			var n:Note = o;
			switch (field) {
				case "ignoreNote": n.avoid = value == true || value == "true";
				case "texture":
					value = resolveSkin(Std.string(value));
					n.extra.set(field, value);
					var angle = n.angle;
					var nf = Paths.getFrames(value);
					if (nf == null) return;
					n.frames = nf;
					var c = ["purple", "blue", "green", "red"][n.strumID % 4];
					n.animation.addByPrefix("scroll", c + "0");
					n.animation.addByPrefix("hold", c + " hold piece");
					n.animation.addByPrefix("holdend", c + " hold end");
					if (n.animation.exists("holdend") != true) n.animation.addByPrefix("holdend", "pruple end hold");
					n.animation.play(n.isSustainNote ? (n.nextSustain == null ? "holdend" : "hold") : "scroll");
					n.angle = angle;
					if (!n.isSustainNote) n.updateHitbox();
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
			var fr = Paths.getFrames(resolveSkin(Std.string(value)));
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

/** Nota del chart que todavia no existe como objeto. */
class VNote {
	public var key:String;
	public var noteType:String;
	public var mustPress:Bool;
	public var gfNote:Bool;
	public var noteData:Int;
	public var strumTime:Float;
	public var sustainLength:Float;
	public var isSustainNote:Bool = false;
	public var strumLine:Int;
	public var noteSplashData:Dynamic = {};
	public var rgbShader:Dynamic = {enabled: true};

	public function new(key:String, type:String, must:Bool, gf:Bool, data:Int, time:Float, sLen:Float, sl:Int) {
		this.key = key;
		noteType = type;
		mustPress = must;
		gfNote = gf;
		noteData = data;
		strumTime = time;
		sustainLength = sLen;
		strumLine = sl;
	}

	public function get(f:String):Dynamic {
		var ov = PsychProps.noteOv.get(key);
		if (ov != null && Reflect.hasField(ov, f)) return Reflect.field(ov, f);
		return switch (f) {
			case "noteType": noteType;
			case "mustPress": mustPress;
			case "gfNote": gfNote;
			case "noteData": noteData;
			case "strumTime": strumTime;
			case "sustainLength": sustainLength;
			case "isSustainNote": false;
			case "noteSplashData": noteSplashData;
			case "rgbShader": rgbShader;
			case "visible": true;
			case "ignoreNote" | "noAnimation" | "hitCausesMiss" | "lowPriority": false;
			case "texture" | "animSuffix": "";
			case "offsetX" | "offsetY" | "copyAngle" : 0;
			case "scale.x" | "scale.y": 0.7;
			case "hitHealth": 0.023;
			case "missHealth": 0.0475;
			case "noteSplashTexture" | "noteSplashHue" | "noteSplashSat" | "noteSplashBrt": "";
			default: null;
		}
	}

	public function set(f:String, v:Dynamic) {
		var ov = PsychProps.noteOv.get(key);
		if (ov == null) PsychProps.noteOv.set(key, ov = {});
		Reflect.setField(ov, f, v);
		if (noteType != null && noteType != "" && (f == "texture" || f == "animSuffix")) {
			var tv = PsychProps.typeOv.get(noteType);
			if (tv == null) PsychProps.typeOv.set(noteType, tv = {});
			Reflect.setField(tv, f, v);
		}
	}
}

/** El `game` que ven los runHaxeCode de Psych. */
class PsychGame implements IHScriptCustomBehaviour {
	public function new() {}

	public function hget(name:String):Dynamic {
		return switch (name) {
			case "getLuaObject": function(tag:String, ?a:Bool):Dynamic {
				var o = PsychProps.objects.get(tag);
				if (o == null) { // Psych devolveria null y el script fallaria; un sprite suelto evita abortar el resto
					var d = new FlxSprite();
					PsychProps.objects.set(tag, d);
					return d;
				}
				return o;
			};
			case "notes": {members: PsychProps.group("notes"), length: PsychProps.group("notes").length};
			case "unspawnNotes": PsychProps.group("unspawnNotes");
			case "variables": {
				get: (k:String) -> PsychProps.vars.get(k),
				set: (k:String, v:Dynamic) -> { PsychProps.vars.set(k, v); return v; },
				exists: (k:String) -> PsychProps.vars.exists(k),
				remove: (k:String) -> PsychProps.vars.remove(k)
			};
			case "callOnHScript": (f:String, ?a:Array<Dynamic>) -> null;
			case "callOnLuas": (f:String, ?args:Array<Dynamic>) -> PsychLuaScript.callAll(f, args);
			case "setOnLuas": (k:String, v:Dynamic) -> PsychLuaScript.setAll(k, v);
			case "initLuaShader": (n:String, ?v:Int) -> true;
			case "createRuntimeShader": function(n:String):Dynamic {
				return PsychProps.shaderFor(n);
			};
			case "camOther": PsychProps.camOther;
			case "opponentStrums": {members: PsychProps.group("opponentStrums"), length: PsychProps.group("opponentStrums").length};
			case "playerStrums": {members: PsychProps.group("playerStrums"), length: PsychProps.group("playerStrums").length};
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


/** Envuelve un HealthIcon para scripts de Haxe de Psych: changeIcon(nombre) -> setIcon(nombre) de Codename. */
class PsychIconProxy implements IHScriptCustomBehaviour {
	var ic:Dynamic;
	public function new(i:Dynamic) ic = i;
	public function hget(name:String):Dynamic {
		if (name == "changeIcon") return function(n:String) { try ic.setIcon(n) catch (e) {} };
		return Reflect.getProperty(ic, name);
	}
	public function hset(name:String, val:Dynamic):Dynamic {
		Reflect.setProperty(ic, name, val);
		return val;
	}
}
