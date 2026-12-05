// Redirige el Character Editor normal a Mi Character Editor (tactil).
// Archivo: mods/TuMod/data/states/CharacterEditor.hx
// (junto a MiCharacterEditor.hx)
function postCreate() {
	var nm:String = "";
	try {
		var cls:Dynamic = Type.resolveClass("funkin.editors.character.CharacterEditor");
		var v:Dynamic = Reflect.field(cls, "__character");
		if (v != null) nm = Std.string(v);
	} catch (ex:Dynamic) {}
	FlxG.switchState(new ModState("MiCharacterEditor", {character: nm}));
}
