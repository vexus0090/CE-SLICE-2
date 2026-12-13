// =====================================================================
//  MiCharacterEditor  -  Character Editor tactil (sin usar el original)
//  Archivo: mods/TuMod/data/states/MiCharacterEditor.hx
//  Se abre solo desde el Character Editor normal gracias a CharacterEditor.hx (mismo folder),
//  o a mano:  FlxG.switchState(new ModState("MiCharacterEditor", {character: "bf"}));
//  Sin data.character muestra una lista para elegir personaje.
// =====================================================================
import funkin.game.Character;
import funkin.game.Stage;
import funkin.backend.system.Flags;
import funkin.backend.utils.XMLUtil;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxCamera;
import flixel.text.FlxText;
import haxe.xml.Printer;
import openfl.utils.Assets;
import haxe.Json;

// ---- colores ----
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

// ---- layout ----
var W:Float = 1280;
var H:Float = 720;
var BAR_H:Float = 48;
var LPX:Float = 8;
var LPW:Float = 252;
var RPX:Float = 936;
var RPW:Float = 336;

// ---- estado de UI ----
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

// ---- editor ----
var mode:String = "pick";
var chName:String = "";
var ch:Dynamic = null;
var names:Array<String> = [];
var cur:String = "";
var ghosts:Array<Dynamic> = [];
var step:Float = 1;
var stepList:Array<Float> = [1, 5, 10, 50];
var stepI:Int = 0;
var animPaused:Bool = false;
var replayT:Float = 0;
var dragMode:String = "off";
var dragNames:Array<String> = ["off", "pos", "cam", "none"];
var dragLabels:Array<String> = ["Offset", "Pos", "Vista", "Nada"];
var testAs:String = "";
var playOnOff:Bool = false;
var stageAlpha:Float = 1;
var stageOA:Array<Float> = [];
var cvPx:Float = 0;
var cvPy:Float = 0;
var freshChar:Bool = false;
var isVS:Bool = false;      // personaje V-Slice (.json): se guarda como .json
var vsOrig:Dynamic = null;  // json original (para conservar los campos que el editor no toca)
var savingAs:Bool = false;
var kbText:String = "";
var kbTitle:String = "";
var kbCb:Dynamic = null;
var kbObj:Dynamic = null;
var kbShift:Bool = false;
var idxFrom:Int = 1;
var idxTo:Int = 1;
var idxN:Int = 1;
var idxTxt:Array<Dynamic> = [];
var colR:Int = 255;
var colG:Int = 255;
var colB:Int = 255;
var colTxt:Array<Dynamic> = [];
var colSw:Dynamic = null;
var newSprites:Array<String> = [];
var showHit:Bool = true;
var showCamP:Bool = true;
var showAxis:Bool = true;
var tab:Int = 0;
var listTop:Int = 0;
var undoS:Array<Dynamic> = [];
var redoS:Array<Dynamic> = [];
var clip:Array<Float> = null;
var dirty:Bool = false;

var rp:Dynamic = null;       // panel derecho (campos)
var ls:Dynamic = null;       // lista de animaciones
var fieldTxt:Array<Dynamic> = [];
var stepTxt:Dynamic = null;
var camBtn:Dynamic = null;
var playBtn:Dynamic = null;
var titleTxt:Dynamic = null;
var readTxt:Dynamic = null;
var frTxt:Dynamic = null;
var stageObj:Dynamic = null;
var stageMembers:Array<Dynamic> = [];
var stageName:String = "";
var stStack:Array<Dynamic> = [];
var stIsMods:Bool = true;

// canvas
var axisH:Dynamic = null;
var axisV:Dynamic = null;
var hitBars:Array<Dynamic> = [];
var camMk:Array<Dynamic> = [];
var cvMode:Int = 0;          // 0 nada, 1 mover offset, 2 mover vista, 3 pellizco
var cvX:Float = 0;
var cvY:Float = 0;
var cvOx:Float = 0;
var cvOy:Float = 0;
var cvAx:Float = 0;
var cvAy:Float = 0;
var cvMoved:Bool = false;
var pinchD:Float = 0;
var pinchZ:Float = 1;

// chooser / selector
var chOpts:Array<String> = [];
var chKeys:Array<String> = [];
var chCb:Dynamic = null;
var chTitle:String = "";
var chPage:Int = 0;
var chCols:Int = 2;
var pickIsMods:Bool = true;
var pickStack:Array<String> = [];

var NAME_BASE:Array<String> = ["idle", "danceLeft", "danceRight", "singLEFT", "singDOWN", "singUP", "singRIGHT"];
var NAME_VAR:Array<String> = ["", "-miss", "-alt", "-alt-miss"];
var NAME_EXTRA:Array<String> = ["hey", "scared", "shaking", "firstDeath", "deathLoop", "deathConfirm"];

// =====================================================================
//  basicos de dibujo (mismos que Mi Stage Editor)
// =====================================================================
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
	toastTxt = label(280, H - 40, 640, " ", 20, "center");
	toastTxt.visible = false;
	toastTxt.exists = false;
	var nm:String = "";
	try { if (data != null && data.character != null) nm = Std.string(data.character); } catch (ex:Dynamic) {}
	try { if (data != null && data.fresh == true) freshChar = true; } catch (ex:Dynamic) {}
	if (nm != "") openChar(nm);
	else openCharPicker();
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
	if (mode == "edit") animTick(elapsed);

	// ---- botones ----
	if (edge && owner == "") {
		var hit:Array<Dynamic> = null;
		for (i in 0...uiBtns.length) {
			var b:Array<Dynamic> = uiBtns[uiBtns.length - 1 - i];
			if (modal != null && modal.btns.indexOf(b) < 0) continue;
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

	if (mode == "edit" && modal == null) {
		canvasInput(pt, down, edge, rel);
		viewTick();
		hudTick();
	}
}

// =====================================================================
//  selector de personaje: el predeterminado del engine
// =====================================================================
function openCharPicker() {
	try {
		var cs:Dynamic = Type.resolveClass("funkin.editors.character.CharacterSelection");
		FlxG.switchState(Type.createInstance(cs, []));
	} catch (ex:Dynamic) {
		FlxG.switchState(new MainMenuState());
	}
}

// ---- lista generica en ventana (paginada) ----
var chCancelTxt:String = "Cancelar";
var chCancelCb:Dynamic = null;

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
// =====================================================================
function newChar(name:String):Dynamic {
	var c:Dynamic = new Character(0, 0, name, false, false, true);
	c.debugMode = true;
	return c;
}

function setPlayer(c:Dynamic, p:Bool) {
	try { if (c.__swappedLeftRightAnims) c.swapLeftRightAnimations(); } catch (ex:Dynamic) {}
	if (c.isPlayer) c.flipX = !c.__baseFlipped;
	c.isPlayer = p;
	c.fixChar(false, false);
}

function openChar(name:String) {
	closeModal();
	mode = "edit";
	chName = name;
	try {
		ch = newChar(name);
	} catch (ex:Dynamic) {
		toast("no pude cargar " + name + ": " + Std.string(ex).substr(0, 60));
		openCharPicker();
		return;
	}
	vsDetect(name);
	setPlayer(ch, ch.playerOffsets);
	ch.alpha = 1;
	add(ch);
	names = [];
	for (a in ch.getAnimOrder()) names.push(a);
	cur = names.length > 0 ? names[0] : "";
	// guias del mundo
	axisH = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFFFFFFFF);
	axisH.color = 0xFF6C6F86;
	axisH.alpha = 0.55;
	insert(0, axisH);
	axisV = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFFFFFFFF);
	axisV.color = 0xFF6C6F86;
	axisV.alpha = 0.55;
	insert(0, axisV);
	for (i in 0...4) {
		var hb:Dynamic = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFFFFFFFF);
		hb.color = 0xFF35D0F0;
		hb.alpha = 0.9;
		add(hb);
		hitBars.push(hb);
	}
	for (i in 0...2) {
		var cm:Dynamic = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFFFFFFFF);
		cm.color = 0xFFFFE040;
		add(cm);
		camMk.push(cm);
	}
	buildUi();
	// el ghost del idle prendido desde el inicio
	if (names.indexOf("idle") >= 0) ghostToggle("idle");
	playCur();
	fitView();
	listBuild();
	rpBuild();
	var sn:String = "";
	try { if (data != null && data.stage != null) sn = Std.string(data.stage); } catch (ex:Dynamic) {}
	if (sn == "") { try { if (FlxG.save.data.mceStage != null) sn = Std.string(FlxG.save.data.mceStage); } catch (ex:Dynamic) {} }
	if (sn != "") stageLoad(sn);
	if (freshChar) { freshChar = false; autoPrefix(); }
}

// =====================================================================
//  interfaz
// =====================================================================
function buildUi() {
	// barra superior (como la del Charter)
	rect(0, 0, W, BAR_H, C_BAR);
	rect(0, BAR_H - 1, W, 1, 0xFF3A3A46);
	rect(0, BAR_H - 3, W, 2, PURPLE);
	var defs:Array<String> = ["Archivo", "Editar", "Ver", "Anim", "Pers."];
	var x:Float = 6;
	for (i in 0...defs.length) {
		menuBtn(x, 4, 112, 40, defs[i], i);
		x += 116;
	}
	titleTxt = label(x + 10, 13, W - x - 220, "", 18, "left");
	mkBtn(W - 96, 4, 90, 40, "Guardar", function() { saveChar(); }, true);
	exitBtn = mkBtn(W - 196, 4, 90, 40, "Salir", function() { exitEd(false); }, false);

	// panel izquierdo
	panel(LPX, 54, LPW, 380);
	camBtn = mkBtn(LPX + 8, 62, 78, 40, "Offset", function() { toggleCam(); }, false);
	try camBtn[7].size = 15 catch (ex:Dynamic) {}
	mkBtn(LPX + 92, 62, 40, 40, "-", function() { stepChange(-1); }, false);
	stepTxt = label(LPX + 134, 72, 60, "1", 20, "center");
	mkBtn(LPX + 196, 62, 40, 40, "+", function() { stepChange(1); }, false);
	// L D U R
	var dn:Array<String> = ["L", "D", "U", "R"];
	var da:Array<String> = ["singLEFT", "singDOWN", "singUP", "singRIGHT"];
	var dc:Array<Int> = [0xFFC24B99, 0xFF1DE6FF, 0xFF2DFA28, 0xFFF9393F];
	for (i in 0...4) dirBtn(LPX + 8 + i * 61, 110, dn[i], da[i], dc[i]);
	// cruceta de offset
	var cx:Float = LPX + LPW / 2;
	mkBtn(cx - 28, 162, 56, 50, "^", function() { nudge(0, -1); }, false);
	mkBtn(cx - 88, 216, 56, 50, "<", function() { nudge(-1, 0); }, false);
	mkBtn(cx - 28, 216, 56, 50, "o", function() { nudgeReset(); }, false);
	mkBtn(cx + 32, 216, 56, 50, ">", function() { nudge(1, 0); }, false);
	mkBtn(cx - 28, 270, 56, 50, "v", function() { nudge(0, 1); }, false);
	repAdd(uiBtns[uiBtns.length - 5]);
	repAdd(uiBtns[uiBtns.length - 4]);
	repAdd(uiBtns[uiBtns.length - 2]);
	repAdd(uiBtns[uiBtns.length - 1]);
	mkBtn(LPX + 8, 330, 114, 44, "Sin ghosts", function() { clearGhosts(); }, false);
	mkBtn(LPX + 130, 330, 114, 44, "Ghost", function() { ghostToggle(cur); listBuild(); }, false);
	mkBtn(LPX + 8, 382, 114, 44, "Deshacer", function() { doUndo(); }, false);
	mkBtn(LPX + 130, 382, 114, 44, "Rehacer", function() { doRedo(); }, false);
	readTxt = label(10, H - 34, 250, "", 22, "left");
	// barra de abajo (transporte, como la del Charter)
	var tx:Float = LPX + LPW + 8;
	var tw:Float = RPX - 8 - tx;
	rect(tx, H - 62, tw, 62, C_BAR);
	rect(tx, H - 62, tw, 2, PURPLE);
	var by:Float = H - 54;
	mkBtn(tx + 8, by, 70, 46, "|<", function() { selectRel(-1); }, false);
	var bb:Array<Dynamic> = mkBtn(tx + 84, by, 70, 46, "<<", function() { stepFrame(-1); }, false);
	repAdd(bb);
	playBtn = mkBtn(tx + 160, by, 96, 46, "Pausa", function() { togglePlay(); }, true);
	var bf:Array<Dynamic> = mkBtn(tx + 262, by, 70, 46, ">>", function() { stepFrame(1); }, false);
	repAdd(bf);
	mkBtn(tx + 338, by, 70, 46, ">|", function() { selectRel(1); }, false);
	frTxt = label(tx + 418, H - 44, tw - 426, "", 20, "left");

	// panel derecho
	panel(RPX, 54, RPW, H - 62);
	mkBtn(RPX + 8, 62, 158, 36, "Animacion", function() { setTab(0); }, false);
	mkBtn(RPX + 170, 62, 158, 36, "Personaje", function() { setTab(1); }, false);
	tabPaint();
}

function menuBtn(x:Float, y:Float, w:Float, h:Float, text:String, i:Int) {
	mkBtnX(x, y, w, h, text, function() { openMenu(i, x); }, C_EDGE, C_DARK, 18);
}

function dirBtn(x:Float, y:Float, t:String, anim:String, col:Int) {
	var b:Array<Dynamic> = mkBtnX(x, y, 56, 44, t, function() { selectByPrefix(anim); }, col, dark(col, 0.45), 20);
}

function repAdd(b:Dynamic) {
	if (b != null) repBtns.push(b);
}

function tabPaint() {
	// los dos botones de pestana son los ultimos 2 creados en el panel; se buscan por texto
	for (b in uiBtns) {
		var t:String = "";
		try t = b[7].text catch (ex:Dynamic) {}
		if (b[1] == 62 && b[0] == RPX + 8) paintBtn(b, tab == 0 ? C_PRIM : C_DARK);
		if (b[1] == 62 && b[0] == RPX + 170) paintBtn(b, tab == 1 ? C_PRIM : C_DARK);
	}
}

function setTab(t:Int) {
	tab = t;
	tabPaint();
	rpBuild();
}

function stepChange(d:Int) {
	stepI = Std.int(Math.max(0, Math.min(stepList.length - 1, stepI + d)));
	step = stepList[stepI];
	stepTxt.text = Std.string(Std.int(step));
}

function toggleCam() {
	var i:Int = (dragNames.indexOf(dragMode) + 1) % dragNames.length;
	dragMode = dragNames[i];
	btnText(camBtn, dragLabels[i]);
	paintBtn(camBtn, dragMode == "off" ? C_DARK : C_PRIM);
	var msg:Array<String> = ["arrastrar = mueve el offset de la animacion", "arrastrar = mueve la posicion del personaje", "arrastrar = mueve la vista", "arrastrar no hace nada (solo pellizco)"];
	toast(msg[i]);
}

function stopAnim() {
	animPaused = true;
	btnText(playBtn, "Play");
	try { var ca:Dynamic = ch.animation.curAnim; if (ca != null) { ca.paused = true; ca.curFrame = 0; } } catch (ex:Dynamic) {}
}

function stepFrame(d:Int) {
	try {
		animPaused = true;
		btnText(playBtn, "Play");
		var ca:Dynamic = ch.animation.curAnim;
		if (ca == null) { playCur(); ca = ch.animation.curAnim; }
		ca.paused = true;
		var n:Int = ca.frames.length;
		var f:Int = ca.curFrame + d;
		if (f < 0) f = 0;
		if (f > n - 1) f = n - 1;
		ca.curFrame = f;
	} catch (ex:Dynamic) {}
}

function clearGhosts() {
	while (ghosts.length > 0) ghostToggle(ghosts[0][0]);
	listBuild();
}

function togglePlay() {
	animPaused = !animPaused;
	btnText(playBtn, animPaused ? "Play" : "Pausa");
	if (animPaused) { try ch.animation.pause() catch (ex:Dynamic) {} }
	else playCur();
}

// ---- menus desplegables ----
function menuItems(i:Int):Array<Dynamic> {
	if (i == 0) return [["Guardar", function() { saveChar(); }], ["Guardar como...", function() { askText("Guardar como (nombre del personaje)", chName, function(t:String) { saveCharAs(t); }); }], ["Nuevo personaje...", function() { newCharStart(); }], [isVS ? "Guardar copia V-Slice (.json)" : "Exportar a V-Slice (.json)", function() { saveVSlice(true); }], ["Cambiar personaje", function() { exitEd(false); }], ["Salir", function() { exitEd(false); }]];
	if (i == 1) return [["Deshacer", function() { doUndo(); }], ["Rehacer", function() { doRedo(); }], ["Copiar offset", function() { copyOff(); }], ["Pegar offset", function() { pasteOff(); }], ["Limpiar offsets", function() { clearOffs(); }], ["Arrastrar: " + dragLabels[dragNames.indexOf(dragMode)], function() { toggleCam(); }], ["Color del icono...", function() { colorOpen(); }]];
	if (i == 2) return [["Escenario...", function() { stageOpen(); }], ["Zoom +", function() { zoomBy(1.25); }], ["Zoom -", function() { zoomBy(0.8); }], ["Zoom 1x", function() { FlxG.camera.zoom = 1; fitView(); }], ["Centrar personaje", function() { fitView(); }],
		[(showHit ? "[x] " : "[  ] ") + "Hitbox", function() { showHit = !showHit; }], [(showCamP ? "[x] " : "[  ] ") + "Camara", function() { showCamP = !showCamP; }], ["Stage mas opaco", function() { stageAlphaBy(0.25); }], ["Stage mas transparente", function() { stageAlphaBy(-0.25); }], [(showAxis ? "[x] " : "[  ] ") + "Ejes", function() { showAxis = !showAxis; }]];
	if (i == 3) return [[animPaused ? "Reproducir" : "Pausar", function() { togglePlay(); }], ["Anterior", function() { selectRel(-1); }], ["Siguiente", function() { selectRel(1); }], ["Detener", function() { stopAnim(); }], [(playOnOff ? "[x] " : "[  ] ") + "Repetir al mover offset", function() { playOnOff = !playOnOff; toast(playOnOff ? "la animacion se repite al cambiar el offset" : "repetir al mover: apagado"); }], ["Indices...", function() { idxOpen(); }], ["Nueva animacion", function() { newAnimStart(); }], ["Duplicar animacion", function() { dupAnim(); }], ["Borrar animacion", function() { delAnim(); }]];
	return [["Datos del personaje", function() { setTab(1); }], ["Datos de animacion", function() { setTab(0); }], ["Es jugador (BF) / oponente", function() { toggleDesigned(); }]].concat(isVS ? [["Icono V-Slice...", function() { vsIconOpen(); }]] : []);
}

function openMenu(i:Int, x:Float) {
	closeModal();
	var items:Array<Dynamic> = menuItems(i);
	var g:Dynamic = gNew();
	gBegin(g);
	var w:Float = 300;
	var h:Float = items.length * 48 + 8;
	var mx:Float = Math.min(x, W - w - 6);
	rr(mx, BAR_H, w, h, C_EDGE);
	rr(mx + 2, BAR_H + 2, w - 4, h - 4, 0xFF33333E);
	for (k in 0...items.length) menuRow(mx + 6, BAR_H + 6 + k * 48, w - 12, items[k]);
	gEnd(g);
	modal = g;
	modalMenu = true;
}

function menuRow(x:Float, y:Float, w:Float, it:Array<Dynamic>) {
	mkBtnX(x, y, w, 44, it[0], function() { var f:Dynamic = it[1]; closeModal(); f(); }, C_EDGE, C_DARK, 18);
}

// =====================================================================
//  lista de animaciones (con el punto azul de ghost)
// =====================================================================
var LS_Y:Float = 106;
var LS_ROWS:Int = 6;
var LS_H:Float = 36;
var dotSp:Array<Dynamic> = [];

function listBuild() {
	gClear(ls);
	ls = gNew();
	gBegin(ls);
	dotSp = [];
	var maxTop:Int = Std.int(Math.max(0, names.length - LS_ROWS));
	if (listTop > maxTop) listTop = maxTop;
	if (listTop < 0) listTop = 0;
	for (j in 0...LS_ROWS) {
		var idx:Int = listTop + j;
		if (idx >= names.length) break;
		listRow(idx, LS_Y + j * (LS_H + 2));
	}
	mkBtn(RPX + RPW - 52, LS_Y, 44, 40, "^", function() { listTop--; listBuild(); }, false);
	mkBtn(RPX + RPW - 52, LS_Y + 44, 44, 40, "v", function() { listTop++; listBuild(); }, false);
	label(RPX + RPW - 52, LS_Y + 92, 44, (listTop + 1) + "/" + names.length, 12, "center");
	gEnd(ls);
}

function listRow(idx:Int, y:Float) {
	var nm:String = names[idx];
	var on:Bool = nm == cur;
	var b:Array<Dynamic> = mkBtn(RPX + 8, y, 232, LS_H, nm, function() { selectAnim(nm); }, on);
	var g:Bool = ghostIdx(nm) >= 0;
	var db:Array<Dynamic> = mkBtnX(RPX + 244, y, 36, LS_H, "", function() { ghostToggle(nm); listBuild(); }, C_EDGE, C_DARK, 12);
	var dot:Dynamic = new FlxSprite(RPX + 244 + 18 - R, y + LS_H / 2 - R);
	dot.loadGraphicFromSprite(circle());
	dot.color = g ? 0xFF4DA3FF : 0xFF8A8A98;
	dot.cameras = [uiCam];
	dot.scrollFactor.set(0, 0);
	add(dot);
	if (collect != null) collect.push(dot);
}

function selectAnim(nm:String) {
	if (names.indexOf(nm) < 0) return;
	cur = nm;
	playCur();
	listBuild();
	if (tab == 0) rpBuild();
}

function selectRel(d:Int) {
	var i:Int = names.indexOf(cur) + d;
	if (i < 0) i = names.length - 1;
	if (i >= names.length) i = 0;
	selectAnim(names[i]);
	var li:Int = names.indexOf(cur);
	if (li < listTop || li >= listTop + LS_ROWS) { listTop = li; listBuild(); }
}

function selectByPrefix(base:String) {
	if (names.indexOf(base) >= 0) { selectAnim(base); return; }
	for (n in names) { if (n.indexOf(base) == 0) { selectAnim(n); return; } }
	toast("no hay animacion " + base);
}

// =====================================================================
//  campos (panel derecho)
// =====================================================================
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

function rowInfo(y:Float, title:String, getf:Dynamic) {
	label(RPX + 10, y + 7, 100, title, 16, "left");
	var t:Dynamic = label(RPX + 108, y + 7, 218, "", 16, "left");
	fieldTxt.push([t, getf]);
}

function rpBuild() {
	gClear(rp);
	rp = gNew();
	fieldTxt = [];
	if (ch == null) return;
	gBegin(rp);
	var y:Float = 330;
	var RH:Float = tab == 1 ? 36 : 40;
	if (tab == 0) {
		rowTxt(y, "Nombre", function() { return cur; }, function() { nameChoose(); }); y += RH;
		rowTxt(y, "Prefijo", function() { var d:Dynamic = ch.animDatas.get(cur); return d == null ? "" : Std.string(d.anim); }, function() { prefixChoose(); }); y += RH;
		rowPair(y, "Offsets", function() { return fs(offOf(cur)[0]); }, function(d:Int) { stepOff(d * step, 0); },
			function() { return fs(offOf(cur)[1]); }, function(d:Int) { stepOff(0, d * step); }); y += RH;
		rowNum(y, "FPS", function() { var d:Dynamic = ch.animDatas.get(cur); return d == null ? "" : fs(d.fps); }, function(d:Int) { var o:Dynamic = ch.animDatas.get(cur); if (o != null) change("fps", cur, Math.max(1, o.fps + d)); }); y += RH;
		rowChk(y, "Repetir", function() { var d:Dynamic = ch.animDatas.get(cur); return d != null && d.loop == true; }, function() { var d:Dynamic = ch.animDatas.get(cur); if (d != null) change("loop", cur, !(d.loop == true)); }); y += RH;
		rowTxt(y, "Indices", function() { var d:Dynamic = ch.animDatas.get(cur); if (d == null || d.indices == null || d.indices.length == 0) return "todos los frames"; return d.indices.length + " frames"; }, function() { idxOpen(); }); y += RH + 6;
		mkBtn(RPX + 8, y, 100, 42, "Nueva", function() { newAnimStart(); }, false);
		mkBtn(RPX + 114, y, 108, 42, "Duplicar", function() { dupAnim(); }, false);
		mkBtn(RPX + 228, y, 100, 42, "Borrar", function() { delAnim(); }, false);
	} else {
		rowPair(y, "Posicion", function() { return fs(ch.globalOffset.x); }, function(d:Int) { stepPair("pos", d * step, 0); },
			function() { return fs(ch.globalOffset.y); }, function(d:Int) { stepPair("pos", 0, d * step); }); y += RH;
		rowPair(y, "Camara", function() { return fs(ch.cameraOffset.x); }, function(d:Int) { stepPair("cam", d * step, 0); },
			function() { return fs(ch.cameraOffset.y); }, function(d:Int) { stepPair("cam", 0, d * step); }); y += RH;
		rowNum(y, "Escala", function() { return fs(ch.scale.x); }, function(d:Int) { change("scl", "", Math.max(0.01, r2(ch.scale.x + d * 0.01 * step))); }); y += RH;
		rowNum(y, "Sing time", function() { return ch.holdTime == -1 ? "auto" : fs(ch.holdTime); }, function(d:Int) { var v:Float = ch.holdTime == -1 ? 4 : ch.holdTime; change("hold", "", Math.max(0, r2(v + d * 0.5))); }); y += RH;
		rowNum(y, "FPS base", function() { return fs(ch.defaultAimFPS); }, function(d:Int) { change("dfps", "", Math.max(1, ch.defaultAimFPS + d)); }); y += RH;
		rowChk(y, "Voltear X", function() { return charFlip(); }, function() { change("flip", "", !charFlip()); }); y += RH;
		rowChk(y, "Suavizado", function() { return ch.antialiasing == true; }, function() { change("aa", "", !(ch.antialiasing == true)); }); y += RH;
		rowTxt(y, "Disenado", function() { return ch.isPlayer ? "BOYFRIEND" : "DAD"; }, function() { toggleDesigned(); }); y += RH;
		rowTxt(y, "Probar como", function() { return testSlot() == "boyfriend" ? "BOYFRIEND" : "DAD"; }, function() { testAs = testSlot() == "boyfriend" ? "dad" : "boyfriend"; stagePlace(); ghostsSyncAll(); playCur(); fitView(); fieldsRefresh(); }); y += RH;
		rowTxt(y, "Icono", function() { return Std.string(ch.icon) + "  " + colHex(); }, function() { colorOpen(); }); y += RH;
	}
	gEnd(rp);
	fieldsRefresh();
}

function fieldsRefresh() {
	for (f in fieldTxt) {
		var s:String = "";
		try s = Std.string(f[1]()) catch (ex:Dynamic) {}
		try f[0].text = s catch (ex:Dynamic) {}
	}
}

function offOf(name:String):Array<Float> {
	var p:Dynamic = null;
	try p = ch.animOffsets.get(name) catch (ex:Dynamic) {}
	if (p == null) return [0, 0];
	return [p.x, p.y];
}

function charFlip():Bool {
	return ch.isPlayer ? !ch.__baseFlipped : ch.__baseFlipped;
}

function stepOff(dx:Float, dy:Float) {
	var o:Array<Float> = offOf(cur);
	change("off", cur, [r2(o[0] + dx), r2(o[1] + dy)]);
}

function stepPair(kind:String, dx:Float, dy:Float) {
	var p:Dynamic = kind == "pos" ? ch.globalOffset : ch.cameraOffset;
	change(kind, "", [r2(p.x + dx), r2(p.y + dy)]);
}

// =====================================================================
//  cambios con deshacer
// =====================================================================
function getVal(kind:String, key:String):Dynamic {
	if (kind == "off") return offOf(key);
	if (kind == "pos") return [ch.globalOffset.x, ch.globalOffset.y];
	if (kind == "cam") return [ch.cameraOffset.x, ch.cameraOffset.y];
	if (kind == "scl") return ch.scale.x;
	if (kind == "fps") return ch.animDatas.get(key).fps;
	if (kind == "loop") return ch.animDatas.get(key).loop == true;
	if (kind == "flip") return charFlip();
	if (kind == "aa") return ch.antialiasing == true;
	if (kind == "hold") return ch.holdTime;
	if (kind == "dfps") return ch.defaultAimFPS;
	return null;
}

function flxAnim(name:String):Dynamic {
	try return ch.animation._animations.get(name) catch (ex:Dynamic) {}
	return null;
}

function setVal(kind:String, key:String, v:Dynamic) {
	if (kind == "off") {
		var d:Dynamic = ch.animDatas.get(key);
		if (d != null) { d.x = v[0]; d.y = v[1]; }
		var p:Dynamic = ch.animOffsets.get(key);
		if (p != null) p.set(v[0], v[1]);
		if (key == cur) ch.frameOffset.set(v[0], v[1]);
		for (g in ghosts) { if (g[0] == key) ghostSync(g); }
	} else if (kind == "pos") {
		ch.globalOffset.set(v[0], v[1]);
		playCur();
		ghostsSyncAll();
	} else if (kind == "cam") {
		ch.cameraOffset.set(v[0], v[1]);
	} else if (kind == "scl") {
		ch.scale.set(v, v);
		ch.updateHitbox();
		playCur();
		ghostsSyncAll();
	} else if (kind == "fps") {
		ch.animDatas.get(key).fps = v;
		var f:Dynamic = flxAnim(key);
		if (f != null) f.frameRate = v;
	} else if (kind == "loop") {
		ch.animDatas.get(key).loop = v;
		var f2:Dynamic = flxAnim(key);
		if (f2 != null) f2.looped = v;
		if (key == cur) playCur();
	} else if (kind == "flip") {
		ch.flipX = ch.isPlayer ? !v : v;
		ch.__baseFlipped = ch.flipX;
		playCur();
		ghostsSyncAll();
	} else if (kind == "aa") {
		ch.antialiasing = v;
	} else if (kind == "hold") {
		ch.holdTime = v;
	} else if (kind == "dfps") {
		ch.defaultAimFPS = v;
	}
	fieldsRefresh();
}

function change(kind:String, key:String, v:Dynamic) {
	var old:Dynamic = getVal(kind, key);
	setVal(kind, key, v);
	if (playOnOff && kind == "off" && key == cur && !animPaused) playCur();
	undoS.push([kind, key, old, v]);
	redoS = [];
	if (undoS.length > 200) undoS.shift();
	dirty = true;
}

function doUndo() {
	if (undoS.length == 0) { toast("nada que deshacer"); return; }
	var e:Array<Dynamic> = undoS.pop();
	if (e[0] == "pers") { toast("ese cambio no se puede deshacer"); return; }
	setVal(e[0], e[1], e[2]);
	redoS.push(e);
}

function doRedo() {
	if (redoS.length == 0) { toast("nada que rehacer"); return; }
	var e:Array<Dynamic> = redoS.pop();
	setVal(e[0], e[1], e[3]);
	undoS.push(e);
}

function nudge(dx:Int, dy:Int) {
	// igual que las flechas del editor original: izquierda = el sprite se mueve a la izquierda
	var o:Array<Float> = offOf(cur);
	change("off", cur, [r2(o[0] - dx * step), r2(o[1] - dy * step)]);
}

function nudgeReset() {
	change("off", cur, [0, 0]);
}

function copyOff() {
	clip = offOf(cur);
	toast("offset copiado");
}

function pasteOff() {
	if (clip == null) { toast("no hay offset copiado"); return; }
	change("off", cur, [clip[0], clip[1]]);
}

function clearOffs() {
	for (n in names) change("off", n, [0, 0]);
	toast("offsets en 0");
}

function toggleDesigned() {
	var p:Bool = !ch.isPlayer;
	setPlayer(ch, p);
	for (g in ghosts) setPlayer(g[1], p);
	playCur();
	ghostsSyncAll();
	dirty = true;
	undoS.push(["pers", "", null, null]);
	fieldsRefresh();
	toast(p ? "ahora disenado como BOYFRIEND" : "ahora disenado como DAD");
}

// =====================================================================
//  animaciones: reproducir / ghost
// =====================================================================
function playCur() {
	if (ch == null || cur == "") return;
	try {
		ch.playAnim(cur, true);
		if (animPaused) ch.animation.pause();
		replayT = 0;
	} catch (ex:Dynamic) {}
}

function animTick(elapsed:Float) {
	if (ch == null || animPaused) return;
	try {
		var ca:Dynamic = ch.animation.curAnim;
		if (ca != null && ca.finished == true) {
			replayT += elapsed;
			if (replayT > 0.5) playCur();
		}
	} catch (ex:Dynamic) {}
}

function ghostIdx(anim:String):Int {
	for (i in 0...ghosts.length) { if (ghosts[i][0] == anim) return i; }
	return -1;
}

function ghostToggle(anim:String) {
	var i:Int = ghostIdx(anim);
	if (i >= 0) {
		var g:Array<Dynamic> = ghosts[i];
		ghosts.splice(i, 1);
		try { remove(g[1], true); g[1].destroy(); } catch (ex:Dynamic) {}
		return;
	}
	if (anim == "" || names.indexOf(anim) < 0) return;
	try {
		var gc:Dynamic = newChar(chName);
		setPlayer(gc, ch.isPlayer);
		var pos:Int = members.indexOf(ch);
		if (pos < 0) pos = members.length;
		insert(pos, gc);
		var g2:Array<Dynamic> = [anim, gc];
		ghosts.push(g2);
		ghostSync(g2);
	} catch (ex:Dynamic) { toast("ghost: " + Std.string(ex).substr(0, 60)); }
}

function ghostSync(g:Array<Dynamic>) {
	var gc:Dynamic = g[1];
	try {
		gc.setPosition(ch.x, ch.y);
		gc.globalOffset.set(ch.globalOffset.x, ch.globalOffset.y);
		gc.scale.set(ch.scale.x, ch.scale.y);
		gc.updateHitbox();
		gc.flipX = ch.flipX;
		gc.__baseFlipped = ch.__baseFlipped;
		var o:Array<Float> = offOf(g[0]);
		var gp:Dynamic = gc.animOffsets.get(g[0]);
		if (gp != null) gp.set(o[0], o[1]);
		gc.playAnim(g[0], true);
		var fl:Dynamic = gc.animation._animations.get(g[0]);
		var last:Int = 0;
		if (fl != null && fl.frames != null) last = Std.int(Math.max(0, fl.frames.length - 1));
		gc.animation.play(g[0], true, false, last);
		gc.animation.pause();
		gc.frameOffset.set(o[0], o[1]);
		gc.offset.set((gc.isPlayer != gc.playerOffsets) ? gc.globalOffset.x : -gc.globalOffset.x, -gc.globalOffset.y);
		gc.alpha = 0.45;
		gc.color = 0xFFAEAEAE;
	} catch (ex:Dynamic) {}
}

function ghostsSyncAll() {
	for (g in ghosts) ghostSync(g);
}

// =====================================================================
//  altas / bajas / renombrar animaciones
// =====================================================================
function nameChoose() {
	var o:Array<String> = [];
	for (b in NAME_BASE) { for (v in NAME_VAR) o.push(b + v); }
	for (e in NAME_EXTRA) o.push(e);
	openChooser("Nombre de la animacion", o, function(i:Int) { renameAnim(cur, o[i]); }, 2, "Cancelar", null);
}

function prefixChoose() {
	var l:Array<String> = [];
	try l = CoolUtil.getAnimsListFromSprite(ch) catch (ex:Dynamic) {}
	if (l.length == 0) { toast("no encontre prefijos en el sprite"); return; }
	openChooser("Prefijo (animacion del sprite)", l, function(i:Int) { setPrefix(cur, l[i]); }, 2, "Cancelar", null);
}

function setPrefix(name:String, pre:String) {
	var d:Dynamic = ch.animDatas.get(name);
	if (d == null) return;
	var old:String = d.anim;
	d.anim = pre;
	try {
		ch.animation.remove(name);
		ch.animation._curAnim = null;
		XMLUtil.addAnimToSprite(ch, d);
	} catch (ex:Dynamic) { d.anim = old; toast("prefijo invalido"); return; }
	dirty = true;
	undoS.push(["pers", "", null, null]);
	if (name == cur) playCur();
	for (g in ghosts) { if (g[0] == name) ghostSync(g); }
	fieldsRefresh();
}

function renameAnim(old:String, nw:String) {
	if (old == nw) return;
	if (names.indexOf(nw) >= 0) { toast("ya existe " + nw); return; }
	var f:Dynamic = flxAnim(old);
	if (f != null) {
		f.name = nw;
		ch.animation._animations.remove(old);
		ch.animation._animations.set(nw, f);
	}
	var d:Dynamic = ch.animDatas.get(old);
	if (d != null) { d.name = nw; ch.animDatas.remove(old); ch.animDatas.set(nw, d); }
	var p:Dynamic = ch.animOffsets.get(old);
	if (p != null) { ch.animOffsets.remove(old); ch.animOffsets.set(nw, p); }
	var i:Int = names.indexOf(old);
	if (i >= 0) names[i] = nw;
	for (g in ghosts) { if (g[0] == old) g[0] = nw; }
	if (cur == old) cur = nw;
	dirty = true;
	undoS.push(["pers", "", null, null]);
	listBuild();
	fieldsRefresh();
	toast("renombrada a " + nw);
}

function newAnimStart() {
	var l:Array<String> = [];
	try l = CoolUtil.getAnimsListFromSprite(ch) catch (ex:Dynamic) {}
	if (l.length == 0) { toast("no encontre animaciones en el sprite"); return; }
	openChooser("Nueva animacion: elige el prefijo", l, function(i:Int) { addAnim(l[i]); }, 2, "Cancelar", null);
}

function uniqueName(base:String):String {
	if (names.indexOf(base) < 0) return base;
	var n:Int = 1;
	while (names.indexOf(base + "-" + n) >= 0) n++;
	return base + "-" + n;
}

function addAnim(prefix:String) {
	var ref:Dynamic = ch.animDatas.get(cur);
	var nm:String = uniqueName("nueva");
	var d:Dynamic = {name: nm, anim: prefix, fps: ch.defaultAimFPS, loop: false, x: 0, y: 0, indices: [], animType: ref != null ? ref.animType : null, label: false};
	registerAnim(d);
	selectAnim(nm);
	toast("creada " + nm + ", cambiale el nombre arriba");
}

function dupAnim() {
	var ref:Dynamic = ch.animDatas.get(cur);
	if (ref == null) return;
	var nm:String = uniqueName(cur + "-copia");
	var idx:Array<Int> = [];
	if (ref.indices != null) { for (v in ref.indices) idx.push(v); }
	var d:Dynamic = {name: nm, anim: ref.anim, fps: ref.fps, loop: ref.loop, x: ref.x, y: ref.y, indices: idx, animType: ref.animType, label: ref.label};
	registerAnim(d);
	selectAnim(nm);
}

function registerAnim(d:Dynamic) {
	try {
		XMLUtil.addAnimToSprite(ch, d);
	} catch (ex:Dynamic) { toast("no pude crear la animacion"); return; }
	if (ch.animDatas.get(d.name) == null) ch.animDatas.set(d.name, d);
	if (ch.animOffsets.get(d.name) == null) ch.animOffsets.set(d.name, FlxPoint.get(d.x, d.y));
	names.push(d.name);
	dirty = true;
	undoS.push(["pers", "", null, null]);
	listTop = Std.int(Math.max(0, names.length - LS_ROWS));
}

var delArm:Float = 0;
function delAnim() {
	if (names.length <= 1) { toast("tiene que quedar al menos una animacion"); return; }
	if (delArm <= 0) { delArm = 3; toast("toca Borrar otra vez para confirmar"); return; }
	delArm = 0;
	var gi:Int = ghostIdx(cur);
	if (gi >= 0) ghostToggle(cur);
	var old:String = cur;
	var i:Int = names.indexOf(old);
	names.remove(old);
	try ch.removeAnimation(old) catch (ex:Dynamic) {}
	ch.animOffsets.remove(old);
	ch.animDatas.remove(old);
	cur = names[Std.int(Math.min(i, names.length - 1))];
	dirty = true;
	undoS.push(["pers", "", null, null]);
	playCur();
	listBuild();
	rpBuild();
}

// =====================================================================
//  canvas: mover offset / mover vista / pellizco
// =====================================================================
function overUi(x:Float, y:Float):Bool {
	if (y < BAR_H) return true;
	if (inRect(x, y, LPX, 54, LPW, 380)) return true;
	if (inRect(x, y, RPX, 54, RPW, H - 62)) return true;
	if (inRect(x, y, 0, H - 40, 262, 40)) return true;
	if (inRect(x, y, LPX + LPW + 8, H - 62, RPX - 16 - LPX - LPW, 62)) return true;
	return false;
}

function flipSign():Float {
	var f:Bool = false;
	try f = ch.isFlippedOffsets() catch (ex:Dynamic) {}
	return f ? -1 : 1;
}

function canvasInput(pt:Array<Dynamic>, down:Bool, edge:Bool, rel:Bool) {
	var tp:Array<Dynamic> = touchPts();
	var cam:Dynamic = FlxG.camera;
	// rueda del mouse (PC): zoom hacia el cursor
	if (owner == "" && !overUi(pt[0], pt[1])) {
		var wh:Float = 0;
		try wh = FlxG.mouse.wheel catch (ex:Dynamic) {}
		// sin rueda: + / ] acercan y - / [ alejan
		if (wh == 0) {
			try {
				if (FlxG.keys.justPressed.PLUS || FlxG.keys.justPressed.NUMPADPLUS || FlxG.keys.justPressed.RBRACKET) wh = 1;
				else if (FlxG.keys.justPressed.MINUS || FlxG.keys.justPressed.NUMPADMINUS || FlxG.keys.justPressed.LBRACKET) wh = -1;
			} catch (ex:Dynamic) {}
		}
		if (wh != 0) {
			var z0:Float = cam.zoom;
			var z1:Float = Math.max(0.15, Math.min(5, z0 * (wh > 0 ? 1.1 : 1 / 1.1)));
			var wx:Float = cam.scroll.x + cam.width / 2 + (pt[0] - cam.width / 2) / z0;
			var wy:Float = cam.scroll.y + cam.height / 2 + (pt[1] - cam.height / 2) / z0;
			cam.zoom = z1;
			cam.scroll.x = wx - cam.width / 2 - (pt[0] - cam.width / 2) / z1;
			cam.scroll.y = wy - cam.height / 2 - (pt[1] - cam.height / 2) / z1;
		}
	}
	if (edge && owner == "" && !overUi(pt[0], pt[1])) {
		owner = "cv";
		cvMode = dragMode == "cam" ? 2 : (dragMode == "off" ? 1 : (dragMode == "pos" ? 4 : 5));
		cvPx = ch.globalOffset.x;
		cvPy = ch.globalOffset.y;
		cvX = pt[0];
		cvY = pt[1];
		cvMoved = false;
		cvAx = 0;
		cvAy = 0;
		var o:Array<Float> = offOf(cur);
		cvOx = o[0];
		cvOy = o[1];
	}
	if (owner != "cv") return;
	if (tp.length >= 2) {
		var dx:Float = tp[0][0] - tp[1][0];
		var dy:Float = tp[0][1] - tp[1][1];
		var d:Float = Math.sqrt(dx * dx + dy * dy);
		if (cvMode != 3) {
			// al pasar a 2 dedos se cancela el arrastre de offset
			if (cvMode == 1) setVal("off", cur, [cvOx, cvOy]);
			if (cvMode == 4) setVal("pos", "", [cvPx, cvPy]);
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
			cam.zoom = Math.max(0.15, Math.min(5, pinchZ * d / pinchD));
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
		if (cvMode == 2) {
			cam.scroll.x -= mdx / cam.zoom;
			cam.scroll.y -= mdy / cam.zoom;
			cvX = pt[0];
			cvY = pt[1];
		} else if (cvMode == 1) {
			cvAx += mdx / cam.zoom / Math.max(0.01, ch.scale.x);
			cvAy += mdy / cam.zoom / Math.max(0.01, ch.scale.y);
			cvX = pt[0];
			cvY = pt[1];
			setVal("off", cur, [cvOx - cvAx * flipSign(), cvOy - cvAy]);
		} else if (cvMode == 4) {
			cvAx += mdx / cam.zoom;
			cvAy += mdy / cam.zoom;
			cvX = pt[0];
			cvY = pt[1];
			posFast(cvPx + posSign() * cvAx, cvPy + cvAy);
		}
	}
	if (rel || !down) {
		if (cvMode == 1 && cvMoved) {
			var nx:Float = r2(cvOx - cvAx * flipSign());
			var ny:Float = r2(cvOy - cvAy);
			setVal("off", cur, [nx, ny]);
			undoS.push(["off", cur, [cvOx, cvOy], [nx, ny]]);
			redoS = [];
			dirty = true;
			if (playOnOff && !animPaused) playCur();
		} else if (cvMode == 4 && cvMoved) {
			var px:Float = r2(cvPx + posSign() * cvAx);
			var py:Float = r2(cvPy + cvAy);
			setVal("pos", "", [px, py]);
			undoS.push(["pos", "", [cvPx, cvPy], [px, py]]);
			redoS = [];
			dirty = true;
		}
		owner = "";
		cvMode = 0;
	}
}

function posSign():Float {
	return (ch.isPlayer != ch.playerOffsets) ? -1 : 1;
}

// mueve la posicion sin reiniciar la animacion (para arrastrar)
function posFast(x:Float, y:Float) {
	ch.globalOffset.set(x, y);
	ch.offset.set((ch.isPlayer != ch.playerOffsets) ? x : -x, -y);
	for (g in ghosts) {
		var gc:Dynamic = g[1];
		gc.globalOffset.set(x, y);
		gc.offset.set((gc.isPlayer != gc.playerOffsets) ? x : -x, -y);
	}
	fieldsRefresh();
}

function zoomBy(k:Float) {
	FlxG.camera.zoom = Math.max(0.15, Math.min(5, FlxG.camera.zoom * k));
}

function fitView() {
	try {
		var mp:Dynamic = ch.getMidpoint();
		FlxG.camera.scroll.set(mp.x - W / 2, mp.y - H / 2);
		try mp.put() catch (ex:Dynamic) {}
	} catch (ex:Dynamic) { FlxG.camera.scroll.set(-W / 2, -H / 2); }
}

// guias del mundo + textos
function viewTick() {
	var cam:Dynamic = FlxG.camera;
	var z:Float = cam.zoom;
	var th:Float = 2 / z;
	if (axisH != null) {
		axisH.visible = showAxis;
		axisV.visible = showAxis;
		axisH.scale.set(20000, th);
		axisH.updateHitbox();
		axisH.setPosition(-10000, ch.y - th / 2);
		axisV.scale.set(th, 20000);
		axisV.updateHitbox();
		axisV.setPosition(ch.x - th / 2, -10000);
	}
	if (showHit && ch != null) {
		try {
			var r:Dynamic = ch.getScreenBounds(null, cam);
			var bx:Float = r.x + cam.scroll.x;
			var by:Float = r.y + cam.scroll.y;
			var bw:Float = r.width;
			var bh:Float = r.height;
			hitSet(0, bx, by, bw, th);
			hitSet(1, bx, by + bh - th, bw, th);
			hitSet(2, bx, by, th, bh);
			hitSet(3, bx + bw - th, by, th, bh);
			try r.put() catch (ex:Dynamic) {}
		} catch (ex:Dynamic) { for (hb in hitBars) hb.visible = false; }
	} else {
		for (hb in hitBars) hb.visible = false;
	}
	if (showCamP && ch != null) {
		try {
			var cp:Dynamic = ch.getCameraPosition();
			var s:Float = 9 / z;
			camMk[0].visible = true;
			camMk[1].visible = true;
			camMk[0].scale.set(s * 2, th * 1.5);
			camMk[0].updateHitbox();
			camMk[0].setPosition(cp.x - s, cp.y - th * 0.75);
			camMk[1].scale.set(th * 1.5, s * 2);
			camMk[1].updateHitbox();
			camMk[1].setPosition(cp.x - th * 0.75, cp.y - s);
			try cp.put() catch (ex:Dynamic) {}
		} catch (ex:Dynamic) {}
	} else {
		for (m in camMk) m.visible = false;
	}
	if (delArm > 0) delArm -= FlxG.elapsed;
}

function hitSet(i:Int, x:Float, y:Float, w:Float, h:Float) {
	var s:Dynamic = hitBars[i];
	s.visible = true;
	s.scale.set(w, h);
	s.updateHitbox();
	s.setPosition(x, y);
}

function hudTick() {
	if (titleTxt != null) titleTxt.text = chName + (isVS ? "  [V-Slice .json]" : "") + (dirty ? " *" : "");
	if (readTxt != null) {
		var o:Array<Float> = offOf(cur);
		readTxt.text = "X: " + fs(o[0]) + " | Y: " + fs(o[1]);
	}
	if (frTxt != null) {
		var fr:String = "";
		try { var ca:Dynamic = ch.animation.curAnim; if (ca != null) fr = "frame " + (ca.curFrame + 1) + "/" + ca.frames.length; } catch (ex:Dynamic) {}
		frTxt.text = cur + "   " + fr;
	}
	if (mobTick % 15 == 0) fieldsRefresh();
}

// =====================================================================
//  escenario de fondo
// =====================================================================
function stageList(key:String):Array<String> {
	var l:Array<String> = [];
	try {
		if (key == "") l = Stage.getList(stIsMods, true, true);
		else l = Stage.getList(stIsMods, true, true, key);
	} catch (ex:Dynamic) {}
	return l;
}

function stageOpen() {
	stStack = [];
	stIsMods = true;
	var l:Array<String> = stageList("");
	if (l.length == 0) {
		stIsMods = false;
		l = stageList("");
	}
	stageShow(l);
}

function stageShow(list:Array<String>) {
	var o:Array<String> = [];
	var k:Array<String> = [];
	if (stStack.length == 0) { o.push("(sin escenario)"); k.push("-"); }
	else { o.push("< Volver"); k.push("<"); }
	for (c in list) {
		var isF:Bool = c.length > 0 && c.substr(c.length - 1) == "/";
		var nm:String = isF ? c.substr(0, c.length - 1) : c;
		var slash:Int = nm.lastIndexOf("/");
		if (slash >= 0) nm = nm.substr(slash + 1);
		o.push(isF ? nm + "  >" : nm);
		k.push(c);
	}
	chKeys = k;
	openChooser("Elige un escenario", o, function(i:Int) { stageTap(i, o[i]); }, 2, "Cancelar", null);
}

function stageTap(i:Int, shown:String) {
	var key:String = chKeys[i];
	if (key == "-") { stageLoad(""); return; }
	if (key == "<") {
		stStack.pop();
		stageShow(stageList(stStack.length == 0 ? "" : stStack[stStack.length - 1][1]));
		return;
	}
	var path:String = stStack.length == 0 ? "" : stStack[stStack.length - 1][0];
	if (key.substr(key.length - 1) == "/") {
		var nm:String = key.substr(0, key.length - 1);
		var sl:Int = nm.lastIndexOf("/");
		if (sl >= 0) nm = nm.substr(sl + 1);
		stStack.push([path + nm + "/", key]);
		stageShow(stageList(key));
		return;
	}
	stageLoad(path + key);
}

function testSlot():String {
	if (testAs != "") return testAs;
	return ch.isPlayer ? "boyfriend" : "dad";
}

function stagePlace() {
	if (stageObj == null) return;
	try {
		var p:Dynamic = stageObj.characterPoses[testSlot()];
		if (p != null) {
			var ox:Float = 0;
			var oy:Float = 0;
			try { ox = p.charOffset.x; oy = p.charOffset.y; } catch (ex:Dynamic) {}
			ch.setPosition(p.x + ox, p.y + oy);
		}
	} catch (ex:Dynamic) {}
}

function stageAlphaBy(d:Float) {
	if (stageObj == null) { toast("primero elige un escenario"); return; }
	stageAlpha = Math.max(0.1, Math.min(1, stageAlpha + d));
	for (i in 0...stageMembers.length) { try stageMembers[i].alpha = stageOA[i] * stageAlpha catch (ex:Dynamic) {} }
	toast("opacidad del stage " + Std.int(stageAlpha * 100) + "%");
}

function stageLoad(name:String) {
	if (stageObj != null) {
		try { remove(stageObj, true); stageObj.destroy(); } catch (ex:Dynamic) {}
		stageObj = null;
	}
	for (m in stageMembers) { try { remove(m, true); m.destroy(); } catch (ex:Dynamic) {} }
	stageMembers = [];
	stageName = name;
	try { FlxG.save.data.mceStage = name; } catch (ex:Dynamic) {}
	if (name == "") {
		ch.setPosition(0, 0);
		ghostsSyncAll();
		playCur();
		fitView();
		toast("sin escenario");
		return;
	}
	try {
		var before:Array<Dynamic> = [];
		for (m in members) before.push(m);
		var st:Dynamic = new Stage(name, this, false);
		st.loadXml(st.stageXML, true);
		stageObj = st;
		if (members.indexOf(st) < 0) add(st);
		// todo lo que el stage metio al state pasa al fondo; personaje, ghosts y guias quedan arriba
		var fresh:Array<Dynamic> = [];
		for (m in members) { if (m != null && before.indexOf(m) < 0) fresh.push(m); }
		for (m in fresh) remove(m, true);
		var k:Int = 0;
		for (m in fresh) { insert(k, m); k++; }
		stageMembers = [];
		for (m in fresh) { if (m != st) stageMembers.push(m); }
		var top:Array<Dynamic> = [axisH, axisV];
		for (g in ghosts) top.push(g[1]);
		top.push(ch);
		for (hb in hitBars) top.push(hb);
		for (cm in camMk) top.push(cm);
		for (o in top) { if (o != null) { remove(o, true); add(o); } }
		stageOA = [];
		for (m in stageMembers) { var a0:Float = 1; try a0 = m.alpha catch (ex:Dynamic) {} stageOA.push(a0); }
		stageAlpha = 1;
		stagePlace();
		ghostsSyncAll();
		playCur();
		fitView();
		toast("escenario: " + name);
	} catch (ex:Dynamic) {
		toast("no pude cargar el stage: " + Std.string(ex).substr(0, 60));
	}
}

// =====================================================================
//  teclado en pantalla
// =====================================================================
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

function saveCharAs(t:String) {
	var n:String = cleanName(t);
	var exists:Bool = false;
	try exists = Assets.exists(Paths.xml("characters/" + n)) catch (ex:Dynamic) {}
	if (exists && n != chName) { toast("ya existe un personaje llamado " + n); return; }
	chName = n;
	savingAs = true;
	saveChar();
	savingAs = false;
}

function newCharStart() {
	var out:Array<String> = [];
	try {
		for (p in Assets.list()) {
			var i:Int = p.indexOf("images/characters/");
			if (i < 0) continue;
			var rel:String = p.substr(i + 18);
			var sp:String = "";
			if (rel.substr(rel.length - 15) == "/Animation.json") sp = rel.substr(0, rel.length - 15);
			else if (rel.substr(rel.length - 4) == ".png" && rel.indexOf("/spritemap") < 0 && rel.indexOf("spritemap") != 0) {
				sp = rel.substr(0, rel.length - 4);
				if (Assets.exists(p.substr(0, p.length - 4) + ".xml") == false) continue;
			} else continue;
			if (sp != "" && out.indexOf(sp) < 0) out.push(sp);
		}
	} catch (ex:Dynamic) {}
	if (out.length == 0) { toast("no encontre imagenes en images/characters"); return; }
	out.sort(function(a:String, b:String):Int { return a < b ? -1 : (a > b ? 1 : 0); });
	newSprites = out;
	openChooser("Nuevo personaje: elige la imagen", out, function(i:Int) {
		var spr:String = newSprites[i];
		askText("Nombre del personaje nuevo", cleanName(spr.substr(spr.lastIndexOf("/") + 1)).toLowerCase(), function(t:String) { newCharMake(cleanName(t), spr); });
	}, 2, "Cancelar", null);
}

function newCharMake(n:String, spr:String) {
	var exists:Bool = false;
	try exists = Assets.exists(Paths.xml("characters/" + n)) catch (ex:Dynamic) {}
	if (exists) { toast("ya existe un personaje llamado " + n); return; }
	var o:String = "<!DOCTYPE codename-engine-character>\n<character sprite=\"" + spr + "\">\n";
	o += "\t<anim name=\"idle\" anim=\"idle\" fps=\"24\" loop=\"true\"/>\n";
	for (a in ["singLEFT", "singDOWN", "singUP", "singRIGHT"]) o += "\t<anim name=\"" + a + "\" anim=\"" + a + "\" fps=\"24\"/>\n";
	o += "</character>\n";
	try {
		CoolUtil.safeSaveFile(Paths.getAssetsRoot() + "/data/characters/" + n + ".xml", o);
	} catch (ex:Dynamic) { toast("no pude crear: " + Std.string(ex).substr(0, 60)); return; }
	FlxG.switchState(new ModState("MiCharacterEditor", {character: n, fresh: true}));
}

// asigna a idle / sing* el prefijo del sprite que mejor les queda
function autoPrefix() {
	var l:Array<String> = [];
	try l = CoolUtil.getAnimsListFromSprite(ch) catch (ex:Dynamic) {}
	if (l.length == 0) return;
	var keys:Array<Array<String>> = [["idle", "idle"], ["singLEFT", "left"], ["singDOWN", "down"], ["singUP", "up"], ["singRIGHT", "right"]];
	var n:Int = 0;
	for (k in keys) {
		var best:String = null;
		for (e in l) {
			var le:String = e.toLowerCase();
			if (le.indexOf(k[1]) < 0 || le.indexOf("miss") >= 0) continue;
			if (best == null || e.length < best.length) best = e;
		}
		if (best != null) { setPrefix(k[0], best); n++; }
	}
	toast(n + " prefijos asignados solos; revisa cada animacion");
}

// =====================================================================
//  indices de la animacion
// =====================================================================
function reAdd(name:String) {
	var d:Dynamic = ch.animDatas.get(name);
	if (d == null) return;
	try {
		ch.animation.remove(name);
		ch.animation._curAnim = null;
		XMLUtil.addAnimToSprite(ch, d);
	} catch (ex:Dynamic) { toast("no pude aplicar: " + Std.string(ex).substr(0, 50)); }
}

function countFrames(d:Dynamic):Int {
	var n:Int = 1;
	try {
		var tmp:Dynamic = {name: "__cnt", anim: d.anim, fps: 24, loop: false, x: 0, y: 0, indices: [], animType: d.animType, label: d.label};
		XMLUtil.addAnimToSprite(ch, tmp);
		var fa:Dynamic = flxAnim("__cnt");
		if (fa != null) n = fa.frames.length;
		try ch.animation.remove("__cnt") catch (ex:Dynamic) {}
		try ch.animOffsets.remove("__cnt") catch (ex:Dynamic) {}
		try ch.animDatas.remove("__cnt") catch (ex:Dynamic) {}
	} catch (ex:Dynamic) {}
	return Std.int(Math.max(1, n));
}

function idxOpen() {
	var d:Dynamic = ch.animDatas.get(cur);
	if (d == null) return;
	idxN = countFrames(d);
	idxFrom = 1;
	idxTo = idxN;
	if (d.indices != null && d.indices.length > 0) {
		var mn:Int = d.indices[0];
		var mx:Int = d.indices[0];
		for (v in d.indices) { if (v < mn) mn = v; if (v > mx) mx = v; }
		idxFrom = Std.int(Math.min(idxN, mn + 1));
		idxTo = Std.int(Math.min(idxN, mx + 1));
	}
	closeModal();
	var g:Dynamic = gNew();
	gBegin(g);
	idxTxt = [];
	var pw:Float = 520;
	var px:Float = (W - pw) / 2;
	var py:Float = 150;
	rect(0, 0, W, H, 0xFF000000).alpha = 0.6;
	panel(px, py, pw, 330);
	label(px + 16, py + 12, pw - 32, "Frames de " + cur + "  (el sprite tiene " + idxN + ")", 20, "left");
	idxRow(px + 16, py + 62, "Desde", true);
	idxRow(px + 16, py + 126, "Hasta", false);
	idxTxt.push(label(px + 16, py + 190, pw - 32, "", 18, "center"));
	mkBtn(px + 16, py + 250, 150, 54, "Todos", function() { setIndices([]); closeModal(); }, false);
	mkBtn(px + 176, py + 250, 150, 54, "Cancelar", function() { closeModal(); }, false);
	mkBtn(px + pw - 166, py + 250, 150, 54, "Aplicar", function() { idxApply(); }, true);
	gEnd(g);
	modal = g;
	modalMenu = false;
	idxRefresh();
}

function idxRow(x:Float, y:Float, title:String, isFrom:Bool) {
	label(x, y + 14, 120, title, 22, "left");
	repAdd(mkBtn(x + 140, y, 70, 54, "-", function() { idxStep(isFrom, -1); }, false));
	idxTxt.push(label(x + 214, y + 12, 100, "", 26, "center"));
	repAdd(mkBtn(x + 318, y, 70, 54, "+", function() { idxStep(isFrom, 1); }, false));
}

function idxStep(isFrom:Bool, d:Int) {
	if (isFrom) idxFrom = Std.int(Math.max(1, Math.min(idxTo, idxFrom + d)));
	else idxTo = Std.int(Math.max(idxFrom, Math.min(idxN, idxTo + d)));
	idxRefresh();
}

function idxRefresh() {
	if (idxTxt.length < 3) return;
	idxTxt[0].text = Std.string(idxFrom);
	idxTxt[1].text = Std.string(idxTo);
	idxTxt[2].text = "se usan " + (idxTo - idxFrom + 1) + " de " + idxN + " frames";
}

function idxApply() {
	var l:Array<Int> = [];
	if (!(idxFrom == 1 && idxTo == idxN)) { for (i in (idxFrom - 1)...idxTo) l.push(i); }
	setIndices(l);
	closeModal();
}

function setIndices(l:Array<Int>) {
	var d:Dynamic = ch.animDatas.get(cur);
	if (d == null) return;
	d.indices = l;
	reAdd(cur);
	dirty = true;
	undoS.push(["pers", "", null, null]);
	playCur();
	for (g in ghosts) { if (g[0] == cur) ghostSync(g); }
	fieldsRefresh();
	toast(l.length == 0 ? "usa todos los frames" : "usa " + l.length + " frames");
}

// =====================================================================
//  color del icono
// =====================================================================
function colHex():String {
	var c:Int = 0;
	try { if (ch.iconColor != null) c = ch.iconColor; } catch (ex:Dynamic) {}
	if (c == 0) return "(sin color)";
	return "#" + StringTools.hex(c & 0xFFFFFF, 6);
}

function colorOpen() {
	var c:Int = 0xFFFFFFFF;
	try { if (ch.iconColor != null) c = ch.iconColor; } catch (ex:Dynamic) {}
	colR = (c >> 16) & 0xFF;
	colG = (c >> 8) & 0xFF;
	colB = c & 0xFF;
	closeModal();
	var g:Dynamic = gNew();
	gBegin(g);
	colTxt = [];
	var pw:Float = 560;
	var px:Float = (W - pw) / 2;
	var py:Float = 110;
	rect(0, 0, W, H, 0xFF000000).alpha = 0.6;
	panel(px, py, pw, 420);
	label(px + 16, py + 12, pw - 32, "Color del icono: " + Std.string(ch.icon), 22, "left");
	colSw = rect(px + 16, py + 54, pw - 32, 50, 0xFFFFFFFF);
	colRow(px + 16, py + 120, "R", 0);
	colRow(px + 16, py + 186, "G", 1);
	colRow(px + 16, py + 252, "B", 2);
	mkBtn(px + 16, py + 340, 150, 54, "Cancelar", function() { closeModal(); }, false);
	mkBtn(px + 176, py + 340, 150, 54, "Quitar", function() { try ch.iconColor = null catch (ex:Dynamic) {} dirty = true; closeModal(); fieldsRefresh(); }, false);
	mkBtn(px + pw - 166, py + 340, 150, 54, "Aplicar", function() { colApply(); }, true);
	gEnd(g);
	modal = g;
	modalMenu = false;
	colRefresh();
}

function colRow(x:Float, y:Float, title:String, k:Int) {
	label(x, y + 14, 60, title, 24, "left");
	repAdd(mkBtn(x + 80, y, 90, 54, "-", function() { colStep(k, -5); }, false));
	colTxt.push(label(x + 176, y + 12, 100, "", 26, "center"));
	repAdd(mkBtn(x + 280, y, 90, 54, "+", function() { colStep(k, 5); }, false));
}

function colStep(k:Int, d:Int) {
	if (k == 0) colR = Std.int(Math.max(0, Math.min(255, colR + d)));
	if (k == 1) colG = Std.int(Math.max(0, Math.min(255, colG + d)));
	if (k == 2) colB = Std.int(Math.max(0, Math.min(255, colB + d)));
	colRefresh();
}

function colRefresh() {
	if (colTxt.length < 3) return;
	colTxt[0].text = Std.string(colR);
	colTxt[1].text = Std.string(colG);
	colTxt[2].text = Std.string(colB);
	try colSw.color = 0xFF000000 | (colR << 16) | (colG << 8) | colB catch (ex:Dynamic) {}
}

function colApply() {
	try ch.iconColor = 0xFF000000 | (colR << 16) | (colG << 8) | colB catch (ex:Dynamic) { toast("no pude cambiar el color"); }
	dirty = true;
	closeModal();
	fieldsRefresh();
}

// =====================================================================
//  guardar / salir
// =====================================================================
// =====================================================================
//  V-Slice (.json): detectar, guardar y exportar (como el Character Editor de Nova)
// =====================================================================
function vsRel(n:String):String {
	return "data/characters/" + n + ".json";
}

function vsDetect(name:String) {
	isVS = false;
	vsOrig = null;
	try { if (ch.xml != null && ch.xml.x != null && ch.xml.x.get("vslice") == "true") isVS = true; } catch (ex:Dynamic) {}
	if (!isVS) return;
	try {
		var t:String = Assets.getText(Paths.file(vsRel(name)));
		if (t != null && t != "") vsOrig = Json.parse(t);
	} catch (ex:Dynamic) { trace("[MiCharacterEditor] no pude leer el json de " + name + ": " + Std.string(ex)); }
}

function vsNum(v:Dynamic, d:Float):Float {
	var f:Float = Std.parseFloat(Std.string(v));
	return Math.isNaN(f) ? d : f;
}

function vsStrip(p:String):String {
	if (p == null) return "";
	var i:Int = p.indexOf(":");
	return i >= 0 ? p.substr(i + 1) : p;
}

function saveVSlice(copy:Bool) {
	if (ch == null) return;
	try {
		var x:Dynamic = ch.buildXML(names);
		var scl:Float = vsNum(x.get("scale"), 1);
		var d:Dynamic = (isVS && vsOrig != null && !copy) ? vsOrig : (vsOrig != null ? Json.parse(Json.stringify(vsOrig)) : {});
		var fresh:Bool = !Reflect.hasField(d, "version");
		if (fresh) {
			Reflect.setField(d, "version", "1.0.0");
			Reflect.setField(d, "renderType", ch.isAnimate ? "animateatlas" : "sparrow");
			Reflect.setField(d, "startingAnimation", "idle");
		}
		Reflect.setField(d, "name", Reflect.hasField(d, "name") && !savingAs && !copy ? Reflect.field(d, "name") : chName);
		// sprite
		var sp:String = x.get("sprite");
		if (sp == null || sp == "") sp = chName;
		var ap:String = sp.substr(0, 3) == "../" ? sp.substr(3) : "characters/" + sp;
		if (!Reflect.hasField(d, "assetPath") || vsStrip(Std.string(Reflect.field(d, "assetPath"))) != ap) Reflect.setField(d, "assetPath", ap);
		// valores simples (el xml de Codename junta los offsets con la escala: se deshace)
		var ox:Float = Math.round(vsNum(x.get("x"), 0) / (1 + scl) * 100) / 100;
		var oy:Float = Math.round(vsNum(x.get("y"), 0) / (1 + scl) * 100) / 100;
		Reflect.setField(d, "offsets", [ox, oy]);
		Reflect.setField(d, "cameraOffsets", [vsNum(x.get("camx"), 0), vsNum(x.get("camy"), 0)]);
		Reflect.setField(d, "scale", scl);
		Reflect.setField(d, "isPixel", x.get("antialiasing") == "false");
		Reflect.setField(d, "singTime", vsNum(x.get("holdTime"), 4));
		Reflect.setField(d, "flipX", x.get("flipX") == "true");
		var di:Int = 1;
		try di = ch.beatInterval catch (ex:Dynamic) {}
		var od:Dynamic = Reflect.field(d, "danceEvery");
		if (od == null || Math.max(1, Math.round(vsNum(od, 1))) != di) Reflect.setField(d, "danceEvery", di);
		var hi:Dynamic = Reflect.field(d, "healthIcon");
		if (hi == null) hi = {};
		var ic:String = x.get("icon");
		Reflect.setField(hi, "id", ic == null || ic == "" ? chName : ic);
		Reflect.setField(d, "healthIcon", hi);
		// animaciones: se parte de la original para no perder assetPath, animType, etc.
		var oldA:Array<Dynamic> = [];
		try { var oa:Dynamic = Reflect.field(d, "animations"); if (oa != null) oldA = oa; } catch (ex:Dynamic) {}
		var arr:Array<Dynamic> = [];
		for (n in names) {
			var ad:Dynamic = ch.animDatas.get(n);
			if (ad == null) continue;
			var ob:Dynamic = null;
			for (o in oldA) { if (Std.string(Reflect.field(o, "name")) == n) { ob = o; break; } }
			if (ob == null) ob = {};
			Reflect.setField(ob, "name", n);
			Reflect.setField(ob, "prefix", Std.string(ad.anim));
			var of:Array<Float> = offOf(n);
			Reflect.setField(ob, "offsets", [of[0], of[1]]);
			Reflect.setField(ob, "frameRate", ad.fps);
			Reflect.setField(ob, "looped", ad.loop == true);
			if (ad.indices != null && ad.indices.length > 0) Reflect.setField(ob, "frameIndices", [for (i in ad.indices) Std.int(i)]);
			else Reflect.deleteField(ob, "frameIndices");
			arr.push(ob);
		}
		Reflect.setField(d, "animations", arr);
		var out:String = Json.stringify(d, null, "  ");
		var p:String = null;
		if (!savingAs && !copy) { try p = Paths.assetsTree.getPath(Paths.file(vsRel(chName))) catch (ex:Dynamic) {} }
		if (p == null || p == "") p = Paths.getAssetsRoot() + "/" + vsRel(chName);
		CoolUtil.safeSaveFile(p, out);
		if (!copy) dirty = false;
		toast("guardado: " + chName + ".json (V-Slice)");
	} catch (ex:Dynamic) {
		toast("error al guardar json: " + Std.string(ex).substr(0, 60));
	}
}

// ventana de icono (Icon Info de Nova): escala, pixel y voltear
function vsIconOpen() {
	if (vsOrig == null) { toast("este personaje no tiene json que editar"); return; }
	var hi:Dynamic = Reflect.field(vsOrig, "healthIcon");
	if (hi == null) { hi = {}; Reflect.setField(vsOrig, "healthIcon", hi); }
	var sc:Float = vsNum(Reflect.field(hi, "scale"), 1);
	var px:Bool = Reflect.field(hi, "isPixel") == true;
	var fx:Bool = Reflect.field(hi, "flipX") == true;
	openChooser("Icono V-Slice", ["Escala: " + sc, "Pixel: " + (px ? "si" : "no"), "Voltear X: " + (fx ? "si" : "no")], function(i:Int) {
		if (i == 0) askText("Escala del icono", Std.string(sc), function(t:String) { Reflect.setField(hi, "scale", vsNum(t, 1)); dirty = true; vsIconOpen(); });
		else if (i == 1) { Reflect.setField(hi, "isPixel", !px); dirty = true; vsIconOpen(); }
		else { Reflect.setField(hi, "flipX", !fx); dirty = true; vsIconOpen(); }
	}, 1, "Cerrar", null);
}

function saveChar() {
	if (ch == null) return;
	if (isVS) { saveVSlice(false); return; }
	try {
		var xml:Dynamic = ch.buildXML(names);
		var out:String = "<!DOCTYPE codename-engine-character>\n" + Printer.print(xml, true);
		var p:String = null;
		if (!savingAs) { try p = Paths.assetsTree.getPath(Paths.xml("characters/" + chName)) catch (ex:Dynamic) {} }
		if (p == null || p == "") p = Paths.getAssetsRoot() + "/data/characters/" + chName + ".xml";
		CoolUtil.safeSaveFile(p, out);
		dirty = false;
		toast("guardado: " + chName + ".xml");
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
		var cs:Dynamic = Type.resolveClass("funkin.editors.character.CharacterSelection");
		FlxG.switchState(Type.createInstance(cs, []));
	} catch (ex:Dynamic) {
		FlxG.switchState(new MainMenuState());
	}
}
