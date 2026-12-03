package funkin.backend.vslice;

import haxe.Json;

using StringTools;

/**
 * Pure (engine independent) converters from FNF V-Slice data files to Codename Engine data files.
 *
 * Everything here only takes and returns strings so it can be unit tested without the engine.
 * The engine side of the compat layer (`VSliceFolderLibrary`) is the one that calls these.
 */
class VSliceConverters {
	/**
	 * Removes the `library:` prefix V-Slice uses on asset paths ("shared:characters/bf" -> "characters/bf").
	 */
	public static function stripLibrary(path:String):String {
		if (path == null) return null;
		var i = path.indexOf(":");
		return i >= 0 ? path.substr(i + 1) : path;
	}

	static inline function num(v:Dynamic, def:Float):Float
		return (v == null || !(v is Float || v is Int)) ? def : (v : Float);

	static inline function bool(v:Dynamic, def:Bool):Bool
		return (v == null || !(v is Bool)) ? def : (v : Bool);

	static function pair(v:Dynamic, defX:Float, defY:Float):Array<Float> {
		var a:Array<Dynamic> = (v is Array) ? v : null;
		if (a == null) return [defX, defY];
		return [a.length > 0 ? num(a[0], defX) : defX, a.length > 1 ? num(a[1], defY) : defY];
	}

	static inline function fmt(f:Float):String {
		// avoids "1e-05" style output and trailing ".0" noise
		var r = Math.round(f * 10000) / 10000;
		return Std.string(r);
	}

	static function setNum(x:Xml, att:String, v:Float, def:Float) {
		if (v != def) x.set(att, fmt(v));
	}

	/**
	 * Converts an animation entry of a V-Slice character/prop into a Codename `<anim>` node.
	 * @param offsetScale multiplicador de los offsets de animacion (1: cne-flixel ya los escala con el sprite).
	 */
	static function animNode(a:Dynamic, atlas:Bool, offsetScale:Float):Xml {
		var n = Xml.createElement("anim");
		n.set("name", Std.string(a.name));
		var prefix:String = a.prefix != null ? Std.string(a.prefix) : Std.string(a.name);
		n.set("anim", prefix);

		var offs = pair(a.offsets, 0, 0);
		n.set("x", fmt(offs[0] * offsetScale));
		n.set("y", fmt(offs[1] * offsetScale));
		n.set("fps", fmt(num(a.frameRate, 24)));
		n.set("loop", bool(a.looped, false) ? "true" : "false");

		var indices:Array<Dynamic> = (a.frameIndices is Array) ? a.frameIndices : null;
		if (indices != null && indices.length > 0) n.set("indices", [for (i in indices) Std.string(Std.int(i))].join(","));

		// V-Slice animate atlases use frame labels by default, Codename needs to be told so.
		if (atlas && Std.string(a.animType) != "symbol") n.set("label", "true");
		return n;
	}

	/**
	 * V-Slice character json -> Codename character xml.
	 */
	public static function characterToXml(raw:String, id:String):String {
		var d:Dynamic = Json.parse(raw);
		var renderType:String = d.renderType != null ? Std.string(d.renderType).toLowerCase() : "sparrow";
		var atlas = renderType == "animateatlas" || renderType == "multianimateatlas";
		var scale = num(d.scale, 1);

		var x = Xml.createElement("character");

		// V-Slice `flipX: true` means the sprite is drawn facing the player's side (like Boyfriend),
		// which is exactly what `isPlayer` means for Codename.
		x.set("flipX", bool(d.flipX, false) ? "true" : "false"); // el motor decide el volteo segun el slot (ver Character.fixChar)

		// V-Slice applies the character offsets twice: once unscaled when placing the character on the stage
		// (BaseCharacter.setScale) and once scaled when drawing it (Bopper.getScreenPosition).
		// Codename applies them once and unscaled, so fold both into a single value.
		var offs = pair(d.offsets, 0, 0);
		setNum(x, "x", offs[0] * (1 + scale), 0);
		setNum(x, "y", offs[1] * (1 + scale), 0);

		var cam = pair(d.cameraOffsets, 0, 0);
		setNum(x, "camx", cam[0], 0);
		setNum(x, "camy", cam[1], 0);

		var icon:String = id;
		if (d.healthIcon != null && d.healthIcon.id != null) icon = Std.string(d.healthIcon.id);
		x.set("icon", icon);

		var mainSheet = stripLibrary(d.assetPath != null ? Std.string(d.assetPath) : 'characters/$id');
		// Codename resolves the character sprite relative to "images/characters/".
		x.set("sprite", mainSheet.startsWith("characters/") ? mainSheet.substr("characters/".length) : "../" + mainSheet);

		if (scale != 1) x.set("scale", fmt(scale));
		if (bool(d.isPixel, false)) x.set("antialiasing", "false");
		if (d.singTime != null) x.set("holdTime", fmt(num(d.singTime, 4)));

		var danceEvery = num(d.danceEvery, 1);
		x.set("interval", Std.string(Std.int(Math.max(1, Math.round(danceEvery)))));

		// Flag read by the engine patches (character camera + feet anchored positioning).
		x.set("vslice", "true");

		// V-Slice dibuja los atlas de Animate sin la matriz del stage salvo que atlasSettings diga lo contrario (Codename la aplica por defecto).
		if (atlas) x.set("applyStageMatrix", (d.atlasSettings != null && bool(d.atlasSettings.applyStageMatrix, false)) ? "true" : "false");

		// extra sheets for multi sparrow characters
		var extraSheets:Array<String> = [];
		var anims:Array<Dynamic> = (d.animations is Array) ? d.animations : [];
		if (!atlas) for (a in anims) {
			if (a.assetPath == null) continue;
			var p = stripLibrary(Std.string(a.assetPath));
			if (p != mainSheet && extraSheets.indexOf(p) == -1) extraSheets.push(p);
		}
		for (p in extraSheets) {
			var s = Xml.createElement("sheet");
			s.addChild(Xml.createPCData(p));
			x.addChild(s);
		}

		for (a in anims) {
			// atlas characters that use another atlas for an animation can't be merged, skip those and keep the main one.
			if (atlas && a.assetPath != null && stripLibrary(Std.string(a.assetPath)) != mainSheet) continue;
			x.addChild(animNode(a, atlas, 1)); // cne-flixel ya escala frameOffset al dibujar
		}

		return Std.string(x);
	}

	/**
	 * V-Slice stage json -> Codename stage xml.
	 * Props and characters are emitted sorted by zIndex, since Codename draws by order of appearance.
	 */
	public static function stageToXml(raw:String, id:String):String {
		var d:Dynamic = Json.parse(raw);
		var root = Xml.createElement("stage");
		root.set("name", d.name != null ? Std.string(d.name) : id);
		root.set("zoom", fmt(num(d.cameraZoom, 1)));
		root.set("vslice", "true");

		var entries:Array<{z:Float, order:Int, node:Xml}> = [];
		var order = 0;

		var props:Array<Dynamic> = (d.props is Array) ? d.props : [];
		for (p in props) entries.push({z: num(p.zIndex, 0), order: order++, node: propNode(p, order)});

		var chars:Dynamic = d.characters != null ? d.characters : {};
		for (map in [["bf", "boyfriend"], ["dad", "dad"], ["gf", "girlfriend"]]) {
			var c:Dynamic = Reflect.field(chars, map[0]);
			if (c == null) continue;
			var n = Xml.createElement(map[1]);
			var pos = pair(c.position, 0, 0);
			// V-Slice positions characters by their feet, the engine patch (`vslice` attr) converts it.
			n.set("x", fmt(pos[0]));
			n.set("y", fmt(pos[1]));
			n.set("feet", "true");
			// V-Slice: si el stage no define cameraOffsets se usan los de por defecto de cada posicion
			var cam = pair(c.cameraOffsets, map[0] == "dad" ? 100 : (map[0] == "gf" ? 0 : -100), map[0] == "gf" ? 0 : -100);
			setNum(n, "camxoffset", cam[0], 0);
			setNum(n, "camyoffset", cam[1], 0);
			setNum(n, "scale", num(c.scale, 1), 1);
			var sc = pair(c.scroll, 1, 1);
			n.set("scrollx", fmt(sc[0]));
			n.set("scrolly", fmt(sc[1]));
			setNum(n, "alpha", num(c.alpha, 1), 1);
			setNum(n, "angle", num(c.angle, 0), 0);
			entries.push({z: num(c.zIndex, 0), order: order++, node: n});
		}

		entries.sort((a, b) -> a.z != b.z ? (a.z < b.z ? -1 : 1) : a.order - b.order);
		for (e in entries) if (e.node != null) root.addChild(e.node);

		return Std.string(root);
	}

	static function propNode(p:Dynamic, index:Int):Xml {
		var name:String = p.name != null ? Std.string(p.name) : 'prop$index';
		var asset:String = p.assetPath != null ? Std.string(p.assetPath) : "";
		var pos = pair(p.position, 0, 0);

		var scaleX = 1.0, scaleY = 1.0;
		if (p.scale is Array) {
			var s = pair(p.scale, 1, 1);
			scaleX = s[0];
			scaleY = s[1];
		} else if (p.scale != null) {
			scaleX = scaleY = num(p.scale, 1);
		}

		var n:Xml;
		if (asset.startsWith("#")) {
			// V-Slice makes a 1x1 solid color and scales it, so scale is the size.
			n = Xml.createElement("solid");
			n.set("name", name);
			n.set("width", Std.string(Std.int(Math.max(1, Math.round(scaleX)))));
			n.set("height", Std.string(Std.int(Math.max(1, Math.round(scaleY)))));
			n.set("color", asset);
		} else {
			n = Xml.createElement("sprite");
			n.set("name", name);
			n.set("sprite", stripLibrary(asset));
			n.set("updateHitbox", "true"); // V-Slice siempre hace updateHitbox() tras escalar: la esquina superior izquierda queda en (x, y)
			setNum(n, "scalex", scaleX, 1);
			setNum(n, "scaley", scaleY, 1);
			if (bool(p.isPixel, false)) n.set("antialiasing", "false");
			var col:String = p.color != null ? Std.string(p.color) : "";
			if (col != "" && col.toUpperCase() != "#FFFFFF" && col.toUpperCase() != "0XFFFFFFFF") n.set("color", col);
			if (p.blend != null && Std.string(p.blend) != "") n.set("blend", Std.string(p.blend).toLowerCase());
		}

		n.set("x", fmt(pos[0]));
		n.set("y", fmt(pos[1]));
		{
			var at = Std.string(p.animType).toLowerCase();
			if (n.nodeName == "sprite" && (at == "animateatlas" || at == "multianimateatlas"))
				n.set("applyStageMatrix", (p.atlasSettings != null && bool(p.atlasSettings.applyStageMatrix, false)) ? "true" : "false");
		}

		var sc = pair(p.scroll, 1, 1);
		n.set("scrollx", fmt(sc[0]));
		n.set("scrolly", fmt(sc[1]));
		setNum(n, "alpha", num(p.alpha, 1), 1);
		setNum(n, "angle", num(p.angle, 0), 0);
		if (bool(p.flipX, false)) n.set("flipX", "true");
		if (bool(p.flipY, false)) n.set("flipY", "true");

		var anims:Array<Dynamic> = (p.animations is Array) ? p.animations : [];
		if (anims.length > 0 && n.nodeName == "sprite") {
			var atlas = Std.string(p.animType).toLowerCase() == "animateatlas" || Std.string(p.animType).toLowerCase() == "multianimateatlas";
			var danceEvery = num(p.danceEvery, 0);
			if (danceEvery > 0) {
				n.set("type", "beat");
				n.set("interval", Std.string(Std.int(Math.max(1, Math.round(danceEvery)))));
			} else n.set("type", "loop");

			for (a in anims) n.addChild(animNode(a, atlas, 1));
		}

		return n;
	}

	/**
	 * V-Slice level json (story menu level) -> Codename week xml.
	 */
	public static function levelToWeekXml(raw:String, id:String, ?difficulties:Array<String>):String {
		var d:Dynamic = Json.parse(raw);
		var root = Xml.createElement("week");
		root.set("name", d.name != null ? Std.string(d.name) : id);
		if (d.titleAsset != null) {
			var t = stripLibrary(Std.string(d.titleAsset));
			root.set("sprite", t.substr(t.lastIndexOf("/") + 1));
		}
		if (d.background != null && Std.string(d.background).startsWith("#")) root.set("bgColor", Std.string(d.background));

		var songs:Array<Dynamic> = (d.songs is Array) ? d.songs : [];
		for (s in songs) {
			var n = Xml.createElement("song");
			n.addChild(Xml.createPCData(Std.string(s)));
			root.addChild(n);
		}

		// V-Slice levels with `visible: false` only exist for freeplay, Codename's story menu skips weeks with this flag.
		if (d.visible == false) root.set("storyHidden", "true");

		// Without these Codename assumes easy/normal/hard.
		if (difficulties != null) for (diff in difficulties) {
			var n = Xml.createElement("difficulty");
			n.set("name", diff);
			root.addChild(n);
		}
		return Std.string(root);
	}
}
