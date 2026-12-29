package funkin.backend.vslice.api;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.tweens.FlxTween;
import funkin.game.PlayState;

/** Barras negras del evento `BlackBarsEvent`: van en camHUD, detras de todo lo demas del HUD. */
class VSBars {
	static var owner:PlayState = null;
	static var top:FlxSprite;
	static var bottom:FlxSprite;
	static var tweens:Array<FlxTween> = [];

	static function bar(ps:PlayState, y:Float):FlxSprite {
		var s = new FlxSprite(-FlxG.width * 0.15, y);
		s.makeGraphic(1, 1, 0xFF000000);
		s.scale.set(FlxG.width * 1.3, FlxG.height);
		s.updateHitbox();
		s.scrollFactor.set();
		s.cameras = [ps.camHUD];
		ps.insert(0, s);
		return s;
	}

	public static function tween(size:Float, duration:Float, ?ease:Float->Float):Void {
		var ps = PlayState.instance;
		if (ps == null || Math.isNaN(size)) return;
		if (owner != ps) {
			owner = ps;
			tweens = [];
			top = bar(ps, -FlxG.height);
			bottom = bar(ps, FlxG.height);
		}
		for (t in tweens) t.cancel();
		var time = Math.isNaN(duration) || duration <= 0 ? 0.001 : duration;
		tweens = [
			FlxTween.tween(top, {y: -FlxG.height + size}, time, {ease: ease}),
			FlxTween.tween(bottom, {y: FlxG.height - size}, time, {ease: ease})
		];
	}
}

/** La clase `air.CinematicBars` que traen algunos mods. */
class VSCinematicBars extends FlxSpriteGroup {
	public var topBar:FlxSprite;
	public var bottomBar:FlxSprite;
	public var zIndex:Int = 0;

	public function new() {
		super();
		topBar = half(-FlxG.height / 2);
		bottomBar = half(FlxG.height);
	}

	function half(y:Float):FlxSprite {
		var s = new FlxSprite(-25, y);
		s.makeGraphic(Std.int(FlxG.width + 50), Std.int(FlxG.height / 2), 0xFF000000);
		add(s);
		return s;
	}

	public function tweenToPercent(percent:Float, beats:Float = 1, ?ease:Float->Float):Void {
		var time = funkin.backend.system.Conductor.crochet * beats / 1000;
		var offset = FlxG.height / 2 * percent;
		FlxTween.tween(topBar, {y: y - FlxG.height / 2 + offset}, time, {ease: ease});
		FlxTween.tween(bottomBar, {y: y + FlxG.height - offset}, time, {ease: ease});
	}

	public function hide(beats:Float = 1, ?ease:Float->Float):Void
		tweenToPercent(0, beats, ease);

	public function show(beats:Float = 1, ?ease:Float->Float):Void
		tweenToPercent(0.175, beats, ease);
}
