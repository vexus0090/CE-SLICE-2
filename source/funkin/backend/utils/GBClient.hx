package funkin.backend.utils;

#if sys
import flixel.FlxG;
import funkin.backend.assets.ModsFolder;
import haxe.io.Bytes;
import sys.FileSystem;
import sys.io.File;
import sys.thread.Deque;
import sys.thread.Mutex;
import sys.thread.Thread;
#end
#if android
import lime.system.JNI;
#end

using StringTools;

/**
 * Cliente de descargas (GameBanana) para el navegador de mods. Todo el trabajo de red y de descompresion
 * corre en hilos propios; el script solo llama a fetchText / fetchBytes / install y recoge resultados con poll().
 *
 * poll() devuelve objetos: {id, kind:"text"|"bytes"|"install", text?, bytes?, mod?, error?}
 */
#if sys
/** Salida que cuenta los bytes recibidos para mostrar el progreso de descarga. */
class GBProgOut extends haxe.io.BytesOutput {
	public var onProg:Int->Void;
	public var count:Int = 0;
	public function new() { super(); }
	override public function writeBytes(b:Bytes, pos:Int, len:Int):Int {
		var r = super.writeBytes(b, pos, len);
		count += r;
		if (onProg != null) onProg(count);
		return r;
	}
}
#end

class GBClient {
	public static var status:Map<String, String> = new Map();
	/** Progreso 0..1 por id de descarga (-1 = tamano desconocido). */
	public static var progress:Map<String, Float> = new Map();
	/** Estado de la pantalla de descargas: sobrevive a salir y volver a entrar. */
	public static var ui:Dynamic = {dlId: "", dlName: "", dlModId: "", dlTs: null, dlJob: null, queue: [], history: [], dirty: false, notice: "", doneIds: []};

	#if sys
	static var mutex:Mutex = new Mutex();
	static var done:Array<Dynamic> = [];
	static var q:Deque<Dynamic> = new Deque();
	static var started:Bool = false;

	static function start() {
		if (started) return;
		started = true;
		for (i in 0...6) Thread.create(function() {
			while (true) {
				var j:Dynamic = q.pop(true);
				run(j);
			}
		});
	}

	/** Descarta lo que sigue en cola (miniaturas / listas viejas) para que una pagina nueva no espere detras de ellas. */
	public static function clearPending():Void {
		start();
		while (q.pop(false) != null) {}
	}

	static function download(id:String, url:String):Bytes {
		var acc:Bytes = null;
		var tries = 0;
		var redirects = 0;
		while (true) {
			var off = acc == null ? 0 : acc.length;
			var h = new haxe.Http(url);
			h.setHeader("User-Agent", HttpUtil.userAgent);
			if (off > 0) h.setHeader("Range", "bytes=" + off + "-");
			var part = new GBProgOut();
			var status = 0;
			var err:String = null;
			var lastT:Float = 0;
			var cl = 0;
			part.onProg = function(n:Int) {
				var now = haxe.Timer.stamp();
				if (now - lastT < 0.25) return;
				lastT = now;
				if (h.responseHeaders != null) for (k in h.responseHeaders.keys()) if (k.toLowerCase() == "content-length") cl = Std.parseInt(h.responseHeaders.get(k));
				var base = status == 206 ? off : 0;
				var cur = base + n;
				var total = cl > 0 ? base + cl : 0;
				var mb = Std.int(cur / 104857.6) / 10;
				if (total > 0) { progress.set(id, cur / total); GBClient.status.set(id, "Descargando " + Std.int(cur / total * 100) + "% (" + mb + "/" + (Std.int(total / 104857.6) / 10) + " MB)"); svcProgress(Std.int(cur / total * 100), Std.int(cur / total * 100) + "%  -  " + mb + " / " + (Std.int(total / 104857.6) / 10) + " MB"); }
				else { progress.set(id, -1); GBClient.status.set(id, "Descargando " + mb + " MB"); svcProgress(-1, mb + " MB"); }
			};
			h.onStatus = function(st:Int) status = st;
			h.onError = function(m:String) err = m;
			try h.customRequest(false, part) catch (e:Dynamic) { if (err == null) err = Std.string(e); }
			if (status == 301 || status == 302 || status == 303 || status == 307 || status == 308) {
				var loc:String = null;
				if (h.responseHeaders != null) for (k in h.responseHeaders.keys()) if (k.toLowerCase() == "location") loc = h.responseHeaders.get(k);
				if (loc == null || ++redirects > 8) throw "Redireccion invalida";
				if (loc.startsWith("/")) {
					var i = url.indexOf("://");
					var e = url.indexOf("/", i + 3);
					loc = (e < 0 ? url : url.substr(0, e)) + loc;
				}
				url = loc;
				continue;
			}
			var pb = part.getBytes();
			if (h.responseHeaders != null && cl == 0) for (k in h.responseHeaders.keys()) if (k.toLowerCase() == "content-length") cl = Std.parseInt(h.responseHeaders.get(k));
			if (status == 416 && acc != null) return acc;
			if (status == 206 && acc != null) {
				var n = Bytes.alloc(acc.length + pb.length);
				n.blit(0, acc, 0, acc.length);
				n.blit(acc.length, pb, 0, pb.length);
				acc = n;
			} else if (status == 200 || (status == 0 && off == 0 && pb.length > 0)) acc = pb;
			var incomplete = err == null && cl > 0 && pb.length < cl;
			if (incomplete) err = "Descarga incompleta";
			if (err == null && (status == 200 || status == 206)) return acc;
			if (status >= 400 && status < 500 && status != 408 && status != 429) throw (err != null ? err : "HTTP " + status);
			if (++tries > 3) throw (err != null ? err : "Error de red");
			var have = acc == null ? 0 : acc.length;
			GBClient.status.set(id, "Reintentando (" + tries + "/3) desde " + (Std.int(have / 104857.6) / 10) + " MB...");
			Sys.sleep(2 * tries);
		}
		return null;
	}

	static function push(o:Dynamic) {
		mutex.acquire();
		done.push(o);
		mutex.release();
	}

	/** Resultados terminados desde la ultima llamada. */
	public static function poll():Array<Dynamic> {
		mutex.acquire();
		var r = done;
		done = [];
		mutex.release();
		return r;
	}

	public static function fetchText(id:String, url:String):Void {
		start();
		q.add({id: id, url: url, kind: "text"});
	}

	public static function fetchBytes(id:String, url:String):Void {
		start();
		q.add({id: id, url: url, kind: "bytes"});
	}

	// ---------- fuentes alternas: Drive, MediaFire, Dropbox... ----------
	static function looksHtml(b:Bytes):Bool {
		if (b == null || b.length < 15) return false;
		var n = b.length < 600 ? b.length : 600;
		var t = b.getString(0, n).toLowerCase();
		return t.indexOf("<!doctype html") >= 0 || t.indexOf("<html") >= 0;
	}

	static function attr(tag:String, name:String):String {
		var k = tag.indexOf(name + "=\"");
		if (k < 0) return null;
		k += name.length + 2;
		var e = tag.indexOf("\"", k);
		return e < 0 ? null : tag.substring(k, e).replace("&amp;", "&");
	}

	/** Drive pide confirmacion en archivos grandes: la pagina trae un formulario con los datos para bajarlo. */
	static function driveForm(html:String):String {
		var a = html.indexOf("<form");
		if (a < 0) return null;
		var fe = html.indexOf(">", a);
		var form = html.substring(a, fe + 1);
		var action = attr(form, "action");
		if (action == null || action.indexOf("google") < 0) return null;
		var q:Array<String> = [];
		var i = html.indexOf("<input", fe);
		var end = html.indexOf("</form>", fe);
		while (i >= 0 && (end < 0 || i < end)) {
			var te = html.indexOf(">", i);
			var tag = html.substring(i, te + 1);
			var nm = attr(tag, "name");
			var vl = attr(tag, "value");
			if (nm != null && vl != null) q.push(StringTools.urlEncode(nm) + "=" + StringTools.urlEncode(vl));
			i = html.indexOf("<input", te);
		}
		return action + (action.indexOf("?") >= 0 ? "&" : "?") + q.join("&");
	}

	static function driveId(url:String):String {
		var k = url.indexOf("/file/d/");
		if (k >= 0) {
			k += 8;
			var e = k;
			while (e < url.length && url.charAt(e) != "/" && url.charAt(e) != "?" && url.charAt(e) != "&") e++;
			return url.substring(k, e);
		}
		k = url.indexOf("id=");
		if (k >= 0) {
			k += 3;
			var e = k;
			while (e < url.length && url.charAt(e) != "&" && url.charAt(e) != "#") e++;
			return url.substring(k, e);
		}
		return null;
	}

	/** Convierte un enlace de pagina (Drive / MediaFire / Dropbox) en un enlace de descarga directa. */
	static function resolve(id:String, url:String):String {
		var l = url.toLowerCase();
		if (l.indexOf("drive.google.com") >= 0 || l.indexOf("drive.usercontent.google.com") >= 0 || l.indexOf("docs.google.com/uc") >= 0) {
			var fid = driveId(url);
			if (fid == null || fid == "") throw "Enlace de Drive invalido";
			return "https://drive.usercontent.google.com/download?id=" + fid + "&export=download&confirm=t";
		}
		if (l.indexOf("mediafire.com") >= 0) {
			status.set(id, "Abriendo MediaFire...");
			var html = HttpUtil.requestText(url);
			var k = html.indexOf("data-scrambled-url=\"");
			if (k >= 0) {
				k += 20;
				var e = html.indexOf("\"", k);
				try {
					var d = haxe.crypto.Base64.decode(html.substring(k, e)).toString();
					if (d.startsWith("http")) return d;
				} catch (ex:Dynamic) {}
			}
			for (pre in ["https://download", "http://download"]) {
				var k2 = html.indexOf(pre);
				if (k2 >= 0) {
					var e2 = k2;
					while (e2 < html.length && html.charAt(e2) != "\"" && html.charAt(e2) != "'" && html.charAt(e2) != " ") e2++;
					return html.substring(k2, e2).replace("&amp;", "&");
				}
			}
			throw "MediaFire: no se encontro el enlace de descarga (archivo borrado o con clave)";
		}
		if (l.indexOf("dropbox.com") >= 0) {
			if (l.indexOf("dl=0") >= 0) return url.replace("dl=0", "dl=1");
			if (l.indexOf("dl=1") >= 0) return url;
			return url + (url.indexOf("?") >= 0 ? "&" : "?") + "dl=1";
		}
		return url;
	}

	/** Descarga un .zip de mod y lo descomprime en la carpeta de mods (en su propio hilo, sin pasar por la cola). */
	public static function install(id:String, url:String, modName:String, replace:String):Void {
		status.set(id, "Descargando...");
		Thread.create(function() {
			try {
				progress.set(id, 0);
				status.set(id, "Resolviendo enlace...");
				var real:String = resolve(id, url);
				var bytes:Bytes = download(id, real);
				if (looksHtml(bytes)) {
					var nu:String = driveForm(bytes.toString());
					if (nu != null) bytes = download(id, nu);
				}
				var isZip = bytes.length > 3 && bytes.get(0) == 0x50 && bytes.get(1) == 0x4B;
				var is7z = bytes.length > 3 && bytes.get(0) == 0x37 && bytes.get(1) == 0x7A && bytes.get(2) == 0xBC && bytes.get(3) == 0xAF;
				var isRar = bytes.length > 3 && bytes.get(0) == 0x52 && bytes.get(1) == 0x61 && bytes.get(2) == 0x72 && bytes.get(3) == 0x21;
				if (!isZip && !is7z && !isRar) throw (looksHtml(bytes) ? "El enlace no entrega un archivo (privado, sin permiso o pide iniciar sesion)" : "El archivo no es .zip, .7z ni .rar");
				var tmpDir = "./.temp/";
				if (!FileSystem.exists(tmpDir)) FileSystem.createDirectory(tmpDir);
				var tmp = tmpDir + "gb_" + id + (isZip ? ".zip" : (is7z ? ".7z" : ".rar"));
				progress.set(id, 1);
				status.set(id, "Guardando " + Std.int(bytes.length / 1048576) + " MB...");
				File.saveBytes(tmp, bytes);
				bytes = null;
				if (replace != null && replace != "") deleteMod(replace);
				var mod = isZip ? extract(id, tmp, modName) : extractExternal(id, tmp, modName);
				try FileSystem.deleteFile(tmp) catch (e:Dynamic) {}
				status.set(id, "Listo");
				finish(id, mod, null);
			} catch (e:Dynamic) {
				status.set(id, "Error");
				finish(id, null, Std.string(e));
			}
		});
	}

	// ------------------------------------------------------------------
	//  Cola de descargas: avanza sola (en hilos), aunque el descargador este cerrado o la app minimizada
	// ------------------------------------------------------------------
	static var pendingSave:Array<Dynamic> = [];
	static var pendingNames:Array<Dynamic> = [];
	static var svcUpdate:Dynamic = null;
	static var svcStop:Dynamic = null;
	static var svcAsk:Dynamic = null;
	static var svcAsked:Bool = false;
	static var tickHooked:Bool = false;
	static var svcLastT:Float = 0;

	static function svcProgress(pct:Int, txt:String):Void {
		#if android
		var now = haxe.Timer.stamp();
		if (now - svcLastT < 1.5) return;
		svcLastT = now;
		try {
			if (svcUpdate != null) {
				var nq:Int = ui.queue.length;
				svcUpdate(Std.string(ui.dlName) + (nq > 0 ? "  (+" + nq + " en cola)" : ""), txt, pct);
			}
		} catch (e:Dynamic) {}
		#end
	}

	static function svcStart(name:String):Void {
		#if android
		svcLastT = haxe.Timer.stamp();
		try { if (svcUpdate != null) svcUpdate(name, "Iniciando...", -1); } catch (e:Dynamic) {}
		#end
	}

	static function svcEnd(t:String, x:String):Void {
		#if android
		try { if (svcStop != null) svcStop(t, x); } catch (e:Dynamic) {}
		#end
	}

	/** Pone un mod a descargar ya, o lo deja en la cola si hay otra descarga en curso. */
	public static function enqueue(j:Dynamic):Void {
		mutex.acquire();
		var busy:Bool = ui.dlId != "";
		if (busy) ui.queue.push(j);
		mutex.release();
		if (!busy) begin(j);
	}

	/** Arranca una descarga (el estado de la cola vive en `ui`). */
	public static function begin(j:Dynamic):Void {
		mutex.acquire();
		var id:String = "dl" + j.fid;
		ui.dlId = id;
		ui.dlName = j.name;
		ui.dlModId = j.modId;
		ui.dlTs = j.ts;
		ui.dlJob = j;
		ui.dirty = true;
		pendingNames.push({id: id, name: j.name});
		mutex.release();
		svcStart(Std.string(j.name));
		install(id, j.url, j.name, j.replace);
	}

	static function finish(id:String, mod:String, err:String):Void {
		mutex.acquire();
		if (ui.dlId != id) { mutex.release(); return; }
		var nm:String = Std.string(ui.dlName);
		ui.history.unshift({name: nm, ok: err == null, msg: err, job: ui.dlJob});
		while (ui.history.length > 30) ui.history.pop();
		if (err == null) {
			pendingSave.push({id: ui.dlModId, name: nm, mod: mod, ts: ui.dlTs});
			ui.doneIds.push(ui.dlModId);
		}
		ui.notice = err == null ? "Instalado: " + mod + ". Abre el selector de mods para usarlo." : "Error: " + err;
		ui.dlId = "";
		ui.dlName = "";
		ui.dlModId = "";
		ui.dlTs = null;
		ui.dlJob = null;
		ui.dirty = true;
		var nxt:Dynamic = ui.queue.length > 0 ? ui.queue.shift() : null;
		mutex.release();
		if (nxt != null) begin(nxt);
		else svcEnd(err == null ? "Mod instalado" : "Error de descarga", err == null ? nm + " listo. Abre el selector de mods." : nm + ": " + err);
	}

	/** Guarda en FlxG.save lo que terminaron los hilos (hilo principal). Se llama solo cada frame y tambien desde el descargador. */
	public static function flushSaved():Void {
		if (pendingSave.length == 0 && pendingNames.length == 0) return;
		mutex.acquire();
		var ps = pendingSave;
		var pn = pendingNames;
		pendingSave = [];
		pendingNames = [];
		mutex.release();
		try {
			if (pn.length > 0) {
				if (FlxG.save.data.gbNames == null) FlxG.save.data.gbNames = {};
				for (n in pn) Reflect.setField(FlxG.save.data.gbNames, n.id, n.name);
			}
			if (ps.length > 0) {
				var l:Array<Dynamic> = FlxG.save.data.gbInstalled != null ? cast FlxG.save.data.gbInstalled : [];
				for (e in ps) {
					var rest:Array<Dynamic> = [];
					for (x in l) { if (Std.string(x.id) != Std.string(e.id)) rest.push(x); }
					rest.push(e);
					l = rest;
				}
				FlxG.save.data.gbInstalled = l;
			}
			FlxG.save.flush();
		} catch (e:Dynamic) { trace("[GB] no se pudo guardar la lista de instalados: " + e); }
	}

	/** Borra la carpeta de un mod instalado (solo un nombre simple dentro de la carpeta de mods). */
	public static function deleteMod(name:String):Bool {
		if (name == null || name == "" || name.indexOf("/") >= 0 || name.indexOf("\\") >= 0 || name.indexOf("..") >= 0) return false;
		var base = ModsFolder.modsPath;
		if (!base.endsWith("/")) base += "/";
		var path = base + name;
		if (!FileSystem.exists(path) || !FileSystem.isDirectory(path)) return true;
		try { rmrf(path); return true; } catch (e:Dynamic) { trace("[GB] no se pudo borrar " + path + ": " + e); }
		return false;
	}

	static function rmrf(p:String) {
		for (f in FileSystem.readDirectory(p)) {
			var fp = p + "/" + f;
			if (FileSystem.isDirectory(fp)) rmrf(fp); else FileSystem.deleteFile(fp);
		}
		FileSystem.deleteDirectory(p);
	}

	static function run(j:Dynamic) {
		try {
			if (j.kind == "text") push({id: j.id, kind: "text", text: HttpUtil.requestText(j.url)});
			else push({id: j.id, kind: "bytes", bytes: HttpUtil.requestBytes(j.url)});
		} catch (e:Dynamic) {
			push({id: j.id, kind: j.kind, error: Std.string(e)});
		}
	}

	static var extractFn:Dynamic = null;

	/** Llamar desde el hilo principal antes de instalar .7z/.rar: hay que resolver la clase Java aqui (los hilos nuevos no ven las clases de la app). */
	public static function prepareArchive():Void {
		#if android
		try {
			if (extractFn == null) extractFn = JNI.createStaticMethod("ce/slice/GBArchive", "extract", "(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;", false, true);
		} catch (e:Dynamic) { trace("[GB] no se pudo preparar el extractor 7z/rar: " + e); }
		try {
			if (svcUpdate == null) {
				svcUpdate = JNI.createStaticMethod("ce/slice/DlService", "update", "(Ljava/lang/String;Ljava/lang/String;I)V", false, true);
				svcStop = JNI.createStaticMethod("ce/slice/DlService", "stop", "(Ljava/lang/String;Ljava/lang/String;)V", false, true);
				svcAsk = JNI.createStaticMethod("ce/slice/DlService", "askPermission", "()V", false, true);
			}
			if (!svcAsked && svcAsk != null) { svcAsked = true; svcAsk(); }
		} catch (e:Dynamic) { trace("[GB] servicio de descargas no disponible: " + e); }
		#end
		if (!tickHooked) { tickHooked = true; try FlxG.signals.preUpdate.add(flushSaved) catch (e:Dynamic) {} }
	}

	/** .7z / .rar: se extraen con Java (junrar y commons-compress) a una carpeta temporal y luego se copian a la carpeta de mods. */
	static function extractExternal(id:String, archive:String, modName:String):String {
		#if android
		if (extractFn == null) prepareArchive();
		if (extractFn == null) throw "El extractor 7z/rar no esta disponible en esta version";
		var stage = "./.temp/gbx_" + id;
		if (FileSystem.exists(stage)) rmrf(stage);
		FileSystem.createDirectory(stage);
		status.set(id, "Extrayendo...");
		var err:String = extractFn(archive, stage);
		try FileSystem.deleteFile(archive) catch (e:Dynamic) {}
		if (err != null && err != "") { try rmrf(stage) catch (e:Dynamic) {} throw "No se pudo extraer: " + err; }

		var files:Array<String> = [];
		walk(stage, "", files);
		var root:String = null;
		var rootDepth:Int = 9999;
		for (f in files) {
			var seg = f.split("/");
			for (i in 0...seg.length) {
				var last = i == seg.length - 1;
				if (ROOT_DIRS.indexOf(seg[i].toLowerCase()) >= 0 && !last) {
					if (i < rootDepth) { rootDepth = i; root = seg.slice(0, i).join("/"); if (root != "") root += "/"; }
					break;
				}
				if (seg[i] == "_polymod_meta.json" && i < rootDepth) { rootDepth = i; root = seg.slice(0, i).join("/"); if (root != "") root += "/"; break; }
			}
		}
		if (root == null) root = "";

		var name = clean(modName);
		if (name == "") name = "mod-" + id;
		var base = ModsFolder.modsPath;
		if (!base.endsWith("/")) base += "/";
		if (!FileSystem.exists(base)) FileSystem.createDirectory(base);
		var dest = name;
		var n = 2;
		while (FileSystem.exists(base + dest)) dest = name + "-" + (n++);
		var destPath = base + dest;
		FileSystem.createDirectory(destPath);

		var total = files.length;
		var k = 0;
		for (f in files) {
			k++;
			if (!f.startsWith(root)) continue;
			var rel = f.substr(root.length);
			var low = rel.toLowerCase();
			if (rel == "" || low.startsWith(".git") || low == "readme.txt" || low.startsWith("__macosx")) continue;
			if (rel.indexOf("..") >= 0) continue;
			if (k % 20 == 0) status.set(id, "Copiando " + k + "/" + total);
			var parts = rel.split("/");
			parts.pop();
			if (parts.length > 0 && !FileSystem.exists(destPath + "/" + parts.join("/"))) FileSystem.createDirectory(destPath + "/" + parts.join("/"));
			File.copy(stage + "/" + f, destPath + "/" + rel);
		}
		try rmrf(stage) catch (e:Dynamic) {}
		return dest;
		#else
		throw "Los .7z y .rar solo se pueden instalar en Android";
		#end
	}

	static function walk(dir:String, rel:String, out:Array<String>) {
		for (f in FileSystem.readDirectory(dir)) {
			var fp = dir + "/" + f;
			var r = rel == "" ? f : rel + "/" + f;
			if (FileSystem.isDirectory(fp)) walk(fp, r, out); else out.push(r);
		}
	}

	static var ROOT_DIRS:Array<String> = ["data", "songs", "images", "scripts", "shared", "music", "sounds", "characters", "stages", "weeks"];

	static function extract(id:String, zipPath:String, modName:String):String {
		var zip = ZipUtil.openZip(zipPath);
		var entries = zip.read();
		// raiz del mod: la carpeta menos profunda que contiene data/, songs/, images/, scripts/...
		var root:String = null;
		var rootDepth:Int = 9999;
		for (e in entries) {
			var seg = e.fileName.split("/");
			for (i in 0...seg.length) {
				var last = i == seg.length - 1;
				if (ROOT_DIRS.indexOf(seg[i].toLowerCase()) >= 0 && !(last && !e.fileName.endsWith("/"))) {
					if (i < rootDepth) { rootDepth = i; root = seg.slice(0, i).join("/"); if (root != "") root += "/"; }
					break;
				}
				if (seg[i] == "_polymod_meta.json" && i < rootDepth) { rootDepth = i; root = seg.slice(0, i).join("/"); if (root != "") root += "/"; break; }
			}
		}
		if (root == null) root = "";

		var name = clean(modName);
		if (name == "") name = "mod-" + id;
		var base = ModsFolder.modsPath;
		if (!base.endsWith("/")) base += "/";
		if (!FileSystem.exists(base)) FileSystem.createDirectory(base);
		var dest = name;
		var n = 2;
		while (FileSystem.exists(base + dest)) dest = name + "-" + (n++);
		var destPath = base + dest;
		FileSystem.createDirectory(destPath);

		var list = [for (e in entries) if (e.fileName.startsWith(root)) e];
		var total = list.length;
		var k = 0;
		for (e in list) {
			k++;
			var rel = e.fileName.substr(root.length);
			if (rel == "") continue;
			var low = rel.toLowerCase();
			if (low.startsWith(".git") || low == "readme.txt" || low.startsWith("__macosx")) continue;
			if (rel.indexOf("..") >= 0) continue; // nunca salir de la carpeta del mod
			if (k % 20 == 0) status.set(id, "Extrayendo " + k + "/" + total);
			if (rel.endsWith("/")) {
				FileSystem.createDirectory(destPath + "/" + rel);
				continue;
			}
			var parts = rel.split("/");
			parts.pop();
			if (parts.length > 0) FileSystem.createDirectory(destPath + "/" + parts.join("/"));
			File.saveBytes(destPath + "/" + rel, ZipUtil.unzip(e));
		}
		return dest;
	}

	static function clean(t:String):String {
		var o = new StringBuf();
		for (i in 0...t.length) {
			var c = t.charAt(i);
			var code = c.charCodeAt(0);
			if ((code >= 48 && code <= 57) || (code >= 65 && code <= 90) || (code >= 97 && code <= 122) || c == "-" || c == "_" || c == ".") o.add(c);
			else if (c == " ") o.add("-");
		}
		return o.toString();
	}
	#else
	public static function poll():Array<Dynamic> return [];
	public static function fetchText(id:String, url:String):Void {}
	public static function fetchBytes(id:String, url:String):Void {}
	public static function install(id:String, url:String, modName:String, replace:String):Void {}
	public static function prepareArchive():Void {}
	public static function enqueue(j:Dynamic):Void {}
	public static function begin(j:Dynamic):Void {}
	public static function flushSaved():Void {}
	public static function clearPending():Void {}
	public static function deleteMod(name:String):Bool return false;
	#end
}
