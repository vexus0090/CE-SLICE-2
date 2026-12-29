package funkin.backend.vslice;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.backend.vslice.api.SongEvent.SongEventData;
import funkin.backend.scripting.events.sprite.PlayAnimContext;
import funkin.game.Character;
import funkin.game.PlayState;

using StringTools;

/**
 * Implementaciones nativas de eventos V-Slice muy usados (animacion, tinte del stage, flash de camara).
 * Corren sin depender del script `.hxc` del mod, asi funcionan aunque el script use clases que no existen aqui.
 */
class VSliceEvents {
	public static var native:Array<String> = ["VX_play_animation_event", "VX_starge_color_plus", "extra-events-cameraFlashEvent", "NoteSwapEvent"];
	static var flashes:Array<FlxSprite> = [];

	/** @return true si el evento se manejo de forma nativa */
	public static function handle(kind:String, data:SongEventData):Bool {
		try {
			switch (kind) {
				case "VX_play_animation_event": playAnimation(data); return true;
				case "VX_starge_color_plus": stageColor(data); return true;
				case "extra-events-cameraFlashEvent": cameraFlash(data); return true;
				case "NoteSwapEvent": noteSwap(data); return true;
			}
		} catch (e) Logs.error('[V-Slice] evento "$kind": ${Std.string(e)}');
		return false;
	}

	/** Cambia el estilo de notas (value.strumline: playerStrumline | opponentStrumline | both, value.notestyle: id del estilo) */
	static function noteSwap(d:SongEventData) {
		var v:Dynamic = d.value;
		var id:String = Std.string(Reflect.field(v, "notestyle"));
		var sl:String = Std.string(Reflect.field(v, "strumline"));
		funkin.backend.vslice.api.VSNoteStyle.swap(sl == "opponentStrumline" ? "opponent" : (sl == "both" ? "both" : "player"), id);
		Logs.trace('[V-Slice] NoteSwapEvent: $sl -> $id', VERBOSE);
	}

	public static function clear() {
		for (f in flashes) if (f != null) { FlxTween.cancelTweensOf(f); f.destroy(); }
		flashes = [];
	}

	static function parseColor(str:String, def:FlxColor):FlxColor {
		if (str == null || str == "") return def;
		var s = str.trim().toUpperCase();
		if (s == "ORIGINAL" || s == "RESET" || s == "NONE") return FlxColor.WHITE;
		if (s.startsWith("#")) s = s.substr(1);
		if (s.startsWith("0X")) s = s.substr(2);
		if (s.length == 6) s = "FF" + s;
		var v = Std.parseInt("0x" + s);
		return v == null ? def : FlxColor.fromInt(v);
	}

	static function charBySlot(n:Int):Character {
		var ps = PlayState.instance;
		var pos = n == 1 ? "dad" : (n == 3 ? "girlfriend" : "boyfriend");
		for (sl in ps.strumLines.members)
			if (sl != null && sl.data != null && sl.data.position == pos && sl.characters.length > 0) return sl.characters[0];
		return null;
	}

	static function playAnimation(d:SongEventData) {
		var n = d.getInt("character") == null ? 1 : d.getInt("character");
		var c = charBySlot(n);
		if (c == null) c = n == 1 ? PlayState.instance.dad : (n == 3 ? PlayState.instance.gf : PlayState.instance.boyfriend);
		var anim = d.getString("animation");
		Logs.trace('[V-Slice] play animation: slot=$n personaje=${c == null ? "null" : c.curCharacter} anim="$anim" existe=${c != null && c.animation.exists(anim)}', VERBOSE);
		if (c == null || anim == null || anim == "") return;
		var loop = d.getBool("loop");
		// se aplica al final del frame: en V-Slice los steps/modulos (p. ej. el que repite el sing de un hold) corren antes que los eventos
		FlxG.signals.postUpdate.addOnce(function() {
			c.extra.remove("vsLock");
			c.playAnim(anim, true, PlayAnimContext.LOCK);
			// animaciones especiales: ni las notas ni el baile las cortan hasta que terminen
			if (anim != "idle" && anim != "danceLeft" && anim != "danceRight" && !StringTools.startsWith(anim, "sing"))
				if (loop != true && c.animation.curAnim != null && !c.animation.curAnim.looped) c.extra.set("vsLock", anim);
			c.extra.set("vsWatch", anim);
			try {
				if (loop != null && c.animation.curAnim != null) c.animation.curAnim.looped = loop;
			} catch (e) {}
		});
		// diagnostico: si otra animacion corta esta, se anota quien fue (ver Character.playAnim)
		var ch = c;
		new flixel.util.FlxTimer().start(0.4, function(_) {
			try Logs.trace('[V-Slice] "$anim" +0.4s: ${ch.curCharacter} pos=(${ch.x}, ${ch.y}) visible=${ch.visible} alpha=${ch.alpha} anim=${ch.getAnimName()} frame=${ch.animation.curAnim == null ? -1 : ch.animation.curAnim.curFrame} finished=${ch.isAnimFinished()} escala=${ch.scale.x} camara=${ch.getCameraPosition()}', VERBOSE) catch (e) {}
		});
	}

	static function stageColor(d:SongEventData) {
		var ps = PlayState.instance;
		if (ps == null || ps.stage == null) return;
		var duration = d.getFloat("duration"); if (duration == null) duration = 4;
		var alpha = d.getFloat("alpha"); if (alpha == null) alpha = 1;
		if (alpha < 0) alpha = 1 + alpha;
		alpha = Math.max(0, Math.min(1, alpha));
		var instant = d.getBool("instantMode") == true;
		var color = parseColor(d.getString("color"), FlxColor.WHITE);
		var skip:Array<String> = [];
		var bl = d.getString("propBlacklist");
		if (bl != null) for (s in bl.split(",")) skip.push(s.trim());

		for (name => spr in ps.stage.stageSprites) {
			if (spr == null || !spr.alive || skip.contains(name)) continue;
			var low = name.toLowerCase();
			if (low == "bf" || low == "dad" || low == "gf" || low.indexOf("ghost") != -1) continue;
			FlxTween.cancelTweensOf(spr);
			if (instant || duration <= 0) {
				spr.color = color;
				spr.alpha = alpha;
			} else {
				FlxTween.color(spr, duration, spr.color, color, {ease: FlxEase.linear});
				FlxTween.tween(spr, {alpha: alpha}, duration, {ease: FlxEase.linear});
			}
		}
	}

	static function cameraFlash(d:SongEventData) {
		var ps = PlayState.instance;
		if (ps == null) return;
		var hud = d.getBool("applyToHud") == true;
		var introType = d.getInt("introType"); if (introType == null) introType = 0;
		var introD = d.getFloat("introDuration"); if (introD == null) introD = 0;
		var hold = d.getFloat("holdDuration"); if (hold == null) hold = 4;
		var outroType = d.getInt("outroType"); if (outroType == null) outroType = 1;
		var outroD = d.getFloat("outroDuration"); if (outroD == null) outroD = 4;
		var color = parseColor(d.getString("colorCode"), FlxColor.WHITE);
		color.alphaFloat = 1;

		// las duraciones vienen en steps
		var step = funkin.backend.system.Conductor.stepCrochet / 1000;
		var cam = hud ? ps.camHUD : ps.camGame;
		var spr = new FlxSprite();
		spr.makeGraphic(Std.int(cam.width), Std.int(cam.height), color);
		spr.scrollFactor.set(0, 0);
		spr.cameras = [cam];
		spr.alpha = introType == 1 ? 0 : 1;
		ps.add(spr);
		flashes.push(spr);

		function done() {
			flashes.remove(spr);
			ps.remove(spr, true);
			spr.destroy();
		}
		function outro() {
			if (outroType == 1 && outroD > 0) FlxTween.tween(spr, {alpha: 0}, outroD * step, {onComplete: _ -> done()});
			else done();
		}
		function holdPhase() {
			if (hold > 0) new FlxTimer().start(hold * step, _ -> outro());
			else outro();
		}
		if (introType == 1 && introD > 0) FlxTween.tween(spr, {alpha: 1}, introD * step, {onComplete: _ -> holdPhase()});
		else holdPhase();
	}
}
