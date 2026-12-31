package funkin.backend.system;

import flixel.system.scaleModes.RatioScaleMode;

class FunkinRatioScaleMode extends RatioScaleMode {
	@:isVar public var width(get, set):Null<Int> = null;
	@:isVar public var height(get, set):Null<Int> = null;

	override public function onMeasure(Width:Int, Height:Int):Void
	{
		if (isFullScreenStyle() && Width > 0 && Height > 0)
		{
			var targetWidth:Int = width;
			var targetHeight:Int = height;
			if (Width / Height >= width / height)
				targetWidth = Math.round(height * Width / Height);
			else
				targetHeight = Math.round(width * Height / Width);

			var oldWidth:Int = FlxG.width;
			var oldHeight:Int = FlxG.height;
			@:privateAccess {
				FlxG.width = targetWidth;
				FlxG.height = targetHeight;
			}
			for (camera in FlxG.cameras.list)
			{
				if (camera == null || !isFullCamera(camera, oldWidth, oldHeight))
					continue;
				camera.width = targetWidth;
				camera.height = targetHeight;
			}
			gameSize.set(Width, Height);
			updateDeviceSize(Width, Height);
			updateScaleOffset();
			updateGamePosition();
			return;
		}
		super.onMeasure(Width, Height);
	}

	public override function updateGameSize(Width:Int, Height:Int):Void
	{
		var ratio:Float = width / height;
		var realRatio:Float = Width / Height;

		var scaleY:Bool = realRatio < ratio;
		if (fillScreen)
		{
			scaleY = !scaleY;
		}

		var targetWidth:Int = width;
		var targetHeight:Int = height;

		if (scaleY)
		{
			gameSize.x = Width;
			gameSize.y = Math.floor(gameSize.x / ratio);
		}
		else
		{
			gameSize.y = Height;
			gameSize.x = Math.floor(gameSize.y * ratio);
		}

		@:privateAccess {

			for(c in FlxG.cameras.list) {
				if (c != null && isFullCamera(c, FlxG.width, FlxG.height)) {
					c.width = targetWidth;
					c.height = targetHeight;
				}
			}

			FlxG.width = targetWidth;
			FlxG.height = targetHeight;
		}
	}

	static inline function isFullCamera(camera:flixel.FlxCamera, oldWidth:Int, oldHeight:Int):Bool
		return camera.x == 0 && camera.y == 0 && ((camera.width == oldWidth && camera.height == oldHeight) || (camera.width == FlxG.initialWidth && camera.height == FlxG.initialHeight));

	/** Lo activa ScreenUtil mientras hay un ModState (menus de mods) para forzar la pantalla Original. */
	public static var forceOriginal:Bool = false;

	/** Cancion de un mod V-Slice: sus scripts colocan todo para 16:9. */
	public static var forceVSlice:Bool = false;

	public static inline function isFullScreenStyle():Bool
		return #if mobile Options.screenStyle == "Full" && !forceOriginal && !forceVSlice #else false #end;

	public static function refresh() {
		@:privateAccess
		if (FlxG.game != null) FlxG.game.onResize(null);
		funkin.backend.utils.ScreenUtil.adaptState(FlxG.state);
	}

	/** Como refresh(), pero sin avisar al estado que se esta creando (su create() aun no corrio: onResize daba null). */
	public static function refreshQuiet() {
		@:privateAccess
		if (FlxG.game != null) {
			var st = FlxG.game._state;
			FlxG.game._state = null;
			try FlxG.game.onResize(null) catch (e:Dynamic) {}
			FlxG.game._state = st;
			// al salir de Full (mods V-Slice) las camaras que quedaron anchas se achican, si no se ve contenido fuera de la pantalla 16:9
			if (!isFullScreenStyle()) {
				for (c in FlxG.cameras.list) {
					if (c != null && c.x == 0 && c.y == 0 && (c.width > FlxG.width || c.height > FlxG.height)) {
						c.width = FlxG.width;
						c.height = FlxG.height;
					}
				}
			}
		}
	}

	public function resetSize() {
		width = null;
		height = null;
	}
	private inline function get_width():Null<Int>
		return this.width == null ? FlxG.initialWidth : this.width;
	private inline function get_height():Null<Int>
		return this.height == null ? FlxG.initialHeight : this.height;
	private inline function set_width(v:Null<Int>):Null<Int> {
		this.width = v;
		@:privateAccess
		FlxG.game.onResize(null);
		return v;
	}
	private inline function set_height(v:Null<Int>):Null<Int> {
		this.height = v;
		@:privateAccess
		FlxG.game.onResize(null);
		return v;
	}
}