package funkin.backend;

import animate.FlxAnimate;
import animate.FlxAnimateController.FlxAnimateAnimation;
import flixel.addons.effects.FlxSkewedSprite;
import flixel.animation.FlxAnimation;
import flixel.math.FlxMatrix;
import flixel.util.FlxColor;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.system.FlxAssets.FlxGraphicAsset;
import flixel.util.typeLimit.OneOfTwo;
import funkin.backend.scripting.events.sprite.PlayAnimContext;
import funkin.backend.system.interfaces.IBeatReceiver;
import funkin.backend.system.interfaces.IOffsetCompatible;
import funkin.backend.utils.XMLUtil.AnimData;
import funkin.backend.utils.XMLUtil.BeatAnim;
import funkin.backend.utils.XMLUtil.IXMLEvents;
import haxe.io.Path;
import flixel.graphics.frames.FlxFrame;
import flixel.math.FlxAngle;
import animate.internal.RenderTexture;
import animate.FlxAnimateFrames;
import funkin.backend.system.FakeCamera;

enum abstract XMLAnimType(Int)
{
	var NONE = 0;
	var BEAT = 1;
	var LOOP = 2;

	public static function fromString(str:String, def:XMLAnimType = XMLAnimType.NONE)
	{
		return switch (StringTools.trim(str).toLowerCase())
		{
			case "none": NONE;
			case "beat" | "onbeat": BEAT;
			case "loop": LOOP;
			default: def;
		}
	}

	@:to public function toString():String {
		return switch (cast this)
		{
			case NONE: "none";
			case BEAT: "beat";
			case LOOP: "loop";
		}
	}
}

class FunkinSprite extends FlxAnimate implements IBeatReceiver implements IOffsetCompatible implements IXMLEvents
{
	public var extra:Map<String, Dynamic> = [];

	public var spriteAnimType:XMLAnimType = NONE;
	public var beatAnims:Array<BeatAnim> = [];
	public var name:String;
	public var zoomFactor:Float = 1;
	public var angleFactor:Float = 1;
	public var debugMode:Bool = false;
	public var animDatas:Map<String, AnimData> = [];
	public var animEnabled:Bool = true;
	public var zoomFactorEnabled:Bool = true;
	public var angleFactorEnabled:Bool = true;

	//Backwards compatibility
	public var animateAtlas(get, never):FunkinSprite;

	public var globalCurFrame(get, set):Int;

	/**
	 * ODD interval -> not aligned to beats
	 * EVEN interval -> aligned to beats
	 */
	public var beatInterval(default, set):Int = 2;
	public var beatOffset:Int = 0;
	public var skipNegativeBeats:Bool = false;

	public var animateSettings:FlxAnimateSettings = {};

	// originally used for zoom factor, now unused
	var _rect2:FlxRect;

	// ---------- compatibilidad con mods de PC en pantalla completa ----------
	// Los mods de PC asumen 1280x720: fondos con setGraphicSize(1280+x, 720+y) o solidos de 1280x720 se quedan cortos
	// cuando el juego usa el estilo "Full" (FlxG.width/height crecen). Solo se tocan tamanos casi iguales al original.
	static function __coversFullScreen(w:Float, h:Float):Bool {
		#if mobile
		if (!funkin.backend.utils.ScreenUtil.isFull) return false;
		if (funkin.backend.utils.ScreenUtil.extraWidth <= 0 && funkin.backend.utils.ScreenUtil.extraHeight <= 0) return false;
		return w >= FlxG.initialWidth && w <= FlxG.initialWidth + 64 && h >= FlxG.initialHeight && h <= FlxG.initialHeight + 64;
		#else
		return false;
		#end
	}

	override public function makeSolid(Width:Int, Height:Int, Color:FlxColor = FlxColor.WHITE, Unique:Bool = false, ?Key:String):FlxSprite {
		if (__coversFullScreen(Width, Height)) {
			Width += Std.int(Math.ceil(funkin.backend.utils.ScreenUtil.extraWidth));
			Height += Std.int(Math.ceil(funkin.backend.utils.ScreenUtil.extraHeight));
		}
		return super.makeSolid(Width, Height, Color, Unique, Key);
	}

	override public function setGraphicSize(width:Float = 0.0, height:Float = 0.0):Void {
		if (__coversFullScreen(width, height) && frameWidth > 0 && frameHeight > 0) {
			var s:Float = Math.max((width + funkin.backend.utils.ScreenUtil.extraWidth) / frameWidth, (height + funkin.backend.utils.ScreenUtil.extraHeight) / frameHeight);
			scale.set(s, s);
			updateHitbox();
			return;
		}
		super.setGraphicSize(width, height);
	}

	public function new(?X:Float = 0, ?Y:Float = 0, ?SimpleGraphic:FlxGraphicAsset)
	{
		super(X, Y);

		if (SimpleGraphic != null)
		{
			if (SimpleGraphic is String)
				loadSprite(cast SimpleGraphic);
			else
				loadGraphic(SimpleGraphic);
		}

		moves = false;
		applyStageMatrix = true;
		postStageMatrixApply = Flags.USE_LEGACY_FLXANIMATE_STAGE_MATRIX;
	}

	/**
	 * Gets the graphics and copies other properties from another sprite (Works both for `FlxSprite` and `FunkinSprite`!).
	 */
	public static function copyFrom(source:FlxSprite):FunkinSprite
	{
		var spr = new FunkinSprite();
		var casted:FunkinSprite = null;
		if (source is FunkinSprite)
			casted = cast source;

		@:privateAccess {
			spr.setPosition(source.x, source.y);
			spr.frames = source.frames;
			spr.animation.copyFrom(source.animation);
			spr.visible = source.visible;
			spr.alpha = source.alpha;
			spr.antialiasing = source.antialiasing;
			spr.scale.set(source.scale.x, source.scale.y);
			spr.scrollFactor.set(source.scrollFactor.x, source.scrollFactor.y);

			if (casted != null) {
				spr.skew.set(casted.skew.x, casted.skew.y);
				for (i => p in casted.animOffsets) spr.addOffset(i, p.x, p.y);
				spr.zoomFactor = casted.zoomFactor;
				spr.angleFactor = casted.angleFactor;
			}
		}
		return spr;
	}

	public override function update(elapsed:Float)
	{
		super.update(elapsed);

		// hate how it looks like but hey at least its optimized and fast  - Nex
		if (!debugMode && isAnimFinished()) {
			var name = getAnimName() + '-loop';
			if (hasAnim(name))
				playAnim(name, null, lastAnimContext);
		}
	}

	override function initVars() {
		super.initVars();
		_rect2 = FlxRect.get();
	}

	public function loadSprite(path:String, Unique:Bool = false, Key:String = null)
	{
		var loaded:flixel.graphics.frames.FlxFramesCollection = null;
		try {
			loaded = Paths.getFrames(path, true, null, null, animateSettings);
		} catch (e:Dynamic) {
			funkin.backend.system.Logs.warn('[FunkinSprite] error cargando "$path": $e');
		}
		if (loaded == null) {
			// imagen ausente o ilegible: sprite transparente 1x1 para que los scripts no revienten con "Null Object Reference"
			funkin.backend.system.Logs.warn('[FunkinSprite] no se pudo cargar "$path", se usa un sprite vacio');
			makeGraphic(1, 1, FlxColor.TRANSPARENT);
			return this;
		}
		frames = loaded;
		return this;
	}

	override public function loadGraphic(graphic:FlxGraphicAsset, animated = false, frameWidth = 0, frameHeight = 0, unique = false, ?key:String):FlxSprite {
		// texturas reducidas por TextureCap / `.size`: el grafico debe medir su tamano original antes de crear el frame
		var asset:Dynamic = graphic;
		if (!unique && Std.isOfType(asset, String)) {
			var g = flixel.FlxG.bitmap.add(cast(asset, String), unique, key);
			if (g != null) Paths.applyReferenceSize(g, Path.withoutExtension(cast(asset, String)), cast(asset, String));
		}
		return super.loadGraphic(graphic, animated, frameWidth, frameHeight, unique, key);
	}

	override public function getScreenPosition(?result:FlxPoint, ?camera:flixel.FlxCamera):FlxPoint {
		var p = super.getScreenPosition(result, camera);
		#if mobile
		if (funkin.backend.utils.ScreenUtil.anchorActive) funkin.backend.utils.ScreenUtil.anchorPoint(this, p);
		#end
		return p;
	}

	public function onPropertySet(property:String, value:Dynamic) {
		if (property.startsWith("velocity") || property.startsWith("acceleration"))
			moves = true;
	}

	private var countedBeat = 0;
	public function beatHit(curBeat:Int)
	{
		if(!animEnabled) return;
		if (lastAnimContext != LOCK && beatAnims.length > 0 && (curBeat + beatOffset) % beatInterval == 0)
		{
			// TODO: find a solution without countedBeat
			var anim = beatAnims[FlxMath.wrap(countedBeat++, 0, beatAnims.length - 1)];
			if (anim.name != null && anim.name != "null" && anim.name != "none")
				playAnim(anim.name, anim.forced);
		}
	}

	public function stepHit(curBeat:Int)
	{
	}

	public function measureHit(curMeasure:Int)
	{
	}

	/** Ancho de referencia 1280: en modo Full, los sprites de HUD creados por scripts de mods se centran al dibujarse. */
	public override function draw() {
		var d = funkin.backend.psych.PsychShift.offset();
		if (d > 0 && Type.getClass(this) == FunkinSprite && visible && funkin.backend.psych.PsychShift.hudCam(this)) {
			var ox = x, sx = scale.x;
			var w = Math.abs(frameWidth * scale.x);
			if (w >= funkin.backend.psych.PsychShift.BASE_W * 0.95 && ox <= 2 && ox + w >= funkin.backend.psych.PsychShift.BASE_W - 2)
				scale.x = sx * flixel.FlxG.width / funkin.backend.psych.PsychShift.BASE_W;
			x = ox + d;
			__drawInner();
			x = ox;
			scale.x = sx;
		} else __drawInner();
	}

	function __drawInner() {
		// re-implementing the `onDraw` functionality from `FlxSprite` since `FlxAnimate` didn't have this, so we have to add it back in ourselves
	    if (this.isAnimate && this.__drawOverrided) {
	        this.__drawOverrided = false;
	        this.onDraw(this);
	        this.__drawOverrided = true;
			return;
	    }
	    super.draw();
	}

	// ANIMATE ATLAS DRAWING
	#if REGION
	public override function destroy()
	{
		if (animOffsets != null) {
			for (key in animOffsets.keys()) {
				final point = animOffsets[key];
				animOffsets.remove(key);
				if (point != null)
					point.put();
			}
			animOffsets = null;
		}
		super.destroy();

		_rect2 = FlxDestroyUtil.put(_rect2);
	}
	#end

	// OFFSETTING
	#if REGION
	public var animOffsets:Map<String, FlxPoint> = new Map<String, FlxPoint>();

	public function addOffset(name:String, x:Float = 0, y:Float = 0)
	{
		animOffsets[name] = FlxPoint.get(x, y);
	}

	public function switchOffset(anim1:String, anim2:String)
	{
		var old = animOffsets[anim1];
		animOffsets[anim1] = animOffsets[anim2];
		animOffsets[anim2] = old;
	}
	#end

	// PLAYANIM
	#if REGION
	public var lastAnimContext:PlayAnimContext = DANCE;

	public function playAnim(AnimName:String, ?Force:Null<Bool>, Context:PlayAnimContext = NONE, Reversed:Bool = false, Frame:Int = 0):Void
	{
		if (AnimName == null || (!hasAnim(AnimName) && !debugMode))
			return;

		if (Force == null) {
			var anim = animDatas.get(AnimName);
			Force = anim != null && anim.forced;
		}

		animation.play(AnimName, Force, Reversed, Frame);

		var daOffset = getAnimOffset(AnimName);
		frameOffset.set(daOffset.x, daOffset.y);
		daOffset.putWeak();

		lastAnimContext = Context;
	}

	public inline function addAnim(name:String, prefix:String, frameRate:Float = 24, ?looped:Bool, ?forced:Bool, ?indices:Array<Int>, x:Float = 0, y:Float = 0, animType:XMLAnimType = NONE, animateAtlasLabel:Bool = false)
	{
		return XMLUtil.addAnimToSprite(this, {
			name: name,
			anim: prefix,
			fps: frameRate,
			loop: looped == null ? animType == LOOP : looped,
			animType: animType,
			x: x,
			y: y,
			indices: indices,
			forced: forced,
			label: animateAtlasLabel
		});
	}

	public inline function removeAnim(name:String) {
		animation.remove(name);
	}

	public function getAnim(name:String):OneOfTwo<FlxAnimation, FlxAnimateAnimation> {
		return animation.getByName(name);
	}

	public inline function getAnimOffset(name:String)
	{
		if (animOffsets.exists(name))
			return animOffsets[name];
		return FlxPoint.weak(0, 0);
	}

	public inline function hasAnim(AnimName:String):Bool
		return animation != null && animation.exists(AnimName);

	public inline function getAnimName()
		return animation.name;

	public inline function isAnimReversed():Bool
		return animation.curAnim?.reversed ?? false;

	public inline function getNameList():Array<String>
		return animation.getNameList();

	public inline function stopAnim()
		animation.stop();

	public inline function isAnimFinished()
		return animation.curAnim?.finished ?? true;

	public inline function isAnimAtEnd()
		return animation.curAnim?.isAtEnd ?? false;

	override function updateAnimation(elapsed:Float) {
		if (animEnabled)
			super.updateAnimation(elapsed);
	}

	// Backwards compat (the names used to be all different and it sucked, please lets use the same format in the future)  - Nex
	@:dox(hide) public inline function hasAnimation(AnimName:String) return hasAnim(AnimName);
	@:dox(hide) public inline function removeAnimation(name:String) return removeAnim(name);
	@:dox(hide) public inline function stopAnimation() return stopAnim();
	#end

	// Getter / Setters

	@:noCompletion private function set_beatInterval(v:Int) {
		if (v < 1)
			v = 1;

		return beatInterval = v;
	}

	@:noCompletion
	@:deprecated("`FunkinSprite.animateAtlas` is deprecated, just use `FunkinSprite` instead")
	public function get_animateAtlas():FunkinSprite
    	return isAnimate ? this : null;

	@:noCompletion private inline function get_globalCurFrame()
		return animation.curAnim?.curFrame ?? 0;

	@:noCompletion private inline function set_globalCurFrame(val:Int) {
		if (animation.curAnim != null)
			animation.curAnim.curFrame = val;
		return val;
	}

    override function prepareDrawMatrix(matrix:FlxMatrix, camera:FlxCamera):Void {
		super.prepareDrawMatrix(matrix, camera);

		if(camera is FakeCamera) camera = this.camera;

		final ox = camera.width * 0.5, oy = camera.height * 0.5;
		final sx = (camera.scaleX > 0.0 ? Math.max : Math.min)(0.0, (1.0 - zoomFactor) / camera.scaleX + zoomFactor);
		final sy = (camera.scaleY > 0.0 ? Math.max : Math.min)(0.0, (1.0 - zoomFactor) / camera.scaleY + zoomFactor);

		if (zoomFactorEnabled && zoomFactor != 1) {
			matrix.setTo(
				matrix.a * sx, matrix.b * sy,
				matrix.c * sx, matrix.d * sy,
				(matrix.tx - ox) * sx + ox,
				(matrix.ty - oy) * sy + oy
			);
		}

		if (angleFactorEnabled && angleFactor != 1) {
			matrix.translate(-ox, -oy);
			matrix.rotate(-camera.angle * FlxAngle.TO_RAD * (1.0 - angleFactor));
			matrix.translate(ox, oy);
		}
	}

	override function checkFlipX() {
		return super.checkFlipX() != camera.flipX;
	}
	override function checkFlipY() {
		return super.checkFlipY() != camera.flipY;
	}
}