package funkin.game;

import sys.FileSystem;
import flixel.util.FlxSpriteUtil;
import openfl.display.Graphics;
import flixel.util.typeLimit.OneOfTwo;
import flixel.graphics.frames.FlxFrame;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.util.FlxColor;
import funkin.backend.FunkinSprite;
import funkin.backend.scripting.DummyScript;
import funkin.backend.scripting.EventManager;
import funkin.backend.scripting.Script;
import funkin.backend.scripting.ScriptPack;
import funkin.backend.scripting.events.CancellableEvent;
import funkin.backend.scripting.events.character.*;
import funkin.backend.scripting.events.sprite.*;
import funkin.backend.scripting.events.PointEvent;
import funkin.backend.scripting.events.DrawEvent;
import funkin.backend.system.Conductor;
import funkin.backend.system.interfaces.IBeatReceiver;
import funkin.backend.system.interfaces.IOffsetCompatible;
import funkin.backend.utils.MatrixUtil;
import funkin.backend.utils.XMLUtil;
import haxe.Exception;
import haxe.io.Path;
import haxe.xml.Access;
import openfl.geom.ColorTransform;
import animate.FlxAnimateFrames;
import flixel.graphics.frames.FlxFramesCollection;

using StringTools;

@:allow(funkin.desktop.editors.CharacterEditor)
@:allow(funkin.game.StrumLine)
@:allow(funkin.game.PlayState)
class Character extends FunkinSprite implements IBeatReceiver implements IOffsetCompatible implements IPrePostDraw {
	public var isPlayer:Bool = false;
	/** Personaje convertido de Psych: camera_position.x se resta en el lado del jugador (por rol, no por flip_x). */
	public var __psy:Bool = false;
	/** camera_position crudo del JSON de Psych (cameraOffset tambien lleva la parte del stage). */
	public var __psyCamX:Float = 0;
	public var __psyCamY:Float = 0;
	public var curCharacter:String = Flags.DEFAULT_CHARACTER;
	public var sprite:String = Flags.DEFAULT_CHARACTER;

	public var lastHit:Float = Math.NEGATIVE_INFINITY;
	public var holdTime:Float = 4;

	// --- compatibilidad con scripts de V-Slice ---
	public function getCurrentAnimation():String return getAnimName();
	/** Compatibilidad con scripts de V-Slice (`char.zIndex`). No afecta al dibujado. */
	public var zIndex:Int = 0;
	public var characterId(get, never):String;
	inline function get_characterId():String return curCharacter;
	public var _data(get, never):Dynamic;
	inline function get__data():Dynamic return {renderType: "sparrow"};
	/** `animOffsets[i]` de V-Slice (el codigo del script se reescribe a esta llamada). */
	public function __vsAnimOffset(i:Int):Float return i == 0 ? frameOffset.x : frameOffset.y;

	public var playerOffsets:Bool = false;

	public var icon:String = null;
	public var iconColor:Null<FlxColor> = null;
	public var gameOverCharacter:String = Character.FALLBACK_DEAD_CHARACTER;
	public var defaultAimFPS:Float = 24;
	public var defaultScale:Float = 1;


	/*
		Whether to use the center or the top-left of the character as the camera origin point.
		This is for compatibility with old texture atlas characters.
	*/
	public var centeredCamera:Bool = true;
	public var cameraOffset:FlxPoint = FlxPoint.get(0, 0);
	public var globalOffset:FlxPoint = FlxPoint.get(0, 0);
	public var extraOffset:FlxPoint = FlxPoint.get(0, 0);

	public var xml:Access;
	public var scripts:ScriptPack;
	public var xmlImportedScripts:Array<XMLImportedScriptInfo> = [];
	public var script(default, set):Script;

	public function prepareInfos(node:Access)
		return XMLImportedScriptInfo.prepareInfos(node, scripts, (infos) -> xmlImportedScripts.push(infos));

	public var idleSuffix:String = "";
	public var stunned(default, set):Bool = false;

	@:noCompletion var __stunnedTime:Float = 0;
	@:noCompletion var __lockAnimThisFrame:Bool = false;

	@:noCompletion var __switchAnims:Bool = true;

	public function new(x:Float, y:Float, ?character:String, isPlayer:Bool = false, switchAnims:Bool = true, disableScripts:Bool = false)
	{
		super(x, y);

		animOffsets = new Map<String, FlxPoint>();
		curCharacter = character != null ? character : Flags.DEFAULT_CHARACTER;
		this.isPlayer = isPlayer;
		__switchAnims = switchAnims;

		antialiasing = true;

		xml = getXMLFromCharName(this);

		if(!disableScripts)
			script = Script.create(Paths.script(Path.withoutExtension(Paths.xml('characters/$curCharacter')), null, true));
		if (script == null)
			script = new DummyScript(curCharacter);

		script.load();

		scripts.call("create");
		buildCharacter(xml);
		scripts.call("postCreate");
	}

	@:noCompletion var __swappedLeftRightAnims:Bool = false;
	@:noCompletion var __autoInterval:Bool = false;
	@:noCompletion public var __vs:Bool = false;
	/** flipX original del json V-Slice (antes de aplicar la regla de BF). */
	@:noCompletion public var __vsDataFlip:Bool = false;

	public function fixChar(switchAnims:Bool = false, autoInterval:Bool = false) {
		if ((isDanceLeftDanceRight = hasAnimation("danceLeft") && hasAnimation("danceRight")) && autoInterval)
			beatInterval = 1;
		__autoInterval = autoInterval;

		// personajes V-Slice: se voltean como en V-Slice (BF = !flipX del json, GF/Dad = flipX), sin intercambiar animaciones ni espejar offsets
		__psy = xml != null && xml.x.get("psych") == "true";
		__vs = xml != null && (xml.x.get("vslice") == "true" || xml.x.get("psych") == "true"); // Psych voltea igual que V-Slice
		if (__vs) {
			var dataFlip:Bool = flipX;
			__vsDataFlip = dataFlip;
			flipX = isPlayer ? !dataFlip : dataFlip;
			__baseFlipped = flipX;
			return;
		}

		// character is flipped
		if (isPlayer != playerOffsets && switchAnims)
			swapLeftRightAnimations();

		if (isPlayer) flipX = !flipX;
		__baseFlipped = flipX;
	}

	public function swapLeftRightAnimations() {
		// Find all "alternate" poses
		var variants = ['']; // Pre-fill with empty string
		var pose = 'singRIGHT'; // Any "sing" animation string could work, really
		for (a in xml.nodes.anim) {
			if (a.att.name != pose && StringTools.startsWith(a.att.name, pose)) {
				variants.push(a.att.name.substring(pose.length));
			}
		}

		for (i in variants) {
			CoolUtil.swapAnims(animation, 'singLEFT$i', 'singRIGHT$i');
			switchOffset('singLEFT$i', 'singRIGHT$i');
		}

		__swappedLeftRightAnims = true;
	}

	@:noCompletion var __baseFlipped:Bool = false;
	@:noCompletion var isDanceLeftDanceRight:Bool = false;

	override function update(elapsed:Float) {
		scripts.callOne("update", elapsed);

		super.update(elapsed);

		if (stunned) {
			__stunnedTime += elapsed;
			if (__stunnedTime > Flags.STUNNED_TIME)
				stunned = false;
		}

		if (!__lockAnimThisFrame && lastAnimContext != DANCE)
			tryDance();

		__lockAnimThisFrame = false;

		scripts.callOne("postUpdate", elapsed);
	}

	private var danced:Bool = false;

	public function dance(?forceRestart:Bool) {
		if(debugMode) return;

		var event = EventManager.get(DanceEvent).recycle(danced);
		scripts.event("onDance", event);
		if (event.cancelled) return;

		if (isDanceLeftDanceRight)
			playAnim(((danced = !danced) ? 'danceLeft' : 'danceRight') + idleSuffix, DANCE);
		else
			playAnim('idle' + idleSuffix, DANCE);
	}

	public function tryDance() {
		var event = EventManager.get(CancellableEvent);
		event.recycleBase();
		scripts.event("onTryDance", event);
		if (event.cancelled)
			return;

		switch (lastAnimContext) {
			case SING | MISS:
				if (lastHit + (Conductor.stepCrochet * holdTime) < Conductor.songPosition)
					dance();
			case DANCE:
				dance();
			case LOCK:
				// V-Slice: una animacion especial (hey, intro...) que ya termino deja de bloquear el baile
				if (getAnimName() == null || (extra.get("vslice") == "true" && isAnimFinished()))
					dance();
			default:
				if (getAnimName() == null || isAnimFinished())
					dance();
		}
	}

	/**
	 * Whenever the character should dance on beat or not.
	 */
	public var danceOnBeat:Bool = true;
	public override function beatHit(curBeat:Int) {
		scripts.callOne("beatHit", curBeat);

		if (skipNegativeBeats && curBeat < 0) return;
		if (danceOnBeat && (curBeat + beatOffset) % (beatInterval * CoolUtil.maxInt(Math.floor(4 / Conductor.stepsPerBeat), 1)) == 0 && !__lockAnimThisFrame)
			tryDance();
	}

	public override function measureHit(curMeasure:Int) {
		scripts.callOne("measureHit", curMeasure);
	}

	public override function stepHit(curStep:Int) {
		scripts.callOne("stepHit", curStep);
	}

	@:noCompletion var __reverseDrawProcedure:Bool = false;
	public override function getScreenBounds(?newRect:FlxRect, ?camera:FlxCamera):FlxRect {
		if (isFlippedOffsets()) {
			flipX = !flipX;
			scale.x *= -1;
			var bounds:FlxRect = super.getScreenBounds(newRect, camera);
			flipX = !flipX;
			scale.x *= -1;
			return bounds;
		}
		return super.getScreenBounds(newRect, camera);
	}

	public override function isOnScreen(?camera:FlxCamera):Bool {
		if (debugMode) return true;
		return super.isOnScreen(camera);
	}

	public function isFlippedOffsets()
		return debugMode || __vs ? false : (isPlayer != playerOffsets) != (flipX != __baseFlipped);

	var __reversePreDrawProcedure:Bool = false;

	public function preDraw() {
		if (!ghostDraw) {
			x += extraOffset.x;
			y += extraOffset.y;
		}

		if (__reversePreDrawProcedure = isFlippedOffsets()) {
			__reverseDrawProcedure = true;
			flipX = !flipX;
			scale.x *= -1;
		}
	}

	public function postDraw() {
		if (__reversePreDrawProcedure) {
			flipX = !flipX;
			scale.x *= -1;
			__reverseDrawProcedure = false;
		}

		if (!ghostDraw) {
			x -= extraOffset.x;
			y -= extraOffset.y;
		}
	}

	public var ghostDraw:Bool = false;
	public override function draw() {
		var e = EventManager.get(DrawEvent).recycle();
		scripts.event("draw", e);

		preDraw();
		super.draw();
		postDraw();

		scripts.event("postDraw", e);
	}

	// ---- compatibilidad V-Slice (BaseCharacter) ----
	public function playAnimation(name:String, restart:Bool = false, ignoreOther:Bool = false, reversed:Bool = false):Void
		playAnim(name, restart, StringTools.startsWith(name, "sing") ? SING : NONE, reversed);

	public function playSingAnimation(direction:Int, miss:Bool = false):Void
		playSingAnim(direction, miss ? "-miss" : "");

	/** Milisegundos desde el ultimo canto; ponerlo en 0 retrasa el regreso al idle. */
	public var holdTimer(get, set):Float;
	function get_holdTimer():Float return Conductor.songPosition - lastHit;
	function set_holdTimer(v:Float):Float { lastHit = Conductor.songPosition - v; return v; }

	public var singAnims = ["singLEFT", "singDOWN", "singUP", "singRIGHT"];
	public inline function getSingAnim(direction:Int, suffix:String = ""):String
		return singAnims[direction % singAnims.length] + suffix;

	/**
	 * Like `playSingAnimUnsafe` but checks if the character has the animation with the suffix part, otherwise it plays the animation without the suffix part.
	 */
	public function playSingAnim(direction:Int, suffix:String = "", Context:PlayAnimContext = SING, ?Force:Null<Bool> = null, Reversed:Bool = false, Frame:Int = 0)
	{
		if (__destroyedChar || animation == null) return; // personaje cambiado/destruido por un script
		var event = EventManager.get(DirectionAnimEvent).recycle(getSingAnim(direction, suffix), direction, suffix, Context, Reversed, Frame, Force);
		scripts.event("onPlaySingAnim", event);
		if (event.cancelled) return;

		playSingAnimUnsafe(event.direction, hasAnimation(event.animName) ? event.suffix : "", event.context, event.force, event.reversed, event.frame);
	}

	public function playSingAnimUnsafe(direction:Int, suffix:String = "", Context:PlayAnimContext = SING, Force:Bool = true, Reversed:Bool = false, Frame:Int = 0) {
		if (__destroyedChar || animation == null) return;
		var event = EventManager.get(DirectionAnimEvent).recycle(getSingAnim(direction, suffix), direction, suffix, Context, Reversed, Frame, Force);
		scripts.event("playSingAnimUnsafe", event);
		if (event.cancelled) return;

		playAnim(event.animName, event.force, event.context, event.reversed, event.frame);
	}

	public var __destroyedChar:Bool = false;

	public override function playAnim(AnimName:String, ?Force:Bool, Context:PlayAnimContext = NONE, Reversed:Bool = false, Frame:Int = 0) {
		if (__destroyedChar || animation == null) return;
		var suffix:Dynamic = extra.get("vsSuffix");
		if (suffix != null && suffix != "" && hasAnim(AnimName + suffix)) AnimName += suffix;
		var lock:Dynamic = extra.get("vsLock");
		if (lock != null) {
			if (getAnimName() != lock || isAnimFinished()) extra.remove("vsLock");
			else if (Context != LOCK) return;
		}
		var event = EventManager.get(PlayAnimEvent).recycle(AnimName, Force, Reversed, Frame, Context);
		scripts.event("onPlayAnim", event);
		if (event.cancelled) return;

		var __w:Dynamic = extra.get("vsWatch");
		if (__w != null && event.animName != __w) {
			Logs.trace('[V-Slice] "${__w}" interrumpida en ${curCharacter} por anim="${event.animName}" contexto=${event.context}', VERBOSE);
			extra.remove("vsWatch");
		}

		super.playAnim(event.animName, event.force, event.context, event.reverse, event.startingFrame);

		offset.set((!__vs && isPlayer != playerOffsets) ? globalOffset.x : -globalOffset.x, -globalOffset.y);
		// ajuste fino (a ojo) de Pibby GF: un poco mas a la derecha
		if (__psy && curCharacter != null && curCharacter.indexOf("PibbyMindless") >= 0) offset.x += 40;
		if (event.context == SING || event.context == MISS)
			lastHit = Conductor.songPosition;
	}

	@:noCompletion public inline function __getCameraPositionInto(out:FlxPoint):FlxPoint {
		var isVs:Bool = extra.get("vslice") == "true";
		var detX:Dynamic = isVs ? extra.get("vsCamX") : null, detY:Dynamic = isVs ? extra.get("vsCamY") : null;
		var bsX:Dynamic = isVs ? extra.get("vsBaseX") : null, bsY:Dynamic = isVs ? extra.get("vsBaseY") : null;
		var det:Bool = detX != null && detY != null && bsX != null && bsY != null;
		var midpoint:FlxPoint = det ? null : ((centeredCamera || isVs) ? getMidpoint() : getPosition());
		// Psych: la camara de GF no lleva los +150/-100 de oponente/jugador
		var psyGf:Bool = false;
		if (__psy && PlayState.instance != null && PlayState.instance.strumLines != null)
			for (sl in PlayState.instance.strumLines.members)
				if (sl != null && sl.data != null && sl.data.position == "girlfriend" && sl.characters.contains(this)) { psyGf = true; break; }
		// Psych: el centro del oponente se calcula con el tamano YA escalado (aqui width/height llegan sin escalar)
		if (__psy && !isPlayer && midpoint != null && defaultScale != 1) {
			midpoint.x += width * (defaultScale - 1) / 2;
			midpoint.y += height * (defaultScale - 1) / 2;
		}
		var shX:Float = 0, shY:Float = 0;
		var gx:Float = globalOffset.x, gy:Float = globalOffset.y;
		if (extra.get("vslice") == "true") {
			// el convertidor guarda offset*(1+escala); la camara de V-Slice solo usa el offset una vez
			gx /= (1 + defaultScale);
			gy /= (1 + defaultScale);
			var a:Dynamic = extra.get("vsShiftX"), b:Dynamic = extra.get("vsShiftY");
			if (a != null) shX = a;
			if (b != null) shY = b;
		}
		var baseX:Float = det ? (cast detX : Float) + (x - (cast bsX : Float)) : midpoint.x - shX;
		var baseY:Float = det ? (cast detY : Float) + (y - (cast bsY : Float)) : midpoint.y - shY;
		var event = EventManager.get(PointEvent).recycle(
			baseX + (isVs ? 0 : (psyGf ? 0 : (isPlayer ? -100 : 150))) + gx + ((__psy && isPlayer) ? (cameraOffset.x - 2 * __psyCamX) : cameraOffset.x),
			baseY + (isVs ? 0 : (psyGf ? 0 : -100)) + gy + cameraOffset.y);
		scripts.event("onGetCamPos", event);

		if (midpoint != null) midpoint.put();
		return out.set(event.x, event.y);
	}

	/** V-Slice: punto al que mira la camara al enfocar este personaje. */
	public var cameraFocusPoint(get, never):FlxPoint;
	function get_cameraFocusPoint():FlxPoint return getCameraPosition();

	/** V-Slice: "BF", "DAD" o "GF" segun quien es en la cancion actual. */
	public var characterType(get, never):String;
	function get_characterType():String {
		var ps = PlayState.instance;
		if (ps == null) return "other";
		return this == ps.boyfriend ? "bf" : (this == ps.dad ? "dad" : (this == ps.gf ? "gf" : "other"));
	}

	public inline function getCameraPosition() {
		return __getCameraPositionInto(new FlxPoint());
	}

	public override function destroy() {
		__destroyedChar = true;
		if(scripts != null) {
			scripts.call('destroy');
			scripts.destroy();
		}
		super.destroy();

		cameraOffset.put();
		globalOffset.put();
		extraOffset.put();
	}

	@:noCompletion var __reverseTrailProcedure:Bool = false;

	// When using trails on characters you should do `trail.beforeCache = char.beforeTrailCache;` and `trail.afterCache = char.afterTrailCache;`
	public dynamic function beforeTrailCache()
		if (isFlippedOffsets()) {
			flipX = !flipX;
			scale.x *= -1;
			__reverseTrailProcedure = true;
		}
	
	public dynamic function afterTrailCache()
		if (__reverseTrailProcedure) {
			flipX = !flipX;
			scale.x *= -1;
			__reverseTrailProcedure = false;
		}

	public function applyXML(xml:Access) { // just for now till i remake the dumb editor
		gameOverCharacter = Character.FALLBACK_DEAD_CHARACTER;
		cameraOffset.set(0, 0);
		globalOffset.set(0, 0);
		playerOffsets = false;
		flipX = false;
		holdTime = 4;
		iconColor = null;

		animation.destroyAnimations();
		animDatas.clear();

		__baseFlipped = false;
		buildCharacter(xml);
	}

	public function buildCharacter(xml:Access) {
		for(node in xml.elements)
			switch(node.name) {
				case "use-extension" | "extension" | "ext":
					if (!XMLImportedScriptInfo.shouldLoadBefore(node)) continue;
					prepareInfos(node);
			}

		xml = scripts.event("onCharacterXMLParsed", EventManager.get(CharacterXMLEvent).recycle(this, xml)).xml;

		name = sprite = curCharacter;
		spriteAnimType = BEAT;
		this.xml = xml; // Modders wassup :D

		if (xml.x.exists("isPlayer")) playerOffsets = (xml.x.get("isPlayer") == "true");
		if (xml.x.exists("x")) globalOffset.x = Std.parseFloat(xml.x.get("x"));
		if (xml.x.exists("y")) globalOffset.y = Std.parseFloat(xml.x.get("y"));
		if (xml.x.exists("gameOverChar")) gameOverCharacter = xml.x.get("gameOverChar");
		if (xml.x.exists("defFps")) defaultAimFPS = Std.parseFloat(xml.x.get("defFps"));
		if (xml.x.exists("camx")) cameraOffset.x = Std.parseFloat(xml.x.get("camx"));
		if (xml.x.exists("camy")) cameraOffset.y = Std.parseFloat(xml.x.get("camy"));
		__psyCamX = cameraOffset.x; __psyCamY = cameraOffset.y;
		if (xml.x.exists("holdTime")) holdTime = Std.parseFloat(xml.x.get("holdTime")).getDefaultFloat(4);
		if (xml.x.exists("flipX")) flipX = (xml.x.get("flipX") == "true");
		if (xml.x.exists("icon")) icon = xml.x.get("icon");
		if (xml.x.exists("color")) iconColor = FlxColor.fromString(xml.x.get("color"));
		if (xml.x.exists("scale")) {
			defaultScale = Std.parseFloat(xml.x.get("scale")).getDefaultFloat(1);
			this.scale.set(defaultScale, defaultScale);
			updateHitbox();
		}
		if (xml.x.exists("antialiasing")) antialiasing = (xml.x.get("antialiasing") == "true");
		if (xml.x.exists("applyStageMatrix")) applyStageMatrix = (xml.x.get("applyStageMatrix") == "true");
		if (xml.x.exists("postStageMatrixApply")) postStageMatrixApply = (xml.x.get("postStageMatrixApply") == "true");
		if (xml.x.exists("sprite")) sprite = xml.x.get("sprite");
		if (xml.x.exists("swfMode")) animateSettings.swfMode = (xml.x.get("swfMode") == "true");
		if (xml.x.exists("cacheOnLoad")) animateSettings.cacheOnLoad = (xml.x.get("cacheOnLoad") == "true");
		if (xml.x.exists("filterQuality")) {
			var val = xml.x.get("filterQuality");
			var qualityInt = Std.parseInt(val);
			if (qualityInt != null) {
				animateSettings.filterQuality = cast(qualityInt, FilterQuality);
			} else {
				var values = ["high", "medium", "low", "rudy"];
				var index = values.indexOf(val.toLowerCase());
				if (index > -1)
					animateSettings.filterQuality = cast(index, FilterQuality);
			}
		}

		var hasInterval:Bool = xml.x.exists("interval");
		if (hasInterval) beatInterval = Std.parseInt(xml.x.get("interval"));

		if(cachedFrames.exists(curCharacter)) this.frames = cachedFrames.get(curCharacter);
		else XMLUtil.appendSpriteSheetsFromXML(this, xml, 'characters/');
		
		if (xml.x.exists("centercam")) centeredCamera = (xml.x.get("centercam") == "true");
		else if (Flags.USE_LEGACY_CENTER_CAM) centeredCamera = true;
		else centeredCamera = !isAnimate;
		
		for(node in xml.elements) {
			switch(node.name) {
				case "anim":	
					if (defaultAimFPS != 24){
						if (!node.x.exists("fps")) {
							node.x.set('fps', Std.string(defaultAimFPS));
						} 
					}

					XMLUtil.addXMLAnimation(this, node);
				case "use-extension" | "extension" | "ext":
					if (XMLImportedScriptInfo.shouldLoadBefore(node)) continue;
					prepareInfos(node);
				default:
					// nothing
			}

			scripts.event("onCharacterNodeParsed", EventManager.get(CharacterNodeEvent).recycle(this, node, node.name));
		}

		for (attribute in xml.x.attributes())
			if (!characterProperties.contains(attribute)) 
				extra[attribute] = xml.x.get(attribute);

		fixChar(__switchAnims, !hasInterval);
		dance();

		for (info in xmlImportedScripts) if (info.shortLived) {
			var script = info.getScript();
			if (script == null) continue;

			scripts.remove(script);
			script.destroy();
		}
	}

	public static var characterProperties:Array<String> = [
		"x", "y", "sprite", "scale", "antialiasing",
		"flipX", "camx", "camy", "centercam", "isPlayer", "icon",
		"color", "gameOverChar", "holdTime", "applyStageMatrix",
		"postStageMatrixApply", "defFps"
	];
	public static var characterAnimProperties:Array<String> = [
		"name", "anim", "label", "x", "y", "fps", "loop", "indices"
	];

	public inline function buildXML(?animsOrder:Array<String>):Xml {
		var xml:Xml = Xml.createElement("character");
		xml.attributeOrder = characterProperties.copy();

		if (globalOffset.x != 0) xml.set("x", Std.string(FlxMath.roundDecimal(globalOffset.x, 2)));
		if (globalOffset.y != 0) xml.set("y", Std.string(FlxMath.roundDecimal(globalOffset.y, 2)));

		if (cameraOffset.x != 0) xml.set("camx", Std.string(FlxMath.roundDecimal(cameraOffset.x, 2)));
		if (cameraOffset.y != 0) xml.set("camy", Std.string(FlxMath.roundDecimal(cameraOffset.y, 2)));
		if (centeredCamera != !isAnimate || Flags.USE_LEGACY_CENTER_CAM) xml.set("centercam", centeredCamera ? "true" : "false");

		if (holdTime != 4) xml.set("holdTime", Std.string(FlxMath.roundDecimal(holdTime, 4)));

		var realFlipped:Bool = isPlayer ? !__baseFlipped : __baseFlipped;
		if (realFlipped) xml.set("flipX", "true");
		if (icon != curCharacter) xml.set("icon", getIcon());

		if (gameOverCharacter != Character.FALLBACK_DEAD_CHARACTER) xml.set("gameOverChar", gameOverCharacter);
		if (iconColor != null) xml.set("color", iconColor.toWebString());
		if (defaultAimFPS != 24) xml.set("defFps", Std.string(defaultAimFPS));

		if (sprite != curCharacter && sprite != null) xml.set("sprite", sprite);
		if (scale.x != 1) xml.set("scale", Std.string(FlxMath.roundDecimal(scale.x, 4)));
		if (!antialiasing) xml.set("antialiasing", antialiasing == true ? "true" : "false");

		if (isPlayer) xml.set("isPlayer", isPlayer == true ? "true" : "false");
		if (isAnimate) {
			xml.set("applyStageMatrix", applyStageMatrix ? "true" : "false");
			if (postStageMatrixApply != false || Flags.USE_LEGACY_FLXANIMATE_STAGE_MATRIX)
				xml.set("postStageMatrixApply", postStageMatrixApply ? "true" : "false");
		}

		for(e in this.xml.elements)
			if(e.name == "spritesheet" || e.name == "sheet") 
				xml.addChild(e.x);

		var anims:Array<AnimData> = [];
		if (animsOrder != null) {
			for (name in animsOrder)
				if (animDatas.exists(name)) anims.push(animDatas.get(name));
		} else
			anims = Lambda.array(animDatas);

		for (anim in anims) {
			var animXml:Xml = Xml.createElement('anim');
			animXml.attributeOrder = characterAnimProperties;

			animXml.set("name", anim.name);
			animXml.set("anim", anim.anim);
			if (anim.loop) animXml.set("loop", Std.string(anim.loop));
			if (FlxMath.roundDecimal(anim.fps, 2) != defaultAimFPS) animXml.set("fps", Std.string(FlxMath.roundDecimal(anim.fps, 2)));

			var offset:FlxPoint = getAnimOffset(anim.name);
			if (FlxMath.roundDecimal(offset.x, 2) != 0) animXml.set("x", Std.string(FlxMath.roundDecimal(offset.x, 2)));
			if (FlxMath.roundDecimal(offset.y, 2) != 0) animXml.set("y", Std.string(FlxMath.roundDecimal(offset.y, 2)));
			offset.putWeak();

			if (anim.indices.length > 0)
				animXml.set("indices", CoolUtil.formatNumberRange(anim.indices));

			if (anim.label)
				animXml.set("label", "true");

			xml.addChild(animXml);
		}

		for (name => val in extra)
			if (!xml.attributeOrder.contains(name)) {
				xml.attributeOrder.push(name);
				xml.set(name, Std.string(val));
			}

		this.xml = new Access(xml);

		return xml;
	}

	public inline function getIcon()
		return (icon != null) ? icon : curCharacter;

	public function getAnimOrder()
		return [for(a in xml.nodes.anim) if(a.has.name) a.att.name];

	@:noCompletion private function set_stunned(b:Bool) {
		__stunnedTime = 0;
		return stunned = b;
	}

	// ---- Backwards compat ----
	// Interval at which the character will dance (higher number = slower dance)
	@:noCompletion public var danceInterval(get, set):Int;
	@:noCompletion private function set_danceInterval(v:Int)
		return beatInterval = v;
	@:noCompletion private function get_danceInterval()
		return beatInterval;

	public static var FALLBACK_CHARACTER:String = Flags.DEFAULT_CHARACTER;
	public static var FALLBACK_DEAD_CHARACTER:String = Flags.DEFAULT_GAMEOVER_CHARACTER;
	public static var cachedFrames:Map<String, FlxFramesCollection> = new Map<String, FlxFramesCollection>();

	private function set_script(script:Script):Script {
		if (scripts == null) (scripts = new ScriptPack("Character")).setParent(this);

		var lastIndex = scripts.scripts.indexOf(this.script);
		if(lastIndex >= 0) {
			if(script == null) // last != null && new == null
				scripts.scripts.splice(lastIndex, 1);
			else // last != null && new != null
				scripts.scripts[lastIndex] = script;
		} else if(script != null) // last == null
			scripts.insert(0, script);

		return this.script = script;
	}
	// ---- end of Backwards compat ----


	/** Para un personaje V-Slice sin imagenes: "pico-whitty" -> "pico", si el engine tiene ese personaje. */
	static function vsliceBaseFor(id:String, xml:Access):String {
		if (xml.x.get("vslice") != "true") return null;
		var sprite = xml.x.exists("sprite") ? xml.x.get("sprite") : id;
		// se miran los archivos uno por uno: framesExists daba por bueno a "pico-whitty" sin imagenes
		var path = Path.normalize('assets/images/characters/$sprite');
		for (end in [".xml", ".txt", ".png", ".astc", "/Animation.json", "/1.png", "/1.astc", "/1.xml"])
			if (Assets.exists(path + end)) {
				Logs.trace('[V-Slice] personaje "$id": imagenes en $path$end');
				return null;
			}
		Logs.warn('[V-Slice] personaje "$id": no hay imagenes en $path');
		// si el engine no tiene el equivalente, "bf" es mejor que un personaje invisible
		for (name in [id.split("-")[0], xml.x.get("icon"), "bf"])
			if (name != null && name != id && Assets.exists(Paths.xml('characters/$name'))) return name;
		Logs.warn('personaje "$id": faltan sus imagenes ($sprite) y no hay equivalente en el engine');
		return null;
	}

	public static function getXMLFromCharName(character:OneOfTwo<String, Character>):Access {
		var char:Character = null;
		if (character is Character) {
			char = cast character;
			character = char.curCharacter;
		}

		var xml:Access = null;
		while (true) {
			var xmlPath:String = Paths.xml('characters/$character');
			if (!Assets.exists(xmlPath)) {
				character = FALLBACK_CHARACTER;
				if (char != null)
					char.curCharacter = character;
				continue;
			}

			var plainXML:String = Assets.getText(xmlPath);
			try {
				var charXML:Xml = Xml.parse(plainXML).firstElement();
				if (charXML == null) throw new Exception("Missing \"character\" node in XML.");
				xml = new Access(charXML);
			} catch (e) {
				Logs.trace('Error while loading character ${character}: ${e}', ERROR);

				character = FALLBACK_CHARACTER;
				if (char != null)
					char.curCharacter = character;
				continue;
			}

			// mod V-Slice que usa imagenes del juego base que no trae: se usa el personaje equivalente del engine
			var base = vsliceBaseFor(character, xml);
			if (base != null) {
				var msg = 'personaje "$character": faltan sus imagenes, se usa "$base" del engine';
				Logs.warn(msg);
				funkin.backend.vslice.VSliceReport.error("personaje", msg);
				character = base;
				if (char != null)
					char.curCharacter = character;
				continue;
			}
			break;
		}
		return xml;
	}

	public static function getIconFromCharName(?character:String, ?defaultIcon:String = null) {
		if(character == null) return Flags.DEFAULT_HEALTH_ICON;
		if(defaultIcon == null) defaultIcon = character;
		var icon:String = defaultIcon;

		var xml:Access = getXMLFromCharName(character);
		if (xml != null && xml.x.exists("icon")) icon = xml.x.get("icon");

		return icon;
	}

	public static function getList(?mods:Bool = false, includeFolders:Bool = false, ?folder:String = null, ?recursive:Bool = false):Array<String> {
		final defaultFolder:String = 'data/characters/';
		if (folder == null) folder = defaultFolder;
		var list:Array<String> = [];
		if(includeFolders || recursive) {
			for (path in Paths.getFolderDirectories(folder, true, mods ? MODS : BOTH)) {
				if(!path.endsWith("/")) path += "/";
				if (recursive) {
					list = list.concat(Character.getList(mods, includeFolders, path, recursive));
				} else {
					list.push(path);
				}
			}
		}
		for (path in Paths.getFolderContent(folder, true, mods ? MODS : BOTH))
			if (Path.extension(path) == "xml") {
				if (recursive) {
					var file:String = folder + CoolUtil.getFilename(path);
					if (file.startsWith(defaultFolder)) file = file.substr(defaultFolder.length);
					list.push(file);
				} else {
					list.push(CoolUtil.getFilename(path));
				}
			}
		return list;
	}

	public static function cacheCharacter(character:String){
		var tempFrames = XMLUtil.getSpriteSheetsFromXML(getXMLFromCharName(character), character, 'characters/');
		if(tempFrames != null) cachedFrames.set(character, tempFrames);
	}

	public static function clearCache(){
		// for (frame in cachedFrames) frame.destroy(); TODO: Look into why it crashes
		cachedFrames.clear();
	}
}
