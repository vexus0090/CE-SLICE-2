package funkin.backend.psych;

#if MOD_SUPPORT
import funkin.backend.assets.ModsFolderLibrary;
import haxe.Json;
import sys.FileSystem;
import sys.io.File;

using StringTools;

/** Sirve un mod de Psych Engine como si fuera un mod de Codename (renombra rutas y convierte datos). */
class PsychFolderLibrary extends ModsFolderLibrary {
	/** true si el mod actual es de Psych (se reinicia en cada cambio de mod). */
	public static var anyLoaded:Bool = false;

	/** ruta Codename en minusculas -> ruta real absoluta */
	var mapped:Map<String, String> = [];
	var mappedNames:Map<String, String> = [];
	var virtualDirs:Map<String, Map<String, Bool>> = [];
	var __hit:String = null;

	public function new(basePath:String, libName:String, ?modName:String) {
		super(basePath, libName, modName);
		anyLoaded = true;
		rebuild();
	}

	override function toString():String
		return '(PsychFolderLibrary: $modName)';

	public function rebuild() {
		mapped = [];
		mappedNames = [];
		virtualDirs = [];
		var files:Array<String> = [];
		scan("", files);

		var gen = PsychMod.generatedFolder(modName);
		funkin.backend.utils.CoolUtil.deleteFolder(gen);
		function read(f:String) return File.getContent('${this.basePath}/$f');
		function write(path:String, content:String) {
			funkin.backend.utils.CoolUtil.safeSaveFile('$gen/$path', content, false);
			map(path, '$gen/$path');
		}

		var lower:Map<String, String> = [for (f in files) f.toLowerCase() => f];

		for (f in files) {
			var p = f.split("/");
			var name = p[p.length - 1];
			var base = name.substr(0, name.lastIndexOf("."));
			try {
				if (p.length == 2 && p[0] == "characters" && name.endsWith(".json"))
					write('data/characters/$base.xml', PsychConverters.characterToXml(read(f), base));
				else if (p.length == 2 && p[0] == "stages" && name.endsWith(".json")) {
					write('data/stages/$base.xml', PsychConverters.stageToXml(read(f), base));
					write('data/stages/$base.hx', ""); // que no herede el script de un stage base
				} else if (p.length == 2 && p[0] == "weeks" && name.endsWith(".json"))
					write('data/weeks/weeks/$base.xml', PsychConverters.weekToXml(read(f), base));
				else if (p.length == 3 && p[0] == "songs" && name.endsWith(".ogg"))
					map('songs/${p[1]}/song/$name', '${this.basePath}/$f');
				else if (p.length == 3 && p[0] == "data" && name.endsWith(".json") && base != "events") {
					var song = p[1];
					if (!base.toLowerCase().startsWith(song.toLowerCase())) continue;
					var diff = base.substr(song.length);
					diff = diff.startsWith("-") ? diff.substr(1) : "normal";
					var raw = read(f);
					map('songs/$song/charts/$diff.json', '${this.basePath}/$f');
					var ev = lower.get('data/$song/events.json'.toLowerCase());
					// si hay varias dificultades, los eventos salen de la ultima convertida
					write('songs/$song/events.json', PsychConverters.events(raw, ev != null ? read(ev) : null));
					var d:Dynamic = Json.parse(raw);
					if (d.song != null && !(d.song is String)) d = d.song;
					if (d.arrowSkin != null && Std.string(d.arrowSkin) != "") PsychMod.skins.set(song.toLowerCase(), Std.string(d.arrowSkin));
					write('songs/$song/meta.json', Json.stringify({name: song, bpm: d.bpm, needsVoices: d.needsVoices != false}));
				} else if ((p.length == 2 && p[0] == "images" || p.length == 3 && p[0] == "images" && p[1] == "noteSkins") && base == "NOTE_assets" && (name.endsWith(".png") || name.endsWith(".xml"))) {
					// Psych carga NOTE_assets como skin por defecto; Codename usa game/notes/default
					var ext = name.substr(name.lastIndexOf("."));
					if (p.length == 2 || !mapped.exists('images/game/notes/default$ext'.toLowerCase()))
						map('images/game/notes/default$ext', '${this.basePath}/$f');
				} else if (p.length == 3 && p[0] == "images" && p[1] == "icons" && name.startsWith("icon-"))
					map('images/icons/${name.substr(5)}', '${this.basePath}/$f');
			} catch (e) Logs.warn('[Psych] no se pudo convertir "$f": ${Std.string(e)}');
		}
	}

	function scan(folder:String, out:Array<String>) {
		for (e in FileSystem.readDirectory(folder == "" ? basePath : '$basePath/$folder')) {
			if (e.startsWith(".")) continue;
			var rel = folder + e;
			if (FileSystem.isDirectory('$basePath/$rel')) scan(rel + "/", out);
			else out.push(rel);
		}
	}

	function map(path:String, real:String) {
		var key = path.toLowerCase();
		mapped.set(key, FileSystem.absolutePath(real));
		mappedNames.set(key, path);
		var parts = path.split("/");
		var dir = "";
		for (i in 0...parts.length) {
			var m = virtualDirs.get(dir.toLowerCase());
			if (m == null) virtualDirs.set(dir.toLowerCase(), m = []);
			m.set(parts[i], i < parts.length - 1);
			dir = dir == "" ? parts[i] : '$dir/${parts[i]}';
		}
	}

	override function __parseAsset(asset:String):Bool {
		__hit = null;
		if (!super.__parseAsset(asset)) return false;
		__hit = mapped.get(_parsedAsset.toLowerCase());
		return true;
	}

	override function getAssetPath():String
		return __hit != null ? __hit : super.getAssetPath();

	override function __getFiles(folder:String, folders:Bool = false):Array<String> {
		var result:Array<String> = super.__getFiles(folder, folders);
		if (!folder.startsWith(prefix)) return result;
		var dir = folder.substr(prefix.length);
		while (dir.endsWith("/")) dir = dir.substr(0, dir.length - 1);
		var v = virtualDirs.get(dir.toLowerCase());
		if (v != null) for (name => isDir in v)
			if (isDir == folders && !result.contains(name)) result.push(name);
		return result;
	}

	override function list(type:String):Array<String> {
		var result = super.list(type);
		for (path in mappedNames) result.push(prefix + path);
		return result;
	}
}
#end
