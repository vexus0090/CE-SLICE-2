package hscript;

class Config {
	// Runs support for custom classes in these
	public static final ALLOWED_CUSTOM_CLASSES = [
		#if !DOCUMENTATION
		"flixel",

		"funkin",
		#if foxlite 
		"foxlite", 
		#end
		#end
	];

	// Runs support for abstract support in these
	public static final ALLOWED_ABSTRACT_AND_ENUM = [
		#if !DOCUMENTATION
		"flixel",
		"openfl",

		"haxe.xml",
		"haxe.CallStack",
		"funkin",
		#if IMGUI_ENABLED
		"lime.tools.imgui",
		#end
		#if foxlite 
		"foxlite" 
		#end
		#end
	];

	// Incase any of your files fail
	// These are the module names
	public static final DISALLOW_CUSTOM_CLASSES = [

	];

	public static final DISALLOW_ABSTRACT_AND_ENUM = [
		"funkin.backend.scripting.events.sprite.PlayAnimContext", // Error: expected member name or ';' after declaration specifiers, Due to define macro from math.h
	];

	@:unreflective
	public static final IMPORT_BLACKLIST:Array<String> = [
		
	];

	/**
	 * Lo pide la version nueva de hscript-improved (VariableCache / Interp): true si la clase esta en IMPORT_BLACKLIST.
	 * Si la lista esta vacia no se bloquea nada.
	 */
	public static function isBlocked(className:String):Bool {
		if (className == null) return false;
		for (b in IMPORT_BLACKLIST) {
			if (className == b || StringTools.startsWith(className, b + ".")) return true;
		}
		return false;
	}
}
