package funkin.backend.psych;

#if macro
import haxe.macro.Context;
import haxe.macro.Compiler;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

/**
 * Reemplaza la libluajit de Android ARM64 que trae linc_luajit (LuaJIT 2.1.0-beta, de 2017: se cae
 * al compilar/ejecutar cualquier codigo Lua en celulares modernos) por una LuaJIT 2.1 reciente.
 * Corre durante la compilacion de Haxe, antes de que hxcpp enlace la libreria.
 */
class PsychLuaFix {
	static inline var REL = "building/luajit/libluajit-64.a";

	static function up(p:String, n:Int):String {
		for (i in 0...n) p = Path.directory(p);
		return p;
	}

	public static function run() {
		try {
			// 1) libreria vieja: raiz del haxelib linc_luajit (siempre ruta absoluta)
			var luaHx = FileSystem.fullPath(Context.resolvePath("llua/Lua.hx"));
			var target = up(luaHx, 2) + "/lib/lua/lib/Android/libluajit-64.a";

			// 2) libreria nueva: buscamos la raiz del proyecto por varios caminos
			var candidates:Array<String> = [];
			try candidates.push(up(FileSystem.fullPath(Context.resolvePath("funkin/backend/psych/PsychMod.hx")), 5)) catch (e) {}
			var cwd = Path.removeTrailingSlashes(FileSystem.fullPath(Sys.getCwd()));
			for (i in 0...8) { candidates.push(cwd); cwd = Path.directory(cwd); }
			var replacement:String = null;
			for (c in candidates) if (c != null && c != "" && FileSystem.exists(c + "/" + REL)) { replacement = c + "/" + REL; break; }

			if (replacement == null) return fail("no encontre " + REL + " (probe: " + candidates.join(" | ") + ")");
			if (!FileSystem.exists(target)) return fail("no existe la libreria vieja: " + target);

			if (FileSystem.stat(target).size != FileSystem.stat(replacement).size) {
				File.copy(replacement, target);
				Sys.println("[PsychLuaFix] libluajit de Android reemplazada: " + target + " <- " + replacement);
			} else {
				Sys.println("[PsychLuaFix] libluajit ya estaba reemplazada: " + target);
			}
			Compiler.define("PSYCH_LUAJIT_SWAPPED", "1");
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
