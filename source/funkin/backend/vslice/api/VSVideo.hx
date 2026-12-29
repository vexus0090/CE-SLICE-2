package funkin.backend.vslice.api;

import flixel.text.FlxText;
import funkin.game.PlayState;

#if VIDEO_CUTSCENES
/** `FunkinVideoSprite` de V-Slice (hxvlc). Anade `zIndex`, que los scripts leen/escriben. */
class VSVideoSprite extends hxvlc.flixel.FlxVideoSprite {
	public var zIndex:Int = 0;
	var __fmt:Bool = false;
	var __err:Bool = false;
	var __t:Float = 0;
	var __watch:Bool = false;

	// Los scripts llaman new FunkinVideoSprite(0, 0): sin este ctor el 0 caia en `instance`.
	public function new(?x:Float = 0, ?y:Float = 0) {
		super(null, x, y);
		bitmap.onOpening.add(function() Logs.trace('[V-Slice] video: abriendo', VERBOSE));
		bitmap.onFormatSetup.add(function() { __fmt = true; Logs.trace('[V-Slice] video: formato listo', VERBOSE); });
		bitmap.onEndReached.add(function() Logs.trace('[V-Slice] video: terminado', VERBOSE));
		bitmap.onEncounteredError.add(function(e:String) { __err = true; Logs.error('[V-Slice] video: error ' + e); });
	}

	/** Busca el video por nombre (sin importar carpeta, mayusculas ni extension de video) dentro del mod y de mods/. */
	static function findVideo(virt:String):String {
		var base = haxe.io.Path.withoutDirectory(virt);
		var want = haxe.io.Path.withoutExtension(base).toLowerCase();
		var exts = ["mp4", "webm", "mov", "mkv", "avi", "m4v", "ogv"];
		var roots:Array<String> = [];
		try {
			var mp = funkin.backend.assets.ModsFolder.modsPath;
			var cur = funkin.backend.assets.ModsFolder.currentModFolder;
			if (cur != null) roots.push(mp + cur);
			roots.push(mp);
		} catch (e) {}
		var left = [4000];
		function walk(dir:String, depth:Int):String {
			if (depth > 5 || left[0] <= 0) return null;
			var list:Array<String> = null;
			try list = sys.FileSystem.readDirectory(dir) catch (e) { return null; }
			var subs:Array<String> = [];
			for (n in list) {
				left[0]--;
				var full = dir + "/" + n;
				var isDir = false;
				try isDir = sys.FileSystem.isDirectory(full) catch (e) {}
				if (isDir) { subs.push(full); continue; }
				if (exts.indexOf(haxe.io.Path.extension(n).toLowerCase()) >= 0 && haxe.io.Path.withoutExtension(n).toLowerCase() == want) return full;
			}
			for (d in subs) { var r = walk(d, depth + 1); if (r != null) return r; }
			return null;
		}
		for (r in roots) { var f = walk(r, 0); if (f != null) return f; }
		return null;
	}

	public override function load(location:hxvlc.openfl.Location, ?options:Array<String>):Bool {
		var ok = false;
		// Los scripts pasan la ruta "virtual" del juego (assets/videos/x.mp4); VLC necesita la ruta real del archivo.
		var loc:Dynamic = location;
		try {
			if (Std.isOfType(loc, String)) {
				var s:String = cast loc;
				if (!sys.FileSystem.exists(s)) {
					var rp:String = null;
					try rp = openfl.utils.Assets.getPath(s) catch (e) {}
					if (rp == null || !sys.FileSystem.exists(rp)) { try rp = Paths.assetsTree.getPath(s) catch (e) {} }
					if (rp != null && sys.FileSystem.exists(rp)) { Logs.trace('[V-Slice] video: ruta real ' + rp, VERBOSE); loc = rp; }
					else {
						var found = findVideo(s);
						if (found != null) { Logs.trace('[V-Slice] video: encontrado por busqueda ' + found, VERBOSE); loc = found; }
						else Logs.warn('[V-Slice] video: no encontre el archivo ' + s + ' (ni por nombre en la carpeta del mod)');
					}
				}
			}
		} catch (e) {}
		try ok = super.load(cast loc, options) catch (e) Logs.error('[V-Slice] video: excepcion al cargar: ' + Std.string(e));
		Logs.trace('[V-Slice] video: load ' + Std.string(location) + ' -> ' + ok, VERBOSE);
		if (!ok && !__err) { __err = true; try bitmap.onEncounteredError.dispatch("load fallo") catch (e) {} }
		return ok;
	}

	public override function play():Bool {
		__watch = true; __t = 0;
		return super.play();
	}

	/** En V-Slice `resume()` tambien arranca un video que se cargo y nunca se reprodujo. */
	public override function resume():Void {
		if (!__watch) play(); else super.resume();
	}

	public override function update(elapsed:Float):Void {
		super.update(elapsed);
		// Si el video nunca arranca, avisamos como error para que el script quite las barras negras.
		if (__watch && !__fmt && !__err) {
			__t += elapsed;
			if (__t > 8) {
				__err = true; __watch = false;
				Logs.error('[V-Slice] video: sin formato tras 8s, se cancela');
				try bitmap.onEncounteredError.dispatch("timeout") catch (e) {}
			}
		}
	}
}
#else
/** Sin soporte de video en esta compilacion: carga siempre falla y los scripts siguen. */
class VSVideoSprite extends VSFunkinSprite {
	public var bitmap:Dynamic = {
		onEncounteredError: {add: function(?f:Dynamic, ?o:Dynamic) {}},
		onEndReached: {add: function(?f:Dynamic, ?o:Dynamic) {}},
		onFormatSetup: {add: function(?f:Dynamic, ?o:Dynamic) {}},
		isPlaying: false, time: 0, volume: 0
	};
	public function load(?p:Dynamic, ?o:Dynamic):Bool return false;
	public function play():Bool return false;
	public function pause():Void {}
	public function resume():Void {}
}
#end

/** `VideoCutscene.play(ruta)` de V-Slice: pantalla completa y al terminar (o saltarla) arranca la cuenta regresiva. */
class VSVideoCutscene {
	public static function play(path:String, ?type:Dynamic):Void {
		var ps = PlayState.instance;
		if (ps == null || path == null) return;
		Logs.trace('[V-Slice] VideoCutscene.play "$path"', VERBOSE);
		ps.inCutscene = true;
		ps.persistentUpdate = false;
		ps.openSubState(new funkin.game.cutscenes.VideoCutscene(path, function() {
			ps.persistentDraw = true;
			ps.startCountdown();
		}));
		ps.persistentDraw = false;
	}
	public static function isPlaying():Bool
		return PlayState.instance != null && (PlayState.instance.inCutscene || VSCutscenes.VSCutscenePlayer.overlayActive());
	public static function pauseVideo():Void VSCutscenes.VSCutscenePlayer.setPaused(true);
	public static function resumeVideo():Void VSCutscenes.VSCutscenePlayer.setPaused(false);
}

/** `AtlasText` de V-Slice (solo se usa para mensajes de error): un FlxText normal. */
class VSAtlasText extends FlxText {
	public var zIndex:Int = 0;
	public function new(x:Float = 0, y:Float = 0, text:String = "", ?font:String) {
		super(x, y, 0, text == null ? "" : text, 32);
		setFormat(null, 32, 0xFFFFFFFF, "left", OUTLINE, 0xFF000000);
	}
}
