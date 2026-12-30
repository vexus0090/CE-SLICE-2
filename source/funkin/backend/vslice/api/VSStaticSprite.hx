package funkin.backend.vslice.api;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.util.FlxTimer;

/** La clase `air.StaticSprite`: estatica a pantalla completa con su ruido (evento `play-static`). */
class VSStaticSprite extends FlxSprite {
	public var zIndex:Int = 0;
	public var staticSound:flixel.sound.FlxSound;
	public var staticTimer:FlxTimer;

	public function new(x:Float = 0, y:Float = 0) {
		super(x, y);
		frames = Paths.getSparrowAtlas('gameplay/general/images/static');
		animation.addByPrefix('loop', 'idle', 24, true);
		animation.play('loop');
		setGraphicSize(FlxG.width, FlxG.height);
		updateHitbox();
		scrollFactor.set();
		visible = false;
		alpha = 0.5;
		staticSound = FlxG.sound.load(Paths.sound('gameplay/sounds/staticnoise'), 1, true);
	}

	public function playStatic(time:Float):Void {
		if (staticTimer != null) staticTimer.cancel();
		visible = true;
		if (staticSound != null) staticSound.play(true);
		staticTimer = new FlxTimer().start(Math.max(0.05, time), function(_) {
			visible = false;
			if (staticSound != null) staticSound.stop();
		});
	}

	override function destroy():Void {
		if (staticTimer != null) staticTimer.cancel();
		if (staticSound != null) staticSound.stop();
		super.destroy();
	}
}
