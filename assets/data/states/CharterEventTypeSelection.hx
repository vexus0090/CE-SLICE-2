// Lista "Choose an event type..." del Chart Editor — version tactil (Android)
// Ubicacion: mods/TuMod/data/states/CharterEventTypeSelection.hx
//
// Problema original: la lista solo se desplazaba con la rueda del mouse.
// Ahora puedes ARRASTRAR la lista con el dedo (arriba/abajo). Si arrastras, no se elige ningun evento por error;
// un toque normal (sin arrastrar) elige como siempre.
// + Junto a "Cancelar" hay un boton "Mas": muestra los eventos que no caben (baja una pagina; al llegar al final vuelve al inicio).

import funkin.editors.ui.UIButton;

var dragging:Bool = false;
var moved:Bool = false;
var startY:Float = 0;
var lastY:Float = 0;
var restore:Int = 0;
var saved:Array<Bool> = [];
var DRAG_MIN:Float = 14;    // cuanto hay que mover el dedo para que cuente como arrastre
var tmpQ:Dynamic = null;

function lockButtons(lock:Bool) {
	if (lock) {
		saved = [];
		for (b in buttons) saved.push(b.shouldPress);
		for (b in buttons) { b.shouldPress = false; b.selectable = false; }
	} else {
		for (k in 0...buttons.length) {
			if (k < saved.length) buttons[k].shouldPress = saved[k];
		}
	}
}

function update(elapsed:Float) {
	if (buttonCameras == null || buttons.length == 0) return;
	try {
		if (restore > 0) {
			restore--;
			if (restore == 0) lockButtons(false);
		}

		var my:Float = FlxG.mouse.screenY;
		if (FlxG.mouse.justPressed) {
			var mx:Float = FlxG.mouse.screenX;
			if (mx >= buttonCameras.x && mx <= buttonCameras.x + buttonCameras.width && my >= buttonCameras.y && my <= buttonCameras.y + buttonCameras.height) {
				if (restore > 0) { restore = 0; lockButtons(false); }
				dragging = true;
				moved = false;
				startY = my;
				lastY = my;
			}
		}

		if (dragging) {
			if (FlxG.mouse.pressed) {
				if (!moved && Math.abs(my - startY) > DRAG_MIN) {
					moved = true;
					lockButtons(true);
				}
				if (moved) {
					var last:Dynamic = buttons[buttons.length - 1];
					var maxS:Float = Math.max(0, (last.y + last.bHeight) - buttonCameras.height);
					var z:Float = buttonCameras.zoom > 0 ? buttonCameras.zoom : 1;
					buttonCameras.scroll.y = Math.max(0, Math.min(maxS, buttonCameras.scroll.y - (my - lastY) / z));
					for (b in buttons) { b.shouldPress = false; b.selectable = false; }
				}
				lastY = my;
			} else {
				// soltar: los botones siguen bloqueados este frame (para que no se elija nada) y se liberan despues
				dragging = false;
				if (moved) { restore = 3; moved = false; }
			}
		}
	} catch (ex:Dynamic) {}
}

var moreBtn:Dynamic = null;
var lastMoreLabel:String = "";

function moreCb() {
	if (buttons.length == 0) return;
	var last:Dynamic = buttons[buttons.length - 1];
	var maxS:Float = Math.max(0, (last.y + last.bHeight) - buttonCameras.height);
	if (maxS <= 0) return;
	var cur:Float = buttonCameras.scroll.y;
	if (cur >= maxS - 1) buttonCameras.scroll.y = 0;
	else buttonCameras.scroll.y = Math.min(maxS, cur + buttonCameras.height - 40);
}

function postCreate() {
	var cancel:Dynamic = null;
	try {
		// Cancelar = primer UIButton de la ventana que no es de la lista de eventos
		for (m in members) {
			if (m != null && (m is UIButton) && buttons.indexOf(m) < 0) { cancel = m; break; }
		}
		if (cancel == null || buttons.length == 0) return;

		// solo hace falta "Mas" si la lista no cabe completa
		var last:Dynamic = buttons[buttons.length - 1];
		if ((last.y + last.bHeight) - buttonCameras.height <= 0) return;

		var full:Float = cancel.bWidth;
		var half:Int = Std.int((full - 10) / 2);
		cancel.bWidth = half;
		try { cancel.field.fieldWidth = half; } catch (ex:Dynamic) {}
		moreBtn = new UIButton(cancel.x + half + 10, cancel.y, "Mas", moreCb, half, 32);
		try { moreBtn.field.fieldWidth = half; } catch (ex:Dynamic) {}
		add(moreBtn);
	} catch (ex:Dynamic) {
		// si falla se deja Cancelar completo
	}
}

function postUpdate(elapsed:Float) {
	if (moreBtn == null || buttons.length == 0) return;
	try {
		var last:Dynamic = buttons[buttons.length - 1];
		var maxS:Float = Math.max(0, (last.y + last.bHeight) - buttonCameras.height);
		var lab:String = (buttonCameras.scroll.y >= maxS - 1) ? "Inicio" : "Mas";
		if (lab != lastMoreLabel) { lastMoreLabel = lab; moreBtn.field.text = lab; }
	} catch (ex:Dynamic) {}
}
