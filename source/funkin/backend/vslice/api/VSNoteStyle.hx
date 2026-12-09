package funkin.backend.vslice.api;

import funkin.game.Note;
import funkin.game.PlayState;
import funkin.game.Strum;
import haxe.Json;

using StringTools;

/**
 * Estilos de notas de V-Slice (`data/notestyles/<id>.json`) aplicados a las notas y flechas de Codename.
 * Soporta `fallback`, `assets.note`, `assets.holdNote` y `assets.noteStrumline` (assetPath, scale, isPixel, prefijos de animacion).
 */
class VSNoteStyle {
	static var cache:Map<String, VSNoteStyle> = [];
	static var missing:Map<String, Bool> = [];
	public static var dirs:Array<String> = ["left", "down", "up", "right"];
	static var colors:Array<String> = ["purple", "blue", "green", "red"];
	public static var current:String = null;

	public var id:String;
	public var data:Dynamic;
	public var fallback:VSNoteStyle = null;

	public function new(id:String, data:Dynamic) {
		this.id = id;
		this.data = data;
	}

	/** Ids de todos los estilos que hay en los mods. */
	public static function ids():Array<String> {
		var out:Array<String> = [];
		try {
			for (f in Paths.getFolderContent("data/notestyles", false)) {
				if (!f.toLowerCase().endsWith(".json")) continue;
				var n:String = f.substr(0, f.length - 5);
				if (out.indexOf(n) < 0) out.push(n);
			}
		} catch (e:Dynamic) {}
		return out;
	}

	public static function hasAny():Bool return ids().length > 0;

	public static function fetch(id:String, ?depth:Int):VSNoteStyle {
		if (id == null || id == "") return null;
		if (depth == null) depth = 0;
		if (cache.exists(id)) return cache.get(id);
		if (missing.exists(id) || depth > 6) return null;
		var st:VSNoteStyle = null;
		try {
			var p:String = Paths.file('data/notestyles/$id.json');
			if (Assets.exists(p)) {
				st = new VSNoteStyle(id, Json.parse(Assets.getText(p)));
				var fb:Dynamic = Reflect.field(st.data, "fallback");
				if (fb == null) fb = Reflect.field(st.data, "fallbackStyle");
				if (fb != null && Std.string(fb) != id) st.fallback = fetch(Std.string(fb), depth + 1);
			}
		} catch (e:Dynamic) {
			Logs.error('[V-Slice] notestyle "$id": ${Std.string(e)}');
			st = null;
		}
		if (st == null) missing.set(id, true);
		else cache.set(id, st);
		return st;
	}

	/** El estilo de la cancion actual (viene de playData.noteStyle del metadata). */
	public static function songStyleId():String {
		try {
			var cv:Dynamic = PlayState.SONG.meta.customValues;
			if (cv != null && Reflect.field(cv, "noteStyle") != null) return Std.string(Reflect.field(cv, "noteStyle"));
		} catch (e:Dynamic) {}
		return null;
	}

	// ---------- datos (API que usan los scripts) ----------

	public function asset(kind:String):Dynamic {
		var a:Dynamic = null;
		try a = Reflect.field(Reflect.field(data, "assets"), kind) catch (e:Dynamic) {}
		if (a == null && fallback != null) return fallback.asset(kind);
		return a;
	}

	static function prop(o:Dynamic, f:String):Dynamic {
		if (o == null) return null;
		try return Reflect.field(o, f) catch (e:Dynamic) {}
		return null;
	}

	public function fetchData():Dynamic return data;
	public function getName():String { var n:Dynamic = prop(data, "name"); return n == null ? id : Std.string(n); }
	public function getFallbackID():String return fallback == null ? null : fallback.id;
	public function getNoteAssetPath(?raw:Bool):String return cleanPath(prop(asset("note"), "assetPath"));
	public function getHoldNoteAssetPath(?raw:Bool):String return cleanPath(prop(asset("holdNote"), "assetPath"));
	public function getStrumlineAssetPath(?raw:Bool):String return cleanPath(prop(asset("noteStrumline"), "assetPath"));
	public function getNoteScale():Float return num(prop(asset("note"), "scale"), 1);
	public function getStrumlineScale():Float return num(prop(asset("noteStrumline"), "scale"), 1);
	public function isNoteAnimated():Bool return prop(asset("note"), "animated") == true;
	public function isHoldNotePixel():Bool return prop(asset("holdNote"), "isPixel") == true;
	public function isNotePixel():Bool return prop(asset("note"), "isPixel") == true;

	static function num(v:Dynamic, def:Float):Float {
		if (v == null) return def;
		var f:Float = Std.parseFloat(Std.string(v));
		return Math.isNaN(f) ? def : f;
	}

	static function cleanPath(p:Dynamic):String {
		if (p == null) return null;
		var s:String = Std.string(p);
		var i:Int = s.indexOf(":");
		if (i > 0) s = s.substr(i + 1);
		if (s.endsWith(".png")) s = s.substr(0, s.length - 4);
		return s;
	}

	static function framesOf(path:String):Dynamic {
		if (path == null) return null;
		try {
			if (!Assets.exists(Paths.image(path))) return null;
			return Paths.getFrames(path);
		} catch (e:Dynamic) {}
		return null;
	}

	static var holdCache:Map<String, Dynamic> = [];

	/**
	 * Frames del atlas de sustains. Si hay .xml se usa; si no (lo normal en V-Slice) la imagen trae 8 tiras horizontales:
	 * [cuerpo izq, fin izq, cuerpo abajo, fin abajo, cuerpo arriba, fin arriba, cuerpo der, fin der].
	 */
	static function holdFrames(path:String):Dynamic {
		if (path == null) return null;
		if (holdCache.exists(path)) return holdCache.get(path);
		var res:Dynamic = null;
		try {
			if (Assets.exists(Paths.image(path))) {
				if (Assets.exists(Paths.file('images/' + path + '.xml'))) res = Paths.getFrames(path);
				else {
					var base:Dynamic = Paths.getFrames(path);
					var g:Dynamic = base == null ? null : base.parent;
					if (g != null) {
						var pw:Float = g.width / 8;
						var ph:Float = g.height;
						var af = new flixel.graphics.frames.FlxAtlasFrames(g);
						for (i in 0...4) {
							af.addAtlasFrame(flixel.math.FlxRect.get(i * 2 * pw, 0, pw, ph), flixel.math.FlxPoint.get(pw, ph), flixel.math.FlxPoint.get(0, 0), dirs[i] + "Hold0000");
							af.addAtlasFrame(flixel.math.FlxRect.get((i * 2 + 1) * pw, 0, pw, ph), flixel.math.FlxPoint.get(pw, ph), flixel.math.FlxPoint.get(0, 0), dirs[i] + "HoldEnd0000");
						}
						res = af;
					}
				}
			}
		} catch (e:Dynamic) {
			Logs.error('[V-Slice] atlas de sustain "$path": ${Std.string(e)}');
		}
		holdCache.set(path, res);
		return res;
	}

	/** prefijo de animacion del JSON: data[key].prefix (con los respaldos del estilo base) */
	function prefixOf(kind:String, key:String):String {
		var d:Dynamic = prop(asset(kind), "data");
		var e:Dynamic = prop(d, key);
		var p:Dynamic = prop(e, "prefix");
		if (p == null && fallback != null && prop(fallback.asset(kind), "data") != null) return fallback.prefixOf(kind, key);
		return p == null ? null : Std.string(p);
	}

	static function addAnim(spr:Dynamic, name:String, prefixes:Array<String>, fps:Float, loop:Bool):Bool {
		for (p in prefixes) {
			if (p == null) continue;
			try {
				spr.animation.addByPrefix(name, p, fps, loop);
				if (spr.animation.exists(name) == true) return true;
			} catch (e:Dynamic) {}
		}
		return false;
	}

	// ---------- aplicar ----------

	/**
	 * Pone el aspecto del estilo a una nota (cabeza o trozo de sustain).
	 * @param baseScale escala que Codename calculo para la nota (strumScale * DEFAULT_NOTE_SCALE)
	 */
	public function applyNote(note:Note, strumID:Int, baseScale:Float):Bool {
		var d:Int = strumID % 4;
		var dir:String = dirs[d];
		var Dir:String = dir.charAt(0).toUpperCase() + dir.substr(1);
		var col:String = colors[d];
		var sustain:Bool = note.isSustainNote;
		var path:String = null;
		var pixel:Bool = false;
		var fr:Dynamic = null;
		if (sustain) {
			path = getHoldNoteAssetPath();
			pixel = isHoldNotePixel();
			if (path != null) fr = holdFrames(path);
		}
		if (fr == null) {
			path = getNoteAssetPath();
			pixel = isNotePixel();
			fr = framesOf(path);
		}
		if (fr == null) return false;
		note.frames = fr;
		var ok:Bool = addAnim(note, "scroll", [prefixOf("note", dir), prefixOf("note", dir + "Note"), "note" + Dir, col + "0", col], 24, true);
		var okH:Bool = addAnim(note, "hold", [prefixOf("holdNote", dir + "Hold"), prefixOf("holdNote", dir), dir + "Hold0", col + " hold piece", "hold" + Dir], 24, true);
		var okE:Bool = addAnim(note, "holdend", [prefixOf("holdNote", dir + "HoldEnd"), prefixOf("holdNote", dir + "End"), dir + "HoldEnd0", col == "purple" ? "pruple end hold" : null, col + " hold end", "holdEnd" + Dir], 24, true);
		if (!ok && !sustain) return false;
		var sc:Float = sustain ? num(prop(asset("holdNote"), "scale"), getNoteScale()) : getNoteScale();
		var rel:Float = baseScale / Flags.DEFAULT_NOTE_SCALE;
		note.scale.set(sc * rel, sc * rel);
		note.antialiasing = !pixel;
		return true;
	}

	public function applyStrum(strum:Strum, strumID:Int, strumScale:Float):Bool {
		var d:Int = strumID % 4;
		var dir:String = dirs[d];
		var Dir:String = dir.charAt(0).toUpperCase() + dir.substr(1);
		var path:String = getStrumlineAssetPath();
		if (path == null) path = getNoteAssetPath();
		var fr:Dynamic = framesOf(path);
		if (fr == null) return false;
		strum.frames = fr;
		var ok:Bool = addAnim(strum, "static", [prefixOf("noteStrumline", dir + "Static"), "static" + Dir, "arrow" + dir.toUpperCase()], 24, true);
		addAnim(strum, "pressed", [prefixOf("noteStrumline", dir + "Press"), "press" + Dir, dir + " press"], 24, false);
		addAnim(strum, "confirm", [prefixOf("noteStrumline", dir + "Confirm"), "confirm" + Dir, dir + " confirm"], 24, false);
		if (!ok) return false;
		var sc:Float = getStrumlineScale();
		// la escala del estilo de V-Slice es absoluta (igual que en las notas): no se multiplica por la de Codename (0.7)
		strum.scale.set(sc * strumScale, sc * strumScale);
		strum.antialiasing = prop(asset("noteStrumline"), "isPixel") != true;
		return true;
	}

	// ---------- estilo por linea de flechas (evento NoteSwapEvent) ----------
	static var overrides:Array<Dynamic> = [];

	public static function clearOverrides():Void overrides = [];

	/** Estilo que le toca a una linea de flechas: el que puso un evento o, si no, el de la cancion. */
	public static function styleIdFor(sl:Dynamic):String {
		for (o in overrides) if (o.sl == sl) return o.id;
		return songStyleId();
	}

	static function setOverride(sl:Dynamic, id:String):Void {
		for (o in overrides) if (o.sl == sl) { o.id = id; return; }
		overrides.push({sl: sl, id: id});
	}

	// ---------- API de NoteStyle de V-Slice que usan los scripts ----------
	public function buildNoteFrames(?force:Bool):Dynamic return framesOf(getNoteAssetPath());
	public function buildHoldCoverFrames(?force:Bool):Dynamic return null;
	public function buildSplashFrames(?force:Bool):Dynamic return null;
	public function buildStrumlineFrames(?force:Bool):Dynamic return framesOf(getStrumlineAssetPath());
	public function applyStrumlineFrames(strum:Dynamic):Void {}
	public function applyStrumlineAnimations(strum:Dynamic, ?dir:String):Void {}
	public function applyStrumlineOffsets(strum:Dynamic):Void {}
	public function getHoldNoteOffsets():Array<Float> return [0, 0];
	public function getStrumlineOffsets():Array<Float> return [0, 0];

	// ---------- volver al aspecto normal de Codename (estilo "funkin" sin JSON) ----------
	public static function restoreNote(note:Note, strumID:Int, baseScale:Float):Bool {
		try {
			note.frames = Paths.getFrames("game/notes/default");
			try note.animation.destroyAnimations() catch (e:Dynamic) {}
			switch (strumID % 4) {
				case 0:
					note.animation.addByPrefix("scroll", "purple0");
					note.animation.addByPrefix("hold", "purple hold piece");
					note.animation.addByPrefix("holdend", "pruple end hold");
					if (note.animation.exists("holdend") != true) note.animation.addByPrefix("holdend", "purple hold end");
				case 1:
					note.animation.addByPrefix("scroll", "blue0");
					note.animation.addByPrefix("hold", "blue hold piece");
					note.animation.addByPrefix("holdend", "blue hold end");
				case 2:
					note.animation.addByPrefix("scroll", "green0");
					note.animation.addByPrefix("hold", "green hold piece");
					note.animation.addByPrefix("holdend", "green hold end");
				default:
					note.animation.addByPrefix("scroll", "red0");
					note.animation.addByPrefix("hold", "red hold piece");
					note.animation.addByPrefix("holdend", "red hold end");
			}
			note.scale.set(baseScale, baseScale);
			note.antialiasing = true;
			return true;
		} catch (e:Dynamic) {}
		return false;
	}

	public static function restoreStrum(strum:Strum, strumScale:Float):Bool {
		try {
			var pre:String = dirs[strum.ID % 4];
			strum.frames = Paths.getFrames("game/notes/default");
			try strum.animation.destroyAnimations() catch (e:Dynamic) {}
			strum.animation.addByPrefix("green", "arrowUP");
			strum.animation.addByPrefix("blue", "arrowDOWN");
			strum.animation.addByPrefix("purple", "arrowLEFT");
			strum.animation.addByPrefix("red", "arrowRIGHT");
			strum.animation.addByPrefix("static", "arrow" + pre.toUpperCase());
			strum.animation.addByPrefix("pressed", pre + " press", 24, false);
			strum.animation.addByPrefix("confirm", pre + " confirm", 24, false);
			var k:Float = Flags.DEFAULT_NOTE_SCALE * strumScale;
			strum.scale.set(k, k);
			strum.antialiasing = true;
			return true;
		} catch (e:Dynamic) {}
		return false;
	}

	/** Cambia el estilo de una linea de flechas (y de las notas que ya estan en pantalla). Las nuevas lo toman de `styleIdFor`. */
	public static function restyleStrumLine(sl:Dynamic, id:String):Void {
		if (sl == null) return;
		setOverride(sl, id);
		var st:VSNoteStyle = fetch(id);
		var sscale:Float = sl.strumScale;
		for (s in cast(sl.members, Array<Dynamic>)) {
			if (s == null) continue;
			var cx:Float = s.x + s.width / 2;
			var cy:Float = s.y + s.height / 2;
			var ok:Bool = st != null ? st.applyStrum(s, s.ID, sscale) : restoreStrum(s, sscale);
			if (ok) {
				s.updateHitbox();
				s.playAnim("static");
				s.x = cx - s.width / 2;
				s.y = cy - s.height / 2;
			}
		}
		for (n in cast(sl.notes.members, Array<Dynamic>)) {
			if (n == null) continue;
			var base:Float = sscale * Flags.DEFAULT_NOTE_SCALE;
			var ok2:Bool = st != null ? st.applyNote(n, n.noteData, base) : restoreNote(n, n.noteData, base);
			if (ok2) {
				n.updateHitbox();
				if (n.isSustainNote) n.animation.play(n.nextSustain != null ? "hold" : "holdend");
				else n.animation.play("scroll");
			}
		}
	}

	/** @param which "player" | "opponent" | "both" */
	public static function swap(which:String, id:String):Void {
		var ps:PlayState = PlayState.instance;
		if (ps == null) return;
		current = id;
		if (which == "player" || which == "both") restyleStrumLine(ps.player, id);
		if (which == "opponent" || which == "both") restyleStrumLine(ps.cpu, id);
	}

	/** Cambia el estilo de TODAS las flechas y notas que hay ahora mismo en la cancion. */
	public static function restyleAll(id:String):Void {
		swap("both", id);
	}
}
