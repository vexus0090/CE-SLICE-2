package funkin.backend.vslice.api;

import flixel.util.FlxColor;
import funkin.backend.FunkinSprite;

/**
 * V-Slice `FunkinSprite` look-alike on top of Codename's FunkinSprite.
 */
class VSFunkinSprite extends FunkinSprite {
	public var zIndex:Int = 0;

	public static function create(x:Float = 0, y:Float = 0, key:String):VSFunkinSprite {
		var s = new VSFunkinSprite(x, y);
		s.loadTexture(key);
		return s;
	}

	public static function createSparrow(x:Float = 0, y:Float = 0, key:String):VSFunkinSprite {
		var s = new VSFunkinSprite(x, y);
		s.loadSparrow(key);
		return s;
	}

	public function loadTexture(key:String):VSFunkinSprite {
		loadGraphic(Paths.image(stripLib(key)));
		return this;
	}

	public function loadSparrow(key:String):VSFunkinSprite {
		frames = Paths.getFrames(stripLib(key));
		return this;
	}

	public function makeSolidColor(width:Int, height:Int, color:FlxColor = FlxColor.WHITE):VSFunkinSprite {
		if (width > 2048 || height > 2048) {
			// una textura enorme no se dibuja en muchos telefonos: se hace chica y se escala
			makeGraphic(Math.ceil(width / 8), Math.ceil(height / 8), color);
			scale.set(width / frameWidth, height / frameHeight);
			updateHitbox();
		} else
			makeGraphic(width, height, color);
		return this;
	}

	// ---------- resto de la API de V-Slice ----------
	public function getCurrentAnimation():String return animation == null || animation.curAnim == null ? "" : animation.curAnim.name;
	public function isAnimationFinished():Bool return animation == null || animation.curAnim == null || animation.curAnim.finished;
	public function isAnimationDynamic(?name:String):Bool return false;
	public function listAnimations():Array<String> return animation == null ? [] : animation.getNameList();
	public function loadTextureAsync(key:String):VSFunkinSprite return loadTexture(key);
	public function loadTextureBase(key:String):VSFunkinSprite return loadTexture(key);
	public function loadBitmapData(bd:openfl.display.BitmapData):VSFunkinSprite { loadGraphic(bd); return this; }
	public function loadTextureAtlas(?key:String, ?settings:Dynamic):VSFunkinSprite return this;
	public function loadPacker(?key:String):VSFunkinSprite return loadSparrow(key);
	public function createPacker(?key:String):VSFunkinSprite return loadSparrow(key);
	public function getFrameLabelList(?symbol:String):Array<String> return [];
	public function getFrameLabel(?name:String):Dynamic return null;
	public function getFramesWithKeyword(?k:String):Array<Dynamic> return [];
	public function getDefaultAtlasSettings():Dynamic return {};
	public function getDefaultSymbol():String return "";
	public function getFirstElement():Dynamic return null;
	public function getSymbolElements(?s:String):Array<Dynamic> return [];
	public function replaceSymbolGraphic(?a:Dynamic, ?b:Dynamic, ?c:Dynamic):Void {}
	public function scaleElement(?a:Dynamic, ?b:Dynamic, ?c:Dynamic):Void {}
	override public function clone():VSFunkinSprite {
		var c = new VSFunkinSprite(x, y);
		c.frames = frames;
		c.scale.copyFrom(scale);
		c.updateHitbox();
		c.antialiasing = antialiasing;
		c.zIndex = zIndex;
		return c;
	}

	static function stripLib(key:String):String
		return VSliceConverters.stripLibrary(key);
}
