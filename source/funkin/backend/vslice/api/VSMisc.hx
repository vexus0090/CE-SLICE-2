package funkin.backend.vslice.api;

import flixel.tweens.FlxTween;

/** Gives `.hxc` scripts access to the loaded V-Slice modules (`ModuleHandler.getModule("id")`). */
class ModuleHandler {
	public static var modules:Array<Dynamic> = [];
	public static function getModule(id:String):Dynamic {
		// el cambio de estilo de notas no existe en Codename: se devuelve un modulo que no hace nada
		if (id == "SwappingNotestyles") return {scriptCall: function(?n:String, ?a:Array<Dynamic>):Dynamic return null};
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
}

/** Estilos de notas de V-Slice: no existen en Codename; solo se listan los de fabrica para que los eventos no revienten. */
class NoteStyleRegistry {
	public static var instance:NoteStyleRegistry = new NoteStyleRegistry();
	public function new() {}
	public function listEntryIds():Array<String> return [];
	public function fetchEntry(id:String):Dynamic return null;
	public function fetchDefault():Dynamic return null;
}
class NoteStyle {}
class Strumline {
	public static inline var KEY_COUNT:Int = 4;
	public static var DIRECTIONS:Array<String> = ["LEFT", "DOWN", "UP", "RIGHT"];
}
class StrumlineNote {}
class NoteSprite {}

class PolymodErrorHandler {
	public static function error(msg:String) Logs.error('[V-Slice] $msg');
	public static function warning(msg:String) Logs.warn('[V-Slice] $msg');
}

/** Placeholders so imports resolve; real behaviour is covered by Codename's own classes. */
class BaseCharacter {}
class OptionsState {}
class SongEventRegistry {}
class StageProp {}

/** Tipo principal del modulo: importar VSMisc importa todas las clases de este archivo. */
class VSMisc {}
