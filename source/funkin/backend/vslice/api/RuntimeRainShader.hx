package funkin.backend.vslice.api;

import funkin.backend.shaders.FunkinShader;

/**
 * `funkin.graphics.shaders.RuntimeRainShader` de V-Slice: lluvia como filtro de camara
 * (`FlxG.camera.filters = [new ShaderFilter(rain)]`). Esta version dibuja tres capas de gotas en pantalla.
 * Los scripts ajustan `scale`, `intensity`, `rainColor` y llaman `updateViewInfo` + `update` cada frame.
 */
@:keep
@:noCustomClass
class RuntimeRainShader extends FunkinShader {
	static final FRAG:String = "
#pragma header

uniform float uTime;
uniform vec2 uRes;
uniform float uScale;
uniform float uIntensity;
uniform vec3 uRainColor;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rainLayer(vec2 uv, float cols, float speed, float tail, float seed, float density) {
	uv.x += uv.y * 0.12;
	float cx = floor(uv.x * cols);
	float fx = fract(uv.x * cols);
	float h = hash(vec2(cx, seed));
	float on = step(h, density);
	float width = 1.0 - smoothstep(0.0, 0.14, abs(fx - 0.5));
	float y = fract(uv.y * (0.8 + h) + uTime * speed * (0.7 + h * 0.6) + h * 9.0);
	float streak = smoothstep(1.0 - tail, 1.0, y) * (1.0 - step(0.995, y));
	return width * streak * on;
}

void main() {
	vec2 uv = openfl_TextureCoordv;
	vec4 color = flixel_texture2D(bitmap, uv);
	float aspect = uRes.x / max(uRes.y, 1.0);
	float colBase = max(uRes.x / (max(uScale, 0.5) * 5.0), 8.0);
	float density = clamp(uIntensity * 4.0, 0.0, 1.0);
	vec2 p = vec2(uv.x, uv.y);
	float rain = 0.0;
	rain += rainLayer(p, colBase, 1.6, 0.18, 1.0, density);
	rain += rainLayer(p, colBase * 0.6, 1.1, 0.14, 7.0, density) * 0.7;
	rain += rainLayer(p, colBase * 1.4, 2.1, 0.22, 13.0, density) * 0.5;
	float a = clamp(rain * 0.7, 0.0, 0.85);
	gl_FragColor = vec4(mix(color.rgb, uRainColor * color.a, a), color.a);
}
";

	public var scale(default, set):Float = 1;
	public var intensity(default, set):Float = 0.02;
	public var rainColor(default, set):Int = 0xFFa8adb5;
	/** Posicion/escala del charco (los stages de V-Slice los ajustan; aqui no se dibuja el charco). */
	public var puddleY:Float = 0;
	public var puddleScaleY:Float = 0;
	public var time:Float = 0;

	public function new() {
		super(FRAG);
		scale = 1;
		intensity = 0.02;
		rainColor = 0xFFa8adb5;
		setFloat("uTime", 0);
		setFloatArray("uRes", [1280, 720]);
	}

	function set_scale(v:Float):Float {
		scale = v;
		setFloat("uScale", v);
		return v;
	}

	function set_intensity(v:Float):Float {
		intensity = v;
		setFloat("uIntensity", v);
		return v;
	}

	function set_rainColor(v:Int):Int {
		rainColor = v;
		setFloatArray("uRainColor", [((v >> 16) & 0xFF) / 255, ((v >> 8) & 0xFF) / 255, (v & 0xFF) / 255]);
		return v;
	}

	/** V-Slice: `updateViewInfo(ancho, alto, camara)`. */
	public function updateViewInfo(width:Float, height:Float, ?camera:Dynamic):Void {
		setFloatArray("uRes", [width, height]);
	}

	/** V-Slice: `update(elapsed)`. */
	public function update(elapsed:Float):Void {
		time += elapsed;
		setFloat("uTime", time);
	}
}
