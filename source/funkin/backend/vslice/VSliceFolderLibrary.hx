package funkin.backend.vslice;

#if MOD_SUPPORT
import funkin.backend.assets.ModsFolderLibrary;
import sys.FileSystem;
import sys.io.File;

using StringTools;

/**
 * A mods folder library that serves an FNF V-Slice mod as if it was a Codename Engine mod.
 *
 * Plain files (images, sounds, audio, fonts...) are renamed on the fly to the paths Codename looks for.
 * Data files (characters, stages, levels, songs) are converted and written to a cache folder, that's served in their place.
 */
class VSliceFolderLibrary extends ModsFolderLibrary {
	public var remap:VSliceRemap;

	/** Absolute path of the generated file for each (lowercase) Codename path. */
	var generatedFiles:Map<String, String> = [];
	/** Virtual directory index: lowercase dir -> (name -> isDirectory) */
	var virtualDirs:Map<String, Map<String, Bool>> = [];
	/** Set by `__parseAsset` when the asset being resolved is a generated one. */
	var __generatedHit:String = null;

	/** true si el mod actual es de V-Slice (se reinicia en cada cambio de mod). */
	public static var anyLoaded:Bool = false;

	public function new(basePath:String, libName:String, ?modName:String) {
		super(basePath, libName, modName);
		anyLoaded = true;
		rebuild();
	}

	override function toString():String
		return '(VSliceFolderLibrary: $modName)';

	/**
	 * Scans the mod again and regenerates every converted file.
	 */
	public function rebuild() {
		var files:Array<String> = [];
		scan("", files);

		remap = VSliceRemap.build(files, (rel) -> File.getContent(this.basePath + "/" + rel), VSliceChartConverter.convert);
		for (w in remap.warnings) Logs.warn('[V-Slice] $modName: $w');

		var genRoot = VSliceMod.generatedFolder(modName);
		funkin.backend.utils.CoolUtil.deleteFolder(genRoot);

		generatedFiles = [];
		virtualDirs = [];
		for (key => content in remap.generated) {
			var path = '$genRoot/${remap.generatedNames.get(key)}';
			funkin.backend.utils.CoolUtil.safeSaveFile(path, content, false);
			generatedFiles.set(key, path);
			addVirtual(remap.generatedNames.get(key));
		}
		for (key => src in remap.renames) addVirtual(key);

		var count = 0;
		for (_ in generatedFiles) count++;
		Logs.traceColored([
			Logs.logText('[V-Slice] '),
			Logs.logText('$modName: ', GREEN),
			Logs.logText('${remap.songs.length} song(s), $count converted file(s)')
		], VERBOSE);
	}

	function scan(folder:String, out:Array<String>) {
		var dir = folder == "" ? basePath : '$basePath/$folder';
		var entries:Array<String> = null;
		try entries = FileSystem.readDirectory(dir) catch (e) entries = null;
		if (entries == null) return;
		for (e in entries) {
			if (e.startsWith(".")) continue;
			var rel = folder + e;
			if (FileSystem.isDirectory('$basePath/$rel')) scan(rel + "/", out);
			else out.push(rel);
		}
	}

	function addVirtual(path:String) {
		var parts = path.split("/");
		var dir = "";
		for (i in 0...parts.length) {
			var key = dir.toLowerCase();
			var isDir = i < parts.length - 1;
			var map = virtualDirs.get(key);
			if (map == null) virtualDirs.set(key, map = []);
			map.set(parts[i], isDir);
			dir = dir == "" ? parts[i] : '$dir/${parts[i]}';
		}
	}

	// -- path resolution -----------------------------------------------------------------------------------------

	override function __parseAsset(asset:String):Bool {
		__generatedHit = null;
		if (!super.__parseAsset(asset)) return false;

		while (_parsedAsset.indexOf("//") >= 0) _parsedAsset = StringTools.replace(_parsedAsset, "//", "/");

		// los personajes piden "images/characters/../gameplay/..."
		if (_parsedAsset.indexOf("/../") >= 0) _parsedAsset = haxe.io.Path.normalize(_parsedAsset);

		var key = _parsedAsset.toLowerCase();
		var gen = generatedFiles.get(key);
		if (gen != null) {
			__generatedHit = gen;
			return true;
		}
		var renamed = remap.renames.get(key);
		if (renamed != null) _parsedAsset = renamed;
		return true;
	}

	override function getAssetPath():String {
		if (__generatedHit != null) return __generatedHit;
		return super.getAssetPath();
	}

	// -- listings --------------------------------------------------------------------------------------------------

	override function __getFiles(folder:String, folders:Bool = false):Array<String> {
		var result:Array<String> = super.__getFiles(folder, folders);

		if (!folder.startsWith(prefix)) return result;
		var dir = folder.substr(prefix.length);
		while (dir.endsWith("/")) dir = dir.substr(0, dir.length - 1);

		var virtual = virtualDirs.get(dir.toLowerCase());
		if (virtual != null) for (name => isDir in virtual)
			if (isDir == folders && !result.contains(name)) result.push(name);

		return result;
	}

	override function list(type:String):Array<String> {
		var result = super.list(type);
		for (key => path in remap.generatedNames) result.push(prefix + path);
		for (key => src in remap.renames) result.push(prefix + key);
		return result;
	}
}
#end
