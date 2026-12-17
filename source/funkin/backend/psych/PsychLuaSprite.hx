package funkin.backend.psych;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;

/**
 * Los mods de Psych asumen una pantalla de 1280x720. En el estilo "Full" de CE-SLICE
 * FlxG.width es mayor, asi que lo que dibuja un Lua en la HUD quedaba pegado a la izquierda.
 * Aqui se corrige solo al dibujar (x/y que ve el Lua no cambian):
 *  - se centra en la pantalla ancha
 *  - si el sprite cubre todo el ancho (fondos, barras, overlays) se estira
 */
class PsychShift {
	public static inline var BASE_W:Float = 1280;

	public static function offset():Float {
		var d = (FlxG.width - BASE_W) / 2;
		return d > 0.5 ? d : 0;
	}

	public static function hudCam(s:FlxSprite):Bool {
		var g = PsychProps.game;
		if (g == null || s.cameras == null) return false;
		for (c in s.cameras) if (c == g.camHUD || c == PsychProps.camOther) return true;
		return false;
	}
}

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
