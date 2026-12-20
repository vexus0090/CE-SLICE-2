// =====================================================================
//  GBBrowser v2 - descargador de mods de GameBanana (pantalla completa)
//  Se abre desde la pestana "Descargar" del selector de mods.
//  La red y la descompresion las hace funkin.backend.utils.GBClient (hilos aparte).
//  Todo se anota en latest.log con el prefijo [GB].
// =====================================================================
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxCamera;
import flixel.text.FlxText;
import haxe.Json;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.utils.Assets;
import funkin.backend.utils.GBClient;

var API:String = "https://gamebanana.com/apiv11/";
var GAME:String = "8694";
var PER:Int = 20;

// colores
var C_BG:Int = 0xFF0E1017;
var C_HDR:Int = 0xFF0B0D13;
var C_PANEL:Int = 0xFF161924;
var C_ROW:Int = 0xFF1C2030;
var C_CHIP:Int = 0xFF222740;
var C_ACC:Int = 0xFF18B6F2;
var C_OK:Int = 0xFF2E9E5B;
var C_RED:Int = 0xFFD23A5A;
var C_DIM:Int = 0xFF8A93A8;
var FONT:String = null;

var W:Float = 1280;
var H:Float = 720;
var M:Float = 34;
var HDR:Float = 84;
var FOOT:Float = 44;
var bodyY:Float = 96;
var bodyH:Float = 560;
var leftX:Float = 34;
var leftW:Float = 600;
var rightX:Float = 660;
var rightW:Float = 560;
var listY:Float = 154;
var listH:Float = 480;
var uiCam:FlxCamera = null;
var topCam:FlxCamera = null;
var listCam:FlxCamera = null;
var uiScaled:Bool = false;

// listas / modos
var MODES:Array<Dynamic> = [];
var mode:Int = 0;
var cat:Int = 0;
var CATS:Array<String> = ["Todos", "V-Slice", "Codename", "Psych Engine", "Skins"];
var CAT_Q:Array<String> = ["", "V-Slice", "Codename Engine", "Psych Engine", "Skin"];
var INST:Int = 5; // cat == INST -> vista de instalados
var updMap:Dynamic = {};
var updPending:Int = 0;
var updCount:Int = 0;
var updChecked:Bool = false;
var dlJob:Dynamic = null;
var DLV:Int = 6;
var SAV:Int = 7; // vista de mods guardados
var dlViewT:Float = 0;
var query:String = "";
var page:Int = 1;
var gen:Int = 0;
var tryIdx:Int = 0;
var bestMods:Array<Dynamic> = [];
var loading:Bool = false;
var hasMore:Bool = true;
var totalCount:Int = 0;
var msg:String = "";

var allMods:Array<Dynamic> = [];   // todo lo cargado
var cards:Array<Dynamic> = [];     // lo que se ve (filtrado por categoria)
var listObjs:Array<Dynamic> = [];
var contentH:Float = 0;
var moreBtn:Dynamic = null;
var selIdx:Int = -1;
var selBar:Dynamic = null;
var thumbOf:Dynamic = {};
var thumbTried:Dynamic = {};
var imgTried:Dynamic = {};

// pantalla
var hdrObjs:Array<Dynamic> = [];
var hdrBtns:Array<Dynamic> = [];
var leftObjs:Array<Dynamic> = [];
var leftBtns:Array<Dynamic> = [];
var detObjs:Array<Dynamic> = [];
var detBtns:Array<Dynamic> = [];
var footObjs:Array<Dynamic> = [];
var footBtns:Array<Dynamic> = [];
var footTxt:Dynamic = null;
var footDl:Dynamic = null;
var footBar:Dynamic = null;
var BAR_X:Float = 0;
var BAR_W:Float = 470;
var toastTxt:Dynamic = null;
var toastBg:Dynamic = null;
var toastT:Float = 0;

// detalle
var detCache:Dynamic = {};
var detId:String = "";
var detRec:Dynamic = null;
var detJson:Dynamic = null;
var detImgs:Array<String> = [];
var imgIdx:Int = 0;
var imgSpr:Dynamic = null;
var imgBytes:Dynamic = {};
var fileIdx:Int = 0;
var zipFiles:Array<Dynamic> = [];
var dlId:String = "";
var dlName:String = "";
var dlModId:String = "";
var dlTs:Dynamic = null;
var dlQueue:Array<Dynamic> = [];
var noZip:Dynamic = {};
var onlyZip:Bool = false;
var delArm:String = "";
var needRefilter:Float = 0;
var preAsked:Dynamic = {};

// cuenta
var acct:Dynamic = null;
var acctBmp:Dynamic = null;

// modal
var modalObjs:Array<Dynamic> = [];
var modalBtns:Array<Dynamic> = [];
var modalKind:String = "";
var kbText:String = "";
var kbObj:Dynamic = null;
var kbShift:Bool = false;

// entrada
var wasDown:Bool = false;
var dStartX:Float = 0;
var dStartY:Float = 0;
var dScroll:Float = 0;
var dMoved:Bool = false;
var dInList:Bool = false;
var vel:Float = 0;
var mobTick:Int = 0;

// ---------------------------------------------------------------------
// "mapas" simples (objeto dinamico): los Map<> escritos como [] fallan en hscript
function mget(o:Dynamic, k:String):Dynamic { return Reflect.field(o, k); }
function mset(o:Dynamic, k:String, v:Dynamic) { Reflect.setField(o, k, v); }
function mhas(o:Dynamic, k:String):Bool { return Reflect.hasField(o, k); }

function fpsHide(hide:Bool) {
	try {
		var fc:Dynamic = Type.resolveClass("funkin.backend.system.framerate.Framerate");
		if (fc == null) return;
		for (n in ["fpsCounter", "memoryCounter", "codenameBuildField"]) {
			try { var o:Dynamic = Reflect.getProperty(fc, n); if (o != null) o.visible = !hide; } catch (ex:Dynamic) {}
		}
	} catch (ex:Dynamic) {}
}

function enc(s:String):String {
	try return StringTools.urlEncode(s) catch (ex:Dynamic) {}
	return s;
}

// pantalla completa (sin barras negras): la misma escala que usan los editores
function goFull() {
	try {
		var uis:Dynamic = Type.resolveClass("funkin.editors.ui.UIState");
		Reflect.callMethod(uis, Reflect.field(uis, "setResolutionAware"), []);
		FlxG.scaleMode.onMeasure(Std.int(FlxG.stage.stageWidth), Std.int(FlxG.stage.stageHeight));
		uiScaled = true;
	} catch (ex:Dynamic) { trace("[GB] pantalla completa fallo: " + Std.string(ex)); }
}

function leaveFull() {
	if (!uiScaled) return;
	uiScaled = false;
	try {
		var uis:Dynamic = Type.resolveClass("funkin.editors.ui.UIState");
		Reflect.setField(uis, "resolutionAware", false);
		for (c in FlxG.cameras.list) { c.width = FlxG.initialWidth; c.height = FlxG.initialHeight; }
		var mn:Dynamic = Type.resolveClass("funkin.backend.system.Main");
		FlxG.scaleMode = Reflect.field(mn, "scaleMode");
		FlxG.scaleMode.onMeasure(Std.int(FlxG.stage.stageWidth), Std.int(FlxG.stage.stageHeight));
	} catch (ex:Dynamic) { trace("[GB] salir de pantalla completa fallo: " + Std.string(ex)); }
}

function buildModes() {
	var idx:String = API + "Mod/Index?_nPage=%P%&_nPerpage=" + PER + "&_aFilters%5BGeneric_Game%5D=" + GAME;
	var sub:String = API + "Game/" + GAME + "/Subfeed?_nPage=%P%&_nPerpage=" + PER;
	MODES = [
		{name: "Populares", urls: [idx + "&_sSort=Generic_MostDownloaded", sub + "&_sSort=default&_csvModelInclusions=Mod", sub + "&_sSort=default"]},
		{name: "Nuevos", urls: [idx + "&_sSort=Generic_Newest", sub + "&_sSort=new&_csvModelInclusions=Mod", sub + "&_sSort=new"]},
		{name: "Top likes", urls: [idx + "&_sSort=Generic_MostLiked", idx + "&_sSort=Generic_MostViewed", sub + "&_sSort=default&_csvModelInclusions=Mod"]}
	];
}

function urlsFor():Array<String> {
	var qq:String = query != "" ? query : CAT_Q[cat];
	if (qq != "") {
		var q:String = enc(qq);
		return [
			API + "Util/Search/Results?_sSearchString=" + q + "&_idGameRow=" + GAME + "&_sModelName=Mod&_nPage=%P%&_nPerpage=" + PER,
			API + "Mod/Index?_nPage=%P%&_nPerpage=" + PER + "&_aFilters%5BGeneric_Game%5D=" + GAME + "&_aFilters%5BGeneric_Name%5D=contains," + q
		];
	}
	return MODES[mode].urls;
}

// =====================================================================
//  dibujo
// =====================================================================
function rrGraphic(w:Int, h:Int, r:Int):Dynamic {
	if (w < 2) w = 2;
	if (h < 2) h = 2;
	var key:String = "gbrr_" + w + "_" + h + "_" + r;
	var g:Dynamic = FlxG.bitmap.get(key);
	if (g != null && g.bitmap != null) return g;
	var sh = new Shape();
	sh.graphics.beginFill(0xFFFFFF, 1);
	sh.graphics.drawRoundRect(0, 0, w, h, r * 2, r * 2);
	sh.graphics.endFill();
	var bd = new BitmapData(w, h, true, 0x00000000);
	bd.draw(sh);
	return FlxG.bitmap.add(bd, false, key);
}

function rr(x:Float, y:Float, w:Float, h:Float, r:Int, c:Int, cam:Dynamic, store:Array<Dynamic>):Dynamic {
	var s = new FlxSprite(x, y);
	s.loadGraphic(rrGraphic(Std.int(w), Std.int(h), r));
	s.color = c;
	s.cameras = [cam];
	s.scrollFactor.set(0, 0);
	add(s);
	if (store != null) store.push(s);
	return s;
}

function box(x:Float, y:Float, w:Float, h:Float, c:Int, cam:Dynamic, store:Array<Dynamic>):Dynamic {
	var s = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFFFFFFFF);
	s.color = c;
	s.scale.set(w, h);
	s.updateHitbox();
	s.setPosition(x, y);
	s.cameras = [cam];
	s.scrollFactor.set(0, 0);
	add(s);
	if (store != null) store.push(s);
	return s;
}

function label(x:Float, y:Float, w:Float, s:String, size:Int, align:String, cam:Dynamic, store:Array<Dynamic>, color:Int):Dynamic {
	var t = new FlxText(x, y, w, s, size);
	t.setFormat(FONT, size, color, align);
	t.cameras = [cam];
	t.scrollFactor.set(0, 0);
	add(t);
	if (store != null) store.push(t);
	return t;
}

function clip(s:String, n:Int):String {
	if (s == null) return "";
	return s.length > n ? s.substr(0, n - 1) + "..." : s;
}

// boton con fondo redondeado: [x, y, w, h, cb, fondo, texto]
function tint(c:Int, k:Float):Int {
	var r:Int = Std.int(Math.min(255, ((c >> 16) & 0xFF) * k));
	var g:Int = Std.int(Math.min(255, ((c >> 8) & 0xFF) * k));
	var b:Int = Std.int(Math.min(255, (c & 0xFF) * k));
	return 0xFF000000 | (r << 16) | (g << 8) | b;
}

// panel con borde fino: fondo + marco
function panel(x:Float, y:Float, w:Float, h:Float, c:Int, cam:Dynamic, store:Array<Dynamic>):Dynamic {
	box(x, y, w, h, 0xFF2A2F42, cam, store);
	return box(x + 2, y + 2, w - 4, h - 4, c, cam, store);
}

// boton al estilo de los editores: marco negro, mitad de arriba clara y la de abajo oscura
// [x, y, w, h, cb, fondo(arriba), texto]
function mkBtn(x:Float, y:Float, w:Float, h:Float, text:String, cb:Dynamic, color:Int, btns:Array<Dynamic>, store:Array<Dynamic>, size:Int, cam:Dynamic):Array<Dynamic> {
	var topC:Int = 0xFF34363E;
	var botC:Int = 0xFF1F2026;
	if (color != C_CHIP && color != 0xFF12141C) { topC = tint(color, 1.0); botC = tint(color, 0.68); }
	if (color == 0xFF12141C) { topC = 0xFF1A1B20; botC = 0xFF121317; }
	box(x, y, w, h, 0xFF050608, cam, store);
	var hh:Float = Math.floor((h - 4) / 2);
	var bg = box(x + 2, y + 2, w - 4, hh, topC, cam, store);
	box(x + 2, y + 2 + hh, w - 4, h - 4 - hh, botC, cam, store);
	var fs:Int = size;
	while (fs > 9 && text.length * fs * 0.86 > w - 14) fs--;
	var t = label(x, y + (h - fs * 1.25) / 2, w, text, fs, "center", cam, store, 0xFFFFFFFF);
	var b:Array<Dynamic> = [x, y, w, h, cb, bg, t];
	if (btns != null) btns.push(b);
	return b;
}

function clearObjs(arr:Array<Dynamic>) {
	for (o in arr) { try { remove(o, true); o.destroy(); } catch (ex:Dynamic) {} }
	arr.resize(0);
}

// imagen recortada para llenar w x h con esquinas redondeadas (r = 0: sin redondear); contain = true: se ve completa
function fitBmp(src:Dynamic, w:Int, h:Int, r:Int, contain:Bool, bg:Int):Dynamic {
	var out = new BitmapData(w, h, true, contain ? bg : 0x00000000);
	var sw:Float = src.width;
	var sh:Float = src.height;
	var k:Float = contain ? Math.min(w / sw, h / sh) : Math.max(w / sw, h / sh);
	var m = new Matrix();
	m.scale(k, k);
	m.translate((w - sw * k) / 2, (h - sh * k) / 2);
	out.draw(src, m, null, null, null, true);
	if (r > 0) {
		var mk = new Shape();
		mk.graphics.beginFill(0xFFFFFF, 1);
		mk.graphics.drawRoundRect(0, 0, w, h, r * 2, r * 2);
		mk.graphics.endFill();
		var mb = new BitmapData(w, h, true, 0x00000000);
		mb.draw(mk);
		out.copyChannel(mb, mb.rect, new Point(0, 0), 8, 8);
		mb.dispose();
	}
	return out;
}

function toast(s:String) {
	if (toastTxt == null) return;
	toastTxt.text = s;
	toastTxt.visible = true;
	toastBg.visible = true;
	toastT = 3.5;
}

function inRect(x:Float, y:Float, rx:Float, ry:Float, rw:Float, rh:Float):Bool {
	return x >= rx && x <= rx + rw && y >= ry && y <= ry + rh;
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

function hideMobile() {
	try {
		var bad:Array<String> = ["mobile", "touchbutton", "virtualpad", "backbutton", "hitbox", "joystick", "touchpad", "dpad"];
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

// =====================================================================
//  create / destroy
// =====================================================================
function create() {
	fpsHide(true);
	hideMobile();
	goFull();
	// recupera las descargas que siguieron corriendo mientras estabas fuera de la pantalla
	dlId = GBClient.ui.dlId;
	dlName = GBClient.ui.dlName;
	dlModId = GBClient.ui.dlModId;
	dlTs = GBClient.ui.dlTs;
	dlJob = GBClient.ui.dlJob;
	dlQueue = GBClient.ui.queue;
	W = FlxG.width;
	H = FlxG.height;
	trace("[GB] pantalla " + W + "x" + H + " (completa: " + uiScaled + ")");
	try { var fp:String = Paths.font("FridayNight.ttf"); if (Assets.exists(fp)) FONT = fp; } catch (ex:Dynamic) {}
	if (FONT == null) { try { var fp2:String = Paths.font("Tardling-Solid.ttf"); if (Assets.exists(fp2)) FONT = fp2; } catch (ex:Dynamic) {} }
	try FlxG.mouse.visible = true catch (ex:Dynamic) {}
	FlxG.camera.bgColor = C_BG;

	M = 34;
	bodyY = HDR + 10;
	bodyH = H - HDR - FOOT - 20;
	leftX = M;
	leftW = Math.floor((W - M * 2 - 20) * 0.45);
	rightX = leftX + leftW + 20;
	rightW = W - M - rightX;
	listY = bodyY + 130;
	listH = bodyH - 130 - 8;

	// orden de dibujo: fondo/UI -> lista (encima de su panel) -> ventanas y avisos
	uiCam = new FlxCamera();
	uiCam.bgColor = 0x00000000;
	FlxG.cameras.add(uiCam, false);
	listCam = new FlxCamera(Std.int(leftX), Std.int(listY), Std.int(leftW), Std.int(listH));
	listCam.bgColor = 0x00000000;
	FlxG.cameras.add(listCam, false);
	topCam = new FlxCamera();
	topCam.bgColor = 0x00000000;
	FlxG.cameras.add(topCam, false);

	try { var sv:Dynamic = FlxG.save.data.gbUser; if (sv != null && sv.id != null) acct = sv; } catch (ex:Dynamic) {}

	try GBClient.prepareArchive() catch (ex:Dynamic) {}
	buildModes();
	buildHeader();
	buildLeftPanel();
	buildFooter();
	buildDetail();
	toastBg = rr(W / 2 - 330, H - FOOT - 74, 660, 46, 12, 0xFF000000, topCam, null);
	toastBg.alpha = 0.85;
	toastBg.visible = false;
	toastTxt = label(W / 2 - 320, H - FOOT - 64, 640, " ", 18, "center", topCam, null, 0xFFFFFFFF);
	toastTxt.visible = false;
	if (acct != null && acct.avatar != null) GBClient.fetchBytes("av:" + acct.id, acct.avatar);
	loadList(true);
}

function destroy() {
	sysKbOff();
	fpsHide(false);
	try FlxG.cameras.remove(listCam, true) catch (ex:Dynamic) {}
	try FlxG.cameras.remove(uiCam, true) catch (ex:Dynamic) {}
	try FlxG.cameras.remove(topCam, true) catch (ex:Dynamic) {}
	leaveFull();
}

function exitState() {
	try { FlxG.switchState(Type.createInstance(Type.resolveClass("funkin.menus.MainMenuState"), [])); } catch (ex:Dynamic) {
		try { FlxG.switchState(Type.createInstance(Type.resolveClass("funkin.menus.TitleState"), [])); } catch (e2:Dynamic) {}
	}
}

// =====================================================================
//  cabecera
// =====================================================================
var backSpr:Dynamic = null;
var backIdle:Dynamic = null;
var backDown:Dynamic = null;
var backRect:Array<Dynamic> = null;
var backPressed:Bool = false;
var accX:Float = 0;
var accW:Float = 190;


function buildHeader() {
	clearObjs(hdrObjs);
	hdrBtns = [];
	box(0, 0, W, HDR, C_HDR, uiCam, hdrObjs);
	box(0, HDR - 1, W, 1, 0xFF2A2F42, uiCam, hdrObjs);
	var hm:Float = 24;
	try {
		var lg = new FlxSprite(hm, 12);
		lg.loadGraphic(Paths.image("gamebanana/logo"));
		var ks:Float = 58 / lg.frameHeight;
		lg.setGraphicSize(Std.int(lg.frameWidth * ks), 58);
		lg.updateHitbox();
		lg.setPosition(hm, 13);
		lg.cameras = [uiCam];
		lg.scrollFactor.set(0, 0);
		add(lg);
		hdrObjs.push(lg);
	} catch (ex:Dynamic) {}
	label(hm + 66, 20, 220, "Descargador", 22, "left", uiCam, hdrObjs, 0xFFFFFFFF);
	label(hm + 66, 48, 220, "Friday Night Funkin'", 12, "left", uiCam, hdrObjs, C_DIM);

	var by:Float = 20;
	var bh:Float = 44;
	var gap:Float = 8;
	var rx:Float = W - hm;
	// --- salir: imagen del boton de regreso
	var bs:Float = 66;
	rx -= bs;
	var bx:Float = rx;
	backSpr = new FlxSprite(bx, 12);
	try backSpr.loadGraphic(Paths.image("gamebanana/back_idle")) catch (ex:Dynamic) { trace("[GB] back_idle: " + Std.string(ex)); }
	if (backSpr.graphic != null && backSpr.frameWidth > 8) {
		backSpr.setGraphicSize(Std.int(bs), Std.int(bs * 270 / 297));
		backSpr.updateHitbox();
		backSpr.setPosition(bx, 12);
		backSpr.cameras = [uiCam];
		backSpr.scrollFactor.set(0, 0);
		add(backSpr);
		hdrObjs.push(backSpr);
		backRect = [bx - 6, 6, bs + 12, 74];
		hdrBtns.push([bx - 6, 6, bs + 12, 74, function() { exitState(); }, null, null]);
	} else {
		backSpr = null;
		backRect = null;
		mkBtn(bx - 20, by, bs + 20, bh, "< Salir", function() { exitState(); }, C_RED, hdrBtns, hdrObjs, 16, uiCam);
	}
	rx -= gap + 20;
	// --- cuenta
	var online:Bool = acct != null;
	var accBw:Float = 112;
	rx -= accBw;
	accX = rx;
	var nm:String = online ? clip(Std.string(acct.name), 9) : "Cuenta";
	mkBtn(rx, by, accBw, bh, nm, function() { openAccount(); }, online ? 0xFF1E5C3A : C_CHIP, hdrBtns, hdrObjs, 15, uiCam);
	if (acctBmp != null) {
		var ar:Dynamic = rr(rx + 6, by + 7, 30, 30, 15, 0xFF2A3350, uiCam, hdrObjs);
		try { ar.loadGraphic(acctBmp); ar.color = 0xFFFFFFFF; ar.setGraphicSize(30, 30); ar.updateHitbox(); ar.setPosition(rx + 6, by + 7); } catch (ex:Dynamic) {}
	} else rr(rx + 8, by + 17, 10, 10, 5, online ? 0xFF3DDC84 : 0xFF777B88, uiCam, hdrObjs);
	rx -= gap;
	// --- descargas (activas + historial)
	var nAct:Int = GBClient.ui.queue.length + (dlId != "" ? 1 : 0);
	var dW:Float = 150;
	rx -= dW;
	mkBtn(rx, by, dW, bh, nAct > 0 ? "Descargas (" + nAct + ")" : "Descargas", function() { cat = DLV; query = ""; buildLeftPanel(); applyFilter(); buildHeader(); }, cat == DLV ? 0xFF1E3A5C : (nAct > 0 ? 0xFF1E5C3A : C_CHIP), hdrBtns, hdrObjs, 15, uiCam);
	rx -= gap;
	// --- guardados
	var gW:Float = 118;
	rx -= gW;
	var nSav:Int = savedList().length;
	mkBtn(rx, by, gW, bh, nSav > 0 ? "Guardados (" + nSav + ")" : "Guardados", function() { cat = SAV; query = ""; buildLeftPanel(); applyFilter(); buildHeader(); }, cat == SAV ? 0xFF1E3A5C : C_CHIP, hdrBtns, hdrObjs, 14, uiCam);
	var limit:Float = rx - gap;
	// --- pestanas + buscador (a la izquierda de lo anterior)
	var tabX:Float = hm + 232;
	var tw:Array<Float> = [118, 92, 106];
	for (i in 0...MODES.length) {
		var k:Int = i;
		var on:Bool = query == "" && mode == i && cat < INST;
		mkBtn(tabX, by, tw[i], bh, MODES[i].name, function() { query = ""; mode = k; if (cat >= INST) cat = 0; buildHeader(); buildLeftPanel(); loadList(true); }, on ? 0xFF1E3A5C : C_CHIP, hdrBtns, hdrObjs, 15, uiCam);
		tabX += tw[i] + 6;
	}
	var sx:Float = tabX + 8;
	var searchW:Float = Math.max(90, limit - sx);
	var sTxt:String = query == "" ? "Buscar..." : clip(query, 14);
	var sb = mkBtn(sx, by, searchW, bh, sTxt, function() { openKeyboard("search"); }, query != "" ? 0xFF1E3A5C : 0xFF12141C, hdrBtns, hdrObjs, 15, uiCam);
	sb[6].color = query == "" ? C_DIM : 0xFFFFFFFF;
}

// =====================================================================
//  panel izquierdo: categorias + lista
// =====================================================================
function buildLeftPanel() {
	clearObjs(leftObjs);
	leftBtns = [];
	panel(leftX, bodyY, leftW, bodyH, C_PANEL, uiCam, leftObjs);
	var chips:Array<Dynamic> = [];
	for (i in 0...CATS.length) {
		var k:Int = i;
		chips.push([CATS[i], function() { cat = k; query = ""; buildLeftPanel(); buildHeader(); loadList(true); }, cat == i ? 0xFF1E3A5C : C_CHIP]);
	}
	chips.push(["Descargados", function() { cat = INST; buildLeftPanel(); applyFilter(); buildHeader(); }, cat == INST ? 0xFF1E3A5C : C_CHIP]);
	if (cat == INST) {
		if (!updChecked) { updChecked = true; checkUpdates(false); }
		chips.push([updPending > 0 ? "Buscando... (" + updPending + ")" : "Buscar actualizaciones", function() { checkUpdates(true); }, C_CHIP]);
		if (updCount > 0) chips.push(["Actualizar todo (" + updCount + ")", function() { updateAll(); }, 0xFF1E5C3A]);
	} else if (cat < INST) {
		chips.push([onlyZip ? "Solo instalables: SI" : "Solo instalables: NO", function() { onlyZip = !onlyZip; buildLeftPanel(); applyFilter(); }, onlyZip ? 0xFF1E5C3A : C_CHIP]);
	}
	var x:Float = leftX + 10;
	var cy:Float = bodyY + 10;
	for (c in chips) {
		var w:Float = c[0].length * 11 + 26;
		if (x + w > leftX + leftW - 8) { x = leftX + 10; cy += 38; }
		mkBtn(x, cy, w, 32, c[0], c[1], c[2], leftBtns, leftObjs, 14, uiCam);
		x += w + 6;
	}
	listY = cy + 42;
	listH = bodyY + bodyH - listY - 6;
	if (listCam != null) { listCam.setPosition(leftX, listY); listCam.setSize(Std.int(leftW), Std.int(listH)); }
}

function savedList():Array<Dynamic> {
	var arr:Array<Dynamic> = [];
	try {
		var l:Dynamic = FlxG.save.data.gbSaved;
		if (l != null) { for (e in cast(l, Array<Dynamic>)) arr.push(e); }
	} catch (ex:Dynamic) {}
	return arr;
}

function isSaved(id:String):Bool {
	for (e in savedList()) { if (Std.string(e._idRow) == id) return true; }
	return false;
}

function toggleSave() {
	if (detRec == null) return;
	try {
		var cur:Array<Dynamic> = savedList();
		var rest:Array<Dynamic> = [];
		var had:Bool = false;
		for (e in cur) { if (Std.string(e._idRow) == detId) had = true; else rest.push(e); }
		if (!had) {
			var by:String = "";
			try by = Std.string(detRec._aSubmitter._sName) catch (ex:Dynamic) {}
			var rc:String = "";
			try rc = Std.string(detRec._aRootCategory._sName) catch (ex:Dynamic) {}
			rest.push({_idRow: detId, _sName: Std.string(detRec._sName), _aSubmitter: {_sName: by}, _nLikeCount: detRec._nLikeCount, _aRootCategory: {_sName: rc}, thumb: thumbUrl(detRec) != null ? thumbUrl(detRec) : (detRec.thumb != null ? detRec.thumb : null)});
			toast("Guardado en tu lista");
		} else toast("Quitado de guardados");
		FlxG.save.data.gbSaved = rest;
		FlxG.save.flush();
	} catch (ex:Dynamic) { toast("No se pudo guardar"); }
	buildHeader();
	if (cat == SAV) applyFilterKeepScroll();
	buildDetail();
	loadCarouselImage();
}

function installedList():Array<Dynamic> {
	var arr:Array<Dynamic> = [];
	try {
		var l:Dynamic = FlxG.save.data.gbInstalled;
		if (l != null) { for (e in cast(l, Array<Dynamic>)) arr.push(e); }
	} catch (ex:Dynamic) {}
	return arr;
}

function isInstalled(id:String):Bool {
	for (e in installedList()) { if (Std.string(e.id) == id) return true; }
	return false;
}

function catText(r:Dynamic):String {
	var t:String = "";
	try t += " " + Std.string(r._aRootCategory._sName) catch (ex:Dynamic) {}
	try t += " " + Std.string(r._aCategory._sName) catch (ex:Dynamic) {}
	try t += " " + Std.string(r._sName) catch (ex:Dynamic) {}
	return t.toLowerCase();
}

function applyFilter() {
	clearList();
	var shown:Array<Dynamic> = [];
	if (cat == DLV) {
		if (dlId != "") shown.push({_idRow: "dlrow_act", _sName: dlName, _aSubmitter: {_sName: "Descargando: " + clip(Std.string(GBClient.status.get(dlId)), 40)}, installed: true, dlRow: true});
		var qi:Int = 0;
		for (q in GBClient.ui.queue) { qi++; shown.push({_idRow: "dlrow_q" + qi, _sName: q.name, _aSubmitter: {_sName: "En cola (puesto " + qi + ")"}, installed: true, dlRow: true}); }
		var hi:Int = 0;
		for (h in GBClient.ui.history) { hi++; shown.push({_idRow: "dlrow_h" + hi, _sName: h.name, _aSubmitter: {_sName: h.ok ? "Descargado e instalado" : "Error: " + clip(Std.string(h.msg), 24) + " - toca para reintentar"}, installed: true, dlRow: true, retry: h.ok ? null : h.job, hist: h}); }
	} else if (cat == SAV) {
		for (e in savedList()) shown.push(e);
	} else if (cat == INST) {
		for (e in installedList()) shown.push({_idRow: e.id, _sName: e.name, _aSubmitter: {_sName: "Instalado como " + e.mod + (mget(updMap, Std.string(e.id)) == true ? "  - ACTUALIZACION" : "")}, installed: true});
	} else {
		for (r in allMods) {
			if (onlyZip && mget(noZip, Std.string(r._idRow)) == true) continue;
			shown.push(r);
		}
	}
	addCards(shown);
	if (cards.length > 0 && (selIdx < 0 || selIdx >= cards.length)) selectCard(0);
	else if (cards.length == 0) { selIdx = -1; detRec = null; buildDetail(); }
	buildFooter();
}

function clearList() {
	for (o in listObjs) { try { remove(o, true); o.destroy(); } catch (ex:Dynamic) {} }
	listObjs = [];
	cards = [];
	thumbOf = {};
	moreBtn = null;
	selBar = null;
	selIdx = -1;
	contentH = 0;
	listCam.scroll.y = 0;
}

var RH:Float = 146;
var CW:Float = 230;
var TH:Float = 92;

function addCards(mods:Array<Dynamic>) {
	if (moreBtn != null) { for (o in moreBtn[7]) { try { remove(o, true); o.destroy(); } catch (ex:Dynamic) {} } moreBtn = null; }
	for (r in mods) {
		try addCard(r) catch (ex:Dynamic) { trace("[GB] fila fallo: " + Std.string(ex)); }
	}
	addCardsTail();
}

function addCard(r:Dynamic) {
	{
		var i:Int = cards.length;
		CW = Math.floor((leftW - 30) / 2);
		var col:Int = i % 2;
		var row:Int = Std.int(i / 2);
		var x:Float = 10 + col * (CW + 10);
		var y:Float = 8 + row * (RH + 8);
		var objs:Array<Dynamic> = [];
		var cardBg = panel(x, y, CW, RH, C_ROW, listCam, objs);
		var tw:Float = CW - 8;
		var th = box(x + 4, y + 4, tw, TH, 0xFF11131C, listCam, objs);
		var nm:String = clip(Std.string(r._sName), Std.int(CW / 8.6));
		label(x + 8, y + TH + 8, CW - 16, nm, 15, "left", listCam, objs, 0xFFFFFFFF);
		var by:String = "";
		try by = Std.string(r._aSubmitter._sName) catch (ex:Dynamic) {}
		label(x + 8, y + TH + 28, CW - 90, clip(by, 16), 12, "left", listCam, objs, C_DIM);
		var lk:Dynamic = r._nLikeCount;
		var rid:String = Std.string(r._idRow);
		var info:String = (r.installed == true || lk == null) ? "" : "<3 " + fmtNum(lk);
		var infoT = label(x + CW - 88, y + TH + 28, 80, info, 12, "right", listCam, objs, C_DIM);
		if (mget(noZip, rid) == true) label(x + 8, y + TH + 44, CW - 16, "sin archivo instalable", 11, "left", listCam, objs, 0xFFE8B04A);
		// etiqueta de categoria (arriba a la izquierda) e INSTALADO (arriba a la derecha)
		var bt:String = "MOD";
		try { var rc:String = Std.string(r._aRootCategory._sName); if (rc != null && rc != "null" && rc != "") bt = rc.toUpperCase(); } catch (ex:Dynamic) {}
		if (bt.toLowerCase().indexOf("engine") >= 0) bt = "ENGINE";
		bt = clip(bt, 9);
		if (r.dlRow != true) {
			var bb = box(x + 8, y + 8, bt.length * 7 + 12, 16, 0xFF000000, listCam, objs);
			bb.alpha = 0.7;
			label(x + 8, y + 10, bt.length * 7 + 12, bt, 10, "center", listCam, objs, 0xFFFFFFFF);
		}
		var inst:Bool = isInstalled(rid);
		if (inst && r.dlRow != true) {
			box(x + CW - 82, y + 8, 74, 16, 0xFF1E5C3A, listCam, objs);
			label(x + CW - 82, y + 10, 74, "INSTALADO", 10, "center", listCam, objs, 0xFFFFFFFF);
		}
		var c:Dynamic = {x: x, y: y, id: rid, name: Std.string(r._sName), thumb: th, rec: r, info: infoT, tw: tw, th: TH};
		cards.push(c);
		for (o in objs) listObjs.push(o);
		if (r.installed != true && !mhas(detCache, c.id) && mget(preAsked, c.id) != true) {
			mset(preAsked, c.id, true);
			GBClient.fetchText("pre:" + c.id, API + "Mod/" + c.id + "/ProfilePage");
		}
		var turl:String = (r.thumb != null) ? Std.string(r.thumb) : thumbUrl(r);
		c.turl = turl;
		if (turl != null) {
			mset(thumbOf, "th:" + c.id, c);
			GBClient.fetchBytes("th:" + c.id, turl);
		}
	}
}

function addCardsTail() {
	contentH = 8 + Math.ceil(cards.length / 2) * (RH + 8);
	if (hasMore && cat < INST) {
		var objs2:Array<Dynamic> = [];
		var bg = box(leftW / 2 - 110, contentH + 4, 220, 44, 0xFF050608, listCam, objs2);
		box(leftW / 2 - 108, contentH + 6, 216, 20, 0xFF34363E, listCam, objs2);
		box(leftW / 2 - 108, contentH + 26, 216, 20, 0xFF1F2026, listCam, objs2);
		var tt = label(leftW / 2 - 110, contentH + 15, 220, "Cargar mas", 16, "center", listCam, objs2, 0xFFFFFFFF);
		moreBtn = [leftW / 2 - 110, contentH + 4, 220, 44, null, bg, tt, objs2];
		for (o in objs2) listObjs.push(o);
		contentH += 60;
	}
	contentH += 12;
}

function highlight() {
	if (selBar != null) { try { remove(selBar, true); selBar.destroy(); } catch (ex:Dynamic) {} listObjs.remove(selBar); selBar = null; }
	if (selIdx < 0 || selIdx >= cards.length) return;
	var cx:Float = cards[selIdx].x;
	var cy:Float = cards[selIdx].y;
	var sb = box(cx - 3, cy - 3, CW + 6, RH + 6, C_ACC, listCam, null);
	// va detras del resto de la tarjeta: se manda al fondo de la lista
	try { remove(sb, true); insert(0, sb); } catch (ex:Dynamic) {}
	selBar = sb;
	listObjs.push(sb);
}

// Lime no decodifica .webp: se pide convertido a jpg por wsrv.nl (proxy de imagenes gratuito)
function proxyUrl(u:String, w:Int):String {
	return "https://wsrv.nl/?output=jpg&q=85&w=" + w + "&url=" + enc(u);
}

function decodeBmp(bytes:Dynamic):Dynamic {
	// OpenFL pide un ByteArray; los bytes de la red son haxe.io.Bytes (por eso antes fallaba aunque el jpg estuviera bien)
	try {
		var BA:Dynamic = Type.resolveClass("openfl.utils.ByteArray");
		var ba:Dynamic = Reflect.callMethod(BA, Reflect.field(BA, "fromBytes"), [bytes]);
		var b:Dynamic = BitmapData.fromBytes(ba);
		if (b != null && b.width > 1 && b.height > 1) return b;
	} catch (ex:Dynamic) { trace("[GB] decode openfl: " + Std.string(ex)); }
	try {
		var IM:Dynamic = Type.resolveClass("lime.graphics.Image");
		var im:Dynamic = Reflect.callMethod(IM, Reflect.field(IM, "fromBytes"), [bytes]);
		if (im != null) {
			var b2:Dynamic = BitmapData.fromImage(im);
			if (b2 != null && b2.width > 1 && b2.height > 1) return b2;
		}
	} catch (ex:Dynamic) { trace("[GB] decode lime: " + Std.string(ex)); }
	return null;
}

function thumbUrl(r:Dynamic):String {
	try {
		var im:Dynamic = r._aPreviewMedia._aImages[0];
		var base:String = Std.string(im._sBaseUrl);
		var cand:Array<String> = [];
		for (k in ["_sFile530", "_sFile220", "_sFile100", "_sFile"]) {
			var f:Dynamic = Reflect.field(im, k);
			if (f != null) cand.push(Std.string(f));
		}
		for (f in cand) { if (f.toLowerCase().indexOf(".webp") < 0) return base + "/" + f; }
		if (cand.length > 0) return base + "/" + cand[0];
	} catch (ex:Dynamic) {}
	return null;
}

function onThumb(res:Dynamic) {
	var c:Dynamic = mget(thumbOf, res.id);
	if (c == null) return;
	trace("[GB] miniatura recibida " + res.id + " bytes=" + (res.bytes == null ? -1 : res.bytes.length) + " err=" + Std.string(res.error));
	if (res.error != null || res.bytes == null) {
		trace("[GB] miniatura sin datos " + res.id + " " + Std.string(res.error));
		if (c.turl != null && mget(thumbTried, c.id) != true) { mset(thumbTried, c.id, true); GBClient.fetchBytes("th:" + c.id, proxyUrl(c.turl, 320)); }
		return;
	}
	var src:Dynamic = decodeBmp(res.bytes);
	if (src == null) {
		if (mget(thumbTried, c.id) != true) {
			mset(thumbTried, c.id, true);
			trace("[GB] miniatura no decodifica (webp?), pidiendo version jpg: " + c.id);
			GBClient.fetchBytes("th:" + c.id, proxyUrl(c.turl, 320));
		}
		return;
	}
	try {
		var th:Dynamic = c.thumb;
		var bd:Dynamic = fitBmp(src, Std.int(c.tw), Std.int(c.th), 0, false, 0);
		th.loadGraphic(bd, false, 0, 0, true);
		th.color = 0xFFFFFFFF;
		th.alpha = 1;
		th.visible = true;
		th.scale.set(1, 1);
		th.updateHitbox();
		th.setPosition(c.x + 4, c.y + 4);
		trace("[GB] miniatura ok " + c.id + " " + src.width + "x" + src.height);
	} catch (ex:Dynamic) { trace("[GB] miniatura no se pudo decodificar (webp?) " + res.id + ": " + Std.string(ex)); }
}

// =====================================================================
//  lista desde la API
// =====================================================================
function loadList(reset:Bool) {
	if (cat >= INST) { applyFilter(); return; }
	if (reset) {
		page = 1;
		hasMore = true;
		allMods = [];
		clearList();
	}
	gen++;
	tryIdx = 0;
	bestMods = [];
	loading = true;
	msg = "Cargando...";
	buildFooter();
	requestList();
}

function goPage(p:Int) {
	if (p < 1 || cat >= INST) return;
	GBClient.clearPending();
	preAsked = {};
	page = p;
	hasMore = true;
	allMods = [];
	clearList();
	GBClient.clearPending();
	preAsked = {};
	gen++;
	tryIdx = 0;
	bestMods = [];
	loading = true;
	msg = "Cargando...";
	buildFooter();
	requestList();
}

function requestList() {
	var urls:Array<String> = urlsFor();
	if (tryIdx >= urls.length) { finishList(); return; }
	var url:String = StringTools.replace(urls[tryIdx], "%P%", Std.string(page));
	trace("[GB] GET " + url);
	GBClient.fetchText("list:" + gen + ":" + tryIdx, url);
}

function finishList() {
	loading = false;
	var mods:Array<Dynamic> = bestMods;
	hasMore = mods.length >= 5;
	msg = (mods.length == 0 && allMods.length == 0) ? "Sin resultados (revisa latest.log, lineas [GB])" : "";
	for (m in mods) allMods.push(m);
	applyFilterKeepScroll();
}

function applyFilterKeepScroll() {
	var sc:Float = listCam.scroll.y;
	var keep:Int = selIdx;
	applyFilter();
	listCam.scroll.y = sc;
	clampScroll();
	if (keep >= 0 && keep < cards.length && selIdx != keep) { selIdx = keep; highlight(); }
}

function recordsOf(text:String):Array<Dynamic> {
	try {
		var j:Dynamic = Json.parse(text);
		try { var n:Dynamic = j._aMetadata._nRecordCount; if (n != null) totalCount = Std.int(n); } catch (ex:Dynamic) {}
		var r:Dynamic = j._aRecords;
		if (r != null && Std.isOfType(r, Array)) return r;
	} catch (ex:Dynamic) { trace("[GB] JSON invalido: " + Std.string(ex)); }
	return null;
}

function onList(res:Dynamic, ci:Int) {
	var recs:Array<Dynamic> = res.error != null ? null : recordsOf(res.text);
	if (recs == null) {
		trace("[GB] sin _aRecords en candidato " + ci + (res.error != null ? " error: " + res.error : " inicio: " + Std.string(res.text).substr(0, 200)));
		tryIdx++;
		requestList();
		return;
	}
	var mods:Array<Dynamic> = [];
	for (r in recs) {
		var mn:String = r._sModelName;
		if (mn == null || mn == "Mod") mods.push(r);
	}
	trace("[GB] candidato " + ci + ": " + recs.length + " registros, " + mods.length + " mods");
	if (mods.length > bestMods.length) bestMods = mods;
	// si vinieron muy pocos, se prueba el siguiente candidato y se queda el que traiga mas
	if (mods.length < 6 && tryIdx + 1 < urlsFor().length) { tryIdx++; requestList(); return; }
	finishList();
}

// =====================================================================
//  detalle
// =====================================================================
function selectCard(i:Int) {
	if (i < 0 || i >= cards.length) return;
	selIdx = i;
	highlight();
	var c:Dynamic = cards[i];
	if (c.rec != null && c.rec.dlRow == true) {
		detRec = null; detId = ""; buildDetail();
		if (c.rec.retry != null) retryJob(c.rec);
		return;
	}
	detId = c.id;
	detRec = c.rec;
	detJson = mget(detCache, c.id);
	imgIdx = 0;
	fileIdx = 0;
	detImgs = [];
	buildDetail();
	if (detJson == null) {
		var url:String = API + "Mod/" + c.id + "/ProfilePage";
		trace("[GB] GET " + url);
		GBClient.fetchText("det:" + c.id, url);
	} else prepareDetail();
}

// =====================================================================
//  fuentes alternas (Drive, MediaFire, Dropbox, GitHub, enlaces directos)
// =====================================================================
function kindOfUrl(u:String):String {
	var l:String = u.toLowerCase();
	if (l.indexOf("drive.google.com") >= 0 || l.indexOf("drive.usercontent.google.com") >= 0 || l.indexOf("docs.google.com/uc") >= 0) {
		if (l.indexOf("/folders/") >= 0 || l.indexOf("/drive/folders") >= 0) return null;
		if (l.indexOf("/file/d/") >= 0 || l.indexOf("id=") >= 0) return "Drive";
		return null;
	}
	if (l.indexOf("mediafire.com") >= 0) { if (l.indexOf("/folder/") >= 0) return null; return l.indexOf("/file/") >= 0 || l.indexOf("/download/") >= 0 || l.indexOf("?") >= 0 ? "MediaFire" : null; }
	if (l.indexOf("dropbox.com") >= 0) { if (l.indexOf("/scl/fo/") >= 0 || l.indexOf("/sh/") >= 0) return null; return "Dropbox"; }
	if (l.indexOf("github.com") >= 0 && (l.indexOf("/releases/download/") >= 0 || l.indexOf("/archive/") >= 0)) return "GitHub";
	var q:Int = l.indexOf("?");
	var base:String = q >= 0 ? l.substr(0, q) : l;
	if (StringTools.endsWith(base, ".zip") || StringTools.endsWith(base, ".7z") || StringTools.endsWith(base, ".rar")) return "Directo";
	return null;
}

function scanUrls(txt:String, out:Array<Dynamic>) {
	var i:Int = 0;
	while (true) {
		i = txt.indexOf("http", i);
		if (i < 0) break;
		var e:Int = i;
		while (e < txt.length) {
			var c:String = txt.charAt(e);
			if (c == " " || c == "\"" || c == "'" || c == "<" || c == ">" || c == ")" || c == "\n" || c == "\r" || c == "\t" || c == "\\") break;
			e++;
		}
		var u:String = txt.substring(i, e);
		i = e > i ? e : i + 4;
		if (u.indexOf("://") < 0) continue;
		out.push({url: StringTools.replace(u, "&amp;", "&"), d: null});
	}
}

function altSources(j:Dynamic):Array<Dynamic> {
	var found:Array<Dynamic> = [];
	try {
		var a:Dynamic = j._aAlternateFileSources;
		if (a != null && Std.isOfType(a, Array)) { for (x in cast(a, Array<Dynamic>)) { if (x != null && x.url != null) found.push({url: Std.string(x.url), d: x.description != null ? Std.string(x.description) : null}); } }
	} catch (ex:Dynamic) {}
	for (f in ["_sText", "_sDescription"]) {
		try { var t:Dynamic = Reflect.field(j, f); if (t != null) scanUrls(Std.string(t), found); } catch (ex:Dynamic) {}
	}
	var out:Array<Dynamic> = [];
	var seen:Dynamic = {};
	for (f in found) {
		var u:String = Std.string(f.url);
		var k:String = kindOfUrl(u);
		if (k == null || mhas(seen, u)) continue;
		mset(seen, u, true);
		var lab:String = k + (f.d != null && f.d != "" ? " - " + f.d : "");
		out.push({_idRow: "x" + out.length + "_" + Std.string(u.length) + "_" + Std.string(Std.int(Math.abs(u.charCodeAt(u.length - 1) * 31 + u.charCodeAt(Std.int(u.length / 2)) * 7))), _sFile: lab, _sDownloadUrl: u, ext: true});
	}
	return out;
}

function zipsOf(j:Dynamic):Array<Dynamic> {
	var out:Array<Dynamic> = [];
	try {
		var fs:Dynamic = j._aFiles;
		var all:Array<Dynamic> = [];
		if (fs != null && Std.isOfType(fs, Array)) { for (x in cast(fs, Array<Dynamic>)) all.push(x); }
		else if (fs != null) { for (k in Reflect.fields(fs)) all.push(Reflect.field(fs, k)); }
		for (x in all) { var fl:String = Std.string(x._sFile).toLowerCase(); if (fl.indexOf(".zip") >= 0 || fl.indexOf(".7z") >= 0 || fl.indexOf(".rar") >= 0) out.push(x); }
	} catch (ex:Dynamic) {}
	for (a in altSources(j)) out.push(a);
	return out;
}

function onPre(res:Dynamic) {
	var id:String = Std.string(res.id).substr(4);
	if (res.error != null) return;
	try {
		var j:Dynamic = Json.parse(res.text);
		mset(detCache, id, j);
		var nz:Bool = zipsOf(j).length == 0;
		if (nz) {
			mset(noZip, id, true);
			for (c in cards) { if (c.id == id) { try c.info.text = Std.string(c.info.text) + "   (sin archivo instalable)" catch (ex:Dynamic) {} } }
			if (onlyZip) needRefilter = 0.8;
		}
		if (id == detId && detJson == null) { detJson = j; prepareDetail(); }
	} catch (ex:Dynamic) {}
}

function onDetail(res:Dynamic) {
	var id:String = Std.string(res.id).substr(4);
	if (res.error != null) { trace("[GB] detalle error " + Std.string(res.error)); if (id == detId) toast("No se pudo cargar el mod"); return; }
	var j:Dynamic = null;
	try j = Json.parse(res.text) catch (ex:Dynamic) { trace("[GB] detalle JSON invalido"); return; }
	mset(detCache, id, j);
	if (id == detId) { detJson = j; prepareDetail(); }
}

function prepareDetail() {
	detImgs = [];
	try {
		var imgs:Dynamic = detJson._aPreviewMedia._aImages;
		var base0:String = "";
		for (im in cast(imgs, Array<Dynamic>)) {
			var base:String = Std.string(im._sBaseUrl);
			var f:Dynamic = im._sFile530 != null ? im._sFile530 : im._sFile;
			if (Std.string(f).toLowerCase().indexOf(".webp") >= 0 && im._sFile != null) f = im._sFile;
			detImgs.push(base + "/" + Std.string(f));
		}
	} catch (ex:Dynamic) {}
	zipFiles = [];
	try {
		var fs:Dynamic = detJson._aFiles;
		var all:Array<Dynamic> = [];
		if (fs != null && Std.isOfType(fs, Array)) { for (x in cast(fs, Array<Dynamic>)) all.push(x); }
		else if (fs != null) { for (k in Reflect.fields(fs)) all.push(Reflect.field(fs, k)); }
		for (x in all) { var fl2:String = Std.string(x._sFile).toLowerCase(); if (fl2.indexOf(".zip") >= 0 || fl2.indexOf(".7z") >= 0 || fl2.indexOf(".rar") >= 0) zipFiles.push(x); }
		for (a in altSources(detJson)) zipFiles.push(a);
		trace("[GB] mod " + detId + ": " + all.length + " archivo(s), " + zipFiles.length + " instalables");
	} catch (ex:Dynamic) {}
	buildDetail();
	loadCarouselImage();
}

function loadCarouselImage() {
	if (detImgs.length == 0 || imgIdx >= detImgs.length) return;
	var u:String = detImgs[imgIdx];
	var b:Dynamic = mget(imgBytes, u);
	if (b != null) { showCarousel(b); return; }
	GBClient.fetchBytes("img:" + detId + ":" + imgIdx, u);
}

function onImg(res:Dynamic) {
	var p:Array<String> = Std.string(res.id).split(":");
	if (p[1] != detId || Std.parseInt(p[2]) != imgIdx) return;
	if (res.error != null || res.bytes == null) {
		trace("[GB] imagen sin datos " + Std.string(res.error));
		var u0:String = detImgs[imgIdx];
		if (mget(imgTried, u0) != true) { mset(imgTried, u0, true); GBClient.fetchBytes("img:" + detId + ":" + imgIdx, proxyUrl(u0, 900)); }
		return;
	}
	var u:String = detImgs[imgIdx];
	if (decodeBmp(res.bytes) == null) {
		if (mget(imgTried, u) != true) {
			mset(imgTried, u, true);
			trace("[GB] imagen no decodifica (webp?), pidiendo version jpg");
			GBClient.fetchBytes("img:" + detId + ":" + imgIdx, proxyUrl(u, 900));
		}
		return;
	}
	mset(imgBytes, u, res.bytes);
	showCarousel(res.bytes);
}

var IMG_W:Float = 600;
var IMG_H:Float = 250;

function showCarousel(bytes:Dynamic) {
	if (imgSpr == null) return;
	try {
		var src:Dynamic = decodeBmp(bytes);
		if (src == null) return;
		var bd:Dynamic = null;
		bd = null;
		if (bd == null) bd = src;
		imgSpr.loadGraphic(bd, false, 0, 0, true);
		imgSpr.color = 0xFFFFFFFF;
		imgSpr.alpha = 1;
		imgSpr.visible = true;
		var ik:Float = Math.min(IMG_W / src.width, IMG_H / src.height);
		imgSpr.setGraphicSize(Std.int(src.width * ik), Std.int(src.height * ik));
		trace("[GB] imagen ok " + src.width + "x" + src.height);
		imgSpr.updateHitbox();
		imgSpr.setPosition(imgX + (IMG_W - imgSpr.width) / 2, imgY + (IMG_H - imgSpr.height) / 2);
	} catch (ex:Dynamic) { trace("[GB] imagen no se pudo decodificar (webp?): " + Std.string(ex)); }
}

function fmtNum(n:Dynamic):String {
	if (n == null) return "-";
	var s:String = Std.string(Std.int(n));
	var o:String = "";
	var cnt:Int = 0;
	var i:Int = s.length - 1;
	while (i >= 0) {
		o = s.charAt(i) + o;
		cnt++;
		if (cnt % 3 == 0 && i > 0) o = "," + o;
		i--;
	}
	return o;
}

function stripHtml(s:String):String {
	var o:String = "";
	var inTag:Bool = false;
	for (i in 0...s.length) {
		var c:String = s.charAt(i);
		if (c == "<") { inTag = true; if (s.substr(i, 3) == "<br" || s.substr(i, 3) == "</p") o += "\n"; }
		else if (c == ">") inTag = false;
		else if (!inTag) o += c;
	}
	o = StringTools.replace(o, "&nbsp;", " ");
	o = StringTools.replace(o, "&amp;", "&");
	o = StringTools.replace(o, "&quot;", "\"");
	o = StringTools.replace(o, "&#39;", "'");
	o = StringTools.replace(o, "&lt;", "<");
	o = StringTools.replace(o, "&gt;", ">");
	return o;
}

var imgX:Float = 0;
var imgY:Float = 0;

function chipRow(x:Float, y:Float, items:Array<String>, maxX:Float, store:Array<Dynamic>) {
	for (t in items) {
		if (t == null || t == "") continue;
		var w:Float = t.length * 9 + 26;
		if (x + w > maxX) break;
		panel(x, y, w, 26, 0xFF222740, uiCam, store);
		label(x, y + 5, w, t, 13, "center", uiCam, store, 0xFFFFFFFF);
		x += w + 8;
	}
}

function statBox(x:Float, y:Float, w:Float, h:Float, lab:String, val:String, store:Array<Dynamic>) {
	panel(x, y, w, h, 0xFF11131C, uiCam, store);
	label(x + 8, y + 5, w - 12, lab, 10, "left", uiCam, store, C_DIM);
	label(x + 8, y + 20, w - 12, val, 15, "left", uiCam, store, 0xFFFFFFFF);
}

function buildDetail() {
	clearObjs(detObjs);
	detBtns = [];
	imgSpr = null;
	panel(rightX, bodyY, rightW, bodyH, C_PANEL, uiCam, detObjs);
	var px:Float = rightX + 18;
	var pw:Float = rightW - 36;
	if (detRec == null) {
		label(px, bodyY + bodyH / 2 - 20, pw, loading ? "Cargando mods..." : "Elige un mod de la lista", 20, "center", uiCam, detObjs, C_DIM);
		return;
	}
	var d:Dynamic = detJson != null ? detJson : detRec;
	var title:String = Std.string(detRec._sName);
	label(px, bodyY + 10, pw, clip(title, 40), 24, "left", uiCam, detObjs, 0xFFFFFFFF);
	var by:String = "";
	try by = Std.string(d._aSubmitter._sName) catch (ex:Dynamic) { try by = Std.string(detRec._aSubmitter._sName) catch (e2:Dynamic) {} }
	label(px, bodyY + 44, pw, "por " + clip(by, 40), 14, "left", uiCam, detObjs, C_DIM);
	var tags:Array<String> = [];
	try tags.push(Std.string(d._aCategory._sName)) catch (ex:Dynamic) {}
	try { if (d._sVersion != null && Std.string(d._sVersion) != "") tags.push("v" + Std.string(d._sVersion)); } catch (ex:Dynamic) {}
	chipRow(px, bodyY + 72, tags, px + pw, detObjs);

	// carrusel
	var iy:Float = bodyY + 108;
	IMG_W = pw;
	IMG_H = Math.max(110, Math.min(260, bodyH - 108 - 60 - 90 - 118 - 14));
	imgX = px;
	imgY = iy;
	panel(px, iy, IMG_W, IMG_H, 0xFF0B0D13, uiCam, detObjs);
	imgSpr = new FlxSprite(px, iy);
	imgSpr.makeGraphic(1, 1, 0x00000000);
	imgSpr.cameras = [uiCam];
	imgSpr.scrollFactor.set(0, 0);
	add(imgSpr);
	detObjs.push(imgSpr);
	if (detImgs.length > 1) {
		mkBtn(px + 8, iy + IMG_H / 2 - 24, 44, 48, "<", function() { imgIdx = (imgIdx + detImgs.length - 1) % detImgs.length; loadCarouselImage(); }, C_CHIP, detBtns, detObjs, 24, uiCam);
		mkBtn(px + IMG_W - 52, iy + IMG_H / 2 - 24, 44, 48, ">", function() { imgIdx = (imgIdx + 1) % detImgs.length; loadCarouselImage(); }, C_CHIP, detBtns, detObjs, 24, uiCam);
		label(px, iy + IMG_H - 22, IMG_W, (imgIdx + 1) + " / " + detImgs.length, 12, "center", uiCam, detObjs, 0xFFFFFFFF);
	}
	if (detJson == null) label(px, iy + IMG_H / 2 - 12, IMG_W, "Cargando...", 18, "center", uiCam, detObjs, C_DIM);

	// estadisticas en cajitas
	var sy:Float = iy + IMG_H + 8;
	var sw:Float = (pw - 24) / 4;
	var fdate:String = "-";
	try { var ts:Dynamic = d._tsDateUpdated != null ? d._tsDateUpdated : d._tsDateAdded; if (ts != null) { var dt:Date = Date.fromTime(Std.int(ts) * 1000.0); fdate = dt.getDate() + "/" + (dt.getMonth() + 1) + "/" + dt.getFullYear(); } } catch (ex:Dynamic) {}
	var fsize:String = "-";
	var fname:String = "";
	if (zipFiles.length > 0) {
		var zf:Dynamic = zipFiles[Std.int(Math.min(fileIdx, zipFiles.length - 1))];
		try { if (zf._nFilesize > 0) fsize = Std.string(Math.round(zf._nFilesize / 104857.6) / 10) + " MB"; } catch (ex:Dynamic) {}
		if (zipFiles.length > 1) fsize += "  (" + (fileIdx + 1) + "/" + zipFiles.length + ")";
	}
	statBox(px, sy, sw, 44, "LIKES", fmtNum(d._nLikeCount != null ? d._nLikeCount : detRec._nLikeCount), detObjs);
	statBox(px + sw + 8, sy, sw, 44, "VISTAS", fmtNum(d._nViewCount != null ? d._nViewCount : detRec._nViewCount), detObjs);
	statBox(px + (sw + 8) * 2, sy, sw, 44, "FECHA", fdate, detObjs);
	statBox(px + (sw + 8) * 3, sy, sw, 44, zipFiles.length > 1 ? "ARCHIVO (toca)" : "ARCHIVO", fsize, detObjs);
	if (zipFiles.length > 1) detBtns.push([px + (sw + 8) * 3, sy, sw, 44, function() { fileIdx = (fileIdx + 1) % zipFiles.length; buildDetail(); loadCarouselImage(); }, null, null]);

	// descripcion
	var dy:Float = sy + 52;
	var dh:Float = bodyH - (dy - bodyY) - 118;
	panel(px, dy, pw, dh, 0xFF1B1F2D, uiCam, detObjs);
	label(px + 12, dy + 6, pw - 24, "DESCRIPCION", 10, "left", uiCam, detObjs, C_DIM);
	var desc:String = "";
	try { if (d._sText != null) desc = stripHtml(Std.string(d._sText)); } catch (ex:Dynamic) {}
	if (desc == "") { try desc = Std.string(d._sDescription) catch (ex:Dynamic) {} }
	if (desc == "null") desc = "";
	var dsz:Int = 13;
	var cpl:Int = Std.int((pw - 24) / (dsz * 0.9));
	var nl:Int = Std.int(Math.max(1, Math.floor((dh - 30) / (dsz * 1.45))));
	label(px + 12, dy + 24, pw - 24, clip(StringTools.replace(desc, "\n", " "), Std.int(Math.max(30, cpl * nl - 6))), dsz, "left", uiCam, detObjs, 0xFFFFFFFF);

	// botones: fila 1 = descargar (+ borrar), fila 2 = favorito / guardar / compartir
	var r1:Float = bodyY + bodyH - 108;
	var r2:Float = bodyY + bodyH - 54;
	var inst:Bool = isInstalled(detId);
	var busy:Bool = dlId != "";
	var haveZip:Bool = zipFiles.length > 0;
	var upd:Bool = hasUpdate();
	var queued:Bool = false;
	for (q in dlQueue) { if (q.modId == detId) queued = true; }
	var btxt:String = (busy && dlModId == detId) ? "Descargando..." : (queued ? "En cola" : (!haveZip ? (detJson == null ? "Cargando..." : "Sin archivo instalable") : (upd ? "ACTUALIZAR" : (inst ? "REINSTALAR" : "DESCARGAR"))));
	var bcol:Int = (!haveZip || queued || (busy && dlModId == detId)) ? 0xFF3A3F50 : (upd ? 0xFFC98A12 : (inst ? C_OK : 0xFF1B7FB0));
	var bw:Float = inst ? pw * 0.62 : pw;
	mkBtn(px, r1, bw, 46, btxt, function() { startDownload(); }, bcol, detBtns, detObjs, 17, uiCam);
	if (inst) {
		var armed:Bool = delArm == detId;
		mkBtn(px + bw + 8, r1, pw - bw - 8, 46, armed ? "Seguro?" : "Borrar", function() { deleteInstalled(); }, armed ? C_RED : 0xFF6A2A3A, detBtns, detObjs, 15, uiCam);
	}
	var w3:Float = (pw - 16) / 3;
	var fav:Bool = isFav(detId);
	var sav:Bool = isSaved(detId);
	mkBtn(px, r2, w3, 42, fav ? "Favorito *" : "Favorito", function() { toggleFav(); }, fav ? 0xFF8A5A10 : C_CHIP, detBtns, detObjs, 14, uiCam);
	mkBtn(px + w3 + 8, r2, w3, 42, sav ? "Guardado *" : "Guardar", function() { toggleSave(); }, sav ? 0xFF1E5C3A : C_CHIP, detBtns, detObjs, 14, uiCam);
	mkBtn(px + (w3 + 8) * 2, r2, w3, 42, "Compartir", function() { shareMod(); }, C_CHIP, detBtns, detObjs, 14, uiCam);
	if (upd) label(px, r1 - 18, pw, "Hay una version mas nueva de este mod", 12, "left", uiCam, detObjs, 0xFFE8B04A);
}

function isFav(id:String):Bool {
	try { var l:Dynamic = FlxG.save.data.gbFav; if (l != null) return cast(l, Array<Dynamic>).indexOf(id) >= 0; } catch (ex:Dynamic) {}
	return false;
}

function toggleFav() {
	try {
		var l:Array<Dynamic> = FlxG.save.data.gbFav != null ? cast(FlxG.save.data.gbFav, Array<Dynamic>) : [];
		if (l.indexOf(detId) >= 0) l.remove(detId); else l.push(detId);
		FlxG.save.data.gbFav = l;
		FlxG.save.flush();
	} catch (ex:Dynamic) {}
	buildDetail();
	loadCarouselImage();
}

function shareMod() {
	var url:String = "https://gamebanana.com/mods/" + detId;
	try { lime.system.Clipboard.text = url; toast("Link copiado: " + url); } catch (ex:Dynamic) { toast(url); }
}

function installedRec(id:String):Dynamic {
	for (e in installedList()) { if (Std.string(e.id) == id) return e; }
	return null;
}

function detTs():Dynamic {
	try { if (detJson != null) { var t:Dynamic = detJson._tsDateUpdated != null ? detJson._tsDateUpdated : detJson._tsDateAdded; return t; } } catch (ex:Dynamic) {}
	return null;
}

function hasUpdate():Bool {
	var r:Dynamic = installedRec(detId);
	if (r == null) return false;
	var t:Dynamic = detTs();
	if (t == null || r.ts == null) return false;
	return Std.int(t) > Std.int(r.ts);
}

function retryJob(row:Dynamic) {
	var job:Dynamic = row.retry;
	try { GBClient.ui.history.remove(row.hist); } catch (ex:Dynamic) {}
	if (dlId == "") beginDl(job);
	else {
		var dup:Bool = false;
		for (q in dlQueue) { if (q.modId == job.modId) dup = true; }
		if (!dup) dlQueue.push(job);
	}
	toast("Reintentando: " + clip(Std.string(job.name), 30));
	buildLeftPanel();
	buildFooter();
	applyFilterKeepScroll();
}

function checkUpdates(rb:Bool) {
	if (updPending > 0) return;
	updMap = {};
	updCount = 0;
	for (e in installedList()) {
		if (e.ts == null) continue;
		updPending++;
		GBClient.fetchText("upd:" + Std.string(e.id), API + "Mod/" + Std.string(e.id) + "/ProfilePage");
	}
	if (updPending == 0) toast("Nada que comprobar");
	else if (rb) buildLeftPanel();
}

function onUpd(res:Dynamic) {
	var id:String = Std.string(res.id).substr(4);
	if (updPending > 0) updPending--;
	if (res.error == null) {
		try {
			var j:Dynamic = Json.parse(res.text);
			mset(detCache, id, j);
			var t:Dynamic = j._tsDateUpdated != null ? j._tsDateUpdated : j._tsDateAdded;
			var e:Dynamic = installedRec(id);
			if (e != null && t != null && e.ts != null && Std.int(t) > Std.int(e.ts)) { mset(updMap, id, true); updCount++; }
		} catch (ex:Dynamic) {}
	}
	if (updPending == 0) {
		toast(updCount > 0 ? updCount + " actualizacion(es) disponible(s)" : "Todo esta al dia");
		buildLeftPanel();
		if (cat == INST) applyFilterKeepScroll();
	}
}

function updateAll() {
	var n:Int = 0;
	for (e in installedList()) {
		var id:String = Std.string(e.id);
		if (mget(updMap, id) != true) continue;
		var j:Dynamic = mget(detCache, id);
		if (j == null) continue;
		var zs:Array<Dynamic> = zipsOf(j);
		if (zs.length == 0) continue;
		var fl:Dynamic = zs[0];
		var fid:String = Std.string(fl._idRow);
		var url:String = fl._sDownloadUrl != null ? Std.string(fl._sDownloadUrl) : "https://gamebanana.com/dl/" + fid;
		var t:Dynamic = j._tsDateUpdated != null ? j._tsDateUpdated : j._tsDateAdded;
		var job:Dynamic = {url: url, fid: fid, name: Std.string(e.name), modId: id, ts: t, replace: Std.string(e.mod)};
		var dup:Bool = dlModId == id;
		for (q in dlQueue) { if (q.modId == id) dup = true; }
		if (dup) continue;
		if (dlId == "") beginDl(job); else dlQueue.push(job);
		n++;
	}
	toast(n > 0 ? "Actualizando " + n + " mod(s)" : "Nada que actualizar");
	buildLeftPanel();
	buildFooter();
}

function syncDl() {
	GBClient.ui.dlId = dlId;
	GBClient.ui.dlName = dlName;
	GBClient.ui.dlModId = dlModId;
	GBClient.ui.dlTs = dlTs;
	GBClient.ui.dlJob = dlJob;
}

function beginDl(j:Dynamic) {
	dlId = "dl" + j.fid;
	dlName = j.name;
	dlModId = j.modId;
	dlTs = j.ts;
	dlJob = j;
	syncDl();
	try { if (FlxG.save.data.gbNames == null) FlxG.save.data.gbNames = {}; Reflect.setField(FlxG.save.data.gbNames, dlId, j.name); } catch (ex:Dynamic) {}
	trace("[GB] instalando " + j.url + (j.replace != null ? " (reemplaza " + j.replace + ")" : ""));
	GBClient.install(dlId, j.url, j.name, j.replace);
}

function startDownload() {
	if (zipFiles.length == 0) { toast(detJson == null ? "Espera a que cargue" : "Este mod no trae archivo .zip, .7z, .rar ni enlace de Drive/MediaFire/Dropbox"); return; }
	var fl:Dynamic = zipFiles[Std.int(Math.min(fileIdx, zipFiles.length - 1))];
	var fid:String = Std.string(fl._idRow);
	var url:String = fl._sDownloadUrl != null ? Std.string(fl._sDownloadUrl) : "https://gamebanana.com/dl/" + fid;
	var nm:String = detRec != null ? Std.string(detRec._sName) : "mod";
	var old:Dynamic = installedRec(detId);
	var job:Dynamic = {url: url, fid: fid, name: nm, modId: detId, ts: detTs(), replace: old != null ? Std.string(old.mod) : null};
	if (dlId != "") {
		for (q in dlQueue) { if (q.modId == detId) { toast("Ya esta en la cola"); return; } }
		if (dlModId == detId) { toast("Ya se esta descargando"); return; }
		dlQueue.push(job);
		toast("En cola (" + dlQueue.length + ")");
		buildFooter();
		buildHeader();
		return;
	}
	beginDl(job);
	buildHeader();
	buildDetail();
	loadCarouselImage();
}

function deleteInstalled() {
	var r:Dynamic = installedRec(detId);
	if (r == null) return;
	if (delArm != detId) { delArm = detId; toast("Toca Borrar otra vez para confirmar"); buildDetail(); loadCarouselImage(); return; }
	delArm = "";
	if (GBClient.deleteMod(Std.string(r.mod))) {
		try {
			var rest:Array<Dynamic> = [];
			for (e in installedList()) { if (Std.string(e.id) != detId) rest.push(e); }
			FlxG.save.data.gbInstalled = rest;
			FlxG.save.flush();
		} catch (ex:Dynamic) {}
		toast("Mod borrado: " + Std.string(r.mod));
	} else toast("No se pudo borrar el mod");
	buildDetail();
	loadCarouselImage();
	applyFilterKeepScroll();
}

// =====================================================================
//  pie
// =====================================================================
function buildFooter() {
	clearObjs(footObjs);
	footBtns = [];
	box(0, H - FOOT, W, FOOT, C_HDR, uiCam, footObjs);
	box(0, H - FOOT, W, 1, 0xFF1E2230, uiCam, footObjs);
	var tot:String = cat == SAV ? (savedList().length + " guardados") : cat == DLV ? ((GBClient.ui.queue.length + (dlId != "" ? 1 : 0)) + " en curso - " + GBClient.ui.history.length + " terminadas") : cat == INST ? (installedList().length + " instalados") : (allMods.length + " mods cargados" + (totalCount > 0 ? " de " + totalCount : ""));
	var txt:String = msg != "" ? msg : "Pagina " + page + "  -  " + tot;
	if (cat < INST) {
		mkBtn(M, H - FOOT + 5, 90, 34, "< Ant.", function() { goPage(page - 1); }, page > 1 ? C_CHIP : 0xFF12141C, footBtns, footObjs, 14, uiCam);
		mkBtn(M + 98, H - FOOT + 5, 90, 34, "Sig. >", function() { goPage(page + 1); }, hasMore ? C_CHIP : 0xFF12141C, footBtns, footObjs, 14, uiCam);
	}
	footTxt = label(M + (cat < INST ? 200 : 0), H - FOOT + 13, W * 0.5, txt, 14, "left", uiCam, footObjs, C_DIM);
	var ds:String = dlId != "" ? "1 descarga activa (" + clip(Std.string(GBClient.status.get(dlId)), 24) + " - " + clip(dlName, 22) + ")" + (dlQueue.length > 0 ? " +" + dlQueue.length + " en cola" : "") : "Sin descargas";
	panel(W - M - 470, H - FOOT + 7, 470, 30, 0xFF171A26, uiCam, footObjs);
	footBtns.push([W - M - 470, H - FOOT + 7, 470, 30, function() { cat = DLV; query = ""; buildLeftPanel(); applyFilter(); buildHeader(); }, null, null]);
	footDl = label(W - M - 470, H - FOOT + 11, 470, ds, 13, "center", uiCam, footObjs, dlId != "" ? C_ACC : C_DIM);
	BAR_X = W - M - 470 + 16;
	BAR_W = 470 - 32;
	footBar = null;
	if (dlId != "") {
		box(BAR_X, H - FOOT + 31, BAR_W, 4, 0xFF2A3350, uiCam, footObjs);
		footBar = box(BAR_X, H - FOOT + 31, 1, 4, 0xFF18B4F0, uiCam, footObjs);
	}
}

// =====================================================================
//  cuenta de GameBanana
// =====================================================================
function openAccount() {
	closeModal();
	if (acct != null) {
		modalKind = "acct";
		box(0, 0, W, H, 0xFF000000, topCam, modalObjs).alpha = 0.7;
		var pw:Float = 520;
		var px:Float = (W - pw) / 2;
		rr(px, H / 2 - 150, pw, 300, 16, C_PANEL, topCam, modalObjs);
		label(px, H / 2 - 130, pw, "Cuenta de GameBanana", 22, "center", topCam, modalObjs, 0xFFFFFFFF);
		label(px, H / 2 - 80, pw, clip(Std.string(acct.name), 26), 28, "center", topCam, modalObjs, C_ACC);
		label(px, H / 2 - 36, pw, "ID " + Std.string(acct.id), 14, "center", topCam, modalObjs, C_DIM);
		mkBtn(px + 24, H / 2 + 40, 220, 52, "Cambiar", function() { openKeyboard("account"); }, C_CHIP, modalBtns, modalObjs, 17, topCam);
		mkBtn(px + pw - 244, H / 2 + 40, 220, 52, "Cerrar sesion", function() { acct = null; acctBmp = null; try { FlxG.save.data.gbUser = null; FlxG.save.flush(); } catch (ex:Dynamic) {} closeModal(); buildHeader(); }, C_RED, modalBtns, modalObjs, 17, topCam);
		mkBtn(px + pw / 2 - 90, H / 2 + 104, 180, 44, "Cerrar", function() { closeModal(); }, C_CHIP, modalBtns, modalObjs, 15, topCam);
	} else openKeyboard("account");
}

function resolveAccount(text:String) {
	var t:String = StringTools.trim(text);
	if (t == "") { toast("Escribe tu ID o el link de tu perfil"); return; }
	// el ID es el numero del final del link (gamebanana.com/members/1234567) o el numero solo
	var digits:String = "";
	var i:Int = t.length - 1;
	while (i >= 0 && (t.charAt(i) == "/" || t.charAt(i) == " ")) i--;
	while (i >= 0 && t.charAt(i) >= "0" && t.charAt(i) <= "9") { digits = t.charAt(i) + digits; i--; }
	toast("Buscando cuenta...");
	if (digits != "") {
		var u:String = API + "Member/" + digits + "/ProfilePage";
		trace("[GB] GET " + u);
		GBClient.fetchText("usr:" + digits, u);
	} else {
		var u2:String = API + "Util/Search/Results?_sSearchString=" + enc(t) + "&_sModelName=Member&_nPage=1&_nPerpage=5";
		trace("[GB] GET " + u2);
		GBClient.fetchText("usrs:" + t, u2);
	}
}

function onUser(res:Dynamic) {
	var id:String = Std.string(res.id);
	if (id.indexOf("usrs:") == 0) {
		try {
			var j:Dynamic = Json.parse(res.text);
			var rid:Dynamic = j._aRecords[0]._idRow;
			GBClient.fetchText("usr:" + Std.string(rid), API + "Member/" + Std.string(rid) + "/ProfilePage");
			return;
		} catch (ex:Dynamic) { toast("No se encontro esa cuenta"); return; }
	}
	if (res.error != null) { toast("No se pudo conectar: " + clip(Std.string(res.error), 40)); return; }
	try {
		var j2:Dynamic = Json.parse(res.text);
		var nm:String = Std.string(j2._sName);
		if (j2._sName == null) { toast("No se encontro esa cuenta"); return; }
		var av:String = j2._sAvatarUrl != null ? Std.string(j2._sAvatarUrl) : null;
		acct = {id: id.substr(4), name: nm, avatar: av};
		try { FlxG.save.data.gbUser = acct; FlxG.save.flush(); } catch (ex:Dynamic) {}
		closeModal();
		buildHeader();
		toast("Cuenta: " + nm);
		if (av != null) GBClient.fetchBytes("av:" + acct.id, av);
	} catch (ex:Dynamic) { toast("No se encontro esa cuenta"); }
}

function onAvatar(res:Dynamic) {
	if (res.error != null || res.bytes == null) return;
	try {
		var src:Dynamic = BitmapData.fromBytes(res.bytes);
		acctBmp = fitBmp(src, 40, 40, 0, false, 0);
		buildHeader();
	} catch (ex:Dynamic) { trace("[GB] avatar no se pudo decodificar: " + Std.string(ex)); }
}

// =====================================================================
//  teclado en pantalla (busqueda / cuenta)
// =====================================================================
function closeModal() {
	sysKbOff();
	clearObjs(modalObjs);
	modalBtns = [];
	modalKind = "";
	kbObj = null;
}

function kbDone() {
	var t:String = StringTools.trim(kbText);
	if (modalKind == "kb:search") { query = t; closeModal(); buildHeader(); loadList(true); }
	else if (modalKind == "kb:account") { resolveAccount(t); }
}

var kbTextFn:Dynamic = null;
var kbKeyFn:Dynamic = null;
var kbSysOn:Bool = false;

function sysKbOff() {
	if (!kbSysOn) return;
	kbSysOn = false;
	try { FlxG.stage.window.onTextInput.remove(kbTextFn); } catch (ex:Dynamic) {}
	try { FlxG.stage.removeEventListener("keyDown", kbKeyFn); } catch (ex:Dynamic) {}
	try { FlxG.stage.window.textInputEnabled = false; } catch (ex:Dynamic) {}
	kbTextFn = null;
	kbKeyFn = null;
}

function sysKbToggle() {
	try { FlxG.stage.window.textInputEnabled = false; FlxG.stage.window.textInputEnabled = true; } catch (ex:Dynamic) {}
}

/** Teclado del sistema (Android): el cuadro de texto va arriba para que el teclado no lo tape. */
function openKeyboard(purpose:String) {
	closeModal();
	var ok:Bool = true;
	try {
		kbText = purpose == "search" ? query : "";
		kbTextFn = function(t:String) { if (kbText.length < 80 && t != null) { kbText += t; if (kbObj != null) kbObj.text = kbText + "|"; } };
		kbKeyFn = function(e:Dynamic) {
			var k:Int = e.keyCode;
			if (k == 8) { if (kbText.length > 0) { kbText = kbText.substr(0, kbText.length - 1); if (kbObj != null) kbObj.text = kbText + "|"; } }
			else if (k == 13 || k == 160) kbDone();
		};
		FlxG.stage.window.onTextInput.add(kbTextFn);
		FlxG.stage.addEventListener("keyDown", kbKeyFn);
		FlxG.stage.window.textInputEnabled = true;
		kbSysOn = true;
	} catch (ex:Dynamic) { ok = false; trace("[GB] teclado del sistema no disponible: " + Std.string(ex)); }
	if (!ok) { sysKbOff(); openGameKeyboard(purpose); return; }
	modalKind = "kb:" + purpose;
	box(0, 0, W, H, 0xFF000000, topCam, modalObjs).alpha = 0.78;
	var pw:Float = Math.min(780, W - 80);
	var px:Float = (W - pw) / 2;
	var py:Float = 40;
	rr(px, py, pw, 190, 16, C_PANEL, topCam, modalObjs);
	label(px + 20, py + 12, pw - 40, purpose == "search" ? "Buscar mods" : "Tu cuenta de GameBanana (nombre, ID o link del perfil)", purpose == "search" ? 24 : 16, "left", topCam, modalObjs, 0xFFFFFFFF);
	rr(px + 20, py + 52, pw - 40, 56, 12, 0xFF0B0C12, topCam, modalObjs);
	kbObj = label(px + 32, py + 64, pw - 64, kbText + "|", 24, "left", topCam, modalObjs, 0xFFFFFFFF);
	var by:Float = py + 124;
	mkBtn(px + 20, by, 130, 54, "Cancelar", function() { closeModal(); }, C_RED, modalBtns, modalObjs, 17, topCam);
	mkBtn(px + 160, by, 170, 54, "Teclado", function() { sysKbToggle(); }, C_CHIP, modalBtns, modalObjs, 17, topCam);
	mkBtn(px + 340, by, 190, 54, "Teclado del juego", function() { var pp:String = purpose; var tt:String = kbText; openGameKeyboard(pp); kbText = tt; if (kbObj != null) kbObj.text = kbText + "|"; }, C_CHIP, modalBtns, modalObjs, 15, topCam);
	mkBtn(px + pw - 170, by, 150, 54, purpose == "search" ? "Buscar" : "Aceptar", function() { kbDone(); }, C_OK, modalBtns, modalObjs, 18, topCam);
}

function openGameKeyboard(purpose:String) {
	closeModal();
	modalKind = "kb:" + purpose;
	if (purpose == "search") kbText = query; else kbText = "";
	box(0, 0, W, H, 0xFF000000, topCam, modalObjs).alpha = 0.78;
	var pw:Float = Math.min(780, W - 80);
	var px:Float = (W - pw) / 2;
	var py:Float = Math.max(10, (H - 560) / 2);
	rr(px, py, pw, 560, 16, C_PANEL, topCam, modalObjs);
	label(px + 20, py + 12, pw - 40, purpose == "search" ? "Buscar mods" : "Tu cuenta de GameBanana (ID de miembro o link del perfil)", purpose == "search" ? 24 : 15, "left", topCam, modalObjs, 0xFFFFFFFF);
	rr(px + 20, py + 52, pw - 40, 56, 12, 0xFF0B0C12, topCam, modalObjs);
	kbObj = label(px + 32, py + 64, pw - 64, kbText + "|", 24, "left", topCam, modalObjs, 0xFFFFFFFF);
	var rows:Array<String> = ["1234567890", "qwertyuiop", "asdfghjkl", "zxcvbnm-_.", "/:@"];
	for (r in 0...rows.length) {
		var row:String = rows[r];
		var kw:Float = Math.min(66, (pw - 40) / 10 - 6);
		var sx:Float = px + (pw - row.length * (kw + 6)) / 2;
		for (c in 0...row.length) {
			var ch:String = row.substr(c, 1);
			var shown:String = kbShift ? ch.toUpperCase() : ch;
			mkBtn(sx + c * (kw + 6), py + 122 + r * 62, kw, 54, shown, function() { if (kbText.length < 80) { kbText += shown; kbObj.text = kbText + "|"; } }, C_CHIP, modalBtns, modalObjs, 22, topCam);
		}
	}
	var by:Float = py + 122 + 5 * 62 + 4;
	mkBtn(px + 20, by, 110, 54, kbShift ? "abc" : "ABC", function() { kbShift = !kbShift; openGameKeyboard(purpose); }, C_CHIP, modalBtns, modalObjs, 18, topCam);
	mkBtn(px + 140, by, 140, 54, "Espacio", function() { if (kbText.length < 80) { kbText += " "; kbObj.text = kbText + "|"; } }, C_CHIP, modalBtns, modalObjs, 18, topCam);
	mkBtn(px + 290, by, 100, 54, "<-", function() { if (kbText.length > 0) { kbText = kbText.substr(0, kbText.length - 1); kbObj.text = kbText + "|"; } }, C_CHIP, modalBtns, modalObjs, 18, topCam);
	mkBtn(px + 400, by, 130, 54, "Cancelar", function() { closeModal(); }, C_RED, modalBtns, modalObjs, 17, topCam);
	mkBtn(px + pw - 170, by, 150, 54, purpose == "search" ? "Buscar" : "Aceptar", function() { kbDone(); }, C_OK, modalBtns, modalObjs, 18, topCam);
}

// =====================================================================
//  update
// =====================================================================
function pollNet() {
	for (res in GBClient.poll()) {
		var id:String = Std.string(res.id);
		if (id.indexOf("list:") == 0) {
			var p:Array<String> = id.split(":");
			if (Std.parseInt(p[1]) == gen) onList(res, Std.parseInt(p[2]));
		} else if (id.indexOf("th:") == 0) onThumb(res);
		else if (id.indexOf("det:") == 0) onDetail(res);
		else if (id.indexOf("pre:") == 0) onPre(res);
		else if (id.indexOf("upd:") == 0) onUpd(res);
		else if (id.indexOf("img:") == 0) onImg(res);
		else if (id.indexOf("usr") == 0) onUser(res);
		else if (id.indexOf("av:") == 0) onAvatar(res);
		else if (id.indexOf("dl") == 0) {
			var wasId:String = dlModId;
			var nm:String = dlName;
			var wasTs:Dynamic = dlTs;
			var wasJob:Dynamic = dlJob;
			dlId = "";
			syncDl();
			try {
				GBClient.ui.history.unshift({name: nm, ok: res.error == null, msg: res.error, job: wasJob});
				while (GBClient.ui.history.length > 30) GBClient.ui.history.pop();
			} catch (ex:Dynamic) {}
			if (res.error != null) {
				trace("[GB] error instalando: " + res.error);
				toast("Error: " + clip(Std.string(res.error), 70));
			} else {
				trace("[GB] instalado como " + res.mod);
				toast("Instalado: " + res.mod + ". Abre el selector de mods para usarlo.");
				try {
					var l:Array<Dynamic> = FlxG.save.data.gbInstalled != null ? cast(FlxG.save.data.gbInstalled, Array<Dynamic>) : [];
					var rest:Array<Dynamic> = [];
					for (e in l) { if (Std.string(e.id) != wasId) rest.push(e); }
					rest.push({id: wasId, name: nm, mod: Std.string(res.mod), ts: wasTs});
					if (mget(updMap, wasId) == true) { mset(updMap, wasId, false); if (updCount > 0) updCount--; }
					FlxG.save.data.gbInstalled = rest;
					FlxG.save.flush();
				} catch (ex:Dynamic) {}
			}
			if (dlQueue.length > 0) beginDl(dlQueue.shift());
			buildFooter();
			buildHeader();
			if (modalKind == "") { buildDetail(); loadCarouselImage(); }
			applyFilterKeepScroll();
		}
	}
	if (dlId != "" && footDl != null) {
		var s:String = GBClient.status.get(dlId);
		if (s != null) footDl.text = clip(s, 30) + " - " + clip(dlName, 18) + (dlQueue.length > 0 ? " +" + dlQueue.length : "");
		if (footBar != null) {
			var pg:Dynamic = GBClient.progress.get(dlId);
			var f:Float = pg == null ? 0 : pg;
			if (f < 0) f = (Math.sin(openfl.Lib.getTimer() / 400) + 1) / 2 * 0.3 + 0.1;
			footBar.scale.x = Math.max(1, BAR_W * Math.min(1, f));
			footBar.updateHitbox();
			footBar.setPosition(BAR_X, H - FOOT + 31);
		}
	}
}

function clampScroll() {
	var maxS:Float = Math.max(0, contentH - listH);
	if (listCam.scroll.y < 0) listCam.scroll.y = 0;
	if (listCam.scroll.y > maxS) listCam.scroll.y = maxS;
}

function update(elapsed:Float) {
	mobTick++;
	if (mobTick % 30 == 0) hideMobile();
	pollNet();
	if (listCam != null && (listCam.height != Std.int(listH) || listCam.width != Std.int(leftW))) { listCam.setSize(Std.int(leftW), Std.int(listH)); }
	if (cat == DLV) { dlViewT += elapsed; if (dlViewT > 1) { dlViewT = 0; applyFilterKeepScroll(); } }
	if (needRefilter > 0) { needRefilter -= elapsed; if (needRefilter <= 0) applyFilterKeepScroll(); }
	if (toastT > 0) {
		toastT -= elapsed;
		if (toastT <= 0 && toastTxt != null) { toastTxt.visible = false; toastBg.visible = false; }
	}
	if (FlxG.keys.justPressed.ESCAPE || FlxG.keys.justPressed.BACK) {
		if (modalKind != "") closeModal();
		else exitState();
		return;
	}
	var pt:Array<Dynamic> = ptr();
	var down:Bool = pt[2];
	var edge:Bool = down && !wasDown;
	var rel:Bool = !down && wasDown;
	wasDown = down;
	if (backSpr != null && backRect != null) {
		var pr:Bool = down && modalKind == "" && inRect(pt[0], pt[1], backRect[0], backRect[1], backRect[2], backRect[3]);
		if (pr != backPressed) {
			backPressed = pr;
			try {
				backSpr.loadGraphic(Paths.image(pr ? "gamebanana/back_press" : "gamebanana/back_idle"));
				backSpr.setGraphicSize(66, Std.int(66 * 270 / 297));
				backSpr.updateHitbox();
				backSpr.setPosition(backRect[0] + 6, 12);
			} catch (ex:Dynamic) {}
		}
	}
	if (edge) {
		dStartX = pt[0];
		dStartY = pt[1];
		dScroll = listCam.scroll.y;
		dMoved = false;
		dInList = modalKind == "" && inRect(pt[0], pt[1], leftX, listY, leftW, listH);
		vel = 0;
	}
	if (down && !edge && dInList) {
		var dy:Float = pt[1] - dStartY;
		if (Math.abs(dy) > 14) dMoved = true;
		if (dMoved) {
			var ns:Float = dScroll - dy;
			vel = ns - listCam.scroll.y;
			listCam.scroll.y = ns;
			clampScroll();
		}
	}
	if (!down && !wasDown && Math.abs(vel) > 0.5) {
		listCam.scroll.y += vel;
		vel *= 0.92;
		clampScroll();
	}
	if (rel && !dMoved) tap(pt[0], pt[1]);
	if (rel) { if (!dMoved) vel = 0; }
	if (loading && footTxt != null) { var d:Int = Std.int(mobTick / 15) % 4; var s:String = "Cargando"; for (i in 0...d) s += "."; footTxt.text = s; }
}

function tryBtns(arr:Array<Dynamic>, x:Float, y:Float):Bool {
	var i:Int = arr.length - 1;
	while (i >= 0) {
		var b:Array<Dynamic> = arr[i];
		if (inRect(x, y, b[0], b[1], b[2], b[3])) {
			try b[4]() catch (ex:Dynamic) { toast("error: " + clip(Std.string(ex), 60)); trace("[GB] error boton: " + Std.string(ex)); }
			return true;
		}
		i--;
	}
	return false;
}

function tap(x:Float, y:Float) {
	if (modalKind != "") { tryBtns(modalBtns, x, y); return; }
	if (tryBtns(hdrBtns, x, y)) return;
	if (y >= H - FOOT && tryBtns(footBtns, x, y)) return;
	if (tryBtns(leftBtns, x, y)) return;
	if (tryBtns(detBtns, x, y)) return;
	if (inRect(x, y, leftX, listY, leftW, listH)) {
		var lx:Float = x - leftX;
		var ly:Float = y - listY + listCam.scroll.y;
		if (moreBtn != null && !loading && inRect(lx, ly, moreBtn[0], moreBtn[1], moreBtn[2], moreBtn[3])) {
			goPage(page + 1);
			return;
		}
		for (i in 0...cards.length) {
			var cx2:Float = cards[i].x;
			var cy:Float = cards[i].y;
			if (lx >= cx2 && lx <= cx2 + CW && ly >= cy && ly <= cy + RH) { selectCard(i); return; }
		}
	}
}
