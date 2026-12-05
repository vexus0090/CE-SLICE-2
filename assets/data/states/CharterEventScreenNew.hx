// Ventana de "editar evento" del Chart Editor — version tactil (Android)
// Ubicacion: mods/TuMod/data/states/CharterEventScreenNew.hx
//
// Problema original: cuando la ventana tiene muchos parametros (o se corta abajo de la pantalla) solo se podia
// bajar con la rueda del mouse. Aqui se agrega una BARRA DE DESPLAZAMIENTO a la derecha de los parametros:
// arrastra el cuadro morado (o toca en la barra) para subir/bajar.

import flixel.FlxSprite;
import flixel.math.FlxPoint;

var STRIP_W:Float = 26;     // ancho de la barra
var strip:Dynamic = null;
var thumb:Dynamic = null;
var scrolling:Bool = false;
var tmpP:FlxPoint = null;
var lastErrE:String = "";

function postCreate() {
	try {
		strip = new FlxSprite(0, 0).makeSolid(1, 1, 0x66000000);
		strip.cameras = [eventCam];
		strip.scrollFactor.set(0, 0);
		add(strip);
		thumb = new FlxSprite(0, 0).makeSolid(1, 1, 0xDD8E4CFF);
		thumb.cameras = [eventCam];
		thumb.scrollFactor.set(0, 0);
		add(thumb);
		tmpP = FlxPoint.get();
	} catch (ex:Dynamic) { lastErrE = Std.string(ex); }
}

// alto total del contenido de los parametros
function contentH():Float {
	var h:Float = 0;
	try {
		var last:Dynamic = paramsFields[paramsFields.length - 1];
		if (last != null) {
			h = last.y;
			var bh:Dynamic = null;
			try bh = last.bHeight catch (ex:Dynamic) {}
			h += (bh != null) ? bh : last.height;
		}
	} catch (ex:Dynamic) {}
	return h;
}

function postUpdate(elapsed:Float) {
	if (strip == null || thumb == null) return;
	try {
		var viewH:Float = eventCam.height;
		var total:Float = contentH();
		var maxS:Float = Math.max(0, total - viewH);
		var show:Bool = maxS > 0;
		strip.visible = show;
		thumb.visible = show;
		if (!show) { scrolling = false; return; }

		var sx:Float = eventCam.width - STRIP_W - 2;
		strip.scale.set(STRIP_W, viewH);
		strip.updateHitbox();
		strip.x = sx;
		strip.y = 0;

		var th:Float = Math.max(46, viewH * viewH / total);
		var travel:Float = viewH - th;

		var mp = FlxG.mouse.getPositionInCameraView(eventCam, tmpP);
		if (FlxG.mouse.justPressed && mp.x >= sx - 14 && mp.x <= sx + STRIP_W + 4 && mp.y >= 0 && mp.y <= viewH) scrolling = true;
		if (scrolling) {
			if (FlxG.mouse.pressed) {
				var f:Float = Math.max(0, Math.min(1, (mp.y - th / 2) / travel));
				eventCam.scroll.y = f * maxS;
			} else scrolling = false;
		}

		thumb.scale.set(STRIP_W, th);
		thumb.updateHitbox();
		thumb.x = sx;
		thumb.y = (eventCam.scroll.y / maxS) * travel;
	} catch (ex:Dynamic) { lastErrE = Std.string(ex); }
}

function destroy() {
	try tmpP.put() catch (ex:Dynamic) {}
}
