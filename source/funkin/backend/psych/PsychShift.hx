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

	/** true si la camara por nombre es de HUD (no la del juego). */
	public static function hudCamName(n:String):Bool
		return n != null && n.toLowerCase() != "camgame" && n.toLowerCase() != "game";

	public static function hudCam(s:FlxSprite):Bool {
		var g = PsychProps.game;
		if (g == null) return false;
		// fijo en pantalla (scrollFactor 0) = capa de HUD/overlay aunque este en la camara del juego
		if (s.scrollFactor.x == 0 && s.scrollFactor.y == 0) return true;
		if (s.cameras == null) return false;
		for (c in s.cameras) if (c != null && c != g.camGame) return true;
		return false;
	}
}

