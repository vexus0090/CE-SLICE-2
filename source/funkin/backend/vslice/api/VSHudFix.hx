package funkin.backend.vslice.api;

import funkin.game.HudCamera;
import funkin.game.PlayState;

/**
 * V-Slice no voltea el HUD en downscroll: los scripts colocan todo con posiciones absolutas (`Preferences.downscroll ? 30 : 580`).
 * Codename si lo voltea (HudCamera.downscroll), asi que sin esto todo lo que ponen los scripts queda volteado dos veces.
 * - Los elementos nativos del HUD pasan a su posicion ya volteada y se marcan `noFlip` (el aspecto no cambia, pero `healthBar.y` es el de V-Slice).
 * - Los sprites que el script anade a camHUD se marcan `noFlip` (ver `mark`).
 */
class VSHudFix {
	static var done:PlayState = null;

	/** lo que los scripts ponen en camHUD por debajo de los iconos (zIndex < 850 en V-Slice) */
	static var under:Array<flixel.FlxBasic> = [];
	static var underOwner:PlayState = null;

	public static function addUnder(o:flixel.FlxBasic):Void {
		if (underOwner != PlayState.instance) {
			underOwner = PlayState.instance;
			under = [];
		}
		under.push(o);
	}

	/** V-Slice ordena por zIndex: los iconos deben quedar encima de las barras de vida propias del mod. */
	public static function raiseIcons():Void {
		var ps = PlayState.instance;
		if (ps == null) return;
		// si el mod oculto la barra nativa, tambien sobra el texto de puntuacion nativo
		if (ps.healthBar != null && !ps.healthBar.visible)
			for (text in [ps.scoreTxt, ps.missesTxt, ps.accuracyTxt]) if (text != null) text.visible = false;
		if (underOwner != ps) return;
		for (icon in [ps.iconP1, ps.iconP2]) {
			if (icon == null) continue;
			var at = ps.members.indexOf(icon);
			if (at < 0) continue;
			var highest = -1;
			for (o in under) {
				var i = ps.members.indexOf(o);
				if (i > highest) highest = i;
			}
			if (highest <= at) continue;
			ps.remove(icon, true);
			ps.insert(highest, icon); // `highest` bajo una posicion al quitar el icono
		}
	}

	public static function apply():Void {
		var ps:PlayState = PlayState.instance;
		if (ps == null || done == ps) return;
		done = ps;
		try {
			var cam:HudCamera = ps.camHUD;
			if (cam == null || !cam.downscroll) return;
			if (cam.noFlip == null) cam.noFlip = [];
			var list:Array<Dynamic> = [ps.healthBarBG, ps.healthBar, ps.iconP1, ps.iconP2, ps.scoreTxt, ps.missesTxt, ps.accuracyTxt];
			for (o in list) {
				if (o == null || cam.noFlip.indexOf(o) >= 0) continue;
				o.y = cam.height - o.y - o.height;
				cam.noFlip.push(o);
			}
			Logs.trace('[V-Slice] HUD sin voltear (downscroll)', VERBOSE);
		} catch (e:Dynamic) {
			Logs.error('[V-Slice] HudFix: ${Std.string(e)}');
		}
	}

	/** Un sprite que un script puso en camHUD: su Y ya viene calculada para downscroll, no hay que voltearla. */
	public static function mark(o:Dynamic):Void {
		try {
			var ps:PlayState = PlayState.instance;
			if (ps == null || ps.camHUD == null || !ps.camHUD.downscroll) return;
			// `cameras` es una propiedad con getter: Reflect.field no la devuelve en C++, hay que usar getProperty
			var cams:Array<Dynamic> = Reflect.getProperty(o, "cameras");
			if (cams == null || cams.indexOf(ps.camHUD) < 0) return;
			if (ps.camHUD.noFlip == null) ps.camHUD.noFlip = [];
			if (ps.camHUD.noFlip.indexOf(o) < 0) ps.camHUD.noFlip.push(o);
		} catch (e:Dynamic) {}
	}
}
