package funkin.backend.vslice.api;

import flixel.tweens.FlxTween;
import flixel.math.FlxMath;

/** Gives `.hxc` scripts access to the loaded V-Slice modules (`ModuleHandler.getModule("id")`). */
class ModuleHandler {
	public static var modules:Array<Dynamic> = [];
	static var __warnedMissing:Map<String, Bool> = [];
	public static function getModule(id:String):Dynamic {
		var r:Dynamic = __find(id);
		if (r == null && !__warnedMissing.exists(id)) {
			__warnedMissing.set(id, true);
			Logs.warn('[V-Slice] modulo "$id" no encontrado (falta su .hxc)');
		}
		return r;
	}
	static function __find(id:String):Dynamic {
		// el cambio de estilo de notas no existe en Codename: se devuelve un modulo que no hace nada
		if (id == "SwappingNotestyles") return {scriptCall: function(?n:String, ?a:Array<Dynamic>):Dynamic {
			var sid:String = a != null && a.length > 0 ? Std.string(a[0]) : "funkin";
			switch (n) {
				case "swapPlayerStrumlines": VSNoteStyle.swap("player", sid);
				case "swapOpponentStrumlines": VSNoteStyle.swap("opponent", sid);
				case "swapStrumlines": VSNoteStyle.swap("both", sid);
			}
			return null;
		}};
		for (m in modules) {
			var mid:Dynamic = null;
			try { mid = Reflect.getProperty(m, "moduleId"); } catch (e) {}
			if (mid == null) try { mid = cast(m, hscript.IHScriptCustomClassBehaviour).hget("moduleId"); } catch (e) {}
			if (mid == id) return m;
		}
		return null;
	}
	public static function activateModule(id:String) { var m = getModule(id); if (m != null) try { cast(m, hscript.IHScriptCustomClassBehaviour).hset("active", true); } catch (e) {} }
	public static function deactivateModule(id:String) { var m = getModule(id); if (m != null) try { cast(m, hscript.IHScriptCustomClassBehaviour).hset("active", false); } catch (e) {} }
}

class CharacterType {
	public static inline var BF:String = "bf";
	public static inline var DAD:String = "dad";
	public static inline var GF:String = "gf";
	public static inline var OTHER:String = "other";
}

class CharacterDataParser {
	public static function fetchCharacter(id:String):Dynamic return null;
	public static function listCharacterIds():Array<String> return [];
}

class SongEventSchema {
	public var fields:Array<Dynamic>;
	public function new(?fields:Array<Dynamic>) this.fields = fields == null ? [] : fields;
	public static function makeEnum(vals:Dynamic):Dynamic return vals;
}

class SongEventFieldType {
	public static inline var STRING:String = "string";
	public static inline var INTEGER:String = "integer";
	public static inline var FLOAT:String = "float";
	public static inline var BOOL:String = "bool";
	public static inline var ENUM:String = "enum";
}

class ReflectUtil {
	public static function hasField(o:Dynamic, f:String):Bool return o != null && Reflect.hasField(o, f);
	public static function getField(o:Dynamic, f:String):Dynamic return o == null ? null : Reflect.getProperty(o, f);
	public static function setField(o:Dynamic, f:String, v:Dynamic) if (o != null) Reflect.setProperty(o, f, v);
}

class FlxTweenUtil {
	static function setTweensOf(o:Dynamic, v:Bool) {
		FlxTween.globalManager.forEach(function(t:FlxTween) {
			try {
				var f:Dynamic = Reflect.field(t, "isTweenOf");
				if (Reflect.isFunction(f) && Reflect.callMethod(t, f, [o]) == true) t.active = v;
			} catch (e) {}
		});
	}
	public static function pauseTweensOf(o:Dynamic) setTweensOf(o, false);
	public static function resumeTweensOf(o:Dynamic) setTweensOf(o, true);
	public static function pauseAllTweens() FlxTween.globalManager.forEach(t -> t.active = false);
	public static function resumeAllTweens() FlxTween.globalManager.forEach(t -> t.active = true);
}

class Preferences {
	public static var flashingLights:Bool = true;
	public static var downscroll:Bool = false;
	public static var naughtyness:Bool = true;
	public static var cameraZoomOnBeat:Bool = true;
	public static var autoPause:Bool = true;
	public static var debugDisplay:Bool = false;
	public static var zoomCamera:Bool = true;
	public static var ghostTapping:Bool = true;

	// los .hxc llaman a los getters directamente (`Preferences.get_downscroll()`)
	public static function get_downscroll():Bool return downscroll;
	public static function get_flashingLights():Bool return flashingLights;
	public static function get_naughtyness():Bool return naughtyness;
	public static function get_cameraZoomOnBeat():Bool return cameraZoomOnBeat;
	public static function get_autoPause():Bool return autoPause;
	public static function get_debugDisplay():Bool return debugDisplay;
	public static function get_zoomCamera():Bool return zoomCamera;
	public static function get_ghostTapping():Bool return ghostTapping;

	/** Copia las opciones reales de Codename a las de V-Slice (los scripts .hxc las leen como Preferences.downscroll, etc.). */
	public static function sync(?state:funkin.game.PlayState):Void {
		downscroll = funkin.options.Options.downscroll;
		try {
			if (state != null && state.camHUD != null) downscroll = state.camHUD.downscroll;
		} catch (e:Dynamic) {}
		naughtyness = funkin.options.Options.naughtyness;
		cameraZoomOnBeat = funkin.options.Options.camZoomOnBeat;
		zoomCamera = funkin.options.Options.camZoomOnBeat;
		autoPause = funkin.options.Options.autoPause;
		ghostTapping = funkin.options.Options.ghostTapping;
		flashingLights = funkin.options.Options.flashingMenu;
	}
}

/** `Save.instance.modOptions.get("Mod").get("opcion")`: no hay opciones guardadas, todo devuelve null (los scripts usan su valor por defecto). */
class Save {
	public static var instance:SaveData = new SaveData();
}

class SaveData {
	public var modOptions:Map<String, Map<String, Dynamic>> = [];
	public var options:Dynamic = {};
	public function new() {}
	public function hasBeenInTrial(?_):Bool return false;
	public function flush():Void {}
}

/** Estilos de notas de V-Slice: no existen en Codename; solo se listan los de fabrica para que los eventos no revienten. */
class NoteStyleRegistry {
	public static var instance:NoteStyleRegistry = new NoteStyleRegistry();
	public function new() {}
	public function listEntryIds():Array<String> return VSNoteStyle.ids();
	public function fetchEntry(id:String):Dynamic return VSNoteStyle.fetch(id);
	public function fetchDefault():Dynamic return VSNoteStyle.fetch("funkin");
	public function restyleAll(id:String):Void VSNoteStyle.restyleAll(id);
}
class NoteStyle {}
class Strumline {
	public static inline var KEY_COUNT:Int = 4;
	public static var DIRECTIONS:Array<String> = ["LEFT", "DOWN", "UP", "RIGHT"];
}
class StrumlineNote {}
class NoteSprite {}

/** funkin.util.MathUtil de V-Slice. */
class VSMathUtil {
	public static function lerp(base:Float, target:Float, ratio:Float):Float return base + ratio * (target - base);
	public static function smoothLerpPrecision(base:Float, target:Float, deltaTime:Float, halfLife:Float, ?precision:Float):Float {
		if (precision == null) precision = 1 / 100;
		if (base == target) return target;
		var r:Float = lerp(target, base, Math.pow(2, -deltaTime / halfLife));
		if (Math.abs(r - target) < (precision * target)) r = target;
		return r;
	}
	public static function smoothLerpDecay(base:Float, target:Float, deltaTime:Float, halfLife:Float, ?precision:Float):Float return smoothLerpPrecision(base, target, deltaTime, halfLife, precision);
	public static function clamp(v:Float, lo:Float, hi:Float):Float return v < lo ? lo : (v > hi ? hi : v);
	public static function sign(v:Float):Int return v > 0 ? 1 : (v < 0 ? -1 : 0);
	public static function snap(v:Float, step:Float):Float return step == 0 ? v : Math.round(v / step) * step;
	public static function roundDecimal(v:Float, digits:Int):Float {
		var m:Float = Math.pow(10, digits);
		return Math.round(v * m) / m;
	}
	public static function gcd(a:Int, b:Int):Int {
		while (b != 0) { var t:Int = b; b = a % b; a = t; }
		return a;
	}
	public static function inverseLerp(a:Float, b:Float, v:Float):Float return b == a ? 0 : (v - a) / (b - a);
	public static function max(a:Float, b:Float):Float return a > b ? a : b;
	public static function min(a:Float, b:Float):Float return a < b ? a : b;
}

/** funkin.util.Constants de V-Slice (valores de fabrica). */
class Constants {
	public static var VERSION:String = "0.7.0";
	public static var MS_PER_SEC:Int = 1000;
	public static var SECS_PER_MIN:Int = 60;
	public static var MS_PER_MIN:Int = 60000;
	public static var STEPS_PER_BEAT:Int = 4;
	public static var BEATS_PER_MEASURE:Int = 4;
	public static var STEPS_PER_MEASURE:Int = 16;
	public static var DEFAULT_BPM:Float = 100;
	public static var PIXELS_PER_MS:Float = 0.45;
	public static var HIT_WINDOW_MS:Float = 160;
	public static var DEFAULT_CHARACTER:String = "bf";
	public static var DEFAULT_STAGE:String = "mainStage";
	public static var DEFAULT_SONG:String = "tutorial";
	public static var DEFAULT_DIFFICULTY:String = "normal";
	public static var DEFAULT_VARIATION:String = "default";
	public static var DEFAULT_NOTE_STYLE:String = "funkin";
	public static var DEFAULT_HEALTH_ICON:String = "face";
	public static var HEALTH_MIN:Float = 0;
	public static var HEALTH_STARTING:Float = 1;
	public static var HEALTH_MAX:Float = 2;
	public static var HEALTH_SICK_BONUS:Float = 0.033;
	public static var HEALTH_GOOD_BONUS:Float = 0.015;
	public static var HEALTH_BAD_BONUS:Float = 0;
	public static var HEALTH_SHIT_BONUS:Float = -0.03;
	public static var HEALTH_MISS_PENALTY:Float = 0.0475;
	public static var HEALTH_HOLD_BONUS_PER_SECOND:Float = 0.25;
	public static var PIXEL_ART_SCALE:Float = 6;
	public static var COLOR_HEALTH_BAR_RED:Int = 0xFFFF0000;
	public static var COLOR_HEALTH_BAR_GREEN:Int = 0xFF66FF33;
	public static var SICK_THRESHOLD:Float = 45;
	public static var GOOD_THRESHOLD:Float = 90;
	public static var BAD_THRESHOLD:Float = 135;
	public static var SHIT_THRESHOLD:Float = 160;
}

/** funkin.util.SortUtil de V-Slice. */
class SortUtil {
	static function num(o:Dynamic, names:Array<String>):Float {
		for (n in names) {
			var v:Dynamic = null;
			try v = Reflect.getProperty(o, n) catch (e:Dynamic) {}
			if (v != null) return v;
		}
		return 0;
	}
	public static function byStrumtime(order:Int, a:Dynamic, b:Dynamic):Int {
		var x:Float = num(a, ["strumTime", "time"]);
		var y:Float = num(b, ["strumTime", "time"]);
		var r:Int = x < y ? -1 : (x > y ? 1 : 0);
		return order * r;
	}
	public static function byZIndex(order:Int, a:Dynamic, b:Dynamic):Int {
		var x:Float = num(a, ["zIndex"]);
		var y:Float = num(b, ["zIndex"]);
		var r:Int = x < y ? -1 : (x > y ? 1 : 0);
		return order * r;
	}
	public static function alphabetically(a:String, b:String):Int {
		a = a.toUpperCase();
		b = b.toUpperCase();
		return a < b ? -1 : (a > b ? 1 : 0);
	}
	public static function defaultsThenAlphabetically(defaults:Array<String>, a:String, b:String):Int {
		var ia:Int = defaults.indexOf(a);
		var ib:Int = defaults.indexOf(b);
		if (ia >= 0 && ib >= 0) return ia < ib ? -1 : (ia > ib ? 1 : 0);
		if (ia >= 0) return -1;
		if (ib >= 0) return 1;
		return alphabetically(a, b);
	}
}

/** funkin.util.EaseUtil de V-Slice. */
class EaseUtil {
	public static function stepped(steps:Int):Float->Float {
		return function(t:Float):Float return Math.floor(t * steps) / steps;
	}
}

/** funkin.play.scoring.Scoring de V-Slice (sistema legacy simplificado). */
class Scoring {
	public static inline var PBOT1_MAX_SCORE:Int = 500;
	public static inline var PBOT1_MISS_SCORE:Int = -100;
	public static function judgeNote(msTiming:Float, ?system:Dynamic):String {
		var a:Float = Math.abs(msTiming);
		if (a <= Constants.SICK_THRESHOLD) return "sick";
		if (a <= Constants.GOOD_THRESHOLD) return "good";
		if (a <= Constants.BAD_THRESHOLD) return "bad";
		if (a <= Constants.SHIT_THRESHOLD) return "shit";
		return "miss";
	}
	public static function scoreNote(msTiming:Float, ?system:Dynamic):Int {
		switch (judgeNote(msTiming, system)) {
			case "sick": return 350;
			case "good": return 200;
			case "bad": return 100;
			case "shit": return 50;
			default: return PBOT1_MISS_SCORE;
		}
	}
}

/** Registros de V-Slice (SongRegistry, StageRegistry, ...): vacios, solo para que `Registry.instance.listEntryIds()` no reviente. */
class VSRegistry {
	public static var instance:VSRegistry = new VSRegistry();
	public function new() {}
	public function listEntryIds():Array<String> return [];
	public function listBaseGameEntryIds():Array<String> return [];
	public function listModdedEntryIds():Array<String> return [];
	public function hasEntry(id:String):Bool return false;
	public function fetchEntry(id:String, ?v:Dynamic):Dynamic return null;
	public function fetchEntryOrDefault(id:String):Dynamic return null;
	public function fetchDefault():Dynamic return null;
}

/** NoteKindManager de V-Slice: los kinds los resuelve VSliceScript, aqui solo hay consultas vacias. */
class NoteKindManager {
	public static function getNoteKind(id:String):Dynamic return null;
	public static function getNoteKinds():Array<Dynamic> return [];
	public static function getNoteKindNames():Array<String> return [];
}

/** funkin.FunkinMemory: la cache real la maneja Codename; aqui solo se precargan texturas. */
class FunkinMemory {
	public static function cacheTexture(key:String):Void {
		try { var k:String = VSliceConverters.stripLibrary(key); if (Assets.exists(Paths.image(k))) Paths.image(k); } catch (e:Dynamic) {}
	}
	public static function cacheSound(?key:String):Void {}
	public static function permanentCacheSound(?key:String):Void {}
	public static function permanentCacheTexture(?key:String):Void cacheTexture(key);
	public static function cacheNoteStyle(?style:Dynamic):Void {}
	public static function initialCache():Void {}
	public static function purgeCache(?gc:Bool):Void {}
	public static function purgeTextureCache():Void {}
	public static function purgeSoundCache():Void {}
	public static function preparePurgeTextureCache():Void {}
	public static function preparePurgeSoundCache():Void {}
	public static function clearFreeplay():Void {}
	public static function clearStickers():Void {}
	public static function isTextureCached(key:String):Bool return false;
	public static function getCachedGraphic(path:String):Dynamic return null;
}

class PolymodErrorHandler {
	public static function error(msg:String) Logs.error('[V-Slice] $msg');
	public static function warning(msg:String) Logs.warn('[V-Slice] $msg');
	public static function showAlert(title:String, msg:String) Logs.error('[V-Slice] $title: $msg');
}

/** Placeholders so imports resolve; real behaviour is covered by Codename's own classes. */
class BaseCharacter {}
class OptionsState {}
class SongEventRegistry {}
/** `new StageProp()` de V-Slice: sprite de stage con nombre (los scripts crean reflejos y luego `addProp`). */
class StageProp extends VSFunkinSprite {
	public var propName:String;
	public function new(?x:Float = 0, ?y:Float = 0) super(x, y);
}

/** funkin.play.PlayStatePlaylist */
class PlayStatePlaylist {
	public static var isStoryMode(get, set):Bool;
	static function get_isStoryMode():Bool return funkin.game.PlayState.isStoryMode;
	static function set_isStoryMode(v:Bool):Bool return funkin.game.PlayState.isStoryMode = v;
	public static var campaignScore:Int = 0;
	public static var campaignTitle:String = "";
	public static var campaignDifficulty:String = "normal";
	public static var playlistSongIds:Array<String> = [];
	public static var currentSongIndex:Int = 0;
}

/** thx.Objects (solo lo que usan los .hxc). */
class Objects {
	public static function shallowCombine(a:Dynamic, b:Dynamic):Dynamic {
		var o:Dynamic = {};
		if (a != null) for (f in Reflect.fields(a)) Reflect.setField(o, f, Reflect.field(a, f));
		if (b != null) for (f in Reflect.fields(b)) Reflect.setField(o, f, Reflect.field(b, f));
		return o;
	}
}

/** Tipo principal del modulo: importar VSMisc importa todas las clases de este archivo. */
class VSMisc {}


/** `obj.zIndex` de V-Slice: los sprites nativos de Codename (props del stage) no tienen ese campo, asi que se guarda aparte. */
class VSZ {
	static var map:haxe.ds.ObjectMap<{}, Float> = new haxe.ds.ObjectMap();

	public static function get(o:Dynamic):Dynamic {
		if (o == null) return 0;
		if (Std.isOfType(o, VSFunkinSprite)) return Reflect.getProperty(o, "zIndex");
		var v = map.get(cast o);
		return v == null ? 0 : v;
	}

	public static function set(o:Dynamic, v:Dynamic):Dynamic {
		if (o == null) return v;
		if (Std.isOfType(o, VSFunkinSprite)) { Reflect.setProperty(o, "zIndex", v); return v; }
		map.set(cast o, Std.parseFloat(Std.string(v)));
		return v;
	}
}


/** `funkin.util.Sequence` de V-Slice: lista de {time (segundos), callback} que se disparan en orden. */
class Sequence {
	public var running:Bool = true;
	var data:Array<Dynamic>;
	var t:Float = 0;
	var idx:Int = 0;
	var finished:Bool = false;

	public function new(d:Array<Dynamic>) {
		data = d == null ? [] : d.copy();
		data.sort(function(a:Dynamic, b:Dynamic) return Reflect.field(a, "time") < Reflect.field(b, "time") ? -1 : 1);
		flixel.FlxG.signals.preUpdate.add(update);
	}

	function update():Void {
		if (!running || finished) return;
		t += flixel.FlxG.elapsed;
		while (idx < data.length && Reflect.field(data[idx], "time") <= t) {
			var cb:Dynamic = Reflect.field(data[idx], "callback");
			idx++;
			if (cb != null) Reflect.callMethod(null, cb, []);
		}
		if (idx >= data.length) destroy();
	}

	public function destroy():Void {
		finished = true;
		flixel.FlxG.signals.preUpdate.remove(update);
	}
}
