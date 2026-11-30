package funkin.backend.vslice.api;

import funkin.backend.shaders.FunkinShader;

/**
 * `funkin.graphics.shaders.DropShadowShader` de V-Slice. Aqui es solo un contenedor de propiedades (sin efecto visual):
 * deja que los stages que lo configuran carguen y se vean sin la sombra.
 */
@:keep
@:noCustomClass // el macro de clases personalizadas no puede heredar de FunkinShader (ya declara hget/hset)
class DropShadowShader extends FunkinShader {
	public var color:Int = 0xFFDFEF3C;
	public var angle:Float = 0;
	public var distance:Float = 15;
	public var strength:Float = 1;
	public var threshold:Float = 0.1;
	public var antialiasAmt:Float = 2;
	public var useAltMask:Bool = false;
	public var maskThreshold:Float = 1;
	public var attachedSprite:Dynamic = null;
	public var baseHue:Float = 0;
	public var baseSaturation:Float = 0;
	public var baseBrightness:Float = 0;
	public var baseContrast:Float = 0;
	public var angOffset:Float = 0;

	public function new() {
		super();
	}

	public function setAdjustColor(b:Float, h:Float, c:Float, s:Float):Void {
		baseBrightness = b;
		baseHue = h;
		baseContrast = c;
		baseSaturation = s;
	}

	public function loadAltMask(path:String):Void {}
	public function updateFrameInfo(?frame:Dynamic):Void {}
}
