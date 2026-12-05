// Chart Editor tactil para Android (Codename Engine)  — v2, hecho con tu Charter.hx real
// Ubicacion: mods/TuMod/data/states/Charter.hx
//
//  1) BARRA DE ARRIBA mas grande: reemplaza File / Edit / Chart / View / Song / Note > / Snap > / Playback >
//     (la original se oculta). Al tocar un boton se abre el MISMO menu del editor. Tambien trae - 1.00x + (velocidad).
//  2) BARRA DE ABAJO estilo FNF original: tiempo / beat / step | |<  <<  >  >>  >| | dificultad, BPM, snap, tiempo restante
//     + barra de progreso (toca o arrastra para ir a cualquier parte).
//  3) TOQUES PRECISOS: los botones de este script reaccionan en el momento en que tocas (con un margen extra
//     alrededor, TAP_PAD). Antes fallaban porque un toque rapido llega al juego como "soltar" sin "presionar" y
//     el editor aun no habia detectado el boton bajo el dedo.
//
// Esconde tambien los botones flotantes del port (OVERLAY_HIDE).

import funkin.editors.ui.UIButton;
import funkin.editors.ui.UISliceSprite;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import funkin.game.Character;
import funkin.game.Stage;
import funkin.backend.chart.EventsData;
import flixel.FlxCamera;
import openfl.geom.Point;
import funkin.backend.system.Conductor;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;

// ---- AJUSTES ----
var TOP_H:Int = 48;                // alto de la barra de arriba (la original mide unos 23)
var TOP_TEXT:Int = 20;             // tamano del texto de los botones de arriba
var BAR_H:Int = 64;                // alto de la barra de abajo
var PROGRESS_H:Int = 12;           // alto de la barra de progreso
var BTN_W:Int = 70;                // ancho de los botones |< << > >> >|
var BTN_H2:Int = 46;
var TAP_PAD:Float = 10;            // margen extra (px) alrededor de cada boton para acertar mas facil
var SHOW_ENGINE_INFO:Bool = false; // true = mantiene el cuadro de texto original (tiempo/beat/step/compas...) arriba a la derecha
var BAR_COLOR:Int = 0xFF1B1B20;
var TOP_COLOR:Int = 0xFF26262E;
var PROGRESS_BACK:Int = 0xFF2A1B4D;
var PROGRESS_FILL:Int = 0xFF8E4CFF;
var HEAD_S:Float = 0.7;           // tamano de la barra morada de los iconos (1 = original, 0.6 = mas chica)
var DRAG_H:Float = 46;             // alto de la zona de arriba de una ventana con la que se puede arrastrar (titulo)
var OVERLAY_HIDE:Bool = true;
var OVERLAY_NAMES:Array<String> = ["touchpad", "virtualpad", "mobilecontrols", "mobilepad", "hitbox", "vpad"];

var built:Bool = false;
var START_DELAY:Float = 3.0;       // segundos que espera al entrar al editor antes de cambiar la interfaz (para que cargue todo bien)
var waited:Float = 0;
var frameN:Int = 0;
var lastErr:String = "";
var tmpPt:FlxPoint = null;

var regs:Array<Dynamic> = [];      // zonas tactiles: {b, cb, kind}
var topBtns:Array<Dynamic> = [];
var topBg:Dynamic = null;
var barBg:Dynamic = null;
var zoneRect:Array<Float> = [0, 0, 0, 0];
var progBack:Dynamic = null;
var progFill:Dynamic = null;
var tTime:Dynamic = null;
var tBeat:Dynamic = null;
var tInfo:Dynamic = null;
var tRemain:Dynamic = null;
var tSpeed:Dynamic = null;
var btnQuant:Dynamic = null;
var btnPlay:Dynamic = null;
var btnSpeedDown:Dynamic = null;
var btnSpeedUp:Dynamic = null;

var downSeen:Bool = false;
var scrubbing:Bool = false;
var scrubWasPlaying:Bool = false;
var openIdx:Int = -1;

var lastTime:String = "";
var lastBeat:String = "";
var lastInfo:String = "";
var lastRemain:String = "";
var lastQuant:String = "";
var lastSpeed:String = "";
var lastPlaying:Bool = false;
var appliedTopH:Bool = false;

// ---------- utilidades ----------
function pad2(n:Int):String {
	return n < 10 ? "0" + n : "" + n;
}

function fmtTime(ms:Float):String {
	if (ms < 0) ms = 0;
	var tot:Int = Std.int(ms / 10);
	return pad2(Std.int(tot / 6000)) + ":" + pad2(Std.int(tot / 100) % 60) + "." + pad2(tot % 100);
}

function fmtTotal(ms:Float):String {
	if (ms < 0) ms = 0;
	var sec:Int = Std.int(ms / 1000);
	return pad2(Std.int(sec / 60)) + ":" + pad2(sec % 60);
}

function fmtRemain(ms:Float):String {
	if (ms < 0) ms = 0;
	var s:Int = Std.int(ms / 1000);
	return "-" + pad2(Std.int(s / 60)) + ":" + pad2(s % 60);
}

function songLen():Float {
	var l:Float = 0;
	try l = FlxG.sound.music.length catch (ex:Dynamic) {}
	return l;
}

// mientras suena, Conductor.songPosition no avanza en este editor: se usa el tiempo del audio
function curPos():Float {
	var t:Float = Conductor.songPosition;
	try { if (FlxG.sound.music.playing) t = FlxG.sound.music.time; } catch (ex:Dynamic) {}
	return t;
}

function isPlaying():Bool {
	var p:Bool = false;
	try p = FlxG.sound.music.playing catch (ex:Dynamic) {}
	return p;
}

// las funciones de mover (|<, <<, >>, >|) del editor no hacen nada si suena: primero se pausa
function pauseIfPlaying() {
	if (isPlaying()) { try _playback_play(null) catch (ex:Dynamic) { lastErr = "pausa: " + Std.string(ex); } }
}

// ---------- acciones ----------
function aStart() { pauseIfPlaying(); try _song_start(null) catch (ex:Dynamic) { lastErr = "start: " + Std.string(ex); } }
function stepNow():Float {
	var st:Float = 0;
	try st = Conductor.getTimeInSteps(Conductor.songPosition) catch (ex:Dynamic) { try st = Conductor.curStepFloat catch (e2:Dynamic) {} }
	return st;
}

// salta de 4 en 4 steps y siempre cae justo al inicio de un bloque de 4 (la linea blanca del medio queda alineada)
function jumpSteps(dir:Int) {
	pauseIfPlaying();
	try {
		var st:Float = stepNow();
		var target:Float = dir < 0 ? (Math.ceil(st / 4 - 0.001) * 4 - 4) : (Math.floor(st / 4 + 0.001) * 4 + 4);
		if (target < 0) target = 0;
		var t:Float = Conductor.getTimeForStep(target);
		var l:Float = songLen();
		if (l > 0 && t > l) t = l;
		Conductor.songPosition = t;
	} catch (ex:Dynamic) { lastErr = "salto: " + Std.string(ex); }
}
function aBack() { jumpSteps(-1); }
function aPlay() { try _playback_play(null) catch (ex:Dynamic) { lastErr = "play: " + Std.string(ex); } }
function aForward() { jumpSteps(1); }
function aEnd() { pauseIfPlaying(); try _song_end(null) catch (ex:Dynamic) { lastErr = "end: " + Std.string(ex); } }
function aSpeedDown() { try _playback_speed_lower(null) catch (ex:Dynamic) {} }
function aSpeedUp() { try _playback_speed_raise(null) catch (ex:Dynamic) {} }
function aSpeedReset() { try _playback_speed_reset(null) catch (ex:Dynamic) {} }

function aQuant() {
	try {
		var i:Int = quants.indexOf(quant);
		quant = quants[(i + 1) % quants.length];
		buildSnapsUI();
	} catch (ex:Dynamic) { lastErr = "snap: " + Std.string(ex); }
}

// ---------- abrir el Stage Editor con los personajes / cambios / camaras de esta cancion ----------
function stageToast(t:String) {
	try {
		if (stageMsg == null) {
			stageMsg = mkText(22, 700);
			stageMsg.x = (FlxG.width - 700) / 2;
			stageMsg.y = TOP_H + 14;
			stageMsg.alignment = "center";
			stageMsg.color = 0xFFFFD166;
		}
		stageMsg.text = t;
		stageMsg.visible = true;
		new FlxTimer().start(3, function(_) { if (stageMsg != null) stageMsg.visible = false; });
	} catch (ex:Dynamic) { lastErr = "aviso: " + Std.string(ex); }
}

function slotName(i:Int):String {
	var nm:String = i == 0 ? "dad" : (i == 1 ? "boyfriend" : "girlfriend");
	try {
		var sl:Dynamic = strumLines.members[i].strumLine;
		var pos:Dynamic = sl.position;
		if (pos != null && Std.string(pos) != "" && Std.string(pos) != "null") nm = Std.string(pos);
		else {
			var ty:Int = Std.int(sl.type);
			nm = ty == 0 ? "dad" : (ty == 1 ? "boyfriend" : "girlfriend");
		}
	} catch (ex:Dynamic) {}
	return nm;
}

function stepOf(ms:Float):Int {
	var st:Float = 0;
	try st = Conductor.getStepForTime(ms) catch (ex:Dynamic) { st = 0; }
	if (st != st) st = 0;
	return Std.int(Math.round(st));
}

function aOpenStage() {
	pauseIfPlaying();
	try {
		var uns:Bool = false;
		try { var u:Dynamic = undos.unsaved; uns = (u != null && u != false && u != 0); } catch (ex:Dynamic) {}
		if (uns && !stageWarn) {
			stageWarn = true;
			stageToast("Hay cambios sin guardar en el chart. Toca Stage otra vez para abrir igual.");
			new FlxTimer().start(4, function(_) { stageWarn = false; });
			return;
		}
		try rebuildCharEvs() catch (ex:Dynamic) {}
		var stg:String = "";
		try { stg = Std.string(PlayState.SONG.stage); } catch (ex:Dynamic) {}
		if (stg == "" || stg == "null") stg = "stage";
		var chars:Array<Dynamic> = [];
		for (i in 0...strumLines.members.length) {
			try {
				var cl:Dynamic = strumLines.members[i].strumLine.characters;
				if (cl != null && cl.length > 0) chars.push([slotName(i), Std.string(cl[0]), i]);
			} catch (ex:Dynamic) {}
		}
		var chg:Array<Dynamic> = [];
		for (e in charEvs) chg.push([stepOf(e[0]), slotName(e[1]), e[2]]);
		var cams:Array<Dynamic> = [];
		for (g in [leftEventsGroup, rightEventsGroup]) {
			for (e in g.members) {
				if (e == null) continue;
				var evs:Dynamic = null;
				try evs = e.events catch (ex:Dynamic) {}
				if (evs == null) continue;
				for (ev in evs) {
					try {
						if (Std.string(ev.name).toLowerCase() == "camera movement") {
							var si:Int = Std.parseInt(Std.string(ev.params[0]));
							cams.push([stepOf(evTime(e, ev)), slotName(si)]);
						}
					} catch (ex:Dynamic) {}
				}
			}
		}
		cams.sort(function(a, b) { return a[0] < b[0] ? -1 : (a[0] > b[0] ? 1 : 0); });
		var song:String = "";
		var diff:String = "";
		var vari:String = "";
		try song = Std.string(__song) catch (ex:Dynamic) {}
		try diff = Std.string(__diff) catch (ex:Dynamic) {}
		try vari = Std.string(__variant) catch (ex:Dynamic) {}
		try {
			var cc:Dynamic = Type.resolveClass("funkin.editors.charter.Charter");
			if (song == "" || song == "null") song = Std.string(Reflect.field(cc, "__song"));
			if (diff == "" || diff == "null") diff = Std.string(Reflect.field(cc, "__diff"));
			if (vari == "null") vari = Std.string(Reflect.field(cc, "__variant"));
		} catch (ex:Dynamic) {}
		if (song == "" || song == "null") { try song = Std.string(PlayState.SONG.meta.name) catch (ex:Dynamic) {} }
		if (vari == "null") vari = "";
		var steps:Int = 0;
		try steps = stepOf(songLen()) catch (ex:Dynamic) {}
		var bpm:Float = 100;
		try bpm = Conductor.bpm catch (ex:Dynamic) {}
		FlxG.switchState(new ModState("MiStageEditor", {stage: stg, chart: {song: song, diff: diff, variant: vari, chars: chars, chg: chg, cams: cams, steps: steps, bpm: bpm}}));
	} catch (ex:Dynamic) { lastErr = "stage editor: " + Std.string(ex); stageToast("No se pudo abrir el Stage Editor: " + Std.string(ex).substr(0, 60)); }
}

// ---------- menus de arriba ----------
function tryClose() {
	try closeCurrentContextMenu() catch (ex:Dynamic) {}
}

function topOpen(i:Int) {
	if (curContextMenu != null && openIdx == i) {
		tryClose();
		openIdx = -1;
		return;
	}
	var childs:Dynamic = null;
	try {
		// los menus que cambian (cancion, notas, snap) se vuelven a armar para que salgan al dia
		if (i == 4) childs = buildSongUI();
		else if (i == 5) childs = buildNoteTypesUI();
		else if (i == 6) childs = buildSnapsUI();
	} catch (ex:Dynamic) {}
	if (childs == null) { try childs = topMenu[i].childs catch (ex:Dynamic) {} }
	if (childs == null) return;
	tryClose();
	var b:Dynamic = topBtns[i];
	try {
		openContextMenu(childs, null, b.x, TOP_H, Std.int(Math.max(b.bWidth, 240)));
		openIdx = i;
	} catch (ex:Dynamic) { lastErr = "menu: " + Std.string(ex); }
}

function topCb(i:Int):Dynamic {
	return function() { topOpen(i); };
}

// ---------- construir ----------
function mkText(size:Int, w:Int):Dynamic {
	var t = new FlxText(0, 0, w, " ", size);
	t.color = 0xFFFFFFFF;
	t.cameras = [uiCamera];
	t.scrollFactor.set(0, 0);
	add(t);
	return t;
}

function mkBtn(label:String, w:Int, h:Int, size:Int):Dynamic {
	var b = new UIButton(0, 0, label, null, w, h);
	b.cameras = [uiCamera];
	b.scrollFactor.set(0, 0);
	try b.field.size = size catch (ex:Dynamic) {}
	add(b);
	return b;
}

function reg(b:Dynamic, cb:Dynamic, kind:String) {
	regs.push({b: b, cb: cb, kind: kind});
}

function buildBars() {
	tmpPt = FlxPoint.get();
	var W:Float = FlxG.width;
	var H:Float = FlxG.height;
	var barY:Float = H - BAR_H;
	var progY:Float = barY - PROGRESS_H;

	// ---- barra de arriba ----
	topBg = new UISliceSprite(0, 0, W, TOP_H, "editors/ui/inputbox");
	topBg.color = TOP_COLOR;
	topBg.cameras = [uiCamera];
	topBg.scrollFactor.set(0, 0);
	add(topBg);

	var x:Float = 6;
	for (i in 0...topMenu.length) {
		var label:String = Std.string(topMenu[i].label);
		var w:Int = Std.int(28 + label.length * (TOP_TEXT * 0.7));
		var b = mkBtn(label, w, TOP_H - 8, TOP_TEXT);
		b.x = x;
		b.y = 4;
		reg(b, topCb(i), "top");
		topBtns.push(b);
		x += w + 6;
	}

	// velocidad de reproduccion: -  1.00x  +   (a la derecha)
	btnSpeedUp = mkBtn("+", 56, TOP_H - 8, TOP_TEXT);
	btnSpeedUp.x = W - 6 - 56;
	btnSpeedUp.y = 4;
	reg(btnSpeedUp, aSpeedUp, "top");
	tSpeed = mkBtn("1.00x", 88, TOP_H - 8, TOP_TEXT);
	tSpeed.x = btnSpeedUp.x - 4 - 88;
	tSpeed.y = 4;
	reg(tSpeed, aSpeedReset, "top");
	btnSpeedDown = mkBtn("-", 56, TOP_H - 8, TOP_TEXT);
	btnSpeedDown.x = tSpeed.x - 4 - 56;
	btnSpeedDown.y = 4;
	reg(btnSpeedDown, aSpeedDown, "top");

	// botones con imagen (images/character.png y images/play.png): se tiñen de morado al presionar
	imgChr = mkImgBtn("character", "Chr", toggleChars, btnSpeedDown.x - 6 - 50);
	imgPlay = mkImgBtn("play", "Play", aPlaytest, imgChr.x - 6 - 50);
	imgStage = mkImgBtn("stage_btn", "Stg", aOpenStage, imgPlay.x - 6 - 50);
	imgView = mkImgBtn("stage_view", "Vista", toggleStageWin, imgStage.x - 6 - 50);

	// ---- barra de progreso ----
	progBack = new FlxSprite(0, progY).makeSolid(1, 1, PROGRESS_BACK);
	progBack.scale.set(W, PROGRESS_H);
	progBack.updateHitbox();
	progBack.x = 0;
	progBack.y = progY;
	progBack.cameras = [uiCamera];
	progBack.scrollFactor.set(0, 0);
	add(progBack);

	progFill = new FlxSprite(0, progY).makeSolid(1, 1, PROGRESS_FILL);
	progFill.scale.set(1, PROGRESS_H);
	progFill.updateHitbox();
	progFill.x = 0;
	progFill.y = progY;
	progFill.cameras = [uiCamera];
	progFill.scrollFactor.set(0, 0);
	add(progFill);
	zoneRect = [0, progY - 24, W, PROGRESS_H + 44];
	try {
		var d:Int = Std.int(KNOB_R * 2);
		var kn = new FlxSprite(0, 0);
		kn.makeGraphic(d, d, 0x00000000, true);
		var bd:Dynamic = kn.pixels;
		for (yy in 0...d) {
			for (xx in 0...d) {
				var dx:Float = xx + 0.5 - KNOB_R;
				var dy:Float = yy + 0.5 - KNOB_R;
				var dist:Float = Math.sqrt(dx * dx + dy * dy);
				if (dist <= KNOB_R - 1) bd.setPixel32(xx, yy, dist <= KNOB_R - 3 ? (0xFF000000 | PROGRESS_FILL) : 0xFFFFFFFF);
			}
		}
		kn.pixels = bd;
		kn.dirty = true;
		kn.cameras = [uiCamera];
		kn.scrollFactor.set(0, 0);
		kn.x = -KNOB_R;
		kn.y = progY + PROGRESS_H / 2 - KNOB_R;
		add(kn);
		knob = kn;
	} catch (ex:Dynamic) { lastErr = "circulo: " + Std.string(ex); knob = null; }

	// ---- barra de abajo ----
	barBg = new UISliceSprite(0, barY, W, BAR_H, "editors/ui/inputbox");
	barBg.color = BAR_COLOR;
	barBg.cameras = [uiCamera];
	barBg.scrollFactor.set(0, 0);
	add(barBg);

	tTime = mkText(22, 300);
	tBeat = mkText(15, 230);
	tInfo = mkText(15, 220);
	tRemain = mkText(22, 110);

	var total:Float = 5 * BTN_W + 4 * 10;
	var bx:Float = (W - total) / 2;
	var by:Float = barY + (BAR_H - BTN_H2) / 2;
	var labels:Array<String> = ["|<", "<<", ">", ">>", ">|"];
	var cbs:Array<Dynamic> = [aStart, aBack, aPlay, aForward, aEnd];
	for (i in 0...5) {
		var b = mkBtn(labels[i], BTN_W, BTN_H2, 22);
		b.x = bx + i * (BTN_W + 10);
		b.y = by;
		reg(b, cbs[i], "bar");
		barBtns.push(b);
		if (i == 2) btnPlay = b;
	}

	btnQuant = mkBtn("1/16", 84, BTN_H2, 20);
	btnQuant.y = by;
	reg(btnQuant, aQuant, "bar");

	// el texto del tipo de nota (queda junto al boton Note >) tiene que dibujarse encima de la barra
	try {
		remove(noteTypeText, true);
		add(noteTypeText);
	} catch (ex:Dynamic) {}

	// la bolita va por encima de la barra de estado de abajo
	try { if (knob != null) { remove(knob, true); add(knob); } } catch (ex:Dynamic) {}

	layoutTexts();
}

// vuelve a acomodar todo lo que depende del tamano de pantalla (al volver a la app o si cambia el tamano)
function moveImgBtn(o:Dynamic, nx:Float) {
	if (o == null) return;
	o.x = nx;
	try o.fb.x = nx catch (ex:Dynamic) {}
	try { if (o.spr != null) o.spr.x = nx + (50 - o.spr.width) / 2; } catch (ex:Dynamic) {}
}

function placeBars() {
	var W:Float = FlxG.width;
	var H:Float = FlxG.height;
	var barY:Float = H - BAR_H;
	var progY:Float = barY - PROGRESS_H;
	topBg.bWidth = W;
	btnSpeedUp.x = W - 6 - 56;
	tSpeed.x = btnSpeedUp.x - 4 - 88;
	btnSpeedDown.x = tSpeed.x - 4 - 56;
	moveImgBtn(imgChr, btnSpeedDown.x - 6 - 50);
	moveImgBtn(imgPlay, imgChr.x - 6 - 50);
	moveImgBtn(imgStage, imgPlay.x - 6 - 50);
	moveImgBtn(imgView, imgStage.x - 6 - 50);
	progBack.scale.set(W, PROGRESS_H);
	progBack.updateHitbox();
	progBack.x = 0;
	progBack.y = progY;
	progFill.y = progY;
	zoneRect = [0, progY - 24, W, PROGRESS_H + 44];
	barBg.bWidth = W;
	barBg.y = barY;
	var total:Float = 5 * BTN_W + 4 * 10;
	var bx:Float = (W - total) / 2;
	var by:Float = barY + (BAR_H - BTN_H2) / 2;
	for (i in 0...barBtns.length) { barBtns[i].x = bx + i * (BTN_W + 10); barBtns[i].y = by; }
	layoutTexts();
}

var lastW:Float = 0;
var lastH:Float = 0;
var needRelayout:Int = 0;
var overlayUntil:Int = 0;

function onResized(w:Int, h:Int) { needRelayout = 4; }
function onFocusBack() { needRelayout = 6; }

function doRelayout() {
	lastW = FlxG.width;
	lastH = FlxG.height;
	try placeBars() catch (ex:Dynamic) { lastErr = "reacomodo: " + Std.string(ex); }
	try {
		if (winUi != null) { winUi.setSize(FlxG.width, FlxG.height); winUi.setPosition(0, 0); }
		if (ovCam != null) { ovCam.setSize(FlxG.width, FlxG.height); ovCam.setPosition(0, 0); }
	} catch (ex:Dynamic) {}
	for (w in winList) {
		w.x = Math.max(-w.w + 80, Math.min(FlxG.width - 80, w.x));
		w.y = Math.max(0, Math.min(FlxG.height - 120, w.y));
		w.lw = -1.0;
		w.rb = 0;
		layoutWin(w, true);
	}
	winUiToTop();
	fitFrames = 20;
	overlayUntil = frameN + 120;
	frameN = frameN;   // (la interfaz original tambien se vuelve a ajustar)
	try { appliedTopH = false; } catch (ex:Dynamic) {}
}

function layoutTexts() {
	var W:Float = FlxG.width;
	var barY:Float = FlxG.height - BAR_H;
	var by:Float = barY + (BAR_H - BTN_H2) / 2;

	tTime.x = 12;
	tTime.y = barY + (BAR_H - 28) / 2;
	tBeat.x = 330;
	tBeat.y = barY + 10;

	tRemain.visible = false;
	btnQuant.x = W - 12 - 84;
	btnQuant.y = by;
	tInfo.x = btnQuant.x - 8 - 220;
	tInfo.y = barY + 10;
}

// barra morada de los iconos: mas chica (iconos, boton Options v, Lock/Unlock y Create New suben juntos)
function shrinkHeader() {
	var Y:Float = strumlineInfoBG.y;
	var off:Float = 95 * (1 - HEAD_S);
	var bgH:Float = 95 * HEAD_S + 30;
	strumlineInfoBG.scale.y = bgH / strumlineInfoBG.frameHeight;
	strumlineInfoBG.origin.y = 0;
	strumlineInfoBG.offset.y = 0;
	strumlineAddButton.y = Y - off;
	strumlineLockButton.y = Y - off;
	for (st in strumLines.members) {
		if (st == null) continue;
		st.y = Y - off;
		var g:Dynamic = st.healthIcons;
		var n:Int = g.members.length;
		if (n == 0) continue;
		var minY:Float = 99999;
		for (ic in g.members) { if (ic.y < minY) minY = ic.y; }
		var base:Float = Math.max(0.6 - n / 20, 0.35);
		for (ic in g.members) {
			var sc:Float = base * (150 / Math.max(ic.frameWidth, ic.frameHeight)) * HEAD_S;
			ic.scale.set(sc, sc);
			ic.updateHitbox();
			ic.y = Y + 4 + (ic.y - minY) * HEAD_S;
		}
	}
}

// ---------- toques ----------
// Se usa el "mouse" del juego (en Android es el dedo), pero:
//  - el toque se confirma un frame despues de tocar (asi la posicion ya es la correcta)
//  - si el toque fue tan rapido que el juego solo vio "soltar", tambien cuenta
//  - ya no depende de que haya un menu abierto o cerrado para responder
var tapQ:Array<Dynamic> = [];
var ptX:Float = 0;
var ptY:Float = 0;
var ptDown:Bool = false;
var ptJust:Bool = false;
var begX:Float = 0;
var begY:Float = 0;
var pendDown:Bool = false;
var downSeen2:Bool = false;
var hookOn:Bool = false;
var downMenuIdx:Int = -1;
var scrubKind:String = "h";
var knob:Dynamic = null;
var KNOB_R:Float = 10;
var dragging:Bool = false;
var dragLx:Float = 0;
var dragLy:Float = 0;

// ---------- pantalla negra de carga + proteccion contra notas por error ----------
var ovCam:Dynamic = null;
var loading:Bool = true;           // true mientras el editor carga (todo negro y sin tocar)
var fadeOut:Bool = false;
var FADE_TIME:Float = 0.6;         // segundos que dura el fade al terminar de cargar
var uiPress:Bool = false;          // el dedo empezo sobre mi interfaz (no debe poner notas)
var noteCnt0:Int = 0;

var ovTop:Dynamic = null;          // capa negra por encima de TODO (incluye los controles tactiles del port)
var stash:Array<Dynamic> = [];     // controles escondidos mientras carga: [objeto, visible, active]
var STASH_NAMES:Array<String> = ["touchpad", "mobilecontrols", "mobilepad", "hitbox", "vpad", "mobilebutton"];

function stashMatch(o:Dynamic):Bool {
	if (o == null || o == ovTop) return false;
	var n:String = classOf(o).toLowerCase();
	if (n == "") return false;
	for (h in STASH_NAMES) { if (n.indexOf(h) >= 0) return true; }
	return false;
}

function stashOne(o:Dynamic) {
	try {
		for (e in stash) { if (e[0] == o) return; }
		stash.push([o, o.visible, o.active]);
		o.visible = false;
		try o.active = false catch (ex:Dynamic) {}
	} catch (ex:Dynamic) {}
}

function stashControls() {
	try { for (m in FlxG.state.members) { if (stashMatch(m)) stashOne(m); } } catch (ex:Dynamic) {}
	try {
		var g:Dynamic = FlxG.game;
		for (i in 0...g.numChildren) { var c:Dynamic = g.getChildAt(i); if (stashMatch(c)) stashOne(c); }
	} catch (ex:Dynamic) {}
	try {
		var st:Dynamic = FlxG.stage;
		for (i in 0...st.numChildren) { var c2:Dynamic = st.getChildAt(i); if (stashMatch(c2)) stashOne(c2); }
	} catch (ex:Dynamic) {}
}

function unstashControls() {
	for (e in stash) {
		try { e[0].visible = e[1]; } catch (ex:Dynamic) {}
		try { e[0].active = e[2]; } catch (ex:Dynamic) {}
	}
	stash = [];
}

function makeTopBlack() {
	try {
		var sp:Dynamic = new openfl.display.Sprite();
		sp.graphics.beginFill(0x000000, 1);
		sp.graphics.drawRect(0, 0, FlxG.stage.stageWidth, FlxG.stage.stageHeight);
		sp.graphics.endFill();
		sp.mouseEnabled = false;
		FlxG.stage.addChild(sp);
		ovTop = sp;
	} catch (ex:Dynamic) { ovTop = null; }
}

function ensureOverlay() {
	if (ovCam != null || !loading) return;
	try {
		ovCam = new FlxCamera(0, 0, FlxG.width, FlxG.height);
		ovCam.bgColor = 0xFF000000;
		FlxG.cameras.add(ovCam, false);
		makeTopBlack();
	} catch (ex:Dynamic) { lastErr = "negro: " + Std.string(ex); loading = false; }
}

function updateLoading(elapsed:Float) {
	if (!loading) return;
	ensureOverlay();
	if (!fadeOut && (built || waited > START_DELAY + 10)) fadeOut = true;
	if (!fadeOut) { if (frameN % 10 == 0) stashControls(); return; }
	if (ovCam == null) { unstashControls(); padHide(false); loading = false; return; }
	if (stash.length > 0 && ovCam.alpha >= 0.99) unstashControls();   // los controles vuelven detras del negro y aparecen con el fade
	ovCam.alpha = Math.max(0, ovCam.alpha - Math.min(elapsed, 0.05) / FADE_TIME);
	try { if (ovTop != null) ovTop.alpha = ovCam.alpha; } catch (ex:Dynamic) {}
	if (ovCam.alpha <= 0) {
		try FlxG.cameras.remove(ovCam, true) catch (ex:Dynamic) {}
		ovCam = null;
		try { if (ovTop != null) { FlxG.stage.removeChild(ovTop); ovTop = null; } } catch (ex:Dynamic) {}
		unstashControls();
		padHide(false);
		loading = false;
	}
}

function create() { padHide(true); }
function postCreate() { hookInput(); ensureOverlay(); padHide(true); try stashControls() catch (ex:Dynamic) {} }

// zonas que son de mi interfaz: barra de arriba, barra de abajo (con la de progreso) y ventanas de personajes
function inMyUI(px:Float, py:Float):Bool {
	if (!built) return false;
	if (py < TOP_H + TAP_PAD) return true;
	if (py > FlxG.height - BAR_H - PROGRESS_H - KNOB_R - TAP_PAD) return true;
	return inAnyWin(px, py);
}

// si un toque que empezo en mi interfaz llego a poner una nota en la cuadricula, se deshace
function killStray() {
	try {
		if (notesGroup.members.length > noteCnt0) {
			var u:Dynamic = undos.undoList[0];
			if (u != null && Std.string(u).indexOf("CCreateSelection") == 0) {
				selection = [];
				_undo(undos.undo());
			}
		}
	} catch (ex:Dynamic) { lastErr = "nota: " + Std.string(ex); }
}

// ---------- lectura del dedo / mouse ----------
// El port tiene "DoubleTapConfirm": el primer toque se esconde del mouse y solo el segundo pasa (por eso antes habia que tocar doble).
// Aqui se leen primero los TOQUES reales (FlxG.touches), que no pasan por ese filtro, y si no hay (PC) se usa el mouse.
// Todo lo que empiece en mi interfaz se esconde del editor (la posicion del mouse se manda lejos, igual que hace el panel del port).
var pJust:Bool = false;
var pUp:Bool = false;
var pHeld:Bool = false;
var pX:Float = 0;
var pY:Float = 0;
var maskHold:Bool = false;
var usingTouch:Bool = false;
var swWheelSave:Int = 0;

function inPre() {
	try {
		if (tmpPt == null) tmpPt = FlxPoint.get();
		pJust = false;
		pUp = false;
		var got:Bool = false;
		try {
			var tl:Dynamic = FlxG.touches.list;
			if (tl != null && tl.length > 0) {
				var t:Dynamic = tl[0];
				var tp = t.getScreenPosition(uiCamera, tmpPt);
				pX = tp.x; pY = tp.y;
				pJust = t.justPressed == true;
				pUp = t.justReleased == true;
				pHeld = t.pressed == true;
				got = true;
			}
		} catch (ex:Dynamic) {}
		usingTouch = got;
		if (!got) {
			var m = FlxG.mouse;
			var mp = m.getScreenPosition(uiCamera, tmpPt);
			if (mp.x > -50000) { pX = mp.x; pY = mp.y; }
			pJust = m.justPressed;
			pUp = m.justReleased;
			pHeld = m.pressed;
		}
		// rueda del mouse (PC): sobre la vista del stage hace zoom y no mueve la cancion del editor
		try {
			var wh:Float = FlxG.mouse.wheel;
			// sin rueda: teclas ] / + acercan y [ / - alejan (con el mouse sobre la vista del stage)
			if (wh == 0) {
				try {
					if (FlxG.keys.justPressed.RBRACKET || FlxG.keys.justPressed.NUMPADPLUS) wh = 1;
					else if (FlxG.keys.justPressed.LBRACKET || FlxG.keys.justPressed.NUMPADMINUS) wh = -1;
				} catch (e3:Dynamic) {}
			}
			var so:Dynamic = sw;
			if (wh != 0 && so != null && !usingTouch && !loading && FlxG.state.subState == null && pX >= so.x && pX <= so.x + so.w && pY >= so.y && pY <= so.y + so.h) {
				so.zm = Math.max(0.2, Math.min(8, so.zm * (wh > 0 ? 1.1 : 1 / 1.1)));
				swFit(so);
				swWheelSave = 40;
				try FlxG.mouse.wheel = 0 catch (e2:Dynamic) {}
			}
			if (swWheelSave > 0) { swWheelSave--; if (swWheelSave == 0) swSaveCfg(true); }
		} catch (ex:Dynamic) {}
		if (pJust) {
			maskHold = (loading || inMyUI(pX, pY)) && FlxG.state.subState == null;
			uiPress = maskHold;
			try noteCnt0 = notesGroup.members.length catch (ex:Dynamic) {}
		}
		if (maskHold && !pHeld && !pUp && !pJust) maskHold = false;
		if (maskHold) {
			// el editor no debe enterarse de este toque: posicion lejos, sin hover en la cuadricula y (con toques) boton "suelto"
			try FlxG.mouse.setRawPositionUnsafe(-100000, -100000) catch (ex:Dynamic) {}
			try { gridBackdropDummy.hovered = false; gridBackdropDummy.hoveredByChild = false; } catch (ex:Dynamic) {}
			if (usingTouch) {
				try { FlxG.mouse._leftButton.current = 0; FlxG.mouse._leftButton.last = 0; } catch (ex:Dynamic) {}
			}
		}
		if (loading) padHide(true);
	} catch (ex:Dynamic) { lastErr = "entrada: " + Std.string(ex); }
}

// controles flotantes del port (PAD, WHEEL, UNDO...): se esconden y apagan mientras carga
var padHidden:Bool = false;
function padHide(hide:Bool) {
	try {
		var cls:Dynamic = Type.resolveClass("funkin.mobile.EditorVirtualPad");
		if (cls == null) return;
		var pd:Dynamic = null;
		try pd = Reflect.field(cls, "instance") catch (ex:Dynamic) {}
		if (pd == null) return;
		if (hide) {
			padHidden = true;
			pd.exists = false;
			try pd.padCamera.visible = false catch (ex:Dynamic) {}
		} else if (padHidden) {
			padHidden = false;
			pd.exists = true;
			try pd.padCamera.visible = true catch (ex:Dynamic) {}
		}
	} catch (ex:Dynamic) {}
}

function hookInput() {
	if (hookOn) return;
	hookOn = true;
	try FlxG.signals.preUpdate.add(inPre) catch (ex:Dynamic) { lastErr = "pre: " + Std.string(ex); }
	try FlxG.signals.postUpdate.add(tick) catch (ex:Dynamic) { lastErr = "tick: " + Std.string(ex); }
	try FlxG.signals.gameResized.add(onResized) catch (ex:Dynamic) {}
	try FlxG.signals.focusGained.add(onFocusBack) catch (ex:Dynamic) {}
}

function unhookInput() {
	if (!hookOn) return;
	hookOn = false;
	try FlxG.signals.preUpdate.remove(inPre) catch (ex:Dynamic) {}
	try FlxG.signals.postUpdate.remove(tick) catch (ex:Dynamic) {}
	try FlxG.signals.gameResized.remove(onResized) catch (ex:Dynamic) {}
	try FlxG.signals.focusGained.remove(onFocusBack) catch (ex:Dynamic) {}
}

function emitDown() {
	pendDown = false;
	begX = ptX;
	begY = ptY;
	ptJust = true;
	tapQ.push([ptX, ptY, "down"]);
}

// se ejecuta cada frame (tambien con una ventana abierta)
function tick() {
	try {
		ptX = pX;
		ptY = pY;
		ptDown = pHeld;

		if (pJust) { downSeen2 = true; emitDown(); }
		if (pUp) {
			if (!downSeen2) emitDown();           // toque ultra rapido: solo se vio "soltar"
			tapQ.push([begX, begY, "up"]);
			downSeen2 = false;
		}

		while (tapQ.length > 0) {
			var t:Dynamic = tapQ.shift();
			if (built && !loading) handleTap(t[0], t[1], t[2]);
		}
		if (pUp) {
			if (uiPress) killStray();
			uiPress = false;
		}
		if (built && !loading) { updateScrub(); winTick(); swTick(); tintImgBtns(); }
		dragTick();
	} catch (ex:Dynamic) { lastErr = "tick: " + Std.string(ex); }
	ptJust = false;
}

function hit(b:Dynamic, px:Float, py:Float):Bool {
	return px >= b.x - TAP_PAD && px <= b.x + b.bWidth + TAP_PAD && py >= b.y - TAP_PAD && py <= b.y + b.bHeight + TAP_PAD;
}

function inRect(r:Array<Float>, px:Float, py:Float):Bool {
	return px >= r[0] && px <= r[0] + r[2] && py >= r[1] && py <= r[1] + r[3];
}

function handleTap(px:Float, py:Float, phase:String) {
	if (FlxG.state.subState != null) return;

	if (phase == "down") {
		if (swTap(px, py)) return;
		if (winTap(px, py)) return;
		var menuOpen:Bool = false;
		try menuOpen = curContextMenu != null catch (ex:Dynamic) {}
		downMenuIdx = menuOpen ? openIdx : -1;
		for (r in regs) {
			if (r.kind == "bar" && hit(r.b, px, py)) {
				if (menuOpen) { tryClose(); openIdx = -1; }
				r.cb();
				return;
			}
		}
		if (inRect(zoneRect, px, py)) { if (menuOpen) tryClose(); startScrub("h"); }
	} else {
		// los menus de arriba se abren al soltar (si no, el propio editor los cierra al soltar el dedo)
		for (r in regs) {
			if (r.kind != "top" || !hit(r.b, px, py)) continue;
			var idx:Int = topBtns.indexOf(r.b);
			if (idx >= 0 && downMenuIdx == idx) { openIdx = -1; return; }
			r.cb();
			return;
		}
	}
}

function seekFromPt() {
	var frac:Float = ptX / FlxG.width;
	frac = Math.max(0, Math.min(1, frac));
	Conductor.songPosition = frac * songLen();
}

function startScrub(kind:String) {
	scrubKind = kind;
	scrubbing = true;
	scrubWasPlaying = isPlaying();
	if (scrubWasPlaying) pauseIfPlaying();
	seekFromPt();
}

function updateScrub() {
	if (!scrubbing) return;
	if (ptDown) seekFromPt();
	else {
		scrubbing = false;
		if (scrubWasPlaying) aPlay();
	}
}

// ---------- ventanas que se pueden mover (como en V-Slice): arrastra desde la parte de arriba ----------
function topSub():Dynamic {
	var s:Dynamic = FlxG.state.subState;
	if (s == null) return null;
	var n:Int = 0;
	while (s.subState != null && n < 8) { s = s.subState; n++; }
	return s;
}

function moveObj(m:Dynamic, dx:Float, dy:Float, sc:Dynamic) {
	if (m == null) return;
	try {
		var cs:Dynamic = m.cameras;
		if (cs != null && cs.length > 0 && sc != null && cs.indexOf(sc) < 0 && cs.indexOf(FlxG.camera) < 0 && cs.indexOf(uiCamera) < 0) return;
	} catch (ex:Dynamic) {}
	var ok:Bool = false;
	try {
		var ox:Dynamic = m.x;
		var oy:Dynamic = m.y;
		if (ox != null && oy != null) {
			m.x = ox + dx;
			m.y = oy + dy;
			ok = true;
		}
	} catch (ex:Dynamic) {}
	if (!ok) {
		try { for (c in m.members) moveObj(c, dx, dy, sc); } catch (ex:Dynamic) {}
	}
}

function dragTick() {
	var s:Dynamic = topSub();
	if (s == null) { dragging = false; return; }
	var w:Dynamic = null;
	try w = s.windowSpr catch (ex:Dynamic) {}
	if (w == null) { dragging = false; return; }
	if (dragging) {
		if (!ptDown) { dragging = false; return; }
		var dx:Float = ptX - dragLx;
		var dy:Float = ptY - dragLy;
		var nx:Float = w.x + dx;
		var ny:Float = w.y + dy;
		if (nx < 90 - w.bWidth) dx = 90 - w.bWidth - w.x;
		if (nx > FlxG.width - 90) dx = FlxG.width - 90 - w.x;
		if (ny < 0) dy = -w.y;
		if (ny > FlxG.height - 140) dy = FlxG.height - 140 - w.y;
		var sc:Dynamic = null;
		try sc = s.subCam catch (ex:Dynamic) {}
		if (dx != 0 || dy != 0) { for (m in s.members) moveObj(m, dx, dy, sc); }
		dragLx = ptX;
		dragLy = ptY;
		return;
	}
	if (ptJust && ptDown && ptX >= w.x - 10 && ptX <= w.x + w.bWidth + 10 && ptY >= w.y - 40 && ptY <= w.y + DRAG_H + 14) {
		dragging = true;
		dragLx = ptX;
		dragLy = ptY;
	}
}

// ---------- botones flotantes del port ----------
function classOf(o:Dynamic):String {
	var n:String = "";
	try n = Type.getClassName(Type.getClass(o)) catch (ex:Dynamic) {}
	return n == null ? "" : n;
}

function isOverlay(o:Dynamic):Bool {
	if (o == null) return false;
	var n:String = classOf(o).toLowerCase();
	for (h in OVERLAY_NAMES) { if (n.indexOf(h) >= 0) return true; }
	return false;
}

function switchOff(o:Dynamic) {
	try {
		if (o.visible == true || o.exists == true) {
			o.visible = false;
			o.active = false;
			o.exists = false;
		}
	} catch (ex:Dynamic) {}
}

function hideOverlay() {
	var st:Dynamic = FlxG.state;
	try {
		for (m in st.members) { if (isOverlay(m)) switchOff(m); }
	} catch (ex:Dynamic) {}
	try {
		for (f in Reflect.fields(st)) {
			var v:Dynamic = null;
			try v = Reflect.getProperty(st, f) catch (ex:Dynamic) {}
			if (v != null && isOverlay(v)) switchOff(v);
		}
	} catch (ex:Dynamic) {}
	try {
		var g:Dynamic = FlxG.game;
		for (i in 0...g.numChildren) {
			var c:Dynamic = g.getChildAt(i);
			if (isOverlay(c)) c.visible = false;
		}
	} catch (ex:Dynamic) {}
}


// ---------- botones con imagen ----------
var imgBtns:Array<Dynamic> = [];
var imgChr:Dynamic = null;
var imgPlay:Dynamic = null;
var imgStage:Dynamic = null;
var stageWarn:Bool = false;
var stageMsg:Dynamic = null;
var barBtns:Array<Dynamic> = [];
var PURPLE:Int = 0xFF8E4CFF;

function mkImgBtn(img:String, fallback:String, cb:Dynamic, x:Float):Dynamic {
	var sp:Dynamic = null;
	var hasImg:Bool = false;
	try {
		sp = new FlxSprite(0, 0);
		sp.loadGraphic(Paths.image(img));
		hasImg = sp.frameWidth > 0;
	} catch (ex:Dynamic) { hasImg = false; }
	// el boton siempre existe; si hay imagen (images/<nombre>.png) se dibuja adentro, si no, lleva texto
	var b = mkBtn(hasImg ? "" : fallback, 50, TOP_H - 8, 14);
	b.x = x;
	b.y = 4;
	var o:Dynamic = {x: x, y: 4.0, bWidth: 50.0, bHeight: TOP_H - 8.0, spr: null, fb: b};
	if (hasImg) {
		var k:Float = Math.min(32 / sp.frameWidth, 26 / sp.frameHeight);
		sp.scale.set(k, k);
		sp.updateHitbox();
		sp.antialiasing = true;
		sp.cameras = [uiCamera];
		sp.scrollFactor.set(0, 0);
		sp.x = x + (50 - sp.width) / 2;
		sp.y = 4 + (TOP_H - 8 - sp.height) / 2;
		add(sp);
		o.spr = sp;
	}
	imgBtns.push(o);
	reg(o, cb, "top");
	return o;
}

function tintImgBtns() {
	for (o in imgBtns) {
		if (o.spr == null) continue;
		var pressed:Bool = ptDown && hit(o, begX, begY) && hit(o, ptX, ptY);
		o.spr.color = pressed ? PURPLE : 0xFFFFFFFF;
	}
}

// ---------- iniciar la cancion (playtest desde donde estas) ----------
var PLAYTEST_FROM_START:Bool = false;
function aPlaytest() {
	pauseIfPlaying();
	try {
		if (PLAYTEST_FROM_START) playtestChart(0, false);
		else playtestChart(Conductor.songPosition, false, true);
	} catch (ex:Dynamic) { lastErr = "playtest: " + Std.string(ex); }
}

// ---------- ventanas de personajes (como V-Slice) ----------
var WT:Float = 28;                 // alto de la barra de titulo de las ventanas
var winList:Array<Dynamic> = [];
var winDrag:Dynamic = null;
var winRes:Dynamic = null;
var winLock:Bool = false;
var gotUpdate:Bool = false;
var lockGX:Dynamic = 0;
var lockGY:Dynamic = 0;
var realX:Float = 0;
var realY:Float = 0;
var fitFrames:Int = 0;
var winsMade:Int = 0;
var winUi:Dynamic = null;          // camara propia para los titulos/botones de las ventanas (siempre encima de las camaras de los personajes)
var noteIdx:Int = -1;
var lastNoteT:Float = 0;

function toggleChars() {
	if (winList.length == 0) { try buildWindows() catch (ex:Dynamic) { lastErr = "ventanas: " + Std.string(ex); } return; }
	var anyVis:Bool = false;
	for (w in winList) { if (w.vis) anyVis = true; }
	for (w in winList) { w.vis = !anyVis; layoutWin(w, true); }
	fitFrames = 10;
}

// lupa con + o - (se dibuja por pixeles, no hace falta ninguna imagen)
function mkLens(plus:Bool):Dynamic {
	var sp = new FlxSprite(0, 0);
	sp.makeGraphic(26, 26, 0x00000000, true);
	var bd:Dynamic = sp.pixels;
	for (yy in 0...26) {
		for (xx in 0...26) {
			var px:Float = xx + 0.5;
			var py:Float = yy + 0.5;
			var on:Bool = false;
			var d:Float = Math.sqrt((px - 10) * (px - 10) + (py - 10) * (py - 10));
			if (Math.abs(d - 7.5) < 1.2) on = true;                       // aro
			// mango: segmento (15.5,15.5) -> (23,23)
			var t:Float = Math.max(0, Math.min(1, ((px - 15.5) * 7.5 + (py - 15.5) * 7.5) / (7.5 * 7.5 * 2)));
			var hx:Float = 15.5 + t * 7.5;
			var hy:Float = 15.5 + t * 7.5;
			if (Math.sqrt((px - hx) * (px - hx) + (py - hy) * (py - hy)) < 1.7) on = true;
			if (Math.abs(py - 10) < 1.0 && px > 6.5 && px < 13.5) on = true;   // barra horizontal
			if (plus && Math.abs(px - 10) < 1.0 && py > 6.5 && py < 13.5) on = true; // barra vertical
			if (on) bd.setPixel32(xx, yy, 0xFFFFFFFF);
		}
	}
	sp.pixels = bd;
	sp.dirty = true;
	return sp;
}

// crea un personaje sin scripts (mas estable y rapido); si esta version del motor no acepta los parametros extra, usa la forma simple
function mkChar(name:String, isPlayer:Bool):Dynamic {
	var ch:Dynamic = null;
	try { ch = new Character(0, 0, name, isPlayer, true, true); }
	catch (ex:Dynamic) { ch = new Character(0, 0, name, isPlayer); }
	return ch;
}

// ---------- reserva de personajes (para que cambiar de personaje / stage no trabe) ----------
function poolKey(n:String, pl:Bool):String {
	return n + (pl ? "|1" : "|0");
}

function poolTakeK(key:String):Dynamic {
	if (!Reflect.hasField(chPool, key)) return null;
	var c:Dynamic = Reflect.field(chPool, key);
	Reflect.deleteField(chPool, key);
	return c;
}

function poolPutK(c:Dynamic, key:String) {
	if (c == null) return;
	try { remove(c, true); } catch (ex:Dynamic) {}
	if (key == null || key == "" || Reflect.hasField(chPool, key) || Reflect.fields(chPool).length >= POOL_MAX) {
		try c.destroy() catch (ex:Dynamic) {}
		return;
	}
	try { c.visible = false; c.active = false; } catch (ex:Dynamic) {}
	Reflect.setField(chPool, key, c);
}

function poolClear() {
	for (k in Reflect.fields(chPool)) { try Reflect.field(chPool, k).destroy() catch (ex:Dynamic) {} }
	chPool = {};
}

// con la cancion en pausa va cargando (de a uno por vez) los personajes que los eventos del chart van a poner
function preloadOne() {
	if (charEvs.length == 0 || winList.length == 0) return;
	if (Reflect.fields(chPool).length >= POOL_MAX) return;
	for (e in charEvs) {
		var w:Dynamic = null;
		for (x in winList) { if (x.i == e[1]) { w = x; break; } }
		if (w == null) continue;
		var name:String = e[2];
		if (name == w.name) continue;
		var kw:String = "W" + poolKey(name, w.pl);
		if (!Reflect.hasField(chPool, kw) && preBad.indexOf(kw) < 0) {
			var c:Dynamic = null;
			try c = mkChar(name, w.pl) catch (ex:Dynamic) { preBad.push(kw); }
			if (c != null) poolPutK(c, kw);
			return;
		}
		if (sw != null && sw.st != null) {
			var flip:Bool = w.pl;
			try flip = sw.st.isCharFlipped(sw.st.characterPoses[name] != null ? name : slotName(w.i), w.pl) catch (ex:Dynamic) {}
			var ks:String = "S" + poolKey(name, flip);
			if (!Reflect.hasField(chPool, ks) && preBad.indexOf(ks) < 0) {
				var c2:Dynamic = null;
				try { c2 = mkChar(name, flip); c2.debugMode = true; } catch (ex:Dynamic) { preBad.push(ks); c2 = null; }
				if (c2 != null) poolPutK(c2, ks);
				return;
			}
		}
	}
}

// si el parametro de strumline tiene un tipo raro (por ejemplo " StrumLine" con un espacio) se busca por nombre y por valor
function strumGuess(ev:Dynamic, ps:Dynamic, skip:Int):Int {
	if (ps == null) return -1;
	for (k in 0...ps.length) {
		if (k == skip || ps[k] == null) continue;
		var nk:String = "";
		try nk = swKey(Std.string(ps[k].name)) catch (ex:Dynamic) {}
		var ty:String = "";
		try ty = swKey(Std.string(ps[k].type)) catch (ex:Dynamic) {}
		var v:Dynamic = pv(ev, ps, k);
		if (v == null) continue;
		if (!(ty.indexOf("strum") >= 0 || swHas(nk, ["strum", "char", "target", "who", "side", "slot", "lane", "player"]))) continue;
		var t:String = StringTools.trim(Std.string(v)).toLowerCase();
		if (t == "dad" || t == "opponent" || t == "enemy") return 0;
		if (t == "bf" || t == "boyfriend" || t == "player") return 1;
		if (t == "gf" || t == "girlfriend") return 2;
		if (isNum(t)) return Std.parseInt(t);
	}
	return -1;
}

function winTitle(w:Dynamic):String {
	var t:String = w.prefix + " - " + w.name;
	if (w.names.length > 1) t += " (" + (w.k + 1) + "/" + w.names.length + ")";
	return t;
}

function mkWin(i:Int):Dynamic {
	var names:Array<String> = [];
	var isPl:Bool = (i == 1);
	var lbl:String = "Strumline";
	try {
		var sl:Dynamic = strumLines.members[i];
		var chars:Dynamic = sl.strumLine.characters;
		if (chars != null) { for (c in chars) names.push(Std.string(c)); }
		try {
			var ty:Int = Std.int(sl.strumLine.type);
			isPl = (ty == 1);
			lbl = ty == 0 ? "Opponent" : (ty == 1 ? "Player" : "Extra");
		} catch (ex:Dynamic) { lbl = i == 0 ? "Opponent" : (i == 1 ? "Player" : "Extra"); }
	} catch (ex:Dynamic) {}
	if (names.length == 0) return null;
	var name:String = names[0];

	var ww:Float = 200;
	var wh:Float = 230;
	var wx:Float = 8 + (i % 5) * (ww + 8);
	var wy:Float = TOP_H + 90 + Std.int(i / 5) * (wh + 8);
	var w:Dynamic = {i: i, name: name, orig: name, names: names, k: 0, pl: isPl, prefix: lbl + " #" + (i + 1), x: wx, y: wy, w: ww, h: wh, vis: true, zm: 1.0, singing: false, endAt: 0.0, holdEnd: 0.0, holdNext: 0.0, holdAnim: "", holdLane: 0, ch: null, cam: null, tb: null, tt: null, cl: null, rz: null, lp: null, lm: null, cy: null, lw: 0.0, lh: 0.0, rb: 0, bad: "", alt: false, altI: false, ta: -1.0, tc: 0, pk: ""};

	var cam = new FlxCamera(Std.int(wx), Std.int(wy + WT), Std.int(ww), Std.int(wh - WT));
	cam.bgColor = 0xFF2B2B33;
	FlxG.cameras.add(cam, false);
	w.cam = cam;

	w.tb = new FlxSprite(wx, wy).makeSolid(1, 1, 0xFF3A3A46);
	w.tt = new FlxText(0, 0, 100, winTitle(w), 13);
	w.cl = new FlxText(0, 0, 30, "X", 18);
	w.cy = new FlxText(0, 0, 34, ">>", 16);
	w.cy.color = 0xFFC9A6FF;
	w.cy.visible = names.length > 1;
	w.rz = new FlxSprite(0, 0).makeSolid(1, 1, 0xCC8E4CFF);
	w.lp = mkLens(true);
	w.lm = mkLens(false);
	for (o in [w.tb, w.tt, w.cl, w.cy, w.rz, w.lp, w.lm]) {
		o.cameras = [winUi];
		o.scrollFactor.set(0, 0);
		add(o);
	}
	w.tt.color = 0xFFFFFFFF;
	w.cl.color = 0xFFFFFFFF;

	try {
		var ch = mkChar(name, isPl);
		ch.cameras = [cam];
		add(ch);
		doDance(ch);
		w.ch = ch;
		w.pk = "W" + poolKey(name, isPl);
	} catch (ex:Dynamic) {
		lastErr = "personaje " + name + ": " + Std.string(ex);
		w.tt.text = name + " (no se pudo cargar)";
	}
	layoutWin(w, true);
	return w;
}

// pasa al siguiente personaje de la strumline (para mods que cambian de personaje con un script y no con un evento)
function cycleChar(w:Dynamic) {
	if (w.names.length < 2) return;
	w.k = (w.k + 1) % w.names.length;
	w.orig = w.names[w.k];
	w.bad = "";
	if (w.orig != w.name) setWinChar(w, w.orig);
	else w.tt.text = winTitle(w);
}

function ensureWinUi() {
	if (winUi != null) return;
	winUi = new FlxCamera(0, 0, FlxG.width, FlxG.height);
	winUi.bgColor = 0x00000000;
	FlxG.cameras.add(winUi, false);
}

function winUiToTop() {
	try {
		FlxG.cameras.remove(winUi, false);
		FlxG.cameras.add(winUi, false);
	} catch (ex:Dynamic) {}
}

function buildWindows() {
	ensureWinUi();
	winsMade = strumLines.members.length;
	for (i in 0...winsMade) {
		var w:Dynamic = mkWin(i);
		if (w != null) winList.push(w);
	}
	winUiToTop();
	fitFrames = 30;
	rebuildCharEvs();
}

function rebuildCam(w:Dynamic) {
	var old:Dynamic = w.cam;
	var nc = new FlxCamera(Std.int(w.x), Std.int(w.y + WT), Std.int(w.w), Std.int(w.h - WT));
	nc.bgColor = 0xFF2B2B33;
	FlxG.cameras.add(nc, false);
	w.cam = nc;
	if (w.ch != null) w.ch.cameras = [nc];
	try FlxG.cameras.remove(old, true) catch (ex:Dynamic) {}
	winUiToTop();
}

function layoutWin(w:Dynamic, fit:Bool) {
	w.tb.scale.set(w.w, WT);
	w.tb.updateHitbox();
	w.tb.x = w.x;
	w.tb.y = w.y;
	w.tt.fieldWidth = w.w - (w.names.length > 1 ? 150 : 110);
	w.cy.x = w.x + w.w - 24 - 94;
	w.cy.y = w.y + 5;
	w.lp.x = w.x + w.w - 24 - 62;
	w.lp.y = w.y + 1;
	w.lm.x = w.x + w.w - 24 - 32;
	w.lm.y = w.y + 1;
	w.tt.x = w.x + 8;
	w.tt.y = w.y + 6;
	w.cl.x = w.x + w.w - 24;
	w.cl.y = w.y + 4;
	w.rz.scale.set(24, 24);
	w.rz.updateHitbox();
	w.rz.x = w.x + w.w - 24;
	w.rz.y = w.y + w.h - 24;
	try {
		w.cam.setPosition(w.x, w.y + WT);
		var cw:Int = Std.int(w.w);
		var chh:Int = Std.int(w.h - WT);
		if (w.lw != w.w || w.lh != w.h) {
			w.lw = w.w;
			w.lh = w.h;
			w.cam.setSize(cw, chh);
			// si el tamano no se aplico (la camara quedo enorme), se recrea la camara (maximo 2 veces por ventana)
			if ((Math.abs(w.cam.width - cw) > 2 || Math.abs(w.cam.height - chh) > 2) && w.rb < 2) {
				w.rb = w.rb + 1;
				rebuildCam(w);
			}
		}
	} catch (ex:Dynamic) { lastErr = "camara: " + Std.string(ex); }
	var v:Bool = w.vis;
	w.tb.visible = v; w.tt.visible = v; w.cl.visible = v; w.cy.visible = v && w.names.length > 1; w.rz.visible = v; w.lp.visible = v; w.lm.visible = v;
	try w.cam.visible = v catch (ex:Dynamic) {}
	if (w.ch != null) { w.ch.visible = v; w.ch.active = v || sw != null; }
	if (fit) fitWin(w);
}

// ajusta el personaje al tamano de la ventana
function fitWin(w:Dynamic) {
	if (w.ch == null) return;
	try {
		var cw:Float = w.w;
		var chh:Float = w.h - WT;
		var bw:Float = Math.max(w.ch.width, 1);
		var bh:Float = Math.max(w.ch.height, 1);
		var k:Float = Math.min(cw / bw, chh / bh) * 0.85;
		k = Math.max(0.03, Math.min(4, k)) * w.zm;
		w.cam.zoom = k;
		var mp = w.ch.getGraphicMidpoint();
		w.cam.scroll.set(mp.x - cw / 2, mp.y - chh / 2);
	} catch (ex:Dynamic) {}
}

function inWin(w:Dynamic, px:Float, py:Float):Bool {
	return w.vis && px >= w.x && px <= w.x + w.w && py >= w.y && py <= w.y + w.h;
}

function inAnyWin(px:Float, py:Float):Bool {
	if (swIn(px, py)) return true;
	for (w in winList) { if (inWin(w, px, py)) return true; }
	return false;
}

// true si el toque fue para una ventana de personaje
function winTap(px:Float, py:Float):Bool {
	var n:Int = winList.length;
	for (k in 0...n) {
		var w:Dynamic = winList[n - 1 - k];
		if (!inWin(w, px, py)) continue;
		if (py <= w.y + WT && px >= w.x + w.w - 34) { w.vis = false; layoutWin(w, true); return true; }
		if (py <= w.y + WT && px >= w.x + w.w - 68) { w.zm = Math.max(0.2, w.zm / 1.25); fitWin(w); return true; }
		if (py <= w.y + WT && px >= w.x + w.w - 98) { w.zm = Math.min(6, w.zm * 1.25); fitWin(w); return true; }
		if (py <= w.y + WT && w.names.length > 1 && px >= w.x + w.w - 134) { cycleChar(w); return true; }
		if (py <= w.y + WT) { winDrag = w; dragLx = px; dragLy = py; return true; }
		if (px >= w.x + w.w - 34 && py >= w.y + w.h - 34) { winRes = w; return true; }
		return true;
	}
	return false;
}

function winTick() {
	if (winDrag != null) {
		if (!ptDown) { winDrag = null; }
		else {
			var w:Dynamic = winDrag;
			w.x = Math.max(-w.w + 80, Math.min(FlxG.width - 80, w.x + (ptX - dragLx)));
			w.y = Math.max(0, Math.min(FlxG.height - 120, w.y + (ptY - dragLy)));
			dragLx = ptX;
			dragLy = ptY;
			layoutWin(w, false);   // al arrastrar solo se mueve (sin reajustar el personaje: va mas fluido)
		}
	}
	if (winRes != null) {
		if (!ptDown) { winRes = null; }
		else {
			var r:Dynamic = winRes;
			r.w = Math.max(140, Math.min(FlxG.width - r.x, ptX - r.x + 12));
			r.h = Math.max(120, Math.min(FlxG.height - r.y, ptY - r.y + 12));
			layoutWin(r, true);
		}
	}
}

// =====================================================================
//  VENTANA DEL STAGE (vista previa): escenario + personajes en su lugar + rectangulo de la camara
//  - Boton "Vista" arriba (o images/stage_view.png si existe). Tocalo otra vez, o la X, para cerrarla.
//  - Barra de titulo: arrastra = mover | lupas = zoom | boton de modo | X = cerrar
//      modo L = vista libre con el rectangulo de la camara (arrastra dentro para mover la vista)
//      modo F = la vista sigue a la camara (como se veria en el juego)
//      modo N = vista libre sin rectangulo
//  - Esquina morada de abajo a la derecha = cambiar tamano.
//  - Los personajes de la vista son propios (no abren las ventanas de personajes) y copian a los del chart:
//    notas, Play Animation, Alt Animation y cambios de personaje.
//  - El rectangulo sigue los eventos Camera Movement, Camera Position y Camera Zoom del chart.
//  - El rectangulo respeta tween, duracion y curva (ease) de los eventos, el rebote por beat (Camera Modulo Change),
//    Camera Bop, Add Camera Zoom, y la ventana muestra Camera Flash y los fundidos.
//  - Los sprites animados del stage laten con los beats solos (el engine los avisa).
//  - Eventos compatibles: Camera Movement/Position/Zoom/Modulo Change/Bop/Flash, Add Camera Zoom,
//    Camera Angle (gira el rectangulo), Camera Offset, Set DefaultCamZoom, Black Bars, Cinematics,
//    Tween Blackness, LightShader (si existe el shader), Bad Apple Event, Change Character (via las ventanas).
//    Funciona con cualquier mod: los eventos se reconocen por nombre (muchas variantes), por parametros y por tus alias
//    (ver LECTURA GENERICA DE EVENTOS mas abajo / archivo data/stageview_events.txt).
//  - HUD del gameplay: barra de vida, iconos y textos (boton "H" de la barra de titulo). Sin strumlines ni notas.
//  - Se ejecutan los scripts del stage y de songs/<cancion>/scripts (ver SCRIPTS DEL STAGE Y DE LA CANCION). Todos los personajes
//    de cada strumline aparecen y copian las animaciones del personaje principal de su ventana.
//  - Se ejecuta el script del stage (data/stages/<stage>.hx); apagalo con SW_SCRIPTS = false.
//  - Posicion, tamano y modo se recuerdan; si estaba abierta al salir, se abre sola al volver.
//  - La ventana es siempre 16:9. Sus camaras (juego, HUD y las que creen los scripts) miden 1280x720 como en PlayState y se
//    escalan para caber, asi shaders, videos y sprites con scrollFactor 0 se ven donde deben.
//  - Se llama a onSongStart cuando la posicion es 0 o mas (no hay cuenta regresiva), para que los fondos negros se desvanezcan.
//  Al cerrarla se libera todo (el stage se vuelve a cargar al abrirla).
// =====================================================================
var SW_NAME:String = "";           // "" = el stage del chart; o escribe uno ("mi_stage") para forzarlo
var SW_W:Float = 440;              // tamano inicial de la ventana
var SW_H:Float = 310;
var SW_RECT_COLOR:Int = 0xFF35D0F0;
var SW_SMOOTH:Float = 7;           // que tan rapido el rectangulo alcanza su destino al reproducir (mas alto = mas rapido)
var sw:Dynamic = null;
var swLast:Dynamic = null;
var swDrag:Bool = false;
var swRes:Bool = false;
var swPan:Bool = false;
var swPx:Float = 0;
var swPy:Float = 0;
var imgView:Dynamic = null;
var camEvs:Array<Dynamic> = [];    // eventos de camara con estado: [t, "m"|"p"|"z"|"b", a, b, c, tween, duracion ms, ease, direccion, funcion]
var shotEvs:Array<Dynamic> = [];   // eventos de un solo disparo: [t, "B"|"a"|"f", ...]  (Camera Bop, Add Camera Zoom, Camera Flash)
var fxBB:Array<Dynamic> = [];      // Black Bars
var fxCI:Array<Dynamic> = [];      // Cinematics
var fxAG:Array<Dynamic> = [];      // Camera Angle (camGame)
var fxAH:Array<Dynamic> = [];      // Camera Angle (camHUD)
var fxT:Array<Dynamic> = [[], [], [], []];   // Tween Blackness: blackBehind, whiteBehind, blackInfront, whiteInfront
var fxLS:Array<Dynamic> = [];      // LightShader
var fxBA:Array<Dynamic> = [];      // Bad Apple Event If It Was Good
var SW_SKIP:Int = 2;               // 1 = la vista se actualiza en cada frame; 2 = cada 2 frames (mas ligero) mientras suena
var swAcc:Float = 0;
var SW_HUD_CLIP:Bool = false;      // NO ponerlo en true: la camara HUD recortada desplaza todo lo que tiene scrollFactor 0 (cubrepantallas, fondos negros, goodbye...)
var swHib:Dynamic = null;          // vista "dormida": al cerrarla con la X no se destruye, queda escondida y se despierta al instante
var SW_CATCHUP:Int = 240;          // al abrir/recargar la vista solo se repiten stepHit/beatHit de los ultimos N steps (antes 8000)
var chPool:Dynamic = {};           // personajes ya cargados y escondidos ("W"/"S" + nombre + flip): cambiar de personaje ya no recarga nada
var POOL_MAX:Int = 16;
var preBad:Array<String> = [];
var SW_NOTE_EVENTS:Bool = true;     // aplicar los scripts de tipos de nota (data/notes/<tipo>.hx) y sus eventos al pasar las notas
var SW_MUTE_SCRIPTS:Bool = true;   // los scripts de la vista no hacen sonar nada (FlxG.sound.play)
var ntUsed:Array<String> = [];
var ntUsedN:Int = -1;
var SW_SCRIPTS:Bool = true;        // ejecutar el script del stage (data/stages/<stage>.hx) dentro de la vista
var swBooted:Bool = false;
var swQuit:Bool = false;
var SW_BOP:Float = 0.015;          // cuanto sube el zoom en cada rebote (el motor usa 0.015 x fuerza)
var SW_BOP_MAX:Float = 0.06;       // tope del rebote acumulado
var swModeTxt:Array<String> = ["L", "F", "N"];
var SW_FOLLOW_LERP:Float = 0.04;   // followLerp por defecto de la camara del juego

// stage que corresponde a la posicion actual (los eventos ChangeStage lo cambian)
function swStageAt(pos:Float):String {
	var nm:String = "";
	for (e in stgEvs) {
		if (e[0] <= pos + 1) nm = e[1];
		else break;
	}
	return nm;
}

function swStageName():String {
	if (SW_NAME != "") return SW_NAME;
	try { var g:String = swStageAt(curPos()); if (g != "") return g; } catch (ex:Dynamic) {}
	var s:String = "";
	try s = Std.string(PlayState.SONG.stage) catch (ex:Dynamic) {}
	if (s == "" || s == "null") s = "stage";
	return s;
}

// esconde / muestra todo lo que pertenece a la vista (camaras, interfaz, objetos) sin destruir nada
function swHibSwap(o:Dynamic, hide:Bool) {
	for (t in [o.tb, o.tt, o.cl, o.ct, o.hb, o.rz2, o.lp, o.lm]) { try t.visible = !hide catch (ex:Dynamic) {} }
	if (hide) {
		o.hibC = [];
		var cams:Array<Dynamic> = [o.cam, o.hud];
		for (c in o.xcams) cams.push(c);
		for (c in cams) { try { o.hibC.push([c, c.visible]); c.visible = false; } catch (ex:Dynamic) {} }
		o.hibA = [];
		var l:Array<Dynamic> = [];
		for (s in o.objs) l.push(s);
		for (s in o.hobjs) l.push(s);
		for (s in o.made) l.push(s);
		for (s in o.envObjs) l.push(s);
		for (e in o.pcs) { if (e.chs != null) { for (c in e.chs) l.push(c); } }
		for (s in l) { try { o.hibA.push([s, s.active]); s.active = false; } catch (ex:Dynamic) {} }
		// los videos de los scripts se pausan (se reanudan solos al reproducir, igual que al pausar el Charter)
		for (m in o.made) {
			var cn:String = "";
			try cn = Type.getClassName(Type.getClass(m)).toLowerCase() catch (ex:Dynamic) {}
			if (cn.indexOf("video") >= 0 && o.vidPaused.indexOf(m) < 0) { try { m.pause(); o.vidPaused.push(m); } catch (ex:Dynamic) {} }
		}
	} else {
		if (o.hibC != null) { for (p in o.hibC) { try p[0].visible = p[1] catch (ex:Dynamic) {} } }
		if (o.hibA != null) { for (p in o.hibA) { try p[0].active = p[1] catch (ex:Dynamic) {} } }
		o.hibC = null;
		o.hibA = null;
	}
}

// cerrar con la X: la vista queda dormida (no se destruye) para que al volver a abrirla no se reejecuten los scripts ni se recargue nada
function swHibernate() {
	var o:Dynamic = sw;
	if (o == null) return;
	swLast = {x: o.x, y: o.y, w: o.w, h: o.h, zm: o.zm, mode: o.mode, hud: o.hudOn};
	swQuit = false;
	swSaveCfg(false);
	sw = null;
	swDrag = false;
	swRes = false;
	swPan = false;
	swHibSwap(o, true);
	swHib = o;
	for (w in winList) { try layoutWin(w, false) catch (ex:Dynamic) {} }
}

function swWake():Bool {
	var o:Dynamic = swHib;
	if (o == null) return false;
	swHib = null;
	sw = o;
	swHibSwap(o, false);
	for (w in winList) { try { if (w.ch != null) w.ch.active = true; } catch (ex:Dynamic) {} }
	try rebuildCharEvs() catch (ex:Dynamic) {}
	o.first = true;
	try swLayout(o, true) catch (ex:Dynamic) {}
	try winUiToTop() catch (ex:Dynamic) {}
	swSaveCfg(true);
	return true;
}

function toggleStageWin() {
	if (sw != null) { swHibernate(); return; }
	if (swWake()) return;
	try {
		if (winList.length == 0) {
			// los personajes de la vista copian a los de las ventanas: se crean esas ventanas pero quedan escondidas
			buildWindows();
			for (w in winList) { w.vis = false; layoutWin(w, true); }
		}
		buildStageWin();
	} catch (ex:Dynamic) {
		lastErr = "vista stage: " + Std.string(ex);
		stageToast("No se pudo abrir la vista del stage: " + Std.string(ex).substr(0, 60));
		try swClose() catch (e2:Dynamic) {}
	}
}

function swMkBar(o:Dynamic, c:Int):Dynamic {
	var b = new FlxSprite(0, 0).makeSolid(1, 1, c);
	b.cameras = [o.cam];
	b.moves = false;
	b.visible = false;
	add(b);
	o.objs.push(b);
	return b;
}

function buildStageWin() {
	ensureWinUi();
	var nm:String = swStageName();
	var ww:Float = SW_W;
	var wh:Float = SW_H;
	var wx:Float = FlxG.width - ww - 12;
	var wy:Float = TOP_H + 12;
	var zm:Float = 1.0;
	var md:Int = 0;
	if (swLast == null) {
		var cf:Dynamic = swCfgGet();
		if (cf != null) { try { swLast = {x: cf.x, y: cf.y, w: cf.w, h: cf.h, zm: cf.zm, mode: cf.mode, hud: cf.hud != false}; } catch (ex:Dynamic) { swLast = null; } }
	}
	if (swLast != null) { wx = swLast.x; wy = swLast.y; ww = swLast.w; wh = swLast.h; zm = swLast.zm; md = swLast.mode; }
	ww = Math.max(160, Math.min(FlxG.width, ww));
	wh = WT + ww * FlxG.height / FlxG.width;
	wx = Math.max(0, Math.min(FlxG.width - ww, wx));
	wy = Math.max(TOP_H, Math.min(FlxG.height - BAR_H - PROGRESS_H - wh, wy));
	if (md < 0 || md > 2) md = 0;
	if (zm != zm || zm < 0.2 || zm > 8) zm = 1.0;
	var cam = new FlxCamera(Std.int(wx), Std.int(wy + WT), Std.int(ww), Std.int(wh - WT));
	cam.bgColor = 0xFF2B2B33;
	FlxG.cameras.add(cam, false);
	var hd:Bool = true;
	try { if (swLast != null && swLast.hud == false) hd = false; } catch (ex:Dynamic) {}
	var o:Dynamic = {name: nm, x: wx, y: wy, w: ww, h: wh, zm: zm, mode: md, cam: cam, st: null, objs: [], pcs: [], bars: [], cx: 0.0, cy: 0.0, rx: 0.0, ry: 0.0, rz: 1.0, tx: 0.0, ty: 0.0, tz: 1.0, first: true, hbA: 0.0, vidPaused: [], redir: [], started: false, camSpd: 0.04, evI: 0, xcams: [], scripts: [], made: [], envObjs: [], env: null, stale: false, staleT: 0.0, hbF: null, hudOn: hd, hShown: true, hs: [], sl: [], np: [], sp2: [], skin: null, nw: 112.0, ns: 0.7, down: false, hbBg: null, hfl: null, hfr: null, ic: [], icn: ["", ""], htxt: [], hLast: 0.0, hBeat: -9999, hk: 1.0, hb: null, hud: null, hobjs: [], ov: [], bars2: [], bgs: [], script: null, scBeat: -9999, scStep: -9999, angG: 0.0, angH: 0.0, lsSh: null, lsOn: 0, lsTried: false, baLast: [-1.0, -1.0, -1.0, -1.0], bop: 0.0, smP: 1, smZ: 1, mi: 4.0, ms: 1.0, me: "BEAT", mo: 0.0, lastBeat: -99999.0, lastPos: 0.0, si: 0, hasStart: false, tb: null, tt: null, cl: null, rz2: null, lp: null, lm: null, ct: null, lw: 0.0, lh: 0.0, rb: 0};
	sw = o;
	o.tb = new FlxSprite(wx, wy).makeSolid(1, 1, 0xFF3A3A46);
	o.tt = new FlxText(0, 0, 100, "Stage - " + nm, 13);
	o.cl = new FlxText(0, 0, 30, "X", 18);
	o.ct = new FlxText(0, 0, 30, swModeTxt[md], 18);
	o.ct.color = 0xFFC9A6FF;
	o.hb = new FlxText(0, 0, 30, "H", 18);
	o.hb.color = o.hudOn ? 0xFFC9A6FF : 0xFF777788;
	o.rz2 = new FlxSprite(0, 0).makeSolid(1, 1, 0xCC8E4CFF);
	o.lp = mkLens(true);
	o.lm = mkLens(false);
	for (s in [o.tb, o.tt, o.cl, o.ct, o.hb, o.rz2, o.lp, o.lm]) {
		s.cameras = [winUi];
		s.scrollFactor.set(0, 0);
		add(s);
	}
	o.tt.color = 0xFFFFFFFF;
	o.cl.color = 0xFFFFFFFF;
	// los personajes de las ventanas tienen que seguir "vivos" aunque sus ventanas esten escondidas
	for (w in winList) { try { if (w.ch != null) w.ch.active = true; } catch (ex:Dynamic) {} }
	// el stage: cada sprite que agrega se manda a la camara de esta ventana
	try {
		var st:Dynamic = new Stage(nm, this, false);
		st.onAddSprite = function(s:Dynamic) {
			try s.cameras = [o.cam] catch (ex:Dynamic) {}
			o.objs.push(s);
		};
		st.loadXml(st.stageXML, true);
		o.st = st;
		try { o.hasStart = st.stageXML != null && st.stageXML.x.exists("startCamPosX"); } catch (ex:Dynamic) {}
	} catch (ex:Dynamic) {
		lastErr = "stage " + nm + ": " + Std.string(ex);
		o.tt.text = nm + " (no se pudo cargar)";
	}
	if (o.st != null) {
		try { for (k in o.st.stageSprites.keys()) o.bgs.push(o.st.stageSprites.get(k)); } catch (ex:Dynamic) {}
		try swBuildFx(o) catch (ex:Dynamic) { lastErr = "efectos stage: " + Std.string(ex); }
	}
	// personajes propios, en su lugar del stage y en el orden de capas correcto (insertados donde esta su posicion)
	if (o.st != null) {
		for (w in winList) {
			var e:Dynamic = {w: w, ch: null, name: "", pose: null, an: "", lf: 0, muteUntil: 0.0};
			try swMakeChar(o, e) catch (ex:Dynamic) { lastErr = "personaje stage: " + Std.string(ex); }
			o.pcs.push(e);
		}
	}
	// rectangulo de la camara: 4 lados + cruz al centro
	for (i in 0...4) o.bars.push(swMkBar(o, SW_RECT_COLOR));
	for (i in 0...2) o.bars.push(swMkBar(o, SW_RECT_COLOR));
	try rebuildCharEvs() catch (ex:Dynamic) {}
	swLayout(o, true);
	winUiToTop();
	swSaveCfg(true);
	swLoadScript(o);
}

// crea (o rehace) el personaje de la vista para una ventana
function swMakeChar(o:Dynamic, e:Dynamic) {
	var w:Dynamic = e.w;
	if (e.chs != null) { for (i in 0...e.chs.length) { try poolPutK(e.chs[i], (e.ks != null && i < e.ks.length) ? e.ks[i] : "") catch (ex:Dynamic) {} } }
	e.chs = [];
	e.ks = [];
	e.ch = null;
	e.name = w.name;
	o.baLast = [-1.0, -1.0, -1.0, -1.0];
	e.an = "";
	e.lf = 0;
	var posName:String = slotName(w.i);
	// todos los personajes de la strumline (el primero es el actual de la ventana)
	var names:Array<String> = [w.name];
	try {
		var cl:Dynamic = strumLines.members[w.i].strumLine.characters;
		if (cl != null) { for (k in 1...cl.length) names.push(Std.string(cl[k])); }
	} catch (ex:Dynamic) {}
	for (k in 0...names.length) {
		var ch:Dynamic = null;
		var ckey:String = "";
		try {
			var flip:Bool = w.pl;
			try flip = o.st.isCharFlipped(o.st.characterPoses[names[k]] != null ? names[k] : posName, w.pl) catch (ex:Dynamic) {}
			ckey = "S" + poolKey(names[k], flip);
			ch = poolTakeK(ckey);
			if (ch == null) { ch = mkChar(names[k], flip); try ch.debugMode = true catch (ex:Dynamic) {} }
			ch.visible = true;
			ch.active = true;
			try { ch.alpha = 1; ch.color = 0xFFFFFFFF; ch.setColorTransform(1, 1, 1, 1, 0, 0, 0, 0); } catch (ex:Dynamic) {}
			ch.cameras = [o.cam];
			o.st.applyCharStuff(ch, posName, k);
			try doDance(ch) catch (ex:Dynamic) {}
		} catch (ex:Dynamic) { lastErr = "personaje " + names[k] + ": " + Std.string(ex); ch = null; }
		if (ch != null) { e.chs.push(ch); e.ks.push(ckey); }
	}
	if (e.chs.length > 0) e.ch = e.chs[0];
	try swEnvChars(o) catch (ex:Dynamic) {}
}

// despues de cambiar un personaje: strumLines[i].characters, boyfriend, dad, gf (y las variables de cada script)
function swEnvChars(o:Dynamic) {
	if (o.env == null) return;
	for (line in o.env.strumLines.members) {
		var chars:Array<Dynamic> = [];
		for (e in o.pcs) {
			if (e.w.i == line.ID && e.chs != null) { for (c in e.chs) chars.push(c); }
		}
		line.characters = chars;
	}
	var bf:Dynamic = null;
	var dad:Dynamic = null;
	var gf:Dynamic = null;
	for (e in o.pcs) {
		if (e.ch == null) continue;
		var gi:Int = swGrp(e);
		if (gi == 2 && gf == null) gf = e.ch;
		else if (gi == 0 && bf == null) bf = e.ch;
		else if (gi == 1 && dad == null) dad = e.ch;
	}
	o.env.boyfriend = bf;
	o.env.bf = bf;
	o.env.dad = dad;
	o.env.gf = gf;
	try { var ps:Dynamic = o.env.PlayState.instance; ps.boyfriend = bf; ps.dad = dad; ps.gf = gf; } catch (ex:Dynamic) {}
	for (sc in o.scripts) {
		try { sc.set("boyfriend", bf); sc.set("bf", bf); sc.set("dad", dad); sc.set("gf", gf); } catch (ex:Dynamic) {}
	}
}

function swSync(o:Dynamic) {
	if (o.st == null) return;
	// personajes que cantaron por orden de un script de nota: vuelven a su pose normal al terminar
	if (o.redir.length > 0) {
		var now:Float = Conductor.songPosition;
		var keep:Array<Dynamic> = [];
		for (r in o.redir) {
			if (now >= r.until || now < r.until - 30000) { try doDance(r.c) catch (ex:Dynamic) {} }
			else keep.push(r);
		}
		o.redir = keep;
	}
	for (e in o.pcs) {
		var w:Dynamic = e.w;
		if (w.ch == null) continue;
		if (e.name != w.name || (e.ch == null && frameN % 60 == 0)) {
			try swMakeChar(o, e) catch (ex:Dynamic) { e.name = w.name; lastErr = "cambio en vista: " + Std.string(ex); }
		}
		if (e.ch == null) continue;
		try {
			var sa:Dynamic = w.ch.animation.curAnim;
			if (sa != null) {
				var nm:String = Std.string(sa.name);
				var fr:Int = Std.int(sa.curFrame);
				var muted:Bool = e.muteUntil != null && e.muteUntil > Conductor.songPosition && nm.indexOf("sing") == 0;
				if (!muted && (nm != e.an || fr < e.lf)) {
					// todos los personajes de la strumline hacen la misma animacion (si la tienen)
					for (c in e.chs) { try { if (c.animation.exists(nm)) c.playAnim(nm, true); } catch (ex:Dynamic) {} }
				}
				e.an = nm;
				e.lf = fr;
			}
			// tinte de los eventos del chart (los scripts pueden manejar el color por su cuenta)
			if (fxBA.length == 0 && o.scripts.length == 0) e.ch.color = w.ch.color;
		} catch (ex:Dynamic) {}
	}
}

// ---------- camara del juego segun los eventos ----------
function swCamPos(ch:Dynamic):Array<Float> {
	try {
		var p:Dynamic = ch.getCameraPosition();
		var r:Array<Float> = [p.x, p.y];
		try p.put() catch (ex:Dynamic) {}
		return r;
	} catch (ex:Dynamic) {}
	try {
		var pl:Bool = ch.isPlayer == true;
		return [ch.x + ch.width / 2 + (pl ? -100 : 150) + ch.cameraOffset.x, ch.y + ch.height / 2 - 100 + ch.cameraOffset.y];
	} catch (ex:Dynamic) {}
	return [0, 0];
}

function swCharOf(o:Dynamic, si:Int):Dynamic {
	for (e in o.pcs) { if (e.w.i == si && e.ch != null) return e.ch; }
	return null;
}

// donde mira la camara antes de cualquier evento: la del XML del stage, o el primer personaje
function swDefaultPos(o:Dynamic):Array<Float> {
	if (o.hasStart) return [o.st.startCam.x, o.st.startCam.y];
	var c:Dynamic = swCharOf(o, 0);
	if (c == null) { for (e in o.pcs) { if (e.ch != null) { c = e.ch; break; } } }
	if (c != null) return swCamPos(c);
	return [o.st.startCam.x, o.st.startCam.y];
}

function swEase(e:Dynamic, k:Float):Float {
	if (k <= 0) return 0;
	if (k >= 1) return 1;
	try {
		var f:Dynamic = e[9];
		if (f == null) {
			var dr:String = Std.string(e[8]);
			var dl:String = dr.toLowerCase();
			if (dl == "in") dr = "In";
			else if (dl == "out") dr = "Out";
			else if (dl == "inout") dr = "InOut";
			if (Std.string(e[7]).toLowerCase() == "linear") dr = "";
			f = CoolUtil.flxeaseFromString(Std.string(e[7]), dr);
			e[9] = f;
		}
		var r:Float = f(k);
		if (r == r) return r;
	} catch (ex:Dynamic) {}
	return k;
}

function swClassic(e:Dynamic):Bool {
	var n:String = Std.string(e[7]);
	return n == "CLASSIC" || n == "null" || n == "";
}

// posicion de camara del personaje de una strumline (con cache por llamada)
function swTargetPos(o:Dynamic, si:Int, cache:Array<Dynamic>):Dynamic {
	if (si < 0 || si >= cache.length) return null;
	if (cache[si] == null) {
		var c:Dynamic = swCharOf(o, si);
		cache[si] = c != null ? swCamPos(c) : "none";
	}
	return cache[si] == "none" ? null : cache[si];
}

// Devuelve [x, y, zoom, suave posicion (1/0), suave zoom (1/0)] de la camara del juego en el tiempo pos.
// Respeta tween, duracion y curva de cada evento; sin tween salta de golpe; "CLASSIC" se mueve suave (como la camara real).
// Tambien deja en o.mi/ms/me/mo el modulo de rebote vigente (Camera Modulo Change).
function swCamState(o:Dynamic, pos:Float):Array<Float> {
	var dz:Float = 1;
	try dz = o.st.defaultZoom catch (ex:Dynamic) {}
	if (dz < 0.05) dz = 1;
	var d:Array<Float> = swDefaultPos(o);
	var cx:Float = d[0];
	var cy:Float = d[1];
	var cz:Float = dz;
	var smP:Bool = true;
	var smZ:Bool = true;
	var mi:Float = 4;
	var ms:Float = 1;
	var me:String = "BEAT";
	var mo:Float = 0;
	var cache:Array<Dynamic> = [null, null, null, null, null, null, null, null];
	var offs:Array<Dynamic> = [null, null, null, null, null, null, null, null];   // Camera Offset por strumline
	var spd:Float = SW_FOLLOW_LERP;   // CameraSpeed (followLerp)
	var n:Int = camEvs.length;
	for (i in 0...n) {
		var e:Dynamic = camEvs[i];
		if (e[0] > pos + 1) break;
		var kind:String = e[1];
		if (kind == "b") { mi = e[2]; ms = e[3]; me = Std.string(e[4]).toUpperCase(); mo = e[6]; continue; }
		if (kind == "s") { spd = e[2]; continue; }
		if (kind == "o") {
			var oi:Int = e[2];
			if (oi >= 0 && oi < 8) {
				var oc:Dynamic = offs[oi];
				if (oc == null) oc = [0.0, 0.0];
				offs[oi] = (e[5] == true) ? [oc[0] + e[3], oc[1] + e[4]] : [e[3], e[4]];
			}
			continue;
		}
		if (kind == "d") {
			// Set DefaultCamZoom: nuevo zoom base; salta de golpe si "Set Camera Zoom" esta marcado
			dz = e[2];
			cz = e[2];
			smZ = e[3] != true;
			continue;
		}
		var nx:Float = cx;
		var ny:Float = cy;
		var nz:Float = cz;
		if (kind == "m") {
			var tp:Dynamic = swTargetPos(o, e[2], cache);
			if (tp != null) {
				var ofs:Dynamic = (e[2] >= 0 && e[2] < 8) ? offs[e[2]] : null;
				nx = tp[0] + e[3] + (ofs != null ? ofs[0] : 0);
				ny = tp[1] + e[4] + (ofs != null ? ofs[1] : 0);
			}
		} else if (kind == "p") {
			if (e[4]) { nx = cx + e[2]; ny = cy + e[3]; }
			else { nx = e[2]; ny = e[3]; }
		} else if (kind == "z") {
			nz = e[2] * (e[3] ? 1 : dz);
			if (e[4]) nz = nz * cz;
			if (nz < 0.01) nz = cz;
		}
		var nxt:Dynamic = (i + 1 < n) ? camEvs[i + 1] : null;
		var isLast:Bool = nxt == null || nxt[0] > pos + 1;
		var tween:Bool = e[5] == true;
		var classic:Bool = swClassic(e);
		var dur:Float = e[6];
		var eased:Bool = tween && !classic && dur > 0 && isLast && pos < e[0] + dur;
		if (eased) {
			// en medio de un tween con curva: interpola desde el valor anterior
			var k:Float = swEase(e, (pos - e[0]) / dur);
			if (kind == "z") { cz = cz + (nz - cz) * k; smZ = false; }
			else { cx = cx + (nx - cx) * k; cy = cy + (ny - cy) * k; smP = false; }
		} else {
			if (kind == "z") { cz = nz; smZ = tween && classic; }
			else { cx = nx; cy = ny; smP = tween && classic; }
		}
	}
	o.mi = mi;
	o.ms = ms;
	o.me = me;
	o.mo = mo;
	o.camSpd = spd;
	return [cx, cy, cz, smP ? 1 : 0, smZ ? 1 : 0];
}

// ---------- ventana ----------
// ajusta zoom y centro de la vista
function swFit(o:Dynamic) {
	try {
		var cw:Float = o.w;
		var chh:Float = o.h - WT;
		var dz:Float = 1;
		try { if (o.st != null) dz = o.st.defaultZoom; } catch (ex:Dynamic) {}
		if (dz < 0.05) dz = 1;
		var k:Float = cw / FlxG.width;
		var cx:Float = o.cx;
		var cy:Float = o.cy;
		var z:Float = dz;
		if (o.mode == 1) { cx = o.rx; cy = o.ry; z = Math.max(0.05, o.rz + o.bop); }
		o.cam.zoom = Math.max(0.02, Math.min(8, z * k * o.zm));
		o.cam.scroll.set(cx - cw / 2, cy - chh / 2);
		o.hk = k;
		swHudZoom(o);
		for (xc in o.xcams) { try { xc.zoom = k; swHudScroll(o, xc); } catch (ex:Dynamic) {} }
	} catch (ex:Dynamic) {}
}

// la HUD: viewport 1280x720, zoom = escala de la ventana (+ rebote), sin scroll
function swHudZoom(o:Dynamic) {
	if (o.hud == null) return;
	o.hud.zoom = o.hk * (1 + o.bop * 2);
	swHudScroll(o, o.hud);
}

// scroll de una camara 1280x720 "virtual": con la camara recortada a la ventana, el centro del juego (640,360) cae al centro de la ventana
function swHudScroll(o:Dynamic, c:Dynamic) {
	if (SW_HUD_CLIP) c.scroll.set((FlxG.width - o.w) / 2, (FlxG.height - (o.h - WT)) / 2);
	else c.scroll.set(0, 0);
}

// coloca una camara de 1280x720 centrada en la ventana
function swPlaceHud(o:Dynamic, c:Dynamic) {
	try {
		if (SW_HUD_CLIP) {
			var cw:Int = Std.int(o.w);
			var chh:Int = Std.int(o.h - WT);
			c.setPosition(o.x, o.y + WT);
			if (Std.int(c.width) != cw || Std.int(c.height) != chh) c.setSize(cw, chh);
		} else {
			var wcx:Float = o.x + o.w / 2;
			var wcy:Float = o.y + WT + (o.h - WT) / 2;
			c.setPosition(wcx - FlxG.width / 2, wcy - FlxG.height / 2);
		}
		swHudScroll(o, c);
	} catch (ex:Dynamic) { lastErr = "camara HUD: " + Std.string(ex); }
}

function swLayout(o:Dynamic, fit:Bool) {
	// la ventana siempre es 16:9 (igual que la pantalla del juego)
	o.h = WT + o.w * FlxG.height / FlxG.width;
	o.tb.scale.set(o.w, WT);
	o.tb.updateHitbox();
	o.tb.x = o.x;
	o.tb.y = o.y;
	o.tt.fieldWidth = o.w - 190;
	o.tt.x = o.x + 8;
	o.tt.y = o.y + 6;
	o.cl.x = o.x + o.w - 24;
	o.cl.y = o.y + 4;
	o.lm.x = o.x + o.w - 24 - 32;
	o.lm.y = o.y + 1;
	o.lp.x = o.x + o.w - 24 - 62;
	o.lp.y = o.y + 1;
	o.ct.x = o.x + o.w - 24 - 92;
	o.ct.y = o.y + 5;
	o.hb.x = o.x + o.w - 24 - 122;
	o.hb.y = o.y + 5;
	o.rz2.scale.set(24, 24);
	o.rz2.updateHitbox();
	o.rz2.x = o.x + o.w - 24;
	o.rz2.y = o.y + o.h - 24;
	try {
		o.cam.setPosition(o.x, o.y + WT);
		var cw:Int = Std.int(o.w);
		var chh:Int = Std.int(o.h - WT);
		if (o.lw != o.w || o.lh != o.h) {
			o.lw = o.w;
			o.lh = o.h;
			o.cam.setSize(cw, chh);
			// si el tamano no se aplico, la camara quedaria enorme: se reconstruye
			if ((Math.abs(o.cam.width - cw) > 2 || Math.abs(o.cam.height - chh) > 2) && o.rb < 2) {
				o.rb = o.rb + 1;
				swRebuildCam(o);
			}
		}
	} catch (ex:Dynamic) { lastErr = "camara stage: " + Std.string(ex); }
	if (o.hud != null) swPlaceHud(o, o.hud);
	for (xc in o.xcams) swPlaceHud(o, xc);
	if (fit) swFit(o);
}

function swRebuildCam(o:Dynamic) {
	var old:Dynamic = o.cam;
	var nc = new FlxCamera(Std.int(o.x), Std.int(o.y + WT), Std.int(o.w), Std.int(o.h - WT));
	nc.bgColor = 0xFF2B2B33;
	FlxG.cameras.add(nc, false);
	o.cam = nc;
	for (s in o.objs) { try s.cameras = [nc] catch (ex:Dynamic) {} }
	for (e in o.pcs) { try { if (e.chs != null) { for (c in e.chs) c.cameras = [nc]; } } catch (ex:Dynamic) {} }
	try FlxG.cameras.remove(old, true) catch (ex:Dynamic) {}
	// la camara nueva queda arriba de todo: la HUD y las de los scripts se vuelven a poner encima
	try { if (o.hud != null) { FlxG.cameras.remove(o.hud, false); FlxG.cameras.add(o.hud, false); } } catch (ex:Dynamic) {}
	for (xc in o.xcams) { try { FlxG.cameras.remove(xc, false); FlxG.cameras.add(xc, false); } catch (ex:Dynamic) {} }
	// los scripts siguen viendo la camara correcta
	try {
		if (o.env != null) { o.env.camGame = nc; o.env.FlxG.camera = nc; o.env.PlayState.instance.camGame = nc; }
		for (sc in o.scripts) { try sc.set("camGame", nc) catch (ex:Dynamic) {} }
	} catch (ex:Dynamic) {}
	o.lsOn = 0;
	winUiToTop();
}

function swDrawRect(o:Dynamic) {
	var show:Bool = o.mode != 2;
	var z:Float = Math.max(0.02, o.cam.zoom);
	var th:Float = 3 / z;
	var zz:Float = Math.max(0.05, o.rz + o.bop);
	var rw:Float = FlxG.width / zz;
	var rh:Float = FlxG.height / zz;
	var cx:Float = o.rx;
	var cy:Float = o.ry;
	var b:Array<Dynamic> = o.bars;
	for (s in b) s.visible = show;
	if (!show) return;
	// el rectangulo gira con el Camera Angle de camGame
	var an:Float = o.angG;
	var a:Float = an * Math.PI / 180;
	var cs:Float = Math.cos(a);
	var sn:Float = Math.sin(a);
	var hw:Float = rw / 2;
	var hh:Float = rh / 2;
	var pts:Array<Array<Float>> = [[0, -hh, rw + th, th], [0, hh, rw + th, th], [-hw, 0, th, rh + th], [hw, 0, th, rh + th], [0, 0, 24 / z, th], [0, 0, th, 24 / z]];
	for (i in 0...6) {
		var p:Array<Float> = pts[i];
		var s:Dynamic = b[i];
		s.scale.set(p[2], p[3]);
		s.angle = an;
		s.setPosition(cx + p[0] * cs - p[1] * sn - 0.5, cy + p[0] * sn + p[1] * cs - 0.5);
	}
}

function swShot(o:Dynamic, e:Dynamic) {
	var kind:String = e[1];
	if (kind == "B") o.bop = Math.min(SW_BOP_MAX, o.bop + e[2] * SW_BOP);
	else if (kind == "a") o.bop = o.bop + e[2];
	else if (kind == "f") {
		try {
			if (e[2]) o.cam.fade(e[3], e[4], false, function() { try o.cam._fxFadeAlpha = 0 catch (ex:Dynamic) {} }, true);
			else o.cam.flash(e[3], e[4], null, true);
		} catch (ex:Dynamic) { lastErr = "flash: " + Std.string(ex); }
	}
}

// rebote de camara por beat (Camera Modulo Change): cada "intervalo" de beats/steps/compases
function swBeatBop(o:Dynamic, pl:Bool) {
	var v:Float = 0;
	try {
		if (o.me == "STEP") v = Conductor.curStepFloat;
		else if (o.me == "MEASURE") v = Conductor.curMeasureFloat;
		else v = Conductor.curBeatFloat;
	} catch (ex:Dynamic) { return; }
	if (v != v) return;
	var b:Float = o.mi <= 0 ? v - o.mo : Math.floor((v - o.mo) / o.mi) * o.mi;
	if (b != o.lastBeat) {
		if (pl && o.lastBeat > -90000 && Math.abs(b - o.lastBeat) <= Math.max(1, o.mi) + 1) o.bop = Math.min(SW_BOP_MAX, o.bop + SW_BOP * o.ms);
		o.lastBeat = b;
	}
}

function swUpdate(elapsed:Float) {
	var o:Dynamic = sw;
	if (o == null || o.st == null) return;
	try {
		swSync(o);
		var pl:Bool = isPlaying();
		var pos:Float = curPos();
		// salto en el tiempo (buscar en la cancion): se reinician los efectos
		if (pos < o.lastPos || pos - o.lastPos > 400) {
			o.si = 0;
			while (o.si < shotEvs.length && shotEvs[o.si][0] < pos) o.si++;
			o.bop = 0;
			try o.cam.stopFX() catch (ex:Dynamic) {}
		}
		o.lastPos = pos;
		if (pl || o.first || frameN % 3 == 0) {
			var c:Array<Float> = swCamState(o, pos);
			o.tx = c[0];
			o.ty = c[1];
			o.tz = c[2];
			o.smP = c[3];
			o.smZ = c[4];
		}
		var kp:Float = (pl && o.smP == 1) ? Math.min(1, elapsed * 60 * Math.max(0.005, o.camSpd)) : 1;
		var kz:Float = (pl && o.smZ == 1) ? Math.min(1, elapsed * SW_SMOOTH) : 1;
		if (o.first) { kp = 1; kz = 1; }
		o.rx += (o.tx - o.rx) * kp;
		o.ry += (o.ty - o.ry) * kp;
		o.rz += (o.tz - o.rz) * kz;
		// eventos de un disparo (solo suenan al reproducir)
		while (o.si < shotEvs.length && shotEvs[o.si][0] <= pos) {
			if (pl) swShot(o, shotEvs[o.si]);
			o.si++;
		}
		swBeatBop(o, pl);
		if (pl || o.first || frameN % 2 == 0) swFxApply(o, pos);
		swScriptTick(o, elapsed, pl);
		if (sw != o) return;
		swVideoSync(o, pl);
		swSpillGuard(o);
		// evento ChangeStage: si el stage de esta posicion no es el cargado, se recarga la vista
		if ((pl || frameN % 6 == 0) && SW_NAME == "" && stgEvs.length > 0) {
			var want:String = swStageAt(pos);
			if (want == "") { try want = Std.string(PlayState.SONG.stage) catch (ex:Dynamic) {} }
			if (want != "" && want != "null" && want != o.name) { swReload(); return; }
		}
		o.bop -= o.bop * (1 - Math.pow(0.95, elapsed * 60));
		if (Math.abs(o.bop) < 0.0004) o.bop = 0;
		try swHudUpdate(o, pos, pl, elapsed) catch (ex:Dynamic) { lastErr = "hud: " + Std.string(ex); }
		try swHudZoom(o) catch (ex:Dynamic) {}
		if (o.first) { o.cx = o.rx; o.cy = o.ry; o.first = false; swFit(o); }
		if (o.mode == 1) swFit(o);
		swDrawRect(o);
	} catch (ex:Dynamic) { lastErr = "vista: " + Std.string(ex); }
}

function swIn(px:Float, py:Float):Bool {
	var o:Dynamic = sw;
	return o != null && px >= o.x && px <= o.x + o.w && py >= o.y && py <= o.y + o.h;
}

// true si el toque fue para la ventana del stage
function swTap(px:Float, py:Float):Bool {
	var o:Dynamic = sw;
	if (o == null || !swIn(px, py)) return false;
	if (py <= o.y + WT) {
		if (px >= o.x + o.w - 34) { swHibernate(); return true; }
		if (px >= o.x + o.w - 68) { o.zm = Math.max(0.2, o.zm / 1.25); swFit(o); swSaveCfg(true); return true; }
		if (px >= o.x + o.w - 98) { o.zm = Math.min(8, o.zm * 1.25); swFit(o); swSaveCfg(true); return true; }
		if (px >= o.x + o.w - 128) {
			o.mode = (o.mode + 1) % 3;
			o.ct.text = swModeTxt[o.mode];
			o.zm = 1;
			if (o.mode == 0) { o.cx = o.rx; o.cy = o.ry; }
			swFit(o);
			swSaveCfg(true);
			return true;
		}
		if (px >= o.x + o.w - 158) {
			o.hudOn = !o.hudOn;
			o.hb.color = o.hudOn ? 0xFFC9A6FF : 0xFF777788;
			swSaveCfg(true);
			return true;
		}
		swDrag = true;
		dragLx = px;
		dragLy = py;
		return true;
	}
	if (px >= o.x + o.w - 34 && py >= o.y + o.h - 34) { swRes = true; return true; }
	if (o.mode != 1) { swPan = true; swPx = px; swPy = py; }
	return true;
}

function swTick() {
	var o:Dynamic = sw;
	if (o == null) { swDrag = false; swRes = false; swPan = false; return; }
	if (swDrag) {
		if (!ptDown) { swDrag = false; swSaveCfg(true); }
		else {
			// la ventana se queda completa dentro de la pantalla (entre la barra de arriba y la de abajo)
			o.x = Math.max(0, Math.min(FlxG.width - o.w, o.x + (ptX - dragLx)));
			o.y = Math.max(TOP_H, Math.min(FlxG.height - BAR_H - PROGRESS_H - o.h, o.y + (ptY - dragLy)));
			dragLx = ptX;
			dragLy = ptY;
			swLayout(o, false);
		}
	}
	if (swRes) {
		if (!ptDown) { swRes = false; swSaveCfg(true); }
		else {
			var nw:Float = Math.max(200, Math.min(FlxG.width - o.x, ptX - o.x + 12));
			if (WT + nw * FlxG.height / FlxG.width > FlxG.height - o.y) nw = (FlxG.height - o.y - WT) * FlxG.width / FlxG.height;
			o.w = Math.max(200, nw);
			swLayout(o, true);
		}
	}
	if (swPan) {
		if (!ptDown) swPan = false;
		else {
			var z:Float = Math.max(0.01, o.cam.zoom);
			o.cx -= (ptX - swPx) / z;
			o.cy -= (ptY - swPy) / z;
			swPx = ptX;
			swPy = ptY;
			swFit(o);
		}
	}
}

function swCfgGet():Dynamic {
	var d:Dynamic = null;
	try d = FlxG.save.data.swCfg catch (ex:Dynamic) {}
	return d;
}

// guarda posicion, tamano, modo y si estaba abierta (se recuerda entre sesiones)
function swSaveCfg(open:Bool) {
	try {
		var o:Dynamic = sw;
		var c:Dynamic = null;
		if (o != null) c = {x: o.x, y: o.y, w: o.w, h: o.h, zm: o.zm, mode: o.mode, hud: o.hudOn, open: open};
		else if (swLast != null) c = {x: swLast.x, y: swLast.y, w: swLast.w, h: swLast.h, zm: swLast.zm, mode: swLast.mode, hud: swLast.hud, open: open};
		if (c == null) return;
		FlxG.save.data.swCfg = c;
		FlxG.save.flush();
	} catch (ex:Dynamic) {}
}

// al entrar al editor: si la vista estaba abierta la ultima vez, se abre sola
function swBoot() {
	if (swBooted || !built || loading) return;
	swBooted = true;
	var d:Dynamic = swCfgGet();
	var wasOpen:Bool = false;
	try wasOpen = d != null && d.open == true catch (ex:Dynamic) {}
	if (wasOpen) new FlxTimer().start(0.8, function(_) { if (sw == null) toggleStageWin(); });
}

// ---------- camara HUD, barras negras y capas de oscuridad ----------
function swBuildFx(o:Dynamic) {
	// ANTES la camara HUD medía 1280x720 y se dibujaba centrada en la ventana: todo lo que quedaba fuera del
	// cuadro 16:9 (barras negras de 3840 px, fondos de scripts, sprites grandes) se veia SOBRE el Charter.
	// Ahora mide lo mismo que la ventana (se recorta sola) y su scroll/zoom la muestran como un 1280x720 escalado.
	var hc:Dynamic = null;
	if (SW_HUD_CLIP) hc = new FlxCamera(Std.int(o.x), Std.int(o.y + WT), Std.int(o.w), Std.int(o.h - WT));
	else hc = new FlxCamera(0, 0, FlxG.width, FlxG.height);
	hc.bgColor = 0x00000000;
	FlxG.cameras.add(hc, false);
	o.hud = hc;
	// Tween Blackness: 0 blackBehind, 1 whiteBehind (entre el stage y los personajes), 2 blackInfront, 3 whiteInfront
	var pose:Dynamic = null;
	try { pose = o.st.characterPoses["girlfriend"]; if (pose == null) pose = o.st.characterPoses["boyfriend"]; } catch (ex:Dynamic) {}
	var idx:Int = pose != null ? members.indexOf(pose) : -1;
	for (i in 0...4) {
		var sp = new FlxSprite(0, 0).makeSolid(1, 1, (i % 2 == 0) ? 0xFF000000 : 0xFFFFFFFF);
		sp.cameras = [o.cam];
		sp.moves = false;
		sp.alpha = 0;
		sp.visible = false;
		if (i < 2 && idx >= 0) { insert(idx, sp); idx++; }
		else add(sp);
		o.objs.push(sp);
		o.ov.push(sp);
	}
	try swBuildHud(o) catch (ex:Dynamic) { lastErr = "HUD: " + Std.string(ex); }
	// barras de la HUD: [0] arriba / [1] abajo de Black Bars, [2] arriba / [3] abajo de Cinematics
	for (i in 0...4) {
		var b = new FlxSprite(0, 0).makeSolid(1, 1, 0xFF000000);
		b.cameras = [hc];
		b.moves = false;
		b.visible = false;
		b.scale.set(3840, 1080);
		add(b);
		o.hobjs.push(b);
		o.bars2.push(b);
	}
}

function swColor(v:Dynamic, def:Int):Int {
	if (v == null) return def;
	try {
		if (Std.isOfType(v, String)) {
			var t:String = StringTools.replace(StringTools.replace(Std.string(v), "#", ""), "0x", "");
			var n:Dynamic = Std.parseInt("0x" + t);
			if (n == null) return def;
			return Std.int(n) & 0xFFFFFF;
		}
		return Std.int(v) & 0xFFFFFF;
	} catch (ex:Dynamic) {}
	return def;
}

// valor de un canal con tween ([t, tipo, objetivo, _, multiplicativo, tween, duracion, ease, direccion, fn]) en el tiempo pos
function swScalar(list:Array<Dynamic>, pos:Float, init:Float):Float {
	var cur:Float = init;
	var n:Int = list.length;
	for (i in 0...n) {
		var e:Dynamic = list[i];
		if (e[0] > pos + 1) break;
		var tgt:Float = e[2];
		if (e[4] == true) tgt = tgt * cur;
		var nxt:Dynamic = (i + 1 < n) ? list[i + 1] : null;
		var isLast:Bool = nxt == null || nxt[0] > pos + 1;
		if (e[5] == true && e[6] > 0 && isLast && pos < e[0] + e[6]) cur = cur + (tgt - cur) * swEase(e, (pos - e[0]) / e[6]);
		else cur = tgt;
	}
	return cur;
}

// LightShader: si el shader "lightShader" existe en el mod, se aplica a la camara de la vista
function swLight(o:Dynamic, pos:Float) {
	var act:Bool = false;
	var dim:Float = 0;
	var fl:Int = 0;
	var n:Int = fxLS.length;
	for (i in 0...n) {
		var e:Dynamic = fxLS[i];
		if (e[0] > pos + 1) break;
		fl = e[4];
		var nxt:Dynamic = (i + 1 < n) ? fxLS[i + 1] : null;
		var isLast:Bool = nxt == null || nxt[0] > pos + 1;
		if (e[5] == true && e[6] > 0) {
			if (!isLast) { act = true; dim = e[3]; }
			else if (pos < e[0] + e[6]) { act = true; dim = e[2] + (e[3] - e[2]) * swEase(e, (pos - e[0]) / e[6]); }
			else { act = false; dim = e[3]; }
		} else { act = true; dim = e[3]; }
	}
	if (fxLS.length == 0) return;
	if (o.lsSh == null && !o.lsTried) {
		o.lsTried = true;
		try {
			var cls:Dynamic = Type.resolveClass("funkin.backend.shaders.CustomShader");
			if (cls != null) o.lsSh = Type.createInstance(cls, ["lightShader"]);
		} catch (ex:Dynamic) { lastErr = "lightShader: " + Std.string(ex); }
	}
	if (o.lsSh == null) return;
	var want:Int = act ? fl : 0;
	if (want != o.lsOn) {
		try {
			if ((o.lsOn & 1) != 0 && (want & 1) == 0) o.cam.removeShader(o.lsSh);
			if ((o.lsOn & 2) != 0 && (want & 2) == 0) o.hud.removeShader(o.lsSh);
			if ((want & 1) != 0 && (o.lsOn & 1) == 0) o.cam.addShader(o.lsSh);
			if ((want & 2) != 0 && (o.lsOn & 2) == 0) o.hud.addShader(o.lsSh);
		} catch (ex:Dynamic) { lastErr = "lightShader cam: " + Std.string(ex); }
		o.lsOn = want;
	}
	if (act) { try o.lsSh.dim = dim catch (ex:Dynamic) {} }
}

// grupo de un personaje para Bad Apple: 0 boyfriend, 1 oponente, 2 girlfriend
function swGrp(e:Dynamic):Int {
	var pn:String = "";
	try pn = slotName(e.w.i) catch (ex:Dynamic) {}
	if (pn == "girlfriend") return 2;
	return e.w.pl ? 0 : 1;
}

function swBaApply(o:Dynamic, gi:Int, bl:Float, col:Int) {
	var r:Float = (col >> 16) & 0xFF;
	var g:Float = (col >> 8) & 0xFF;
	var b:Float = col & 0xFF;
	var m:Float = 1 - bl;
	if (gi == 3) {
		for (sp in o.bgs) { try sp.setColorTransform(m, m, m, 1, r * bl, g * bl, b * bl, 0) catch (ex:Dynamic) {} }
		return;
	}
	for (e in o.pcs) {
		if (e.chs != null && swGrp(e) == gi) { for (c in e.chs) { try c.setColorTransform(m, m, m, 1, r * bl, g * bl, b * bl, 0) catch (ex:Dynamic) {} } }
	}
}

// Bad Apple Event If It Was Good: siluetas de color en personajes y fondo
function swBadApple(o:Dynamic, pos:Float) {
	if (fxBA.length == 0) return;
	var bl:Array<Float> = [0, 0, 0, 0];
	var col:Array<Int> = [0xFFFFFF, 0xFFFFFF, 0xFFFFFF, 0xFFFFFF];
	var n:Int = fxBA.length;
	for (i in 0...n) {
		var e:Dynamic = fxBA[i];
		if (e[0] > pos + 1) break;
		var nxt:Dynamic = (i + 1 < n) ? fxBA[i + 1] : null;
		var isLast:Bool = nxt == null || nxt[0] > pos + 1;
		var moving:Bool = isLast && e[6] > 0 && pos < e[0] + e[6];
		var k:Float = moving ? swEase(e, (pos - e[0]) / e[6]) : 1;
		for (gi in 0...4) {
			var tgt:Float = 0;
			if (e[2] != true) {
				if (e[4][gi] == true) continue;      // "ignorar" de ese grupo
				tgt = 1;
				col[gi] = e[3][gi];
			}
			bl[gi] = bl[gi] + (tgt - bl[gi]) * k;
		}
	}
	for (gi in 0...4) {
		if (Math.abs(bl[gi] - o.baLast[gi]) > 0.002) {
			o.baLast[gi] = bl[gi];
			swBaApply(o, gi, bl[gi], col[gi]);
		}
	}
}

// aplica todos los efectos de la HUD y las capas segun la posicion de la cancion
function swFxApply(o:Dynamic, pos:Float) {
	var hs:Array<Float> = [swScalar(fxBB, pos, 0), swScalar(fxCI, pos, 0)];
	for (i in 0...2) {
		var h:Float = hs[i];
		var top:Dynamic = o.bars2[i * 2];
		var bot:Dynamic = o.bars2[i * 2 + 1];
		var on:Bool = h > 0.5;
		top.visible = on;
		bot.visible = on;
		if (on) {
			top.scale.set(FlxG.width + 4, h);
			bot.scale.set(FlxG.width + 4, h);
			top.setPosition(FlxG.width / 2 - 0.5, h / 2 - 0.5);
			bot.setPosition(FlxG.width / 2 - 0.5, FlxG.height - h / 2 - 0.5);
		}
	}
	o.angG = swScalar(fxAG, pos, 0);
	o.angH = swScalar(fxAH, pos, 0);
	var z:Float = Math.max(0.02, o.cam.zoom);
	var vw:Float = o.w / z;
	var vh:Float = (o.h - WT) / z;
	var vx:Float = o.cam.scroll.x + o.w / 2;
	var vy:Float = o.cam.scroll.y + (o.h - WT) / 2;
	for (i in 0...4) {
		var a:Float = fxT[i].length > 0 ? swScalar(fxT[i], pos, 0) : 0;
		var sp:Dynamic = o.ov[i];
		sp.alpha = Math.max(0, Math.min(1, a));
		sp.visible = a > 0.003;
		if (sp.visible) {
			sp.scale.set(vw * 1.6 + 20, vh * 1.6 + 20);
			sp.setPosition(vx - 0.5, vy - 0.5);
		}
	}
	swLight(o, pos);
	swBadApple(o, pos);
}

// ---------- script del stage (data/stages/<stage>.hx) ----------
// =====================================================================
//  LECTURA GENERICA DE EVENTOS (funciona con cualquier mod)
//  Cada evento se clasifica en este orden:
//    1) tus alias:  SW_ALIASES (abajo) y el archivo opcional  data/stageview_events.txt
//    2) por el NOMBRE (sin importar mayusculas, espacios, guiones bajos ni idioma ingles/variantes comunes)
//    3) por los PARAMETROS del evento (nombres y valores por defecto)
//  Los parametros se buscan por lo que significan (tween, ease, duracion, camara...), no solo por su posicion.
//
//  Tipos que entiende (para alias):
//    cammove  campos  camzoom  camaddzoom  cambop  cammodulo  camflash  camfade
//    blackbars  cinematics  camangle  camoffset  defzoom  blackness  light  badapple   ignore (no hacer nada)
//
//  Ejemplo de data/stageview_events.txt (una linea por evento, "nombre = tipo"):
//      cinematic bars = blackbars
//      cam rotate = camangle
//      mi evento raro = ignore
// =====================================================================
var SW_ALIASES:Array<Dynamic> = [
	// ["nombre del evento en tu mod", "tipo"],
];
var swAliasList:Array<Dynamic> = [];
var swEvList:Array<Dynamic> = [];
var stgEvs:Array<Dynamic> = [];        // cambios de stage: [tiempo ms, nombre]      // todos los eventos del chart: {t, name, params, kind}
var swAliasLoaded:Bool = false;

function swKey(s:String):String {
	var l:String = s.toLowerCase();
	var o:String = "";
	for (i in 0...l.length) {
		var c:Int = l.charCodeAt(i);
		if ((c >= 97 && c <= 122) || (c >= 48 && c <= 57)) o += l.charAt(i);
	}
	return o;
}

function swHas(k:String, words:Array<String>):Bool {
	for (w in words) { if (k.indexOf(w) >= 0) return true; }
	return false;
}

function swLoadAliases() {
	if (swAliasLoaded) return;
	swAliasLoaded = true;
	var txt:String = "";
	try {
		var p:String = Paths.file("data/stageview_events.txt");
		if (p != null && Assets.exists(p)) txt = Assets.getText(p);
	} catch (ex:Dynamic) {}
	if (txt == "") {
		try {
			var fs:Dynamic = Type.resolveClass("sys.io.File");
			var fe:Dynamic = Type.resolveClass("sys.FileSystem");
			var path:String = Paths.getAssetsRoot() + "/data/stageview_events.txt";
			if (fs != null && Reflect.callMethod(fe, Reflect.field(fe, "exists"), [path]) == true) txt = Reflect.callMethod(fs, Reflect.field(fs, "getContent"), [path]);
		} catch (ex:Dynamic) {}
	}
	if (txt == "") return;
	for (ln in txt.split("\n")) {
		var l:String = StringTools.trim(ln);
		if (l == "" || l.indexOf("//") == 0 || l.indexOf("#") == 0) continue;
		var eq:Int = l.lastIndexOf("=");
		if (eq <= 0) continue;
		swAliasList.push([swKey(l.substr(0, eq)), StringTools.trim(l.substr(eq + 1)).toLowerCase()]);
	}
}

// clasificacion por nombre
function swBuiltinKind(k:String):String {
	if (swHas(k, ["changestage", "stagechange", "switchstage", "setstage", "loadstage"])) return "changestage";
	if (k.indexOf("badapple") >= 0) return "badapple";
	if (k.indexOf("lightshader") >= 0) return "light";
	if (k.indexOf("blackness") >= 0 || k.indexOf("whiteness") >= 0) return "blackness";
	if (k == "cinematics" || k == "cinematic" || k == "cinematicmode") return "cinematics";
	if (swHas(k, ["letterbox", "cinematicbar", "cinemabar", "blackbar", "widescreenbar", "borderbar", "screenbar"]) || (k.indexOf("bars") >= 0 && swHas(k, ["black", "cinema", "wide", "border"]))) return "blackbars";
	if (swHas(k, ["defaultcamzoom", "defaultcamerazoom", "defaultzoom", "camdefaultzoom", "cameradefaultzoom"])) return "defzoom";
	if (k.indexOf("char") >= 0 && swHas(k, ["change", "swap", "switch", "transform", "morph"])) return "changechar";
	var cam:Bool = k.indexOf("cam") >= 0 || k.indexOf("screen") >= 0;
	if (swHas(k, ["angle", "rotat", "tilt"]) && (cam || k.indexOf("angle") >= 0)) return "camangle";
	if (cam && k.indexOf("offset") >= 0) return "camoffset";
	if (swHas(k, ["modulo", "beatzoom", "zoombeat", "zoominterval"])) return "cammodulo";
	if ((k.indexOf("addcam") >= 0 && k.indexOf("zoom") >= 0) || k == "addzoom" || k == "camzoomadd") return "camaddzoom";
	if (cam && swHas(k, ["bop", "bump"])) return "cambop";
	if (cam && k.indexOf("zoom") >= 0) return "camzoom";
	if (k.indexOf("cameraspeed") >= 0 || k == "camspeed" || k == "camerafollowspeed") return "camspeed";
	if (k.indexOf("flash") >= 0) return "camflash";
	if (k.indexOf("fade") >= 0 && cam) return "camfade";
	if (cam && swHas(k, ["movement", "move", "focus", "target", "follow", "look", "pan"])) return "cammove";
	if (cam && swHas(k, ["position", "pos", "coord"])) return "campos";
	return "";
}

function swEvKind(nm:String):String {
	var key:String = swKey(nm);
	for (a in SW_ALIASES) { if (swKey(Std.string(a[0])) == key) return Std.string(a[1]).toLowerCase(); }
	swLoadAliases();
	for (a in swAliasList) { if (a[0] == key) return a[1]; }
	return swBuiltinKind(key);
}

// si el nombre no dice nada, se mira que parametros tiene
function swKindByParams(ps:Dynamic):String {
	if (ps == null) return "";
	var hasCam:Bool = false;
	var hasAngle:Bool = false;
	for (k in 0...ps.length) {
		if (ps[k] == null) continue;
		var n:String = "";
		try n = swKey(Std.string(ps[k].name)) catch (ex:Dynamic) {}
		var d:String = "";
		try d = Std.string(ps[k].defValue).toLowerCase() catch (ex:Dynamic) {}
		if (d == "camgame" || d == "camhud") hasCam = true;
		if (swHas(n, ["angle", "rotation", "degrees"])) hasAngle = true;
	}
	if (hasAngle && hasCam) return "camangle";
	return "";
}

// que significa cada parametro (segun su nombre / valor por defecto), -1 si no aparece
function swRoles(ev:Dynamic, ps:Dynamic):Dynamic {
	var r:Dynamic = {tw: -1, ease: -1, dir: -1, dur: -1, durSec: false, cam: -1};
	if (ps == null) return r;
	var eases:Array<String> = ["linear", "back", "bounce", "circ", "cube", "elastic", "expo", "quad", "quart", "quint", "sine", "smoothstep", "smootherstep", "classic"];
	for (k in 0...ps.length) {
		if (ps[k] == null) continue;
		var nk:String = "";
		try nk = Std.string(ps[k].name).toLowerCase() catch (ex:Dynamic) {}
		var ty:String = "";
		try ty = Std.string(ps[k].type) catch (ex:Dynamic) {}
		var dv:Dynamic = null;
		try dv = ps[k].defValue catch (ex:Dynamic) {}
		var v:String = dv == null ? "" : Std.string(dv).toLowerCase();
		if (ty == "TBool") {
			if (r.tw < 0 && nk.indexOf("tween") >= 0) r.tw = k;
			continue;
		}
		if (ty.indexOf("TFloat") == 0 || ty.indexOf("TInt") == 0) {
			if (r.dur < 0 && swHas(nk, ["duration", "steps", "second", "time", "speed", "length"])) {
				r.dur = k;
				r.durSec = nk.indexOf("second") >= 0 && nk.indexOf("step") < 0;
			}
			continue;
		}
		if (r.cam < 0 && (v == "camgame" || v == "camhud" || v == "camother")) { r.cam = k; continue; }
		if (r.dir < 0 && (v == "in" || v == "out" || v == "inout")) { r.dir = k; continue; }
		if (r.ease < 0 && (eases.indexOf(v) >= 0 || nk.indexOf("ease") >= 0)) { r.ease = k; continue; }
	}
	return r;
}

function swNum(v:Dynamic, def:Float):Float {
	var n:Float = def;
	try { if (v != null) n = Std.parseFloat(Std.string(v)); } catch (ex:Dynamic) {}
	if (n != n) n = def;
	return n;
}

// indice de un parametro numerico cuyo nombre contenga alguna palabra (si no, el indice de referencia)
function swNumIdx(ps:Dynamic, words:Array<String>, ref:Int):Int {
	if (ps != null) {
		for (k in 0...ps.length) {
			if (ps[k] == null) continue;
			var ty:String = "";
			try ty = Std.string(ps[k].type) catch (ex:Dynamic) {}
			if (ty.indexOf("TFloat") != 0 && ty.indexOf("TInt") != 0) continue;
			var nk:String = "";
			try nk = swKey(Std.string(ps[k].name)) catch (ex:Dynamic) {}
			if (swHas(nk, words)) return k;
		}
	}
	return ref;
}

// tween, duracion (ms), ease y direccion de un evento
function swTw(ev:Dynamic, ps:Dynamic, R:Dynamic, rTw:Int, rEase:Int, rDir:Int, rDur:Int, defDur:Float):Array<Dynamic> {
	var itw:Int = R.tw >= 0 ? R.tw : rTw;
	var tween:Bool = itw >= 0 ? pv(ev, ps, itw) != false : true;
	var idu:Int = R.dur >= 0 ? R.dur : rDur;
	var dv:Float = swNum(pv(ev, ps, idu), defDur);
	var ms:Float = (R.dur >= 0 && R.durSec == true) ? dv * 1000 : stepMs(dv, defDur);
	var ie:Int = R.ease >= 0 ? R.ease : rEase;
	var id:Int = R.dir >= 0 ? R.dir : rDir;
	var en:String = Std.string(pv(ev, ps, ie));
	var dn:String = Std.string(pv(ev, ps, id));
	if (en == "null" || en == "") en = "linear";
	if (dn == "null" || dn == "") dn = "InOut";
	return [tween, ms, en, dn];
}

function swEvReset() {
	swEvList = [];
	stgEvs = [];
	camEvs = [];
	shotEvs = [];
	fxBB = [];
	fxCI = [];
	fxAG = [];
	fxAH = [];
	fxT = [[], [], [], []];
	fxLS = [];
	fxBA = [];
}

function swEvFinish(cmp:Dynamic) {
	stgEvs.sort(function(a:Dynamic, b:Dynamic):Int { return a[0] < b[0] ? -1 : (a[0] > b[0] ? 1 : 0); });
	swEvList.sort(function(a:Dynamic, b:Dynamic):Int { return a.t < b.t ? -1 : (a.t > b.t ? 1 : 0); });
	camEvs.sort(cmp);
	shotEvs.sort(cmp);
	fxBB.sort(cmp);
	fxCI.sort(cmp);
	fxAG.sort(cmp);
	fxAH.sort(cmp);
	fxLS.sort(cmp);
	fxBA.sort(cmp);
	for (q in fxT) q.sort(cmp);
}

// guarda un evento (con todos sus parametros, usando los valores por defecto donde falten) para los scripts de eventos
function swEvRecord(t:Float, ev:Dynamic, ps:Dynamic) {
	var name:String = "";
	try name = Std.string(ev.name) catch (ex:Dynamic) { return; }
	var n:Int = 0;
	try n = ev.params.length catch (ex:Dynamic) {}
	var m:Int = 0;
	try { if (ps != null) m = ps.length; } catch (ex:Dynamic) {}
	var out:Array<Dynamic> = [];
	for (k in 0...Std.int(Math.max(n, m))) {
		var v:Dynamic = null;
		try v = pv(ev, ps, k) catch (ex:Dynamic) {}
		out.push(v);
	}
	swEvList.push({t: t, name: name, params: out, kind: swEvKind(name)});
}

function swEvCount():Int {
	return camEvs.length + shotEvs.length + fxBB.length + fxCI.length + fxAG.length + fxAH.length + fxLS.length + fxBA.length + fxT[0].length + fxT[1].length + fxT[2].length + fxT[3].length;
}

// Clasifica y guarda un evento. Devuelve true si lo uso (entonces el Charter no lo trata como animacion).
// Entrada guardada: [t, tipo, a, b, c, tween, duracion ms, ease, direccion, funcion]
function swParseEv(ev:Dynamic, ps:Dynamic, t:Float, nm:String):Bool {
	var kind:String = swEvKind(nm);
	if (kind == "") kind = swKindByParams(ps);
	if (kind == "" || kind == "changechar") return false;
	if (kind == "ignore") return true;
	var R:Dynamic = swRoles(ev, ps);

	if (kind == "blackbars") {
		var bv:Float = swNum(pv(ev, ps, swNumIdx(ps, ["height", "amount", "size", "thick", "distance"], 0)), 100);
		if (bv > 0 && bv <= 1) bv = bv * (FlxG.height / 2);   // 0..1 = fraccion de la pantalla (Cinematic Bars)
		var tw:Array<Dynamic> = swTw(ev, ps, R, 1, 2, 3, 4, 1);
		fxBB.push([t, "bb", bv, 0, false, tw[0], tw[1], tw[2], tw[3], null]);
		return true;
	}
	if (kind == "cinematics") {
		var cs:Float = swNum(pv(ev, ps, swNumIdx(ps, ["speed", "second", "duration", "time"], 0)), 0);
		var cd:Float = swNum(pv(ev, ps, swNumIdx(ps, ["distance", "amount", "height", "size"], 1)), 0);
		if (cd > 0 && cs <= 0) return true;
		fxCI.push([t, "ci", cd > 0 ? cd : 0, 0, false, true, cs * 1000, cd > 0 ? "quad" : "sine", "InOut", null]);
		return true;
	}
	if (kind == "camangle") {
		var av:Float = swNum(pv(ev, ps, swNumIdx(ps, ["angle", "rotat", "degree"], 1)), 0);
		var camv:String = Std.string(pv(ev, ps, R.cam >= 0 ? R.cam : 2));
		var hud:Bool = camv == "camHUD";
		var tw2:Array<Dynamic> = swTw(ev, ps, R, 0, 4, 5, 3, 4);
		var ae:Array<Dynamic> = [t, hud ? "ah" : "ag", av, 0, pv(ev, ps, 7) == true, tw2[0], tw2[1], tw2[2], tw2[3], null];
		if (hud) fxAH.push(ae);
		else fxAG.push(ae);
		return true;
	}
	if (kind == "camoffset") {
		var oi:Int = strumOf(ev, ps, -1);
		if (oi < 0) oi = strumOf(ev, ps, 0);
		var ox:Float = swNum(pv(ev, ps, swNumIdx(ps, ["xoff", "offsetx", "xpos"], 1)), 0);
		var oy:Float = swNum(pv(ev, ps, swNumIdx(ps, ["yoff", "offsety", "ypos"], 2)), 0);
		if (oi >= 0) camEvs.push([t, "o", oi, ox, oy, pv(ev, ps, 3) == true, 0, "", "", null]);
		return true;
	}
	if (kind == "defzoom") {
		if (Std.string(pv(ev, ps, R.cam >= 0 ? R.cam : 1)) == "camHUD") return true;   // zoom base de la HUD: no cambia la camara del juego
		var zv:Float = swNum(pv(ev, ps, swNumIdx(ps, ["zoom"], 0)), 0);
		if (zv > 0.01) camEvs.push([t, "d", zv, pv(ev, ps, 1) == true, false, false, 0, "", "", null]);
		return true;
	}
	if (kind == "blackness") {
		var wi:Int = ["blackBehind", "whiteBehind", "blackInfront", "whiteInfront"].indexOf(Std.string(pv(ev, ps, 0)));
		var ta:Float = swNum(pv(ev, ps, swNumIdx(ps, ["alpha", "opacity", "value"], 1)), -1);
		var tw3:Array<Dynamic> = swTw(ev, ps, R, 2, 3, 4, 5, 1);
		if (wi >= 0 && ta >= 0) fxT[wi].push([t, "t", ta, 0, false, tw3[0], tw3[1], tw3[2], tw3[3], null]);
		return true;
	}
	if (kind == "light") {
		var fl:Int = 0;
		for (lc in [Std.string(pv(ev, ps, 2)), Std.string(pv(ev, ps, 3))]) {
			if (lc == "camGame") fl = fl | 1;
			if (lc == "camHUD") fl = fl | 2;
		}
		var tw4:Array<Dynamic> = swTw(ev, ps, R, 4, 5, 6, 7, 1);
		fxLS.push([t, "ls", swNum(pv(ev, ps, 0), 0.5), swNum(pv(ev, ps, 1), 1), fl, tw4[0], tw4[1], tw4[2], tw4[3], null]);
		return true;
	}
	if (kind == "badapple") {
		var btm:Float = swNum(pv(ev, ps, 0), 1);
		if (btm <= 0) btm = 0.00001;
		var bcols:Array<Int> = [swColor(pv(ev, ps, 2), 0xFFFFFF), swColor(pv(ev, ps, 3), 0xFFFFFF), swColor(pv(ev, ps, 4), 0xFFFFFF), swColor(pv(ev, ps, 5), 0x000000)];
		var bign:Array<Bool> = [pv(ev, ps, 13) == true, pv(ev, ps, 12) == true, pv(ev, ps, 14) == true, pv(ev, ps, 16) == true];
		fxBA.push([t, "ba", pv(ev, ps, 1) == true, bcols, bign, true, btm * 1000, Std.string(pv(ev, ps, 10)), Std.string(pv(ev, ps, 11)), null]);
		return true;
	}

	// ---- camara estandar ----
	if (kind == "cammove") {
		var ct:Int = strumOf(ev, ps, -1);
		if (ct < 0) ct = strumOf(ev, ps, 0);
		if (ct < 0) {
			// estilo Psych: dos valores x, y
			var px:Float = swNum(pv(ev, ps, 0), -99999);
			var py:Float = swNum(pv(ev, ps, 1), -99999);
			if (px > -99999 && py > -99999) camEvs.push([t, "p", px, py, false, false, 0, "linear", "InOut", null]);
			return true;
		}
		var twm:Array<Dynamic> = swTw(ev, ps, R, 1, 3, 4, 2, 4);
		camEvs.push([t, "m", ct, swNum(pv(ev, ps, 5), 0), swNum(pv(ev, ps, 6), 0), twm[0], twm[1], twm[2], twm[3], null]);
		return true;
	}
	if (kind == "campos") {
		var twp:Array<Dynamic> = swTw(ev, ps, R, 2, 4, 5, 3, 4);
		camEvs.push([t, "p", swNum(pv(ev, ps, 0), 0), swNum(pv(ev, ps, 1), 0), pv(ev, ps, 6) == true, twp[0], twp[1], twp[2], twp[3], null]);
		return true;
	}
	if (kind == "camzoom") {
		var zc:String = Std.string(pv(ev, ps, R.cam >= 0 ? R.cam : 2));
		if (zc == "camHUD") return true;
		var zz:Float = swNum(pv(ev, ps, 1), -1);
		if (zz < 0) return true;
		var twz:Array<Dynamic> = swTw(ev, ps, R, 0, 4, 5, 3, 4);
		camEvs.push([t, "z", zz, Std.string(pv(ev, ps, 6)) == "direct", pv(ev, ps, 7) == true, twz[0], twz[1], twz[2], twz[3], null]);
		return true;
	}
	if (kind == "cammodulo") {
		var mev:Dynamic = pv(ev, ps, 2);
		camEvs.push([t, "b", swNum(pv(ev, ps, 0), 4), swNum(pv(ev, ps, 1), 1), mev == null ? "BEAT" : Std.string(mev), false, swNum(pv(ev, ps, 3), 0), "", "", null]);
		return true;
	}
	if (kind == "changestage") {
		var sg:String = Std.string(pv(ev, ps, 0));
		if (sg != "" && sg != "null") stgEvs.push([t, sg]);
		return true;
	}
	if (kind == "camspeed") {
		camEvs.push([t, "s", swNum(pv(ev, ps, 0), SW_FOLLOW_LERP), 0, false, false, 0, "", "", null]);
		return true;
	}
	if (kind == "cambop") {
		shotEvs.push([t, "B", swNum(pv(ev, ps, 0), 1)]);
		return true;
	}
	if (kind == "camaddzoom") {
		if (Std.string(pv(ev, ps, 1)) == "camHUD") return true;
		shotEvs.push([t, "a", swNum(pv(ev, ps, 0), 0.015)]);
		return true;
	}
	if (kind == "camflash" || kind == "camfade") {
		var fc:Int = 0xFFFFFFFF;
		try { var cvv:Dynamic = pv(ev, ps, 1); fc = Std.isOfType(cvv, String) ? FlxColor.fromString(cvv) : Std.int(cvv); } catch (ex:Dynamic) {}
		shotEvs.push([t, "f", kind == "camfade" || pv(ev, ps, 0) == true, fc, stepMs(pv(ev, ps, 2), 4) / 1000, Std.string(pv(ev, ps, 3))]);
		return true;
	}
	return false;
}

var SW_HUD:Bool = true;             // false = nunca construir el HUD del gameplay
var FONT_NONE:String = null;
// =====================================================================
//  HUD DEL GAMEPLAY dentro de la vista: barra de vida, iconos y textos de score (sin strumlines ni notas).
//  Boton "H" de la barra de titulo = mostrar / ocultar. Los scripts del stage y de la cancion pueden
//  moverlos (healthBar, healthBarBG, iconP1, iconP2, scoreTxt, missesTxt, accuracyTxt).
// =====================================================================
var SW_HUD_DOWNSCROLL:Int = -1;     // -1 = como tus Opciones, 0 = arriba, 1 = abajo (solo lo ven los scripts)
var SW_HUD_TEXTS:Bool = true;

function swDownscroll():Bool {
	if (SW_HUD_DOWNSCROLL >= 0) return SW_HUD_DOWNSCROLL == 1;
	try return Options.downscroll == true catch (ex:Dynamic) {}
	return false;
}

function swHudSprite(o:Dynamic, x:Float, y:Float):Dynamic {
	var s = new FlxSprite(x, y);
	s.cameras = [o.hud];
	s.moves = false;
	s.scrollFactor.set(0, 0);
	return s;
}

function swHudSolid(o:Dynamic, x:Float, y:Float, w:Float, h:Float, c:Int):Dynamic {
	var s = swHudSprite(o, x, y).makeSolid(1, 1, c);
	s.scale.set(w, h);
	s.updateHitbox();
	s.setPosition(x, y);
	add(s);
	o.hobjs.push(s);
	o.hs.push(s);
	return s;
}

function swHudText(o:Dynamic, x:Float, y:Float, w:Float, txt:String, size:Int, al:String):Dynamic {
	var t:Dynamic = null;
	try {
		t = new UIText(x, y, Std.int(w), txt, size);
		t.alignment = al;
	} catch (ex:Dynamic) { t = null; }
	if (t == null) { t = new FlxText(x, y, w, txt, size); t.setFormat(FONT_NONE, size, 0xFFFFFFFF, al); }
	t.cameras = [o.hud];
	t.scrollFactor.set(0, 0);
	add(t);
	o.hobjs.push(t);
	o.hs.push(t);
	return t;
}

function swBuildHud(o:Dynamic) {
	if (!SW_HUD) return;
	// "healthBar" para los scripts: se comporta como la barra de PlayState (createFilledBar, alpha...) y se dibuja con 2 rectangulos
	var fb:Dynamic = {alpha: 1.0, visible: true, left: 0xFFFF0000, right: 0xFF66FF33, custom: false, percent: 50.0, value: 1.0, x: 0.0, y: 0.0, width: 600.0, height: 18.0, cameras: []};
	fb.createFilledBar = function(l:Dynamic, r:Dynamic, ?b:Dynamic, ?c:Dynamic) { fb.left = Std.int(l); fb.right = Std.int(r); fb.custom = true; };
	fb.updateBar = function() {};
	fb.setRange = function(a:Dynamic, b:Dynamic) {};
	fb.updateHitbox = function() {};
	fb.updateValueFromParent = function() {};
	o.hbF = fb;
	var hbBg:Dynamic = swHudSprite(o, 0, FlxG.height * 0.9);
	var okBar:Bool = true;
	try hbBg.loadGraphic(Paths.image("game/healthBar")) catch (ex:Dynamic) { okBar = false; }
	if (!okBar) return;
	hbBg.x = (FlxG.width - hbBg.width) / 2;
	fb.x = hbBg.x + 4;
	fb.y = hbBg.y + 4;
	fb.width = hbBg.width - 8;
	fb.height = hbBg.height - 8;
	var fl:Dynamic = swHudSolid(o, hbBg.x + 4, hbBg.y + 4, hbBg.width - 8, hbBg.height - 8, 0xFFFF0000);
	var fr:Dynamic = swHudSolid(o, hbBg.x + 4 + (hbBg.width - 8) / 2, hbBg.y + 4, (hbBg.width - 8) / 2, hbBg.height - 8, 0xFF66FF33);
	add(hbBg);
	o.hobjs.push(hbBg);
	o.hs.push(hbBg);
	o.hbBg = hbBg;
	o.hfl = fl;
	o.hfr = fr;
	var hcls:Dynamic = Type.resolveClass("funkin.game.HealthIcon");
	if (hcls != null) {
		for (k in 0...2) {
			try {
				var ic:Dynamic = Type.createInstance(hcls, ["face", k == 1]);   // k 0 = oponente, k 1 = jugador
				ic.cameras = [o.hud];
				ic.moves = false;
				ic.scrollFactor.set(0, 0);
				ic.y = hbBg.y + 4 - ic.height / 2;
				add(ic);
				o.hobjs.push(ic);
				o.hs.push(ic);
				o.ic.push(ic);
			} catch (ex:Dynamic) { lastErr = "icono: " + Std.string(ex); }
		}
	}
	if (SW_HUD_TEXTS) {
		var tw:Float = hbBg.width - 100;
		o.htxt = [
			swHudText(o, hbBg.x + 50, hbBg.y + 30, tw, "Accuracy:-% (N/A)", 16, "left"),
			swHudText(o, hbBg.x + 50, hbBg.y + 30, tw, "Misses:0", 16, "center"),
			swHudText(o, hbBg.x + 50, hbBg.y + 30, tw, "Score:0", 16, "right")
		];
	}
	swHudPlace(o);
}

// posiciona los iconos sobre la barra segun la vida (50% = centro)
function swHudPlace(o:Dynamic) {
	if (o.hbBg == null || o.ic.length < 2) return;
	var percent:Float = 50;
	var off:Float = 26;
	try off = Flags.ICON_OFFSET catch (ex:Dynamic) {}
	var barW:Float = o.hbBg.width - 8;
	var center:Float = (o.hbBg.x + 4) + barW * (1 - percent / 100);
	o.ic[1].x = center - off;
	o.ic[0].x = center - (o.ic[0].width - off);
}

function swHudShow(o:Dynamic, on:Bool) {
	for (s in o.hs) { try s.visible = on catch (ex:Dynamic) {} }
}

// iconos y colores de la barra segun los personajes que hay ahora en la vista
function swHudChars(o:Dynamic) {
	if (o.ic.length < 2) return;
	var names:Array<String> = ["", ""];
	var cols:Array<Dynamic> = [null, null];
	var got:Array<Bool> = [false, false];
	for (e in o.pcs) {
		if (e.ch == null) continue;
		var g:Int = swGrp(e);
		var k:Int = g == 0 ? 1 : (g == 1 ? 0 : -1);   // 1 jugador, 0 oponente
		if (k < 0 || got[k]) continue;
		got[k] = true;
		try names[k] = Std.string(e.ch.getIcon()) catch (ex:Dynamic) {}
		try cols[k] = e.ch.iconColor catch (ex:Dynamic) {}
	}
	for (k in 0...2) {
		if (names[k] != "" && names[k] != o.icn[k]) {
			o.icn[k] = names[k];
			try { o.ic[k].setIcon(names[k]); o.ic[k].y = o.hbBg.y + 4 - o.ic[k].height / 2; } catch (ex:Dynamic) { lastErr = "icono " + names[k] + ": " + Std.string(ex); }
		}
	}
	// si un script ya llamo a createFilledBar, los colores son suyos
	if (o.hbF == null || o.hbF.custom != true) {
		try o.hbF.left = cols[0] != null ? Std.int(cols[0]) : 0xFFFF0000 catch (ex:Dynamic) {}
		try o.hbF.right = cols[1] != null ? Std.int(cols[1]) : 0xFF66FF33 catch (ex:Dynamic) {}
	}
	swHudPlace(o);
}

function swHudUpdate(o:Dynamic, pos:Float, pl:Bool, elapsed:Float) {
	if (!SW_HUD || o.hbBg == null) return;
	var fb:Dynamic = o.hbF;
	if (!o.hudOn) { if (o.hShown) { swHudShow(o, false); o.hShown = false; } return; }
	if (!o.hShown) { swHudShow(o, true); o.hShown = true; }
	if (o.first || frameN % 20 == 0) swHudChars(o);
	// la barra "healthBar" (objeto de los scripts) se refleja en los rectangulos
	if (fb != null && o.hfl != null) {
		o.hfl.alpha = fb.alpha;
		o.hfr.alpha = fb.alpha;
		var vis:Bool = fb.visible != false;
		o.hfl.visible = vis;
		o.hfr.visible = vis;
		o.hfl.color = fb.left;
		o.hfr.color = fb.right;
	}
	// iconos: rebote al beat
	var cb:Int = 0;
	try cb = Conductor.curBeat catch (ex:Dynamic) {}
	if (pl && cb != o.hBeat) { for (ic in o.ic) { try ic.scale.set(1.2, 1.2) catch (ex:Dynamic) {} } }
	o.hBeat = cb;
	var kk:Float = 1 - Math.pow(0.67, elapsed * 60);
	for (ic in o.ic) {
		try {
			var sc:Float = ic.scale.x + (1 - ic.scale.x) * kk;
			ic.scale.set(sc, sc);
		} catch (ex:Dynamic) {}
	}
}

// =====================================================================
//  SCRIPTS DEL STAGE Y DE LA CANCION dentro de la vista
//  Se ejecutan  data/stages/<stage>.hx  y todo  songs/<cancion>/scripts/*.hx  con un "PlayState de mentira":
//  strumLines (con characters), camHUD, camGame, healthBar, healthBarBG, iconP1, iconP2, scoreTxt, missesTxt,
//  accuracyTxt, boyfriend, dad, gf, comboGroup, health, FlxG, PlayState.instance, window...
//  Reciben create, postCreate, update, postUpdate, stepHit, beatHit y measureHit.
//  Tambien se ejecutan los scripts de los EVENTOS personalizados del chart (data/events/<evento>.hx) y todos los scripts
//  reciben onEvent(e) en el momento de cada evento (e.event.name, e.event.params, e.event.time). Los eventos que la vista
//  ya emula (camara, barras, angulo, zoom, etc.) no cargan su script para no aplicarse dos veces.
//  Al abrir la vista, o al avanzar la cancion, se llama a stepHit/beatHit de todos los pasos que faltan, asi el
//  estado coincide con la posicion. Si vuelves atras, la vista se recarga sola (despues de ~1 s sin moverte).
// =====================================================================
var SW_SONG_SCRIPTS:Bool = true;
var SW_NO_REPLAY:Array<String> = ["video", "vid", "sound", "audio", "music", "cutscene", "voice"];   // eventos cuyo nombre contenga esto no se repiten al saltar en la cancion      // false = solo el script del stage

function swSongScripts():Array<String> {
	var out:Array<String> = [];
	if (!SW_SONG_SCRIPTS) return out;
	var song:String = "";
	try song = Std.string(PlayState.SONG.meta.name) catch (ex:Dynamic) {}
	if (song == "" || song == "null") return out;
	try {
		var fe:Dynamic = Type.resolveClass("sys.FileSystem");
		var dir:String = Paths.getAssetsRoot() + "/songs/" + song + "/scripts";
		if (fe != null && Reflect.callMethod(fe, Reflect.field(fe, "exists"), [dir]) == true) {
			var arr:Array<String> = Reflect.callMethod(fe, Reflect.field(fe, "readDirectory"), [dir]);
			arr.sort(function(a:String, b:String):Int { return a.toLowerCase() < b.toLowerCase() ? -1 : 1; });
			for (f in arr) {
				var dot:Int = f.lastIndexOf(".");
				if (dot <= 0) continue;
				var ext:String = f.substr(dot + 1).toLowerCase();
				if (ext == "hx" || ext == "hscript" || ext == "hsc" || ext == "hxs") out.push("songs/" + song + "/scripts/" + f.substr(0, dot));
			}
		}
	} catch (ex:Dynamic) { lastErr = "carpeta de scripts: " + Std.string(ex); }
	return out;
}

// objeto de relleno para lo que no existe en la vista (alpha, x, y... para que los scripts no fallen)
// grupo "de mentira" que se puede recorrer con for (x in grupo)
function swGroupOf(arr:Array<Dynamic>):Dynamic {
	return {members: arr, length: arr.length, iterator: function() { return arr.iterator(); }};
}

function swDummy():Dynamic {
	return {alpha: 1.0, visible: true, x: 0.0, y: 0.0, width: 0.0, height: 0.0, angle: 0.0, cameras: [], members: [], add: function(a:Dynamic) { return a; }, remove: function(a:Dynamic) { return a; }};
}

// camaras que crea un script (HudCamera...): se meten en la ventana y se quitan al cerrar
function swAdoptCam(o:Dynamic, c:Dynamic) {
	if (c == null) return;
	try {
		o.xcams.push(c);
		FlxG.cameras.add(c, false);
		swPlaceHud(o, c);
		swFit(o);
		winUiToTop();
	} catch (ex:Dynamic) { lastErr = "camara del script: " + Std.string(ex); }
}

function swDropCam(o:Dynamic, c:Dynamic) {
	try { o.xcams.remove(c); FlxG.cameras.remove(c, true); } catch (ex:Dynamic) {}
}

// "FlxG" que ven los scripts: la camara es la de la vista (asi FlxG.camera.shake no mueve el Charter)
function swMakeFlxG(o:Dynamic):Dynamic {
	var g:Dynamic = {camera: o.cam, width: FlxG.width, height: FlxG.height, save: FlxG.save, sound: FlxG.sound, random: FlxG.random, keys: FlxG.keys, mouse: FlxG.mouse, touches: FlxG.touches, state: this, elapsed: 0.0, game: FlxG.game, stage: FlxG.stage, timeScale: 1.0, fullscreen: false};
	try { g.updateFramerate = FlxG.updateFramerate; g.drawFramerate = FlxG.drawFramerate; } catch (ex:Dynamic) {}
	g.cameras = {list: [o.cam, o.hud], bgColor: 0};
	g.cameras.add = function(c:Dynamic, ?d:Dynamic):Dynamic { swAdoptCam(o, c); return c; };
	g.cameras.remove = function(c:Dynamic, ?d:Dynamic) { swDropCam(o, c); };
	g.cameras.reset = function(?c:Dynamic) {};
	g.cameras.insert = function(c:Dynamic, ?i:Dynamic, ?d:Dynamic):Dynamic { swAdoptCam(o, c); return c; };
	g.autoPause = false;
	// los sonidos que lanzan los scripts (golpes, fallos, efectos) NO suenan en la vista previa
	if (SW_MUTE_SCRIPTS) {
		var real:Dynamic = FlxG.sound;
		var snd:Dynamic = {music: real.music, list: real.list, volume: real.volume, muted: real.muted};
		snd.play = function(?a:Dynamic, ?b:Dynamic, ?c:Dynamic, ?d:Dynamic, ?e:Dynamic):Dynamic { return swDummy(); };
		snd.load = function(?a:Dynamic, ?b:Dynamic, ?c:Dynamic, ?d:Dynamic):Dynamic { return swDummy(); };
		snd.playMusic = function(?a:Dynamic, ?b:Dynamic, ?c:Dynamic) {};
		snd.cache = function(?a:Dynamic):Dynamic { return null; };
		g.sound = snd;
	}
	return g;
}

function swMakeStrumLines(o:Dynamic):Dynamic {
	var arr:Array<Dynamic> = [];
	var n:Int = 0;
	try n = strumLines.members.length catch (ex:Dynamic) {}
	for (i in 0...n) {
		var sl:Dynamic = null;
		try sl = strumLines.members[i].strumLine catch (ex:Dynamic) {}
		var keys:Int = (sl != null && sl.keyCount != null) ? Std.int(sl.keyCount) : 4;
		var chars:Array<Dynamic> = [];
		for (e in o.pcs) {
			if (e.w.i == i && e.chs != null) { for (c in e.chs) chars.push(c); }
		}
		var cpu:Bool = true;
		try cpu = Std.int(sl.type) != 1 catch (ex:Dynamic) {}
		var line:Dynamic = {ID: i, characters: chars, members: [], cameras: [], visible: true, alpha: 1.0, x: 0.0, y: 0.0, cpu: cpu, data: sl, keyCount: keys, notes: swGroupOf([])};
		for (j in 0...keys) {
			// receptores "de mentira": los scripts pueden moverlos / tweenearlos sin que pase nada
			var st:Dynamic = {ID: j, x: 0.0, y: 0.0, alpha: 1.0, visible: true, angle: 0.0, strumLine: line, scale: {x: 1.0, y: 1.0, set: function(a:Dynamic, b:Dynamic) {}}};
			st.updateHitbox = function() {};
			line.members.push(st);
			o.envObjs.push(st);
		}
		arr.push(line);
		o.envObjs.push(line);
	}
	return swGroupOf(arr);
}

function swMakeEnv(o:Dynamic):Dynamic {
	var bf:Dynamic = null;
	var dad:Dynamic = null;
	var gf:Dynamic = null;
	for (e in o.pcs) {
		if (e.ch == null) continue;
		var gi:Int = swGrp(e);
		if (gi == 2 && gf == null) gf = e.ch;
		else if (gi == 0 && bf == null) bf = e.ch;
		else if (gi == 1 && dad == null) dad = e.ch;
	}
	var combo:Dynamic = swDummy();
	o.envObjs.push(combo);
	var env:Dynamic = {stage: o.st, boyfriend: bf, bf: bf, dad: dad, gf: gf, camHUD: o.hud, camGame: o.cam, health: 1.0, downscroll: swDownscroll(), songScore: 0, misses: 0, accuracy: -1.0, comboGroup: combo};
	env.healthBar = o.hbF != null ? o.hbF : swDummy();
	env.healthBarBG = o.hbBg != null ? o.hbBg : swDummy();
	env.iconP1 = o.ic.length > 1 ? o.ic[1] : swDummy();
	env.iconP2 = o.ic.length > 0 ? o.ic[0] : swDummy();
	env.accuracyTxt = o.htxt.length > 0 ? o.htxt[0] : swDummy();
	env.missesTxt = o.htxt.length > 1 ? o.htxt[1] : swDummy();
	env.scoreTxt = o.htxt.length > 2 ? o.htxt[2] : swDummy();
	env.camFollow = swDummy();
	env.camFollow.setPosition = function(a:Dynamic, b:Dynamic) { env.camFollow.x = a; env.camFollow.y = b; };
	env.defaultCamZoom = o.st.defaultZoom;
	env.camZooming = true;
	var sname:String = "";
	try sname = Std.string(PlayState.SONG.meta.name) catch (ex:Dynamic) {}
	env.curSong = sname;
	env.paused = false;
	env.defaultHudZoom = 1.0;
	env.window = {title: ""};
	env.WindowUtils = {winTitle: ""};
	env.strumLines = swMakeStrumLines(o);
	env.playerStrums = swGroupOf([]);
	env.cpuStrums = swGroupOf([]);
	for (ln in env.strumLines.members) {
		if (!ln.cpu && env.playerStrums.members.length == 0) env.playerStrums = swGroupOf(ln.members);
		if (ln.cpu && env.cpuStrums.members.length == 0) env.cpuStrums = swGroupOf(ln.members);
	}
	env.graphicCache = {cache: function(p:Dynamic) {}};
	env.FlxG = swMakeFlxG(o);
	// PlayState.instance para los scripts
	var ps:Dynamic = {downscroll: env.downscroll, health: 1.0, camHUD: o.hud, camGame: o.cam, strumLines: env.strumLines, boyfriend: bf, dad: dad, gf: gf, stage: o.st, healthBar: env.healthBar, healthBarBG: env.healthBarBG, iconP1: env.iconP1, iconP2: env.iconP2, scoreTxt: env.scoreTxt, missesTxt: env.missesTxt, accuracyTxt: env.accuracyTxt, comboGroup: combo, scrollSpeed: 2.0, songScore: 0, misses: 0, accuracy: -1.0, camFollow: env.camFollow, defaultCamZoom: o.st.defaultZoom, camZooming: true, paused: false, curSong: sname, defaultHudZoom: 1.0};
	ps.scripts = {get: function(n:Dynamic):Dynamic { return null; }, exists: function(n:Dynamic):Bool { return false; }, call: function(n:Dynamic, ?a:Dynamic):Dynamic { return null; }};
	ps.add = function(x:Dynamic):Dynamic { add(x); return x; };
	ps.insert = function(i:Int, x:Dynamic):Dynamic { insert(i, x); return x; };
	ps.remove = function(x:Dynamic, ?s:Dynamic):Dynamic { remove(x, true); return x; };
	var pse:Dynamic = {instance: ps, isStoryMode: false, opponentMode: false};
	try { pse.SONG = PlayState.SONG; pse.difficulty = PlayState.difficulty; } catch (ex:Dynamic) {}
	env.PlayState = pse;
	return env;
}

// crea un script; para los de eventos prueba tambien con "_" en lugar de espacios. Devuelve null si no existe.
function swCreateScript(sc:Dynamic, p:String):Dynamic {
	var tries:Array<String> = [p];
	if (p.indexOf(" ") >= 0) tries.push(StringTools.replace(p, " ", "_"));
	for (q in tries) {
		try {
			var script:Dynamic = Reflect.callMethod(sc, Reflect.field(sc, "create"), [Paths.script(q)]);
			if (script == null) continue;
			var cn:String = "";
			try cn = Type.getClassName(Type.getClass(script)) catch (ex:Dynamic) {}
			if (cn.indexOf("Dummy") >= 0) continue;
			return script;
		} catch (ex:Dynamic) {}
	}
	return null;
}

// manda "onEvent" a todos los scripts por cada evento del chart hasta el tiempo t (en orden, una sola vez)
function swSkipReplay(name:String):Bool {
	return swHas(swKey(name), SW_NO_REPLAY);
}

function swFireEvents(o:Dynamic, t:Float, live:Bool) {
	if (o.scripts.length == 0) return;
	var n:Int = swEvList.length;
	while (o.evI < n) {
		var ee:Dynamic = swEvList[o.evI];
		if (ee.t > t) break;
		o.evI = o.evI + 1;
		if (!live && swSkipReplay(ee.name)) continue;
		var evo:Dynamic = {name: ee.name, time: ee.t, params: ee.params};
		var ge:Dynamic = {event: evo, name: ee.name, time: ee.t, params: ee.params, cancelled: false};
		ge.cancel = function(?x:Dynamic) { ge.cancelled = true; };
		for (sc in o.scripts) swScriptCall(o, sc, "onEvent", [ge]);
		for (sc in o.scripts) swScriptCall(o, sc, "onPostEvent", [ge]);
	}
}

function swLoadScript(o:Dynamic) {
	if (!SW_SCRIPTS || o.st == null) return;
	o.stale = false;
	var sc:Dynamic = Type.resolveClass("funkin.backend.scripting.Script");
	if (sc == null) return;
	try swHudChars(o) catch (ex:Dynamic) {}
	var paths:Array<String> = ["data/stages/" + o.name];
	for (p in swSongScripts()) paths.push(p);
	// scripts de los eventos personalizados del chart (los que la vista ya emula por su cuenta no se cargan)
	var seen:Array<String> = [];
	for (ee in swEvList) {
		if (seen.indexOf(ee.name) >= 0) continue;
		seen.push(ee.name);
		if (ee.kind != "") continue;
		paths.push("data/events/" + ee.name);
	}
	// scripts de los tipos de nota usados en el chart
	if (SW_NOTE_EVENTS) { for (nn in swNoteTypesUsed()) paths.push("data/notes/" + nn); }
	var env:Dynamic = null;
	try env = swMakeEnv(o) catch (ex:Dynamic) { lastErr = "entorno de scripts: " + Std.string(ex); return; }
	o.env = env;
	var names:Array<String> = Reflect.fields(env);
	// variables "public" compartidas entre todos los scripts (como en el juego: aikaChar, subaru...)
	var pub:Dynamic = null;
	try pub = Type.createInstance(Type.resolveClass("haxe.ds.StringMap"), []) catch (ex:Dynamic) {}
	for (p in paths) {
		try {
			var script:Dynamic = swCreateScript(sc, p);
			if (script == null) continue;
			try script.setParent(this) catch (ex:Dynamic) {}
			if (pub != null) { try script.setPublicMap(pub) catch (ex:Dynamic) {} }
			if (p.indexOf("data/stages/") == 0) { try o.st.setStagesSprites(script) catch (ex:Dynamic) {} }
			for (n in names) { try script.set(n, Reflect.field(env, n)) catch (ex:Dynamic) {} }
			script.load();
			o.scripts.push(script);
		} catch (ex:Dynamic) { lastErr = "script " + p + ": " + Std.string(ex); }
	}
	for (s in o.scripts) swScriptCall(o, s, "create", []);
	for (s in o.scripts) swScriptCall(o, s, "postCreate", []);
	// en el juego la cuenta regresiva termina y arranca la cancion: aqui no hay cuenta regresiva, asi que
	// "onSongStart" se llama en cuanto la posicion es 0 o mas (los fondos negros de la cuenta se desvanecen)
	var p0:Float = 0;
	try p0 = curPos() catch (ex:Dynamic) {}
	if (p0 >= 0) swSongStart(o);
	var cs:Int = 0;
	try cs = Conductor.curStep catch (ex:Dynamic) {}
	o.scStep = -1;
	swCatchUp(o, cs);
}

// nombres de los tipos de nota que aparecen en el chart (se calcula una vez por cambio de cantidad de notas)
function swNoteTypesUsed():Array<String> {
	var mem:Dynamic = notesGroup.members;
	if (mem.length == ntUsedN) return ntUsed;
	ntUsedN = mem.length;
	ntUsed = [];
	for (nt in mem) {
		if (nt == null) continue;
		var nm:String = noteTypeName(nt);
		if (nm != "" && ntUsed.indexOf(nm) < 0) ntUsed.push(nm);
	}
	return ntUsed;
}

// llama a stepHit / beatHit / measureHit de todos los pasos hasta "target"
function swCatchUp(o:Dynamic, target:Int) {
	if (o.scripts.length == 0) { o.scStep = target; return; }
	var s:Int = o.scStep + 1;
	if (target - s > SW_CATCHUP) {
		// salto largo: todos los eventos se aplican (el estado queda bien), pero stepHit/beatHit solo de los ultimos pasos
		try swFireEvents(o, Conductor.getTimeForStep(target - SW_CATCHUP), false) catch (ex:Dynamic) {}
		s = target - SW_CATCHUP;
	}
	while (s <= target) {
		swFireEvents(o, Conductor.getTimeForStep(s), false);
		for (sc in o.scripts) {
			swScriptCall(o, sc, "stepHit", [s]);
			if (s % 4 == 0) swScriptCall(o, sc, "beatHit", [Std.int(s / 4)]);
			if (s % 16 == 0) swScriptCall(o, sc, "measureHit", [Std.int(s / 16)]);
		}
		s++;
	}
	o.scStep = target;
}

// los videos que crean los scripts se pausan cuando pausas el Charter y siguen cuando reproduces
function swVideoSync(o:Dynamic, pl:Bool) {
	if (frameN % 8 != 0) return;
	var mine:Array<Dynamic> = [o.cam, o.hud];
	for (c in o.xcams) mine.push(c);
	var lst:Array<Dynamic> = [];
	for (m in o.made) { if (m != null) lst.push(m); }
	for (m in lst) {
		var cn:String = "";
		try cn = Type.getClassName(Type.getClass(m)).toLowerCase() catch (ex:Dynamic) {}
		if (cn.indexOf("video") < 0) continue;
		var ok:Bool = false;
		try {
			var cs:Dynamic = m.cameras;
			if (cs != null) { for (c in cs) { if (mine.indexOf(c) >= 0) ok = true; } }
		} catch (ex:Dynamic) {}
		if (!ok) continue;
		var idx:Int = o.vidPaused.indexOf(m);
		if (!pl && idx < 0) { try { m.pause(); o.vidPaused.push(m); } catch (ex:Dynamic) {} }
		else if (pl && idx >= 0) { try m.resume() catch (ex:Dynamic) {} o.vidPaused.remove(m); }
	}
}

// llama a una funcion del script; los objetos nuevos que agrego sin asignarles camara van a la camara del juego (en PlayState
// la camara por defecto es camGame; en el Charter seria la del propio Charter)
function swScriptCall(o:Dynamic, sc:Dynamic, name:String, args:Array<Dynamic>):Dynamic {
	// ANTES: members.copy() del Charter completo (miles de notas) en CADA llamada de CADA script. Ahora solo se mira la cola nueva.
	var n0:Int = members.length;
	var r:Dynamic = null;
	try r = sc.call(name, args) catch (ex:Dynamic) {}
	var n1:Int = members.length;
	if (n1 > n0) {
		var added:Int = 0;
		for (i in n0...n1) {
			var m:Dynamic = members[i];
			if (m == null) continue;
			try { if (o.made.indexOf(m) < 0) { o.made.push(m); added++; } } catch (ex:Dynamic) {}
			try {
				var raw:Dynamic = Reflect.field(m, "_cameras");
				if (raw == null) m.cameras = [o.cam];
			} catch (ex:Dynamic) {}
		}
		// algo se agrego con insert() (en medio de la lista, no al final): se busca entre los objetos de la HUD
		if (added < n1 - n0) {
			var hc:Array<Dynamic> = [o.hud];
			for (c in o.xcams) hc.push(c);
			for (m in members) {
				if (m == null || o.made.indexOf(m) >= 0) continue;
				try {
					var cs2:Dynamic = m.cameras;
					if (cs2 == null) continue;
					for (c in cs2) { if (hc.indexOf(c) >= 0) { o.made.push(m); break; } }
				} catch (ex:Dynamic) {}
			}
		}
	}
	return r;
}

// los scripts de la HUD que crean sprites gigantes (fondos de video, cubrepantallas) no deben salirse de la ventana
var SW_CLIPRECT:Bool = false;       // true = recorta con clipRect (v4); false = reduce los sprites enormes (v3)

function swSpillGuard(o:Dynamic) {
	if (SW_CLIPRECT) { swSpillClip(o); return; }
	if (o.scripts.length == 0 || o.made.length == 0) return;
	if (frameN % 10 != 0) return;
	var mine:Array<Dynamic> = [o.hud];
	for (c in o.xcams) mine.push(c);
	var fw:Float = FlxG.width;
	var fh:Float = FlxG.height;
	for (m in o.made) {
		if (m == null) continue;
		try {
			var cs:Dynamic = m.cameras;
			if (cs == null) continue;
			var onHud:Bool = false;
			for (c in cs) { if (mine.indexOf(c) >= 0) onHud = true; }
			if (!onHud) continue;
			var w:Float = m.width;
			var h:Float = m.height;
			if (w <= fw * 1.3 && h <= fh * 1.3) continue;
			if (w <= 0 || h <= 0) continue;
			var cx:Float = m.x + w / 2;
			var cy:Float = m.y + h / 2;
			var f:Float = Math.max(fw / w, fh / h);
			m.scale.set(m.scale.x * f, m.scale.y * f);
			m.updateHitbox();
			m.setPosition(cx - m.width / 2, cy - m.height / 2);
		} catch (ex:Dynamic) {}
	}
}

function swSpillClip(o:Dynamic) {
	if (o.scripts.length == 0 || o.made.length == 0) return;
	if (frameN % 2 != 0) return;
	var mine:Array<Dynamic> = [o.hud];
	for (c in o.xcams) mine.push(c);
	var fw:Float = FlxG.width;
	var fh:Float = FlxG.height;
	if (o.clipSet == null) { o.clipSet = []; o.hidSet = []; }
	// Recorta cada sprite de la HUD creado por scripts a la pantalla del juego (0..ancho, 0..alto) con su clipRect.
	// Asi lo que sobra no se sale de la ventana y NO se mueve nada (la camara HUD sigue igual).
	for (m in o.made) {
		if (m == null) continue;
		try {
			var cs:Dynamic = m.cameras;
			if (cs == null) continue;
			var onHud:Bool = false;
			for (c in cs) { if (mine.indexOf(c) >= 0) onHud = true; }
			if (!onHud) continue;
			if (m.angle != 0) continue;
			var ours:Bool = o.clipSet.indexOf(m) >= 0;
			var cr:Dynamic = m.clipRect;
			if (cr != null && !ours) continue;   // el script usa su propio clipRect
			var sx:Float = m.scale.x;
			var sy:Float = m.scale.y;
			var fwid:Float = m.frameWidth;
			var fhei:Float = m.frameHeight;
			if (sx == 0 || sy == 0 || fwid <= 0 || fhei <= 0) continue;
			var ox:Float = m.x - m.offset.x + m.origin.x;
			var oy:Float = m.y - m.offset.y + m.origin.y;
			var xa:Float = ox + (0 - m.origin.x) * sx;
			var xb:Float = ox + (fwid - m.origin.x) * sx;
			var ya:Float = oy + (0 - m.origin.y) * sy;
			var yb:Float = oy + (fhei - m.origin.y) * sy;
			var left:Float = Math.min(xa, xb);
			var right:Float = Math.max(xa, xb);
			var top:Float = Math.min(ya, yb);
			var bottom:Float = Math.max(ya, yb);
			var hidIdx:Int = o.hidSet.indexOf(m);
			var inside:Bool = left >= -0.5 && right <= fw + 0.5 && top >= -0.5 && bottom <= fh + 0.5;
			if (inside) {
				if (ours) { m.clipRect = null; o.clipSet.remove(m); }
				if (hidIdx >= 0) { m.visible = true; o.hidSet.remove(m); }
				continue;
			}
			var ix0:Float = Math.max(left, 0);
			var ix1:Float = Math.min(right, fw);
			var iy0:Float = Math.max(top, 0);
			var iy1:Float = Math.min(bottom, fh);
			if (ix1 <= ix0 || iy1 <= iy0) {
				// totalmente fuera de la pantalla del juego: se esconde
				if (hidIdx < 0 && m.visible) { m.visible = false; o.hidSet.push(m); }
				continue;
			}
			if (hidIdx >= 0) { m.visible = true; o.hidSet.remove(m); }
			var bw:Float = right - left;
			var bh:Float = bottom - top;
			var mirX:Bool = (sx < 0) != m.flipX;
			var mirY:Bool = (sy < 0) != m.flipY;
			var fx0:Float = (mirX ? (right - ix1) : (ix0 - left)) / bw * fwid;
			var fy0:Float = (mirY ? (bottom - iy1) : (iy0 - top)) / bh * fhei;
			m.clipRect = FlxRect.get(fx0, fy0, (ix1 - ix0) / bw * fwid, (iy1 - iy0) / bh * fhei);
			if (!ours) o.clipSet.push(m);
		} catch (ex:Dynamic) {}
	}
}

function swSongStart(o:Dynamic) {
	o.started = true;
	for (sc in o.scripts) swScriptCall(o, sc, "onSongStart", []);
}

function swScriptTick(o:Dynamic, elapsed:Float, pl:Bool) {
	if (o.scripts.length == 0) return;
	if (!o.started) {
		var pp:Float = -1;
		try pp = curPos() catch (ex:Dynamic) {}
		if (pp >= 0) swSongStart(o);
	}
	try o.env.FlxG.elapsed = elapsed catch (ex:Dynamic) {}
	// en pausa los scripts no necesitan correr cada frame (ahorra mucho en el celular)
	var runUp:Bool = pl || frameN % 4 == 0;
	if (runUp) { for (sc in o.scripts) swScriptCall(o, sc, "update", [elapsed]); }
	var cs:Int = 0;
	try cs = Conductor.curStep catch (ex:Dynamic) {}
	var jump:Bool = cs > o.scStep + 2;
	if (!jump) { try swFireEvents(o, curPos(), true) catch (ex:Dynamic) {} }
	if (cs > o.scStep) swCatchUp(o, cs);
	if (jump) { try swFireEvents(o, curPos(), true) catch (ex:Dynamic) {} }
	else if (cs < o.scStep) { o.scStep = cs; o.stale = true; o.staleT = 0; }
	if (runUp) { for (sc in o.scripts) swScriptCall(o, sc, "postUpdate", [elapsed]); }
	// si se retrocedio en la cancion, el estado de los scripts ya no vale: se recarga la vista
	if (o.stale) {
		o.staleT += elapsed;
		if (o.staleT > 1) swReload();
	}
}

function swReload() {
	var o:Dynamic = sw;
	if (o == null) return;
	var q:Bool = swQuit;
	swQuit = true;
	swClose();
	swQuit = q;
	try buildStageWin() catch (ex:Dynamic) { lastErr = "recarga de la vista: " + Std.string(ex); }
}

function swCancelTweens(o:Dynamic) {
	try {
		var ft:Dynamic = Type.resolveClass("flixel.tweens.FlxTween");
		var fn:Dynamic = Reflect.field(ft, "cancelTweensOf");
		var all:Array<Dynamic> = [o.cam, o.hud, o.hbF];
		for (s in o.objs) all.push(s);
		for (s in o.hobjs) all.push(s);
		for (s in o.envObjs) all.push(s);
		for (c in o.xcams) all.push(c);
		for (ic in o.ic) { all.push(ic); try all.push(ic.scale) catch (ex:Dynamic) {} }
		for (e in o.pcs) { if (e.chs != null) { for (c in e.chs) all.push(c); } }
		for (s in all) { try { if (s != null) Reflect.callMethod(ft, fn, [s]); } catch (ex:Dynamic) {} }
	} catch (ex:Dynamic) {}
}

function swClose() {
	var o:Dynamic = sw;
	if (o == null) return;
	swLast = {x: o.x, y: o.y, w: o.w, h: o.h, zm: o.zm, mode: o.mode, hud: o.hudOn};
	swSaveCfg(swQuit);
	sw = null;
	swDrag = false;
	swRes = false;
	swPan = false;
	for (s in o.scripts) { try s.call("destroy", []) catch (ex:Dynamic) {} }
	for (s in o.scripts) { try s.destroy() catch (ex:Dynamic) {} }
	swCancelTweens(o);
	// los personajes de la vista se guardan en la reserva (antes de la limpieza de abajo, que destruye todo lo que usa la camara de la vista)
	for (e in o.pcs) {
		if (e.chs != null) { for (i in 0...e.chs.length) { try poolPutK(e.chs[i], (e.ks != null && i < e.ks.length) ? e.ks[i] : "") catch (ex:Dynamic) {} } }
		e.chs = [];
		e.ks = [];
		e.ch = null;
	}
	// lo que crearon los scripts en la vista (sprites en la camara de la vista, la HUD o camaras propias)
	var mine:Array<Dynamic> = [o.cam, o.hud];
	for (c in o.xcams) mine.push(c);
	var lst:Array<Dynamic> = [];
	for (m in members) { if (m != null) lst.push(m); }
	for (m in lst) {
		try {
			var cs:Dynamic = m.cameras;
			if (cs != null) {
				for (c in cs) {
					if (mine.indexOf(c) >= 0) { remove(m, true); m.destroy(); break; }
				}
			}
		} catch (ex:Dynamic) {}
	}
	for (c in o.xcams) { try FlxG.cameras.remove(c, true) catch (ex:Dynamic) {} }
	for (b in o.hobjs) { try { remove(b, true); b.destroy(); } catch (ex:Dynamic) {} }
	try { if (o.hud != null) FlxG.cameras.remove(o.hud, true); } catch (ex:Dynamic) {}
	for (e in o.pcs) {
		if (e.chs != null) { for (c in e.chs) { try { remove(c, true); c.destroy(); } catch (ex:Dynamic) {} } }
	}
	for (s in o.objs) { try { remove(s, true); s.destroy(); } catch (ex:Dynamic) {} }
	for (t in [o.tb, o.tt, o.cl, o.ct, o.hb, o.rz2, o.lp, o.lm]) { try { remove(t, true); t.destroy(); } catch (ex:Dynamic) {} }
	try FlxG.cameras.remove(o.cam, true) catch (ex:Dynamic) {}
	// las ventanas escondidas vuelven a "dormir"
	for (w in winList) { try layoutWin(w, false) catch (ex:Dynamic) {} }
}

var danceFlip:Int = 0;
// manda al personaje a su idle aunque el propio personaje no quiera (por ejemplo el player sin teclas)
function doDance(ch:Dynamic) {
	if (ch == null) return;
	try ch.lastHit = -1000000 catch (ex:Dynamic) {}
	try ch.dance() catch (ex:Dynamic) {}
	try {
		var cur:Dynamic = ch.animation.curAnim;
		if (cur == null || Std.string(cur.name).indexOf("sing") == 0) {
			danceFlip++;
			var names:Array<String> = (danceFlip % 2 == 0) ? ["danceLeft", "idle", "danceRight"] : ["danceRight", "idle", "danceLeft"];
			for (n in names) {
				if (ch.animation.exists(n)) { ch.playAnim(n, true); break; }
			}
		}
	} catch (ex:Dynamic) {}
}

function setWinChar(w:Dynamic, name:String) {
	try {
		var key:String = "W" + poolKey(name, w.pl);
		var ch:Dynamic = poolTakeK(key);
		if (ch == null) ch = mkChar(name, w.pl);
		ch.cameras = [w.cam];
		if (w.ch != null) poolPutK(w.ch, w.pk);   // el anterior se guarda (no se destruye) por si vuelve a salir
		ch.visible = true;
		ch.active = true;
		add(ch);
		doDance(ch);
		w.ch = ch;
		w.pk = key;
		w.name = name;
		w.singing = false;
		w.altI = false;
		w.ta = -1.0;
		w.tt.text = winTitle(w);
		ch.visible = w.vis;
		fitWin(w);
		fitFrames = 6;
	} catch (ex:Dynamic) { lastErr = "cambio de personaje " + name + ": " + Std.string(ex); w.bad = name; }
}

function isNum(t:String):Bool {
	if (t == null || t.length == 0) return false;
	for (k in 0...t.length) { var c:Int = t.charCodeAt(k); if (c < 48 || c > 57) return false; }
	return true;
}

var charEvs:Array<Dynamic> = [];   // [tiempo ms, strumline, personaje]
var animEvs:Array<Dynamic> = [];   // [tiempo ms, strumline, animacion, forzada]
var altEvs:Array<Dynamic> = [];    // [tiempo ms, strumline, onSing, onIdle]
var tintEvs:Array<Dynamic> = [];   // [tiempo ms, reset, duracion ms, rgbBF, rgbDad, ignoraBF, ignoraDad]
var animIdx:Int = -1;
var evInfo:String = "";
var charList:Array<String> = null;

// valor de un parametro (si el evento no lo trae usa el valor por defecto del evento)
function pv(ev:Dynamic, ps:Dynamic, k:Int):Dynamic {
	if (k < 0) return null;
	var prm:Dynamic = ev.params;
	if (prm != null && prm.length > k && prm[k] != null) return prm[k];
	if (ps != null && ps.length > k && ps[k] != null) return ps[k].defValue;
	return null;
}

function ptypeIs(ps:Dynamic, k:Int, t:String):Bool {
	try { if (ps[k] != null) return Std.string(ps[k].type) == t; } catch (ex:Dynamic) {}
	return false;
}

function pfind(ps:Dynamic, t:String, part:String):Int {
	if (ps == null) return -1;
	for (k in 0...ps.length) {
		if (ps[k] == null) continue;
		if (t != null && ptypeIs(ps, k, t)) return k;
		if (part != null) {
			var nm:String = "";
			try nm = Std.string(ps[k].name).toLowerCase() catch (ex:Dynamic) {}
			if (nm.indexOf(part) >= 0) return k;
		}
	}
	return -1;
}

function toRGB(v:Dynamic):Array<Int> {
	var c:Int = 0;
	try {
		if (v is String) c = FlxColor.fromString(v);
		else c = Std.int(v);
	} catch (ex:Dynamic) {}
	return [(c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF];
}

function strumOf(ev:Dynamic, ps:Dynamic, forced:Int):Int {
	var si:Int = forced >= 0 ? forced : pfind(ps, "TStrumLine", null);
	if (si < 0) si = pfind(ps, null, "strum");
	if (si >= 0) {
		var sv:Dynamic = pv(ev, ps, si);
		if (sv != null) {
			var t:String = Std.string(sv).toLowerCase();
			if (t == "dad" || t == "opponent" || t == "enemy") return 0;
			if (t == "bf" || t == "boyfriend" || t == "player") return 1;
			if (isNum(t)) return Std.parseInt(t);
		}
	}
	return -1;
}

// duracion en steps -> milisegundos
function stepMs(v:Dynamic, def:Float):Float {
	var n:Float = def;
	try { if (v != null) n = Std.parseFloat(Std.string(v)); } catch (ex:Dynamic) {}
	if (n != n) n = def;
	var sc:Float = 150;
	try sc = Conductor.stepCrochet catch (ex:Dynamic) {}
	if (sc != sc || sc <= 0) sc = 150;
	return n * sc;
}

function evTime(e:Dynamic, ev:Dynamic):Float {
	var t:Float = 0;
	try t = Conductor.getTimeForStep(e.step) catch (ex:Dynamic) { t = ev.time; }
	if (t != t) t = ev.time;
	return t;
}

// Revisa todos los eventos del chart y guarda los que afectan a los personajes:
//  - cambio de personaje (cualquier evento con un parametro de tipo "personaje")
//  - Play Animation, Alt Animation Toggle (los del motor) y eventos con parametro "anim"
//  - Bad Apple Event If It Was Good (tinte de los personajes)
// No ejecuta ningun script de eventos (por ejemplo "Run Haxe Code" se ignora).
var lastEvSig:Int = -1;
var subWas:Bool = false;

// firma barata de los eventos (cantidad, posiciones y cantidad de parametros)
function evSignature():Int {
	var h:Int = 0;
	try {
		for (g in [leftEventsGroup, rightEventsGroup]) {
			for (e in g.members) {
				if (e == null) continue;
				h = (h * 31 + Std.int(e.step * 4)) & 0x3FFFFFF;
				var evs:Dynamic = e.events;
				if (evs == null) continue;
				h = (h * 31 + evs.length) & 0x3FFFFFF;
				for (ev in evs) h = (h * 31 + Std.string(ev.name).length) & 0x3FFFFFF;
			}
		}
	} catch (ex:Dynamic) {}
	return h;
}

function rebuildCharEvs() {
	var outC:Array<Dynamic> = [];
	var outA:Array<Dynamic> = [];
	var outT:Array<Dynamic> = [];
	var outB:Array<Dynamic> = [];
	swEvReset();
	if (charList == null) { try charList = Character.getList(false, false, null, true) catch (ex:Dynamic) { charList = []; } }
	for (g in [leftEventsGroup, rightEventsGroup]) {
		for (e in g.members) {
			if (e == null) continue;
			var evs:Dynamic = null;
			try evs = e.events catch (ex:Dynamic) {}
			if (evs == null) continue;
			for (ev in evs) {
				try {
					var ps:Dynamic = null;
					try ps = EventsData.getEventParams(ev.name) catch (ex:Dynamic) {}
					var nm:String = Std.string(ev.name).toLowerCase();
					var t:Float = evTime(e, ev);
					swEvRecord(t, ev, ps);

					if (nm == "bad apple event if it was good") {
						var dur:Float = 0;
						var dv:Dynamic = pv(ev, ps, 0);
						if (dv != null) dur = Std.parseFloat(Std.string(dv)) * 1000;
						if (dur != dur || dur < 1) dur = 1;
						outB.push([t, pv(ev, ps, 1) == true, dur, toRGB(pv(ev, ps, 2)), toRGB(pv(ev, ps, 3)), pv(ev, ps, 13) == true, pv(ev, ps, 12) == true]);
						swParseEv(ev, ps, t, nm);
						continue;
					}
					if (nm == "play animation") {
						var si:Int = strumOf(ev, ps, 0);
						var an:Dynamic = pv(ev, ps, 1);
						if (si >= 0 && an != null) outA.push([t, si, Std.string(an), pv(ev, ps, 2) != false]);
						continue;
					}
					if (nm == "alt animation toggle") {
						var si2:Int = strumOf(ev, ps, 2);
						if (si2 >= 0) outA.push([t, si2, "@@ALT", pv(ev, ps, 0) == true, pv(ev, ps, 1) == true]);
						continue;
					}

					// camara y efectos (barras, angulo, offsets, zoom, flash...): se clasifican por nombre y por parametros (sirve con cualquier mod)
					if (swParseEv(ev, ps, t, nm)) continue;

					// personaje (cambio de personaje): parametro de tipo TCharacter, o texto llamado "char..." que sea un personaje existente
					var ci:Int = pfind(ps, "TCharacter", null);
					if (ci < 0 && ps != null) {
						for (k in 0...ps.length) {
							if (ps[k] == null || !ptypeIs(ps, k, "TString")) continue;
							var pn:String = Std.string(ps[k].name).toLowerCase();
							if (pn.indexOf("char") < 0 && pn.indexOf("personaje") < 0) continue;
							var cv0:Dynamic = pv(ev, ps, k);
							if (cv0 != null && charList.length > 0 && charList.indexOf(Std.string(cv0)) >= 0) { ci = k; break; }
						}
					}
					if (ci >= 0) {
						// solo el primer personaje de la strumline se ve en la ventana
						var xi:Int = pfind(ps, null, "index");
						if (xi >= 0) { var xv:Dynamic = pv(ev, ps, xi); if (xv != null && Std.parseInt(Std.string(xv)) > 0) continue; }
						var cv:Dynamic = pv(ev, ps, ci);
						var idx:Int = strumOf(ev, ps, -1);
						if (idx < 0) idx = strumGuess(ev, ps, ci);
						if (cv != null && Std.string(cv) != "" && Std.string(cv) != "null" && idx >= 0 && idx < 8) outC.push([t, idx, Std.string(cv)]);
						continue;
					}

					// evento de modder con un parametro "anim": se trata como Play Animation
					var ai:Int = pfind(ps, null, "anim");
					if (ai >= 0 && ptypeIs(ps, ai, "TString")) {
						var si3:Int = strumOf(ev, ps, -1);
						var an2:Dynamic = pv(ev, ps, ai);
						if (si3 >= 0 && an2 != null && Std.string(an2) != "") outA.push([t, si3, Std.string(an2), true]);
						continue;
					}

					// evento desconocido: cualquier texto/lista que coincida con una animacion del personaje se toca como animacion
					var skip:Bool = false;
					for (pre in ["camera", "bpm", "scroll", "time signature", "continuous", "hscript", "run haxe", "alt animation", "character change"]) { if (nm.indexOf(pre) == 0) skip = true; }
					if (!skip && ps != null) {
						var cands:Array<String> = [];
						for (k in 0...ps.length) {
							if (ps[k] == null) continue;
							if (!ptypeIs(ps, k, "TString") && Std.string(ps[k].type).indexOf("TDropDown") != 0) continue;
							var cvv:Dynamic = pv(ev, ps, k);
							if (cvv != null && Std.string(cvv) != "" && Std.string(cvv) != "null") cands.push(Std.string(cvv));
						}
						if (cands.length > 0) outA.push([t, strumOf(ev, ps, -1), "@@GUESS", true, cands]);
					}
				} catch (ex:Dynamic) { lastErr = "evento: " + Std.string(ex); }
			}
		}
	}
	// los de alt animation van aparte
	var realA:Array<Dynamic> = [];
	var alts:Array<Dynamic> = [];
	for (x in outA) { if (x[2] == "@@ALT") alts.push(x); else realA.push(x); }
	var cmp = function(a, b) { return a[0] < b[0] ? -1 : (a[0] > b[0] ? 1 : 0); };
	outC.sort(cmp); realA.sort(cmp); alts.sort(cmp); outB.sort(cmp);
	swEvFinish(cmp);
	charEvs = outC; animEvs = realA; altEvs = alts; tintEvs = outB;
	evInfo = "ev: pj" + outC.length + " anim" + realA.length + " alt" + alts.length + " tinte" + outB.length + " cam/fx" + swEvCount();
}

// cuanto tinte (0..1) y de que color tiene una ventana en la posicion pos (calculado solo con la posicion: sirve al saltar)
function tintAt(w:Dynamic, pos:Float):Array<Dynamic> {
	var from:Float = 0;
	var to:Float = 0;
	var st:Float = 0;
	var dur:Float = 1;
	var col:Array<Int> = [0, 0, 0];
	for (e in tintEvs) {
		if (e[0] > pos) break;
		if (w.pl ? e[5] : e[6]) continue;   // "ignorar" de ese personaje
		var cur:Float = from + (to - from) * Math.max(0, Math.min(1, (e[0] - st) / dur));
		from = cur;
		to = e[1] ? 0 : 1;
		st = e[0];
		dur = e[2];
		if (!e[1]) col = (w.pl ? e[3] : e[4]);
	}
	var a:Float = from + (to - from) * Math.max(0, Math.min(1, (pos - st) / dur));
	return [a, col];
}

function updateTint(w:Dynamic, pos:Float) {
	if (w.ch == null || !w.vis) return;
	var r:Array<Dynamic> = tintAt(w, pos);
	var a:Float = r[0];
	var c:Array<Int> = r[1];
	var key:Int = (c[0] << 16) | (c[1] << 8) | c[2];
	if (Math.abs(a - w.ta) < 0.004 && key == w.tc) return;
	w.ta = a;
	w.tc = key;
	try {
		var ct:Dynamic = w.ch.colorTransform;
		var m:Float = 1 - a;
		ct.redMultiplier = m; ct.greenMultiplier = m; ct.blueMultiplier = m;
		ct.redOffset = a * c[0]; ct.greenOffset = a * c[1]; ct.blueOffset = a * c[2];
		w.ch.useColorTransform = true;
	} catch (ex:Dynamic) {}
}

// deja cada ventana con el personaje / alt que corresponde a la posicion actual
// (sirve al pasar por el evento reproduciendo y tambien al saltar/arrastrar la barra)
function syncChars(pos:Float) {
	if (winList.length == 0) return;
	var bestN:Array<String> = [null, null, null, null, null, null, null, null];
	var altS:Array<Bool> = [false, false, false, false, false, false, false, false];
	var altI:Array<Bool> = [false, false, false, false, false, false, false, false];
	for (e in charEvs) {
		if (e[0] > pos + 1) break;
		bestN[e[1]] = e[2];
	}
	for (e in altEvs) {
		if (e[0] > pos + 1) break;
		if (e[1] >= 0 && e[1] < 8) { altS[e[1]] = e[3]; altI[e[1]] = e[4]; }
	}
	for (w in winList) {
		var want:String = bestN[w.i] != null ? bestN[w.i] : w.orig;
		if (want != w.name && want != w.bad) setWinChar(w, want);
		w.alt = altS[w.i];
		if (w.ch != null && w.altI != altI[w.i]) {
			w.altI = altI[w.i];
			try w.ch.idleSuffix = (w.altI ? "-alt" : "") catch (ex:Dynamic) {}
		}
	}
}

// dispara una animacion de un evento "Play Animation"
function fireAnim(e:Dynamic, pos:Float) {
	var guess:Bool = (e[2] == "@@GUESS");
	var onlyNamed:Bool = false;
	if (guess && e[1] < 0) {
		for (w in winList) { for (c in e[4]) { if (w.names.indexOf(c) >= 0) onlyNamed = true; } }
	}
	for (w in winList) {
		if (w.ch == null) continue;
		var an:String = e[2];
		if (guess) {
			if (e[1] >= 0 && w.i != e[1]) continue;
			if (onlyNamed) {
				var named:Bool = false;
				for (c in e[4]) { if (w.names.indexOf(c) >= 0) named = true; }
				if (!named) continue;
			}
			an = null;
			for (c in e[4]) { try { if (w.ch.animation.exists(c)) { an = c; break; } } catch (ex:Dynamic) {} }
			if (an == null) continue;
		} else if (w.i != e[1]) continue;
		try {
			if (!w.ch.animation.exists(an)) continue;
			w.ch.playAnim(an, e[3]);
			var d:Float = 500;
			try {
				var cur:Dynamic = w.ch.animation.curAnim;
				if (cur != null && cur.frameRate > 0) d = Math.max(250, cur.numFrames / cur.frameRate * 1000);
			} catch (ex:Dynamic) {}
			w.singing = true;
			w.endAt = pos + d;
		} catch (ex:Dynamic) {}
	}
}

// busca la primera nota desde un step (las notas del editor estan ordenadas)
function findNoteIdx(step:Float):Int {
	var mem:Dynamic = notesGroup.members;
	var lo:Int = 0;
	var hi:Int = mem.length;
	while (lo < hi) {
		var mid:Int = Std.int((lo + hi) / 2);
		var m:Dynamic = mem[mid];
		if (m == null) hi = mid;
		else if (m.step < step) lo = mid + 1;
		else hi = mid;
	}
	return lo;
}

var ntCache:Dynamic = {};
// lee el script del tipo de nota (data/notes/<tipo>.hx): prefijo de animacion (shoot, dodge...) y a quien aplica
function ntInfo(name:String):Dynamic {
	if (name == null || name == "" || name == "null") return null;
	if (Reflect.hasField(ntCache, name)) return Reflect.field(ntCache, name);
	var info:Dynamic = null;
	try {
		var p:String = Paths.script("data/notes/" + name);
		if (p != null && Assets.exists(p)) {
			var t:String = Assets.getText(p);
			var pre:String = "";
			var k:Int = t.indexOf("LEFT\"]");
			if (k > 0) {
				var st:Int = t.lastIndexOf("\"", k);
				if (st >= 0 && k - st < 24) pre = t.substring(st + 1, k);
			}
			var pl:Bool = t.indexOf("goodNoteHit") >= 0;
			var op:Bool = t.indexOf("opponentNoteHit") >= 0;
			if (!pl && !op) { pl = true; op = true; }
			info = {prefix: pre, pl: pl, op: op};
		}
	} catch (ex:Dynamic) {}
	Reflect.setField(ntCache, name, info);
	return info;
}

function noteTypeName(nt:Dynamic):String {
	try {
		var ty:Int = Std.int(nt.type);
		if (ty > 0) { var nm:Dynamic = noteTypes[ty - 1]; if (nm != null) return Std.string(nm); }
	} catch (ex:Dynamic) {}
	return "";
}

// estado de la vista cuando pasa una nota: llama a onNoteHit / onPlayerHit / onDadHit de los scripts (stage, cancion y tipo de nota).
// Si un script cambia event.character / characters / animSuffix, la vista previa hace cantar a esos personajes.
function swNoteEvent(w:Dynamic, nt:Dynamic, pos:Float):Dynamic {
	var o:Dynamic = sw;
	if (!SW_NOTE_EVENTS || o == null || o.scripts.length == 0 || o.env == null) return null;
	var dir:Int = nt.id % 4;
	var tn:String = noteTypeName(nt);
	var line:Dynamic = null;
	try line = o.env.strumLines.members[w.i] catch (ex:Dynamic) {}
	var orig:Array<Dynamic> = [];
	for (e in o.pcs) { if (e.w.i == w.i && e.chs != null) { for (c in e.chs) orig.push(c); } }
	var ch0:Dynamic = swCharOf(o, w.i);
	var suf0:String = w.alt ? "-alt" : "";
	var tS:Float = Conductor.getTimeForStep(nt.step);
	var note:Dynamic = {noteType: tn, noteData: dir, id: dir, strumLineID: w.i, strumLine: line, mustPress: w.pl, isSustainNote: false, sustainLength: nt.susLength, strumTime: tS, step: nt.step, visible: true, alpha: 1.0, wasGoodHit: true, canBeHit: false, tooLate: false, extra: {}};
	note.deleteNote = function() {};
	note.kill = function() {};
	note.destroy = function() {};
	var ev:Dynamic = {note: note, noteType: tn, direction: dir, id: dir, noteData: dir, strumLineID: w.i, strumLine: line, player: w.pl, character: ch0, characters: orig.copy(), animSuffix: suf0, healthGain: 0.023, healthLoss: 0.0475, score: 350, rating: "sick", accuracy: 1.0, countScore: true, showRating: true, showSplash: false, cancelled: false, animCancelled: false, strumGlowCancelled: false, misses: false, unmuteVocals: true, deleteNote: true, autoPlayed: !w.pl};
	ev.cancel = function(?x:Dynamic) { ev.cancelled = true; };
	ev.preventAnim = function() { ev.animCancelled = true; };
	ev.cancelAnim = function() { ev.animCancelled = true; };
	ev.preventDefault = function() { ev.cancelled = true; };
	for (nm in ["cancelStrumGlow", "preventStrumGlow", "cancelSplash", "preventSplash", "cancelRating", "preventRating", "cancelCombo", "preventCombo", "cancelVocalsUnmute", "preventVocalsUnmute", "cancelDeletion", "preventDeletion", "cancelScore", "preventScore", "cancelHealth", "cancelSustainClip", "cancelCamZoom", "preventCamZoom", "cancelSignal"]) {
		Reflect.setField(ev, nm, function(?x:Dynamic) {});
	}
	var fn:Array<String> = w.pl ? ["onPlayerHit", "onNoteHit"] : ["onDadHit", "onNoteHit"];
	for (f in fn) { for (sc in o.scripts) swScriptCall(o, sc, f, [ev]); }
	var fp:Array<String> = w.pl ? ["onPostPlayerHit", "onPostNoteHit"] : ["onPostDadHit", "onPostNoteHit"];
	for (f in fp) { for (sc in o.scripts) swScriptCall(o, sc, f, [ev]); }
	// que cambio el script
	var targets:Array<Dynamic> = [];
	var changed:Bool = false;
	var cs:Array<Dynamic> = [];
	try { var l:Dynamic = ev.characters; if (l != null) { for (c in l) { if (c != null) cs.push(c); } } } catch (ex:Dynamic) {}
	var sameList:Bool = cs.length == orig.length;
	if (sameList) { for (i in 0...cs.length) { if (cs[i] != orig[i]) sameList = false; } }
	if (!sameList) { changed = true; targets = cs; }
	if (ev.character != ch0) {
		changed = true;
		if (ev.character != null) { targets = [ev.character]; } else if (sameList) { targets = []; }
	}
	var suf:String = suf0;
	try suf = Std.string(ev.animSuffix) catch (ex:Dynamic) {}
	if (suf == "null" || suf == null) suf = "";
	if (suf != suf0) changed = true;
	if (!changed && !ev.animCancelled) return ev;
	if (!changed) targets = [];
	else if (targets.length == 0 && sameList && ev.character == ch0) targets = orig;
	var tEnd:Float = Conductor.getTimeForStep(nt.step + Math.max(0, nt.susLength)) + Conductor.stepCrochet * 2;
	// el personaje original de la strumline no debe pisar lo que hizo el script
	for (e in o.pcs) { if (e.w.i == w.i) e.muteUntil = tEnd; }
	if (ev.animCancelled) return ev;
	for (c in targets) {
		try {
			try c.playSingAnim(dir, suf) catch (e1:Dynamic) { c.playSingAnim(dir); }
			try c.lastHit = Conductor.songPosition catch (e2:Dynamic) {}
			for (e in o.pcs) { if (e.chs != null && e.chs.indexOf(c) >= 0) { e.muteUntil = Math.max(e.muteUntil == null ? 0 : e.muteUntil, tEnd); } }
			var found:Bool = false;
			for (r in o.redir) { if (r.c == c) { r.until = Math.max(r.until, tEnd); found = true; } }
			if (!found) o.redir.push({c: c, until: tEnd});
		} catch (ex:Dynamic) {}
	}
	return ev;
}

// mientras suena: cuando una nota pasa, el personaje de esa strumline la canta
function checkNotes(pos:Float, playing:Bool) {
	if (winList.length == 0) return;
	if (!playing) {
		lastNoteT = pos;
		noteIdx = -1;
		animIdx = -1;
		for (w in winList) { if (w.singing) { w.singing = false; doDance(w.ch); } }
		return;
	}
	for (w in winList) {
		if (!w.singing && w.ch != null && frameN % 20 == 0) {
			try {
				var cur:Dynamic = w.ch.animation.curAnim;
				if (cur != null && cur.finished && Std.string(cur.name).indexOf("sing") == 0) doDance(w.ch);
			} catch (ex:Dynamic) {}
		}
		if (!w.singing || w.ch == null) continue;
		if (pos >= w.endAt) { w.singing = false; doDance(w.ch); }
		else {
			try w.ch.lastHit = Conductor.songPosition catch (ex:Dynamic) {} // mantiene la pose mientras dura la nota larga
			if (w.holdEnd > pos && pos >= w.holdNext) {
				try {
					if (w.holdAnim != "") w.ch.playAnim(w.holdAnim, true);
					else w.ch.playSingAnim(w.holdLane, w.alt ? "-alt" : "");
				} catch (ex:Dynamic) {}
				w.holdNext = pos + Conductor.stepCrochet;
			}
		}
	}
	if (pos < lastNoteT || pos - lastNoteT > 400) {
		noteIdx = -1;
		animIdx = -1;
		lastNoteT = pos;
		for (w in winList) { if (w.singing) { w.singing = false; doDance(w.ch); } }
	}
	if (noteIdx < 0) noteIdx = findNoteIdx(Conductor.getTimeInSteps(lastNoteT));
	if (animIdx < 0) {
		animIdx = 0;
		while (animIdx < animEvs.length && animEvs[animIdx][0] < lastNoteT) animIdx++;
	}
	while (animIdx < animEvs.length && animEvs[animIdx][0] <= pos) { fireAnim(animEvs[animIdx], pos); animIdx++; }
	var cur:Float = Conductor.getTimeInSteps(pos);
	var mem:Dynamic = notesGroup.members;
	var n:Int = mem.length;
	while (noteIdx < n) {
		var nt:Dynamic = mem[noteIdx];
		if (nt == null) { noteIdx++; continue; }
		if (nt.step >= cur) break;
		for (w in winList) {
			if (w.ch != null && w.i == nt.strumLineID) {
				try swNoteEvent(w, nt, pos) catch (ex:Dynamic) {}
				var cAn:String = "";
				var inf:Dynamic = ntInfo(noteTypeName(nt));
				if (inf != null && inf.prefix != "" && (w.pl ? inf.pl : inf.op)) {
					var dn:Array<String> = ["LEFT", "DOWN", "UP", "RIGHT"];
					try { var cand:String = inf.prefix + dn[nt.id % 4]; if (w.ch.animation.exists(cand)) cAn = cand; } catch (ex:Dynamic) {}
				}
				if (cAn != "") { try w.ch.playAnim(cAn, true) catch (ex:Dynamic) {} }
				else { try w.ch.playSingAnim(nt.id % 4, w.alt ? "-alt" : "") catch (ex:Dynamic) { try w.ch.playSingAnim(nt.id % 4) catch (e2:Dynamic) {} } }
				var tStart:Float = Conductor.getTimeForStep(nt.step);
				var tEnd:Float = Conductor.getTimeForStep(nt.step + Math.max(0, nt.susLength));
				w.holdAnim = cAn;
				w.holdLane = nt.id % 4;
				w.holdEnd = nt.susLength > 0 ? tEnd - 10 : 0;
				w.holdNext = pos + Conductor.stepCrochet;
				var e:Float = Math.min(Math.max(tStart, tEnd), tStart + 12000) + Conductor.stepCrochet * 2;
				w.endAt = w.singing ? Math.max(w.endAt, e) : e;
				w.singing = true;
			}
		}
		noteIdx++;
	}
	lastNoteT = pos;
}

function beatHit(b:Int) {
	if (winList.length == 0 || !isPlaying()) return;
	for (w in winList) {
		if (w.ch != null && !w.singing) { doDance(w.ch); }
	}
}

function update(elapsed:Float) {}

// ---------- ciclo ----------
function hideOriginals() {
	topMenuSpr.visible = false;
	topMenuSpr.active = false;
	playBackSlider.exists = false;
	for (q in quantButtons) q.exists = false;
	songPosInfo.visible = SHOW_ENGINE_INFO;
	if (SHOW_ENGINE_INFO) songPosInfo.y = TOP_H + 8;
	if (!appliedTopH) {
		// el editor reserva este alto arriba para colocar los iconos de las strumlines
		appliedTopH = true;
		try {
			topMenuSpr.bHeight = TOP_H;
			updateDisplaySprites();
		} catch (ex:Dynamic) { lastErr = "alto: " + Std.string(ex); }
	}
	// el texto del tipo de nota, a la derecha del ultimo boton del menu
	try {
		var last:Dynamic = topBtns[topBtns.length - 1];
		noteTypeText.x = last.x + last.bWidth + 12;
		noteTypeText.y = Std.int((TOP_H - noteTypeText.height) / 2);
	} catch (ex:Dynamic) {}
}

function postUpdate(elapsed:Float) {
	frameN++;
	updateLoading(elapsed);
	if (!built) {
		waited += elapsed;
		if (waited < START_DELAY) return;
		if (frameN > 5 && uiCamera != null && topMenuSpr != null && topMenu != null && gridBackdrops != null && playBackSlider != null && noteTypeText != null) {
			built = true;
			try buildBars() catch (ex:Dynamic) { lastErr = "barras: " + Std.string(ex); built = false; frameN = -600; try { FlxG.log.warn("Charter.hx barras: " + lastErr); } catch (e2:Dynamic) {} }
		}
		return;
	}
	try {
		hookInput();
		hideOriginals();
		if (lastW == 0) { lastW = FlxG.width; lastH = FlxG.height; }
		if (frameN % 30 == 0 && (FlxG.width != lastW || FlxG.height != lastH)) needRelayout = 3;
		if (needRelayout > 0) { needRelayout--; if (needRelayout == 0) doRelayout(); }

		var pos:Float = curPos();
		var len:Float = songLen();

		var s:String = fmtTime(pos) + " / " + fmtTotal(len);
		if (s != lastTime) { lastTime = s; tTime.text = s; }

		var b:String = "Beat: " + curBeat + "\nStep: " + curStep;
		if (b != lastBeat) { lastBeat = b; tBeat.text = b; }

		var diff:String = "";
		try diff = Std.string(PlayState.difficulty) catch (ex:Dynamic) {}
		var info:String = diff + "   BPM: " + Std.string(Conductor.bpm);
		if (lastErr != "") info += "\n" + lastErr.substr(0, 55);
		else if (winList.length > 0 && evInfo != "") info += "\n" + evInfo;
		if (info != lastInfo) { lastInfo = info; tInfo.text = info; }

		var r:String = fmtRemain(len - pos);
		if (r != lastRemain) { lastRemain = r; tRemain.text = r; }

		var q:String = "1/" + quant;
		if (q != lastQuant) { lastQuant = q; btnQuant.field.text = q; }

		var sp:String = Std.string(Math.round(playBackSlider.value * 100) / 100) + "x";
		if (sp != lastSpeed) { lastSpeed = sp; tSpeed.field.text = sp; }

		var pl:Bool = isPlaying();
		checkNotes(pos, pl);
		if (winList.length > 0) {
			// los eventos solo se revisan con la cancion en pausa (mientras suena no hay que gastar tiempo) y solo si cambiaron
			var subNow:Bool = FlxG.state.subState != null;
			if (!pl && frameN % 45 == 0 && !subNow) {
				var sig:Int = evSignature();
				if (sig != lastEvSig || subWas) { lastEvSig = sig; subWas = false; rebuildCharEvs(); }
			}
			if (subNow) subWas = true;
			if (frameN % 4 == 0) syncChars(pos);
			if (!pl && frameN % 20 == 10) { try preloadOne() catch (ex:Dynamic) {} }
			if (frameN % 60 == 0 && strumLines.members.length > winsMade) {
				for (i in winsMade...strumLines.members.length) { var nw:Dynamic = mkWin(i); if (nw != null) winList.push(nw); }
				winsMade = strumLines.members.length;
				winUiToTop();
				rebuildCharEvs();
			}
			if ((tintEvs.length > 0 || winList[0].ta != 0) && (pl || frameN % 6 == 0)) { for (w in winList) updateTint(w, pos); }
		}
		if (fitFrames > 0) { fitFrames--; for (w in winList) fitWin(w); }
		swBoot();
		// la vista previa se actualiza cada SW_SKIP frames mientras suena (el celular se ahoga si hace todo a 60 fps)
		swAcc += elapsed;
		if (!pl || SW_SKIP <= 1 || frameN % SW_SKIP == 0) { swUpdate(swAcc); swAcc = 0; }
		if (pl != lastPlaying) { lastPlaying = pl; btnPlay.field.text = pl ? "||" : ">"; }

		layoutTexts();
		if (frameN % (pl ? 30 : 8) == 0) { try shrinkHeader() catch (ex:Dynamic) { lastErr = "cabecera: " + Std.string(ex); } }

		var frac:Float = len > 0 ? Math.max(0, Math.min(1, pos / len)) : 0;
		progFill.scale.x = Math.max(1, FlxG.width * frac);
		progFill.updateHitbox();
		progFill.x = 0;
		progFill.y = FlxG.height - BAR_H - PROGRESS_H;
		if (knob != null) {
			knob.x = FlxG.width * frac - KNOB_R;
			knob.y = FlxG.height - BAR_H - PROGRESS_H / 2 - KNOB_R;
		}

		if (OVERLAY_HIDE && (frameN < 120 || frameN < overlayUntil || frameN % 600 == 0) && !pl) hideOverlay();
	} catch (ex:Dynamic) { lastErr = "post: " + Std.string(ex); }
}

function destroy() {
	var hibWas:Bool = false;
	if (sw == null && swHib != null) { sw = swHib; swHib = null; hibWas = true; }
	swQuit = sw != null && !hibWas;
	try swClose() catch (ex:Dynamic) {}
	unhookInput();
	for (w in winList) {
		try { if (w.ch != null) w.ch.destroy(); } catch (ex:Dynamic) {}
		try FlxG.cameras.remove(w.cam, true) catch (ex:Dynamic) {}
	}
	try tmpPt.put() catch (ex:Dynamic) {}
	poolClear();
	if (winUi != null) { try FlxG.cameras.remove(winUi, true) catch (ex:Dynamic) {} winUi = null; }
	if (ovCam != null) { try FlxG.cameras.remove(ovCam, true) catch (ex:Dynamic) {} ovCam = null; }
	try { if (ovTop != null) { FlxG.stage.removeChild(ovTop); ovTop = null; } } catch (ex:Dynamic) {}
	unstashControls();
	padHide(false);
}
