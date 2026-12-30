package funkin.backend.vslice.api;

/** `funkin.util.PlatformUtil` */
class VSPlatformUtil {
	public static function detectHostPlatform():String
		return #if android "ANDROID" #elseif ios "IOS" #else "WINDOWS" #end;
}

/** `funkin.util.HapticUtil`: sin vibracion, pero sin cortar el script. */
class VSHapticUtil {
	public static function vibrate(?a:Float, ?b:Float, ?c:Float, ?d:Dynamic):Void {}
}

/** `funkin.util.HapticsMode` */
class VSHapticsMode {
	public static var ALL:String = "ALL";
	public static var NOTES_ONLY:String = "NOTES_ONLY";
	public static var NONE:String = "NONE";
}

/** `funkin.data.character.CharacterRegistry`: crea personajes para que un stage los cambie. */
class VSCharacterRegistry {
	public static var instance:VSCharacterRegistry = new VSCharacterRegistry();

	var cache:Map<String, funkin.game.Character> = [];
	var owner:funkin.game.PlayState = null;

	public function new() {}

	public function fetchEntry(id:String):funkin.game.Character {
		var ps = funkin.game.PlayState.instance;
		if (ps == null) return null;
		if (owner != ps) {
			owner = ps;
			cache = [];
		}
		var c = cache.get(id);
		if (c == null) cache.set(id, c = new funkin.game.Character(0, 0, id, true));
		return c;
	}

	public function queryAssets(?type:Dynamic, ?id:Dynamic):Array<Dynamic> return [];
}
