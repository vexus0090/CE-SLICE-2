package funkin.backend.utils;

#if sys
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
class GBClient {
	public static var status:Map<String, String> = new Map();

	#if sys
	static var mutex:Mutex = new Mutex();
	static var done:Array<Dynamic> = [];
	static var q:Deque<Dynamic> = new Deque();
	static var started:Bool = false;

	static function start() {
		if (started) return;
		started = true;
		for (i in 0...3) Thread.create(function() {
			while (true) {
				var j:Dynamic = q.pop(true);
				run(j);
			}
		});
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

	/** Descarga un .zip de mod y lo descomprime en la carpeta de mods (en su propio hilo, sin pasar por la cola). */
	public static function install(id:String, url:String, modName:String, replace:String):Void {
		status.set(id, "Descargando...");
		Thread.create(function() {
			try {
				var bytes:Bytes = HttpUtil.requestBytes(url);
				var isZip = bytes.length > 3 && bytes.get(0) == 0x50 && bytes.get(1) == 0x4B;
				var is7z = bytes.length > 3 && bytes.get(0) == 0x37 && bytes.get(1) == 0x7A && bytes.get(2) == 0xBC && bytes.get(3) == 0xAF;
				var isRar = bytes.length > 3 && bytes.get(0) == 0x52 && bytes.get(1) == 0x61 && bytes.get(2) == 0x72 && bytes.get(3) == 0x21;
				if (!isZip && !is7z && !isRar) throw "El archivo no es .zip, .7z ni .rar";
				var tmpDir = "./.temp/";
				if (!FileSystem.exists(tmpDir)) FileSystem.createDirectory(tmpDir);
				var tmp = tmpDir + "gb_" + id + (isZip ? ".zip" : (is7z ? ".7z" : ".rar"));
				status.set(id, "Guardando " + Std.int(bytes.length / 1048576) + " MB...");
				File.saveBytes(tmp, bytes);
				bytes = null;
				if (replace != null && replace != "") deleteMod(replace);
				var mod = isZip ? extract(id, tmp, modName) : extractExternal(id, tmp, modName);
				try FileSystem.deleteFile(tmp) catch (e:Dynamic) {}
				status.set(id, "Listo");
				push({id: id, kind: "install", mod: mod});
			} catch (e:Dynamic) {
				status.set(id, "Error");
				push({id: id, kind: "install", error: Std.string(e)});
			}
		});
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
		#end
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
	public static function deleteMod(name:String):Bool return false;
	#end
}
