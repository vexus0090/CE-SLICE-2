package funkin.backend.psych;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;

class PsychLuaText extends FlxText {
	override function draw() {
		var d = PsychShift.offset();
		if (d <= 0 || !PsychShift.hudCam(this)) return super.draw();
		var ox = x;
		x = ox + d;
		super.draw();
		x = ox;
	}
}
