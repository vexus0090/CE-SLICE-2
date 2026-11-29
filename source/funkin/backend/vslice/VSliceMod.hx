package funkin.backend.vslice;

#if MOD_SUPPORT
import funkin.backend.utils.SysZip;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

using StringTools;

/**
 * Detection and preparation of FNF V-Slice (Polymod) mods.
 */
class VSliceMod {
	/** Where converted/extracted data of V-Slice mods is stored. */
	public static var cacheRoot:String = "./.vslice_cache/";

	/**
	 * Whether a folder is a V-Slice mod instead of a Codename one.
	 */
	public static function isVSliceFolder(path:String):Bool {
		if (!FileSystem.exists(path) || !FileSystem.isDirectory(path)) return false;
		// _polymod_meta.json es la marca de un mod V-Slice: gana aunque el motor haya generado un modpack.ini
		if (FileSystem.exists('$path/_polymod_meta.json') || FileSystem.exists('$path/_polymod_metadata.txt')) return true;
		// Codename mods can have their own config; they take priority.
		if (FileSystem.exists('$path/data/config/modpack.ini')) return false;
		for (dir in ["data/songs", "data/levels", "data/characters", "data/stages"])
			if (FileSystem.exists('$path/$dir') && hasJson('$path/$dir')) return true;
		return false;
	}

	static function hasJson(dir:String):Bool {
		try {
			for (e in FileSystem.readDirectory(dir)) {
				var full = '$dir/$e';
				if (FileSystem.isDirectory(full)) {
					if (hasJson(full)) return true;
				} else if (e.toLowerCase().endsWith(".json")) return true;
			}
		} catch (e) {}
		return false;
	}

	/**
	 * Whether a zip holds a V-Slice mod (either at its root or inside a single top level folder).
	 */
	public static function isVSliceZip(zipPath:String):Bool {
		return findZipRoot(zipPath) != null;
	}

	/**
	 * Returns the prefix ("" or "folder/") where the V-Slice mod lives inside a zip, or null if it isn't a V-Slice mod.
	 */
	static function findZipRoot(zipPath:String):Null<String> {
		var zip:SysZip = null;
		try {
			zip = SysZip.openFromFile(zipPath);
			var hasCodenameConfig = false;
			var root:Null<String> = null;
			for (entry in zip.entries) {
				var name = entry.fileName.replace("\\", "/");
				var lower = name.toLowerCase();
				if (lower.endsWith("data/config/modpack.ini")) hasCodenameConfig = true;
				if (lower.endsWith("_polymod_meta.json") || lower.endsWith("_polymod_metadata.txt")) {
					var prefix = name.substr(0, name.length - (lower.endsWith("_polymod_meta.json") ? 18 : 22));
					// only accept the root or a single wrapper folder
					if (prefix == "" || prefix.indexOf("/") == prefix.length - 1) {
						if (root == null || prefix.length < root.length) root = prefix;
					}
				}
			}
			zip.dispose();
			if (hasCodenameConfig) return null;
			return root;
		} catch (e) {
			if (zip != null) try zip.dispose() catch (_) {}
			return null;
		}
	}

	/**
	 * Extracts a V-Slice zip mod into the cache and returns the folder it was extracted to.
	 */
	public static function extractZip(zipPath:String, modName:String):Null<String> {
		var prefix = findZipRoot(zipPath);
		if (prefix == null) return null;

		var dest = absolute(cacheRoot + safeName(modName) + "/src");
		var stamp = '$dest/.source_stamp';
		var stat = FileSystem.stat(zipPath);
		var currentStamp = '${stat.size}:${stat.mtime.getTime()}';
		if (FileSystem.exists(stamp) && File.getContent(stamp) == currentStamp) return dest;

		funkin.backend.utils.CoolUtil.deleteFolder(dest);
		var zip = SysZip.openFromFile(zipPath);
		for (entry in zip.entries) {
			var name = entry.fileName.replace("\\", "/");
			if (name.endsWith("/") || !name.startsWith(prefix)) continue;
			var rel = name.substr(prefix.length);
			if (rel == "") continue;
			funkin.backend.utils.CoolUtil.safeSaveFile('$dest/$rel', zip.unzipEntry(entry), false);
		}
		zip.dispose();
		File.saveContent(stamp, currentStamp);
		return dest;
	}

	/**
	 * Folder where the generated (converted) files of a mod are written.
	 */
	public static function generatedFolder(modName:String):String
		return absolute(cacheRoot + safeName(modName) + "/gen");

	static function safeName(name:String):String
		return ~/[^a-zA-Z0-9_\-\.]/g.replace(name, "_");

	static function absolute(path:String):String
		return Path.removeTrailingSlashes(FileSystem.absolutePath(path));
}
#end
