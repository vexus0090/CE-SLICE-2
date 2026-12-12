package funkin.backend.vslice.api;

import flixel.text.FlxText;
import funkin.game.PlayState;

#if VIDEO_CUTSCENES
/** `FunkinVideoSprite` de V-Slice (hxvlc). Anade `zIndex`, que los scripts leen/escriben. */
class VSVideoSprite extends hxvlc.flixel.FlxVideoSprite {
	public var zIndex:Int = 0;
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
	public static function isPlaying():Bool return PlayState.instance != null && PlayState.instance.inCutscene;
}

/** `AtlasText` de V-Slice (solo se usa para mensajes de error): un FlxText normal. */
class VSAtlasText extends FlxText {
	public var zIndex:Int = 0;
	public function new(x:Float = 0, y:Float = 0, text:String = "", ?font:String) {
		super(x, y, 0, text == null ? "" : text, 32);
		setFormat(null, 32, 0xFFFFFFFF, "left", OUTLINE, 0xFF000000);
	}
}
