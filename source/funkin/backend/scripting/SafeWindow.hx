package funkin.backend.scripting;

/**
 * `window` para scripts en Android/movil: los mods de PC (Bikini Horrors, etc.) cambian el tamano,
 * la posicion, el modo sin bordes o maximizado de la ventana. En el telefono eso no tiene sentido
 * (y puede romper la superficie de dibujo), asi que se guardan los valores pero no se toca la ventana real.
 */
class SafeWindow {
	public var x:Int = 0;
	public var y:Int = 0;
	public var maximized:Bool = false;
	public var minimized:Bool = false;
	public var fullscreen:Bool = false;
	public var borderless:Bool = false;
	public var resizable:Bool = true;
	public var title:String = "";
	public var visible:Bool = true;
	public var width(get, set):Int;
	public var height(get, set):Int;
	public var scale(get, never):Float;
	public var display(get, never):Dynamic;

	var fakeW:Int = -1;
	var fakeH:Int = -1;

	public function new() {}

	function get_width():Int return fakeW >= 0 ? fakeW : Std.int(lime.app.Application.current.window.width);
	function get_height():Int return fakeH >= 0 ? fakeH : Std.int(lime.app.Application.current.window.height);
	function set_width(v:Int):Int return fakeW = v;
	function set_height(v:Int):Int return fakeH = v;
	function get_scale():Float return lime.app.Application.current.window.scale;
	function get_display():Dynamic {
		var w = Std.int(lime.app.Application.current.window.width);
		var h = Std.int(lime.app.Application.current.window.height);
		return {bounds: {x: 0, y: 0, width: w, height: h}, currentMode: {width: w, height: h, refreshRate: 60}, name: "mobile"};
	}

	public function resize(w:Int, h:Int):Void {
		fakeW = w;
		fakeH = h;
	}
	public function move(nx:Int, ny:Int):Void {
		x = nx;
		y = ny;
	}
	public function setIcon(?_:Dynamic):Void {}
	public function focus():Void {}
	public function alert(?msg:String, ?t:String):Void {}
	public function setMinSize(?_:Dynamic, ?__:Dynamic):Void {}
	public function setMaxSize(?_:Dynamic, ?__:Dynamic):Void {}
	public function close():Void {}
}

/** `Sys` para scripts en movil: no se ejecutan comandos ni programas del sistema. */
class SafeSys {
	public static function command(cmd:String, ?args:Array<String>):Int return 0;
	public static function getEnv(s:String):String return null;
	public static function putEnv(s:String, v:String):Void {}
	public static function environment():Map<String, String> return new Map();
	public static function systemName():String return "Android";
	public static function time():Float return Sys.time();
	public static function cpuTime():Float return Sys.cpuTime();
	public static function sleep(s:Float):Void {}
	public static function args():Array<String> return [];
	public static function getCwd():String return Sys.getCwd();
	public static function programPath():String return Sys.programPath();
	public static function exit(code:Int):Void {}
}
