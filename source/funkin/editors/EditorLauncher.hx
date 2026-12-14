package funkin.editors;

import flixel.FlxState;
import funkin.backend.scripting.ModState;
import funkin.editors.character.CharacterEditor;
import funkin.editors.stage.StageEditor;

/**
 * Abre los editores. En movil usa el editor tactil (script data/states/Mi*Editor.hx) si existe;
 * si no existe, abre el editor normal (antes se cambiaba de state dentro de create() y crasheaba).
 */
class EditorLauncher {
	static function has(name:String):Bool {
		#if mobile
		try {
			var p = Paths.script("data/states/" + name);
			return openfl.utils.Assets.exists(p);
		} catch (e:Dynamic) {}
		#end
		return false;
	}

	public static function character(name:String):FlxState {
		if (has("MiCharacterEditor")) return new ModState("MiCharacterEditor", {character: name});
		return new CharacterEditor(name);
	}

	public static function stage(name:String):FlxState {
		if (has("MiStageEditor")) return new ModState("MiStageEditor", {stage: name});
		return new StageEditor(name);
	}
}
