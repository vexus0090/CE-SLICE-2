package funkin.backend.vslice.api;

import flixel.math.FlxAngle;
import funkin.backend.shaders.FunkinShader;

/**
 * `funkin.graphics.shaders.AdjustColorShader` de V-Slice: recreacion del filtro "Adjust Color" de Animate
 * (tono, saturacion, contraste, brillo). Los stages de V-Slice lo asignan a personajes y props (`sprite.shader = ...`).
 */
@:keep
@:noCustomClass // el macro de clases personalizadas no puede heredar de FunkinShader (ya declara hget/hset)
class AdjustColorShader extends FunkinShader {
	static final FRAG:String = "
#pragma header

uniform float brightness;
uniform float contrast;
uniform mat3 hueMatrix;
uniform mat3 saturationMatrix;

void main() {
	vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
	float a = color.a;
	vec3 rgb = a > 0.0 ? color.rgb / a : color.rgb;
	rgb = rgb * hueMatrix;
	rgb = rgb * saturationMatrix;
	rgb = (rgb - 0.5) * contrast + 0.5 + brightness;
	rgb = clamp(rgb, 0.0, 1.0);
	gl_FragColor = vec4(rgb * a, a);
}
";

	public var hue(default, set):Float = 0;
	public var saturation(default, set):Float = 0;
	public var brightness(default, set):Float = 0;
	public var contrast(default, set):Float = 0;

	var hueMatrix:Array<Float>;
	var saturationMatrix:Array<Float>;

	public function new() {
		super(FRAG);
		hue = 0;
		saturation = 0;
		brightness = 0;
		contrast = 0;
	}

	function set_hue(val:Float):Float {
		hue = val;
		hueMatrix = makeHueMatrix(val * FlxAngle.TO_RAD);
		updateMatrices();
		return val;
	}

	function set_saturation(val:Float):Float {
		saturation = val;
		if (val > 0) val *= 3;
		saturationMatrix = makeSaturationMatrix(1 + (val / 100));
		updateMatrices();
		return saturation;
	}

	function set_brightness(val:Float):Float {
		brightness = val;
		setFloat("brightness", val / 255);
		return val;
	}

	function set_contrast(val:Float):Float {
		contrast = val;
		var v = 1 + (val / 100);
		if (v > 1.0) {
			v = (((0.00852259 * Math.pow(2.718281828459045, 4.76454 * (v - 1.0))) * 1.01) - 0.0086078159) * 10.0;
			v += 1.0;
		}
		setFloat("contrast", v);
		return contrast;
	}

	function updateMatrices():Void {
		if (hueMatrix != null) setFloatArray("hueMatrix", hueMatrix);
		if (saturationMatrix != null) setFloatArray("saturationMatrix", saturationMatrix);
	}

	function makeHueMatrix(h:Float):Array<Float> {
		var c = Math.cos(h);
		var s = Math.sin(h);
		var wR = 0.299, wG = 0.587, wB = 0.114;
		return [
			wR + (1 - wR) * c - wR * s, wG - wG * c - wG * s, wB - wB * c + (1 - wB) * s,
			wR - wR * c + 0.143 * s, wG + (1 - wG) * c + 0.140 * s, wB - wB * c - 0.283 * s,
			wR - wR * c - (1 - wR) * s, wG - wG * c + wG * s, wB + (1 - wB) * c + wB * s
		];
	}

	function makeSaturationMatrix(s:Float):Array<Float> {
		var lr = 0.2126, lg = 0.7152, lb = 0.0722;
		var inv = 1.0 - s;
		return [
			lr * inv + s, lg * inv, lb * inv,
			lr * inv, lg * inv + s, lb * inv,
			lr * inv, lg * inv, lb * inv + s
		];
	}
}
