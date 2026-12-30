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

	var ovLate:Bool = false;
	var dbgTick:Int = 0;
	var dbgLogs:Int = 0;
	var dodgeLogs:Int = 0;
	var modSplash:String = null;
	var typeTex:Map<String, String> = [];

	/** Respaldo: textura que el .lua del tipo de nota asigna (setPropertyFromGroup(...,'texture','X')). */
	function typeTexture(t:String):String {
		if (typeTex.exists(t)) return typeTex.get(t);
		var r:String = null;
		try {
			var f = Paths.file('custom_notetypes/$t.lua');
			var txt:String = Assets.exists(f) ? Assets.getText(f) : null;
			if (txt == null && sys.FileSystem.exists(f)) txt = sys.io.File.getContent(f);
			trace("[Psych][Dodge] lua " + f + " leido=" + (txt != null));
			if (txt != null) {
				for (ln in txt.split("\n")) {
					if (ln.indexOf("--") >= 0 && ln.indexOf("--") < ln.indexOf("texture")) continue;
					var re = ~/['"]texture['"]\s*,\s*['"]([^'"]+)['"]/;
					if (re.match(ln)) { r = re.matched(1); break; }
				}
			}
		} catch (e) { trace("[Psych][Dodge] error: " + e); }
		typeTex.set(t, r);
		return r;
	}

	/** los .lua cambian las notas en onCreatePost, cuando Codename ya las creo: se aplican a las existentes */
	function applyNoteOverrides(why:String) {
		var sls = PlayState.instance.strumLines.members;
		var total = 0, done = 0, fail = 0;
		for (i in 0...sls.length) {
			if (sls[i] == null) continue;
			sls[i].notes.forEach(function(n:funkin.game.Note) {
				total++;
				var ov:Dynamic = PsychProps.overridesOf(n, i);
				if (ov == null) return;
				if (ov.texture != null && Std.string(ov.texture) != "") {
					var tex = PsychProps.resolveSkin(Std.string(ov.texture));
					if (n.extra.get("texture") != tex) {
						var sx = n.scale.x, sy = n.scale.y;
						if (Paths.getFrames(tex) == null) { if (fail++ < 3) trace("[Psych] textura de nota no encontrada: " + tex); }
						else {
							PsychProps.setField(n, "texture", tex);
							n.scale.set(sx, sy);
							n.updateHitbox();
							done++;
						}
					}
				}
				if (ov.ignoreNote != null) n.avoid = ov.ignoreNote == true || ov.ignoreNote == "true";
				if (ov.noAnimation == true) n.extra.set("psych_noAnim", true);
				if (ov.visible == false) n.visible = false;
			});
		}
		var cnt = 0;
		for (k in PsychProps.noteOv.keys()) cnt++;
		trace("[Psych] notas (" + why + "): " + total + " creadas, " + cnt + " con cambios de Lua, " + done + " con textura nueva");
	}

	var lastCamTarget:Int = -99;
	var lastDown:Bool = false;

	override function onCall(func:String, p:Array<Dynamic>):Dynamic {
		if (func == "postCreate") {
			var sk = PsychProps.songSkin();
			if (sk != null) for (sl in PlayState.instance.strumLines.members) for (st in sl.members) PsychProps.setField(st, "texture", sk);
			applyNoteOverrides("postCreate");
			return null;
		}
		if (func == "onNoteCreation" && p != null && p[0] != null) {
			var ev:Dynamic = p[0];
			var skin = PsychProps.songSkin();
			if (skin != null && ev.noteSprite == "game/notes/default") ev.noteSprite = skin;
			if (modSplash == null) modSplash = (Paths.getFrames("noteSplashes") != null) ? "psych-default" : "";
			if (modSplash != "" && ev.note.splash == "default") ev.note.splash = modSplash;
			var ov:Dynamic = PsychProps.overridesOf(ev.note, ev.strumLineID);
			if (ov == null && ev.noteType != null && ev.noteType != "") ov = PsychProps.typeOv.get(ev.noteType);
			if ((ov == null || ov.texture == null) && ev.noteType != null && ev.noteType != "") {
				var ts = typeTexture(ev.noteType);
				if (ts != null) { if (ov == null) ov = {}; ov = Reflect.copy(ov); ov.texture = ts; }
			}
			if (ov != null) {
				var nt:funkin.game.Note = ev.note;
				if (ov.texture != null && Std.string(ov.texture) != "") ev.noteSprite = PsychProps.resolveSkin(Std.string(ov.texture));
				if (ov.animSuffix != null) ev.animSuffix = Std.string(ov.animSuffix);
				if (ov.ignoreNote != null) nt.avoid = ov.ignoreNote == true || ov.ignoreNote == "true";
				if (ov.noAnimation == true) nt.extra.set("psych_noAnim", true);
				if (ov.visible == false) nt.visible = false;
				nt.extra.set("psych_ov", ov);
			}
			if (ev.noteType == "Dodge Note" && dodgeLogs++ < 4) {
				var rs = ov != null && ov.texture != null ? PsychProps.resolveSkin(Std.string(ov.texture)) : "";
				trace("[Psych][Dodge] key=" + PsychProps.noteKey(ev.strumLineID, ev.note.strumTime, ev.note.noteData) + " ov=" + (ov != null) + " tex=" + (ov != null ? ov.texture : null) + " resuelto=" + rs + " frames=" + (rs != "" && Paths.getFrames(rs) != null) + " sprite=" + ev.noteSprite);
			}
			PsychProps.spawned.push(ev.note);
			return null;
		}
		if (func == "onPlayerMiss" && p != null && p[0] != null) {
			var me:Dynamic = p[0];
			var mn:funkin.game.Note = me.note;
			if (mn != null) {
				var ms:funkin.game.Note = (mn.isSustainNote && mn.sustainParent != null) ? mn.sustainParent : mn;
				var mov:Dynamic = ms.extra.get("psych_ov");
				if (mov != null && mov.missHealth != null) { var mh = Std.parseFloat(Std.string(mov.missHealth)); if (!Math.isNaN(mh)) me.healthGain = -Math.abs(mh); }
			}
			return null;
		}
		if ((func == "onPlayerHit" || func == "onDadHit") && p != null && p[0] != null) {
			var hit:Dynamic = p[0];
			var hn:funkin.game.Note = hit.note;
			if (hn != null) {
				var src:funkin.game.Note = (hn.isSustainNote && hn.sustainParent != null) ? hn.sustainParent : hn;
				if (hn.extra.get("psych_noAnim") == true || src.extra.get("psych_noAnim") == true) hit.animCancelled = true;
				var sov:Dynamic = src.extra.get("psych_ov");
				if (sov != null && sov.hitHealth != null) { var hh = Std.parseFloat(Std.string(sov.hitHealth)); if (!Math.isNaN(hh)) hit.healthGain = hh; }
				if (sov != null && sov.hitCausesMiss == true) { hit.healthGain = 0; hit.countAsCombo = false; }
				// nota "GF Sing": canta la novia en vez del personaje de la strumline
				if (src.noteType == "GF Sing") {
					for (sl in PlayState.instance.strumLines.members)
						if (sl != null && sl.data != null && sl.data.position == "girlfriend" && sl.characters.length > 0) { hit.characters = sl.characters; break; }
				}
			}
			return null;
		}
		if (func == "postUpdate") {
			// si el mod dibuja su propia barra de vida (healthBarScript) y oculta la del engine, los iconos siguen a esa barra
			try {
				var hb:Dynamic = PsychProps.objects.get("healthBarScript");
				if (hb != null && PsychProps.game != null && PsychProps.game.healthBar != null && !PsychProps.game.healthBar.visible) {
					var g = PsychProps.game;
					g.iconP1.y = hb.y - 50;
					g.iconP2.y = hb.y - 50;
				}
			} catch (e) {}
		}
		if (func == "postUpdate" && !ovLate) {
			ovLate = true;
			applyNoteOverrides("postUpdate");
		}
		if (func == "postUpdate" && ++dbgTick % 240 == 0 && dbgLogs++ < 60) {
			for (tg in ["IconPibby", "pibbylose"]) {
				var o:Dynamic = PsychProps.objects.get(tg);
				if (o != null) trace("[Psych][Dbg] " + tg + " cls=" + Type.getClassName(Type.getClass(o)) + " cam=" + (o.cameras != null && o.cameras.length > 0 ? Std.string(o.cameras[0].ID) + "/" + Type.getClassName(Type.getClass(o.cameras[0])) : "null") + " w=" + o.width + " fw=" + o.frameWidth + " vis=" + o.visible + " a=" + o.alpha + " x=" + o.x + " y=" + o.y + " sc=" + o.scale.x + " shader=" + (o.shader != null) + " health=" + PlayState.instance.health);
			}
			if (dbgLogs % 3 == 1) for (m in PlayState.instance.members) if (m != null && Std.isOfType(m, funkin.game.HealthIcon)) { var hi:Dynamic = m; trace("[Psych][Dbg] HealthIcon x=" + hi.x + " y=" + hi.y + " w=" + hi.width + " vis=" + hi.visible + " a=" + hi.alpha + " char=" + hi.curCharacter); }
			var i1:Dynamic = PlayState.instance.iconP1;
			trace("[Psych][Dbg] iconP1 x=" + i1.x + " y=" + i1.y + " sc=" + i1.scale.x + " w=" + i1.width + " hbx=" + PlayState.instance.healthBar.x + " d=" + PsychShift.offset());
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
				// el updateHitbox del ctor corre antes de elegir el cuadro (el primero del atlas puede medir distinto): se rehace con el cuadro real
				var nov:Dynamic = n.extra.get("psych_ov");
				if (!n.isSustainNote && n.animation.curAnim != null && n.extra.get("psych_adj") != true) {
					n.extra.set("psych_adj", true);
					if (nov != null && (Reflect.hasField(nov, "scale.x") || Reflect.hasField(nov, "scale.y"))) {
						var nsx = Reflect.hasField(nov, "scale.x") ? Std.parseFloat(Std.string(Reflect.field(nov, "scale.x"))) : n.scale.x;
						var nsy = Reflect.hasField(nov, "scale.y") ? Std.parseFloat(Std.string(Reflect.field(nov, "scale.y"))) : n.scale.y;
						n.scale.set(nsx, nsy);
					}
					n.updateHitbox();
					if (nov != null && Reflect.hasField(nov, "offsetX")) n.offset.x -= Std.parseFloat(Std.string(nov.offsetX));
					if (nov != null && Reflect.hasField(nov, "offsetY")) n.offset.y -= Std.parseFloat(Std.string(nov.offsetY));
				} else if (!n.isSustainNote && n.animation.curAnim != null && nov == null) n.updateHitbox();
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
