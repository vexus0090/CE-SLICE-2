package funkin.backend.psych;

#if PSYCH_LUA
import llua.Convert;
import llua.Lua;
import llua.State;

/** Puente que linc_luajit llama cuando Lua invoca una funcion registrada. */
class PsychCallbacks {
	static var ready = false;

	public static function init() {
		if (ready) return;
		ready = true;
		Lua.set_callbacks_function(cpp.Callable.fromStaticFunction(call));
	}

	static function call(l:State, fname:String):Int {
		try {
			var f:Dynamic = Lua_helper.callbacks.get(fname);
			if (f == null) return 0;
			var args:Array<Dynamic> = [for (i in 0...Lua.gettop(l)) Convert.fromLua(l, i + 1)];
			var ret:Dynamic = Reflect.callMethod(null, f, args);
			if (ret != null) {
				Convert.toLua(l, ret);
				return 1;
			}
		} catch (e:Dynamic) {
			Logs.warn('[Psych Lua] $fname: ${Std.string(e)}');
		}
		return 0;
	}
}
#end
