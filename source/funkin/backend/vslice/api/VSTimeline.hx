package funkin.backend.vslice.api;

import flixel.FlxG;
import flixel.tweens.FlxTween;
import funkin.backend.system.Conductor;
import funkin.backend.vslice.VSliceReport;
import funkin.game.PlayState;

/** `funkin.util.SongSequence`: lista de {time (segundos de cancion), callback}. */
class VSSongSequence {
	public var startTime:Float = 0;
	public var running:Bool = true;

	var data:Array<Dynamic>;
	var index:Int = 0;
	var owner:PlayState;

	public function new(events:Array<Dynamic>) {
		data = events == null ? [] : events.copy();
		data.sort(function(a:Dynamic, b:Dynamic) return Reflect.compare(a.time, b.time));
		owner = PlayState.instance;
		FlxG.signals.postUpdate.add(update);
	}

	function update():Void {
		if (PlayState.instance != owner) {
			destroy();
			return;
		}
		if (!running) return;
		var now = Conductor.songPosition / 1000 - startTime;
		while (index < data.length && data[index].time <= now) {
			var callback:Dynamic = data[index++].callback;
			// un paso que falle no debe detener los siguientes
			if (callback != null) try Reflect.callMethod(null, callback, [])
				catch (e:Dynamic) VSliceReport.error("SongSequence paso " + index, Std.string(e));
		}
	}

	public function destroy():Void {
		running = false;
		FlxG.signals.postUpdate.remove(update);
	}
}

/** `funkin.tweens.FunkinTween.createTween`: un FlxTween con la duracion en milisegundos. */
class VSFunkinTween {
	public static function createTween(object:Dynamic, values:Dynamic, ?options:Dynamic):FlxTween {
		if (object == null || values == null) return null;
		var length:Dynamic = options == null ? null : options.lengthMs;
		return FlxTween.tween(object, values, length == null ? 1 : Math.max(0.001, length / 1000), {
			ease: options == null ? null : options.ease,
			onComplete: options == null ? null : options.onComplete
		});
	}
}
