package funkin.backend.vslice;

class VSliceMobileMacro {
	public static macro function embed():haxe.macro.Expr {
		var p = haxe.macro.Context.resolvePath("funkin/backend/vslice/VSliceMobile.txt");
		return macro $v{sys.io.File.getContent(p)};
	}
}
