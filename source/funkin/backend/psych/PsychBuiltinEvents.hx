package funkin.backend.psych;

import funkin.backend.scripting.Script;
import funkin.game.Character;
import funkin.game.PlayState;

using StringTools;

/** Eventos que Psych trae de fabrica. */
class PsychBuiltinEvents extends Script {
	static var camLogs:Int = 0;
	public function new()
		super("assets/psych/builtin.psych");

	public override function onCreate(path:String) {}

	var lastCamTarget:Int = -99;
	var lastDown:Bool = false;

	override function onCall(func:String, p:Array<Dynamic>):Dynamic {
		if (func == "postCreate") {
			var sk = PsychProps.songSkin();
			if (sk != null) for (sl in PlayState.instance.strumLines.members) for (st in sl.members) PsychProps.setField(st, "texture", sk);
			// los .lua cambian las notas en onCreatePost, cuando Codename ya las creo: se aplican a las existentes
			var sls = PlayState.instance.strumLines.members;
			for (i in 0...sls.length) {
				if (sls[i] == null) continue;
				sls[i].notes.forEach(function(n:funkin.game.Note) {
					var ov:Dynamic = PsychProps.overridesOf(n, i);
					if (ov == null) return;
					if (ov.texture != null && Std.string(ov.texture) != "") {
						var sx = n.scale.x, sy = n.scale.y;
						PsychProps.setField(n, "texture", ov.texture);
						n.scale.set(sx, sy);
						n.updateHitbox();
					}
					if (ov.ignoreNote != null) n.avoid = ov.ignoreNote == true || ov.ignoreNote == "true";
					if (ov.noAnimation == true) n.extra.set("psych_noAnim", true);
					if (ov.visible == false) n.visible = false;
				});
			}
			return null;
		}
		if (func == "onNoteCreation" && p != null && p[0] != null) {
			var ev:Dynamic = p[0];
			var skin = PsychProps.songSkin();
			if (skin != null && ev.noteSprite == "game/notes/default") ev.noteSprite = skin;
			var ov:Dynamic = PsychProps.overridesOf(ev.note, ev.strumLineID);
			if (ov != null) {
				var nt:funkin.game.Note = ev.note;
				if (ov.texture != null && Std.string(ov.texture) != "") ev.noteSprite = PsychProps.resolveSkin(Std.string(ov.texture));
				if (ov.animSuffix != null) ev.animSuffix = Std.string(ov.animSuffix);
				if (ov.ignoreNote != null) nt.avoid = ov.ignoreNote == true || ov.ignoreNote == "true";
				if (ov.noAnimation == true) nt.extra.set("psych_noAnim", true);
				if (ov.visible == false) nt.visible = false;
			}
			PsychProps.spawned.push(ev.note);
			return null;
		}
		if ((func == "onPlayerHit" || func == "onDadHit") && p != null && p[0] != null) {
			var hit:Dynamic = p[0];
			var hn:funkin.game.Note = hit.note;
			if (hn != null) {
				var src:funkin.game.Note = (hn.isSustainNote && hn.sustainParent != null) ? hn.sustainParent : hn;
				if (hn.extra.get("psych_noAnim") == true || src.extra.get("psych_noAnim") == true) hit.animCancelled = true;
				// nota "GF Sing": canta la novia en vez del personaje de la strumline
				if (src.noteType == "GF Sing") {
					for (sl in PlayState.instance.strumLines.members)
						if (sl != null && sl.data != null && sl.data.position == "girlfriend" && sl.characters.length > 0) { hit.characters = sl.characters; break; }
				}
			}
			return null;
		}
		if (func == "postUpdate") {
			// el downscroll puede cambiar despues de cargar los scripts (controles de V-Slice, opciones): se les avisa
			var dn = PsychProps.isDownscroll();
			if (dn != lastDown) {
				lastDown = dn;
				PsychLuaScript.setAll("downscroll", dn);
			}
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
				if (camLogs++ < 12) trace("[Psych][Cam] objetivo=" + g.curCameraTarget + " forced=" + forced + " taken=" + PsychProps.camTaken + " pos=" + (p != null && p[0] != null ? Std.string(p[0].position) : "?") + " camFollow=" + g.camFollow.x + "," + g.camFollow.y + " zoom=" + flixel.FlxG.camera.zoom + " defZoom=" + g.defaultCamZoom + " camZooming=" + g.camZooming);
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
