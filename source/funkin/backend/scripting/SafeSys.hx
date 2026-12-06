package funkin.backend.scripting;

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
