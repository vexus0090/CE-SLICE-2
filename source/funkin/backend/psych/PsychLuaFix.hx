package funkin.backend.psych;

#if macro
import haxe.macro.Context;
import haxe.macro.Compiler;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

/**
 * En Android el motor de LuaJIT (ensamblador) se cae al compilar cualquier codigo Lua.
 * Esta macro cambia, durante la compilacion, la libreria LuaJIT de linc_luajit por Lua 5.1 clasico
 * compilado desde el codigo fuente en building/lua51 (C puro, funciona en cualquier celular).
 * La interfaz de Haxe (llua.*) es la misma, no cambia nada del resto del codigo.
 */
class PsychLuaFix {
	static inline var DIR = "building/lua51";
	static inline var MARK = "CE-SLICE-LUA51";

	static function up(p:String, n:Int):String {
		for (i in 0...n) p = Path.directory(p);
		return p;
	}

	public static function run() {
		try {
			var luaHx = FileSystem.fullPath(Context.resolvePath("llua/Lua.hx"));
			var xmlPath = up(luaHx, 2) + "/linc/linc_lua.xml";
			if (!FileSystem.exists(xmlPath)) return fail("no existe " + xmlPath);

			// raiz del proyecto: buscamos building/lua51
			var candidates:Array<String> = [];
			try candidates.push(up(FileSystem.fullPath(Context.resolvePath("funkin/backend/psych/PsychMod.hx")), 5)) catch (e) {}
			var cwd = Path.removeTrailingSlashes(FileSystem.fullPath(Sys.getCwd()));
			for (i in 0...8) { candidates.push(cwd); cwd = Path.directory(cwd); }
			var src:String = null;
			for (c in candidates) if (c != null && c != "" && FileSystem.exists(c + "/" + DIR + "/lapi.c")) { src = c + "/" + DIR; break; }
			if (src == null) return fail("no encontre " + DIR + " (probe: " + candidates.join(" | ") + ")");

			var xml = File.getContent(xmlPath);
			if (xml.indexOf(MARK) < 0) {
				if (!FileSystem.exists(xmlPath + ".orig")) File.saveContent(xmlPath + ".orig", xml);
				// 1) fuera la libreria LuaJIT de Android
				var re = ~/<section if="android">[\s\S]*?<\/section>/;
				if (!re.match(xml)) return fail("no encontre la seccion android en linc_lua.xml");
				xml = re.replace(xml, "<!-- " + MARK + ": libluajit de Android reemplazada por Lua 5.1 -->");
				// 2) compilamos Lua 5.1 como C
				var files = [for (f in FileSystem.readDirectory(src)) if (StringTools.endsWith(f, ".c") && f != "lua.c") f];
				files.sort(Reflect.compare);
				var entries = [for (f in files) '        <file name="' + src + "/" + f + '" if="android"/>'].join("\n");
				var marker = "<compilerflag value='-I${LINC_LUA_PATH}/linc/'/>";
				if (xml.indexOf(marker) < 0) return fail("no encontre el punto de insercion en linc_lua.xml");
				xml = StringTools.replace(xml, marker, marker + "\n" + entries);
				File.saveContent(xmlPath, xml);
				Sys.println("[PsychLuaFix] Lua 5.1 incluido en " + xmlPath + " (" + files.length + " archivos desde " + src + ")");
			} else {
				Sys.println("[PsychLuaFix] linc_lua.xml ya estaba parchado");
			}
			Compiler.define("PSYCH_LUA51", "1");
		} catch (e) {
			fail("error: " + e);
		}
	}

	static function fail(msg:String) {
		Sys.println("[PsychLuaFix] FALLO: " + msg);
		Context.warning("[PsychLuaFix] " + msg, Context.currentPos());
	}
}
#end
