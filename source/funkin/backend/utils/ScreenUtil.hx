package funkin.backend.utils;

import flixel.FlxBasic;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;

class ScreenUtil
{
	public static inline var BACKGROUND_COVERAGE:Float = 0.85;

	public static var autoAdapt:Bool = true;

	/**
	 * Anclaje horizontal/vertical para estados de mods (ModState) en estilo Full.
	 * Lo del centro se queda centrado, lo de la izquierda/derecha se pega a los bordes de la pantalla.
	 * Se aplica al DIBUJAR (getScreenPosition), asi los tweens/lerps de los scripts siguen funcionando.
	 */
	public static var anchorActive:Bool = false;
	public static var anchorEnabled:Bool = true;

	static var registered:Bool = false;

	public static var isFull(get, never):Bool;
	public static var extraWidth(get, never):Float;
	public static var extraHeight(get, never):Float;
	public static var sideOffset(get, never):Float;
	public static var verticalOffset(get, never):Float;
	public static var safeLeft(get, never):Float;
	public static var safeRight(get, never):Float;
	public static var safeTop(get, never):Float;
	public static var safeBottom(get, never):Float;

	static inline function get_isFull():Bool
		return funkin.backend.system.FunkinRatioScaleMode.isFullScreenStyle();

	static inline function get_extraWidth():Float
		return Math.max(0, FlxG.width - FlxG.initialWidth);

	static inline function get_extraHeight():Float
		return Math.max(0, FlxG.height - FlxG.initialHeight);

	static inline function get_sideOffset():Float
		return extraWidth / 2;

	static inline function get_verticalOffset():Float
		return extraHeight / 2;

	static function insetToGame(inset:Float, horizontal:Bool):Float
	{
		if (FlxG.scaleMode == null || FlxG.game == null)
			return 0;
		var scale = horizontal ? FlxG.scaleMode.scale.x : FlxG.scaleMode.scale.y;
		if (scale <= 0 || Math.isNaN(scale))
			return 0;
		var border = horizontal ? FlxG.game.x : FlxG.game.y;
		return Math.max(0, (inset - border) / scale);
	}

	static function get_safeLeft():Float
		return #if mobile insetToGame(funkin.backend.system.Main.safeInsetLeft, true) #else 0 #end;

	static function get_safeRight():Float
		return #if mobile insetToGame(funkin.backend.system.Main.safeInsetRight, true) #else 0 #end;

	static function get_safeTop():Float
		return #if mobile insetToGame(funkin.backend.system.Main.safeInsetTop, false) #else 0 #end;

	static function get_safeBottom():Float
		return #if mobile insetToGame(funkin.backend.system.Main.safeInsetBottom, false) #else 0 #end;

	/**
	 * Los menus de mods (ModState) se hicieron para 1280x720: en Full se descuadran. Si la opcion esta activa,
	 * mientras haya un ModState la pantalla pasa a Original (barras a los lados) y vuelve a Full en el resto de estados.
	 */
	static function onPreStateCreate(state:FlxState)
	{
		#if mobile
		var isMs = (state is funkin.backend.scripting.ModState);
		var ln = funkin.backend.scripting.ModState.lastName;
		var isEd = isMs && ln != null && ln.indexOf("Mi") == 0 && ln.indexOf("Editor") > 0;
		// Full en todo el juego (menus y editores incluidos); solo los menus de mod van en Original si esa opcion esta activa.
		var want = funkin.options.Options.modMenusOriginal && isMs;
		if (funkin.backend.system.FunkinRatioScaleMode.forceOriginal != want)
		{
			funkin.backend.system.FunkinRatioScaleMode.forceOriginal = want;
			funkin.backend.system.FunkinRatioScaleMode.refreshQuiet();
		}
		#end
	}

	/** En Full las camaras de PlayState deben ocupar todo el ancho (si se quedan en 1280 el juego se ve pegado a la izquierda). */
	public static function fitPlayCameras():Void
	{
		if (!isFull || !(FlxG.state is funkin.game.PlayState))
			return;
		var ps:funkin.game.PlayState = cast FlxG.state;
		for (c in [ps.camGame, ps.camHUD])
			if (c != null && c.x == 0 && c.y == 0 && (c.width != FlxG.width || c.height != FlxG.height))
				c.setSize(FlxG.width, FlxG.height);
	}

	public static function init()
	{
		if (registered)
			return;
		registered = true;
		FlxG.signals.preStateCreate.add(onPreStateCreate);
		FlxG.signals.postStateSwitch.add(() -> {adaptState(FlxG.state); updateBars(); fitPlayCameras();});
		FlxG.signals.gameResized.add((_, _) -> {adaptState(FlxG.state); updateBars(); fitPlayCameras();});
	}

	/** Ancho (en px de juego) de las barras negras extra en menus de mods con pantalla Original. */
	public static var barInset:Float = 0;
	public static var bars:openfl.display.Sprite;

	/** Barras negras a AMBOS lados en menus de mods (modo Original), un poco mas anchas que el letterbox. */
	public static function updateBars():Void
	{
		#if mobile
		try
		{
			var on = funkin.backend.system.FunkinRatioScaleMode.forceOriginal && (FlxG.state is funkin.backend.scripting.ModState);
			if (bars == null)
			{
				bars = new openfl.display.Sprite();
				bars.mouseEnabled = false;
				bars.mouseChildren = false;
			}
			if (!on)
			{
				barInset = 0;
				if (bars.parent != null)
					bars.parent.removeChild(bars);
				return;
			}
			var gw:Float = FlxG.scaleMode.gameSize.x;
			var scale:Float = gw / FlxG.width;
			var extra:Float = gw * 0.008;
			barInset = extra / scale;
			var left:Float = FlxG.game.x;
			var top:Float = FlxG.game.y;
			var sw:Float = FlxG.stage.stageWidth;
			var sh:Float = FlxG.stage.stageHeight;
			var g = bars.graphics;
			g.clear();
			g.beginFill(0x000000, 1);
			// coordenadas locales de FlxG.game (el juego no esta escalado, solo desplazado)
			g.drawRect(-left, -top, left + extra, sh);
			g.drawRect(gw - extra, -top, Math.max(0, sw - left - gw + extra), sh);
			g.endFill();
			bars.mouseEnabled = false;
			if (bars.parent != FlxG.game)
				FlxG.game.addChild(bars);
		}
		catch (e:Dynamic) {}
		#end
	}

	public static function fitStrumX(x:Float, width:Float, absolute:Bool, margin:Float = 12):Float
	{
		if (!isFull)
			return x;
		if (absolute)
			x += sideOffset;
		var minX = safeLeft + margin;
		var maxX = FlxG.width - safeRight - margin - width;
		if (maxX < minX)
			return (minX + FlxG.width - safeRight - margin - width) / 2;
		return Math.min(Math.max(x, minX), maxX);
	}

	public static function usableArea():{left:Float, right:Float}
	{
		if (!isFull)
			return {left: 0, right: FlxG.width};
		return {left: safeLeft, right: FlxG.width - safeRight};
	}

	static inline function ramp(c:Float, size:Float):Float
	{
		var t = (c - size * 0.3) / (size * 0.4);
		return t < 0 ? 0 : (t > 1 ? 1 : t);
	}

	/** Desplazamiento en X (en unidades de juego) que recibe un objeto por el anclaje. */
	public static function anchorDX(o:FlxObject):Float
	{
		if (!anchorActive || o == null)
			return 0;
		var extra = extraWidth;
		if (extra <= 0 || o.width >= FlxG.width * 0.98)
			return 0;
		return extra * ramp(o.x + o.width * 0.5, FlxG.initialWidth);
	}

	/** Desplazamiento en Y (en unidades de juego) que recibe un objeto por el anclaje. */
	public static function anchorDY(o:FlxObject):Float
	{
		if (!anchorActive || o == null)
			return 0;
		var extra = extraHeight;
		if (extra <= 0 || o.height >= FlxG.height * 0.98)
			return 0;
		return extra * ramp(o.y + o.height * 0.5, FlxG.initialHeight);
	}

	public static inline function anchorPoint(o:FlxObject, p:flixel.math.FlxPoint):flixel.math.FlxPoint
	{
		if (anchorActive)
		{
			p.x += anchorDX(o);
			p.y += anchorDY(o);
		}
		return p;
	}

	public static function adaptState(state:FlxState)
	{
		anchorActive = anchorEnabled && isFull && state != null && (extraWidth > 0 || extraHeight > 0) && (state is funkin.backend.scripting.ModState);
		if (!autoAdapt || !isFull || state == null || (extraWidth <= 0 && extraHeight <= 0))
			return;
		if (state is funkin.game.PlayState || state is funkin.editors.ui.UIState)
			return;
		try
		{
			adaptMembers(state.members);
		}
		catch (e:Dynamic) {}
	}

	static function adaptMembers(members:Array<Dynamic>)
	{
		if (members == null)
			return;
		for (member in members)
		{
			if (member == null || !member.exists)
				continue;
			if (member is FlxSpriteGroup || member is FlxTypedGroup)
			{
				var group:Dynamic = member;
				adaptMembers(group.members);
			}
			else if (member is FlxSprite)
				adaptBackground(cast member);
		}
	}

	public static function adaptBackground(sprite:FlxSprite):Bool
	{
		if (sprite == null || sprite is FlxText || sprite.graphic == null)
			return false;
		var className = Type.getClassName(Type.getClass(sprite));
		if (className != null && (className.indexOf("Backdrop") >= 0 || className.indexOf("Alphabet") >= 0))
			return false;
		if (sprite.width < FlxG.initialWidth * BACKGROUND_COVERAGE || sprite.height < FlxG.initialHeight * BACKGROUND_COVERAGE)
			return false;
		if (sprite.width >= FlxG.width && sprite.height >= FlxG.height)
			return false;
		coverSprite(sprite);
		return true;
	}

	public static function coverSprite(sprite:FlxSprite, extraScale:Float = 1)
	{
		if (sprite == null || sprite.frameWidth <= 0 || sprite.frameHeight <= 0)
			return;
		var centerX = sprite.x + sprite.width / 2;
		var centerY = sprite.y + sprite.height / 2;
		if (Math.abs(centerX - FlxG.initialWidth / 2) < Math.abs(centerX - FlxG.width / 2))
			centerX += sideOffset;
		if (Math.abs(centerY - FlxG.initialHeight / 2) < Math.abs(centerY - FlxG.height / 2))
			centerY += verticalOffset;
		var needed = Math.max(FlxG.width / sprite.width, FlxG.height / sprite.height) * extraScale;
		if (needed > 1)
		{
			sprite.scale.x *= needed;
			sprite.scale.y *= needed;
			sprite.updateHitbox();
		}
		sprite.x = centerX - sprite.width / 2;
		sprite.y = centerY - sprite.height / 2;
	}

	public static function centerLayout(object:FlxObject)
	{
		if (object == null || !isFull)
			return;
		object.x += sideOffset;
		object.y += verticalOffset;
	}

	public static function centerGroup<T:FlxObject>(group:FlxTypedGroup<T>)
	{
		if (group == null || !isFull)
			return;
		for (member in group.members)
			centerLayout(member);
	}
}
