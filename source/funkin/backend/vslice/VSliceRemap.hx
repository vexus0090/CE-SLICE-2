package funkin.backend.vslice;

using StringTools;

/**
 * Describes how the files of a FNF V-Slice mod map into the Codename Engine asset layout.
 *
 * - `renames`: Codename path -> real path inside the V-Slice mod (the file is served as is, just under another name).
 * - `generated`: Codename path -> text content generated from V-Slice data (characters, stages, levels, charts...).
 *
 * Keys are always lowercase. This class doesn't touch the file system, so it can be tested on its own.
 */
class VSliceRemap {
	public var renames:Map<String, String> = [];
	public var generated:Map<String, String> = [];
	/** Original-case Codename path of every generated file, used for listings. */
	public var generatedNames:Map<String, String> = [];
	/** Songs found in the mod (V-Slice ids). */
	public var songs:Array<String> = [];
	/** Non fatal problems found while converting, for logging. */
	public var warnings:Array<String> = [];

	/** Folders of V-Slice (Polymod) asset libraries, mods put files of those libraries inside a folder named like them. */
	static final LIBRARY_FOLDERS:Array<String> = ["shared", "preload", "tutorial", "sserafim", "videos-lib"];

	static final AUDIO_EXTS:Array<String> = ["ogg", "mp3", "wav", "flac"];

	public function new() {}

	static function isLibraryFolder(name:String):Bool {
		name = name.toLowerCase();
		if (LIBRARY_FOLDERS.contains(name)) return true;
		return ~/^week(end)?\d+$/.match(name);
	}

	/**
	 * Maps a path from a V-Slice mod to the path Codename expects.
	 * Returns the same path when no change is needed.
	 */
	public static function mapPath(rel:String):String {
		var parts = rel.split("/");
		if (parts.length > 1 && isLibraryFolder(parts[0])) parts.shift();

		if (parts.length == 3 && parts[0].toLowerCase() == "songs") {
			var dot = parts[2].lastIndexOf(".");
			var ext = dot >= 0 ? parts[2].substr(dot + 1).toLowerCase() : "";
			if (AUDIO_EXTS.contains(ext)) parts.insert(2, "song");
		}

		// V-Slice health icons are named "icon-<id>", Codename ones just "<id>".
		if (parts.length == 3 && parts[0].toLowerCase() == "images" && parts[1].toLowerCase() == "icons" && parts[2].toLowerCase().startsWith("icon-"))
			parts[2] = parts[2].substr(5);

		return parts.join("/");
	}

	/**
	 * Builds the mapping.
	 * @param files Every file of the mod, relative to the mod root, with forward slashes.
	 * @param read Reads a text file of the mod (relative path).
	 * @param chartConverter Turns a V-Slice song (id, variation, metadata json, chart json) into Codename files (path -> text).
	 */
	public static function build(files:Array<String>, read:String->String,
			?chartConverter:(String, String, String, String, Map<String, String>) -> Void):VSliceRemap {
		var r = new VSliceRemap();

		var real:Map<String, Bool> = [];
		for (f in files) real.set(f.toLowerCase(), true);

		// distribucion nueva (gameplay/, ui/): se agregan las rutas clasicas como alias
		var source = VSliceNewLayout.aliases(files);
		if (source.iterator().hasNext()) {
			var originalRead = read;
			read = (p) -> originalRead(source.exists(p) ? source.get(p) : p);
			files = files.copy();
			for (v in source.keys()) if (!real.exists(v.toLowerCase())) files.push(v);
		}

		// song id -> variation -> path
		var metas:Map<String, Map<String, String>> = [];
		var charts:Map<String, Map<String, String>> = [];
		var levels:Array<{id:String, path:String}> = [];

		for (f in files) {
			var lower = f.toLowerCase();
			var parts = f.split("/");
			var name = parts[parts.length - 1];
			var isJson = lower.endsWith(".json");

			// V-Slice mods can also use the default library folder name for data
			if (parts.length > 1 && isLibraryFolder(parts[0]) && parts[1].toLowerCase() == "data") {
				parts.shift();
				lower = parts.join("/").toLowerCase();
			}

			if (isJson && parts.length == 4 && parts[0].toLowerCase() == "data" && parts[1].toLowerCase() == "songs") {
				var id = parts[2];
				var base = name.substr(0, name.length - 5);
				if (base.startsWith(id + "-metadata")) {
					var v = base.substr(id.length + "-metadata".length);
					if (!metas.exists(id)) metas.set(id, []);
					metas[id].set(v.startsWith("-") ? v.substr(1) : v, f);
				} else if (base.startsWith(id + "-chart")) {
					var v = base.substr(id.length + "-chart".length);
					if (!charts.exists(id)) charts.set(id, []);
					charts[id].set(v.startsWith("-") ? v.substr(1) : v, f);
				}
				continue;
			}

			if (isJson && parts.length == 3 && parts[0].toLowerCase() == "data") {
				var id = name.substr(0, name.length - 5);
				var kind = parts[1].toLowerCase();
				try {
					switch (kind) {
						case "characters": r.addGenerated('data/characters/$id.xml', VSliceConverters.characterToXml(read(f), id));
						case "stages": r.addGenerated('data/stages/$id.xml', VSliceConverters.stageToXml(read(f), id));
							// un .hx vacio evita que el stage herede el script del stage base de Codename con el mismo id (p. ej. "school")
							if (!real.exists('data/stages/$id.hx'.toLowerCase())) r.addGenerated('data/stages/$id.hx', "");
						case "levels": levels.push({id: id, path: f});
						default:
					}
				} catch (e) r.warnings.push('Could not convert "$f": ${Std.string(e)}');
				continue;
			}

			var mapped = mapPath(f);
			if (mapped != f) {
				var key = mapped.toLowerCase();
				// a real file already living at the destination wins.
				if (!real.exists(key) && !r.renames.exists(key)) r.renames.set(key, f);
			}
		}

		// los alias deben apuntar al archivo que existe de verdad
		for (v => path in source) {
			var key = mapPath(v).toLowerCase();
			if (!real.exists(key) && (!r.renames.exists(key) || r.renames.get(key) == v)) r.renames.set(key, path);
		}

		// Levels become weeks. They need the difficulties of their songs, so they are built once the songs are known.
		for (lv in levels) {
			try {
				var raw = read(lv.path);
				var diffs:Array<String> = [];
				var songList:Array<Dynamic> = cast Reflect.field(haxe.Json.parse(raw), "songs");
				if (songList != null) for (song in songList) {
					var metaPath = metas.exists(song) ? metas[song].get("") : null;
					if (metaPath == null) continue;
					var meta:Dynamic = haxe.Json.parse(read(metaPath));
					var list:Array<String> = meta.playData != null ? meta.playData.difficulties : null;
					if (list != null) for (diff in list) if (!diffs.contains(diff)) diffs.push(diff);
				}
				r.addGenerated('data/weeks/weeks/${lv.id}.xml', VSliceConverters.levelToWeekXml(raw, lv.id, diffs.length > 0 ? diffs : null));
			} catch (e) r.warnings.push('Could not convert "${lv.path}": ${Std.string(e)}');
		}

		for (id => variations in charts) {
			if (!metas.exists(id)) {
				r.warnings.push('Song "$id" has a chart but no metadata file, skipping.');
				continue;
			}
			if (chartConverter == null) continue;
			r.songs.push(id);
			for (variation => chartPath in variations) {
				var metaPath = metas[id].exists(variation) ? metas[id].get(variation) : metas[id].get("");
				if (metaPath == null) continue;
				var out:Map<String, String> = [];
				try {
					chartConverter(id, variation, read(metaPath), read(chartPath), out);
					for (path => content in out) r.addGenerated(path, content);
				} catch (e) r.warnings.push('Could not convert song "$id"${variation == "" ? "" : ' ($variation)'}: ${Std.string(e)}');
			}
		}

		return r;
	}

	function addGenerated(path:String, content:String) {
		var key = path.toLowerCase();
		generated.set(key, content);
		generatedNames.set(key, path);
	}
}
