package funkin.backend.vslice.api;

import flixel.FlxG;
import flixel.util.FlxTimer;
import funkin.backend.vslice.VSliceReport;
import funkin.game.PlayState;

/** `funkin.play.cutscene.type.CutsceneType` */
class CutsceneType {
	public static var VIDEO:String = "VIDEO";
}

/** `funkin.play.Countdown` */
class VSCountdown {
	public static function performCountdown(?a:Dynamic):Bool {
		start(false);
		return true;
	}

	public static function skipCountdown():Void start(true);

	public static function stopCountdown():Void {}

	static function start(skip:Bool):Void {
		var ps = PlayState.instance;
		if (ps == null) return;
		// diferido: los scripts llaman esto mientras el evento de la cuenta todavia se esta procesando
		new FlxTimer().start(0.01, function(_) {
			if (PlayState.instance != ps || ps.startedCountdown) return;
			if (skip) ps.introLength = 0;
			// V-Slice vuelve a avisar `onCountdownStart` tras una cinematica (no asi al saltar la cuenta)
			else @:privateAccess ps._startCountdownCalled = false;
			ps.startCountdown();
		});
	}
}

class VSSignal {
	var list:Array<Dynamic> = [];

	public function new() {}

	public function add(f:Dynamic):Void list.push(f);
	public function addOnce(f:Dynamic):Void list.push(f);
	public function isEmpty():Bool return list.length == 0;
	public function dispatch():Void
		for (f in list) try Reflect.callMethod(null, f, []) catch (e:Dynamic) VSliceReport.error("CutsceneQueue", Std.string(e));
}

/** `funkin.play.cutscene.CutsceneQueue`, solo videos. */
class CutsceneQueue {
	public var onCutsceneQueueEnded:VSSignal = new VSSignal();

	var videos:Array<String> = [];

	public function new() {}

	public function queueCutscene(id:String, type:Dynamic, ?params:Dynamic):Void {
		var path:Dynamic = params == null ? null : Reflect.field(params, "videoAsset");
		if (path != null) videos.push(Std.string(path));
	}

	public function play():Void next();

	function next():Void {
		var ps = PlayState.instance;
		if (ps == null) return;
		var path = videos.shift();
		if (path == null) {
			finish(ps);
			return;
		}
		if (!VSCutscenePlayer.exists(path)) {
			VSliceReport.error("CutsceneQueue", "falta el video " + path);
			next();
			return;
		}
		// a mitad de cancion el video va encima sin pausar; antes o al final, como cinematica
		if (ps.startedCountdown && !ps.startingSong && onCutsceneQueueEnded.isEmpty())
			VSCutscenePlayer.overlay(path, next);
		else
			VSCutscenePlayer.blocking(path, next);
	}

	function finish(ps:PlayState):Void {
		if (!onCutsceneQueueEnded.isEmpty()) onCutsceneQueueEnded.dispatch();
		else if (!ps.startedCountdown) VSCountdown.performCountdown();
	}
}

/** `PlayState.instance.cutscenePlayer` */
class VSCutscenePlayer {
	static var video:VSVideo.VSVideoSprite = null;
	static var owner:PlayState = null;

	public function new() {}

	public function playQueue(queue:CutsceneQueue):Void {
		// diferido por la misma razon que la cuenta regresiva
		new FlxTimer().start(0.01, function(_) queue.play());
	}

	public static function overlayActive():Bool
		return video != null && owner == PlayState.instance;

	public static function setPaused(paused:Bool):Void {
		if (!overlayActive()) return;
		if (paused) video.pause(); else video.resume();
	}

	public static function exists(path:String):Bool {
		try {
			return openfl.utils.Assets.exists(path) || Paths.assetsTree.existsSpecific(path, "BINARY") || sys.FileSystem.exists(path);
		} catch (e:Dynamic) {}
		return true;
	}

	public static function blocking(path:String, done:Void->Void):Void {
		var ps = PlayState.instance;
		ps.inCutscene = true;
		ps.persistentUpdate = false;
		ps.openSubState(new funkin.game.cutscenes.VideoCutscene(path, function() {
			ps.persistentDraw = true;
			ps.inCutscene = false;
			done();
		}));
		ps.persistentDraw = false;
	}

	public static function overlay(path:String, done:Void->Void):Void {
		var ps = PlayState.instance;
		var sprite = new VSVideo.VSVideoSprite(0, 0);
		var cam = VSPlayState.instance.camCutscene;
		video = sprite;
		owner = ps;

		var ended = false;
		function end() {
			if (ended) return;
			ended = true;
			new FlxTimer().start(0.01, function(_) {
				if (PlayState.instance != ps) return;
				ps.remove(sprite, true);
				sprite.destroy();
				if (video == sprite) video = null;
				done();
			});
		}

		sprite.bitmap.onFormatSetup.add(function() {
			sprite.setGraphicSize(FlxG.width, FlxG.height);
			sprite.updateHitbox();
		});
		sprite.bitmap.onEndReached.add(function() end());
		sprite.bitmap.onEncounteredError.add(function(e:String) end());
		sprite.cameras = [cam];
		ps.add(sprite);
		if (sprite.load(path)) sprite.play(); else end();
	}
}
