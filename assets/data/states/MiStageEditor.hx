// =====================================================================
//  MiStageEditor  -  Stage Editor tactil estilo Nova, con la interfaz de Codename
//  Se abre solo desde el Stage Editor normal (StageEditor.hx redirige aqui)
//  o a mano:  FlxG.switchState(new ModState("MiStageEditor", {stage: "miStage"}));
//  Edita stages XML de Codename (data/stages/*.xml). Props, solidos y posiciones de personajes.
// =====================================================================
import funkin.game.Character;
import funkin.game.Stage;
import funkin.backend.utils.XMLUtil;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxCamera;
import flixel.text.FlxText;
import haxe.xml.Printer;
import haxe.xml.Access;
import openfl.utils.Assets;

var C_PANEL:Int = 0xFF26262E;
var C_EDGE:Int = 0xFF14141A;
var C_PRIM:Int = 0xFF8E4CFF;
var C_PRIME:Int = 0xFFC9A6FF;
var C_DARK:Int = 0xFF4B4B58;
var C_BAR:Int = 0xFF1B1B20;
var C_RED:Int = 0xFFD23A5A;
var R:Int = 8;
var FONT_FILE:String = "Kardia-Fat-Exfontdbbb.otf";
var FONT:String = null;
var PURPLE:Int = 0xFF8E4CFF;

var W:Float = 1280;
var H:Float = 720;
var BAR_H:Float = 48;
var TBH:Float = 118;   // alto de la barra inferior (2 filas, como el panel movil de Nova)
var winL:Bool = true;  // ventana Props visible
var winR:Bool = true;  // ventana Propiedades visible
var lpG:Dynamic = null;
var rpG:Dynamic = null;
var modeBtn:Dynamic = null;
var LPX:Float = 8;
var LPW:Float = 252;
var RPX:Float = 936;
var RPW:Float = 336;

var uiCam:Dynamic = null;
var circRef:Dynamic = null;
var uiBtns:Array<Dynamic> = [];
var btnActive:Dynamic = null;
var wasDown:Bool = false;
var owner:String = "";
var toastTxt:Dynamic = null;
var toastT:Float = 0;
var collect:Array<Dynamic> = null;
var gStart:Int = 0;
var repBtns:Array<Dynamic> = [];
var holdT:Float = 0;
var repT:Float = 0;
var repFired:Bool = false;
var modal:Dynamic = null;
var modalMenu:Bool = false;
var mobTick:Int = 0;
var exitArm:Float = 0;
var exitBtn:Dynamic = null;
var kbText:String = "";
var kbTitle:String = "";
var kbCb:Dynamic = null;
var kbObj:Dynamic = null;
var kbShift:Bool = false;
var chOpts:Array<String> = [];
var chKeys:Array<String> = [];
var chCb:Dynamic = null;
var chTitle:String = "";
var chPage:Int = 0;
var chCols:Int = 2;
var chCancelTxt:String = "Cancelar";
var chCancelCb:Dynamic = null;

// ---- editor ----
var stageName:String = "";
var stagePathSave:String = "";
var doc:Dynamic = null;
var rootX:Dynamic = null;
var items:Array<Dynamic> = [];
var selIdx:Int = -1;
var listTop:Int = 0;
var tool:String = "move";
var step:Float = 10;
var stepList:Array<Float> = [1, 5, 10, 50, 100];
var stepI:Int = 2;
var tab:Int = 0;
var dirty:Bool = false;
var undoS:Array<Dynamic> = [];
var redoS:Array<Dynamic> = [];
var showAxis:Bool = true;
var showBounds:Bool = false;
var inited:Bool = false;
var stStack:Array<String> = [];
var ls:Dynamic = null;
var rp:Dynamic = null;
var fieldTxt:Array<Dynamic> = [];
var titleTxt:Dynamic = null;
var readTxt:Dynamic = null;
var toolBtns:Array<Dynamic> = [];
var stepTxt:Dynamic = null;
var selBars:Array<Dynamic> = [];
var handle:Dynamic = null;
var axisH:Dynamic = null;
var axisV:Dynamic = null;
var camMk:Array<Dynamic> = [];
var boundBars:Array<Dynamic> = [];
var guideCross:Dynamic = null;

// canvas
var cvMode:Int = 0;
var cvX:Float = 0;
var cvY:Float = 0;
var cvMoved:Bool = false;
var cvTarget:Int = -1;
var cvStart:Dynamic = null;
var cvAx:Float = 0;
var cvAy:Float = 0;
var pinchD:Float = 0;
var pinchZ:Float = 1;

var CHAR_KINDS:Array<String> = ["bf", "dad", "gf"];
var BLENDS:Array<String> = ["(ninguno)", "add", "multiply", "screen", "overlay", "hardlight", "lighten", "darken", "difference", "invert", "subtract", "layer"];
var COLNAMES:Array<String> = ["Blanco", "Negro", "Rojo", "Verde", "Azul", "Amarillo", "Cian", "Magenta", "Naranja", "Gris"];
var COLVALS:Array<String> = ["#FFFFFF", "#000000", "#FF0000", "#00FF00", "#0000FF", "#FFFF00", "#00FFFF", "#FF00FF", "#FF8800", "#808080"];

function fpsHide(hide:Bool) {
	try {
		var fc:Dynamic = Type.resolveClass("funkin.backend.system.framerate.Framerate");
		if (fc == null) return;
		for (n in ["fpsCounter", "memoryCounter", "codenameBuildField"]) {
			try { var o:Dynamic = Reflect.getProperty(fc, n); if (o != null) o.visible = !hide; } catch (ex:Dynamic) {}
		}
	} catch (ex:Dynamic) {}
}

function hideMobile() {
	try {
		var bad:Array<String> = ["mobile", "touchbutton", "virtualpad", "backbutton", "hitbox", "joystick", "touchpad", "controls", "dpad"];
		var lst:Array<Dynamic> = [];
		for (m in members) { if (m != null) lst.push(m); }
		var g:Dynamic = FlxG.game;
		if (g != null) { for (k in 0...g.numChildren) { lst.push(g.getChildAt(k)); } }
		for (o in lst) {
			var cn:String = "";
			try cn = Type.getClassName(Type.getClass(o)).toLowerCase() catch (ex:Dynamic) {}
			for (b in bad) {
				if (cn.indexOf(b) >= 0) { try { o.visible = false; o.alpha = 0; try o.exists = false catch (e2:Dynamic) {} } catch (ex:Dynamic) {} }
			}
		}
	} catch (ex:Dynamic) {}
}

function circle():Dynamic {
	if (circRef != null) return circRef;
	var d:Int = R * 2;
	var s = new FlxSprite(0, 0);
	s.makeGraphic(d, d, 0x00000000, true);
	var bd:Dynamic = s.pixels;
	for (yy in 0...d) {
		for (xx in 0...d) {
			var dx:Float = xx + 0.5 - R;
			var dy:Float = yy + 0.5 - R;
			var a:Float = Math.max(0, Math.min(1, R - Math.sqrt(dx * dx + dy * dy) + 0.5));
			if (a > 0) bd.setPixel32(xx, yy, (Std.int(a * 255) << 24) | 0xFFFFFF);
		}
	}
	s.pixels = bd;
	s.dirty = true;
	circRef = s;
	return s;
}

function rect(x:Float, y:Float, w:Float, h:Float, c:Int):Dynamic {
	var s = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFFFFFFFF);
	s.color = c;
	s.scale.set(w, h);
	s.updateHitbox();
	s.setPosition(x, y);
	s.cameras = [uiCam];
	s.scrollFactor.set(0, 0);
	add(s);
	if (collect != null) collect.push(s);
	return s;
}

function rr(x:Float, y:Float, w:Float, h:Float, c:Int):Array<Dynamic> {
	var out:Array<Dynamic> = [];
	out.push(rect(x + R, y, w - 2 * R, h, c));
	out.push(rect(x, y + R, w, h - 2 * R, c));
	var d:Float = R * 2;
	for (p in [[x, y], [x + w - d, y], [x, y + h - d], [x + w - d, y + h - d]]) {
		var cs = new FlxSprite(p[0], p[1]);
		cs.loadGraphicFromSprite(circle());
		cs.color = c;
		cs.cameras = [uiCam];
		cs.scrollFactor.set(0, 0);
		add(cs);
		if (collect != null) collect.push(cs);
		out.push(cs);
	}
	return out;
}

function panel(x:Float, y:Float, w:Float, h:Float) {
	rr(x, y, w, h, C_EDGE);
	rr(x + 2, y + 2, w - 4, h - 4, C_PANEL);
}

function label(x:Float, y:Float, w:Float, s:String, size:Int, align:String):Dynamic {
	var t = new FlxText(x, y, w, s, size);
	t.setFormat(FONT, size, 0xFFFFFFFF, align);
	t.cameras = [uiCam];
	t.scrollFactor.set(0, 0);
	add(t);
	if (collect != null) collect.push(t);
	return t;
}

function dark(c:Int, amt:Float):Int {
	var r:Int = Std.int(((c >> 16) & 0xFF) * (1 - amt));
	var g:Int = Std.int(((c >> 8) & 0xFF) * (1 - amt));
	var b:Int = Std.int((c & 0xFF) * (1 - amt));
	return 0xFF000000 | (r << 16) | (g << 8) | b;
}

// boton: [x, y, w, h, cb, borde, relleno, texto, prim, colorRelleno]
function mkBtnX(x:Float, y:Float, w:Float, h:Float, text:String, cb:Dynamic, borderC:Int, fillC:Int, fs:Int):Array<Dynamic> {
	var border:Array<Dynamic> = rr(x, y, w, h, borderC);
	var fill:Array<Dynamic> = rr(x + 2, y + 2, w - 4, h - 4, fillC);
	var hl = rect(x + 6, y + 3, w - 12, 2, 0xFFFFFFFF);
	hl.alpha = 0.16;
	var t = label(x, y + (h - fs - 4) / 2, w, text, fs, "center");
	var b:Array<Dynamic> = [x, y, w, h, cb, border, fill, t, false, fillC];
	uiBtns.push(b);
	return b;
}

function mkBtn(x:Float, y:Float, w:Float, h:Float, text:String, cb:Dynamic, prim:Bool):Array<Dynamic> {
	var fs:Int = (w <= 60 && text.length > 1) ? 13 : 18;
	if (text.length > 12) fs = 15;
	var b:Array<Dynamic> = mkBtnX(x, y, w, h, text, cb, prim ? C_PRIME : C_EDGE, prim ? C_PRIM : C_DARK, fs);
	b[8] = prim;
	return b;
}

function paintBtn(b:Array<Dynamic>, c:Int) {
	b[9] = c;
	for (s in b[6]) s.color = c;
}

function btnColor(b:Array<Dynamic>, pressed:Bool) {
	var base:Int = b[9];
	var f:Int = pressed ? dark(base, 0.3) : base;
	for (s in b[6]) s.color = f;
}

function btnText(b:Array<Dynamic>, s:String) {
	b[7].text = s;
}

function toast(s:String) {
	if (toastTxt == null) return;
	toastTxt.text = s;
	toastTxt.visible = true;
	toastTxt.exists = true;
	toastT = 2.4;
}

function ptr():Array<Dynamic> {
	try {
		var tl:Dynamic = FlxG.touches.list;
		if (tl != null && tl.length > 0) {
			var t:Dynamic = tl[0];
			for (tt in tl) { if (tt != null && tt.pressed == true) { t = tt; break; } }
			if (t.pressed != true) { for (tt in tl) { if (tt != null && tt.justReleased == true) { t = tt; break; } } }
			var tp:Dynamic = t.getScreenPosition(uiCam);
			var out:Array<Dynamic> = [tp.x, tp.y, t.pressed == true];
			try tp.put() catch (ex:Dynamic) {}
			return out;
		}
	} catch (ex:Dynamic) {}
	var mp:Dynamic = FlxG.mouse.getScreenPosition(uiCam);
	var mo:Array<Dynamic> = [mp.x, mp.y, FlxG.mouse.pressed];
	try mp.put() catch (ex:Dynamic) {}
	return mo;
}

// posiciones de todos los dedos apretados
function touchPts():Array<Dynamic> {
	var out:Array<Dynamic> = [];
	try {
		for (t in FlxG.touches.list) {
			if (t != null && t.pressed == true) {
				var p:Dynamic = t.getScreenPosition(uiCam);
				out.push([p.x, p.y]);
				try p.put() catch (ex:Dynamic) {}
			}
		}
	} catch (ex:Dynamic) {}
	return out;
}

function inRect(x:Float, y:Float, rx:Float, ry:Float, rw:Float, rh:Float):Bool {
	return x >= rx && x <= rx + rw && y >= ry && y <= ry + rh;
}

function r2(v:Float):Float {
	return Math.round(v * 100) / 100;
}

function fs(v:Float):String {
	return Std.string(r2(v));
}

// ---- grupos de objetos (para armar y quitar paneles) ----
function gNew():Dynamic {
	return {objs: [], btns: []};
}

function gBegin(g:Dynamic) {
	gStart = uiBtns.length;
	collect = g.objs;
}

function gEnd(g:Dynamic) {
	collect = null;
	g.btns = uiBtns.slice(gStart);
}

function gClear(g:Dynamic) {
	if (g == null) return;
	for (o in g.objs) { try { remove(o, true); o.destroy(); } catch (ex:Dynamic) {} }
	for (b in g.btns) { uiBtns.remove(b); repBtns.remove(b); }
	g.objs = [];
	g.btns = [];
}

// =====================================================================
//  create / update
function openChooser(title:String, opts:Array<String>, cb:Dynamic, cols:Int, cancelTxt:String, cancelCb:Dynamic) {
	chTitle = title;
	chOpts = opts;
	chCb = cb;
	chCols = cols;
	chPage = 0;
	chCancelTxt = cancelTxt;
	chCancelCb = cancelCb;
	chBuild();
}

function chBuild() {
	closeModal();
	var g:Dynamic = gNew();
	gBegin(g);
	var pw:Float = 560;
	var px:Float = (W - pw) / 2;
	var py:Float = 40;
	var ph:Float = H - 80;
	rect(0, 0, W, H, 0xFF000000).alpha = 0.55;
	panel(px, py, pw, ph);
	label(px + 16, py + 12, pw - 32, chTitle, 24, "left");
	var rows:Int = 7;
	var per:Int = rows * chCols;
	var cw:Float = (pw - 32 - (chCols - 1) * 8) / chCols;
	var n:Int = chOpts.length;
	var pages:Int = Std.int(Math.max(1, Math.ceil(n / per)));
	if (chPage >= pages) chPage = pages - 1;
	for (j in 0...per) {
		var idx:Int = chPage * per + j;
		if (idx >= n) break;
		var cx:Float = px + 16 + (j % chCols) * (cw + 8);
		var cy:Float = py + 56 + Std.int(j / chCols) * 62;
		chOptBtn(cx, cy, cw, 54, idx);
	}
	var by:Float = py + ph - 64;
	mkBtn(px + 16, by, 120, 52, "< Ant.", function() { if (chPage > 0) { chPage--; chBuild(); } }, false);
	label(px + 140, by + 14, pw - 280, (chPage + 1) + " / " + pages, 20, "center");
	mkBtn(px + pw - 136, by, 120, 52, "Sig. >", function() { if (chPage < pages - 1) { chPage++; chBuild(); } }, false);
	var cb:Array<Dynamic> = mkBtn(px + pw / 2 - 70, by - 62, 140, 52, chCancelTxt, function() { var f:Dynamic = chCancelCb; closeModal(); if (f != null) f(); }, false);
	gEnd(g);
	modal = g;
	modalMenu = false;
}

function chOptBtn(x:Float, y:Float, w:Float, h:Float, idx:Int) {
	mkBtn(x, y, w, h, chOpts[idx], function() {
		var f:Dynamic = chCb;
		closeModal();
		if (f != null) f(idx);
	}, false);
}

function closeModal() {
	if (modal != null) {
		var g:Dynamic = modal;
		modal = null;
		modalMenu = false;
		gClear(g);
	}
}

// =====================================================================
//  cargar personaje
function askText(title:String, init:String, cb:Dynamic) {
	kbTitle = title;
	kbText = init;
	kbCb = cb;
	kbShift = false;
	kbBuild();
}

function kbBuild() {
	closeModal();
	var g:Dynamic = gNew();
	gBegin(g);
	var pw:Float = 700;
	var px:Float = (W - pw) / 2;
	var py:Float = 70;
	rect(0, 0, W, H, 0xFF000000).alpha = 0.6;
	panel(px, py, pw, 470);
	label(px + 16, py + 12, pw - 32, kbTitle, 22, "left");
	rr(px + 16, py + 50, pw - 32, 54, C_EDGE);
	rr(px + 18, py + 52, pw - 36, 50, 0xFF0B0B10);
	kbObj = label(px + 28, py + 62, pw - 56, kbText + "|", 26, "left");
	var rows:Array<String> = ["1234567890", "qwertyuiop", "asdfghjkl_", "zxcvbnm-."];
	for (r in 0...rows.length) {
		var row:String = rows[r];
		var rw:Float = row.length * 64;
		var sx:Float = px + (pw - rw) / 2;
		for (c in 0...row.length) kbKey(sx + c * 64, py + 118 + r * 62, row.substr(c, 1));
	}
	var by:Float = py + 118 + 4 * 62 + 8;
	mkBtn(px + 16, by, 120, 54, kbShift ? "abc" : "ABC", function() { kbShift = !kbShift; kbBuild(); }, false);
	mkBtn(px + 142, by, 120, 54, "<-", function() { if (kbText.length > 0) { kbText = kbText.substr(0, kbText.length - 1); kbObj.text = kbText + "|"; } }, false);
	mkBtn(px + 268, by, 130, 54, "Cancelar", function() { closeModal(); }, false);
	mkBtn(px + pw - 150, by, 134, 54, "Aceptar", function() { var f:Dynamic = kbCb; var t:String = kbText; closeModal(); if (f != null && t != "") f(t); }, true);
	gEnd(g);
	modal = g;
	modalMenu = false;
}

function kbKey(x:Float, y:Float, c:String) {
	var shown:String = (kbShift && c.length == 1) ? c.toUpperCase() : c;
	mkBtn(x, y, 58, 54, shown, function() { if (kbText.length < 40) { kbText += shown; kbObj.text = kbText + "|"; } }, false);
}

// =====================================================================
//  guardar como / nuevo personaje
// =====================================================================
function cleanName(t:String):String {
	var o:String = "";
	for (i in 0...t.length) {
		var c:String = t.substr(i, 1);
		if (c == " ") c = "-";
		o += c;
	}
	return o;
}
// =====================================================================
//  create / update
// =====================================================================
function create() {
	W = FlxG.width;
	H = FlxG.height;
	RPX = W - RPW - 8;
	fpsHide(true);
	hideMobile();
	try { var fp:String = Paths.font(FONT_FILE); if (Assets.exists(fp)) FONT = fp; } catch (ex:Dynamic) {}
	try FlxG.mouse.visible = true catch (ex:Dynamic) {}
	FlxG.camera.bgColor = 0xFF272833;
	uiCam = new FlxCamera();
	uiCam.bgColor = 0x00000000;
	FlxG.cameras.add(uiCam, false);
	toastTxt = label(280, H - TBH - 40, 640, " ", 20, "center");
	toastTxt.visible = false;
	toastTxt.exists = false;
	buildGuides();
	buildUi();
	inited = true;
	var nm:String = "";
	try { if (data != null && data.stage != null) nm = Std.string(data.stage); } catch (ex:Dynamic) {}
	if (nm != "") stageLoad(nm);
	else stageOpen(false);
}

function destroy() {
	fpsHide(false);
}

function update(elapsed:Float) {
	mobTick++;
	if (mobTick % 20 == 0) hideMobile();
	var pt:Array<Dynamic> = ptr();
	var down:Bool = pt[2];
	var edge:Bool = down && !wasDown;
	var rel:Bool = !down && wasDown;
	wasDown = down;
	if (toastT > 0) {
		toastT -= elapsed;
		if (toastT <= 0 && toastTxt != null) { toastTxt.visible = false; toastTxt.exists = false; }
	}
	if (exitArm > 0) {
		exitArm -= elapsed;
		if (exitArm <= 0 && exitBtn != null) btnText(exitBtn, "Salir");
	}
	if (edge && owner == "") {
		var hit:Array<Dynamic> = null;
		for (i in 0...uiBtns.length) {
			var b:Array<Dynamic> = uiBtns[uiBtns.length - 1 - i];
			if (modal != null && modal.btns.indexOf(b) < 0) continue;
			if (modal == null && btnHidden(b)) continue;
			if (inRect(pt[0], pt[1], b[0], b[1], b[2], b[3])) { hit = b; break; }
		}
		if (hit != null) {
			owner = "btn";
			btnActive = hit;
			btnColor(hit, true);
			holdT = 0;
			repT = 0;
			repFired = false;
		} else if (modal != null) {
			if (modalMenu) closeModal();
			owner = "dead";
		}
	}
	if (owner == "btn" && btnActive != null && down && repBtns.indexOf(btnActive) >= 0) {
		holdT += elapsed;
		if (holdT > 0.45) {
			repT += elapsed;
			while (repT > 0.07) {
				repT -= 0.07;
				repFired = true;
				try btnActive[4]() catch (ex:Dynamic) {}
			}
		}
	}
	if (owner == "btn" && rel) {
		var ab:Array<Dynamic> = btnActive;
		owner = "";
		btnActive = null;
		btnColor(ab, false);
		if (!repFired && inRect(pt[0], pt[1], ab[0], ab[1], ab[2], ab[3])) {
			try ab[4]() catch (ex:Dynamic) { toast("error: " + Std.string(ex).substr(0, 70)); }
		}
	}
	if (owner == "dead" && rel) owner = "";
	if (inited && doc != null && modal == null) {
		canvasInput(pt, down, edge, rel);
	}
	if (inited && doc != null) {
		viewTick();
		hudTick();
	}
}

// =====================================================================
//  guias del mundo
// =====================================================================
function bar(c:Int, a:Float):Dynamic {
	var s:Dynamic = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFFFFFFFF);
	s.color = c;
	s.alpha = a;
	s.visible = false;
	add(s);
	return s;
}

function buildGuides() {
	axisH = bar(0xFF6C6F86, 0.55);
	axisV = bar(0xFF6C6F86, 0.55);
	for (i in 0...4) selBars.push(bar(0xFFFFE040, 1));
	handle = bar(0xFFFFE040, 1);
	for (i in 0...2 * 3) camMk.push(bar(i < 2 ? 0xFF35D0F0 : (i < 4 ? 0xFFFF6A6A : 0xFF6AFF8A), 1));
	for (i in 0...12) boundBars.push(bar(i < 4 ? 0xFF35D0F0 : (i < 8 ? 0xFFFF6A6A : 0xFF6AFF8A), 0.9));
	guideCross = bar(0xFFFFFFFF, 0.8);
}

function barsRect(arr:Array<Dynamic>, o:Int, x:Float, y:Float, w:Float, h:Float, th:Float) {
	var r:Array<Array<Float>> = [[x, y, w, th], [x, y + h - th, w, th], [x, y, th, h], [x + w - th, y, th, h]];
	for (i in 0...4) {
		var s:Dynamic = arr[o + i];
		s.visible = true;
		s.scale.set(r[i][2], r[i][3]);
		s.updateHitbox();
		s.setPosition(r[i][0], r[i][1]);
	}
}

function bringGuidesTop() {
	var top:Array<Dynamic> = [axisH, axisV, guideCross, handle];
	for (b in selBars) top.push(b);
	for (b in camMk) top.push(b);
	for (b in boundBars) top.push(b);
	for (o in top) { if (o != null) { remove(o, true); add(o); } }
}

function dispRect(s:Dynamic):Array<Float> {
	var fw:Float = Math.abs(s.frameWidth * s.scale.x);
	var fh:Float = Math.abs(s.frameHeight * s.scale.y);
	if (fw < 1 || s.frameWidth <= 0) { fw = s.width; fh = s.height; }
	var cx:Float = s.x + s.width / 2;
	var cy:Float = s.y + s.height / 2;
	return [cx - fw / 2, cy - fh / 2, fw, fh];
}

function camPoint(it:Dynamic):Array<Float> {
	var o:Dynamic = it.obj;
	try {
		var cp:Dynamic = o.getCameraPosition();
		var r:Array<Float> = [cp.x, cp.y];
		try cp.put() catch (ex:Dynamic) {}
		return r;
	} catch (ex:Dynamic) {}
	var rr0:Array<Float> = dispRect(o);
	return [rr0[0] + rr0[2] / 2 + nf(it.node, "camxoffset", 0), rr0[1] + rr0[3] / 2 + nf(it.node, "camyoffset", 0)];
}

function viewTick() {
	var cam:Dynamic = FlxG.camera;
	var z:Float = cam.zoom;
	var th:Float = 2 / z;
	axisH.visible = showAxis;
	axisV.visible = showAxis;
	if (showAxis) {
		axisH.scale.set(40000, th);
		axisH.updateHitbox();
		axisH.setPosition(-20000, -th / 2);
		axisV.scale.set(th, 40000);
		axisV.updateHitbox();
		axisV.setPosition(-th / 2, -20000);
	}
	var it:Dynamic = selIdx >= 0 && selIdx < items.length ? items[selIdx] : null;
	if (it != null && it.obj != null) {
		var s:Dynamic = it.obj;
		var r:Array<Float> = dispRect(s);
		for (b in selBars) b.scrollFactor.set(s.scrollFactor.x, s.scrollFactor.y);
		handle.scrollFactor.set(s.scrollFactor.x, s.scrollFactor.y);
		barsRect(selBars, 0, r[0], r[1], r[2], r[3], th * 1.5);
		var hs:Float = 14 / z;
		handle.visible = it.kind == "spr";
		handle.scale.set(hs, hs);
		handle.updateHitbox();
		handle.setPosition(r[0] + r[2] - hs / 2, r[1] + r[3] - hs / 2);
	} else {
		for (b in selBars) b.visible = false;
		handle.visible = false;
	}
	// camaras de los personajes
	var n:Int = 0;
	for (k in 0...3) {
		var cm0:Dynamic = camMk[k * 2];
		var cm1:Dynamic = camMk[k * 2 + 1];
		var ch:Dynamic = null;
		for (q in items) { if (q.kind == CHAR_KINDS[k]) { ch = q; break; } }
		var show:Bool = ch != null && (showBounds || (it != null && it == ch));
		if (show) {
			var cp:Array<Float> = camPoint(ch);
			var s2:Float = 10 / z;
			cm0.visible = true; cm1.visible = true;
			cm0.scale.set(s2 * 2, th * 1.5); cm0.updateHitbox(); cm0.setPosition(cp[0] - s2, cp[1] - th * 0.75);
			cm1.scale.set(th * 1.5, s2 * 2); cm1.updateHitbox(); cm1.setPosition(cp[0] - th * 0.75, cp[1] - s2);
			for (j in 0...4) boundBars[k * 4 + j].visible = false;
			if (showBounds) {
				var zz:Float = nf(rootX, "zoom", 1);
				var bw:Float = W / Math.max(0.05, zz);
				var bh:Float = H / Math.max(0.05, zz);
				barsRect(boundBars, k * 4, cp[0] - bw / 2, cp[1] - bh / 2, bw, bh, th);
			}
		} else {
			cm0.visible = false; cm1.visible = false;
			for (j in 0...4) boundBars[k * 4 + j].visible = false;
		}
	}
	var sc:Dynamic = guideCross;
	sc.visible = showAxis && rootX != null && (rootX.exists("startCamPosX") || rootX.exists("startCamPosY"));
	if (sc.visible) {
		sc.scale.set(18 / z, 18 / z);
		sc.updateHitbox();
		sc.setPosition(nf(rootX, "startCamPosX", 0) - 9 / z, nf(rootX, "startCamPosY", 0) - 9 / z);
	}
}

function hudTick() {
	if (titleTxt != null) titleTxt.text = stageName + (dirty ? " *" : "");
	if (readTxt != null) {
		var it:Dynamic = selIdx >= 0 && selIdx < items.length ? items[selIdx] : null;
		readTxt.text = it == null ? "zoom " + fs(FlxG.camera.zoom) : "X: " + fs(nf(it.node, "x", 0)) + " | Y: " + fs(nf(it.node, "y", 0));
	}
	if (mobTick % 15 == 0) fieldsRefresh();
}

// =====================================================================
//  xml helpers
// =====================================================================
function nf(node:Dynamic, att:String, def:Float):Float {
	try {
		if (node != null && node.exists(att)) {
			var v:Float = Std.parseFloat(node.get(att));
			if (!Math.isNaN(v)) return v;
		}
	} catch (ex:Dynamic) {}
	return def;
}

function ns(node:Dynamic, att:String, def:String):String {
	try { if (node != null && node.exists(att)) return Std.string(node.get(att)); } catch (ex:Dynamic) {}
	return def;
}

function nb(node:Dynamic, att:String, def:Bool):Bool {
	try { if (node != null && node.exists(att)) return Std.string(node.get(att)) == "true"; } catch (ex:Dynamic) {}
	return def;
}

function kindOf(n:String):String {
	if (n == "sprite" || n == "spr" || n == "sparrow") return "spr";
	if (n == "box" || n == "solid") return "solid";
	if (n == "boyfriend" || n == "bf" || n == "player") return "bf";
	if (n == "dad" || n == "opponent") return "dad";
	if (n == "girlfriend" || n == "gf") return "gf";
	return "";
}

function parentFolder():String {
	var f:String = ns(rootX, "folder", "");
	if (f != "" && f.substr(f.length - 1) != "/") f += "/";
	return f;
}

function snapshot():String {
	try return Printer.print(doc, true) catch (ex:Dynamic) {}
	return "";
}

function applyAtt(it:Dynamic) {
	var s:Dynamic = it.obj;
	var n:Dynamic = it.node;
	if (s == null) return;
	if (it.kind == "spr" || it.kind == "solid") {
		s.x = nf(n, "x", 0);
		s.y = nf(n, "y", 0);
		var sc:Float = nf(n, "scale", 1);
		s.scale.set(nf(n, "scalex", sc), nf(n, "scaley", sc));
		if (nb(n, "updateHitbox", false)) s.updateHitbox();
		var sf:Float = nf(n, "scroll", 1);
		s.scrollFactor.set(nf(n, "scrollx", sf), nf(n, "scrolly", sf));
		s.alpha = it.vis ? nf(n, "alpha", 1) : 0;
		s.angle = nf(n, "angle", 0);
		s.flipX = nb(n, "flipX", false);
		s.flipY = nb(n, "flipY", false);
		try s.antialiasing = nb(n, "antialiasing", true) catch (ex:Dynamic) {}
		if (it.kind == "solid") {
			try { s.color = colorOf(ns(n, "color", "#FFFFFF")); s.scale.set(nf(n, "width", 100), nf(n, "height", 100)); s.updateHitbox(); } catch (ex:Dynamic) {}
		} else if (n.exists("color")) {
			try s.color = colorOf(ns(n, "color", "#FFFFFF")) catch (ex:Dynamic) {}
		}
	} else {
		var x:Float = nf(n, "x", it.kind == "bf" ? 770 : (it.kind == "dad" ? 100 : 400));
		var y:Float = nf(n, "y", it.kind == "gf" ? 130 : 100);
		var cox:Float = 0;
		var coy:Float = 0;
		try { cox = s.charOffset.x; coy = s.charOffset.y; } catch (ex:Dynamic) {}
		s.setPosition(x + cox, y + coy);
		s.alpha = it.vis ? nf(n, "alpha", 1) : 0;
	}
}

function colorOf(t:String):Int {
	var h:String = StringTools.replace(StringTools.replace(t, "#", ""), "0x", "");
	var v:Null<Int> = Std.parseInt("0x" + h);
	if (v == null) return 0xFFFFFFFF;
	return 0xFF000000 | (v & 0xFFFFFF);
}

function makeObj(it:Dynamic) {
	var n:Dynamic = it.node;
	var s:Dynamic = null;
	try {
		if (it.kind == "spr") {
			s = XMLUtil.createSpriteFromXML(new Access(n), parentFolder(), 2);
		} else if (it.kind == "solid") {
			s = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFFFFFFFF);
		} else {
			var nm:String = it.kind == "bf" ? "bf" : (it.kind == "dad" ? "dad" : "gf");
			try {
				s = new Character(0, 0, nm, it.kind == "bf");
				try s.playAnim("idle", true) catch (ex:Dynamic) {}
			} catch (ex:Dynamic) {
				s = new FlxSprite(0, 0).makeGraphic(160, 300, it.kind == "bf" ? 0xFF3A7BFF : (it.kind == "dad" ? 0xFFFF4A6A : 0xFF3AD16A));
				s.alpha = 0.6;
			}
		}
	} catch (ex:Dynamic) {
		trace("[MiStageEditor] sprite fallo: " + Std.string(ex) + " folder=" + parentFolder());
		s = null;
		try {
			var im:String = parentFolder() + ns(n, "sprite", "");
			var g:Dynamic = Paths.image(im);
			if (g != null && Assets.exists(g)) {
				s = new FlxSprite(0, 0);
				s.loadGraphic(g);
				try { var fx:Float = Std.parseFloat(ns(n, "x", "0")); var fy:Float = Std.parseFloat(ns(n, "y", "0")); s.x = fx; s.y = fy; } catch (e2:Dynamic) {}
			}
		} catch (e3:Dynamic) { s = null; }
		if (s == null) {
		s = new FlxSprite(0, 0).makeGraphic(120, 120, 0xFFFF00FF);
		s.alpha = 0.5;
		}
		toast("no pude cargar " + ns(n, "sprite", ns(n, "name", "?")));
	}
	it.obj = s;
	add(s);
	applyAtt(it);
}

function dropObj(it:Dynamic) {
	if (it.obj != null) { try { remove(it.obj, true); it.obj.destroy(); } catch (ex:Dynamic) {} it.obj = null; }
}

function rebuildItem(it:Dynamic) {
	var idx:Int = items.indexOf(it);
	dropObj(it);
	makeObj(it);
	relayer();
}

function relayer() {
	for (it in items) { if (it.obj != null) { remove(it.obj, true); add(it.obj); } }
	bringGuidesTop();
}

function clearItems() {
	for (it in items) dropObj(it);
	items = [];
	selIdx = -1;
}

function parseItems() {
	clearItems();
	for (e in rootX.elements()) {
		var k:String = kindOf(e.nodeName);
		if (k == "") continue;
		var nm:String = ns(e, "name", k == "spr" || k == "solid" ? "(" + e.nodeName + ")" : k);
		var it:Dynamic = {node: e, kind: k, obj: null, vis: true};
		items.push(it);
	}
	for (it in items) makeObj(it);
	relayer();
}

function itName(it:Dynamic):String {
	if (it.kind == "spr" || it.kind == "solid") return ns(it.node, "name", "(sin nombre)");
	return it.kind == "bf" ? "[ Jugador ]" : (it.kind == "dad" ? "[ Oponente ]" : "[ Espectador ]");
}

// =====================================================================
//  deshacer / rehacer
// =====================================================================
function pushUndo(e:Dynamic) {
	undoS.push(e);
	if (undoS.length > 100) undoS.shift();
	redoS = [];
	dirty = true;
}

function setAtt(it:Dynamic, att:String, val:String, ?record:Bool) {
	var old:String = it.node.exists(att) ? Std.string(it.node.get(att)) : null;
	if (old == val) return;
	if (val == null) it.node.remove(att); else it.node.set(att, val);
	if (record != false) pushUndo({t: "att", node: it.node, att: att, old: old, nw: val});
	applyAtt(it);
}

function setNum(it:Dynamic, att:String, v:Float, ?record:Bool) {
	setAtt(it, att, Std.string(r2(v)), record);
}

function itemOfNode(n:Dynamic):Dynamic {
	for (it in items) { if (it.node == n) return it; }
	return null;
}

function doUndo() {
	if (undoS.length == 0) { toast("nada que deshacer"); return; }
	var e:Dynamic = undoS.pop();
	redoS.push(e);
	revert(e, true);
}

function doRedo() {
	if (redoS.length == 0) { toast("nada que rehacer"); return; }
	var e:Dynamic = redoS.pop();
	undoS.push(e);
	revert(e, false);
}

function revert(e:Dynamic, back:Bool) {
	dirty = true;
	if (e.t == "att") {
		var v:String = back ? e.old : e.nw;
		if (v == null) e.node.remove(e.att); else e.node.set(e.att, v);
		var it:Dynamic = itemOfNode(e.node);
		if (it != null) { if (e.att == "sprite" || e.att == "blend" || e.att == "type") rebuildItem(it); else applyAtt(it); }
		fieldsRefresh();
	} else if (e.t == "multi") {
		var lst:Array<Dynamic> = e.list;
		for (q in lst) { var v2:String = back ? q.old : q.nw; if (v2 == null) q.node.remove(q.att); else q.node.set(q.att, v2); }
		for (q in lst) { var it2:Dynamic = itemOfNode(q.node); if (it2 != null) applyAtt(it2); }
		fieldsRefresh();
	} else {
		loadXmlText(back ? e.before : e.after, true);
	}
}

function structChange(before:String) {
	pushUndo({t: "xml", before: before, after: snapshot()});
}

function loadXmlText(txt:String, keepSel:Bool) {
	var s0:Int = selIdx;
	doc = Xml.parse(txt);
	rootX = doc.firstElement();
	parseItems();
	selIdx = keepSel && s0 < items.length ? s0 : -1;
	listBuild();
	rpBuild();
}

// =====================================================================
//  interfaz
// =====================================================================
function iconBtn(x:Float, y:Float, w:Float, h:Float, icon:String, cb:Dynamic, prim:Bool):Array<Dynamic> {
	var b:Array<Dynamic> = mkBtn(x, y, w, h, "", cb, prim);
	try {
		var sp:Dynamic = new FlxSprite(0, 0);
		sp.loadGraphic(Paths.image("stageeditor/" + icon));
		var sz:Float = Math.min(w, h) - 14;
		sp.setGraphicSize(Std.int(sz), Std.int(sz));
		sp.updateHitbox();
		sp.setPosition(x + (w - sz) / 2, y + (h - sz) / 2);
		sp.cameras = [uiCam];
		sp.scrollFactor.set(0, 0);
		add(sp);
		if (collect != null) collect.push(sp);
	} catch (ex:Dynamic) { btnText(b, icon.substr(0, 3)); }
	return b;
}

function buildUi() {
	rect(0, 0, W, BAR_H, C_BAR);
	rect(0, BAR_H - 1, W, 1, 0xFF3A3A46);
	rect(0, BAR_H - 3, W, 2, PURPLE);
	var defs:Array<String> = ["Archivo", "Editar", "Ventanas", "Ver", "Insertar", "Ayuda"];
	var x:Float = 6;
	for (i in 0...defs.length) {
		menuBtn(x, 4, 104, 40, defs[i], i);
		x += 108;
	}
	titleTxt = label(x + 10, 13, W - x - 220, "", 18, "left");
	mkBtn(W - 96, 4, 90, 40, "Guardar", function() { saveStage(); }, true);
	exitBtn = mkBtn(W - 196, 4, 90, 40, "Salir", function() { exitEd(false); }, false);
	// ventana izquierda (capas / props)
	lpG = gNew();
	gBegin(lpG);
	panel(LPX, 54, LPW, H - 62);
	label(LPX + 12, 60, 150, "Props", 20, "left");
	gEnd(lpG);
	// ventana derecha (propiedades)
	rpG = gNew();
	gBegin(rpG);
	panel(RPX, 54, RPW, H - 62);
	mkBtn(RPX + 8, 62, 158, 36, "Prop", function() { tab = 0; tabPaint(); rpBuild(); }, false);
	mkBtn(RPX + 170, 62, 158, 36, "Stage", function() { tab = 1; tabPaint(); rpBuild(); }, false);
	gEnd(rpG);
	tabPaint();
	// barra inferior (2 filas: panel rapido tipo Nova + herramientas)
	var tx:Float = LPX + LPW + 8;
	var tw:Float = RPX - 8 - tx;
	rect(tx, H - TBH, tw, TBH, C_BAR);
	rect(tx, H - TBH, tw, 2, PURPLE);
	var y1:Float = H - TBH + 8;
	modeBtn = mkBtn(tx + 8, y1, 56, 46, "MOV", function() { cycleTool(); }, false);
	var qx:Float = tx + 68;
	var qn:Array<String> = ["S", "H", "R", "X", "1", "2", "3", "Z", "Y"];
	var qc:Array<Int> = [0xFF2A7A2A, C_DARK, 0xFF7A4A2A, 0xFFAA2222, 0xFF4A90D9, 0xFF7A4AD9, 0xFFD94A90, C_DARK, C_DARK];
	var qf:Array<Dynamic> = [
		function() { saveStage(); }, function() { toggleWins(); }, function() { viewStageZoom(); }, function() { delItem(); },
		function() { viewFrom("bf"); }, function() { viewFrom("dad"); }, function() { viewFrom("gf"); },
		function() { doUndo(); }, function() { doRedo(); }
	];
	for (i in 0...qn.length) mkBtnX(qx + i * 48, y1, 44, 46, qn[i], qf[i], C_EDGE, qc[i], 18);
	readTxt = label(qx + qn.length * 48 + 4, y1 + 14, tw - (qx - tx) - qn.length * 48 - 8, "", 15, "left");
	var by:Float = H - 54;
	var tn:Array<String> = ["move", "scale", "rot", "view"];
	var ti:Array<String> = ["mover", "escalar", "rotar", "camara"];
	toolBtns = [];
	for (i in 0...4) {
		var key:String = tn[i];
		toolBtns.push(iconBtn(tx + 8 + i * 58, by, 54, 46, ti[i], function() { tool = key; toolPaint(); }, false));
	}
	toolPaint();
	mkBtn(tx + 246, by, 40, 46, "-", function() { stepI = Std.int(Math.max(0, stepI - 1)); step = stepList[stepI]; stepTxt.text = Std.string(step); }, false);
	stepTxt = label(tx + 288, by + 12, 44, Std.string(step), 20, "center");
	mkBtn(tx + 334, by, 40, 46, "+", function() { stepI = Std.int(Math.min(stepList.length - 1, stepI + 1)); step = stepList[stepI]; stepTxt.text = Std.string(step); }, false);
	var ax:Float = tx + 384;
	repAdd(mkBtn(ax, by, 46, 46, "<", function() { nudge(-1, 0); }, false));
	repAdd(mkBtn(ax + 50, by, 46, 46, "^", function() { nudge(0, -1); }, false));
	repAdd(mkBtn(ax + 100, by, 46, 46, "v", function() { nudge(0, 1); }, false));
	repAdd(mkBtn(ax + 150, by, 46, 46, ">", function() { nudge(1, 0); }, false));
	iconBtn(ax + 204, by, 46, 46, "zoom_mas", function() { zoomBy(1.25); }, false);
	iconBtn(ax + 254, by, 46, 46, "zoom_menos", function() { zoomBy(0.8); }, false);
}

// ---- ventanas (Props / Propiedades) ----
function winVis(g:Dynamic, v:Bool) {
	if (g == null) return;
	for (o in g.objs) { try o.visible = v catch (ex:Dynamic) {} }
}

function applyWins() {
	winVis(lpG, winL);
	winVis(ls, winL);
	winVis(rpG, winR);
	winVis(rp, winR);
}

function toggleWins() {
	var on:Bool = !(winL || winR);
	winL = on;
	winR = on;
	applyWins();
	toast(on ? "ventanas visibles" : "ventanas ocultas (toca H para mostrarlas)");
}

// un boton de una ventana oculta no debe recibir toques
function btnHidden(b:Array<Dynamic>):Bool {
	if (b[1] < BAR_H) return false;
	if (!winL && b[0] < LPX + LPW + 4) return true;
	if (!winR && b[0] >= RPX - 4) return true;
	return false;
}

function cycleTool() {
	var tn:Array<String> = ["move", "scale", "rot", "view"];
	var i:Int = tn.indexOf(tool);
	tool = tn[(i + 1) % tn.length];
	toolPaint();
}

function repAdd(b:Dynamic) {
	if (b != null) repBtns.push(b);
}

function toolPaint() {
	var tn:Array<String> = ["move", "scale", "rot", "view"];
	for (i in 0...toolBtns.length) paintBtn(toolBtns[i], tn[i] == tool ? C_PRIM : C_DARK);
	if (modeBtn != null) btnText(modeBtn, tool == "move" ? "MOV" : (tool == "scale" ? "ESC" : (tool == "rot" ? "ROT" : "CAM")));
}

function tabPaint() {
	for (b in uiBtns) {
		if (b[1] == 62 && b[0] == RPX + 8) paintBtn(b, tab == 0 ? C_PRIM : C_DARK);
		if (b[1] == 62 && b[0] == RPX + 170) paintBtn(b, tab == 1 ? C_PRIM : C_DARK);
	}
}

function menuBtn(x:Float, y:Float, w:Float, h:Float, text:String, i:Int) {
	mkBtnX(x, y, w, h, text, function() { openMenu(i, x); }, C_EDGE, C_DARK, 18);
}

function menuItems(i:Int):Array<Dynamic> {
	if (i == 0) return [["Nuevo stage...", function() { askText("Nombre del stage nuevo", "", function(t:String) { newStage(t); }); }], ["Guardar", function() { saveStage(); }], ["Guardar como...", function() { askText("Guardar como (nombre del stage)", stageName, function(t:String) { saveStageAs(t); }); }], ["Abrir otro stage", function() { stageOpen(true); }], ["Salir", function() { exitEd(false); }]];
	if (i == 1) return [["Deshacer", function() { doUndo(); }], ["Rehacer", function() { doRedo(); }], ["Duplicar prop", function() { dupItem(); }], ["Borrar prop", function() { delItem(); }], ["Subir capa", function() { moveItem(-1); }], ["Bajar capa", function() { moveItem(1); }]];
	if (i == 2) return [[(winL ? "[x] " : "[  ] ") + "Props (capas)", function() { winL = !winL; applyWins(); }], [(winR ? "[x] " : "[  ] ") + "Propiedades", function() { winR = !winR; applyWins(); }],
		["Datos del stage", function() { tab = 1; winR = true; applyWins(); tabPaint(); rpBuild(); }], ["Mostrar / ocultar todo", function() { toggleWins(); }]];
	if (i == 3) return [["Zoom del stage", function() { viewStageZoom(); }], ["Zoom +", function() { zoomBy(1.25); }], ["Zoom -", function() { zoomBy(0.8); }], [(showAxis ? "[x] " : "[  ] ") + "Lineas X / Y", function() { showAxis = !showAxis; }], [(showBounds ? "[x] " : "[  ] ") + "Limites de camara", function() { showBounds = !showBounds; }],
		["Ver desde el jugador", function() { viewFrom("bf"); }], ["Ver desde el oponente", function() { viewFrom("dad"); }], ["Ver desde el espectador", function() { viewFrom("gf"); }]];
	if (i == 5) return [["Guia de uso", function() { openChooser("Guia de uso", ["Tocar: elegir un prop", "Arrastrar: mover / escalar / rotar", "2 dedos: zoom y mover la vista", "MOV/ESC/ROT/CAM: cambia el modo", "S: guardar    X: borrar prop", "H: ocultar o mostrar ventanas", "R: vista del stage", "1 2 3: ver desde jugador/oponente/espectador", "Z / Y: deshacer / rehacer"], null, 1, "Cerrar", null); }]];
	return [["Prop (imagen)...", function() { addSpriteStart(); }], ["Solido (color)", function() { addSolid(); }], ["Personaje que falta", function() { addMissingChar(); }]];
}

function openMenu(i:Int, x:Float) {
	closeModal();
	var its:Array<Dynamic> = menuItems(i);
	var g:Dynamic = gNew();
	gBegin(g);
	var w:Float = 300;
	var h:Float = its.length * 48 + 8;
	var mx:Float = Math.min(x, W - w - 6);
	rr(mx, BAR_H, w, h, C_EDGE);
	rr(mx + 2, BAR_H + 2, w - 4, h - 4, 0xFF33333E);
	for (k in 0...its.length) menuRow(mx + 6, BAR_H + 6 + k * 48, w - 12, its[k]);
	gEnd(g);
	modal = g;
	modalMenu = true;
}

function menuRow(x:Float, y:Float, w:Float, it:Array<Dynamic>) {
	mkBtnX(x, y, w, 44, it[0], function() { var f:Dynamic = it[1]; closeModal(); f(); }, C_EDGE, C_DARK, 18);
}

// ---- lista de props (capas) ----
var LS_Y:Float = 86;
var LS_ROWS:Int = 8;
var LS_H:Float = 38;

function listBuild() {
	gClear(ls);
	ls = gNew();
	gBegin(ls);
	var maxTop:Int = Std.int(Math.max(0, items.length - LS_ROWS));
	if (listTop > maxTop) listTop = maxTop;
	if (listTop < 0) listTop = 0;
	// la capa de arriba (ultima del xml) se muestra primero
	for (j in 0...LS_ROWS) {
		var idx:Int = items.length - 1 - (listTop + j);
		if (idx < 0) break;
		listRow(idx, LS_Y + j * (LS_H + 2));
	}
	mkBtn(LPX + LPW - 112, 58, 50, 26, "^", function() { listTop--; listBuild(); }, false);
	mkBtn(LPX + LPW - 58, 58, 50, 26, "v", function() { listTop++; listBuild(); }, false);
	var y:Float = LS_Y + LS_ROWS * (LS_H + 2) + 6;
	mkBtn(LPX + 8, y, 114, 42, "+ Prop", function() { addSpriteStart(); }, true);
	mkBtn(LPX + 130, y, 114, 42, "+ Solido", function() { addSolid(); }, false);
	y += 48;
	mkBtn(LPX + 8, y, 114, 42, "Duplicar", function() { dupItem(); }, false);
	mkBtn(LPX + 130, y, 114, 42, "Borrar", function() { delItem(); }, false);
	y += 48;
	mkBtn(LPX + 8, y, 114, 42, "Subir", function() { moveItem(1); }, false);
	mkBtn(LPX + 130, y, 114, 42, "Bajar", function() { moveItem(-1); }, false);
	y += 48;
	mkBtn(LPX + 8, y, 114, 42, "Deshacer", function() { doUndo(); }, false);
	mkBtn(LPX + 130, y, 114, 42, "Rehacer", function() { doRedo(); }, false);
	gEnd(ls);
	winVis(ls, winL);
}

function listRow(idx:Int, y:Float) {
	var it:Dynamic = items[idx];
	var on:Bool = idx == selIdx;
	var nm:String = itName(it);
	if (nm.length > 17) nm = nm.substr(0, 16) + "..";
	mkBtn(LPX + 8, y, 196, LS_H, nm, function() { selectItem(idx, true); }, on);
	mkBtn(LPX + 208, y, 36, LS_H, it.vis ? "o" : "-", function() { it.vis = !it.vis; applyAtt(it); listBuild(); }, false);
}

function selectItem(i:Int, focus:Bool) {
	selIdx = i;
	listBuild();
	rpBuild();
}

// ---- panel derecho ----
function rowNum(y:Float, title:String, getf:Dynamic, stepf:Dynamic) {
	label(RPX + 10, y + 7, 100, title, 16, "left");
	var bx:Float = RPX + 108;
	repAdd(mkBtn(bx, y, 40, 34, "-", function() { stepf(-1); }, false));
	var vt:Dynamic = label(bx + 44, y + 7, 90, "", 16, "center");
	repAdd(mkBtn(bx + 138, y, 40, 34, "+", function() { stepf(1); }, false));
	fieldTxt.push([vt, getf]);
}

function rowPair(y:Float, title:String, getx:Dynamic, stepx:Dynamic, gety:Dynamic, stepy:Dynamic) {
	label(RPX + 10, y + 7, 70, title, 15, "left");
	var bx:Float = RPX + 80;
	repAdd(mkBtn(bx, y, 30, 34, "-", function() { stepx(-1); }, false));
	var v1:Dynamic = label(bx + 32, y + 8, 52, "", 15, "center");
	repAdd(mkBtn(bx + 86, y, 30, 34, "+", function() { stepx(1); }, false));
	var cx:Float = bx + 122;
	repAdd(mkBtn(cx, y, 30, 34, "-", function() { stepy(-1); }, false));
	var v2:Dynamic = label(cx + 32, y + 8, 52, "", 15, "center");
	repAdd(mkBtn(cx + 86, y, 30, 34, "+", function() { stepy(1); }, false));
	fieldTxt.push([v1, getx]);
	fieldTxt.push([v2, gety]);
}

function rowTxt(y:Float, title:String, getf:Dynamic, tapf:Dynamic) {
	label(RPX + 10, y + 7, 100, title, 16, "left");
	var b:Array<Dynamic> = mkBtn(RPX + 108, y, 218, 34, "", function() { tapf(); }, false);
	fieldTxt.push([b[7], getf]);
}

function rowChk(y:Float, title:String, getf:Dynamic, tapf:Dynamic) {
	label(RPX + 10, y + 7, 140, title, 16, "left");
	var b:Array<Dynamic> = mkBtn(RPX + 108, y, 90, 34, "", function() { tapf(); }, false);
	fieldTxt.push([b[7], function() { return getf() ? "SI" : "NO"; }]);
}

function cur():Dynamic {
	return selIdx >= 0 && selIdx < items.length ? items[selIdx] : null;
}

function numStep(att:String, d:Int, mul:Float, def:Float, ?minv:Float) {
	var it:Dynamic = cur();
	if (it == null) return;
	var v:Float = nf(it.node, att, def) + d * mul;
	if (minv != null) v = Math.max(minv, v);
	setNum(it, att, v);
}

function scaleStep(d:Int) {
	var it:Dynamic = cur();
	if (it == null) return;
	var sc:Float = nf(it.node, "scale", 1);
	var sx:Float = nf(it.node, "scalex", sc) + d * 0.05;
	var sy:Float = nf(it.node, "scaley", sc) + d * 0.05;
	if (sx < 0.05) sx = 0.05;
	if (sy < 0.05) sy = 0.05;
	if (it.node.exists("scale")) it.node.remove("scale");
	setNum(it, "scalex", sx);
	setNum(it, "scaley", sy);
}

function rpBuild() {
	gClear(rp);
	rp = gNew();
	fieldTxt = [];
	gBegin(rp);
	var y:Float = 108;
	var RH:Float = 40;
	var it:Dynamic = cur();
	if (tab == 1 || it == null) {
		if (tab == 0 && it == null) label(RPX + 12, y, RPW - 24, "Toca un prop en la pantalla o en la lista", 16, "left");
		if (tab == 1) {
			rowTxt(y, "Nombre", function() { return stageName; }, function() { askText("Nombre del stage (campo name)", ns(rootX, "name", stageName), function(t:String) { rootX.set("name", t); dirty = true; fieldsRefresh(); }); }); y += RH;
			rowNum(y, "Zoom", function() { return fs(nf(rootX, "zoom", 0.9)); }, function(d:Int) { rootX.set("zoom", Std.string(r2(Math.max(0.05, nf(rootX, "zoom", 0.9) + d * 0.05)))); dirty = true; }); y += RH;
			rowPair(y, "Cam ini", function() { return fs(nf(rootX, "startCamPosX", 0)); }, function(d:Int) { rootX.set("startCamPosX", Std.string(r2(nf(rootX, "startCamPosX", 0) + d * step))); dirty = true; },
				function() { return fs(nf(rootX, "startCamPosY", 0)); }, function(d:Int) { rootX.set("startCamPosY", Std.string(r2(nf(rootX, "startCamPosY", 0) + d * step))); dirty = true; }); y += RH;
			rowTxt(y, "Carpeta", function() { return ns(rootX, "folder", "(ninguna)"); }, function() { askText("Carpeta de imagenes (vacio = ninguna)", ns(rootX, "folder", ""), function(t:String) { if (t == "-") rootX.remove("folder"); else rootX.set("folder", t); dirty = true; fieldsRefresh(); }); }); y += RH + 8;
			label(RPX + 12, y, RPW - 24, "Zoom = defaultCamZoom.  En Carpeta escribe - para quitarla.", 14, "left"); y += 40;
			mkBtn(RPX + 8, y, 156, 42, "Ver: jugador", function() { viewFrom("bf"); }, false);
			mkBtn(RPX + 170, y, 156, 42, "Ver: oponente", function() { viewFrom("dad"); }, false); y += 48;
			mkBtn(RPX + 8, y, 156, 42, "Ver: espectador", function() { viewFrom("gf"); }, false);
			mkBtn(RPX + 170, y, 156, 42, "Zoom del stage", function() { viewStageZoom(); }, false);
		}
	} else if (it.kind == "spr" || it.kind == "solid") {
		var spr:Bool = it.kind == "spr";
		rowTxt(y, "Nombre", function() { return ns(it.node, "name", ""); }, function() { askText("Nombre del prop", ns(it.node, "name", ""), function(t:String) { setAtt(it, "name", t); listBuild(); }); }); y += RH;
		if (spr) { rowTxt(y, "Imagen", function() { return ns(it.node, "sprite", ""); }, function() { changeImage(it); }); y += RH; }
		rowPair(y, "Posicion", function() { return fs(nf(it.node, "x", 0)); }, function(d:Int) { numStep("x", d, step, 0); },
			function() { return fs(nf(it.node, "y", 0)); }, function(d:Int) { numStep("y", d, step, 0); }); y += RH;
		rowPair(y, "Scroll", function() { return fs(nf(it.node, "scrollx", nf(it.node, "scroll", 1))); }, function(d:Int) { numStep("scrollx", d, 0.05, nf(it.node, "scroll", 1)); },
			function() { return fs(nf(it.node, "scrolly", nf(it.node, "scroll", 1))); }, function(d:Int) { numStep("scrolly", d, 0.05, nf(it.node, "scroll", 1)); }); y += RH;
		if (spr) {
			rowPair(y, "Escala", function() { return fs(nf(it.node, "scalex", nf(it.node, "scale", 1))); }, function(d:Int) { scaleStep(d); },
				function() { return fs(nf(it.node, "scaley", nf(it.node, "scale", 1))); }, function(d:Int) { scaleStep(d); }); y += RH;
		} else {
			rowPair(y, "Tamano", function() { return fs(nf(it.node, "width", 100)); }, function(d:Int) { numStep("width", d, step, 100, 1); },
				function() { return fs(nf(it.node, "height", 100)); }, function(d:Int) { numStep("height", d, step, 100, 1); }); y += RH;
		}
		rowNum(y, "Alpha", function() { return fs(nf(it.node, "alpha", 1)); }, function(d:Int) { setNum(it, "alpha", Math.max(0, Math.min(1, nf(it.node, "alpha", 1) + d * 0.05))); }); y += RH;
		if (spr) {
			rowNum(y, "Angulo", function() { return fs(nf(it.node, "angle", 0)); }, function(d:Int) { numStep("angle", d, step, 0); }); y += RH;
			rowChk(y, "Voltear X", function() { return nb(it.node, "flipX", false); }, function() { setAtt(it, "flipX", nb(it.node, "flipX", false) ? "false" : "true"); }); y += RH;
			rowChk(y, "Voltear Y", function() { return nb(it.node, "flipY", false); }, function() { setAtt(it, "flipY", nb(it.node, "flipY", false) ? "false" : "true"); }); y += RH;
			rowChk(y, "Suavizado", function() { return nb(it.node, "antialiasing", true); }, function() { setAtt(it, "antialiasing", nb(it.node, "antialiasing", true) ? "false" : "true"); }); y += RH;
			rowTxt(y, "Mezcla", function() { return ns(it.node, "blend", "(ninguno)"); }, function() { openChooser("Modo de mezcla", BLENDS, function(i:Int) { setAtt(it, "blend", i == 0 ? null : BLENDS[i]); rebuildItem(it); fieldsRefresh(); }, 2, "Cancelar", null); }); y += RH;
			rowTxt(y, "Animacion", function() { return ns(it.node, "type", "beat"); }, function() { openChooser("Tipo de animacion", ["none", "beat", "loop"], function(i:Int) { setAtt(it, "type", ["none", "beat", "loop"][i]); rebuildItem(it); fieldsRefresh(); }, 1, "Cancelar", null); }); y += RH;
		}
		rowTxt(y, "Color", function() { return ns(it.node, "color", "(ninguno)"); }, function() { pickColor(it); }); y += RH + 4;
		if (spr) {
			mkBtn(RPX + 8, y, 156, 42, "Animaciones", function() { animWinOpen(it); }, false);
			mkBtn(RPX + 170, y, 156, 42, "Recargar", function() { rebuildItem(it); toast("recargado"); }, false);
		}
	} else {
		rowPair(y, "Posicion", function() { return fs(nf(it.node, "x", 0)); }, function(d:Int) { numStep("x", d, step, 0); },
			function() { return fs(nf(it.node, "y", 0)); }, function(d:Int) { numStep("y", d, step, 0); }); y += RH;
		rowPair(y, "Camara", function() { return fs(nf(it.node, "camxoffset", 0)); }, function(d:Int) { numStep("camxoffset", d, step, 0); },
			function() { return fs(nf(it.node, "camyoffset", 0)); }, function(d:Int) { numStep("camyoffset", d, step, 0); }); y += RH;
		rowPair(y, "Separac.", function() { return fs(nf(it.node, "spacingx", 20)); }, function(d:Int) { numStep("spacingx", d, 5, 20); },
			function() { return fs(nf(it.node, "spacingy", 0)); }, function(d:Int) { numStep("spacingy", d, 5, 0); }); y += RH;
		rowNum(y, "Alpha", function() { return fs(nf(it.node, "alpha", 1)); }, function(d:Int) { setNum(it, "alpha", Math.max(0, Math.min(1, nf(it.node, "alpha", 1) + d * 0.05))); }); y += RH;
		rowChk(y, "Voltear X", function() { return nb(it.node, "flipX", false); }, function() { setAtt(it, "flipX", nb(it.node, "flipX", false) ? "false" : "true"); }); y += RH + 6;
		label(RPX + 12, y, RPW - 24, "El personaje que ves es el predeterminado (bf, dad, gf). La cruz de color es el punto de camara.", 14, "left");
	}
	gEnd(rp);
	winVis(rp, winR);
	fieldsRefresh();
}

function fieldsRefresh() {
	for (f in fieldTxt) {
		var s:String = "";
		try s = Std.string(f[1]()) catch (ex:Dynamic) {}
		try f[0].text = s catch (ex:Dynamic) {}
	}
}

// =====================================================================
//  acciones
// =====================================================================
function nudge(dx:Int, dy:Int) {
	var it:Dynamic = cur();
	if (it == null) { toast("elige un prop"); return; }
	var lst:Array<Dynamic> = [];
	var ox:String = it.node.exists("x") ? Std.string(it.node.get("x")) : null;
	var oy:String = it.node.exists("y") ? Std.string(it.node.get("y")) : null;
	var nx:Float = r2(nf(it.node, "x", 0) + dx * step);
	var ny:Float = r2(nf(it.node, "y", 0) + dy * step);
	it.node.set("x", Std.string(nx));
	it.node.set("y", Std.string(ny));
	applyAtt(it);
	pushUndo({t: "multi", list: [{node: it.node, att: "x", old: ox, nw: Std.string(nx)}, {node: it.node, att: "y", old: oy, nw: Std.string(ny)}]});
}

function zoomBy(k:Float) {
	FlxG.camera.zoom = Math.max(0.1, Math.min(6, FlxG.camera.zoom * k));
}

function viewStageZoom() {
	FlxG.camera.zoom = Math.max(0.1, nf(rootX, "zoom", 0.9));
	FlxG.camera.scroll.set(nf(rootX, "startCamPosX", 640) - W / 2, nf(rootX, "startCamPosY", 360) - H / 2);
}

function viewFrom(k:String) {
	for (it in items) {
		if (it.kind == k) {
			var cp:Array<Float> = camPoint(it);
			FlxG.camera.zoom = Math.max(0.1, nf(rootX, "zoom", 0.9));
			FlxG.camera.scroll.set(cp[0] - W / 2, cp[1] - H / 2);
			toast("vista desde " + (k == "bf" ? "el jugador" : (k == "dad" ? "el oponente" : "el espectador")));
			return;
		}
	}
	toast("este stage no tiene ese personaje (Insertar > Personaje que falta)");
}

function uniqueName(base:String):String {
	var n:String = base;
	var k:Int = 2;
	while (true) {
		var used:Bool = false;
		for (it in items) { if (ns(it.node, "name", "") == n) used = true; }
		if (!used) return n;
		n = base + k;
		k++;
	}
	return n;
}

function insertNode(node:Dynamic, after:Dynamic) {
	// despues del item "after" (o al final)
	if (after == null) { rootX.addChild(node); return; }
	var idx:Int = 0;
	var i:Int = 0;
	for (c in rootX) { if (c == after.node) idx = i + 1; i++; }
	rootX.insertChild(node, idx);
}

function addItemNode(node:Dynamic, kind:String) {
	var before:String = snapshot();
	insertNode(node, cur());
	parseItems();
	for (i in 0...items.length) { if (items[i].node == node) selIdx = i; }
	structChange(before);
	listBuild();
	rpBuild();
	var it:Dynamic = cur();
	if (it != null && it.obj != null) {
		var cam:Dynamic = FlxG.camera;
		var r:Array<Float> = dispRect(it.obj);
		cam.scroll.set(r[0] + r[2] / 2 - W / 2, r[1] + r[3] / 2 - H / 2);
	}
}

function addSpriteStart() {
	browse("images/", "", function(path:String) {
		var sp:String = path;
		var f:String = parentFolder();
		if (f != "" && sp.indexOf(f) == 0) sp = sp.substr(f.length);
		var n:Dynamic = Xml.createElement("sprite");
		n.set("name", uniqueName(sp.substr(sp.lastIndexOf("/") + 1)));
		n.set("sprite", sp);
		n.set("x", Std.string(Std.int(FlxG.camera.scroll.x + W / 2)));
		n.set("y", Std.string(Std.int(FlxG.camera.scroll.y + H / 2)));
		addItemNode(n, "spr");
	});
}

function addSolid() {
	var n:Dynamic = Xml.createElement("solid");
	n.set("name", uniqueName("solid"));
	n.set("x", Std.string(Std.int(FlxG.camera.scroll.x + W / 2 - 200)));
	n.set("y", Std.string(Std.int(FlxG.camera.scroll.y + H / 2 - 100)));
	n.set("width", "400");
	n.set("height", "200");
	n.set("color", "#000000");
	addItemNode(n, "solid");
}

function addMissingChar() {
	var names:Array<String> = ["boyfriend", "dad", "girlfriend"];
	var pos:Array<Array<String>> = [["770", "100"], ["100", "100"], ["400", "130"]];
	for (k in 0...3) {
		var has:Bool = false;
		for (it in items) { if (it.kind == CHAR_KINDS[k]) has = true; }
		if (!has) {
			var n:Dynamic = Xml.createElement(names[k]);
			n.set("x", pos[k][0]);
			n.set("y", pos[k][1]);
			addItemNode(n, CHAR_KINDS[k]);
			return;
		}
	}
	toast("ya estan los tres personajes");
}

function dupItem() {
	var it:Dynamic = cur();
	if (it == null || (it.kind != "spr" && it.kind != "solid")) { toast("elige un prop para duplicar"); return; }
	var before:String = snapshot();
	var n:Dynamic = Xml.parse(Printer.print(it.node)).firstElement();
	n.set("name", uniqueName(ns(it.node, "name", "prop")));
	n.set("x", Std.string(nf(it.node, "x", 0) + 40));
	n.set("y", Std.string(nf(it.node, "y", 0) + 40));
	rootX.insertChild(n, indexOfChild(it.node) + 1);
	parseItems();
	for (i in 0...items.length) { if (items[i].node == n) selIdx = i; }
	structChange(before);
	listBuild();
	rpBuild();
}

function indexOfChild(node:Dynamic):Int {
	var i:Int = 0;
	for (c in rootX) { if (c == node) return i; i++; }
	return 0;
}

function delItem() {
	var it:Dynamic = cur();
	if (it == null) return;
	var before:String = snapshot();
	rootX.removeChild(it.node);
	parseItems();
	selIdx = -1;
	structChange(before);
	listBuild();
	rpBuild();
	toast("borrado (se puede deshacer)");
}

// d = +1 sube la capa (se dibuja encima), -1 la baja
function moveItem(d:Int) {
	var it:Dynamic = cur();
	if (it == null) return;
	var i:Int = selIdx + d;
	if (i < 0 || i >= items.length) { toast("ya esta en el extremo"); return; }
	var other:Dynamic = items[i];
	var before:String = snapshot();
	var a:Int = indexOfChild(it.node);
	var b:Int = indexOfChild(other.node);
	rootX.removeChild(it.node);
	var bb:Int = indexOfChild(other.node);
	rootX.insertChild(it.node, d > 0 ? bb + 1 : bb);
	parseItems();
	for (k in 0...items.length) { if (items[k].node == it.node) selIdx = k; }
	structChange(before);
	listBuild();
}

function changeImage(it:Dynamic) {
	browse("images/", "", function(path:String) {
		var sp:String = path;
		var f:String = parentFolder();
		if (f != "" && sp.indexOf(f) == 0) sp = sp.substr(f.length);
		setAtt(it, "sprite", sp);
		rebuildItem(it);
		fieldsRefresh();
	});
}

function pickColor(it:Dynamic) {
	var o:Array<String> = ["(quitar)"];
	for (c in COLNAMES) o.push(c);
	o.push("Hex...");
	openChooser("Color", o, function(i:Int) {
		if (i == 0) setAtt(it, "color", null);
		else if (i <= COLVALS.length) setAtt(it, "color", COLVALS[i - 1]);
		else askText("Color hex (ej: FF8800)", "", function(t:String) { setAtt(it, "color", "#" + StringTools.replace(t, "#", "")); fieldsRefresh(); });
		if (it.kind == "spr") rebuildItem(it);
		fieldsRefresh();
	}, 2, "Cancelar", null);
}

// ---- animaciones del prop ----
var animItem:Dynamic = null;

function animWinOpen(it:Dynamic) {
	animItem = it;
	closeModal();
	var g:Dynamic = gNew();
	gBegin(g);
	var pw:Float = 640;
	var px:Float = (W - pw) / 2;
	var py:Float = 40;
	rect(0, 0, W, H, 0xFF000000).alpha = 0.55;
	panel(px, py, pw, H - 80);
	label(px + 16, py + 12, pw - 32, "Animaciones de " + ns(it.node, "name", ""), 22, "left");
	var y:Float = py + 54;
	var cnt:Int = 0;
	for (a in it.node.elementsNamed("anim")) {
		if (cnt >= 8) break;
		animRow(px, y, pw, a);
		y += 50;
		cnt++;
	}
	if (cnt == 0) label(px + 16, y, pw - 32, "Sin animaciones (sprite estatico).", 18, "left");
	mkBtn(px + 16, py + H - 80 - 62, 160, 48, "+ Animacion", function() { animNew(); }, true);
	mkBtn(px + pw - 176, py + H - 80 - 62, 160, 48, "Cerrar", function() { var q:Dynamic = animItem; closeModal(); rebuildItem(q); rpBuild(); }, false);
	gEnd(g);
	modal = g;
	modalMenu = false;
}

function animRow(px:Float, y:Float, pw:Float, a:Dynamic) {
	var nm:String = ns(a, "name", "?");
	mkBtn(px + 12, y, 150, 44, nm.length > 12 ? nm.substr(0, 11) + ".." : nm, function() { askText("Nombre de la animacion", nm, function(t:String) { var b:String = snapshot(); a.set("name", t); structChange(b); animWinOpen(animItem); }); }, false);
	var pf:String = ns(a, "anim", "");
	mkBtn(px + 166, y, 190, 44, pf.length > 15 ? pf.substr(0, 14) + ".." : pf, function() { askText("Prefijo en el XML del atlas", pf, function(t:String) { var b:String = snapshot(); a.set("anim", t); structChange(b); animWinOpen(animItem); }); }, false);
	repAdd(mkBtn(px + 360, y, 36, 44, "-", function() { var b:String = snapshot(); a.set("fps", Std.string(Std.int(Math.max(1, nf(a, "fps", 24) - 1)))); structChange(b); animWinOpen(animItem); }, false));
	label(px + 398, y + 12, 44, Std.string(Std.int(nf(a, "fps", 24))), 18, "center");
	repAdd(mkBtn(px + 444, y, 36, 44, "+", function() { var b:String = snapshot(); a.set("fps", Std.string(Std.int(nf(a, "fps", 24) + 1))); structChange(b); animWinOpen(animItem); }, false));
	mkBtn(px + 486, y, 70, 44, nb(a, "loop", false) ? "loop" : "1 vez", function() { var b:String = snapshot(); a.set("loop", nb(a, "loop", false) ? "false" : "true"); structChange(b); animWinOpen(animItem); }, false);
	mkBtn(px + 560, y, 60, 44, "X", function() { var b:String = snapshot(); animItem.node.removeChild(a); structChange(b); animWinOpen(animItem); }, false);
}

function animNew() {
	askText("Nombre de la animacion nueva", "idle", function(t:String) {
		var b:String = snapshot();
		var a:Dynamic = Xml.createElement("anim");
		a.set("name", t);
		a.set("anim", t);
		a.set("fps", "24");
		a.set("loop", "true");
		animItem.node.addChild(a);
		structChange(b);
		animWinOpen(animItem);
	});
}

// =====================================================================
//  explorador de imagenes
// =====================================================================
var brCb:Dynamic = null;
var brDir:String = "images/";

function browse(dir:String, filter:String, cb:Dynamic) {
	brCb = cb;
	brDir = dir;
	browseShow();
}

function browseShow() {
	var o:Array<String> = [];
	var k:Array<String> = [];
	if (brDir != "images/") { o.push("< Volver"); k.push("<"); }
	var dirs:Array<String> = [];
	try dirs = Paths.getFolderDirectories(brDir, false) catch (ex:Dynamic) {}
	var seen:Array<String> = [];
	for (d in dirs) {
		var nm:String = d;
		while (nm.length > 0 && nm.substr(nm.length - 1) == "/") nm = nm.substr(0, nm.length - 1);
		if (nm.lastIndexOf("/") >= 0) nm = nm.substr(nm.lastIndexOf("/") + 1);
		if (seen.indexOf(nm) >= 0) continue;
		seen.push(nm);
		o.push(nm + "  >");
		k.push("D" + nm);
	}
	var files:Array<String> = [];
	try files = Paths.getFolderContent(brDir, false) catch (ex:Dynamic) {}
	var seenF:Array<String> = [];
	for (f in files) {
		var low:String = f.toLowerCase();
		var dot:Int = f.lastIndexOf(".");
		if (dot < 0) continue;
		var ext:String = low.substr(dot + 1);
		if (ext != "png" && ext != "astc" && ext != "jpg" && ext != "webp") continue;
		var base:String = f.substr(0, dot);
		if (base.lastIndexOf("/") >= 0) base = base.substr(base.lastIndexOf("/") + 1);
		if (seenF.indexOf(base) >= 0) continue;
		seenF.push(base);
		o.push(base);
		k.push("F" + base);
	}
	chKeys = k;
	openChooser(brDir, o, function(i:Int) { browseTap(k[i]); }, 2, "Cancelar", null);
}

function browseTap(key:String) {
	if (key == "<") {
		var d:String = brDir.substr(0, brDir.length - 1);
		var sl:Int = d.lastIndexOf("/");
		brDir = d.substr(0, sl + 1);
		browseShow();
	} else if (key.substr(0, 1) == "D") {
		brDir = brDir + key.substr(1) + "/";
		browseShow();
	} else {
		var rel:String = brDir.substr(7) + key.substr(1);
		var f:Dynamic = brCb;
		if (f != null) f(rel);
	}
}

// =====================================================================
//  abrir / nuevo / guardar
// =====================================================================
function stageList(key:String):Array<String> {
	var l:Array<String> = [];
	try {
		if (key == "") l = Stage.getList(false, true, true);
		else l = Stage.getList(false, true, true, key);
	} catch (ex:Dynamic) {}
	return l;
}

function stageOpen(cancelable:Bool) {
	stStack = [];
	stageShow(stageList(""), cancelable);
}

function stageShow(list:Array<String>, cancelable:Bool) {
	var o:Array<String> = [];
	var k:Array<String> = [];
	if (stStack.length > 0) { o.push("< Volver"); k.push("<"); }
	for (c in list) {
		var isF:Bool = c.length > 0 && c.substr(c.length - 1) == "/";
		var nm:String = isF ? c.substr(0, c.length - 1) : c;
		var slash:Int = nm.lastIndexOf("/");
		if (slash >= 0) nm = nm.substr(slash + 1);
		o.push(isF ? nm + "  >" : nm);
		k.push(c);
	}
	chKeys = k;
	var cancel:String = cancelable ? "Cancelar" : "Salir";
	openChooser("Elige un stage", o, function(i:Int) { stageTap(i, cancelable); }, 2, cancel, function() { if (!cancelable) exitEd(true); });
}

function stageTap(i:Int, cancelable:Bool) {
	var key:String = chKeys[i];
	if (key == "<") {
		stStack.pop();
		stageShow(stageList(stStack.length == 0 ? "" : stStack[stStack.length - 1]), cancelable);
		return;
	}
	var base:String = "";
	for (s in stStack) base = s;
	if (key.substr(key.length - 1) == "/") {
		stStack.push(key);
		stageShow(stageList(key), cancelable);
		return;
	}
	var pathPrefix:String = "";
	if (stStack.length > 0) {
		var last:String = stStack[stStack.length - 1];
		var pf:String = last;
		if (pf.indexOf("data/stages/") == 0) pf = pf.substr(12);
		pathPrefix = pf;
	}
	stageLoad(pathPrefix + (key.lastIndexOf("/") >= 0 ? key.substr(key.lastIndexOf("/") + 1) : key));
}

function stageLoad(name:String) {
	var txt:String = null;
	try {
		var p:String = Paths.xml("stages/" + name);
		if (Assets.exists(p)) txt = Assets.getText(p);
	} catch (ex:Dynamic) {}
	if (txt == null) { toast("no encontre el stage " + name); stageOpen(false); return; }
	stageName = name;
	stagePathSave = "";
	try stagePathSave = Paths.assetsTree.getPath(Paths.xml("stages/" + name)) catch (ex:Dynamic) {}
	undoS = [];
	redoS = [];
	dirty = false;
	loadXmlText(txt, false);
	FlxG.camera.zoom = 1;
	viewStageZoom();
	toast("stage: " + name);
}

function newStage(t:String) {
	var n:String = cleanName(t);
	var exists:Bool = false;
	try exists = Assets.exists(Paths.xml("stages/" + n)) catch (ex:Dynamic) {}
	if (exists) { toast("ya existe " + n); return; }
	stageName = n;
	stagePathSave = "";
	doc = null;
	var txt:String = "<!DOCTYPE codename-engine-stage>\n<stage zoom=\"0.9\" startCamPosX=\"640\" startCamPosY=\"360\">\n\t<boyfriend x=\"770\" y=\"100\"/>\n\t<dad x=\"100\" y=\"100\"/>\n\t<girlfriend x=\"400\" y=\"130\"/>\n</stage>";
	undoS = [];
	redoS = [];
	loadXmlText(txt, false);
	viewStageZoom();
	dirty = true;
	toast("stage nuevo: " + n);
}

function cleanName(t:String):String {
	var o:String = "";
	for (i in 0...t.length) {
		var c:String = t.substr(i, 1);
		if (c == " ") c = "-";
		o += c;
	}
	return o;
}

function saveStageAs(t:String) {
	var n:String = cleanName(t);
	stageName = n;
	stagePathSave = "";
	saveStage();
}

function saveStage() {
	if (doc == null) return;
	try {
		var out:String = Printer.print(doc, true);
		var p:String = stagePathSave;
		if (p == null || p == "") p = Paths.getAssetsRoot() + "/data/stages/" + stageName + ".xml";
		CoolUtil.safeSaveFile(p, out);
		dirty = false;
		toast("guardado: " + stageName + ".xml");
	} catch (ex:Dynamic) {
		toast("error al guardar: " + Std.string(ex).substr(0, 60));
	}
}

function exitEd(force:Bool) {
	if (!force && dirty && exitArm <= 0) {
		exitArm = 3;
		if (exitBtn != null) btnText(exitBtn, "Seguro?");
		toast("hay cambios sin guardar: toca Salir otra vez");
		return;
	}
	fpsHide(false);
	try {
		var cs:Dynamic = Type.resolveClass("funkin.editors.stage.StageSelection");
		FlxG.switchState(Type.createInstance(cs, []));
	} catch (ex:Dynamic) {
		FlxG.switchState(new MainMenuState());
	}
}

// =====================================================================
//  entrada del lienzo: tocar = elegir, arrastrar = mover / escalar / rotar, 2 dedos = zoom + mover vista
// =====================================================================
function overUi(x:Float, y:Float):Bool {
	if (y < BAR_H) return true;
	if (winL && x < LPX + LPW + 4) return true;
	if (winR && x > RPX - 4) return true;
	if (y > H - TBH && x >= LPX + LPW + 4 && x <= RPX - 4) return true;
	return false;
}

function worldPt(px:Float, py:Float, sx:Float, sy:Float):Array<Float> {
	var cam:Dynamic = FlxG.camera;
	var z:Float = cam.zoom;
	var u:Float = cam.width / 2 + (px - cam.width / 2) / z;
	var v:Float = cam.height / 2 + (py - cam.height / 2) / z;
	return [u + cam.scroll.x * sx, v + cam.scroll.y * sy];
}

function pickAt(px:Float, py:Float):Int {
	var i:Int = items.length - 1;
	while (i >= 0) {
		var it:Dynamic = items[i];
		if (it.obj != null && it.vis) {
			var s:Dynamic = it.obj;
			var w:Array<Float> = worldPt(px, py, s.scrollFactor.x, s.scrollFactor.y);
			var r:Array<Float> = dispRect(s);
			if (w[0] >= r[0] && w[0] <= r[0] + r[2] && w[1] >= r[1] && w[1] <= r[1] + r[3]) return i;
		}
		i--;
	}
	return -1;
}

function onHandle(px:Float, py:Float):Bool {
	var it:Dynamic = cur();
	if (it == null || it.kind != "spr" || it.obj == null) return false;
	var s:Dynamic = it.obj;
	var r:Array<Float> = dispRect(s);
	var w:Array<Float> = worldPt(px, py, s.scrollFactor.x, s.scrollFactor.y);
	var m:Float = 30 / FlxG.camera.zoom;
	return Math.abs(w[0] - (r[0] + r[2])) < m && Math.abs(w[1] - (r[1] + r[3])) < m;
}

function canvasInput(pt:Array<Dynamic>, down:Bool, edge:Bool, rel:Bool) {
	var tp:Array<Dynamic> = touchPts();
	var cam:Dynamic = FlxG.camera;
	if (owner == "" && !overUi(pt[0], pt[1])) {
		var wh:Float = 0;
		try wh = FlxG.mouse.wheel catch (ex:Dynamic) {}
		if (wh != 0) {
			var z0:Float = cam.zoom;
			var z1:Float = Math.max(0.1, Math.min(6, z0 * (wh > 0 ? 1.1 : 1 / 1.1)));
			var wx:Float = cam.scroll.x + cam.width / 2 + (pt[0] - cam.width / 2) / z0;
			var wy:Float = cam.scroll.y + cam.height / 2 + (pt[1] - cam.height / 2) / z0;
			cam.zoom = z1;
			cam.scroll.x = wx - cam.width / 2 - (pt[0] - cam.width / 2) / z1;
			cam.scroll.y = wy - cam.height / 2 - (pt[1] - cam.height / 2) / z1;
		}
	}
	if (edge && owner == "" && !overUi(pt[0], pt[1])) {
		owner = "cv";
		cvX = pt[0];
		cvY = pt[1];
		cvMoved = false;
		cvAx = 0;
		cvAy = 0;
		cvTarget = -1;
		cvStart = null;
		cvMode = 2; // por defecto: mover la vista
		if (tool == "move") {
			var h:Int = (onHandle(pt[0], pt[1])) ? selIdx : pickAt(pt[0], pt[1]);
			if (h >= 0) { cvTarget = h; cvMode = onHandle(pt[0], pt[1]) && h == selIdx ? 5 : 1; }
		} else if (tool == "scale" || tool == "rot") {
			if (cur() != null) { cvTarget = selIdx; cvMode = tool == "scale" ? 5 : 6; }
		}
		if (cvTarget >= 0) {
			var it:Dynamic = items[cvTarget];
			cvStart = {x: nf(it.node, "x", 0), y: nf(it.node, "y", 0), sx: nf(it.node, "scalex", nf(it.node, "scale", 1)), sy: nf(it.node, "scaley", nf(it.node, "scale", 1)), ang: nf(it.node, "angle", 0), ox: it.node.exists("x") ? Std.string(it.node.get("x")) : null, oy: it.node.exists("y") ? Std.string(it.node.get("y")) : null, hasScale: it.node.exists("scale"), oscale: it.node.exists("scale") ? Std.string(it.node.get("scale")) : null, osx: it.node.exists("scalex") ? Std.string(it.node.get("scalex")) : null, osy: it.node.exists("scaley") ? Std.string(it.node.get("scaley")) : null, oang: it.node.exists("angle") ? Std.string(it.node.get("angle")) : null};
			if (cvTarget != selIdx) selectItem(cvTarget, false);
		}
	}
	if (owner != "cv") return;
	if (tp.length >= 2) {
		var dx:Float = tp[0][0] - tp[1][0];
		var dy:Float = tp[0][1] - tp[1][1];
		var d:Float = Math.sqrt(dx * dx + dy * dy);
		if (cvMode != 3) {
			if (cvTarget >= 0 && cvMoved) cancelDrag();
			cvMode = 3;
			pinchD = d;
			pinchZ = cam.zoom;
			cvX = (tp[0][0] + tp[1][0]) / 2;
			cvY = (tp[0][1] + tp[1][1]) / 2;
		} else if (pinchD > 1) {
			var mx:Float = (tp[0][0] + tp[1][0]) / 2;
			var my:Float = (tp[0][1] + tp[1][1]) / 2;
			cam.scroll.x -= (mx - cvX) / cam.zoom;
			cam.scroll.y -= (my - cvY) / cam.zoom;
			cvX = mx;
			cvY = my;
			cam.zoom = Math.max(0.1, Math.min(6, pinchZ * d / pinchD));
		}
		return;
	}
	if (cvMode == 3) {
		if (!down || tp.length == 0) { owner = ""; cvMode = 0; }
		return;
	}
	if (down) {
		var mdx:Float = pt[0] - cvX;
		var mdy:Float = pt[1] - cvY;
		if (!cvMoved && Math.abs(mdx) + Math.abs(mdy) < 6) return;
		cvMoved = true;
		cvX = pt[0];
		cvY = pt[1];
		if (cvMode == 2) {
			cam.scroll.x -= mdx / cam.zoom;
			cam.scroll.y -= mdy / cam.zoom;
		} else if (cvTarget >= 0) {
			var it2:Dynamic = items[cvTarget];
			cvAx += mdx / cam.zoom;
			cvAy += mdy / cam.zoom;
			if (cvMode == 1) {
				it2.node.set("x", Std.string(r2(cvStart.x + cvAx)));
				it2.node.set("y", Std.string(r2(cvStart.y + cvAy)));
				applyAtt(it2);
			} else if (cvMode == 5) {
				var k:Float = Math.max(0.02, 1 + (cvAx + cvAy) / Math.max(40, Math.abs(dispRect(it2.obj)[2] / Math.max(0.01, nf(it2.node, "scalex", nf(it2.node, "scale", 1))) * 0.5)));
				if (it2.node.exists("scale")) it2.node.remove("scale");
				it2.node.set("scalex", Std.string(r2(cvStart.sx * k)));
				it2.node.set("scaley", Std.string(r2(cvStart.sy * k)));
				applyAtt(it2);
			} else if (cvMode == 6) {
				it2.node.set("angle", Std.string(r2(cvStart.ang + cvAx * 0.5)));
				applyAtt(it2);
			}
		}
	}
	if (rel || !down) {
		if (cvTarget >= 0 && cvMoved && cvMode != 2) {
			var it3:Dynamic = items[cvTarget];
			var lst:Array<Dynamic> = [];
			if (cvMode == 1) {
				lst.push({node: it3.node, att: "x", old: cvStart.ox, nw: Std.string(it3.node.get("x"))});
				lst.push({node: it3.node, att: "y", old: cvStart.oy, nw: Std.string(it3.node.get("y"))});
			} else if (cvMode == 5) {
				lst.push({node: it3.node, att: "scalex", old: cvStart.osx, nw: Std.string(it3.node.get("scalex"))});
				lst.push({node: it3.node, att: "scaley", old: cvStart.osy, nw: Std.string(it3.node.get("scaley"))});
				if (cvStart.hasScale) lst.push({node: it3.node, att: "scale", old: cvStart.oscale, nw: null});
			} else if (cvMode == 6) {
				lst.push({node: it3.node, att: "angle", old: cvStart.oang, nw: Std.string(it3.node.get("angle"))});
			}
			pushUndo({t: "multi", list: lst});
			fieldsRefresh();
		} else if (!cvMoved && cvMode == 2 && tool == "move") {
			// toque en vacio: deselecciona
			if (selIdx >= 0) selectItem(-1, false);
		}
		owner = "";
		cvMode = 0;
		cvTarget = -1;
	}
}

function cancelDrag() {
	if (cvTarget < 0 || cvStart == null) return;
	var it:Dynamic = items[cvTarget];
	if (cvStart.ox == null) it.node.remove("x"); else it.node.set("x", cvStart.ox);
	if (cvStart.oy == null) it.node.remove("y"); else it.node.set("y", cvStart.oy);
	if (cvStart.osx == null) it.node.remove("scalex"); else it.node.set("scalex", cvStart.osx);
	if (cvStart.osy == null) it.node.remove("scaley"); else it.node.set("scaley", cvStart.osy);
	if (cvStart.hasScale) it.node.set("scale", cvStart.oscale);
	if (cvStart.oang == null) it.node.remove("angle"); else it.node.set("angle", cvStart.oang);
	applyAtt(it);
	cvTarget = -1;
}
