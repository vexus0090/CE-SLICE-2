package funkin.backend.psych;

#if macro
import haxe.macro.Context;
import sys.FileSystem;
import sys.io.File;

/**
 * Reemplaza la libluajit de Android ARM64 que trae linc_luajit (muy vieja, se cae en cuanto
 * ejecuta cualquier codigo Lua en celulares modernos) por una LuaJIT 2.1 reciente.
 * Corre durante la compilacion de Haxe, antes de que hxcpp enlace la libreria.
 */
class PsychLuaFix {
	public static function run() {
		try {
			var luaHx = Context.resolvePath("llua/Lua.hx");
			var libRoot = haxe.io.Path.directory(haxe.io.Path.directory(luaHx)); // raiz del haxelib linc_luajit
			var target = libRoot + "/lib/lua/lib/Android/libluajit-64.a";

			var psychHx = Context.resolvePath("funkin/backend/psych/PsychMod.hx");
			var root = psychHx;
			for (i in 0...5) root = haxe.io.Path.directory(root); // .../source/funkin/backend/psych/X.hx -> raiz del repo
			var replacement = root + "/building/luajit/libluajit-64.a";

			if (!FileSystem.exists(replacement)) {
				Context.warning("[PsychLuaFix] no existe " + replacement, Context.currentPos());
				return;
			}
			if (!FileSystem.exists(target)) {
				Context.warning("[PsychLuaFix] no existe " + target, Context.currentPos());
				return;
			}
			if (FileSystem.stat(target).size == FileSystem.stat(replacement).size) {
				Sys.println("[PsychLuaFix] libluajit ya reemplazada");
				haxe.macro.Compiler.define("PSYCH_LUAJIT_SWAPPED", "1");
				return;
			}
			File.copy(replacement, target);
			Sys.println("[PsychLuaFix] libluajit de Android reemplazada: " + target);
			haxe.macro.Compiler.define("PSYCH_LUAJIT_SWAPPED", "1");
		} catch (e) {
			Context.warning("[PsychLuaFix] " + e, Context.currentPos());
		}
	}
}
#end
