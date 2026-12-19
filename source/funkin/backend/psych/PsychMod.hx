package funkin.backend.psych;

#if MOD_SUPPORT
import sys.FileSystem;

using StringTools;

/** Deteccion de mods de Psych Engine (carpetas). */
class PsychMod {
	public static var cacheRoot:String = "./.psych_cache/";

	/** arrowSkin / splashSkin del chart de cada cancion (en minusculas). */
	public static var skins:Map<String, String> = [];

	public static function isPsychFolder(path:String):Bool {
		if (!FileSystem.exists(path) || !FileSystem.isDirectory(path)) return false;
		if (FileSystem.exists('$path/_polymod_meta.json')) return false;
		// En Codename los personajes y weeks viven en data/; en Psych, en la raiz y en json
		return FileSystem.exists('$path/pack.json') || hasJson('$path/characters') || hasJson('$path/weeks');
	}

	static function hasJson(dir:String):Bool {
		if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return false;
		for (e in FileSystem.readDirectory(dir))
			if (e.toLowerCase().endsWith(".json")) return true;
		return false;
	}

	public static function generatedFolder(modName:String):String
		return FileSystem.absolutePath(cacheRoot + ~/[^a-zA-Z0-9_\-\.]/g.replace(modName, "_"));
}
#end
