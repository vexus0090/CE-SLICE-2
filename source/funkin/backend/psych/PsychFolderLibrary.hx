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

		// icono y color de cada cancion (weeks de Psych) para el freeplay
		var songInfo:Map<String, {icon:String, color:String}> = [];
		for (f in files) {
			var p = f.split("/");
			if (p.length != 2 || p[0] != "weeks" || !f.endsWith(".json")) continue;
			try {
				var wd:Dynamic = Json.parse(read(f));
				var fc:Array<Dynamic> = wd.freeplayColor;
				var songsArr:Array<Dynamic> = wd.songs;
				if (songsArr == null) continue;
				for (sg in songsArr) {
					var col:Array<Dynamic> = (sg.length > 2 && (sg[2] is Array)) ? sg[2] : fc;
					var hex:String = null;
					if (col != null && col.length >= 3)
						hex = "#" + StringTools.hex(Std.int(col[0]), 2) + StringTools.hex(Std.int(col[1]), 2) + StringTools.hex(Std.int(col[2]), 2);
					songInfo.set(Std.string(sg[0]).replace(" ", "-").toLowerCase(), {icon: sg.length > 1 ? Std.string(sg[1]) : null, color: hex});
				}
			} catch (e) {}
		}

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
					var meta:Dynamic = {name: song, bpm: d.bpm, needsVoices: d.needsVoices != false};
					var si = songInfo.get(song.toLowerCase());
					if (si != null) {
						if (si.icon != null && si.icon != "") meta.icon = si.icon;
						if (si.color != null) meta.color = si.color;
					}
					write('songs/$song/meta.json', Json.stringify(meta));
				} else if ((p.length == 2 && p[0] == "images" || p.length == 3 && p[0] == "images" && p[1] == "noteSkins") && base == "NOTE_assets" && (name.endsWith(".png") || name.endsWith(".xml"))) {
					// Psych carga NOTE_assets como skin por defecto; Codename usa game/notes/default
					var ext = name.substr(name.lastIndexOf("."));
					if (p.length == 2 || !mapped.exists('images/game/notes/default$ext'.toLowerCase()))
						map('images/game/notes/default$ext', '${this.basePath}/$f');
				} else if (p.length == 3 && p[0] == "images" && p[1] == "icons" && name.startsWith("icon-") && !lower.exists('images/icons/${name.substr(5)}'.toLowerCase()))
					// (si el mod ya trae icons/pibby.png propio, no se pisa con icon-pibby.png: los .lua lo cargan como imagen suelta)
					map('images/icons/${name.substr(5)}', '${this.basePath}/$f');
			} catch (e) Logs.warn('[Psych] no se pudo convertir "$f": ${Std.string(e)}');
		}
		try titleAndMenus(files, lower, read, write) catch (e) Logs.warn('[Psych] titulo/menus: ${Std.string(e)}');
	}

	/** Pantalla de titulo y fondos de menu de Psych (logoBumpin, gfDanceTitle, titleEnter, menuBG...). */
	function titleAndMenus(files:Array<String>, lower:Map<String, String>, read:String->String, write:(String, String)->Void) {
		function real(rel:String):Null<String> return lower.get(rel.toLowerCase());
		function mapPair(src:String, dst:String) {
			for (ext in [".png", ".xml"]) {
				var r = real('images/$src$ext');
				if (r != null) map('images/$dst$ext', '${this.basePath}/$r');
			}
		}
		// fondos de los menus
		for (n in ["menuBG", "menuDesat", "menuBGBlue", "menuBGMagenta"]) mapPair(n, 'menus/$n');

		var hasLogo = real("images/logoBumpin.png") != null, hasGf = real("images/gfDanceTitle.png") != null, hasEnter = real("images/titleEnter.png") != null;
		if (!hasLogo && !hasGf && !hasEnter) return;
		mapPair("logoBumpin", "menus/titlescreen/logo");
		mapPair("gfDanceTitle", "menus/titlescreen/gf");
		mapPair("titleEnter", "menus/titlescreen/titleEnter");

		var d:Dynamic = {titlex: -150, titley: -100, startx: 100, starty: 576, gfx: 512, gfy: 50};
		var jr = real("images/gfDanceTitle.json");
		if (jr != null) try {
			var j:Dynamic = Json.parse(read(jr));
			for (k in Reflect.fields(j)) Reflect.setField(d, k, Reflect.field(j, k));
		} catch (e) {}

		var xml = new StringBuf();
		xml.add('<!DOCTYPE codename-titlestate >\n<titlestate>\n\t<sprites folder="menus/titlescreen">\n');
		var bgName:String = d.backgroundSprite != null ? Std.string(d.backgroundSprite) : null;
		if (bgName != null && bgName != "") {
			var br = real('images/$bgName.png');
			if (br != null) {
				map('images/menus/titlescreen/bg.png', '${this.basePath}/$br');
				xml.add('\t\t<sprite name="bg" sprite="bg" x="0" y="0" type="none"/>\n');
			}
		}
		if (hasGf)
			xml.add('\t\t<sprite name="gf" sprite="gf" x="${d.gfx}" y="${d.gfy}" beatInterval="1">\n'
				+ '\t\t\t<anim name="danceLeft" anim="gfDance" indices="30,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14" />\n'
				+ '\t\t\t<anim name="danceRight" anim="gfDance" indices="15,16,17,18,19,20,21,22,23,24,25,26,27,28,29" />\n\t\t</sprite>\n');
		if (hasLogo)
			xml.add('\t\t<sprite name="logo" sprite="logo" x="${d.titlex}" y="${d.titley}" beatInterval="1">\n'
				+ '\t\t\t<anim name="idle" anim="logo bumpin" fps="24" />\n\t\t</sprite>\n');
		if (hasEnter)
			xml.add('\t\t<press-enter sprite="titleEnter" x="${d.startx}" y="${d.starty}" type="loop">\n'
				+ '\t\t\t<anim name="idle" anim="ENTER IDLE" fps="24" loop="true" />\n'
				+ '\t\t\t<anim name="press" anim="ENTER PRESSED" fps="24" loop="true" />\n\t\t</press-enter>\n');
		xml.add('\t</sprites>\n\t<intro length="8">\n'
			+ '\t\t<text beat="1"><line text="{introText1}" /></text>\n'
			+ '\t\t<text beat="3"><line text="{introText1}" /><line text="{introText2}" /></text>\n'
			+ '\t\t<text beat="4" />\n\t</intro>\n</titlestate>\n');
		write("data/titlescreen/titlescreen.xml", xml.toString());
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
