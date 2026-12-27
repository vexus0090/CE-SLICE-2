package funkin.backend.psych;

#if sys
import sys.io.File;
import sys.FileSystem;

/**
 * Lee logs/latest.log y escribe logs/diagnostico.txt: un resumen corto de lo que fallo en el mod
 * (funciones Lua que faltan, variables de Haxe, shaders que no compilan, errores repetidos, archivos que faltan, lag).
 * Se actualiza al terminar/salir de una cancion. Solo lee el log, no cambia nada del juego.
 */
class PsychDiag {
	static var lastSave:Float = 0;

	public static function save(force:Bool = false):Void {
		try {
			var now = haxe.Timer.stamp();
			if (!force && now - lastSave < 5) return;
			lastSave = now;
			var dir = funkin.backend.utils.StorageUtil.storageDirectory + "logs/";
			var src = dir + "latest.log";
			if (!FileSystem.exists(src)) return;
			var lines = File.getContent(src).split("\n");

			var missingFns:Map<String, Int> = [];
			var unknownVars:Map<String, Int> = [];
			var luaErrs:Map<String, Int> = [];
			var skipped:Array<String> = [];
			var missingFiles:Map<String, Int> = [];
			var shaders:Array<String> = [];
			var lagCount = 0, lagMax = 0;
			var otherErr:Map<String, Int> = [];

			var reFn = ~/attempt to call (?:global|field|method) '([^']+)'/;
			var reVar = ~/Unknown variable: (\S+)/;
			var reNum = ~/\d+/g;
			var reTail = ~/ \(x\d+\)$/;
			var reLag = ~/tardo (\d+) ms/;
			var reHead = ~/^\[[^\]]*\]\s*/;
			var i = 0;
			while (i < lines.length) {
				var raw = lines[i];
				i++;
				var l = reHead.replace(raw, "");
				if (raw.indexOf("[LAG]") >= 0) {
					if (reLag.match(raw)) { lagCount++; var ms = Std.parseInt(reLag.matched(1)); if (ms != null && ms > lagMax) lagMax = ms; }
					continue;
				}
				if (raw.indexOf("Error compiling") >= 0) {
					var s = "";
					var n = 0;
					while (i < lines.length && n < 4 && lines[i].indexOf("[") != 0) { s += "    " + StringTools.trim(lines[i]) + "\n"; i++; n++; }
					shaders.push(s);
					continue;
				}
				if (l.indexOf("[Psych] omitido:") >= 0) { if (skipped.indexOf(l) < 0) skipped.push(l); continue; }
				if (l.indexOf("no se pudo leer") >= 0 || l.indexOf("No se encontr") >= 0 || l.indexOf("Could not find") >= 0 || l.indexOf("not found") >= 0 && raw.indexOf("ERROR") >= 0) {
					bump(missingFiles, reNum.replace(l, "#"));
					continue;
				}
				if (reFn.match(l)) {
					var who = reFn.matched(1);
					bump(missingFns, who);
					continue;
				}
				if (reVar.match(l)) { bump(unknownVars, reVar.matched(1)); continue; }
				if (l.indexOf("[Psych Lua]") >= 0) { bump(luaErrs, reNum.replace(reTail.replace(l, ""), "#")); continue; }
				if (raw.indexOf("ERROR") >= 0) bump(otherErr, reNum.replace(l, "#"));
			}

			var b = new StringBuf();
			b.add("DIAGNOSTICO CE-SLICE (resumen de logs/latest.log)\n\n");
			section(b, "FUNCIONES DE LUA QUE FALTAN (hay que agregarlas)", missingFns);
			section(b, "VARIABLES/CLASES DE HAXE DESCONOCIDAS", unknownVars);
			b.add("SHADERS QUE NO COMPILARON: " + shaders.length + "\n");
			var shown = 0;
			for (s in shaders) { if (shown++ < 6) b.add(s); }
			b.add("\n");
			section(b, "ERRORES DE SCRIPTS LUA (nil, etc.; el numero es cuantas veces)", luaErrs);
			section(b, "ARCHIVOS QUE FALTAN", missingFiles);
			if (skipped.length > 0) { b.add("SCRIPTS OMITIDOS\n"); for (s in skipped) b.add("  " + s + "\n"); b.add("\n"); }
			section(b, "OTROS ERRORES", otherErr);
			b.add("LAG: " + lagCount + " eventos lentos, el peor de " + lagMax + " ms\n");
			File.saveContent(dir + "diagnostico.txt", b.toString());
		} catch (e) {}
	}

	static function bump(m:Map<String, Int>, k:String):Void m.set(k, (m.exists(k) ? m.get(k) : 0) + 1);

	static function section(b:StringBuf, title:String, m:Map<String, Int>):Void {
		var keys = [for (k in m.keys()) k];
		keys.sort((a, c) -> m.get(c) - m.get(a));
		b.add(title + ": " + keys.length + "\n");
		var n = 0;
		for (k in keys) {
			if (n++ >= 25) { b.add("  ...y " + (keys.length - 25) + " mas\n"); break; }
			b.add("  [" + m.get(k) + "] " + (k.length > 230 ? k.substr(0, 230) : k) + "\n");
		}
		b.add("\n");
	}
}
#else
class PsychDiag {
	public static function save(force:Bool = false):Void {}
}
#end
