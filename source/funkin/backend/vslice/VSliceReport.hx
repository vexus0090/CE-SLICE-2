package funkin.backend.vslice;

/**
 * Anota lo que un mod V-Slice pide y no funciona, y lo guarda en `vslice_reporte.txt`.
 */
class VSliceReport {
	public static var path:String = "./vslice_reporte.txt";

	static var imports:Map<String, String> = [];
	static var errors:Map<String, Int> = [];
	static var total:Int = 0;

	public static function reset():Void {
		imports = [];
		errors = [];
		total = 0;
	}

	public static function missingImport(name:String, ?script:String):Void {
		if (imports.exists(name)) return;
		imports.set(name, script == null ? "?" : script);
		save();
	}

	public static function error(where:String, message:String):Void {
		var key = where + " -> " + message;
		var n = errors.get(key);
		if (n != null) {
			errors.set(key, n + 1); // los repetidos solo se cuentan; se escriben al salir
			return;
		}
		if (total >= 200) return;
		total++;
		errors.set(key, 1);
		save();
	}

	public static function save():Void {
		#if sys
		try {
			var out = new StringBuf();
			out.add("REPORTE V-SLICE " + Date.now().toString() + "\n\nIMPORTS SIN SOPORTE\n");
			for (name => script in imports) out.add("- " + name + "  (" + script + ")\n");
			out.add("\nERRORES DE SCRIPTS\n");
			for (key => n in errors) out.add("- [x" + n + "] " + key + "\n");
			sys.io.File.saveContent(path, out.toString());
		} catch (e:Dynamic) {}
		#end
	}
}
