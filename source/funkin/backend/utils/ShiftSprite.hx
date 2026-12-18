package funkin.backend.utils;

import flixel.FlxG;
import flixel.FlxSprite;

/**
 * FlxSprite que usan los scripts (hx) de mods hechos para 1280x720.
 * En el estilo "Full" (FlxG.width > 1280) lo que esta fijo en pantalla (HUD, overlays) se dibuja:
 *  - estirado y centrado si cubre los 1280 originales (pantalla oscura, barras, filtros)
 *  - centrado si el mod es de Psych (coordenadas fijas de 1280)
 * Solo cambia el dibujo; x/y/scale que ve el script no se tocan.
 */
class ShiftSprite extends FlxSprite {
	override function draw() {
		var d = (FlxG.width - 1280) / 2;
		var game = funkin.game.PlayState.instance;
		if (d <= 0.5 || game == null) return super.draw();
		var psych = funkin.backend.psych.PsychProps.active;
		var fixedOnScreen = scrollFactor.x == 0 && scrollFactor.y == 0;
		var hud = fixedOnScreen;
		if (!hud && cameras != null) for (c in cameras) if (c != null && c != game.camGame) { hud = true; break; }
		if (!hud || scrollFactor.x != 0) return super.draw();

		var ox = x, sx = scale.x;
		var w = Math.abs(frameWidth * scale.x);
		if (w >= 1216 && w < FlxG.width * 0.98 && ox <= 2 && ox + w >= 1278) {
			scale.x = sx * FlxG.width / 1280;
			x = ox + d;
		} else if (psych) {
			x = ox + d;
		} else return super.draw();
		super.draw();
		x = ox;
		scale.x = sx;
	}
}
