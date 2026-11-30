package funkin.backend.vslice.api;

/**
 * Sustituto de las clases de V-Slice que no existen en Codename (Save, Highscore, Scoring, Level, ...).
 * El script carga igual; los miembros que use simplemente no hacen nada o valen null.
 */
class VSStub {
	public static var instance:VSStub = new VSStub();

	public function new() {}

	// utilidades que los scripts suelen llamar sobre estas clases
	public static function vibrate(?a:Dynamic, ?b:Dynamic, ?c:Dynamic, ?d:Dynamic):Void {}
	public static function cacheSound(?a:Dynamic):Void {}
	public static function cacheTexture(?a:Dynamic):Void {}
	public static function playOnce(?a:Dynamic, ?b:Dynamic):Void {}
}
