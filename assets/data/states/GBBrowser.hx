// =====================================================================
//  GBBrowser  -  descarga de mods desde GameBanana (Friday Night Funkin')
//  Se abre desde la pestana "Descargar" del selector de mods, o a mano:
//     FlxG.switchState(new ModState("GBBrowser"));
//  La red y la descompresion las hace funkin.backend.utils.GBClient en hilos aparte.
//  Todo lo que pasa se anota en latest.log con el prefijo [GB].
// =====================================================================
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxCamera;
import flixel.text.FlxText;
import haxe.Json;
import openfl.display.BitmapData;
import openfl.utils.Assets;
import funkin.backend.utils.GBClient;

var API:String = "https://gamebanana.com/apiv11/";
var GAME:String = "8694";
var PER:Int = 20;

var C_BG:Int = 0xFF14161F;
var C_PANEL:Int = 0xFF232637;
var C_CARD:Int = 0xFF2B2F45;
var C_BTN:Int = 0xFF3A3F5E;
var C_SEL:Int = 0xFF3DB2FF;
var C_OK:Int = 0xFF2E9E5B;
var C_RED:Int = 0xFFD23A5A;
var FONT:String = null;

var W:Float = 1280;
var H:Float = 720;
var HDR:Float = 84;
var uiCam:FlxCamera = null;
var listCam:FlxCamera = null;

// modos: cada uno con varias URL posibles (se prueba la siguiente si una no devuelve resultados)
var MODES:Array<Dynamic> = [];
var mode:Int = 0;
var query:String = "";
var page:Int = 1;
var gen:Int = 0;
var tryIdx:Int = 0;
var loading:Bool = false;
var hasMore:Bool = true;
var msg:String = "";

var cards:Array<Dynamic> = [];
var listObjs:Array<Dynamic> = [];
var contentH:Float = 0;
var moreBtn:Dynamic = null;

var hdrBtns:Array<Dynamic> = [];
var hdrObjs:Array<Dynamic> = [];
var modeBtns:Array<Dynamic> = [];
var statusTxt:Dynamic = null;
var toastTxt:Dynamic = null;
var toastT:Float = 0;

// modal
var modalObjs:Array<Dynamic> = [];
var modalBtns:Array<Dynamic> = [];
var modalKind:String = "";
var detTxt:Dynamic = null;
var dlStat:Dynamic = null;
var dlId:String = "";
var detId:String = "";
var detName:String = "";
var kbText:String = "";
var kbObj:Dynamic = null;
var kbShift:Bool = false;
var thumbOf:Map<String, Dynamic> = [];

// entrada
var wasDown:Bool = false;
var dStartX:Float = 0;
var dStartY:Float = 0;
var dScroll:Float = 0;
var dMoved:Bool = false;
var dInList:Bool = false;
var lastDy:Float = 0;
var vel:Float = 0;
var mobTick:Int = 0;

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

function buildModes() {
	var idx:String = API + "Mod/Index?_nPage=%P%&_nPerpage=" + PER + "&_aFilters%5BGeneric_Game%5D=" + GAME;
	var sub:String = API + "Game/" + GAME + "/Subfeed?_nPage=%P%&_nPerpage=" + PER;
	MODES = [
		{name: "Populares", urls: [idx + "&_sSort=Generic_MostDownloaded", sub + "&_sSort=default"]},
		{name: "Nuevos", urls: [idx + "&_sSort=Generic_Newest", sub + "&_sSort=new"]},
		{name: "Mejor valorados", urls: [idx + "&_sSort=Generic_MostLiked", idx + "&_sSort=Generic_MostViewed"]}
	];
}

function urlsFor():Array<String> {
	if (query != "") {
		var q:String = enc(query);
		return [
			API + "Util/Search/Results?_sSearchString=" + q + "&_idGameRow=" + GAME + "&_sModelName=Mod&_nPage=%P%&_nPerpage=" + PER,
			API + "Mod/Index?_nPage=%P%&_nPerpage=" + PER + "&_aFilters%5BGeneric_Game%5D=" + GAME + "&_aFilters%5BGeneric_Name%5D=contains," + q
		];
	}
	return MODES[mode].urls;
}

// =====================================================================
//  widgets
// =====================================================================
function rect(x:Float, y:Float, w:Float, h:Float, c:Int, cam:Dynamic, store:Array<Dynamic>):Dynamic {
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

function label(x:Float, y:Float, w:Float, s:String, size:Int, align:String, cam:Dynamic, store:Array<Dynamic>):Dynamic {
	var t = new FlxText(x, y, w, s, size);
	t.setFormat(FONT, size, 0xFFFFFFFF, align);
	t.cameras = [cam];
	t.scrollFactor.set(0, 0);
	add(t);
	if (store != null) store.push(t);
	return t;
}

// boton: [x, y, w, h, cb, fondo, texto]
function mkBtn(x:Float, y:Float, w:Float, h:Float, text:String, cb:Dynamic, color:Int, btns:Array<Dynamic>, store:Array<Dynamic>, size:Int):Array<Dynamic> {
	var bg = rect(x, y, w, h, color, uiCam, store);
	var t = label(x, y + (h - size - 6) / 2, w, text, size, "center", uiCam, store);
	var b:Array<Dynamic> = [x, y, w, h, cb, bg, t];
	btns.push(b);
	return b;
}

function toast(s:String) {
	if (toastTxt == null) return;
	toastTxt.text = s;
	toastTxt.visible = true;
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
	W = FlxG.width;
	H = FlxG.height;
	fpsHide(true);
	hideMobile();
	try { var fp:String = Paths.font("Kardia-Fat-Exfontdbbb.otf"); if (Assets.exists(fp)) FONT = fp; } catch (ex:Dynamic) {}
	try FlxG.mouse.visible = true catch (ex:Dynamic) {}
	FlxG.camera.bgColor = C_BG;
	listCam = new FlxCamera(0, Std.int(HDR), Std.int(W), Std.int(H - HDR));
	listCam.bgColor = 0x00000000;
	FlxG.cameras.add(listCam, false);
	uiCam = new FlxCamera();
	uiCam.bgColor = 0x00000000;
	FlxG.cameras.add(uiCam, false);
	buildModes();
	buildHeader();
	toastTxt = label(240, H - 70, W - 480, " ", 22, "center", uiCam, null);
	toastTxt.visible = false;
	loadList(true);
}

function destroy() {
	fpsHide(false);
	try FlxG.cameras.remove(listCam, true) catch (ex:Dynamic) {}
	try FlxG.cameras.remove(uiCam, true) catch (ex:Dynamic) {}
}

function buildHeader() {
	for (o in hdrObjs) { try { remove(o, true); o.destroy(); } catch (ex:Dynamic) {} }
	hdrObjs = [];
	hdrBtns = [];
	modeBtns = [];
	rect(0, 0, W, HDR, C_PANEL, uiCam, hdrObjs);
	label(24, 14, 320, "GameBanana", 34, "left", uiCam, hdrObjs);
	label(24, 54, 320, "Friday Night Funkin'", 16, "left", uiCam, hdrObjs);
	var x:Float = 300;
	for (i in 0...MODES.length) {
		var k:Int = i;
		var b = mkBtn(x, 16, 190, 52, MODES[i].name, function() { query = ""; mode = k; buildHeader(); loadList(true); }, (query == "" && mode == i) ? C_SEL : C_BTN, hdrBtns, hdrObjs, 20);
		x += 200;
	}
	var sTxt:String = query == "" ? "Buscar" : "\"" + (query.length > 10 ? query.substr(0, 10) + "..." : query) + "\"";
	mkBtn(x + 10, 16, 150, 52, sTxt, function() { openKeyboard(); }, query != "" ? C_SEL : C_BTN, hdrBtns, hdrObjs, 20);
	mkBtn(W - 130, 16, 110, 52, "Salir", function() { exitState(); }, C_RED, hdrBtns, hdrObjs, 20);
	statusTxt = label(300, 70, 700, msg, 14, "left", uiCam, hdrObjs);
}

function exitState() {
	try { FlxG.switchState(Type.createInstance(Type.resolveClass("funkin.menus.MainMenuState"), [])); } catch (ex:Dynamic) {
		try { FlxG.switchState(Type.createInstance(Type.resolveClass("funkin.menus.TitleState"), [])); } catch (e2:Dynamic) {}
	}
}

function setMsg(s:String) {
	msg = s;
	if (statusTxt != null) statusTxt.text = s;
}

// =====================================================================
//  lista
// =====================================================================
function clearList() {
	for (o in listObjs) { try { remove(o, true); o.destroy(); } catch (ex:Dynamic) {} }
	listObjs = [];
	cards = [];
	thumbOf = [];
	moreBtn = null;
	contentH = 0;
	listCam.scroll.y = 0;
}

function loadList(reset:Bool) {
	if (reset) {
		page = 1;
		hasMore = true;
		clearList();
	}
	gen++;
	tryIdx = 0;
	loading = true;
	setMsg("Cargando...");
	requestList();
}

function requestList() {
	var urls:Array<String> = urlsFor();
	if (tryIdx >= urls.length) {
		loading = false;
		setMsg(cards.length == 0 ? "Sin resultados (o GameBanana no respondio). Revisa latest.log [GB]." : "");
		return;
	}
	var url:String = StringTools.replace(urls[tryIdx], "%P%", Std.string(page));
	trace("[GB] GET " + url);
	GBClient.fetchText("list:" + gen + ":" + tryIdx, url);
}

function recordsOf(text:String):Array<Dynamic> {
	try {
		var j:Dynamic = Json.parse(text);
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
	trace("[GB] " + recs.length + " registros, " + mods.length + " mods");
	if (mods.length == 0 && cards.length == 0 && tryIdx + 1 < urlsFor().length) { tryIdx++; requestList(); return; }
	hasMore = recs.length >= PER;
	loading = false;
	setMsg(mods.length == 0 && cards.length == 0 ? "No hay resultados." : "");
	addCards(mods);
}

var CW:Float = 600;
var CH:Float = 170;

function addCards(mods:Array<Dynamic>) {
	if (moreBtn != null) { for (o in moreBtn[7]) { try { remove(o, true); o.destroy(); } catch (ex:Dynamic) {} } moreBtn = null; }
	for (r in mods) {
		var i:Int = cards.length;
		var col:Int = i % 2;
		var row:Int = Std.int(i / 2);
		var x:Float = 30 + col * (CW + 20);
		var y:Float = 16 + row * (CH + 16);
		var objs:Array<Dynamic> = [];
		rect(x, y, CW, CH, C_CARD, listCam, objs);
		var th = rect(x + 10, y + 10, 220, 150, 0xFF1B1D2B, listCam, objs);
		var nm:String = Std.string(r._sName);
		if (nm.length > 46) nm = nm.substr(0, 45) + "...";
		label(x + 245, y + 12, CW - 260, nm, 22, "left", listCam, objs);
		var by:String = "";
		try by = Std.string(r._aSubmitter._sName) catch (ex:Dynamic) {}
		label(x + 245, y + 82, CW - 260, "por " + by, 18, "left", listCam, objs);
		var lk:Dynamic = r._nLikeCount;
		var vw:Dynamic = r._nViewCount;
		label(x + 245, y + 118, CW - 260, "Likes: " + (lk == null ? "-" : Std.string(lk)) + "   Vistas: " + (vw == null ? "-" : Std.string(vw)), 16, "left", listCam, objs);
		var c:Dynamic = {x: x, y: y, id: Std.string(r._idRow), name: Std.string(r._sName), thumb: th, rec: r};
		cards.push(c);
		for (o in objs) listObjs.push(o);
		var turl:String = thumbUrl(r);
		if (turl != null) {
			thumbOf.set("th:" + c.id, c);
			GBClient.fetchBytes("th:" + c.id, turl);
		}
	}
	var rows:Int = Math.ceil(cards.length / 2);
	contentH = 16 + rows * (CH + 16);
	if (hasMore) {
		var objs2:Array<Dynamic> = [];
		var by2:Float = contentH;
		var bg = rect(W / 2 - 150, by2, 300, 60, C_BTN, listCam, objs2);
		var tt = label(W / 2 - 150, by2 + 16, 300, "Cargar mas", 24, "center", listCam, objs2);
		moreBtn = [W / 2 - 150, by2, 300, 60, null, bg, tt, objs2];
		for (o in objs2) listObjs.push(o);
		contentH += 80;
	}
	contentH += 20;
}

function thumbUrl(r:Dynamic):String {
	try {
		var imgs:Dynamic = r._aPreviewMedia._aImages;
		var im:Dynamic = imgs[0];
		var f:String = im._sFile220;
		if (f == null) f = im._sFile100;
		if (f == null) f = im._sFile530;
		if (f == null) f = im._sFile;
		return Std.string(im._sBaseUrl) + "/" + f;
	} catch (ex:Dynamic) {}
	return null;
}

function onThumb(res:Dynamic) {
	if (res.error != null || res.bytes == null) return;
	var c:Dynamic = thumbOf.get(res.id);
	if (c == null) return;
	try {
		var bd:Dynamic = BitmapData.fromBytes(res.bytes);
		var th:Dynamic = c.thumb;
		th.loadGraphic(bd);
		th.color = 0xFFFFFFFF;
		var sc:Float = Math.min(220 / th.frameWidth, 150 / th.frameHeight);
		th.scale.set(sc, sc);
		th.updateHitbox();
		th.setPosition(c.x + 10 + (220 - th.width) / 2, c.y + 10 + (150 - th.height) / 2);
	} catch (ex:Dynamic) {}
}

// =====================================================================
//  detalle de un mod
// =====================================================================
function closeModal() {
	for (o in modalObjs) { try { remove(o, true); o.destroy(); } catch (ex:Dynamic) {} }
	modalObjs = [];
	modalBtns = [];
	modalKind = "";
	detTxt = null;
	dlStat = null;
	kbObj = null;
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

function openDetail(c:Dynamic) {
	closeModal();
	modalKind = "detail";
	detId = c.id;
	detName = c.name;
	rect(0, 0, W, H, 0xFF000000, uiCam, modalObjs).alpha = 0.7;
	rect(90, 40, W - 180, H - 80, C_PANEL, uiCam, modalObjs);
	var nm:String = c.name.length > 60 ? c.name.substr(0, 59) + "..." : c.name;
	label(116, 54, W - 232, nm, 30, "left", uiCam, modalObjs);
	detTxt = label(116, 104, W - 232, "Cargando...", 18, "left", uiCam, modalObjs);
	mkBtn(W - 90 - 150, 50, 130, 48, "Cerrar", function() { closeModal(); }, C_RED, modalBtns, modalObjs, 20);
	var url:String = API + "Mod/" + c.id + "/ProfilePage";
	trace("[GB] GET " + url);
	GBClient.fetchText("det:" + c.id, url);
}

function onDetail(res:Dynamic) {
	if (modalKind != "detail" || res.id != "det:" + detId) return;
	if (res.error != null) { detTxt.text = "No se pudo cargar: " + Std.string(res.error); return; }
	var j:Dynamic = null;
	try j = Json.parse(res.text) catch (ex:Dynamic) { detTxt.text = "Respuesta invalida."; trace("[GB] detalle JSON invalido"); return; }
	var by:String = "";
	try by = Std.string(j._aSubmitter._sName) catch (ex:Dynamic) {}
	var desc:String = "";
	try { if (j._sText != null) desc = stripHtml(Std.string(j._sText)); } catch (ex:Dynamic) {}
	if (desc.length > 520) desc = desc.substr(0, 520) + "...";
	detTxt.text = "por " + by + "\n\n" + desc;
	// archivos
	var files:Array<Dynamic> = [];
	try {
		var f:Dynamic = j._aFiles;
		if (f != null && Std.isOfType(f, Array)) { for (x in cast(f, Array<Dynamic>)) files.push(x); }
		else if (f != null) { for (k in Reflect.fields(f)) files.push(Reflect.field(f, k)); }
	} catch (ex:Dynamic) {}
	trace("[GB] " + files.length + " archivo(s) en el mod " + detId);
	var y:Float = H - 60 - 62 * Math.min(files.length, 3) - 40;
	label(116, y - 30, 500, files.length == 0 ? "Este mod no tiene archivos descargables aqui." : "Archivos:", 18, "left", uiCam, modalObjs);
	dlStat = label(116, H - 100, W - 232, "", 18, "left", uiCam, modalObjs);
	var n:Int = 0;
	for (fl in files) {
		if (n >= 3) break;
		var fname:String = Std.string(fl._sFile);
		var size:Float = 0;
		try size = fl._nFilesize catch (ex:Dynamic) {}
		var mb:String = Std.string(Math.round(size / 104857.6) / 10) + " MB";
		var isZip:Bool = fname.toLowerCase().indexOf(".zip") >= 0;
		var fid:String = Std.string(fl._idRow);
		var url:String = fl._sDownloadUrl != null ? Std.string(fl._sDownloadUrl) : "https://gamebanana.com/dl/" + fid;
		var txt:String = (isZip ? "Descargar  " : "No soportado  ") + fname + "  (" + mb + ")";
		if (txt.length > 70) txt = txt.substr(0, 69) + "...";
		var nameCopy:String = detName;
		mkBtn(116, y + n * 62, W - 232, 52, txt, function() {
			if (!isZip) { toast("Solo se pueden instalar archivos .zip (este es " + fname + ")"); return; }
			if (dlId != "") { toast("Ya hay una descarga en curso"); return; }
			dlId = "dl" + fid;
			trace("[GB] instalando " + url);
			GBClient.install(dlId, url, nameCopy);
		}, isZip ? C_OK : 0xFF555566, modalBtns, modalObjs, 20);
		n++;
	}
}

// =====================================================================
//  teclado para buscar
// =====================================================================
function openKeyboard() {
	closeModal();
	modalKind = "kb";
	kbText = query;
	rect(0, 0, W, H, 0xFF000000, uiCam, modalObjs).alpha = 0.75;
	var pw:Float = 760;
	var px:Float = (W - pw) / 2;
	var py:Float = 40;
	rect(px, py, pw, 560, C_PANEL, uiCam, modalObjs);
	label(px + 20, py + 14, pw - 40, "Buscar mods", 26, "left", uiCam, modalObjs);
	rect(px + 20, py + 56, pw - 40, 56, 0xFF0B0C12, uiCam, modalObjs);
	kbObj = label(px + 32, py + 68, pw - 64, kbText + "|", 28, "left", uiCam, modalObjs);
	var rows:Array<String> = ["1234567890", "qwertyuiop", "asdfghjkl", "zxcvbnm-_."];
	for (r in 0...rows.length) {
		var row:String = rows[r];
		var sx:Float = px + (pw - row.length * 68) / 2;
		for (c in 0...row.length) {
			var ch:String = row.substr(c, 1);
			var shown:String = kbShift ? ch.toUpperCase() : ch;
			mkBtn(sx + c * 68, py + 128 + r * 66, 62, 58, shown, function() { if (kbText.length < 40) { kbText += shown; kbObj.text = kbText + "|"; } }, C_BTN, modalBtns, modalObjs, 24);
		}
	}
	var by:Float = py + 128 + 4 * 66 + 8;
	mkBtn(px + 20, by, 120, 58, kbShift ? "abc" : "ABC", function() { kbShift = !kbShift; openKeyboard(); }, C_BTN, modalBtns, modalObjs, 22);
	mkBtn(px + 150, by, 150, 58, "Espacio", function() { if (kbText.length < 40) { kbText += " "; kbObj.text = kbText + "|"; } }, C_BTN, modalBtns, modalObjs, 22);
	mkBtn(px + 310, by, 110, 58, "<-", function() { if (kbText.length > 0) { kbText = kbText.substr(0, kbText.length - 1); kbObj.text = kbText + "|"; } }, C_BTN, modalBtns, modalObjs, 22);
	mkBtn(px + 430, by, 150, 58, "Cancelar", function() { closeModal(); }, C_RED, modalBtns, modalObjs, 22);
	mkBtn(px + pw - 160, by, 140, 58, "Buscar", function() { query = StringTools.trim(kbText); closeModal(); buildHeader(); loadList(true); }, C_OK, modalBtns, modalObjs, 22);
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
		else if (id.indexOf("dl") == 0) {
			dlId = "";
			if (res.error != null) {
				trace("[GB] error instalando: " + res.error);
				if (dlStat != null) dlStat.text = "Error: " + Std.string(res.error);
				toast("Error: " + Std.string(res.error).substr(0, 60));
			} else {
				trace("[GB] instalado como " + res.mod);
				if (dlStat != null) dlStat.text = "Instalado como \"" + res.mod + "\". Abre el selector de mods para usarlo.";
				toast("Instalado: " + res.mod);
			}
		}
	}
	if (dlId != "" && dlStat != null) {
		var s:String = GBClient.status.get(dlId);
		if (s != null) dlStat.text = s;
	}
}

function clampScroll() {
	var maxS:Float = Math.max(0, contentH - (H - HDR));
	if (listCam.scroll.y < 0) listCam.scroll.y = 0;
	if (listCam.scroll.y > maxS) listCam.scroll.y = maxS;
}

function update(elapsed:Float) {
	mobTick++;
	if (mobTick % 30 == 0) hideMobile();
	pollNet();
	if (toastT > 0) {
		toastT -= elapsed;
		if (toastT <= 0 && toastTxt != null) toastTxt.visible = false;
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
	if (edge) {
		dStartX = pt[0];
		dStartY = pt[1];
		dScroll = listCam.scroll.y;
		dMoved = false;
		dInList = modalKind == "" && pt[1] >= HDR;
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
	if (loading) { var d:Int = Std.int(mobTick / 15) % 4; var s:String = "Cargando"; for (i in 0...d) s += "."; if (statusTxt != null) statusTxt.text = s; }
}

function tap(x:Float, y:Float) {
	if (modalKind != "") {
		for (i in 0...modalBtns.length) {
			var b:Array<Dynamic> = modalBtns[modalBtns.length - 1 - i];
			if (inRect(x, y, b[0], b[1], b[2], b[3])) { try b[4]() catch (ex:Dynamic) { toast("error: " + Std.string(ex).substr(0, 60)); } return; }
		}
		return;
	}
	for (b in hdrBtns) {
		if (inRect(x, y, b[0], b[1], b[2], b[3])) { try b[4]() catch (ex:Dynamic) { toast("error: " + Std.string(ex).substr(0, 60)); } return; }
	}
	if (y < HDR) return;
	var ly:Float = y - HDR + listCam.scroll.y;
	if (moreBtn != null && !loading && inRect(x, ly, moreBtn[0], moreBtn[1], moreBtn[2], moreBtn[3])) {
		page++;
		loadList(false);
		return;
	}
	for (c in cards) {
		if (inRect(x, ly, c.x, c.y, CW, CH)) { openDetail(c); return; }
	}
}
