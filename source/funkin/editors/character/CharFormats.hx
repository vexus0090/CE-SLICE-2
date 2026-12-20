package funkin.editors.character;

import haxe.Json;
import sys.FileSystem;
import sys.io.File;

using StringTools;

/**
 * Formatos de personaje que entiende el editor: "xml" (Codename), "psych" (json de Psych) y "vslice" (json de V-Slice).
 * El editor siempre edita el XML de Codename; al guardar se convierte al formato original.
 */
class CharFormats {
	public static final XML:String = "xml";
	public static final PSYCH:String = "psych";
	public static final VSLICE:String = "vslice";

	/** formato elegido al crear un personaje nuevo (hasta que el mod se recargue) */
	public static var pending:Map<String, String> = [];
	public static var newFormat:String = "xml";

	/** ajustes del icono de vida editados en Icon Info (se escriben al guardar como V-Slice) */
	public static var iconInfo:Dynamic = null;

	public static function label(f:String):String
		return switch (f) {
			case "psych": "Psych JSON";
			case "vslice": "V-Slice JSON";
			default: "Codename XML";
		}

	public static function next(f:String):String
		return switch (f) {
			case "xml": "psych";
			case "psych": "vslice";
			default: "xml";
		}

	/** Busca el formato y el archivo original de un personaje. `src` puede ser null si es nuevo. */
	public static function detect(name:String):{format:String, src:String, cached:String} {
		var cached:String = null;
		try cached = Paths.assetsTree.getPath(Paths.xml('characters/$name')) catch (e) {}
		var res = {format: XML, src: cached, cached: null};
		if (pending.exists(name) && (cached == null || !cached.replace("\\", "/").contains("_cache/"))) {
			res.format = pending.get(name);
			res.src = defaultPath(res.format, name);
			return res;
		}
		if (cached == null) return res;
		var norm = cached.replace("\\", "/");
		if (norm.contains(".psych_cache/")) {
			res.format = PSYCH;
			res.cached = cached;
			res.src = findOriginal(norm, ".psych_cache/", "/data/characters/", "characters", name);
		} else if (norm.contains(".vslice_cache/")) {
			res.format = VSLICE;
			res.cached = cached;
			res.src = findOriginal(norm, ".vslice_cache/", "/data/characters/", "data/characters", name);
		}
		return res;
	}

	public static function findOriginal(norm:String, marker:String, _:String, folder:String, name:String):String {
		var after = norm.substr(norm.indexOf(marker) + marker.length);
		var modDir = after.split("/")[0];
		var root = funkin.backend.assets.ModsFolder.modsPath;
		// el nombre de la carpeta de cache sustituye caracteres raros por "_"
		var safe = ~/[^a-zA-Z0-9_\-\.]/g;
		var dirs:Array<String> = [];
		if (FileSystem.exists(root))
			for (m in FileSystem.readDirectory(root))
				if (safe.replace(m, "_") == modDir || safe.replace(m.substr(0, m.lastIndexOf(".") < 0 ? m.length : m.lastIndexOf(".")), "_") == modDir)
					dirs.push(root + m);
		dirs.push("./.vslice_cache/" + modDir + "/src");
		for (d in dirs) {
			var p = '$d/$folder/$name.json';
			if (FileSystem.exists(p)) return p;
		}
		return null;
	}

	/** Ruta por defecto para un JSON nuevo. */
	public static function defaultPath(format:String, name:String):String {
		var mod = funkin.backend.assets.ModsFolder.currentModFolder;
		var base = (mod != null && FileSystem.exists(funkin.backend.assets.ModsFolder.modsPath + mod)
			&& FileSystem.isDirectory(funkin.backend.assets.ModsFolder.modsPath + mod))
			? funkin.backend.assets.ModsFolder.modsPath + mod : Paths.getAssetsRoot();
		return format == PSYCH ? '$base/characters/$name.json' : '$base/data/characters/$name.json';
	}

	public static function extension(format:String):String
		return format == XML ? "xml" : "json";

	/** Convierte el XML de Codename al formato indicado. `existing` es el contenido previo (para conservar campos). */
	public static function fromXml(format:String, xmlStr:String, name:String, ?existing:String):String {
		if (format == PSYCH) return xmlToPsych(xmlStr, name, existing);
		if (format == VSLICE) return xmlToVSlice(xmlStr, name, existing);
		return xmlStr;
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
		for (e in x.elements()) if (e.nodeName == "character") return e;
		return x.firstElement();
	}

	static function sheets(c:Xml):Array<String> {
		var out:Array<String> = [];
		for (e in c.elements())
			if (e.nodeName == "sheet" || e.nodeName == "spritesheet") {
				var t = e.exists("path") ? e.get("path") : (e.firstChild() != null ? e.firstChild().nodeValue : null);
				if (t != null) out.push(t.trim());
			}
		return out;
	}

	static function colorToRGB(c:String):Array<Int> {
		if (c == null) return null;
		var s = c.startsWith("#") ? c.substr(1) : (c.startsWith("0x") ? c.substr(2) : c);
		if (s.length == 8) s = s.substr(2);
		if (s.length != 6) return null;
		var v = Std.parseInt("0x" + s);
		if (v == null) return null;
		return [(v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];
	}

	// ---------- XML -> Psych ----------
	public static function xmlToPsych(xmlStr:String, name:String, ?existing:String):String {
		var c = root(xmlStr);
		var d:Dynamic = parse(existing);
		var scale = num(c.get("scale"), 1);
		var flip = c.get("flipX") == "true";
		var sprite = c.exists("sprite") ? c.get("sprite") : name;
		var main = sprite.startsWith("../") ? sprite.substr(3) : "characters/" + sprite;
		var imgs = [main];
		for (s in sheets(c)) imgs.push(s);

		d.image = imgs.join(",");
		d.scale = scale;
		d.flip_x = flip;
		d.position = [r(num(c.get("x"), 0)), r(num(c.get("y"), 0))];
		d.camera_position = [r(num(c.get("camx"), 0)), r(num(c.get("camy"), 0))];
		d.healthicon = c.exists("icon") ? c.get("icon") : name;
		d.sing_duration = num(c.get("holdTime"), 4);
		d.no_antialiasing = c.get("antialiasing") == "false";
		var col = colorToRGB(c.get("color"));
		if (col != null) d.healthbar_colors = col;
		else if (d.healthbar_colors == null) d.healthbar_colors = [161, 161, 161];
		if (d.vocals_file == null) Reflect.setField(d, "vocals_file", "");

		var old:Map<String, Dynamic> = [];
		if (d.animations is Array) for (a in (d.animations : Array<Dynamic>)) old.set(Std.string(a.anim), a);

		var anims:Array<Dynamic> = [];
		for (a in c.elementsNamed("anim")) {
			var n = a.get("name");
			var o:Dynamic = old.exists(n) ? old.get(n) : {};
			o.anim = n;
			o.name = a.get("anim");
			o.fps = Std.int(num(a.get("fps"), num(c.get("defFps"), 24)));
			o.loop = a.get("loop") == "true";
			o.offsets = [Math.round(num(a.get("x"), 0) * scale), Math.round(num(a.get("y"), 0) * scale)];
			var ind = a.get("indices");
			o.indices = ind != null && ind != "" ? [for (i in ind.split(",")) Std.parseInt(i.trim())] : [];
			anims.push(o);
		}
		d.animations = anims;
		return Json.stringify(d, null, "\t");
	}

	// ---------- XML -> V-Slice ----------
	public static function xmlToVSlice(xmlStr:String, name:String, ?existing:String):String {
		var c = root(xmlStr);
		var d:Dynamic = parse(existing);
		var scale = num(c.get("scale"), 1);
		var sprite = c.exists("sprite") ? c.get("sprite") : name;
		var main = sprite.startsWith("../") ? sprite.substr(3) : "characters/" + sprite;
		var atlas = c.exists("applyStageMatrix");

		if (d.version == null) d.version = "1.0.0";
		if (d.name == null) d.name = name;
		if (d.renderType == null || existing == null) d.renderType = atlas ? "animateatlas" : "sparrow";
		d.assetPath = main;
		d.scale = scale;
		d.flipX = c.get("flipX") == "true";
		d.isPixel = c.get("antialiasing") == "false";
		d.singTime = num(c.get("holdTime"), 4);
		d.danceEvery = num(c.get("interval"), 1);
		// inverso de la fusion de characterToXml: offset*(1+scale)
		d.offsets = [r(num(c.get("x"), 0) / (1 + scale)), r(num(c.get("y"), 0) / (1 + scale))];
		d.cameraOffsets = [r(num(c.get("camx"), 0)), r(num(c.get("camy"), 0))];
		var icon = c.exists("icon") ? c.get("icon") : name;
		if (d.healthIcon == null) d.healthIcon = {id: icon, isPixel: false, offsets: [0, 0], flipX: false, scale: 1.0};
		else d.healthIcon.id = icon;
		if (iconInfo != null) {
			d.healthIcon.scale = iconInfo.scale;
			d.healthIcon.flipX = iconInfo.flipX;
			d.healthIcon.isPixel = iconInfo.isPixel;
			d.healthIcon.offsets = iconInfo.offsets;
		}
		if (atlas) d.atlasSettings = {applyStageMatrix: c.get("applyStageMatrix") == "true"};

		var old:Map<String, Dynamic> = [];
		if (d.animations is Array) for (a in (d.animations : Array<Dynamic>)) old.set(Std.string(a.name), a);

		var anims:Array<Dynamic> = [];
		for (a in c.elementsNamed("anim")) {
			var n = a.get("name");
			var o:Dynamic = old.exists(n) ? old.get(n) : {};
			o.name = n;
			o.prefix = a.get("anim");
			o.offsets = [r(num(a.get("x"), 0)), r(num(a.get("y"), 0))];
			o.frameRate = Std.int(num(a.get("fps"), num(c.get("defFps"), 24)));
			o.looped = a.get("loop") == "true";
			var ind = a.get("indices");
			o.frameIndices = ind != null && ind != "" ? [for (i in ind.split(",")) Std.parseInt(i.trim())] : [];
			if (atlas && a.get("label") != "true") o.animType = "symbol";
			anims.push(o);
		}
		d.animations = anims;
		return Json.stringify(d, null, "\t");
	}

	/** Guarda el XML del editor en el formato dado. Devuelve la ruta escrita (o null si fallo). */
	public static function save(format:String, xmlStr:String, name:String, src:String, cached:String):String {
		if (format == XML) return null;
		var path = src != null ? src : defaultPath(format, name);
		var existing:String = null;
		try {
			if (FileSystem.exists(path)) existing = File.getContent(path);
		} catch (e) {}
		CoolUtil.safeSaveFile(path, fromXml(format, xmlStr, name, existing));
		// actualiza el XML de cache para ver los cambios sin reabrir el mod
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
