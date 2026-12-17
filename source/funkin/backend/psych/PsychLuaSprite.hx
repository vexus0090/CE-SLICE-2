package funkin.backend.psych;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;

class PsychLuaSprite extends FlxSprite {
	override function draw() {
		var d = PsychShift.offset();
		if (d <= 0 || !PsychShift.hudCam(this) || scrollFactor.x != 0) return super.draw();
		var ox = x, sx = scale.x;
		var w = Math.abs(frameWidth * scale.x);
		if (w >= PsychShift.BASE_W * 0.95 && ox <= 2 && ox + w >= PsychShift.BASE_W - 2)
			scale.x = sx * FlxG.width / PsychShift.BASE_W;
		x = ox + d;
		super.draw();
		x = ox;
		scale.x = sx;
	}
}

