package funkin.backend.vslice.api;

import flixel.FlxG;

/** `funkin.audio.FunkinSound` de V-Slice (solo lo que suelen usar los scripts). */
class VSFunkinSound {
	public static function playOnce(path:String, volume:Float = 1.0, ?onComplete:Void->Void, ?onLoad:Void->Void):Dynamic {
		var s = FlxG.sound.play(path, volume, false, null, true, onComplete);
		if (onLoad != null) onLoad();
		return s;
	}

	public static function playMusic(path:String, ?params:Dynamic):Bool {
		FlxG.sound.playMusic(path);
		return true;
	}
}
