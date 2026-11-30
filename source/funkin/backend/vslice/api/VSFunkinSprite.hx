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
		makeGraphic(width, height, color);
		return this;
	}

	static function stripLib(key:String):String
		return VSliceConverters.stripLibrary(key);
}
