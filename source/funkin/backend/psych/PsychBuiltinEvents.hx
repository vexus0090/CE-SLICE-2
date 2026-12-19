package funkin.backend.psych;

import funkin.backend.scripting.Script;
import funkin.game.Character;
import funkin.game.PlayState;

using StringTools;

/** Eventos que Psych trae de fabrica. */
class PsychBuiltinEvents extends Script {
	public function new()
		super("assets/psych/builtin.psych");

	public override function onCreate(path:String) {}

	var lastCamTarget:Int = -99;

	override function onCall(func:String, p:Array<Dynamic>):Dynamic {
		if (func == "onNoteCreation" && p != null && p[0] != null) {
			var ev:Dynamic = p[0];
			if (PsychProps.noteSkin != null && ev.noteSprite == "game/notes/default") ev.noteSprite = PsychProps.noteSkin;
			PsychProps.spawned.push(ev.note);
			return null;
		}
		if (func == "postUpdate" && PsychProps.spawned.length > 0) {
			var list = PsychProps.spawned;
			PsychProps.spawned = [];
			var all:Array<Dynamic> = PsychProps.group("notes");
			for (n in list) {
				var id = all.indexOf(n);
				if (id < 0) continue;
				PsychLuaScript.callAll("onSpawnNote", [id, n.strumID, n.noteType == null ? "" : n.noteType, n.isSustainNote]);
			}
			return null;
		}
		if (func == "onCameraMove") {
			// emula Psych: la camara solo se recoloca sola al cambiar de seccion y no si un script la controla
			var g = PlayState.instance;
			var forced = PsychProps.vars.get("isCameraOnForcedPos") == true;
			if (g.curCameraTarget != lastCamTarget) {
				lastCamTarget = g.curCameraTarget;
				if (!forced) PsychProps.camTaken = false;
			}
			if ((forced || PsychProps.camTaken) && p != null && p[0] != null) p[0].cancel();
			return null;
		}
		if (func != "onEvent" || p[0].event.name != "Psych Event") return null;
		var params:Array<Dynamic> = p[0].event.params;
		var name:String = params[0];
		var a:String = params[1] == null ? "" : Std.string(params[1]);
		var b:String = params[2] == null ? "" : Std.string(params[2]);
		var game = PlayState.instance;
		switch (name) {
			case "Add Camera Zoom":
				var z = Std.parseFloat(a), h = Std.parseFloat(b);
				flixel.FlxG.camera.zoom += Math.isNaN(z) ? 0.015 : z;
				game.camHUD.zoom += Math.isNaN(h) ? 0.03 : h;
			case "Play Animation":
				var line = slot(b);
				var sl = game.strumLines.members[line];
				if (sl != null) for (c in sl.characters) c.playAnim(a, true);
			case "Change Character":
				change(slot(a), b.trim());
		}
		return null;
	}

	static function slot(v:String):Int
		return switch (v.toLowerCase().trim()) {
			case "bf" | "boyfriend" | "1": 1;
			case "gf" | "girlfriend" | "2": 2;
			default: 0;
		}

	static function change(line:Int, name:String) {
		var game = PlayState.instance;
		var sl = game.strumLines.members[line];
		if (sl == null || sl.characters.length == 0) return;
		var old = sl.characters[0];
		if (old.curCharacter == name) return;
		var char = new Character(0, 0, name, old.isPlayer);
		game.stage.applyCharStuff(char, ["dad", "boyfriend", "girlfriend"][line], 0);
		sl.characters[0] = char;
		game.remove(old, true);
		old.destroy();
		var icon = line == 1 ? game.iconP1 : (line == 0 ? game.iconP2 : null);
		if (icon != null) icon.setIcon(char.getIcon());
	}
}
