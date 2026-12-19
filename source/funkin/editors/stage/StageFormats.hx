package funkin.editors.stage;

import haxe.Json;
import sys.FileSystem;
import sys.io.File;
import funkin.editors.character.CharFormats;

using StringTools;

/**
 * Formatos de stage: "xml" (Codename), "psych" (json) y "vslice" (json).
 * El editor edita el XML de Codename; al guardar se vuelca al formato original conservando los campos que no entiende
 * (en Psych los sprites viven en Lua, asi que solo se guardan zoom, posiciones y camaras).
 */
class StageFormats {
	public static var pending:Map<String, String> = [];
	public static var newFormat:String = "xml";

	public static function detect(name:String):{format:String, src:String, cached:String} {
		var cached:String = null;
		try cached = Paths.assetsTree.getPath(Paths.xml('stages/$name')) catch (e) {}
		var res = {format: "xml", src: cached, cached: null};
		if (pending.exists(name) && (cached == null || !cached.replace("\\", "/").contains("_cache/"))) {
			res.format = pending.get(name);
			res.src = defaultPath(res.format, name);
			return res;
		}
		if (cached == null) return res;
		var norm = cached.replace("\\", "/");
		if (norm.contains(".psych_cache/")) {
			res.format = "psych";
			res.cached = cached;
			res.src = CharFormats.findOriginal(norm, ".psych_cache/", "", "stages", name);
		} else if (norm.contains(".vslice_cache/")) {
			res.format = "vslice";
			res.cached = cached;
			res.src = CharFormats.findOriginal(norm, ".vslice_cache/", "", "data/stages", name);
		}
		return res;
	}

	public static function label(f:String):String
		return f == "psych" ? "Psych JSON" : (f == "vslice" ? "V-Slice JSON" : "Codename XML");

	public static function next(f:String):String
		return f == "xml" ? "psych" : (f == "psych" ? "vslice" : "xml");

	public static function defaultPath(format:String, name:String):String {
		var mod = funkin.backend.assets.ModsFolder.currentModFolder;
		var base = (mod != null && FileSystem.exists(funkin.backend.assets.ModsFolder.modsPath + mod)
			&& FileSystem.isDirectory(funkin.backend.assets.ModsFolder.modsPath + mod))
			? funkin.backend.assets.ModsFolder.modsPath + mod : Paths.getAssetsRoot();
		return format == "psych" ? '$base/stages/$name.json' : '$base/data/stages/$name.json';
	}

	static function num(s:String, def:Float):Float {
		if (s == null) return def;
		var f = Std.parseFloat(s);
		return Math.isNaN(f) ? def : f;
	}

	static function r(v:Float):Float
		return Math.round(v * 100) / 100;

	static function parse(existing:String):Dynamic {
		if (existing == null) return {};
		try return Json.parse(existing) catch (e) return {};
	}

	static function root(xmlStr:String):Xml {
		var x = Xml.parse(xmlStr);
		for (e in x.elements()) if (e.nodeName == "stage") return e;
		return x.firstElement();
	}

	static function charNode(st:Xml, n:String):Xml {
		for (e in st.elements()) if (e.nodeName == n) return e;
		return null;
	}

	public static function toPsych(xmlStr:String, name:String, existing:String):String {
		var st = root(xmlStr);
		var d:Dynamic = parse(existing);
		if (d.directory == null) d.directory = "";
		d.defaultZoom = num(st.get("zoom"), 0.9);
		if (d.isPixelStage == null) d.isPixelStage = false;
		if (d.camera_speed == null) d.camera_speed = 1;
		var chs:Array<Array<Dynamic>> = [["boyfriend", "boyfriend", "camera_boyfriend", 770, 100], ["opponent", "dad", "camera_opponent", 100, 100], ["girlfriend", "girlfriend", "camera_girlfriend", 400, 130]];
		for (m in chs) {
			var c = charNode(st, m[1]);
			if (c == null) continue;
			Reflect.setField(d, m[0], [r(num(c.get("x"), (m[3] : Float))), r(num(c.get("y"), (m[4] : Float)))]);
			Reflect.setField(d, m[2], [r(num(c.get("camxoffset"), 0)), r(num(c.get("camyoffset"), 0))]);
			if (m[0] == "girlfriend") d.hide_girlfriend = c.get("alpha") == "0";
		}
		return Json.stringify(d, null, "\t");
	}

	public static function toVSlice(xmlStr:String, name:String, existing:String):String {
		var st = root(xmlStr);
		var d:Dynamic = parse(existing);
		if (d.version == null) d.version = "1.0.0";
		d.name = st.exists("name") ? st.get("name") : name;
		d.cameraZoom = num(st.get("zoom"), 1);
		if (d.characters == null) d.characters = {};

		for (m in [["bf", "boyfriend"], ["dad", "dad"], ["gf", "girlfriend"]]) {
			var c = charNode(st, m[1]);
			if (c == null) continue;
			var o:Dynamic = Reflect.field(d.characters, m[0]);
			if (o == null) o = {zIndex: 0};
			o.position = [r(num(c.get("x"), 0)), r(num(c.get("y"), 0))];
			o.cameraOffsets = [r(num(c.get("camxoffset"), 0)), r(num(c.get("camyoffset"), 0))];
			Reflect.setField(d.characters, m[0], o);
		}

		var old:Map<String, Dynamic> = [];
		if (d.props is Array) for (p in (d.props : Array<Dynamic>)) old.set(Std.string(p.name), p);

		var props:Array<Dynamic> = [];
		var z = 0;
		for (n in st.elements()) {
			if (n.nodeName != "sprite" && n.nodeName != "solid" && n.nodeName != "box") continue;
			var nm = n.get("name");
			var o:Dynamic = old.exists(nm) ? old.get(nm) : {};
			o.name = nm;
			z += 10;
			if (o.zIndex == null) o.zIndex = z;
			o.position = [r(num(n.get("x"), 0)), r(num(n.get("y"), 0))];
			if (n.nodeName == "sprite") {
				if (o.assetPath == null) o.assetPath = n.get("sprite");
				o.scale = [r(num(n.get("scalex"), num(n.get("scale"), 1))), r(num(n.get("scaley"), num(n.get("scale"), 1)))];
				o.isPixel = n.get("antialiasing") == "false";
			} else {
				if (o.assetPath == null) o.assetPath = n.exists("color") ? n.get("color") : "#FFFFFF";
				o.scale = [r(num(n.get("width"), 1)), r(num(n.get("height"), 1))];
			}
			o.scroll = [r(num(n.get("scrollx"), 1)), r(num(n.get("scrolly"), 1))];
			o.alpha = r(num(n.get("alpha"), 1));
			o.angle = r(num(n.get("angle"), 0));
			props.push(o);
		}
		d.props = props;
		return Json.stringify(d, null, "\t");
	}

	public static function fromXml(format:String, xmlStr:String, name:String, existing:String):String
		return format == "psych" ? toPsych(xmlStr, name, existing) : (format == "vslice" ? toVSlice(xmlStr, name, existing) : xmlStr);

	public static function save(format:String, xmlStr:String, name:String, src:String, cached:String):String {
		if (format == "xml") return null;
		var path = src != null ? src : defaultPath(format, name);
		var existing:String = null;
		try {
			if (FileSystem.exists(path)) existing = File.getContent(path);
		} catch (e) {}
		CoolUtil.safeSaveFile(path, fromXml(format, xmlStr, name, existing));
		if (cached != null) {
			try {
				var rt = root(xmlStr);
				rt.set(format, "true");
				CoolUtil.safeSaveFile(cached, rt.toString(), false);
			} catch (e) {}
		}
		return path;
	}
}
