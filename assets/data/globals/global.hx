// Boton "CAMBIAR DE MOD" para Codename Engine (Android) — funciona en CUALQUIER menu, incluso los personalizados.
// Ubicacion: mods/TuMod/data/global.hx
// Al tocarlo sale una lista tactil con el juego base y todos tus mods; tocas uno y cambia a ese.
//
// + PUNTO MORADO tipo FNF Mobile: sigue tus dedos (multitouch), deja estela al deslizar y una flecha de direccion, en TODAS las pantallas (menus y gameplay). Ajustes en "AJUSTES DEL PUNTO".
//
// + SELECTOR ESTILO PS5: fila de mosaicos con la portada de cada mod (cover.png / portada.png ... dentro de la carpeta del mod; si no hay, muestra "?").
// + BOTONES EN PANTALLA (flechas + M E B A) para navegar mods que no tienen tactil. Ajustes en "AJUSTES DE LOS BOTONES".
//
// Se dibuja encima de todo el juego, asi que no depende de que menu tenga el mod.
// Se oculta durante las canciones (para no estorbar) y se quita solo si cambias de mod.

import flixel.FlxG;
import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.events.TouchEvent;
import openfl.events.KeyboardEvent;
import openfl.geom.Point;
import openfl.geom.Matrix;
import openfl.display.BitmapData;
import sys.FileSystem;
import sys.io.File;
import openfl.display.Bitmap;
import openfl.geom.Rectangle;
import openfl.Lib;
import openfl.utils.Assets;

// ---- AJUSTES ----
var BTN_TEXT:String = "CAMBIAR DE MOD";
var BTN_W:Float = 260;
var BTN_H:Float = 64;
var BTN_X:Float = -1;      // -1 = centrado arriba. Si lo pones en un numero, es la X en pantalla
var BTN_Y:Float = 6;
var MODE:String = "list";  // "list" = lista tactil propia | "selector" = selector del engine | "direct" = sale al juego base | "tab" = simula TAB
var HIDE_IN_SONG:Bool = true;
var HIDE_IN_STATES:Array<String> = ["funkin.editors."]; // pantallas donde NO sale el boton (trozo del nombre de la clase)
var DEBUG:Bool = false;     // true = muestra en el boton el ultimo error

// ---- AJUSTES DEL PUNTO ----
var DOT_ON:Bool = false;
var DOT_RADIUS:Float = 23;       // tamano del punto (mas chico que la flecha, como en FNF Mobile)
var DOT_ALPHA:Float = 0.6;       // transparencia de punto y flecha (1 = opaco)
var DOT_COLOR:Int = 0x8E92F0;    // color del punto y la flecha (version mas clara de 6266E1)
var TRAIL_ON:Bool = false;       // estela gris al deslizar (apagada: el gris de la captura era del grabador)
var TRAIL_COLOR:Int = 0xAAAAAA;  // color de la estela al deslizar
var DOT_FADE:Float = 0.02;       // desvanecido al soltar (mas chico = mas lento)
var TRAIL_FADE:Float = 0.025;    // desvanecido de la estela
var TRAIL_STEP:Float = 22;       // cada cuantos pixeles deja un punto de estela
var TRAIL_MAX:Int = 80;          // maximo de puntos de estela en pantalla
var SHOW_ARROW:Bool = true;      // flecha que indica hacia donde deslizas
var ARROW_FADE:Float = 0.02;     // desvanecido de la flecha (mas chico = mas lento)
var ARROW_W:Float = 1.3;         // ancho de la flecha, hacia los lados (relativo al punto)
var ARROW_LEN:Float = 0.8;       // largo de la flecha, hacia donde apunta (mas chico = mas aplastada)

// ---- AJUSTES DEL SELECTOR (estilo PS5) ----
// Nombres de archivo que se buscan dentro de mods/TuMod/ para la portada (el primero que exista gana). Debe ser PNG.
var COVER_FILES:Array<String> = ["pack.png", "cover.png", "portada.png", "icon.png", "_polymod_icon.png", "logo.png", "banner.png", "images/cover.png", "images/portada.png", "data/cover.png", "data/portada.png"];
var PS5_BG:Int = 0x0A0F1E;       // color de fondo
var TILE_SIZE:Float = 0;         // tamano del mosaico (0 = automatico)
var SEL_SCALE:Float = 1.45;      // cuanto crece el mosaico seleccionado
var TILE_GAP:Float = 18;         // espacio entre mosaicos
var SHOW_CLOCK:Bool = true;      // reloj arriba a la derecha

var COVER_HINT:Bool = true;      // si un mod no tiene portada, muestra una linea chica diciendo que archivo poner
// ---- PESTANA PARA ABRIR EL SELECTOR (imagenes mods.png y mods2.png) ----
// Pon las dos imagenes en mods/TuMod/images/. Las dos deben medir igual (se estiran a toda la pantalla).
//   mods.png  = pestana de arriba (selector cerrado)
//   mods2.png = barra de abajo (se muestra en cuanto el selector empieza a bajar)
// Si no existen, se usa el boton negro de texto "CAMBIAR DE MOD".
var TAB_IMAGE:String = "mods.png";
var TAB_IMAGE_OPEN:String = "mods2.png";
var TAB_BAR_TOP:Float = 0.889;   // donde empieza la barra negra en mods2.png (fraccion de la altura): el selector usa el espacio de arriba
var TAB_HIT_CLOSED:Array<Float> = [0.43, 0.0, 0.57, 0.11];   // zona tocable con el selector cerrado: x1, y1, x2, y2 (fraccion de la imagen)
var TAB_HIT_OPEN:Array<Float> = [0.43, 0.87, 0.57, 1.0];     // zona tocable con el selector abierto
var TAB_AUTOHIDE:Bool = true;    // mods.png se vuelve semitransparente si no tocas la pantalla (tocar o mover el mouse la deja normal otra vez)
var TAB_IDLE_SECONDS:Float = 3;  // segundos sin tocar antes de que empiece a desvanecerse
var TAB_IDLE_ALPHA:Float = 0.35; // opacidad cuando nadie la toca (1 = normal, 0 = invisible). Nunca desaparece: solo se ve transparente
var TAB_FADE_SPEED:Float = 0.15; // velocidad del fundido (mas grande = mas rapido)
var TAB_ONLY_MENU:Bool = false;   // true = el boton solo sale en las pantallas de TAB_ONLY_IN (Title, Main Menu, Story Mode, Freeplay)
var TAB_ONLY_IN:Array<String> = ["TitleState", "MainMenuState", "StoryMenuState", "FreeplayState"]; // trozos del nombre de la pantalla donde sale el boton

// ---- CONTADOR DE FPS (solo lo necesario) ----
var FPS_CLEAN:Bool = true;        // true = solo el numero de FPS; al tocarlo ya no sale el panel de debug con fondo negro
var FPS_SHOW_MEMORY:Bool = false; // linea de memoria (MB)
var FPS_SHOW_BUILD:Bool = false;  // lineas "Codename Engine ... Commit ..."

// ---- ORDEN Y BUSQUEDA (selector de mods) ----
var SORT_DEFAULT:String = "az";   // orden inicial: "az" (A-Z) | "recent" (usados hace poco) | "orig" (orden de la carpeta). Se recuerda lo ultimo que elijas.

// ---- SONIDOS Y VIBRACION ----
var SOUNDS_ON:Bool = true;        // sonidos de menu (los del engine: menu/scroll, menu/confirm, menu/cancel)
var AUTO_OPT:Bool = false;        // auto-optimizar: si los FPS caen en cancion, quita filtros/shaders y luego el suavizado
var HAPTICS_ON:Bool = true;       // vibracion corta (respeta la opcion de vibracion del engine)
var SFX_VOLUME:Float = 0.8;

// ---- TRANSICION AL CAMBIAR DE MOD ----
var SWITCH_FADE:Bool = true;      // fundido a negro con "Cargando..." en vez del corte brusco
var FADE_SECONDS:Float = 0.35;

// ---- BOTON ATRAS DEL ENGINE ----
var BACK_TOP:Bool = true;        // mueve el backButton del engine arriba a la derecha (abajo quedaba tapado por los botones)
var BACK_MARGIN:Float = 0;
var HIDE_IN_TRANSITION:Bool = false; // los botones y el boton CAMBIAR DE MOD desaparecen en las transiciones, igual que el backButton

// ---- BOTONES QUE SE ESCONDEN SOLOS ----
var PAD_AUTOHIDE:Bool = true;     // las flechas y la A se desvanecen si no los usas; tocar la pantalla los muestra otra vez
var PAD_IDLE_SECONDS:Float = 4;

// ---- AJUSTES DE LOS BOTONES EN PANTALLA ----
var PAD_DEBUG:Bool = false;      // true = muestra una linea amarilla arriba a la izquierda con el motivo por el que se ven u ocultan los botones
var PAD_HIDE_IN:Array<String> = ["TitleState"]; // pantallas donde NO salen las flechas y la A (trozo del nombre de la pantalla)
var PAD_ON:Bool = true;          // false = sin botones
var PAD_MODE:String = "all";     // "all" = en todos los mods | "except" = en todos MENOS los de PAD_MODS | "only" = SOLO en los de PAD_MODS
var PAD_MODS:Array<String> = []; // nombres de carpeta de mods, ej: ["MiModTactil"]
var PAD_LR:Bool = true;          // true = flechas arriba/abajo/izq/der | false = solo arriba y abajo (como la captura)
var PAD_SIZE:Float = 0.105;      // tamano de cada boton como fraccion de la altura de la pantalla (0.125 = grande)
var PAD_ALPHA:Float = 0.5;       // transparencia en reposo
var PAD_MARGIN:Float = 8;         // separacion del borde de la pantalla (pegados al borde)
var PAD_GAP:Float = 14;

// ---- AJUSTES DE USUARIO (pestana "Ajustes" del selector; se guardan solos) ----
var padUser:Bool = false;      // botones en pantalla (en celular vienen activos, en PC apagados)
var gestMob:Bool = false;      // true en celular: los gestos funcionan siempre (no dependen de la opcion de botones)
var padExplicit:Bool = false;  // true si el usuario ya toco esta opcion: entonces los botones salen en TODAS las pantallas (menos dentro de una cancion)
var fpsUser:Bool = true;       // contador de FPS
var dotUser:Bool = false;      // punto tactil
var fpsApplied:Int = -1;

function loadSettings() {
	var mob:Bool = false;
	try mob = Reflect.getProperty(FlxG, "onMobile") == true catch (ex:Dynamic) {}
	if (!mob) {
		try {
			var pn:String = Std.string(Reflect.getProperty(Type.resolveClass("lime.system.System"), "platformName"));
			if (pn.indexOf("Android") >= 0 || pn.indexOf("iOS") >= 0) mob = true;
		} catch (ex:Dynamic) {}
	}
	padUser = mob;
	gestMob = mob;
	try {
		var d:Dynamic = Reflect.field(FlxG.save.data, "vxSet");
		if (d != null) {
			if (Reflect.hasField(d, "pad")) { padUser = Reflect.field(d, "pad") == true; padExplicit = true; }
			if (Reflect.hasField(d, "fps")) fpsUser = Reflect.field(d, "fps") == true;
			if (Reflect.hasField(d, "dot")) dotUser = false;
			if (Reflect.hasField(d, "tab")) TAB_AUTOHIDE = Reflect.field(d, "tab") == true;
			if (Reflect.hasField(d, "sfx")) SOUNDS_ON = Reflect.field(d, "sfx") == true;
			if (Reflect.hasField(d, "hap")) HAPTICS_ON = Reflect.field(d, "hap") == true;
			if (Reflect.hasField(d, "auto")) AUTO_OPT = Reflect.field(d, "auto") == true;
		}
	} catch (ex:Dynamic) {}
}

function saveSettings() {
	try {
		Reflect.setField(FlxG.save.data, "vxSet", {pad: padUser, fps: fpsUser, dot: dotUser, tab: TAB_AUTOHIDE, sfx: SOUNDS_ON, hap: HAPTICS_ON, auto: AUTO_OPT});
		FlxG.save.flush();
	} catch (ex:Dynamic) {}
}

function setDefs():Array<Dynamic> {
	return [
		{key: "pad", glyph: "BT", name: "Botones en pantalla", desc: "Flechas y A para navegar los menus. Activados salen en todas las pantallas (menos dentro de una cancion). En PC vienen apagados."},
		{key: "fps", glyph: "FPS", name: "Contador de FPS", desc: "Muestra u oculta el contador de FPS de la esquina."},
		{key: "dot", glyph: "PT", name: "Punto tactil", desc: "El punto morado que sigue tu dedo o tu mouse."},
		{key: "tab", glyph: "TAB", name: "Pestana transparente", desc: "La pestana de mods se ve transparente si no la tocas."},
		{key: "sfx", glyph: "SFX", name: "Sonidos del selector", desc: "Sonidos al mover y elegir en este selector."},
		{key: "hap", glyph: "VIB", name: "Vibracion", desc: "Vibracion corta al tocar (solo celular)."},
		{key: "auto", glyph: "AUT", name: "Auto-optimizar canciones", desc: "Si los FPS bajan en una cancion, quita filtros y shaders pesados y luego el suavizado, solo en esa cancion. Puede cambiar el aspecto de mods con muchos efectos."},
		{key: "perf", glyph: "RND", name: "Modo rendimiento", desc: "Sin suavizado, sin shaders en cancion y menos memoria: mas FPS en celulares flojos. Puede cambiar el aspecto de algunos mods."}
	];
}

function setGet(k:String):Bool {
	if (k == "pad") return padUser;
	if (k == "fps") return fpsUser;
	if (k == "dot") return dotUser;
	if (k == "tab") return TAB_AUTOHIDE;
	if (k == "sfx") return SOUNDS_ON;
	if (k == "perf") return perfOn();
	if (k == "auto") return AUTO_OPT;
	return HAPTICS_ON;
}

function setPut(k:String, v:Bool) {
	if (k == "pad") { padUser = v; padExplicit = true; if (!v) { try padReleaseAll() catch (ex:Dynamic) {} } else lastTouchMs = Lib.getTimer(); }
	else if (k == "fps") { fpsUser = v; fpsApplied = -1; }
	else if (k == "dot") { dotUser = v; try { if (dot != null) dot.visible = v; } catch (ex:Dynamic) {} }
	else if (k == "tab") { TAB_AUTOHIDE = v; }
	else if (k == "sfx") { SOUNDS_ON = v; }
	else if (k == "perf") { perfPut(v); }
	else if (k == "auto") { AUTO_OPT = v; }
	else { HAPTICS_ON = v; }
	saveSettings();
}

function perfCls():Dynamic { return Type.resolveClass("funkin.options.Options"); }
function perfOn():Bool {
	try { return Reflect.field(perfCls(), "quality") == 0; } catch (ex:Dynamic) {}
	return false;
}
function perfPut(v:Bool) {
	try {
		var o:Dynamic = perfCls();
		Reflect.setField(o, "quality", v ? 0 : 1);
		Reflect.callMethod(o, Reflect.field(o, "applyQuality"), []);
		Reflect.callMethod(o, Reflect.field(o, "save"), []);
	} catch (ex:Dynamic) { say("rendimiento: " + Std.string(ex)); }
}

// registro de rendimiento: cada 5 s deja en el log FPS medios, peor cuadro y estado actual
var pfLast:Int = 0;
var pfFrames:Int = 0;
var pfWorst:Int = 0;
var pfPrevT:Int = 0;
var aoLevel:Int = 0;
var aoBad:Int = 0;
var aoT:Int = 0;
var aoFrames:Int = 0;
var aoStart:Int = 0;
var aoHold:Int = 0;

function aoStrip(g:Dynamic, depth:Int, aa:Bool) {
	var ms:Dynamic = null;
	try ms = Reflect.getProperty(g, "members") catch (ex:Dynamic) {}
	if (ms == null) return;
	for (m in cast(ms, Array<Dynamic>)) {
		if (m == null) continue;
		try {
			if (!aa) { if (Reflect.getProperty(m, "shader") != null) Reflect.setProperty(m, "shader", null); }
			else if (Reflect.hasField(m, "antialiasing") || Reflect.getProperty(m, "antialiasing") != null) Reflect.setProperty(m, "antialiasing", false);
		} catch (ex:Dynamic) {}
		if (depth < 3) aoStrip(m, depth + 1, aa);
	}
}

function aoApply(level:Int) {
	var st:Dynamic = FlxG.state;
	if (level == 1) {
		for (c in FlxG.cameras.list) { try c.filters = [] catch (ex:Dynamic) {} }
		aoStrip(st, 0, false);
		trace("[AutoOpt] nivel 1: filtros de camara y shaders quitados");
	} else {
		try FlxG.enableAntialiasing = false catch (ex:Dynamic) {}
		try FlxG.game.stage.quality = openfl.display.StageQuality.LOW catch (ex:Dynamic) {}
		aoStrip(st, 0, true);
		aoStrip(st, 0, false);
		for (c in FlxG.cameras.list) { try c.filters = [] catch (ex:Dynamic) {} }
		trace("[AutoOpt] nivel 2: suavizado desactivado");
	}
}

function autoOptTick() {
	var cn:String = "";
	try cn = Std.string(Type.getClassName(Type.getClass(FlxG.state))) catch (ex:Dynamic) {}
	if (!AUTO_OPT || cn != "funkin.game.PlayState") {
		if (aoLevel > 0) {
			// al salir de la cancion se restaura el suavizado segun la opcion del engine
			try { var o:Dynamic = perfCls(); Reflect.callMethod(o, Reflect.field(o, "applyQuality"), []); } catch (ex:Dynamic) {}
		}
		aoLevel = 0; aoBad = 0; aoT = 0; aoFrames = 0; aoStart = 0; aoHold = 0;
		return;
	}
	var t:Int = Lib.getTimer();
	if (aoStart == 0) { aoStart = t; aoT = t; return; }
	aoFrames++;
	if (t - aoStart < 6000) { aoT = t; aoFrames = 0; return; } // se ignora la carga y el arranque
	if (t - aoT < 2000) return;
	var fps:Float = aoFrames * 1000 / (t - aoT);
	aoT = t; aoFrames = 0;
	if (aoHold > 0) { aoHold--; return; }
	if (aoLevel >= 2) return;
	var target:Float = 52;
	try { var r:Dynamic = FlxG.drawFramerate; if (r > 0 && r < 58) target = r * 0.88; } catch (ex:Dynamic) {}
	if (fps < target) aoBad++; else aoBad = 0;
	if (aoBad >= 2) {
		aoBad = 0;
		aoLevel++;
		aoHold = 2;
		trace("[AutoOpt] FPS bajos (" + Math.round(fps) + ")");
		try aoApply(aoLevel) catch (ex:Dynamic) { trace("[AutoOpt] error: " + Std.string(ex)); }
	}
}

var padDiag:String = "";


// =====================================================================
//  Volumen estilo V-Slice (MultiSlice): se muestra cuando cambia el volumen del telefono (botones fisicos)
// =====================================================================
var volAm:Dynamic = null;
var volGet:Dynamic = null;
var volMaxF:Dynamic = null;
var volFileStamp:String = "";
var volFileInit:Bool = false;
var volInitTried:Bool = false;
var volMax:Int = 15;
var volLast:Int = -1;
var volAcc:Float = 0;
var volLastT:Int = 0;
var volSpr:Sprite = null;
var volBars:Bitmap = null;
var volBox:Bitmap = null;
var volBarsBd:Array<Dynamic> = [];
var volShowT:Float = 0;
var volPre:Bool = false;
var volBlastT:Float = 0;
var volBlastOrig:Float = 1;
var volBlastShk:Float = 0;
var volY:Float = -400;
var volBoxW:Float = 260;
var volBoxH:Float = 146;

function volInit() {
	if (volInitTried) return;
	volInitTried = true;
	try {
		var J:Dynamic = Type.resolveClass("lime.system.JNI");
		if (J == null) { trace("[Volumen] lime.system.JNI no existe en este build"); return; }
		var csm:Dynamic = Reflect.field(J, "createStaticMethod");
		var cmm:Dynamic = Reflect.field(J, "createMemberMethod");
		var ctx:Dynamic = null;
		for (cn in ["org/libsdl/app/SDLActivity", "org/haxe/lime/GameActivity"]) {
			if (ctx != null) break;
			try {
				var gc:Dynamic = Reflect.callMethod(J, csm, [cn, "getContext", "()Landroid/content/Context;", false, true]);
				if (gc != null) ctx = Reflect.callMethod(null, gc, []);
			} catch (ex:Dynamic) { trace("[Volumen] getContext " + cn + " fallo: " + Std.string(ex)); }
		}
		if (ctx == null) { trace("[Volumen] sin contexto de Android (no se puede leer el volumen)"); return; }
		var gss:Dynamic = Reflect.callMethod(J, cmm, ["android/content/Context", "getSystemService", "(Ljava/lang/String;)Ljava/lang/Object;", false, true]);
		volAm = Reflect.callMethod(null, gss, [ctx, "audio"]);
		volGet = Reflect.callMethod(J, cmm, ["android/media/AudioManager", "getStreamVolume", "(I)I", false, true]);
		volMaxF = Reflect.callMethod(J, cmm, ["android/media/AudioManager", "getStreamMaxVolume", "(I)I", false, true]);
		if (volAm == null || volGet == null || volMaxF == null) { volAm = null; trace("[Volumen] AudioManager no disponible"); return; }
		volMax = Std.int(Reflect.callMethod(null, volMaxF, [volAm, 3]));
		if (volMax < 1) volMax = 15;
		volLast = Std.int(Reflect.callMethod(null, volGet, [volAm, 3]));
		trace("[Volumen] listo: " + volLast + "/" + volMax);
	} catch (ex:Dynamic) { volAm = null; trace("[Volumen] no se pudo iniciar: " + Std.string(ex)); }
}

function volBuild() {
	if (volSpr != null) return;
	try {
		var bx:BitmapData = Assets.getBitmapData(Paths.image("soundtray/volume-box"));
		for (i in 1...11) {
			var n:String = i < 10 ? "0" + i : "" + i;
			volBarsBd.push(Assets.getBitmapData(Paths.image("soundtray/bars-" + n)));
		}
		volSpr = new Sprite();
		volSpr.mouseEnabled = false;
		volSpr.mouseChildren = false;
		volBoxW = bx.width;
		volBoxH = bx.height;
		volBox = new Bitmap(bx);
		volBox.smoothing = true;
		volSpr.addChild(volBox);
		volBars = new Bitmap(volBarsBd[0]);
		volBars.smoothing = true;
		volBars.x = (volBoxW - volBarsBd[0].width) / 2;
		volBars.y = 17;
		volSpr.addChild(volBars);
		volSpr.visible = false;
		FlxG.stage.addChild(volSpr);
	} catch (ex:Dynamic) { volSpr = null; volInitTried = true; volAm = null; trace("[Volumen] faltan imagenes del volumen: " + Std.string(ex)); }
}

function volShow(v:Int, up:Bool) {
	volBuild();
	if (volSpr == null) return;
	var lvl:Int = Math.round(v * 10 / volMax);
	if (v > 0 && lvl < 1) lvl = 1;
	volBars.visible = lvl > 0;
	if (lvl > 0) volBars.bitmapData = volBarsBd[lvl - 1];
	volBars.x = (volBoxW - volBarsBd[0].width) / 2;
	volShowT = 1.6;
	volSpr.visible = true;
	try {
		var snd:String = v >= volMax ? "soundtray/volume-max" : (up ? "soundtray/volume-up" : "soundtray/volume-down");
		FlxG.sound.play(Paths.sound(snd), 0.7);
	} catch (ex:Dynamic) {}
	// de broma: subir de mas tiene 1 entre 67 de "explotar las bocinas"
	if (up && v >= volMax && Std.random(67) == 0) volBlast();
}

function volBlast() {
	if (volBlastT <= 0) volBlastOrig = FlxG.sound.volume;
	volBlastT = 2.5;
	trace("[Volumen] bocinas explotadas XD");
}

function volLayout() {
	if (volSpr == null) return;
	var sh:Float = FlxG.stage.stageHeight;
	var k:Float = sh / 720 * 0.75;
	volSpr.scaleX = volSpr.scaleY = k;
	volSpr.x = (FlxG.stage.stageWidth - volBoxW * k) / 2;
}

function volTick() {
	var t:Int = Lib.getTimer();
	var dt:Float = volLastT == 0 ? 0 : (t - volLastT) / 1000;
	volLastT = t;
	if (dt > 0.5) dt = 0.5;
	if (!volPre) { volPre = true; volBuild(); }
	if (volBlastT > 0) {
		volBlastT -= dt;
		if (volBlastT <= 0) { volBlastT = 0; FlxG.sound.volume = volBlastOrig; }
		else {
			// crujido: cortes y picos al azar en el volumen general
			FlxG.sound.volume = volBlastOrig * (Math.random() < 0.3 ? 0 : 0.5 + Math.random() * 0.5);
			volShowT = Math.max(volShowT, 0.4);
			volBlastShk -= dt;
			if (volBlastShk <= 0) { volBlastShk = 0.2; try FlxG.camera.shake(0.012, 0.2) catch (ex:Dynamic) {} }
		}
	}
	if (volSpr != null) {
		volLayout();
		if (volBlastT > 0) volSpr.x += (Math.random() - 0.5) * 24;
		var target:Float = volShowT > 0 ? 8 : -(volBoxH * volSpr.scaleY) - 20;
		volY += (target - volY) * Math.min(1, dt * 14);
		volSpr.y = volY;
		if (volShowT > 0) { volShowT -= dt; if (volShowT <= 0) volShowT = 0; }
		else if (volY < -(volBoxH * volSpr.scaleY)) volSpr.visible = false;
		// siempre por encima del resto
		if (FlxG.stage.getChildIndex(volSpr) != FlxG.stage.numChildren - 1) FlxG.stage.setChildIndex(volSpr, FlxG.stage.numChildren - 1);
	}
	volAcc += dt;
	if (volAcc < 0.1) return;
	volAcc = 0;
	// el parche de SDLActivity escribe "volumen max sube(1/0) marca" en .CE-SLICE/.vol cada vez que se pulsa una tecla de volumen
	try {
		var F:Dynamic = Type.resolveClass("sys.io.File");
		var FS:Dynamic = Type.resolveClass("sys.FileSystem");
		var path:String = null;
		for (pp in ["/storage/emulated/0/.CE-SLICE/.vol", "./.vol"]) {
			if (Reflect.callMethod(FS, Reflect.field(FS, "exists"), [pp]) == true) { path = pp; break; }
		}
		if (!volFileInit) {
			// primera lectura: solo anotar lo que haya de otra sesion (aunque no exista el archivo todavia)
			volFileInit = true;
			volFileStamp = path == null ? "" : Reflect.callMethod(F, Reflect.field(F, "getContent"), [path]);
			return;
		}
		if (path == null) return;
		var txt:String = Reflect.callMethod(F, Reflect.field(F, "getContent"), [path]);
		if (txt == volFileStamp) return;
		volFileStamp = txt;
		var p:Array<String> = txt.split(" ");
		if (p.length < 4) return;
		volMax = Std.parseInt(p[1]);
		if (volMax < 1) volMax = 15;
		volShow(Std.parseInt(p[0]), p[2] == "1");
	} catch (ex:Dynamic) {}
}



// =====================================================================
//  Aviso estilo logro de Minecraft: "Mod instalado" (sale en cualquier pantalla, incluso jugando)
// =====================================================================
var acSpr:Sprite = null;
var acT1:TextField = null;
var acT2:TextField = null;
var acQueue:Array<String> = [];
var acDone:Dynamic = {};
var acShowT:Float = 0;
var acY:Float = -300;
var acW:Float = 736;
var acH:Float = 139;
var acAcc:Float = 0;
var acLastT:Int = 0;
var acBuilt:Bool = false;
var acFont:String = "_sans";

function acBuild() {
	if (acBuilt) return;
	acBuilt = true;
	try {
		var bg:BitmapData = Assets.getBitmapData(Paths.image("gamebanana/toast_bg"));
		acW = bg.width;
		acH = bg.height;
		acSpr = new Sprite();
		acSpr.mouseEnabled = false;
		acSpr.mouseChildren = false;
		var bb:Bitmap = new Bitmap(bg);
		bb.smoothing = true;
		acSpr.addChild(bb);
		try {
			var lg:BitmapData = Assets.getBitmapData(Paths.image("gamebanana/logo"));
			var ib:Bitmap = new Bitmap(lg);
			ib.smoothing = true;
			var ik:Float = (acH * 0.66) / lg.height;
			ib.scaleX = ib.scaleY = ik;
			ib.x = 20;
			ib.y = (acH - lg.height * ik) / 2;
			acSpr.addChild(ib);
		} catch (ex:Dynamic) {}
		try { var fnt:Dynamic = Assets.getFont(Paths.font("FridayNight.ttf")); if (fnt != null && fnt.fontName != null) acFont = fnt.fontName; } catch (ex:Dynamic) {}
		var tx:Float = acH * 0.66 + 38;
		acT1 = new TextField();
		acT1.defaultTextFormat = new TextFormat(acFont, 26, 0xFFFF55, true);
		acT1.selectable = false;
		acT1.mouseEnabled = false;
		acT1.x = tx; acT1.y = 22; acT1.width = acW - tx - 20; acT1.height = 40;
		acT1.text = "MOD INSTALADO!";
		acSpr.addChild(acT1);
		acT2 = new TextField();
		acT2.defaultTextFormat = new TextFormat(acFont, 24, 0xFFFFFF, true);
		acT2.selectable = false;
		acT2.mouseEnabled = false;
		acT2.x = tx; acT2.y = 70; acT2.width = acW - tx - 20; acT2.height = 40;
		acSpr.addChild(acT2);
		acSpr.visible = false;
		FlxG.stage.addChild(acSpr);
	} catch (ex:Dynamic) { acSpr = null; trace("[Logro] no se pudo crear el aviso: " + Std.string(ex)); }
}

function acNotify(name:String) {
	acQueue.push(name);
}

function acScan() {
	// descargas de GameBanana que terminaron ("Listo"), aunque el descargador ya se haya cerrado
	try {
		var gc:Dynamic = Type.resolveClass("funkin.backend.utils.GBClient");
		if (gc == null) return;
		var st:Dynamic = Reflect.field(gc, "status");
		if (st == null) return;
		for (k in st.keys()) {
			var key:String = Std.string(k);
			if (key.indexOf("dl") != 0) continue;
			if (Std.string(st.get(k)) != "Listo") continue;
			if (Reflect.hasField(acDone, key)) continue;
			Reflect.setField(acDone, key, true);
			var nm:String = "Mod";
			try { var nn:Dynamic = Reflect.field(FlxG.save.data.gbNames, key); if (nn != null) nm = Std.string(nn); } catch (ex:Dynamic) {}
			acNotify(nm);
		}
	} catch (ex:Dynamic) {}
}

function acTick() {
	var t:Int = Lib.getTimer();
	var dt:Float = acLastT == 0 ? 0 : (t - acLastT) / 1000;
	acLastT = t;
	if (dt > 0.5) dt = 0.5;
	acAcc += dt;
	if (acAcc >= 0.5) { acAcc = 0; acScan(); }
	if (acSpr == null && acQueue.length > 0) acBuild();
	if (acSpr == null) return;
	var k:Float = FlxG.stage.stageHeight / 720 * 0.55;
	acSpr.scaleX = acSpr.scaleY = k;
	acSpr.x = FlxG.stage.stageWidth - acW * k - 24;
	if (acShowT <= 0 && acQueue.length > 0) {
		var nm:String = acQueue.shift();
		acT2.text = nm.length > 24 ? nm.substr(0, 23) + "..." : nm;
		acShowT = 4.5;
		acSpr.visible = true;
	}
	var target:Float = acShowT > 0 ? 14 : -(acH * k) - 20;
	acY += (target - acY) * Math.min(1, dt * 10);
	acSpr.y = acY;
	if (acShowT > 0) { acShowT -= dt; if (acShowT < 0) acShowT = 0; }
	else if (acY < -(acH * k)) acSpr.visible = false;
	if (acSpr.visible && FlxG.stage.getChildIndex(acSpr) != FlxG.stage.numChildren - 1) FlxG.stage.setChildIndex(acSpr, FlxG.stage.numChildren - 1);
}

function perfTick() {
	try volTick() catch (ex:Dynamic) {}
	try acTick() catch (ex:Dynamic) {}
	try autoOptTick() catch (ex:Dynamic) {}
	var t:Int = Lib.getTimer();
	if (pfPrevT > 0) { var d:Int = t - pfPrevT; if (d > pfWorst) pfWorst = d; }
	pfPrevT = t;
	pfFrames++;
	if (pfLast == 0) { pfLast = t; return; }
	if (t - pfLast >= 5000) {
		var st:String = "?";
		try st = Std.string(Type.getClassName(Type.getClass(FlxG.state))) catch (ex:Dynamic) {}
		var mem:Int = 0;
		try mem = Std.int(openfl.system.System.totalMemory / 1048576) catch (ex:Dynamic) {}
		var fps:Float = Math.round(pfFrames * 10000 / (t - pfLast)) / 10;
		trace("[Perf] " + fps + " fps | peor cuadro " + pfWorst + " ms | " + mem + " MB | " + st + " | pad: " + padDiag);
		pfLast = t; pfFrames = 0; pfWorst = 0;
	}
}

function mkSetAct(k:String):Dynamic {
	return function() { toggleSet(k); };
}

function toggleSet(k:String) {
	var v:Bool = !setGet(k);
	setPut(k, v);
	if (items == null || sel >= items.length) return;
	var it:Dynamic = items[sel];
	it.isCur = v;
	it.sub = v ? "ACTIVADO" : "DESACTIVADO";
	try drawTile(tiles[sel].s, it, pT, 0) catch (ex:Dynamic) {}
	refreshHero();
}

// contador de FPS: se oculta del todo si lo apagas en Ajustes
function fpsApply() {
	var want:Int = fpsUser ? 1 : 0;
	if (fpsUser && fpsApplied == 1) return;
	var fr:Dynamic = Type.resolveClass("funkin.backend.system.framerate.Framerate");
	if (fr == null) return;
	var inst:Dynamic = null;
	try inst = Reflect.field(fr, "instance") catch (ex:Dynamic) {}
	if (inst == null) return;
	try inst.visible = fpsUser catch (ex:Dynamic) {}
	fpsApplied = want;
}

var dot:Sprite = null;
var pts:Array<Dynamic> = [];
var ghosts:Array<Dynamic> = [];
var tIds:Array<Int> = [];
var tPos:Array<Dynamic> = [];

var NAME:String = "vx_exit_mod_btn";
var btn:Sprite = null;
var lbl:TextField = null;
var startMod:String = "";
var cooldown:Float = 0;
var lastMsg:String = "";
var age:Int = 0;
var changedFrames:Int = 0;

function say(m:String) {
	trace("[SalirDelMod] " + m);
	lastMsg = m;
	if (DEBUG && lbl != null) lbl.text = m;
}

function currentMod():String {
	try {
		var mf = Type.resolveClass("funkin.backend.assets.ModsFolder");
		var v = Reflect.getProperty(mf, "currentModFolder");
		return v == null ? "" : Std.string(v);
	} catch (e:Dynamic) { return ""; }
}

function callStatic(cls:Dynamic, name:String, args:Array<Dynamic>):Bool {
	try {
		var f = Reflect.field(cls, name);
		if (f == null) return false;
		Reflect.callMethod(cls, f, args);
		return true;
	} catch (e:Dynamic) { say(name + ": " + Std.string(e)); return false; }
}

function sendTab() {
	FlxG.stage.dispatchEvent(new KeyboardEvent(KeyboardEvent.KEY_DOWN, true, false, 0, 9));
	FlxG.stage.dispatchEvent(new KeyboardEvent(KeyboardEvent.KEY_UP, true, false, 0, 9));
}

function openSelector():Bool {
	try {
		var c = Type.resolveClass("funkin.menus.ModSwitchMenu");
		if (c == null) return false;
		var st = FlxG.state;
		st.persistentUpdate = false;
		st.persistentDraw = true;
		st.openSubState(Type.createInstance(c, []));
		return true;
	} catch (e:Dynamic) { say("selector: " + Std.string(e)); return false; }
}

function exitDirect():Bool {
	var mf = Type.resolveClass("funkin.backend.assets.ModsFolder");
	if (mf == null) return false;
	return callStatic(mf, "switchMod", [null]);
}

var panel:Sprite = null;
var pickerOn:Bool = false;
var frozen:Bool = false;
var prevActive:Bool = true;

function closePanel() {
	try { if (panel != null) panel.removeEventListener(Event.ENTER_FRAME, pickFrame); } catch (ex:Dynamic) {}
	try { FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, pickKey); } catch (ex:Dynamic) {}
	try { if (panel != null && panel.parent != null) panel.parent.removeChild(panel); } catch (ex:Dynamic) {}
	panel = null;
	pickerOn = false;
	slide = 0;
	slideTarget = 0;
	if (frozen) {
		frozen = false;
		try { FlxG.state.active = prevActive; } catch (ex:Dynamic) {}
	}
}

function switchTo(mod:Dynamic) {
	markRecent(mod);
	if (SWITCH_FADE) fadeStart(mod);
	else { closePanel(); doSwitch(mod); }
}

function addRow(p:Sprite, text:String, y:Float, w:Float, h:Float, color:Int, cb:Dynamic) {
	var r = new Sprite();
	r.graphics.beginFill(color, 0.95);
	r.graphics.drawRoundRect(0, 0, w, h, 14, 14);
	r.graphics.endFill();
	var t = new TextField();
	var f = new TextFormat("_sans", 22, 0xFFFFFF, true);
	f.align = TextFormatAlign.CENTER;
	t.defaultTextFormat = f;
	t.text = text;
	t.width = w;
	t.height = 30;
	t.y = (h - 30) / 2;
	t.selectable = false;
	t.mouseEnabled = false;
	r.addChild(t);
	r.mouseChildren = false;
	r.y = y;
	r.addEventListener(MouseEvent.MOUSE_DOWN, function(e) { cb(); });
	p.addChild(r);
}

// ---------- SELECTOR ESTILO PS5 (mods y editores) ----------
var covers:Dynamic = {};
var items:Array<Dynamic> = [];
var tiles:Array<Dynamic> = [];
var sel:Int = 0;
var gridKind:String = "mods";
var heroBg:Sprite = null;
var heroA:Float = 1;
var ttlTf:TextField = null;
var subTf:TextField = null;
var dscTf:TextField = null;
var lblTf:TextField = null;
var clkTf:TextField = null;
var tabModsTf:TextField = null;
var tabEdTf:TextField = null;
var tabSetTf:TextField = null;
var tabDlTf:TextField = null;
var pW:Float = 0;
var pH:Float = 0;
var pT:Float = 0;
var pX0:Float = 0;
var pY0:Float = 0;
var pU:Float = 1;
var clkT:Int = 0;
var dragX:Float = 0;
var dragging:Bool = false;
var dragMoved:Bool = false;
var scrX:Float = 0;
var scrY:Float = 0;
var scrW:Float = 1280;
var scrH:Float = 720;
var padSig:String = "";
var heroIcon:Sprite = null;
var fx:Sprite = null;
var parts:Array<Dynamic> = [];
var pulseT:Float = 0;
var txtA:Float = 1;
var animIdx:Int = 0;
var animStart:Int = 0;
var covAnim:Dynamic = {};     // info de iconos animados (icon_anim.png + icon_anim.txt)
var transFrames:Int = 0;
var padWant:Bool = true;
var dbgTf:TextField = null;
var dbgInfo:String = "";
var baseItems:Array<Dynamic> = [];
var sortMode:String = "az";
var prefsLoaded:Bool = false;
var qStr:String = "";
var qPrefix:Bool = false;
var tileBox:Sprite = null;
var arrR:Sprite = null;
var arrL:Sprite = null;
var VISIBLE_RIGHT:Int = 3;       // cuantos mosaicos se ven a la derecha del seleccionado (escalonados, sin flechas)
var edIcons:Dynamic = {};
var sortChip:Sprite = null;
var searchChip:Sprite = null;
var sortTf:TextField = null;
var searchTf:TextField = null;
var sortRect:Array<Float> = null;
var searchRect:Array<Float> = null;
var searchPop:Sprite = null;
var popGy:Float = 0;
var recentMemo:Dynamic = {};
var lastSfxMs:Int = 0;
var lastTouchMs:Int = 0;
var fadeSpr:Sprite = null;
var fadePhase:Int = 0;
var fadeMod:Dynamic = null;
var fadeT:Int = 0;
var fadeWait:Int = 0;
var fadeState:Dynamic = null;
var BG_TINTS:Array<Int> = [0x1F3A68, 0x3A1F68, 0x1F6850, 0x68351F, 0x681F3A, 0x1F5F68];

// rectangulo de la PANTALLA COMPLETA en coordenadas del juego (el juego puede estar escalado o con barras)
function calcScreen() {
	try {
		var st = FlxG.stage;
		var p0 = FlxG.game.globalToLocal(new Point(0, 0));
		var p1 = FlxG.game.globalToLocal(new Point(st.stageWidth, st.stageHeight));
		var w:Float = p1.x - p0.x;
		var h:Float = p1.y - p0.y;
		if (w < 200 || h < 200) throw "tam";
		scrX = p0.x; scrY = p0.y; scrW = w; scrH = h;
	} catch (ex:Dynamic) {
		scrX = 0; scrY = 0; scrW = FlxG.width; scrH = FlxG.height;
	}
}

function trimS(s:String):String {
	var a:Int = 0;
	var b:Int = s.length;
	while (a < b && s.charCodeAt(a) <= 32) a++;
	while (b > a && s.charCodeAt(b - 1) <= 32) b--;
	return s.substr(a, b - a);
}

function modsRoot():String {
	try {
		var mf = Type.resolveClass("funkin.backend.assets.ModsFolder");
		var v = Reflect.getProperty(mf, "modsPath");
		if (v != null) return Std.string(v);
	} catch (e:Dynamic) {}
	return "./mods/";
}

var covInfo:Dynamic = {};
var covKind:Dynamic = {};   // true si la imagen es un icono (icon.png) y no una portada
var covErr:String = "";

function normRoot(r:String):String {
	if (r.length > 0 && r.charAt(r.length - 1) != "/") return r + "/";
	return r;
}

// busca un archivo sin importar mayusculas/minusculas (Android distingue "Icon.PNG" de "icon.png")
function findFile(root:String, rel:String):String {
	var dir:String = root;
	var name:String = rel;
	var i:Int = rel.lastIndexOf("/");
	if (i >= 0) { dir = root + rel.substr(0, i + 1); name = rel.substr(i + 1); }
	try {
		if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return null;
		var want:String = name.toLowerCase();
		for (e in FileSystem.readDirectory(dir)) {
			if (e.toLowerCase() == want) return dir + e;
		}
	} catch (ex:Dynamic) {}
	return null;
}

// icon_anim.txt:  frames=8  y  durations=80,80,80,200,80,40,40,40   (ms por cuadro)   o   fps=12
function readAnimInfo(path:String):Dynamic {
	var durs:Array<Float> = [];
	var frames:Int = 0;
	var fps:Float = 12;
	try {
		if (path != "") {
			var txt:String = File.getContent(path);
			for (ln in txt.split("\n")) {
				var l:String = trimS(ln);
				if (l.indexOf("durations=") == 0) {
					for (q in l.substr(10).split(",")) {
						var v:Float = Std.parseFloat(trimS(q));
						if (!Math.isNaN(v) && v > 0) durs.push(v);
					}
				} else if (l.indexOf("frames=") == 0) {
					var fi = Std.parseInt(trimS(l.substr(7)));
					if (fi != null) frames = fi;
				} else if (l.indexOf("fps=") == 0) {
					var fv:Float = Std.parseFloat(trimS(l.substr(4)));
					if (!Math.isNaN(fv) && fv > 0) fps = fv;
				}
			}
		}
	} catch (e:Dynamic) {}
	if (frames <= 0) frames = durs.length;
	if (frames <= 0) frames = 1;
	if (durs.length != frames) {
		durs = [];
		for (i in 0...frames) durs.push(1000 / fps);
	}
	var total:Float = 0;
	for (d in durs) total += d;
	return {frames: frames, durs: durs, total: total};
}

function itFrames(it:Dynamic):Int {
	var a:Dynamic = it.anim;
	if (a == null) return 1;
	return a.frames;
}

function readCover(path:String):BitmapData {
	var bd:BitmapData = null;
	// 1) leer los bytes del PNG y decodificarlos en memoria (funciona en Android)
	try {
		bd = BitmapData.fromBytes(File.getBytes(path));
	} catch (e:Dynamic) { covErr = "bytes: " + Std.string(e); bd = null; }
	// 2) por si acaso: cargar directo del archivo
	if (bd == null || bd.width < 1) {
		try { bd = BitmapData.fromFile(path); } catch (e:Dynamic) { covErr = covErr + " | file: " + Std.string(e); bd = null; }
	}
	if (bd != null && bd.width < 1) bd = null;
	return bd;
}

// busca un PNG con "logo" en el nombre dentro de las carpetas del mod (sin hojas de sprites con .xml).
// needTitle: solo acepta archivos que esten dentro de una carpeta "title"/"titlescreen" (ahi suele estar el logo del mod)
var LOGO_SKIP:Array<String> = ["songs", "music", "sounds", "videos", "shaders", "scripts", "characters", "stages", "notes", "fonts"];
function logoScore(low:String):Int {
	var nm:String = low.substr(0, low.length - 4);
	if (nm == "logo") return 0;
	if (nm.indexOf("disney") >= 0 || nm.indexOf("studio") >= 0 || nm.indexOf("company") >= 0 || nm.indexOf("sponsor") >= 0) return 5;
	if (nm.indexOf("logo") == 0) return 1;
	if (nm.indexOf("logobumpin") >= 0 || nm.indexOf("logo_bumpin") >= 0) return 1;
	return 3;
}

// el script de titulo/menu del mod sabe cual logo usa: se busca ahi el nombre (modpack.ini -> StateRedirects)
function scriptLogo(root:String):String {
	var scripts:Array<String> = [];
	try {
		var ini:String = findFile(root, "modpack.ini");
		if (ini != null) {
			var inRed:Bool = false;
			for (ln in File.getContent(ini).split("\n")) {
				var l:String = trimS(ln);
				if (l.charAt(0) == "[") { inRed = l.indexOf("[StateRedirects") == 0; continue; }
				if (!inRed || l == "" || l.charAt(0) == ";" || l.charAt(0) == "#") continue;
				var eq:Int = l.indexOf("=");
				if (eq < 0) continue;
				var key:String = trimS(l.substr(0, eq)).toLowerCase();
				var val:String = trimS(l.substr(eq + 1));
				var hs:Int = val.indexOf("#");
				if (hs > 0) val = trimS(val.substr(0, hs));
				val = StringTools.replace(StringTools.replace(val, String.fromCharCode(34), ""), String.fromCharCode(39), "");
				if (val == "" || val.indexOf(".") >= 0) continue;
				if (key == "titlestate" || key == "mainmenustate") scripts.push("data/states/" + val + ".hx");
			}
		}
		scripts.push("data/states/TitleState.hx");
		scripts.push("data/states/TitleMenu.hx");
		scripts.push("data/states/MainMenuState.hx");
		var sd:String = root + "data/states/";
		if (FileSystem.exists(sd) && FileSystem.isDirectory(sd)) {
			for (e in FileSystem.readDirectory(sd)) {
				var le:String = e.toLowerCase();
				if (le.indexOf("title") >= 0 && le.substr(le.length - 3) == ".hx" && scripts.indexOf("data/states/" + e) < 0) scripts.push("data/states/" + e);
			}
		}
	} catch (ex:Dynamic) {}
	var dq:String = String.fromCharCode(34);
	var sq:String = String.fromCharCode(39);
	var re:EReg = new EReg("[" + dq + sq + "]([^" + dq + sq + "\\n]*logo[^" + dq + sq + "\\n]*)[" + dq + sq + "]", "i");
	var seen:Array<String> = [];
	var si:Int = 0;
	while (si < scripts.length && si < 12) {
		var rel:String = scripts[si++];
		if (seen.indexOf(rel) >= 0) continue;
		seen.push(rel);
		try {
			var fp:String = findFile(root, rel);
			if (fp == null) continue;
			var txt:String = File.getContent(fp);
			try {
				var reM:EReg = new EReg("ModState\\(\\s*[" + dq + sq + "]([A-Za-z0-9_]+)[" + dq + sq + "]", "");
				var restM:String = txt;
				while (reM.match(restM)) {
					var nx:String = "data/states/" + reM.matched(1) + ".hx";
					restM = reM.matchedRight();
					if (seen.indexOf(nx) < 0 && scripts.indexOf(nx) < 0) scripts.push(nx);
				}
			} catch (exM:Dynamic) {}
			var best:String = null;
			var bestS:Int = 99;
			var rest:String = txt;
			while (re.match(rest)) {
				var ref:String = re.matched(1);
				rest = re.matchedRight();
				var lr:String = ref.toLowerCase();
				if (lr.indexOf("newgrounds") >= 0 || lr.indexOf("kickstarter") >= 0 || lr.indexOf(" ") >= 0 && lr.indexOf("/") < 0) continue;
				if (lr.substr(lr.length - 4) == ".png") ref = ref.substr(0, ref.length - 4);
				var pp:String = findFile(root, "images/" + ref + ".png");
				if (pp == null) continue;
				var sc:Int = logoScore(ref.substr(ref.lastIndexOf("/") + 1).toLowerCase() + ".png");
				if (sc < bestS) { bestS = sc; best = pp; }
			}
			if (best != null) return best;
		} catch (ex2:Dynamic) {}
	}
	return null;
}

function findLogoDeep(dir:String, depth:Int, needTitle:Bool, inT:Bool, maxDepth:Int):String {
	if (depth > maxDepth) return null;
	var bestF:String = null;
	var bestSc:Int = 99;
	var subs:Array<String> = [];
	var subsT:Array<Bool> = [];
	try {
		if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return null;
		var names:Array<String> = FileSystem.readDirectory(dir);
		for (e in names) {
			var low:String = e.toLowerCase();
			var full:String = dir + e;
			if (FileSystem.isDirectory(full)) { if (LOGO_SKIP.indexOf(low) < 0) { subs.push(full + "/"); subsT.push(inT || low.indexOf("title") >= 0); } continue; }
			if (needTitle && !inT) continue;
			if (low.indexOf("logo") < 0 || low.substr(low.length - 4) != ".png") continue;
			if (low.indexOf("newgrounds") >= 0 || low.indexOf("kickstarter") >= 0) continue;
			var xml:String = low.substr(0, low.length - 4);
			var hasSheet:Bool = false;
			for (o in names) { var ol:String = o.toLowerCase(); if (ol == xml + ".xml" || ol == xml + ".txt" || ol == xml + ".json") hasSheet = true; }
			if (hasSheet && !inT) continue; // en la carpeta Title se acepta el logo aunque tenga xml (se recorta el primer cuadro)
			var scr:Int = logoScore(low);
			if (scr < bestSc) { bestSc = scr; bestF = full; }
		}
		if (bestF != null) return bestF;
	} catch (ex:Dynamic) {}
	for (k in 0...subs.length) {
		var r:String = findLogoDeep(subs[k], depth + 1, needTitle, subsT[k], maxDepth);
		if (r != null) return r;
	}
	return null;
}

// si el logo es una hoja Sparrow (png + xml) se queda solo con su primer cuadro
function cropFirstFrame(bd:BitmapData, xmlPath:String):BitmapData {
	try {
		if (!FileSystem.exists(xmlPath)) return bd;
		var x:Xml = Xml.parse(File.getContent(xmlPath));
		for (n in x.firstElement().elements()) {
			if (n.nodeName != "SubTexture") continue;
			var fx:Int = Std.parseInt(n.get("x"));
			var fy:Int = Std.parseInt(n.get("y"));
			var fw:Int = Std.parseInt(n.get("width"));
			var fh:Int = Std.parseInt(n.get("height"));
			if (fw <= 0 || fh <= 0 || fx + fw > bd.width || fy + fh > bd.height) return bd;
			var out:BitmapData = new BitmapData(fw, fh, true, 0);
			out.copyPixels(bd, new Rectangle(fx, fy, fw, fh), new Point(0, 0));
			return out;
		}
	} catch (ex:Dynamic) {}
	return bd;
}

// busca la portada PNG del mod; devuelve null si no hay (entonces el mosaico muestra "?")
function loadCover(mod:String):BitmapData {
	if (Reflect.hasField(covers, mod)) {
		var cached:Dynamic = Reflect.field(covers, mod);
		if (cached != null) return cached;
	}
	var bd:BitmapData = null;
	var why:String = "";
	var roots:Array<String> = [normRoot(modsRoot())];
	try {
		var ab:String = normRoot(FileSystem.absolutePath(modsRoot()));
		if (roots.indexOf(ab) < 0) roots.push(ab);
	} catch (e:Dynamic) {}
	for (rt in roots) {
		var root:String = rt + mod + "/";
		if (!FileSystem.exists(root)) { why = "no existe la carpeta " + root; continue; }
		// icono animado (tira de cuadros en PNG)
		var ap:String = findFile(root, "icon_anim.png");
		if (ap != null) {
			covErr = "";
			var abd:BitmapData = readCover(ap);
			if (abd != null) {
				var tp:String = findFile(root, "icon_anim.txt");
				Reflect.setField(covAnim, mod, readAnimInfo(tp == null ? "" : tp));
				Reflect.setField(covKind, mod, true);
				bd = abd;
				break;
			}
		}
		for (f in COVER_FILES) {
			var fp:String = findFile(root, f);
			if (fp == null) continue;
			covErr = "";
			bd = readCover(fp);
			if (bd != null) {
				var nmf:String = fp.substr(fp.lastIndexOf("/") + 1).toLowerCase();
				Reflect.setField(covKind, mod, nmf.indexOf("icon") >= 0 || nmf == "pack.png" || nmf == "logo.png");
				break;
			}
			why = "no pude leer " + fp + " " + covErr;
		}
		if (bd == null) {
			var lp:String = scriptLogo(root);
			if (lp == null) lp = findLogoDeep(root + "images/", 0, true, false, 6);
			if (lp == null) lp = findLogoDeep(root, 0, true, false, 6);
			if (lp == null) lp = findLogoDeep(root + "images/", 0, false, false, 1);
			if (lp != null) {
				covErr = "";
				bd = readCover(lp);
				if (bd != null) { bd = cropFirstFrame(bd, lp.substr(0, lp.length - 4) + ".xml"); Reflect.setField(covKind, mod, true); }
			}
		}
		if (bd != null) break;
	}
	if (bd == null && why == "") why = "no hay " + COVER_FILES[0] + " ni icon.png en " + roots[0] + mod;
	if (bd != null) Reflect.setField(covers, mod, bd);
	Reflect.setField(covInfo, mod, why);
	return bd;
}

function modInfo(mod:Dynamic):Dynamic {
	var nm:String = mod == null ? "Juego base" : Std.string(mod);
	var ds:String = mod == null ? "Codename Engine sin ningun mod cargado." : "";
	if (mod != null) {
		try {
			var mf = Type.resolveClass("funkin.backend.assets.ModsFolder");
			var conf:Dynamic = Reflect.callMethod(mf, Reflect.field(mf, "getModConfig"), [mod]);
			if (conf != null && conf.exists("Common")) {
				var com:Dynamic = conf.get("Common");
				if (com.exists("NAME")) {
					var n:String = trimS(Std.string(com.get("NAME")));
					if (n != "" && n != "YOUR MOD NAME HERE") nm = n;
				}
				if (com.exists("DESCRIPTION")) {
					var d:String = trimS(Std.string(com.get("DESCRIPTION")));
					if (d != "" && d != "YOUR MOD DESCRIPTION HERE") ds = d;
				}
			}
		} catch (e:Dynamic) {}
	}
	if (ds.length > 150) ds = ds.substr(0, 147) + "...";
	return {name: nm, desc: ds};
}

function makeTf(text:String, size:Int, color:Int, bold:Bool, w:Float, center:Bool):TextField {
	var t = new TextField();
	var f = new TextFormat("_sans", size, color, bold);
	if (center) f.align = TextFormatAlign.CENTER;
	t.defaultTextFormat = f;
	t.text = text;
	t.width = w;
	t.height = size * 1.5;
	t.selectable = false;
	t.mouseEnabled = false;
	t.wordWrap = true;
	t.multiline = true;
	return t;
}

// zona tocable de una pestana (cubre las letras y un margen)
function tabRect(x:Float, y:Float, w:Float, cb:Dynamic) {
	var r = new Sprite();
	r.graphics.beginFill(0xFFFFFF, 0.004);
	r.graphics.drawRect(0, 0, w, 80 * pU);
	r.graphics.endFill();
	r.x = x;
	r.y = y;
	r.addEventListener(MouseEvent.MOUSE_DOWN, function(e) { e.stopPropagation(); dragging = false; cb(); });
	panel.addChild(r);
}

function fs(n:Float):Int {
	return Std.int(n * pU);
}

function drawTile(s:Sprite, it:Dynamic, T:Float, f:Int) {
	var g = s.graphics;
	g.clear();
	var r:Float = T * 0.14;
	g.beginFill(0x1B2233, 1);
	g.drawRoundRect(0, 0, T, T, r, r);
	g.endFill();
	var bd:BitmapData = it.bmp;
	if (bd != null && it.isIcon == true) {
		// icono: se ve completo, centrado, sin recortar (si es animado, dibuja el cuadro f)
		var nf:Int = itFrames(it);
		var fw:Float = bd.width / nf;
		var ik:Float = Math.min(T / fw, T / bd.height) * (it.mod != null ? 0.68 : 0.9);
		var iw:Float = fw * ik;
		var ih:Float = bd.height * ik;
		var tx:Float = (T - iw) / 2;
		var ty:Float = (T - ih) / 2;
		var im = new Matrix();
		im.scale(ik, ik);
		im.translate(tx - f * fw * ik, ty);
		g.beginBitmapFill(bd, im, false, true);
		g.drawRect(tx, ty, iw, ih);
		g.endFill();
	} else if (bd != null) {
		var k:Float = Math.max(T / bd.width, T / bd.height);
		var m = new Matrix();
		m.scale(k, k);
		m.translate((T - bd.width * k) / 2, (T - bd.height * k) / 2);
		g.beginBitmapFill(bd, m, false, true);
		g.drawRoundRect(0, 0, T, T, r, r);
		g.endFill();
	}
	if (it.isCur == true) {
		g.beginFill(0x3DDC84, 1);
		g.drawCircle(T - T * 0.12, T * 0.12, T * 0.07);
		g.endFill();
	}
}

function makeTile(it:Dynamic, T:Float):Dynamic {
	var s = new Sprite();
	s.mouseEnabled = false;
	s.mouseChildren = false;
	drawTile(s, it, T, 0);
	if (it.bmp == null) {
		var gs:Float = T * (it.glyph.length > 1 ? 0.36 : 0.5);
		var q = makeTf(it.glyph, Std.int(gs), it.glyph == "?" ? 0x8A93A8 : 0xC7D0E6, true, T, true);
		q.y = (T - gs * 1.3) / 2;
		s.addChild(q);
	}
	var ring = new Sprite();
	ring.mouseEnabled = false;
	ring.graphics.lineStyle(4, 0xFFFFFF, 1);
	ring.graphics.drawRoundRect(-2, -2, T + 4, T + 4, T * 0.16, T * 0.16);
	ring.alpha = 0;
	s.addChild(ring);
	return {it: it, s: s, ring: ring, x: 0.0, y: 0.0, sc: 1.0, tx: 0.0, ty: 0.0, ts: 1.0, first: true, app: 0.0, dl: 0};
}

function makeArrow(dir:Int):Sprite {
	var a = new Sprite();
	a.mouseEnabled = false;
	var h:Float = pT * 0.5;
	var w:Float = h * 0.55;
	var g = a.graphics;
	g.beginFill(0xFFFFFF, 0.9);
	if (dir > 0) { g.moveTo(0, 0); g.lineTo(w, h / 2); g.lineTo(0, h); }
	else { g.moveTo(w, 0); g.lineTo(0, h / 2); g.lineTo(w, h); }
	g.endFill();
	a.visible = false;
	return a;
}

function tileShown(i:Int):Bool {
	var d:Int = i - sel;
	if (d < 0) d = -d;
	return d <= VISIBLE_RIGHT;
}

var pXS:Float = 0;

// los mosaicos quedan escalonados a ambos lados del seleccionado, dentro de la mitad izquierda (el logo ocupa la derecha)
function layoutTargets() {
	var T:Float = pT;
	var N:Int = VISIBLE_RIGHT;
	var gap:Float = TILE_GAP * pU * 0.6;
	var selW:Float = T * SEL_SCALE;
	var cx:Float = pW / 2;
	var sideW:Float = 0;
	for (k in 1...N + 1) sideW += T * Math.max(0.4, 1 - 0.14 * k) + gap;
	var zoneW:Float = pW / 2 - selW / 2 - 30 * pU;
	var f:Float = 1;
	if (sideW > zoneW) f = Math.max(0.35, zoneW / sideW);
	pXS = cx - selW / 2;
	var selH:Float = T * SEL_SCALE;
	for (i in 0...tiles.length) {
		var t = tiles[i];
		var d:Int = i - sel;
		var k:Int = d < 0 ? -d : d;
		if (d == 0) { t.tx = pXS; t.ts = SEL_SCALE; t.ty = pY0; }
		else {
			var kk:Int = k > N + 1 ? N + 1 : k;
			var off:Float = 0;
			for (j in 1...kk) off += (T * Math.max(0.4, 1 - 0.14 * j) + gap) * f;
			var w:Float = T * Math.max(0.4, 1 - 0.14 * kk);
			t.ts = w / T;
			if (d > 0) t.tx = pXS + selW + gap * f + off;
			else t.tx = pXS - gap * f - off - w;
			t.ty = pY0 + (selH - w) / 2;
		}
		if (t.first) { t.x = t.tx; t.y = t.ty; t.sc = t.ts; t.first = false; }
	}
	// los mas cercanos al seleccionado se dibujan encima
	try {
		var order:Array<Int> = [];
		for (i in 0...tiles.length) { if (tileShown(i)) order.push(i); }
		order.sort(function(p:Int, q:Int):Int { return Std.int(Math.abs(q - sel) - Math.abs(p - sel)); });
		for (i in order) { if (tiles[i].s.parent == panel) panel.addChild(tiles[i].s); }
	} catch (ex:Dynamic) {}
	if (lblTf != null) { lblTf.x = pXS - 60 * pU; lblTf.width = selW + 120 * pU; }
}

function drawHeroIcon(it:Dynamic, f:Int) {
	if (heroIcon == null) return;
	var g = heroIcon.graphics;
	g.clear();
	var bd:BitmapData = it.bmp;
	if (bd == null || it.isIcon != true) return;
	var nf:Int = itFrames(it);
	var fw:Float = bd.width / nf;
	var small:Bool = it.mod != null;
	var bw:Float = pW * 0.3;
	var bh:Float = pV * 0.17;
	var hk:Float = Math.min(small ? 2.5 : 3, Math.min(bw / fw, bh / bd.height));
	var hw:Float = fw * hk;
	var hh:Float = bd.height * hk;
	var hx:Float = (pW - hw) / 2;
	var hy:Float = pOff + pV * 0.19 + (bh - hh) / 2;
	var hm = new Matrix();
	hm.scale(hk, hk);
	hm.translate(hx - f * fw * hk, hy);
	g.beginBitmapFill(bd, hm, false, true);
	g.drawRect(hx, hy, hw, hh);
	g.endFill();
}

function refreshHero() {
	var it = items[sel];
	var pHx:Float = pH + pExtra;
	ttlTf.text = it.info.name;
	subTf.text = it.sub;
	var dtxt:String = it.info.desc;
	var cv:Dynamic = it.cov;
	if (COVER_HINT && it.bmp == null && it.mod != null && cv != null) {
		dtxt = dtxt + "\n" + (DEBUG ? "[portada] " + Std.string(cv) : "Sin portada: pon icon.png o cover.png en la carpeta del mod");
	}
	dscTf.text = dtxt;
	lblTf.text = it.label;

	var g = heroBg.graphics;
	g.clear();
	var bd:BitmapData = it.bmp;
	if (bd != null && it.isIcon != true) {
		var k:Float = Math.max(pW / bd.width, pHx / bd.height);
		var m = new Matrix();
		m.scale(k, k);
		m.translate((pW - bd.width * k) / 2, (pHx - bd.height * k) / 2);
		g.beginBitmapFill(bd, m, false, true);
		g.drawRect(0, 0, pW, pHx);
		g.endFill();
	} else {
		g.beginFill(BG_TINTS[(sel + (gridKind == "mods" ? 0 : 2)) % BG_TINTS.length], 1);
		g.drawRect(0, 0, pW, pHx);
		g.endFill();
	}
	// oscurecer para que se lea el texto (mas fuerte abajo, como en PS5)
	g.beginFill(0x05080F, 0.55);
	g.drawRect(0, 0, pW, pHx);
	g.endFill();
	for (j in 0...10) {
		g.beginFill(0x05080F, 0.07);
		g.drawRect(0, pH * 0.35 + j * pH * 0.065, pW, pHx);
		g.endFill();
	}
	// franja oscura detras del carrusel
	g.beginFill(0x000000, 0.38);
	g.drawRect(0, pY0 - 26 * pU, pW, pT * SEL_SCALE + 92 * pU);
	g.endFill();
	g.beginFill(0x7FD6FF, 0.55);
	g.drawRect(0, pY0 - 26 * pU, pW, 3 * pU);
	g.endFill();
	drawHeroIcon(it, 0);
	animIdx = 0;
	animStart = Lib.getTimer();
	txtA = 0;
	ttlTf.alpha = 0;
	subTf.alpha = 0;
	dscTf.alpha = 0;
	heroA = 0;
	heroBg.alpha = 0;
	if (heroIcon != null) heroIcon.alpha = 0;
}

function onSel() {
	layoutTargets();
	refreshHero();
}

function pickMove(d:Int) {
	var n:Int = sel + d;
	if (n < 0) n = 0;
	if (n > items.length - 1) n = items.length - 1;
	if (n == sel) return;
	sel = n;
	onSel();
	sfx(0);
}

function pickAccept() {
	var it = items[sel];
	if (it.isCur == true && it.isSet != true) { closeSlide(); return; }
	if (it.act != null) { sfx(1); it.act(); }
}

function pickKey(e:Dynamic) {
	var k:Int = e.keyCode;
	if (searchPop != null) {
		if (k == 27 || k == 13) { closeSearchPop(); sfx(2); }
		return;
	}
	if (k == 37 || k == 38 || k == 33) pickMove(-1);          // flechas / RePag
	else if (k == 39 || k == 40 || k == 34) pickMove(1);      // flechas / AvPag
	else if (k == 36) pickMove(-9999);                        // Inicio
	else if (k == 35) pickMove(9999);                         // Fin
	else if (k == 13) pickAccept();
	else if (k == 27) closeSlide();
	// teclado fisico: escribir filtra por nombre, borrar quita letras
	else if (gridKind == "mods" && k >= 65 && k <= 90) { qStr = qStr + String.fromCharCode(k + 32); qPrefix = false; refilter(); sfx(0); }
	else if (gridKind == "mods" && k == 8 && qStr.length > 0) { qStr = qStr.substr(0, qStr.length - 1); qPrefix = false; refilter(); sfx(0); }
}

function tapAt(x:Float, y:Float) {
	if (searchPop != null) { popTap(x, y); return; }
	if (y < pY0 - 10 * pU) {
		if (tabDlTf != null && x >= tabDlTf.x - 10 && x <= tabDlTf.x + 190 * pU) { sfx(0); openGB(); return; }
		if (tabSetTf != null && x >= tabSetTf.x - 10 && x <= tabSetTf.x + 150 * pU) { if (gridKind != "settings") { sfx(0); openGrid("settings"); } return; }
		if (tabEdTf != null && x >= tabEdTf.x - 10 && x <= tabEdTf.x + 130 * pU) { if (gridKind != "editors") { sfx(0); openEditors(); } return; }
		if (tabModsTf != null && x >= tabModsTf.x - 10 && x <= tabModsTf.x + 110 * pU) { if (gridKind != "mods") { sfx(0); openList(); } return; }
		if (gridKind == "mods") {
			if (inRect(x, y, sortRect)) { cycleSort(); return; }
			if (inRect(x, y, searchRect)) {
				if (qStr != "") { qStr = ""; qPrefix = false; refilter(); sfx(0); }
				else openSearchPop();
				return;
			}
		}
		return;
	}
	if (arrR != null && arrR.visible && x >= arrR.x - 4 * pU && x <= arrR.x + arrR.width + 24 * pU && y >= arrR.y - 14 * pU && y <= arrR.y + arrR.height + 14 * pU) { pickMove(VISIBLE_RIGHT); return; }
	if (arrL != null && arrL.visible && x >= arrL.x - 24 * pU && x <= arrL.x + arrL.width + 4 * pU && y >= arrL.y - 14 * pU && y <= arrL.y + arrL.height + 14 * pU) { pickMove(-VISIBLE_RIGHT); return; }
	for (i in 0...tiles.length) {
		if (!tileShown(i)) continue;
		var t = tiles[i];
		var sz:Float = pT * t.sc;
		var hp:Float = 8 * pU;
		var hit:Bool = x >= t.x - hp && x <= t.x + sz + hp && y >= t.y - hp && y <= t.y + sz + hp;
		if (!hit) {
			// lo que se ve de verdad en pantalla (por si la posicion logica y la dibujada no coinciden)
			try {
				var bb = t.s.getBounds(panel);
				hit = x >= bb.x - hp && x <= bb.x + bb.width + hp && y >= bb.y - hp && y <= bb.y + bb.height + hp;
			} catch (ex:Dynamic) {}
		}
		if (hit) {
			if (i == sel) pickAccept();
			else { sel = i; onSel(); sfx(0); }
			return;
		}
	}
}

// rueda del mouse (PC): hacia arriba = anterior, hacia abajo = siguiente
function pickWheel(e:MouseEvent) {
	if (searchPop != null) return;
	if (e.delta > 0) pickMove(-1);
	else if (e.delta < 0) pickMove(1);
}

function pickDown(e:MouseEvent) { dragX = e.stageX; dragMoved = false; dragging = true; }
function pickDrag(e:MouseEvent) {
	if (!dragging || searchPop != null) return;
	var dx:Float = e.stageX - dragX;
	if (Math.abs(dx) > 60 * pU) { pickMove(dx < 0 ? 1 : -1); dragX = e.stageX; dragMoved = true; }
}
function pickUp(e:MouseEvent) {
	if (!dragging) return;
	dragging = false;
	if (dragMoved || panel == null) return;
	var p = panel.globalToLocal(new Point(e.stageX, e.stageY));
	tapAt(p.x, p.y);
}

function pickFrame(e:Event) {
	try pickFrameInner() catch (ex:Dynamic) {}
}

function pickFrameInner() {
	if (panel == null || !pickerOn) return;
	var T:Float = pT;
	pulseT += 0.09;
	for (i in 0...tiles.length) {
		var t = tiles[i];
		// entrada escalonada de los mosaicos
		if (t.dl > 0) t.dl--;
		else t.app += (1 - t.app) * 0.18;
		t.x += (t.tx - t.x) * 0.22;
		t.y += (t.ty - t.y) * 0.22;
		t.sc += (t.ts - t.sc) * 0.22;
		t.s.x = t.x + (1 - t.app) * 70 * pU;
		t.s.y = t.y;
		t.s.scaleX = t.sc;
		t.s.scaleY = t.sc;
		// el borde del mosaico seleccionado "respira"
		var ra:Float = i == sel ? 0.8 + 0.2 * Math.sin(pulseT) : 0;
		t.ring.alpha += (ra - t.ring.alpha) * 0.25;
		var a:Float = i == sel ? 1 : Math.max(0.3, 0.9 - 0.2 * (Math.abs(i - sel) - 1));
		if (t.x < -T || !tileShown(i)) a = 0;
		t.s.alpha = a * t.app;
	}
	if (arrR != null) arrR.visible = false;
	if (arrL != null) arrL.visible = false;
	// el texto entra deslizando cada vez que cambias de mod
	if (txtA < 1) {
		txtA = Math.min(1, txtA + 0.08);
		var te:Float = 1 - (1 - txtA) * (1 - txtA);
		ttlTf.alpha = te;
		subTf.alpha = te;
		dscTf.alpha = te;
		var dx:Float = (1 - te) * 36 * pU;
		ttlTf.x = pW * 0.12 + dx;
		subTf.x = pW * 0.12 + dx * 1.3;
		dscTf.x = pW * 0.12 + dx * 1.6;
	}
	if (heroA < 1) {
		heroA = Math.min(1, heroA + 0.07);
		heroBg.alpha = heroA;
		if (heroIcon != null) heroIcon.alpha = heroA;
	}
	// particulas de fondo
	for (pt in parts) {
		pt.y -= pt.vy;
		pt.ph += 0.02;
		pt.x += Math.sin(pt.ph) * 0.35 * pU;
		if (pt.y < -20) { pt.y = pH + 20; pt.x = Math.random() * pW; }
		pt.s.x = pt.x;
		pt.s.y = pt.y;
	}
	// icono animado del mod seleccionado
	var cur:Dynamic = items[sel];
	var nf:Int = itFrames(cur);
	if (nf > 1) {
		var el:Float = (Lib.getTimer() - animStart) % cur.anim.total;
		var idx:Int = 0;
		var acc:Float = 0;
		for (j in 0...nf) {
			acc += cur.anim.durs[j];
			if (el < acc) { idx = j; break; }
		}
		if (idx != animIdx) {
			animIdx = idx;
			drawTile(tiles[sel].s, cur, pT, idx);
			drawHeroIcon(cur, idx);
		}
	}
	if (SHOW_CLOCK && clkTf != null) {
		clkT++;
		if (clkT % 30 == 1) { try clkTf.text = Std.string(Date.now()).substr(11, 5) catch (ex:Dynamic) {} }
	}
}

function mkSwitch(mod:Dynamic):Dynamic {
	return function() { switchTo(mod); };
}
function mkEd(c:Dynamic, a:Dynamic):Dynamic {
	return function() { openEditor(c, a); };
}
function mkMi(n:String, a:Dynamic):Dynamic {
	return function() {
		try {
			closePanel();
			FlxG.switchState(Type.createInstance(Type.resolveClass("funkin.backend.scripting.ModState"), [n, a]));
		} catch (e:Dynamic) { say("editor: " + Std.string(e)); }
	};
}
function mkPicker():Dynamic {
	return function() { openPicker(); };
}

function edMeta(name:String):Dynamic {
	if (name == "Editor de charts") return {g: "CH", d: "Crea y edita los charts (notas) de tus canciones."};
	if (name == "Editor de personajes") return {g: "PJ", d: "Edita animaciones, offsets e iconos de personajes."};
	if (name == "Editor de stages") return {g: "ST", d: "Arma y modifica los escenarios."};
	if (name == "Editor de modcharts") return {g: "MC", d: "Edita los modcharts de las canciones."};
	if (name == "UI Debug") return {g: "UI", d: "Pantalla de pruebas de la interfaz del engine."};
	return {g: "ED", d: ""};
}

function edIconFile(name:String):String {
	if (name == "Editor de charts") return "chart";
	if (name == "Editor de personajes") return "character";
	if (name == "Editor de stages") return "stage";
	if (name == "Editor de modcharts") return "noteskin";
	if (name == "UI Debug") return "uiDebug";
	return "debugOptions";
}
function loadEdIcon(fn:String):BitmapData {
	if (Reflect.hasField(edIcons, fn)) return Reflect.field(edIcons, fn);
	var bd:BitmapData = null;
	try {
		var pth:String = Paths.image("editors/icons/" + fn);
		var cands:Array<String> = [pth, "assets/images/editors/icons/" + fn + ".png", "assets/images/editors/icons/" + fn + ".astc", "images/editors/icons/" + fn + ".png"];
		for (cp in cands) { if (Assets.exists(cp)) { pth = cp; break; } }
		var bytes:Dynamic = null;
		try { if (Assets.exists(pth)) bytes = Assets.getBytes(pth); } catch (ex2:Dynamic) { bytes = null; }
		if (bytes != null) {
			// copia propia (el bitmap del cache del engine queda vacio/negro al dibujarlo con beginBitmapFill)
			var ac:Dynamic = Type.resolveClass("funkin.backend.utils.AstcDecoder");
			if (ac != null && Reflect.callMethod(ac, Reflect.field(ac, "isAstc"), [bytes]) == true) {
				var img:Dynamic = Reflect.callMethod(ac, Reflect.field(ac, "toImage"), [bytes]);
				if (img != null) bd = BitmapData.fromImage(img);
			} else bd = BitmapData.fromBytes(bytes);
		}
		if (bd == null && Assets.exists(pth)) bd = Assets.getBitmapData(pth).clone();
	} catch (ex:Dynamic) { bd = null; }
	if (bd == null) trace("[Iconos] no pude cargar editors/icons/" + fn);
	Reflect.setField(edIcons, fn, bd);
	return bd;
}

function openList():Bool { return openGrid("mods"); }
function openEditors():Bool { return openGrid("editors"); }

function openGrid(kind:String):Bool {
	try { return openGridInner(kind); } catch (ex:Dynamic) {
		say("selector: " + Std.string(ex));
		closePanel();
		return false;
	}
}

function openGridInner(kind:String):Bool {
	var list:Array<Dynamic> = [];
	if (kind == "mods") {
		var mods:Array<Dynamic> = null;
		try {
			var mf = Type.resolveClass("funkin.backend.assets.ModsFolder");
			var f = Reflect.field(mf, "getModsList");
			if (f != null) mods = Reflect.callMethod(mf, f, []);
		} catch (e:Dynamic) { say("lista: " + Std.string(e)); }
		if (mods == null) return false;
		list.push({mod: null, bmp: null, info: modInfo(null), glyph: "CE", isCur: startMod == "", label: "Codename Engine", sub: startMod == "" ? "MOD ACTUAL" : "Volver al juego base", act: mkSwitch(null)});
		for (m in mods) {
			var nm:String = Std.string(m);
			var cur:Bool = nm == startMod;
			var bm:BitmapData = loadCover(nm);
			list.push({mod: nm, bmp: bm, anim: Reflect.field(covAnim, nm), isIcon: bm != null && Reflect.field(covKind, nm) == true, cov: bm == null ? Std.string(Reflect.field(covInfo, nm)) : "", info: modInfo(nm), glyph: "?", isCur: cur, label: nm, sub: cur ? "MOD ACTUAL" : "Carpeta: " + nm, act: mkSwitch(nm)});
		}
	} else if (kind == "settings") {
		for (sd in setDefs()) {
			var on:Bool = setGet(sd.key);
			list.push({mod: null, bmp: null, info: {name: sd.name, desc: sd.desc}, glyph: sd.glyph, isCur: on, isSet: true, label: "Ajuste", sub: on ? "ACTIVADO" : "DESACTIVADO", act: mkSetAct(sd.key)});
		}
	} else {
		if (Type.resolveClass("funkin.editors.EditorPicker") != null)
			var ebp:BitmapData = loadEdIcon("debugOptions");
			list.push({mod: null, bmp: ebp, isIcon: ebp != null, info: {name: "Selector de editores", desc: "El menu de editores original del engine."}, glyph: "EP", isCur: false, label: "Editor", sub: "Abrir", act: mkPicker()});
		for (ed in EDITORS) {
			var c = findClass(ed.cls);
			if (c == null) continue;
			var meta = edMeta(ed.name);
			var eb:BitmapData = loadEdIcon(edIconFile(ed.name));
			list.push({mod: null, bmp: eb, isIcon: eb != null, info: {name: ed.name, desc: meta.d}, glyph: meta.g, isCur: false, label: "Editor", sub: "Abrir editor", act: ed.mi != null ? mkMi(ed.mi, ed.miArgs) : mkEd(c, ed.args == null ? [] : ed.args)});
		}
		if (list.length == 0)
			list.push({mod: null, bmp: null, info: {name: "Sin editores", desc: "Tu version de Codename Engine no trae editores."}, glyph: "?", isCur: false, label: "Editor", sub: "", act: null});
	}

	var s0:Float = (pickerOn && panel != null) ? slide : 0;
	closePanel();
	slide = useTab ? s0 : 1;
	slideTarget = 1;
	gridKind = kind;
	baseItems = list;
	qStr = "";
	qPrefix = false;
	searchPop = null;
	if (kind == "mods") { loadPrefs(); markRecent(startMod == "" ? null : startMod); }
	applyView();
	panel = new Sprite();
	panel.name = NAME + "_panel";
	pickerOn = true;

	// cubrir TODA la pantalla (no solo el area del juego)
	calcScreen();
	pW = scrW;
	pH = scrH;
	pU = pH / 720;
	panel.x = scrX;
	panel.y = scrY;
	pOff = 0;
	pExtra = 0;
	pV = useTab ? pH * TAB_BAR_TOP : pH;
	tabLayout();
	panelPlace();

	// congela el menu de abajo para que tus toques no se cuelen en el
	try { prevActive = FlxG.state.active; FlxG.state.active = false; frozen = true; } catch (ex:Dynamic) {}

	panel.graphics.beginFill(PS5_BG, 1);
	panel.graphics.drawRect(0, 0, pW, pH + pExtra);
	panel.graphics.endFill();

	heroBg = new Sprite();
	heroBg.mouseEnabled = false;
	panel.addChild(heroBg);
	heroIcon = new Sprite();
	heroIcon.mouseEnabled = false;
	panel.addChild(heroIcon);
	fx = new Sprite();
	fx.mouseEnabled = false;
	panel.addChild(fx);
	parts = [];
	for (pi in 0...16) {
		var ps = new Sprite();
		ps.mouseEnabled = false;
		var pr:Float = (3 + Math.random() * 7) * pU;
		ps.graphics.beginFill(0xBFD2FF, 0.06 + Math.random() * 0.12);
		ps.graphics.drawCircle(0, 0, pr);
		ps.graphics.endFill();
		fx.addChild(ps);
		parts.push({s: ps, x: Math.random() * pW, y: Math.random() * pH, vy: (0.25 + Math.random() * 0.6) * pU, ph: Math.random() * 6.28});
	}

	sel = 0;
	if (kind == "mods") {
		for (i in 0...items.length) { if (items[i].isCur) sel = i; }
	}

	pT = TILE_SIZE > 0 ? TILE_SIZE * pU : pV * 0.17;
	pX0 = pW * 0.07;
	pY0 = pOff + pV * 0.64;

	// barra de arriba: "Mods" | "Editores" (la activa va en blanco y subrayada)
	var tabY:Float = pOff + pV * 0.11;
	var onMods:Bool = kind == "mods";
	tabModsTf = makeTf("Mods", fs(30), onMods ? 0xFFFFFF : 0x8A93A8, onMods, 140 * pU, false);
	tabModsTf.x = pX0;
	tabModsTf.y = tabY;
	panel.addChild(tabModsTf);
	var onEd:Bool = kind == "editors";
	var onSet:Bool = kind == "settings";
	tabEdTf = makeTf("Editores", fs(30), onEd ? 0xFFFFFF : 0x8A93A8, onEd, 200 * pU, false);
	tabEdTf.x = pX0 + 120 * pU;
	tabEdTf.y = tabY;
	panel.addChild(tabEdTf);
	tabSetTf = makeTf("Ajustes", fs(30), onSet ? 0xFFFFFF : 0x8A93A8, onSet, 170 * pU, false);
	tabSetTf.x = pX0 + 270 * pU;
	tabSetTf.y = tabY;
	panel.addChild(tabSetTf);
	tabDlTf = makeTf("Descargar", fs(30), 0x7FD6FF, false, 200 * pU, false);
	tabDlTf.x = pX0 + 410 * pU;
	tabDlTf.y = tabY;
	panel.addChild(tabDlTf);
	panel.graphics.beginFill(0xFFFFFF, 1);
	if (onMods) panel.graphics.drawRect(pX0 + 2, tabY + 44 * pU, 76 * pU, 4 * pU);
	else if (onEd) panel.graphics.drawRect(pX0 + 120 * pU + 2, tabY + 44 * pU, 110 * pU, 4 * pU);
	else panel.graphics.drawRect(pX0 + 270 * pU + 2, tabY + 44 * pU, 100 * pU, 4 * pU);
	panel.graphics.endFill();
	tabRect(pX0 - 20 * pU, tabY - 20 * pU, 130 * pU, function() { if (gridKind != "mods") { sfx(0); openList(); } });
	tabRect(pX0 + 110 * pU, tabY - 20 * pU, 150 * pU, function() { if (gridKind != "editors") { sfx(0); openEditors(); } });
	tabRect(pX0 + 260 * pU, tabY - 20 * pU, 140 * pU, function() { if (gridKind != "settings") { sfx(0); openGrid("settings"); } });
	tabRect(pX0 + 400 * pU, tabY - 20 * pU, 210 * pU, function() { sfx(0); openGB(); });
	if (SHOW_CLOCK) {
		clkTf = makeTf("", fs(30), 0xFFFFFF, false, 130 * pU, false);
		clkTf.x = pW - pW * 0.06 - 90 * pU;
		clkTf.y = tabY;
		panel.addChild(clkTf);
	}

	// orden y busqueda (solo en la pestana de mods)
	sortTf = null;
	searchTf = null;
	sortRect = null;
	searchRect = null;
	if (onMods) {
		var cw1:Float = 160 * pU;
		var cw2:Float = 190 * pU;
		var chh:Float = 44 * pU;
		var cxr:Float = pW - pW * 0.06 - 90 * pU;
		var x2:Float = cxr - 24 * pU - cw2;
		var x1:Float = x2 - 12 * pU - cw1;
		var cy:Float = tabY - 4 * pU;
		var c1 = makeChip(cw1, chh);
		sortChip = c1.s;
		sortTf = c1.tf;
		sortChip.x = x1;
		sortChip.y = cy;
		panel.addChild(sortChip);
		var c2 = makeChip(cw2, chh);
		searchChip = c2.s;
		searchTf = c2.tf;
		searchChip.x = x2;
		searchChip.y = cy;
		panel.addChild(searchChip);
		sortRect = [x1, cy, cw1, chh];
		searchRect = [x2, cy, cw2, chh];
	}
	updateChips();

	// mosaicos
	tileBox = new Sprite();
	tileBox.mouseEnabled = false;
	panel.addChild(tileBox);
	arrR = makeArrow(1);
	arrL = makeArrow(-1);
	panel.addChild(arrR);
	panel.addChild(arrL);
	tiles = [];

	lblTf = makeTf("", fs(22), 0xDDE3F2, false, pT * SEL_SCALE + 120 * pU, true);
	lblTf.x = pX0;
	lblTf.y = pY0 + pT * SEL_SCALE + 10 * pU;
	panel.addChild(lblTf);

	ttlTf = makeTf("", fs(44), 0xFFFFFF, true, pW * 0.76, true);
	ttlTf.x = pW * 0.12;
	ttlTf.y = (pOff + pV * 0.37);
	panel.addChild(ttlTf);
	subTf = makeTf("", fs(22), 0x7FD6FF, false, pW * 0.76, true);
	subTf.x = pW * 0.12;
	subTf.y = (pOff + pV * 0.37) + 62 * pU;
	panel.addChild(subTf);
	dscTf = makeTf("", fs(21), 0xC9D2E8, false, pW * 0.76, true);
	dscTf.height = 70 * pU;
	dscTf.x = pW * 0.12;
	dscTf.y = (pOff + pV * 0.37) + 94 * pU;
	panel.addChild(dscTf);

	// ayuda
	var hw:Float = Math.min(pW * 0.7, 760 * pU);
	var hint = makeTf("Toca para abrir   |   desliza para mover   |   toca la pestana para cerrar", fs(16), 0x7C88A6, false, hw, true);
	hint.x = (pW - hw) / 2;
	hint.y = pV - 30 * pU;
	panel.addChild(hint);

	rebuildTiles();
	heroA = 1;
	heroBg.alpha = 1;
	heroIcon.alpha = 1;

	panel.addEventListener(MouseEvent.MOUSE_DOWN, pickDown);
	panel.addEventListener(MouseEvent.MOUSE_MOVE, pickDrag);
	panel.addEventListener(MouseEvent.MOUSE_UP, pickUp);
	panel.addEventListener(MouseEvent.MOUSE_WHEEL, pickWheel);
	panel.addEventListener(Event.ENTER_FRAME, pickFrame);
	FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, pickKey);
	FlxG.game.addChild(panel);
	return true;
}

// ---------- EDITORES ----------
// Cada editor lista varias clases posibles (cambian entre versiones del engine): se usa la primera que exista.
// Solo se muestran los editores que tu version de Codename Engine realmente tiene.
var EDITORS:Array<Dynamic> = [
	{name: "Editor de charts",     cls: ["funkin.editors.charter.CharterSelection"]},
	{name: "Editor de personajes", cls: ["funkin.editors.character.CharacterSelection"]},
	{name: "Editor de stages",     cls: ["funkin.editors.stage.StageSelection"]},
	{name: "Editor de modcharts",  cls: ["funkin.editors.modchart.ModchartSelection", "funkin.editors.ModchartEditor"]},
	{name: "UI Debug",             cls: ["funkin.editors.ui.UIDebugState"]}
];

function findClass(names:Array<String>):Dynamic {
	for (n in names) {
		var c = null;
		try c = Type.resolveClass(n) catch (ex:Dynamic) {}
		if (c != null) return c;
	}
	return null;
}

function openEditor(c:Dynamic, args:Array<Dynamic>) {
	try {
		closePanel();
		FlxG.switchState(Type.createInstance(c, args));
	} catch (e:Dynamic) { say("editor: " + Std.string(e)); }
}

// selector de editores del propio engine (el que sale con la tecla 7 en el menu principal)
function openPicker():Bool {
	try {
		var c = Type.resolveClass("funkin.editors.EditorPicker");
		if (c == null) return false;
		closePanel();
		var st = FlxG.state;
		st.persistentUpdate = false;
		st.persistentDraw = true;
		st.openSubState(Type.createInstance(c, []));
		return true;
	} catch (e:Dynamic) { say("picker: " + Std.string(e)); return false; }
}

function pressed() {
	if (cooldown > 0) return;
	cooldown = 0.35;
	if (MODE == "list") {
		if (panel != null && pickerOn) {
			if (slideTarget > 0.5) closeSlide(); else slideTarget = 1;
			return;
		}
		if (openList()) { sfx(1); return; }
		if (openSelector()) return;
		sendTab();
	} else if (MODE == "direct") {
		if (exitDirect()) return;
		if (openSelector()) return;
		sendTab();
	} else if (MODE == "selector") {
		if (openSelector()) return;
		sendTab();
	} else {
		sendTab();
	}
}

function onFrame(e:Event) {
	try onFrameInner() catch (ex:Dynamic) {}
}

var redirected:Bool = false;
function charEditorRedirect() {
	var cn:String = "";
	try cn = Std.string(Type.getClassName(Type.getClass(FlxG.state))) catch (ex:Dynamic) {}
	if (cn != "funkin.editors.character.CharacterEditor") { redirected = false; return; }
	if (redirected) return;
	redirected = true;
	var nm:String = "";
	try {
		var v:Dynamic = Reflect.field(Type.resolveClass("funkin.editors.character.CharacterEditor"), "__character");
		if (v != null) nm = Std.string(v);
	} catch (ex:Dynamic) {}
	if (nm == "") return;
	try { FlxG.switchState(Type.createInstance(Type.resolveClass("funkin.backend.scripting.ModState"), ["MiCharacterEditor", {character: nm}])); } catch (ex:Dynamic) { redirected = false; }
}

var stageRedirected:Bool = false;
function stageEditorRedirect() {
	var cn:String = "";
	try cn = Std.string(Type.getClassName(Type.getClass(FlxG.state))) catch (ex:Dynamic) {}
	if (cn != "funkin.editors.stage.StageEditor") { stageRedirected = false; return; }
	if (stageRedirected) return;
	stageRedirected = true;
	var nm:String = "";
	try {
		var v:Dynamic = Reflect.field(Type.resolveClass("funkin.editors.stage.StageEditor"), "__stage");
		if (v != null) nm = Std.string(v);
	} catch (ex:Dynamic) {}
	try { FlxG.switchState(Type.createInstance(Type.resolveClass("funkin.backend.scripting.ModState"), ["MiStageEditor", {stage: nm}])); } catch (ex:Dynamic) { stageRedirected = false; }
}

var wuList:Array<String> = null;
var wuIdx:Int = 0;
var wuFrame:Int = 0;
function warmUp() {
	if (pickerOn) return;
	wuFrame++;
	if (wuFrame < 240 || wuFrame % 20 != 0) return; // tras ~4 s de arrancar, un mod cada ~1/3 s
	try {
		if (wuList == null) {
			wuList = [];
			var mf = Type.resolveClass("funkin.backend.assets.ModsFolder");
			var f = Reflect.field(mf, "getModsList");
			var ml:Array<Dynamic> = f == null ? null : Reflect.callMethod(mf, f, []);
			if (ml != null) for (m in ml) wuList.push(Std.string(m));
		}
		if (wuIdx >= wuList.length) return;
		var nm:String = wuList[wuIdx++];
		loadCover(nm);
		modInfo(nm);
	} catch (ex:Dynamic) { wuIdx = 99999; }
}

function onFrameInner() {
	warmUp();
	perfTick();
	charEditorRedirect();
	stageEditorRedirect();
	if (btn == null) return;
	if (cooldown > 0) cooldown -= 1 / 60;
	// el nombre del mod puede tardar en fijarse al arrancar: se re-sincroniza los primeros 3 segundos
	age++;
	if (age < 180) startMod = currentMod();
	// si cambiaste de mod de verdad (varios segundos seguidos), este boton ya no corresponde: quitarlo
	if (currentMod() != startMod) changedFrames++; else changedFrames = 0;
	if (changedFrames > 120) {
		try { FlxG.game.removeEventListener(Event.ENTER_FRAME, onFrame); } catch (ex:Dynamic) {}
		try { if (btn.parent != null) btn.parent.removeChild(btn); } catch (ex:Dynamic) {}
		closePanel();
		try { padReleaseAll(); } catch (ex:Dynamic) {}
		try { FlxG.stage.removeEventListener(MouseEvent.MOUSE_DOWN, touchAny); } catch (ex:Dynamic) {}
		try { FlxG.stage.removeEventListener(TouchEvent.TOUCH_BEGIN, touchAny); } catch (ex:Dynamic) {}
		try { FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, touchAny); } catch (ex:Dynamic) {}
		try { FlxG.stage.removeEventListener(MouseEvent.MOUSE_MOVE, touchAny); } catch (ex:Dynamic) {}
		try { FlxG.stage.removeEventListener(MouseEvent.MOUSE_UP, padStageUp); } catch (ex:Dynamic) {}
		try { FlxG.stage.removeEventListener(TouchEvent.TOUCH_END, padTouchEnd); } catch (ex:Dynamic) {}
		try { if (pad != null && pad.parent != null) pad.parent.removeChild(pad); } catch (ex:Dynamic) {}
		pad = null;
		btn = null;
		return;
	}
	// mantenerlo arriba de todo (el punto va siempre hasta arriba, el boton justo debajo)
	try {
		var n:Int = FlxG.game.numChildren;
		if (n > 2 && FlxG.game.getChildIndex(btn) < n - 3) FlxG.game.addChild(btn);
	} catch (ex:Dynamic) {}
	var showBase:Bool = true;
	if (HIDE_IN_SONG) {
		var cn:String = "";
		try cn = Std.string(Type.getClassName(Type.getClass(FlxG.state))) catch (ex:Dynamic) {}
		var show:Bool = cn.indexOf("PlayState") < 0 || pauseActive();
		for (h in HIDE_IN_STATES) { if (cn.indexOf(h) >= 0 && cn.indexOf("Selection") < 0) show = false; }
		// en Mi Stage Editor el boton taparia la barra de arriba
		try {
			var ms = Type.resolveClass("funkin.backend.scripting.ModState");
			if (ms != null && Std.isOfType(FlxG.state, ms) && (Reflect.getProperty(ms, "lastName") == "MiStageEditor" || Reflect.getProperty(ms, "lastName") == "MiStageEditor2" || Reflect.getProperty(ms, "lastName") == "MiCharacterEditor" || Reflect.getProperty(ms, "lastName") == "GBBrowser")) show = false;
		} catch (ex:Dynamic) {}
		showBase = show;
	}
	var tabShow:Bool = showBase && (!TAB_ONLY_MENU || tabStateAllowed());
	btn.visible = tabShow;
	if (!tabShow) closePanel();
	var tr:Bool = false;
	if (HIDE_IN_TRANSITION && transActive()) { transFrames++; tr = transFrames < 150; } else transFrames = 0; // si una "transicion" dura mas de ~2.5 s se ignora (quedo pegada)
	if (tr) { btn.visible = false; closePanel(); }
	if (BACK_TOP) moveBack();
	if (!useTab && age < 240 && age % 20 == 0) { try setupTab() catch (ex:Dynamic) {} }
	// vigilante: si el selector quedo a medias (sin panel, congelado, etc.) se deja todo limpio para poder abrirlo de nuevo
	if (panel != null && panel.parent == null) closePanel();
	if (panel == null && (frozen || pickerOn || slide != 0 || slideTarget != 0)) closePanel();
	fpsApply();
	fpsClean();
	slideTick();
	tabLayout();
	panelPlace();
	var pm:Bool = pauseActive();
	// en el pause (dentro de una cancion) los botones SI salen, pero solo arriba, abajo y A
	var padHere:Bool = showBase && !stateIn(PAD_HIDE_IN);
// si el usuario eligio los botones en Ajustes: salen en todas las pantallas, menos dentro de una cancion
if (padExplicit && padUser) {
	var pcn:String = "";
	try pcn = Std.string(Type.getClassName(Type.getClass(FlxG.state))) catch (ex:Dynamic) {}
	padHere = pcn.indexOf("PlayState") < 0;
}
	if (PAD_DEBUG) {
		var dcn:String = "";
		try dcn = Std.string(Type.getClassName(Type.getClass(FlxG.state))) catch (ex:Dynamic) {}
		dbgInfo = dcn + " | base=" + showBase + " tr=" + tr + " pm=" + pm + " pick=" + pickerOn + " tab=" + tabShow;
		dbgShow();
	}
	var padWant:Bool = tr ? false : ((padHere && padStateOk()) || pm);
	try padDiag = "want=" + padWant + " here=" + padHere + " ok=" + padStateOk() + " base=" + showBase + " tr=" + tr + " pm=" + pm + " expl=" + padExplicit + "/" + padUser + " pad=" + (pad != null) + " vis=" + (pad != null && pad.visible) catch (ex:Dynamic) { padDiag = "err " + Std.string(ex); }
	padFrame(padWant, pm);
}

// ---------- FPS LIMPIO ----------
function fpsClean() {
	if (!FPS_CLEAN) return;
	var fr:Dynamic = Type.resolveClass("funkin.backend.system.framerate.Framerate");
	if (fr == null) return;
	try {
		var dm:Dynamic = Reflect.field(fr, "debugMode");
		if (dm != null && dm > 1) Reflect.setField(fr, "debugMode", 1);
	} catch (ex:Dynamic) {}
	var inst:Dynamic = null;
	try inst = Reflect.field(fr, "instance") catch (ex:Dynamic) {}
	if (inst == null) return;
	try { if (inst.bgSprite != null) inst.bgSprite.visible = false; } catch (ex:Dynamic) {}
	try { var mc:Dynamic = Reflect.field(fr, "memoryCounter"); if (mc != null) mc.visible = FPS_SHOW_MEMORY; } catch (ex:Dynamic) {}
	try { var bc:Dynamic = Reflect.field(fr, "codenameBuildField"); if (bc != null) bc.visible = FPS_SHOW_BUILD; } catch (ex:Dynamic) {}
}

// ---------- PESTANA mods.png / mods2.png + DESLIZE DEL SELECTOR ----------
var useTab:Bool = false;
var tabSrcA:BitmapData = null;   // mods.png (cerrado)
var tabSrcB:BitmapData = null;   // mods2.png (bajando / abierto)
var tabA:Sprite = null;
var tabB:Sprite = null;
var hitSpr:Sprite = null;
var tabSig:String = "";
var hitMode:String = "";
var slide:Float = 0;        // 0 = selector arriba (cerrado), 1 = abajo (abierto)
var slideTarget:Float = 0;
var tabAlpha:Float = 1;
var pOff:Float = 0;
var pExtra:Float = 0;
var pV:Float = 720;

function loadTabImage(name:String):BitmapData {
	var roots:Array<String> = [normRoot(modsRoot())];
	try {
		var ab:String = normRoot(FileSystem.absolutePath(modsRoot()));
		if (roots.indexOf(ab) < 0) roots.push(ab);
	} catch (e:Dynamic) {}
	if (startMod != "") {
		for (rt in roots) {
			var root:String = rt + startMod + "/";
			for (f in ["images/" + name, name]) {
				var fp:String = findFile(root, f);
				if (fp != null) {
					covErr = "";
					var bd:BitmapData = readCover(fp);
					if (bd != null) return bd;
				}
			}
		}
	}
	// respaldo: el sistema de assets del engine (imagenes del mod actual)
	try {
		var pth:String = Paths.image(name.substr(0, name.length - 4));
		if (Assets.exists(pth)) return Assets.getBitmapData(pth);
	} catch (e:Dynamic) {}
	return null;
}

// imagen a pantalla completa: se estira de lado a lado y de arriba a abajo
function makeTabSet(bd:BitmapData):Sprite {
	var s = new Sprite();
	s.mouseEnabled = false;
	s.mouseChildren = false;
	var m = new Bitmap(bd);
	m.smoothing = true;
	m.scaleX = scrW / bd.width;
	m.scaleY = scrH / bd.height;
	s.addChild(m);
	return s;
}

function tabBuild() {
	try { if (tabA != null && tabA.parent == btn) btn.removeChild(tabA); } catch (ex:Dynamic) {}
	try { if (tabB != null && tabB.parent == btn) btn.removeChild(tabB); } catch (ex:Dynamic) {}
	tabA = makeTabSet(tabSrcA);
	tabB = makeTabSet(tabSrcB);
	btn.addChildAt(tabA, 0);
	btn.addChildAt(tabB, 0);
}

// zona tocable (transparente): solo la pestana, no toda la imagen, para no tapar los demas botones
function redrawHit(open:Bool) {
	var r:Array<Float> = open ? TAB_HIT_OPEN : TAB_HIT_CLOSED;
	var g = hitSpr.graphics;
	g.clear();
	g.beginFill(0xFFFFFF, 0.004);
	g.drawRect(r[0] * scrW, r[1] * scrH, (r[2] - r[0]) * scrW, (r[3] - r[1]) * scrH);
	g.endFill();
}

// convierte el boton de texto en la pestana con tus imagenes (si encuentra mods.png)
function setupTab() {
	if (useTab || btn == null) return;
	var a:BitmapData = loadTabImage(TAB_IMAGE);
	if (a == null) return;
	var b:BitmapData = loadTabImage(TAB_IMAGE_OPEN);
	if (b == null) b = a;
	tabSrcA = a;
	tabSrcB = b;
	btn.graphics.clear();
	try { if (lbl != null && lbl.parent == btn) btn.removeChild(lbl); } catch (ex:Dynamic) {}
	hitSpr = new Sprite();
	btn.addChild(hitSpr);
	tabSig = "";
	hitMode = "";
	useTab = true;
	// cualquier toque, tecla o movimiento del mouse vuelve a mostrar la pestana
	lastTouchMs = Lib.getTimer();
	tabAlpha = 1;
	try {
		FlxG.stage.addEventListener(MouseEvent.MOUSE_DOWN, touchAny);
		FlxG.stage.addEventListener(TouchEvent.TOUCH_BEGIN, touchAny);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, touchAny);
		FlxG.stage.addEventListener(MouseEvent.MOUSE_MOVE, touchAny);
	} catch (ex:Dynamic) {}
	tabLayout();
}

function slideE():Float {
	// easeOutBack suave: baja con un pequeno rebote
	var t:Float = slide - 1;
	return 1 + 1.9 * t * t * t + 0.9 * t * t;
}

// cerrado: mods.png arriba. En cuanto empieza a bajar: mods2.png pegada al borde de abajo del selector
function tabLayout() {
	if (!useTab || btn == null || tabSrcA == null) return;
	calcScreen();
	var sg:String = Math.round(scrW) + "x" + Math.round(scrH);
	if (sg != tabSig) { tabSig = sg; tabBuild(); hitMode = ""; }
	var open:Bool = panel != null && pickerOn;
	tabA.visible = !open;
	tabB.visible = open;
	// mods.png transparente si no se toca (la zona tocable sigue activa)
	var wantA:Float = 1;
	if (TAB_AUTOHIDE && !open && (Lib.getTimer() - lastTouchMs) > TAB_IDLE_SECONDS * 1000) wantA = TAB_IDLE_ALPHA;
	tabAlpha += (wantA - tabAlpha) * TAB_FADE_SPEED;
	if (Math.abs(wantA - tabAlpha) < 0.01) tabAlpha = wantA;
	tabA.alpha = tabAlpha;
	btn.x = scrX;
	btn.y = open ? scrY - scrH * (1 - slideE()) : scrY;
	var hm:String = open ? "o" : "c";
	if (hm != hitMode) { hitMode = hm; redrawHit(open); }
}

// el selector baja pegado a la imagen
function panelPlace() {
	if (panel == null || !pickerOn) return;
	panel.x = scrX;
	if (useTab) panel.y = btn.y;
	else panel.y = scrY;
}

function slideTick() {
	if (panel == null || !pickerOn) return;
	if (!useTab) { slide = 1; return; }
	slide += (slideTarget - slide) * 0.2;
	if (Math.abs(slideTarget - slide) < 0.004) slide = slideTarget;
	if (slide <= 0 && slideTarget <= 0) closePanel();
}

// cerrar con animacion (sube junto con la imagen)
function closeSlide() {
	if (panel == null) return;
	if (slideTarget > 0.5) sfx(2);
	if (useTab) slideTarget = 0;
	else closePanel();
}

// el boton solo sale en el menu de inicio
// true si la pantalla actual coincide con alguno de los nombres de la lista
function stateIn(list:Array<String>):Bool {
	var cn:String = "";
	try cn = Std.string(Type.getClassName(Type.getClass(FlxG.state))) catch (ex:Dynamic) {}
	for (h in list) { if (cn.indexOf(h) >= 0) return true; }
	try {
		var ms = Type.resolveClass("funkin.backend.scripting.ModState");
		if (ms != null && Std.isOfType(FlxG.state, ms)) {
			var ln:String = Std.string(Reflect.getProperty(ms, "lastName"));
			for (h in list) { if (ln.indexOf(h) >= 0) return true; }
		}
	} catch (ex:Dynamic) {}
	return false;
}

function tabStateAllowed():Bool {
	return stateIn(TAB_ONLY_IN);
}

// ---------- SONIDOS Y VIBRACION ----------
// 0 = mover, 1 = confirmar, 2 = cancelar
function hapOnly(kind:Int) {
	if (!HAPTICS_ON) return;
	try {
		var hp = Type.resolveClass("funkin.mobile.Haptics");
		if (hp != null) Reflect.callMethod(hp, Reflect.field(hp, kind == 1 ? "confirm" : (kind == 2 ? "light" : "select")), []);
	} catch (ex:Dynamic) {}
}

function sfx(kind:Int) {
	var now:Int = Lib.getTimer();
	if (kind == 0 && now - lastSfxMs < 40) return;
	lastSfxMs = now;
	if (SOUNDS_ON) {
		try {
			var nm:String = kind == 1 ? "menu/confirm" : (kind == 2 ? "menu/cancel" : "menu/scroll");
			FlxG.sound.play(Paths.sound(nm), SFX_VOLUME);
		} catch (ex:Dynamic) {}
	}
	hapOnly(kind);
}

// ---------- ORDEN Y BUSQUEDA ----------
function recentMap():Dynamic {
	try {
		var d:Dynamic = FlxG.save.data;
		var r:Dynamic = Reflect.field(d, "vxRecent");
		if (r == null) { r = {}; Reflect.setField(d, "vxRecent", r); }
		return r;
	} catch (ex:Dynamic) {}
	return recentMemo;
}

function markRecent(mod:Dynamic) {
	if (mod == null) return;
	try {
		Reflect.setField(recentMap(), Std.string(mod), Date.now().getTime());
		FlxG.save.flush();
	} catch (ex:Dynamic) {}
}

function loadPrefs() {
	if (prefsLoaded) return;
	prefsLoaded = true;
	sortMode = SORT_DEFAULT;
	try {
		var v:Dynamic = Reflect.field(FlxG.save.data, "vxSort");
		if (v != null) sortMode = Std.string(v);
	} catch (ex:Dynamic) {}
}

function savePrefs() {
	try {
		Reflect.setField(FlxG.save.data, "vxSort", sortMode);
		FlxG.save.flush();
	} catch (ex:Dynamic) {}
}

function sortLabel():String {
	return "Orden: " + (sortMode == "az" ? "A-Z" : (sortMode == "recent" ? "Recientes" : "Original"));
}

function searchLabel():String {
	return qStr == "" ? "Buscar" : "Filtro: " + qStr + "  (x)";
}

function updateChips() {
	if (sortTf != null) sortTf.text = sortLabel();
	if (searchTf != null) searchTf.text = searchLabel();
}

// arma la lista visible: el juego base va primero; el resto se filtra y se ordena
function applyView() {
	if (gridKind != "mods") { items = baseItems; return; }
	var head:Array<Dynamic> = [];
	var rest:Array<Dynamic> = [];
	for (it in baseItems) {
		if (it.mod == null) head.push(it);
		else rest.push(it);
	}
	var q:String = qStr.toLowerCase();
	if (q != "") {
		var fl:Array<Dynamic> = [];
		for (it in rest) {
			var nm:String = it.info.name.toLowerCase();
			var lb:String = it.label.toLowerCase();
			var ok:Bool = false;
			if (q == "#") {
				var c0:Int = lb.length > 0 ? lb.charCodeAt(0) : 0;
				ok = !(c0 >= 97 && c0 <= 122);
			} else if (qPrefix) ok = nm.indexOf(q) == 0 || lb.indexOf(q) == 0;
			else ok = nm.indexOf(q) >= 0 || lb.indexOf(q) >= 0;
			if (ok) fl.push(it);
		}
		rest = fl;
	}
	if (sortMode == "az") {
		rest.sort(function(a, b) {
			var x:String = a.info.name.toLowerCase();
			var y:String = b.info.name.toLowerCase();
			return x < y ? -1 : (x > y ? 1 : 0);
		});
	} else if (sortMode == "recent") {
		var rm:Dynamic = recentMap();
		rest.sort(function(a, b) {
			var ta:Float = Reflect.hasField(rm, a.label) ? Reflect.field(rm, a.label) : 0;
			var tb:Float = Reflect.hasField(rm, b.label) ? Reflect.field(rm, b.label) : 0;
			if (ta != tb) return tb > ta ? 1 : -1;
			var x:String = a.info.name.toLowerCase();
			var y:String = b.info.name.toLowerCase();
			return x < y ? -1 : (x > y ? 1 : 0);
		});
	}
	var out:Array<Dynamic> = (q == "" ? head : []).concat(rest);
	if (out.length == 0)
		out.push({mod: null, bmp: null, info: {name: "Sin resultados", desc: "Ningun mod coincide con tu busqueda."}, glyph: "?", isCur: false, label: "Buscar", sub: "", act: null});
	items = out;
}

function rebuildTiles() {
	if (tileBox == null) return;
	while (tileBox.numChildren > 0) tileBox.removeChildAt(0);
	tiles = [];
	for (i in 0...items.length) {
		var t = makeTile(items[i], pT);
		tileBox.addChild(t.s);
		t.dl = i < 10 ? i * 3 : 30;
		tiles.push(t);
	}
	sel = 0;
	if (gridKind == "mods") { for (i in 0...items.length) { if (items[i].isCur == true) sel = i; } }
	layoutTargets();
	refreshHero();
}

function refilter() {
	applyView();
	rebuildTiles();
	updateChips();
}

function cycleSort() {
	sortMode = sortMode == "az" ? "recent" : (sortMode == "recent" ? "orig" : "az");
	savePrefs();
	sfx(0);
	refilter();
}

function makeChip(w:Float, h:Float):Dynamic {
	var s = new Sprite();
	s.mouseEnabled = false;
	s.mouseChildren = false;
	s.graphics.beginFill(0xFFFFFF, 0.12);
	s.graphics.drawRoundRect(0, 0, w, h, h, h);
	s.graphics.endFill();
	var tf = makeTf("", fs(22), 0xDDE6FA, false, w, true);
	tf.wordWrap = false;
	tf.y = (h - fs(22) * 1.3) / 2;
	s.addChild(tf);
	return {s: s, tf: tf};
}

function inRect(x:Float, y:Float, r:Array<Float>):Bool {
	if (r == null) return false;
	return x >= r[0] && x <= r[0] + r[2] && y >= r[1] && y <= r[1] + r[3];
}

// ventana para saltar a una letra (en celular no hay teclado en el selector)
function openSearchPop() {
	if (searchPop != null || panel == null) return;
	var u:Float = pU;
	var bw:Float = 96 * u;
	var bh:Float = 72 * u;
	var gp:Float = 12 * u;
	var gx:Float = (pW - (7 * bw + 6 * gp)) / 2;
	popGy = pOff + pV * 0.3;
	searchPop = new Sprite();
	searchPop.mouseEnabled = false;
	searchPop.mouseChildren = false;
	searchPop.graphics.beginFill(0x000000, 0.65);
	searchPop.graphics.drawRect(0, 0, pW, pH);
	searchPop.graphics.endFill();
	var ttl = makeTf("Ir a la letra...", fs(28), 0xFFFFFF, true, pW, true);
	ttl.y = popGy - 56 * u;
	searchPop.addChild(ttl);
	for (idx in 0...28) {
		var lab:String = idx < 26 ? String.fromCharCode(65 + idx) : (idx == 26 ? "#" : "Todos");
		var col:Int = idx % 7;
		var row:Int = Std.int(idx / 7);
		var b = new Sprite();
		b.graphics.beginFill(idx == 27 ? 0xE5483A : 0xFFFFFF, idx == 27 ? 0.55 : 0.16);
		b.graphics.drawRoundRect(0, 0, bw, bh, 18 * u, 18 * u);
		b.graphics.endFill();
		var t = makeTf(lab, fs(idx == 27 ? 22 : 30), 0xFFFFFF, true, bw, true);
		t.y = (bh - fs(idx == 27 ? 22 : 30) * 1.3) / 2;
		b.addChild(t);
		b.x = gx + col * (bw + gp);
		b.y = popGy + row * (bh + gp);
		searchPop.addChild(b);
	}
	panel.addChild(searchPop);
	sfx(0);
}

function closeSearchPop() {
	try { if (searchPop != null && searchPop.parent != null) searchPop.parent.removeChild(searchPop); } catch (ex:Dynamic) {}
	searchPop = null;
}

function popTap(x:Float, y:Float) {
	var u:Float = pU;
	var bw:Float = 96 * u;
	var bh:Float = 72 * u;
	var gp:Float = 12 * u;
	var gx:Float = (pW - (7 * bw + 6 * gp)) / 2;
	var col:Int = Math.floor((x - gx) / (bw + gp));
	var row:Int = Math.floor((y - popGy) / (bh + gp));
	var inx:Float = (x - gx) - col * (bw + gp);
	var iny:Float = (y - popGy) - row * (bh + gp);
	if (col >= 0 && col < 7 && row >= 0 && row < 4 && inx <= bw && iny <= bh) {
		var idx:Int = row * 7 + col;
		if (idx < 26) { qStr = String.fromCharCode(97 + idx); qPrefix = true; }
		else if (idx == 26) { qStr = "#"; qPrefix = true; }
		else { qStr = ""; qPrefix = false; }
		closeSearchPop();
		refilter();
		sfx(1);
		return;
	}
	closeSearchPop();
	sfx(2);
}

// ---------- TRANSICION AL CAMBIAR DE MOD ----------
function doSwitch(mod:Dynamic):Bool {
	var mf = Type.resolveClass("funkin.backend.assets.ModsFolder");
	if (mf == null) { say("no encontre ModsFolder"); return false; }
	// switchMod ya guarda el mod elegido y recarga TODO el juego (MainState) por si solo
	callStatic(mf, "switchMod", [mod]);
	return true;
}

function fadeEnd() {
	try { FlxG.game.removeEventListener(Event.ENTER_FRAME, fadeFrame); } catch (ex:Dynamic) {}
	try { if (fadeSpr != null && fadeSpr.parent != null) fadeSpr.parent.removeChild(fadeSpr); } catch (ex:Dynamic) {}
	fadeSpr = null;
	fadePhase = 0;
}

function fadeStart(mod:Dynamic) {
	if (fadeSpr != null) return;
	calcScreen();
	try {
		var old = FlxG.game.getChildByName("vx_fade");
		if (old != null) FlxG.game.removeChild(old);
	} catch (ex:Dynamic) {}
	fadeMod = mod;
	fadeSpr = new Sprite();
	fadeSpr.name = "vx_fade";
	fadeSpr.x = scrX;
	fadeSpr.y = scrY;
	fadeSpr.graphics.beginFill(0x000000, 1);
	fadeSpr.graphics.drawRect(0, 0, scrW, scrH);
	fadeSpr.graphics.endFill();
	var u:Float = scrH / 720;
	var nm:String = mod == null ? "Juego base" : Std.string(mod);
	var tf = makeTf("Cargando " + nm + "...", Std.int(30 * u), 0xFFFFFF, true, scrW, true);
	tf.y = (scrH - 30 * u * 1.3) / 2;
	fadeSpr.addChild(tf);
	fadeSpr.alpha = 0;
	FlxG.game.addChild(fadeSpr);
	fadePhase = 1;
	fadeT = 0;
	fadeWait = 0;
	fadeState = FlxG.state;
	FlxG.game.addEventListener(Event.ENTER_FRAME, fadeFrame);
}

function fadeFrame(e:Event) {
	try fadeFrameInner() catch (ex:Dynamic) { fadeEnd(); }
}

function fadeFrameInner() {
	if (fadeSpr == null) { fadeEnd(); return; }
	var dur:Float = Math.max(6, FADE_SECONDS * 60);
	// siempre encima de todo
	var n:Int = FlxG.game.numChildren;
	if (FlxG.game.getChildIndex(fadeSpr) < n - 1) FlxG.game.setChildIndex(fadeSpr, n - 1);
	if (fadePhase == 1) {
		fadeT++;
		var a:Float = Math.min(1, fadeT / dur);
		fadeSpr.alpha = a * a * (3 - 2 * a);
		if (a >= 1) {
			fadePhase = 2;
			fadeWait = 0;
			closePanel();
			if (!doSwitch(fadeMod)) { fadePhase = 3; fadeT = 0; }
		}
	} else if (fadePhase == 2) {
		// esperando a que el juego recargue; si algo falla, a los ~8 s se aclara igual
		fadeWait++;
		var changed:Bool = FlxG.state != fadeState;
		if ((changed && fadeWait > 20) || fadeWait > 480) { fadePhase = 3; fadeT = 0; }
	} else {
		fadeT++;
		var b:Float = Math.max(0, 1 - fadeT / (dur * 1.2));
		fadeSpr.alpha = b * b * (3 - 2 * b);
		if (b <= 0) fadeEnd();
	}
}

// si el mod nuevo tambien carga este script, el script nuevo se encarga de aclarar la pantalla
function fadeTakeover() {
	var f = FlxG.game.getChildByName("vx_fade");
	if (f == null) return;
	f.name = "vx_fade_x";
	fadeSpr = f;
	fadePhase = 3;
	fadeT = 0;
	fadeWait = 0;
	FlxG.game.addEventListener(Event.ENTER_FRAME, fadeFrame);
}

// el pad se esconde solo cuando no se usa; cualquier toque lo vuelve a mostrar
function touchAny(e:Dynamic) {
	lastTouchMs = Lib.getTimer();
}

// ---------- BACK BUTTON DEL ENGINE + TRANSICIONES ----------
var movedBacks:Array<Dynamic> = [];

// true mientras el engine hace una transicion de pantalla (cortina negra)
function transActive():Bool {
	var st:Dynamic = FlxG.state;
	var n:Int = 0;
	while (st != null && n < 6) {
		var ss:Dynamic = null;
		try ss = Reflect.field(st, "subState") catch (ex:Dynamic) {}
		if (ss == null) return false;
		var cn:String = "";
		try cn = Std.string(Type.getClassName(Type.getClass(ss))) catch (ex:Dynamic) {}
		if (cn.indexOf("Transition") >= 0) return true;
		st = ss;
		n++;
	}
	return false;
}

// ---------- BOTON ATRAS ----------
// En menus personalizados (ModState / estados con script) el boton va arriba a la derecha, dibujado ENCIMA de las barras negras.
// En los menus normales se queda donde lo pone el engine (abajo).
var vbk:Sprite = null;
var vbkSize:Float = 0;

function isCustomState():Bool {
	var st:Dynamic = FlxG.state;
	if (st == null) return false;
	var cn:String = "";
	try cn = Std.string(Type.getClassName(Type.getClass(st))) catch (ex:Dynamic) {}
	if (cn.indexOf("ModState") >= 0) return true;
	try {
		var sc:Dynamic = Reflect.field(st, "stateScripts");
		if (sc != null && sc.scripts != null && sc.scripts.length > 0) return true;
	} catch (ex:Dynamic) {}
	return false;
}

function vbkDraw(sz:Float) {
	vbkSize = sz;
	var g = vbk.graphics;
	g.clear();
	g.beginFill(0x000000, 0.55);
	g.drawCircle(sz / 2, sz / 2, sz / 2);
	g.endFill();
	g.lineStyle(Math.max(2, sz * 0.09), 0xFFFFFF, 1);
	var cx:Float = sz / 2;
	var cy:Float = sz / 2;
	var r:Float = sz * 0.2;
	g.moveTo(cx + r * 0.5, cy - r);
	g.lineTo(cx - r * 0.5, cy);
	g.lineTo(cx + r * 0.5, cy + r);
}

var vbkSrc:Dynamic = null;
var vbkBmp:BitmapData = null;

// dibuja el mismo grafico (imagen + xml) del boton atras del engine
function vbkDrawBmp(sz:Float) {
	vbkSize = sz;
	var g = vbk.graphics;
	g.clear();
	var m = new Matrix();
	m.scale(sz / vbkBmp.width, sz / vbkBmp.height);
	g.beginBitmapFill(vbkBmp, m, false, true);
	g.drawRect(0, 0, sz, sz);
	g.endFill();
}

function vbkGrab(b:Dynamic) {
	vbkSrc = b;
	vbkBmp = null;
	var a0:Float = 1;
	try {
		a0 = b.alpha;
		b.alpha = 1;
		b.updateFramePixels();
		var fp:BitmapData = b.framePixels;
		if (fp != null && fp.width > 0 && fp.height > 0) vbkBmp = fp.clone();
	} catch (ex:Dynamic) {}
	try b.alpha = a0 catch (ex:Dynamic) {}
}

function vbkHide() {
	if (vbk != null) vbk.visible = false;
}

function vbkShow(b:Dynamic) {
	try {
		calcScreen();
		var cw:Float = FlxG.width;
		var ch:Float = FlxG.height;
		var cs:Dynamic = b.cameras;
		if (cs != null && cs.length > 0 && cs[0] != null) { cw = cs[0].width; ch = cs[0].height; }
		var k:Float = scrW / cw;
		var kv:Float = scrH / ch;
		var sz:Float = Math.max(40, b.width * k);
		if (vbk == null || vbk.parent != FlxG.game) {
			try { var old = FlxG.game.getChildByName("vx_back"); if (old != null) FlxG.game.removeChild(old); } catch (ex:Dynamic) {}
			vbk = new Sprite();
			vbk.name = "vx_back";
			vbk.mouseEnabled = false;
			vbk.mouseChildren = false;
			FlxG.game.addChild(vbk);
			vbkSize = 0;
		}
		if (vbkSrc != b) { vbkGrab(b); vbkSize = 0; }
		if (Math.abs(vbkSize - sz) > 1) { if (vbkBmp != null) vbkDrawBmp(sz); else vbkDraw(sz); }
		vbk.x = scrX + b.x * k;
		vbk.y = scrY + b.y * kv;
		vbk.visible = true;
		// siempre por encima (las barras negras se ponen por debajo en barsPlace)
		if (FlxG.game.getChildIndex(vbk) < FlxG.game.numChildren - 1) FlxG.game.setChildIndex(vbk, FlxG.game.numChildren - 1);
	} catch (ex:Dynamic) { vbkHide(); }
}

function moveBack() {
	var cn0:String = "";
	try cn0 = Std.string(Type.getClassName(Type.getClass(FlxG.state))) catch (ex:Dynamic) {}
	if (cn0.indexOf("PlayState") >= 0) { vbkHide(); return; } // en la cancion arriba a la derecha va el boton de pausa
	var custom:Bool = isCustomState();
	var shown:Dynamic = null;
	var st:Dynamic = FlxG.state;
	var n:Int = 0;
	while (st != null && n < 6) {
		var b:Dynamic = null;
		try b = Reflect.field(st, "mobileBackButton") catch (ex:Dynamic) {}
		if (b != null && custom) {
			try {
				if (movedBacks.indexOf(b) < 0) {
					var w:Float = FlxG.width;
					var cs:Dynamic = b.cameras;
					if (cs != null && cs.length > 0 && cs[0] != null) w = cs[0].width;
					// pegado a la esquina real de la pantalla (queda dentro de la barra negra)
					calcScreen();
					var kk:Float = scrW / w;
					var barPx:Float = Math.max(0, (scrW - scrH * FlxG.width / FlxG.height) / 2);
					var szS:Float = Math.max(64, Math.min(scrH * 0.13, barPx > 40 ? barPx * 0.7 : 9999));
					var szG:Float = szS / kk;
					try { b.setGraphicSize(Std.int(szG), Std.int(szG)); b.updateHitbox(); } catch (ex:Dynamic) {}
					b.x = w - szG - 12 / kk - BACK_MARGIN;
					b.y = 12 / kk + BACK_MARGIN;
					movedBacks.push(b);
					if (movedBacks.length > 24) movedBacks.shift();
				}
				// el boton real sigue activo (recibe el toque) pero invisible: el dibujo va por encima de las barras
				b.alpha = 0.001;
				if (b.exists && b.visible) shown = b;
			} catch (ex:Dynamic) {}
		}
		var ss:Dynamic = null;
		try ss = Reflect.field(st, "subState") catch (ex:Dynamic) {}
		st = ss;
		n++;
	}
	if (shown != null) vbkShow(shown);
	else vbkHide();
}

// ---------- BOTONES EN PANTALLA (flechas + M E B A) ----------
var pad:Sprite = null;
var padBtns:Array<Dynamic> = [];

function padCode(id:String):Int {
	if (id == "U") return 38;
	if (id == "D") return 40;
	if (id == "L") return 37;
	if (id == "R") return 39;
	if (id == "A") return 13;  // ENTER
	if (id == "B") return 27;  // ESC
	return 0;
}

function padKey(down:Bool, code:Int) {
	try FlxG.stage.dispatchEvent(new KeyboardEvent(down ? KeyboardEvent.KEY_DOWN : KeyboardEvent.KEY_UP, true, false, 0, code)) catch (ex:Dynamic) {}
}

function isDir(id:String):Bool {
	return id == "U" || id == "D" || id == "L" || id == "R";
}

// que hace cada boton cuando el selector PS5 esta abierto
function pickerAction(id:String) {
	if (id == "L" || id == "U") pickMove(-1);
	else if (id == "R" || id == "D") pickMove(1);
	else if (id == "A") pickAccept();
	else if (id == "B") closeSlide();
	else if (id == "E") { if (gridKind == "mods") openEditors(); else openList(); }
	else if (id == "M") { closePanel(); if (!openSelector()) sendTab(); }
}

function padDraw(b:Dynamic, pr:Bool) {
	var S:Float = b.size;
	var g = b.s.graphics;
	g.clear();
	g.lineStyle(0, 0, 0);
	// zona de toque un poco mas grande que el dibujo (mas facil acertar con el pulgar)
	g.beginFill(0xFFFFFF, 0.004);
	g.drawRect(-S * 0.06, -S * 0.06, S * 1.12, S * 1.12);
	g.endFill();
	g.beginFill(0x000000, 0.4);
	g.drawRoundRect(0, 0, S, S, S * 0.26, S * 0.26);
	g.endFill();
	g.beginFill(b.color, pr ? 0.9 : 0.45);
	g.drawRoundRect(0, 0, S, S, S * 0.26, S * 0.26);
	g.endFill();
	g.lineStyle(pr ? 5 : 4, pr ? 0xFFFFFF : b.color, 1);
	g.drawRoundRect(0, 0, S, S, S * 0.26, S * 0.26);
	g.lineStyle(0, 0, 0);
	var id:String = b.id;
	if (isDir(id)) {
		var c:Float = S / 2;
		var r:Float = S * 0.2;
		g.beginFill(0xFFFFFF, 0.92);
		if (id == "U") { g.moveTo(c, c - r); g.lineTo(c + r, c + r * 0.7); g.lineTo(c - r, c + r * 0.7); g.lineTo(c, c - r); }
		else if (id == "D") { g.moveTo(c, c + r); g.lineTo(c + r, c - r * 0.7); g.lineTo(c - r, c - r * 0.7); g.lineTo(c, c + r); }
		else if (id == "L") { g.moveTo(c - r, c); g.lineTo(c + r * 0.7, c - r); g.lineTo(c + r * 0.7, c + r); g.lineTo(c - r, c); }
		else { g.moveTo(c + r, c); g.lineTo(c - r * 0.7, c - r); g.lineTo(c - r * 0.7, c + r); g.lineTo(c + r, c); }
		g.endFill();
	}
}

function padDown(b:Dynamic, tid:Int) {
	if (b.down || !padWant) return;
	b.down = true;
	b.tid = tid;
	b.age = 0;
	b.pend = false;
	b.mode = "none";
	b.s.alpha = 1;
	padDraw(b, true);
	hapOnly(0);
	var id:String = b.id;
	if (pickerOn) { b.mode = "pick"; pickerAction(id); }
	else if (id == "M") { pressed(); }
	else if (id == "E") { openEditors(); }
	else { b.mode = "key"; padKey(true, padCode(id)); }
}

function padUp(b:Dynamic) {
	if (b.down) b.pend = true;
}

function padFinish(b:Dynamic) {
	if (b.mode == "key") padKey(false, padCode(b.id));
	b.down = false;
	b.pend = false;
	b.tid = -2;
	b.mode = "none";
	padDraw(b, false);
	b.s.alpha = PAD_ALPHA;
}

function padReleaseAll() {
	for (b in padBtns) { if (b.down) padFinish(b); }
}

function padTick() {
	for (b in padBtns) {
		if (!b.down) continue;
		b.age++;
		// mantener flecha apretada en el selector = seguir avanzando
		if (pickerOn && b.mode == "pick" && isDir(b.id) && b.age > 18 && (b.age % 5) == 0) pickerAction(b.id);
		if (b.pend && b.age >= 3) padFinish(b);
	}
}

function padStageUp(e:Dynamic) {
	for (b in padBtns) { if (b.down && b.tid == -1) padUp(b); }
}

function padTouchEnd(e:Dynamic) {
	var id:Int = e.touchPointID;
	for (b in padBtns) { if (b.down && b.tid == id) padUp(b); }
}

function addPad(id:String, color:Int, x:Float, y:Float, S:Float) {
	var s = new Sprite();
	var b:Dynamic = {id: id, s: s, color: color, size: S, down: false, tid: -2, age: 0, pend: false, mode: "none", nx: x, ny: y, px: x, py: y};
	padDraw(b, false);
	if (!isDir(id)) {
		var tf = makeTf(id, Std.int(S * 0.42), 0xFFFFFF, true, S, true);
		tf.y = (S - S * 0.42 * 1.3) / 2;
		tf.alpha = 0.92;
		s.addChild(tf);
	}
	s.x = x;
	s.y = y;
	s.alpha = PAD_ALPHA;
	s.mouseChildren = false;
	var bb = b;
	s.addEventListener(MouseEvent.MOUSE_DOWN, function(e) { padDown(bb, -1); });
	s.addEventListener(TouchEvent.TOUCH_BEGIN, function(e) { padDown(bb, e.touchPointID); });
	pad.addChild(s);
	padBtns.push(b);
}

function buildPad() {
	if (!PAD_ON) return;
	try {
		var old = FlxG.game.getChildByName("vx_pad");
		if (old != null) FlxG.game.removeChild(old);
	} catch (ex:Dynamic) {}
	calcScreen();
	padSig = Math.round(scrX) + "," + Math.round(scrY) + "," + Math.round(scrW) + "," + Math.round(scrH);
	pad = new Sprite();
	pad.name = "vx_pad";
	pad.visible = false;
	pad.alpha = 0;
	pad.x = scrX;
	pad.y = scrY;
	padBtns = [];
	var u:Float = scrH / 720;
	var S:Float = scrH * PAD_SIZE;
	var m:Float = PAD_MARGIN * u;
	var gp:Float = PAD_GAP * u;
	var yB:Float = scrH - m - S;
	if (PAD_LR) {
		// grupo 2x2: columna 1 = arriba/abajo, columna 2 = izquierda/derecha
		addPad("U", 0x2AA5FF, m, yB - S - gp, S);
		addPad("D", 0x2AA5FF, m, yB, S);
		addPad("L", 0xFF2E40, m + S + gp, yB - S - gp, S);
		addPad("R", 0xFF2E40, m + S + gp, yB, S);
	} else {
		addPad("U", 0x2AA5FF, m, yB - S - gp, S);
		addPad("D", 0x2AA5FF, m, yB, S);
	}
	var xr:Float = scrW - m - S;
	addPad("A", 0xFF2E40, xr, yB, S);
	// en el pause: flechas arriba/abajo + A, todo a la derecha para no tapar el menu
	for (pb in padBtns) {
		if (pb.id == "U") { pb.px = xr - (S + gp); pb.py = yB - S - gp; }
		else if (pb.id == "D") { pb.px = xr - (S + gp); pb.py = yB; }
	}
	FlxG.game.addChild(pad);
	try { FlxG.stage.removeEventListener(MouseEvent.MOUSE_UP, padStageUp); } catch (ex:Dynamic) {}
	try { FlxG.stage.removeEventListener(TouchEvent.TOUCH_END, padTouchEnd); } catch (ex:Dynamic) {}
	FlxG.stage.addEventListener(MouseEvent.MOUSE_UP, padStageUp);
	FlxG.stage.addEventListener(TouchEvent.TOUCH_END, padTouchEnd);
	try { FlxG.stage.removeEventListener(MouseEvent.MOUSE_DOWN, touchAny); } catch (ex:Dynamic) {}
	try { FlxG.stage.removeEventListener(TouchEvent.TOUCH_BEGIN, touchAny); } catch (ex:Dynamic) {}
	try { FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, touchAny); } catch (ex:Dynamic) {}
	FlxG.stage.addEventListener(MouseEvent.MOUSE_DOWN, touchAny);
	FlxG.stage.addEventListener(TouchEvent.TOUCH_BEGIN, touchAny);
	FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, touchAny);
	try { FlxG.stage.removeEventListener(MouseEvent.MOUSE_MOVE, touchAny); } catch (ex:Dynamic) {}
	FlxG.stage.addEventListener(MouseEvent.MOUSE_MOVE, touchAny);
	lastTouchMs = Lib.getTimer();
	gestInstall();
}

function openGB() {
	try { closePanel(); } catch (ex:Dynamic) {}
	try {
		var ms:Dynamic = Type.resolveClass("funkin.backend.scripting.ModState");
		FlxG.switchState(Type.createInstance(ms, ["GBBrowser"]));
	} catch (ex:Dynamic) { trace("[GB] no se pudo abrir GBBrowser: " + Std.string(ex)); }
}

// los botones solo salen en menus y freeplay (no en editores, opciones, titulo ni dentro de una cancion)
function padStateOk():Bool {
	var cn:String = "";
	try cn = Std.string(Type.getClassName(Type.getClass(FlxG.state))).toLowerCase() catch (ex:Dynamic) {}
	var ln:String = "";
	try {
		var ms = Type.resolveClass("funkin.backend.scripting.ModState");
		if (ms != null && Std.isOfType(FlxG.state, ms)) ln = Std.string(Reflect.getProperty(ms, "lastName")).toLowerCase();
	} catch (ex:Dynamic) {}
	var all:String = cn + "|" + ln;
	for (bad in ["editor", "option", "chart", "ajuste", "setting", "gbbrowser"]) { if (all.indexOf(bad) >= 0) return false; }
	// PlayState de verdad (la cancion), pero NO "FreeplayState" ni otros menus que terminan en "playstate"
	if (cn == "funkin.game.playstate" || ln == "playstate" || ln == "vsplaystate" || cn.indexOf("funkin.game.playstate") == 0) return false;
	if (cn.length >= 9 && cn.substr(cn.length - 9) == "playstate" && cn.indexOf("freeplay") < 0) return false;
	for (ok in ["menu", "freeplay", "story", "credits", "mods"]) { if (all.indexOf(ok) >= 0) return true; }
	return isCustomState();
}

function padAllowed():Bool {
	if (PAD_MODE == "except") return PAD_MODS.indexOf(startMod) < 0;
	if (PAD_MODE == "only") return PAD_MODS.indexOf(startMod) >= 0;
	return true;
}

// pone "a" justo debajo de "b" en la lista de dibujo
function placeBelow(a:Sprite, b:Sprite) {
	try {
		var bi:Int = FlxG.game.getChildIndex(b);
		var ai:Int = FlxG.game.getChildIndex(a);
		if (ai != bi - 1) FlxG.game.setChildIndex(a, ai < bi ? bi - 1 : bi);
	} catch (ex:Dynamic) {}
}

var padPauseMode:Bool = false;

// true mientras esta abierto el menu de pausa
function pauseActive():Bool {
	var st:Dynamic = FlxG.state;
	var n:Int = 0;
	while (st != null && n < 6) {
		var ss:Dynamic = null;
		try ss = Reflect.field(st, "subState") catch (ex:Dynamic) {}
		if (ss == null) return false;
		var cn:String = "";
		try cn = Std.string(Type.getClassName(Type.getClass(ss))) catch (ex:Dynamic) {}
		if (cn.indexOf("Pause") >= 0) return true;
		st = ss;
		n++;
	}
	return false;
}

function dbgShow() {
	if (dbgTf == null) {
		dbgTf = makeTf("", 18, 0xFFFF66, true, 1100, false);
		FlxG.game.addChild(dbgTf);
	}
	calcScreen();
	dbgTf.x = scrX + 8;
	dbgTf.y = scrY + 44 * (scrH / 720);
	dbgTf.text = dbgInfo;
	try {
		var n:Int = FlxG.game.numChildren;
		if (FlxG.game.getChildIndex(dbgTf) < n - 1) FlxG.game.setChildIndex(dbgTf, n - 1);
	} catch (ex:Dynamic) {}
}

// ---------- GESTOS (reemplazan a los botones en pantalla) ----------
var GESTURES:Bool = false;        // deslizar arriba/abajo/izq/der = flechas; tocar = A
var GEST_SWIPE:Float = 48;       // distancia (en pixeles a 720p) para contar como deslizamiento
var gestOK:Bool = false;
var gestDbg:Int = 0;
var gestId:Int = -9;
var gestX:Float = 0;
var gestY:Float = 0;
var gestX0:Float = 0;
var gestY0:Float = 0;
var gestT0:Int = 0;
var gestMoved:Bool = false;
var gestRel:Array<Dynamic> = [];

function gestKey(code:Int) {
	padKey(true, code);
	gestRel.push({c: code, f: 3});
}

function gestTick() {
	var i:Int = gestRel.length - 1;
	while (i >= 0) {
		var r = gestRel[i];
		r.f--;
		if (r.f <= 0) { padKey(false, r.c); gestRel.splice(i, 1); }
		i--;
	}
}

function gestBlocked(x:Float, y:Float):Bool {
	try { if (btn != null && btn.visible && btn.hitTestPoint(x, y, false)) return true; } catch (ex:Dynamic) {}
	calcScreen();
	if (x > scrX + scrW * 0.80 && y < scrY + scrH * 0.20) return true; // zona del boton de regreso
	return false;
}

// ---------- TOQUE CENTRAL EN CANCION (mods que piden SPACE / WASD en medio de la cancion) ----------
var playId:Int = -9;
var playX0:Float = 0;
var playY0:Float = 0;
var playT0:Int = 0;
var playJoy:Bool = false;
var playHeld:Array<Int> = [];

function isPlay():Bool {
	try { return Std.string(Type.getClassName(Type.getClass(FlxG.state))) == "funkin.game.PlayState" && FlxG.state.subState == null; } catch (ex:Dynamic) {}
	return false;
}

function playJoySong():Bool {
	try { return Std.string(Reflect.field(FlxG.state, "curSong")).toLowerCase() == "steamunlocked"; } catch (ex:Dynamic) {}
	return false;
}

function playInZone(x:Float, y:Float):Bool {
	calcScreen();
	var fx:Float = (x - scrX) / scrW;
	var fy:Float = (y - scrY) / scrH;
	return fx > 0.28 && fx < 0.72 && fy > 0.18 && fy < 0.72;
}

function playHold(code:Int, on:Bool) {
	var has:Bool = playHeld.indexOf(code) >= 0;
	if (on && !has) { playHeld.push(code); padKey(true, code); }
	else if (!on && has) { playHeld.remove(code); padKey(false, code); }
}

function playReleaseAll() {
	for (c in playHeld.copy()) playHold(c, false);
}

function playBegin(id:Int, x:Float, y:Float) {
	if (playId != -9 || !playInZone(x, y)) return;
	playId = id; playX0 = x; playY0 = y; playT0 = Lib.getTimer(); playJoy = false;
}

function playMove(id:Int, x:Float, y:Float) {
	if (playId != id || !playJoySong()) return;
	calcScreen();
	var th:Float = 40 * (scrH / 720);
	var dx:Float = x - playX0;
	var dy:Float = y - playY0;
	if (Math.abs(dx) > th || Math.abs(dy) > th) playJoy = true;
	playHold(65, dx < -th);
	playHold(68, dx > th);
	playHold(87, dy < -th);
	playHold(83, dy > th);
}

function playEnd(id:Int, x:Float, y:Float) {
	if (playId != id) return;
	playId = -9;
	playReleaseAll();
	if (playJoy) return;
	calcScreen();
	var th:Float = 40 * (scrH / 720);
	if (Math.abs(x - playX0) > th || Math.abs(y - playY0) > th) return;
	if (Lib.getTimer() - playT0 > 500) return;
	gestKey(32);
}

function gestBegin(id:Int, x:Float, y:Float) {
	if (gestDbg < 12) { gestDbg++; trace("[Gestos] toque ok=" + gestOK + " mob=" + gestMob + " picker=" + pickerOn + " play=" + isPlay()); }
	if (isPlay()) { playBegin(id, x, y); return; }
	if (!gestOK || gestId != -9) return;
	if (gestBlocked(x, y)) return;
	gestId = id;
	gestX = x; gestY = y; gestX0 = x; gestY0 = y;
	gestT0 = Lib.getTimer();
	gestMoved = false;
}

function gestMove(id:Int, x:Float, y:Float) {
	if (playId == id) { playMove(id, x, y); return; }
	if (gestId != id || !gestOK || gestMoved) return; // un solo paso por deslizamiento
	calcScreen();
	var th:Float = GEST_SWIPE * (scrH / 720);
	var dx:Float = x - gestX;
	var dy:Float = y - gestY;
	if (Math.abs(dx) < th && Math.abs(dy) < th) return;
	var code:Int = 0;
	if (Math.abs(dx) > Math.abs(dy)) code = dx > 0 ? 39 : 37;
	else code = dy > 0 ? 40 : 38;
	gestKey(code);
	hapOnly(0);
	gestMoved = true;
	gestX = x; gestY = y;
}

function gestEnd(id:Int, x:Float, y:Float) {
	if (playId == id) { playEnd(id, x, y); return; }
	if (gestId != id) return;
	gestId = -9;
	if (!gestOK || gestMoved) return;
	calcScreen();
	var th:Float = 30 * (scrH / 720);
	if (Math.abs(x - gestX0) > th || Math.abs(y - gestY0) > th) return;
	if (Lib.getTimer() - gestT0 > 450) return;
	gestKey(13);
	// los estados de mods (cutscenes, menus propios) suelen esperar ESPACIO ademas de ENTER
	try { if (Std.string(Type.getClassName(Type.getClass(FlxG.state))).indexOf("ModState") >= 0) gestKey(32); } catch (ex:Dynamic) {}
}

function gestMouseDown(e:Dynamic) { gestBegin(-1, e.stageX, e.stageY); }
function gestMouseMove(e:Dynamic) { gestMove(-1, e.stageX, e.stageY); }
function gestMouseUp(e:Dynamic) { gestEnd(-1, e.stageX, e.stageY); }
function gestTouchDown(e:Dynamic) { gestBegin(e.touchPointID, e.stageX, e.stageY); }
function gestTouchMove(e:Dynamic) { gestMove(e.touchPointID, e.stageX, e.stageY); }
function gestTouchUp(e:Dynamic) { gestEnd(e.touchPointID, e.stageX, e.stageY); }

function gestInstall() {
	var st = FlxG.stage;
	try { st.removeEventListener(MouseEvent.MOUSE_DOWN, gestMouseDown, true); } catch (ex:Dynamic) {}
	try { st.removeEventListener(MouseEvent.MOUSE_MOVE, gestMouseMove, true); } catch (ex:Dynamic) {}
	try { st.removeEventListener(MouseEvent.MOUSE_UP, gestMouseUp, true); } catch (ex:Dynamic) {}
	try { st.removeEventListener(TouchEvent.TOUCH_BEGIN, gestTouchDown, true); } catch (ex:Dynamic) {}
	try { st.removeEventListener(TouchEvent.TOUCH_MOVE, gestTouchMove, true); } catch (ex:Dynamic) {}
	try { st.removeEventListener(TouchEvent.TOUCH_END, gestTouchUp, true); } catch (ex:Dynamic) {}
	// captura (como el resto de eventos tactiles de este script) y con prioridad alta
	st.addEventListener(MouseEvent.MOUSE_DOWN, gestMouseDown, true, 100);
	st.addEventListener(MouseEvent.MOUSE_MOVE, gestMouseMove, true, 100);
	st.addEventListener(MouseEvent.MOUSE_UP, gestMouseUp, true, 100);
	st.addEventListener(TouchEvent.TOUCH_BEGIN, gestTouchDown, true, 100);
	st.addEventListener(TouchEvent.TOUCH_MOVE, gestTouchMove, true, 100);
	st.addEventListener(TouchEvent.TOUCH_END, gestTouchUp, true, 100);
	trace("[Gestos] instalados");
}

// la capa de barras negras queda justo debajo de lo mas bajo de: selector, botones, pestana
function barsPlace(anchor:Sprite) {
	try {
		var bs:Dynamic = Reflect.field(Type.resolveClass("funkin.backend.utils.ScreenUtil"), "bars");
		if (bs == null || bs.parent != FlxG.game) return;
		var low:Sprite = btn;
		var li:Int = FlxG.game.getChildIndex(btn);
		if (panel != null && panel.parent == FlxG.game) { var pi:Int = FlxG.game.getChildIndex(panel); if (pi < li) { li = pi; low = panel; } }
		if (vbk != null && vbk.parent == FlxG.game && vbk.visible) { var vi:Int = FlxG.game.getChildIndex(vbk); if (vi < li) { li = vi; low = vbk; } }
		if (pad != null && pad.parent == FlxG.game && pad.visible) { var qi:Int = FlxG.game.getChildIndex(pad); if (qi < li) { li = qi; low = pad; } }
		placeBelow(bs, low);
	} catch (ex:Dynamic) {}
}

function padFrame(showIt:Bool, pm:Bool) {
	if (GESTURES) {
		if (pad != null) { padReleaseAll(); pad.visible = false; pad.alpha = 0; padWant = false; }
		gestOK = showIt && padAllowed() && !pickerOn && gestMob;
		gestTick();
		if (panel != null && panel.parent != null) placeBelow(panel, btn);
		barsPlace(btn);
		return;
	}
	var anchor:Sprite = btn;
	if (pad != null) {
		calcScreen();
		var sg:String = Math.round(scrX) + "," + Math.round(scrY) + "," + Math.round(scrW) + "," + Math.round(scrH);
		if (sg != padSig) { padReleaseAll(); buildPad(); }
		if (pm != padPauseMode) { padReleaseAll(); padPauseMode = pm; }
		var v:Bool = showIt && padAllowed() && !pickerOn && padUser;
		// se esconde solo si no lo usas (tocar cualquier parte de la pantalla lo muestra otra vez)
		var anyDown:Bool = false;
		for (pb0 in padBtns) { if (pb0.down) anyDown = true; }
		var nowMs:Int = Lib.getTimer();
		if (anyDown) lastTouchMs = nowMs;
		var idle:Bool = PAD_AUTOHIDE && (nowMs - lastTouchMs) > PAD_IDLE_SECONDS * 1000;
		var wantNow:Bool = v && !idle;
		padWant = wantNow;
		if (!wantNow) padReleaseAll();
		// aparecer / desaparecer con fundido
		pad.alpha += ((wantNow ? 1 : 0) - pad.alpha) * 0.3;
		if (!wantNow && pad.alpha < 0.03) pad.alpha = 0;
		pad.visible = pad.alpha > 0.02;
		for (pb in padBtns) {
			var okp:Bool = !pm || pb.id == "U" || pb.id == "D" || pb.id == "A";
			pb.s.visible = okp;
			var bx:Float = pm ? pb.px : pb.nx;
			var by:Float = pm ? pb.py : pb.ny;
			var sc:Float = pb.down ? 0.88 : 1;
			pb.s.scaleX = sc;
			pb.s.scaleY = sc;
			pb.s.x = bx + pb.size * (1 - sc) / 2;
			pb.s.y = by + pb.size * (1 - sc) / 2;
		}
		if (pad.visible) {
			padTick();
			placeBelow(pad, btn);
			anchor = pad;
		}
	}
	if (panel != null && panel.parent != null) placeBelow(panel, anchor);
	barsPlace(anchor);
}

function makeCircle(r:Float, color:Int):Sprite {
	var s = new Sprite();
	s.graphics.beginFill(color, 1);
	s.graphics.drawCircle(0, 0, r);
	s.graphics.endFill();
	s.mouseEnabled = false;
	s.mouseChildren = false;
	return s;
}

function makePoint(id:Int, x:Float, y:Float):Dynamic {
	var root = new Sprite();
	root.mouseEnabled = false;
	root.mouseChildren = false;
	root.addChild(makeCircle(DOT_RADIUS, DOT_COLOR));
	// flecha (chevron) apuntando a la derecha; se gira hacia donde deslizas
	var arr = new Sprite();
	arr.mouseEnabled = false;
	var rr:Float = DOT_RADIUS;
	arr.graphics.beginFill(DOT_COLOR, 1);
	var ax:Float = rr + 6;
	arr.graphics.moveTo(ax, -rr * ARROW_W);
	arr.graphics.lineTo(ax + rr * ARROW_LEN, 0);
	arr.graphics.lineTo(ax, rr * ARROW_W);
	arr.graphics.lineTo(ax + rr * ARROW_LEN * 0.35, 0);
	arr.graphics.lineTo(ax, -rr * ARROW_W);
	arr.graphics.endFill();
	arr.alpha = 0;
	root.addChild(arr);
	root.x = x;
	root.y = y;
	dot.addChild(root);
	return {id: id, root: root, arr: arr, x: x, y: y, vx: 0.0, vy: 0.0, acc: 0.0, down: true, a: 1.0, arrA: 0.0};
}

function spawnGhost(x:Float, y:Float) {
	var g = makeCircle(DOT_RADIUS * 0.8, TRAIL_COLOR);
	g.x = x;
	g.y = y;
	g.alpha = 0.6;
	dot.addChildAt(g, 0);
	ghosts.push(g);
	while (ghosts.length > TRAIL_MAX) {
		var o = ghosts.shift();
		if (o.parent != null) o.parent.removeChild(o);
	}
}

// posiciones reales de los dedos en las coordenadas del propio punto (globalToLocal), asi caen justo bajo el dedo
function touchEvt(e:Dynamic) {
	try {
		if (dot == null) return;
		var id:Int = e.touchPointID;
		var idx:Int = tIds.indexOf(id);
		if (e.type == TouchEvent.TOUCH_END) {
			if (idx >= 0) { tIds.splice(idx, 1); tPos.splice(idx, 1); }
			return;
		}
		var pt = dot.globalToLocal(new Point(e.stageX, e.stageY));
		if (idx < 0) { tIds.push(id); tPos.push({x: pt.x, y: pt.y}); }
		else { tPos[idx].x = pt.x; tPos[idx].y = pt.y; }
	} catch (ex:Dynamic) {}
}

// todos los dedos que estan tocando (multitouch); en PC cae al mouse
function activePoints():Array<Dynamic> {
	var res:Array<Dynamic> = [];
	for (i in 0...tIds.length) res.push({id: tIds[i], x: tPos[i].x, y: tPos[i].y});
	if (res.length == 0) {
		try { if (FlxG.mouse.pressed) res.push({id: -1, x: dot.mouseX, y: dot.mouseY}); } catch (e:Dynamic) {}
	}
	return res;
}

function dotFrame(e:Event) {
	try dotFrameInner() catch (ex:Dynamic) {}
}

function dotFrameInner() {
	if (dot == null) return;
	// si quedo una copia vieja de este script (cambio de mod), se retira sola
	var cur = FlxG.game.getChildByName("vx_touch_dot");
	if (cur != null && cur != dot) { FlxG.game.removeEventListener(Event.ENTER_FRAME, dotFrame); return; }
	if (dot.parent == null || FlxG.game.getChildIndex(dot) != FlxG.game.numChildren - 1) FlxG.game.addChild(dot);

	// el juego puede estar estirado a lo ancho (Full): se compensa para que el punto se vea redondo
	try {
		var m = FlxG.game.transform.concatenatedMatrix;
		var psx:Float = Math.sqrt(m.a * m.a + m.b * m.b);
		var psy:Float = Math.sqrt(m.c * m.c + m.d * m.d);
		if (psx > 0.0001 && psy > 0.0001) {
			dot.scaleX = psy / psx;
			dot.scaleY = 1;
		}
	} catch (ex:Dynamic) {}

	for (p in pts) p.down = false;
	for (ap in activePoints()) {
		var p:Dynamic = null;
		for (q in pts) { if (q.id == ap.id) { p = q; break; } }
		if (p == null) { p = makePoint(ap.id, ap.x, ap.y); pts.push(p); }
		var dx:Float = ap.x - p.x;
		var dy:Float = ap.y - p.y;
		var d:Float = Math.sqrt(dx * dx + dy * dy);
		p.vx = p.vx * 0.6 + dx * 0.4;
		p.vy = p.vy * 0.6 + dy * 0.4;
		if (TRAIL_ON && d > 0) {
			var steps:Int = Std.int((p.acc + d) / TRAIL_STEP);
			for (k in 0...steps) {
				var f:Float = ((k + 1) * TRAIL_STEP - p.acc) / d;
				spawnGhost(p.x + dx * f, p.y + dy * f);
			}
			p.acc = (p.acc + d) - steps * TRAIL_STEP;
		}
		p.x = ap.x;
		p.y = ap.y;
		p.down = true;
		p.a = 1;
	}

	var i:Int = pts.length - 1;
	while (i >= 0) {
		var p = pts[i];
		if (!p.down) { p.a -= DOT_FADE; p.vx *= 0.85; p.vy *= 0.85; }
		if (p.a <= 0) {
			if (p.root.parent != null) p.root.parent.removeChild(p.root);
			pts.splice(i, 1);
		} else {
			p.root.x = p.x;
			p.root.y = p.y;
			p.root.alpha = p.a * DOT_ALPHA;
			var sp:Float = Math.sqrt(p.vx * p.vx + p.vy * p.vy);
			if (SHOW_ARROW && sp > 2.5) {
				p.arr.rotation = Math.atan2(p.vy, p.vx) * 180 / Math.PI;
				var ta:Float = 1;
				if (ta > p.arrA) p.arrA = ta;
			}
			p.arrA = Math.max(0, p.arrA - ARROW_FADE);
			p.arr.alpha = p.arrA;
		}
		i--;
	}

	var j:Int = ghosts.length - 1;
	while (j >= 0) {
		var g = ghosts[j];
		g.alpha -= TRAIL_FADE;
		if (g.alpha <= 0) {
			if (g.parent != null) g.parent.removeChild(g);
			ghosts.splice(j, 1);
		} else {
			var s:Float = 0.4 + 0.6 * (g.alpha / 0.6);
			g.scaleX = s;
			g.scaleY = s;
		}
		j--;
	}
}

function buildDot() {
	if (!DOT_ON) return;
	try {
		var old = FlxG.game.getChildByName("vx_touch_dot");
		if (old != null) FlxG.game.removeChild(old);
	} catch (ex:Dynamic) {}
	dot = new Sprite();
	dot.name = "vx_touch_dot";
	dot.mouseEnabled = false;   // nunca estorba a los toques
	dot.mouseChildren = false;
	dot.visible = dotUser;
	FlxG.game.addChild(dot);
	FlxG.stage.addEventListener(TouchEvent.TOUCH_BEGIN, touchEvt, true);
	FlxG.stage.addEventListener(TouchEvent.TOUCH_MOVE, touchEvt, true);
	FlxG.stage.addEventListener(TouchEvent.TOUCH_END, touchEvt, true);
	FlxG.game.addEventListener(Event.ENTER_FRAME, dotFrame);
}

function build() {
	// quitar uno viejo si quedo de una carga anterior
	try {
		var old = FlxG.game.getChildByName(NAME);
		if (old != null) FlxG.game.removeChild(old);
	} catch (ex:Dynamic) {}

	startMod = currentMod();

	btn = new Sprite();
	btn.name = NAME;
	btn.graphics.beginFill(0x000000, 0.78);
	btn.graphics.drawRoundRect(0, 0, BTN_W, BTN_H, 18, 18);
	btn.graphics.endFill();
	btn.graphics.lineStyle(3, 0xFFFFFF, 0.9);
	btn.graphics.drawRoundRect(0, 0, BTN_W, BTN_H, 18, 18);

	lbl = new TextField();
	var fmt = new TextFormat("_sans", 24, 0xFFFFFF, true);
	fmt.align = TextFormatAlign.CENTER;
	lbl.defaultTextFormat = fmt;
	lbl.text = BTN_TEXT;
	lbl.width = BTN_W;
	lbl.height = 34;
	lbl.y = (BTN_H - 34) / 2;
	lbl.selectable = false;
	lbl.mouseEnabled = false;
	btn.addChild(lbl);
	btn.mouseChildren = false;
	btn.buttonMode = true;

	btn.x = BTN_X < 0 ? (FlxG.width - BTN_W) / 2 : BTN_X;
	btn.y = BTN_Y;

	btn.addEventListener(MouseEvent.MOUSE_DOWN, function(e) { pressed(); });
	btn.addEventListener(TouchEvent.TOUCH_BEGIN, function(e) { pressed(); });

	try setupTab() catch (ex:Dynamic) { say("pestana: " + Std.string(ex)); }
	FlxG.game.addChild(btn);
	FlxG.game.addEventListener(Event.ENTER_FRAME, onFrame);
}

function new() {
	try loadSettings() catch (e:Dynamic) { trace("[Ajustes] error: " + Std.string(e)); }
	try build() catch (e:Dynamic) { trace("[SalirDelMod] error al crear el boton: " + Std.string(e)); }
	try buildDot() catch (e:Dynamic) { trace("[PuntoMorado] error: " + Std.string(e)); }
	try buildPad() catch (e:Dynamic) { trace("[Botones] error: " + Std.string(e)); }
	try fadeTakeover() catch (e:Dynamic) { trace("[Fundido] error: " + Std.string(e)); }
}