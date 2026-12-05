// Redirige el Stage Editor normal a Mi Stage Editor (tactil, estilo Nova).
function postCreate() {
	var nm:String = "";
	try {
		var cls:Dynamic = Type.resolveClass("funkin.editors.stage.StageEditor");
		var v:Dynamic = Reflect.field(cls, "__stage");
		if (v != null) nm = Std.string(v);
	} catch (ex:Dynamic) {}
	FlxG.switchState(new ModState("MiStageEditor", {stage: nm}));
}
