package funkin.backend.system;

import flash.display.Bitmap;
import flash.display.BitmapData;
import flash.display.Sprite;
import flash.Lib;
import flixel.system.FlxBasePreloader;
import openfl.display.GraphicsShader;
import openfl.filters.GlowFilter;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;

@:font("building/preloader/DS-Digital.ttf") class PreDigitalFont extends openfl.text.Font {}
@:font("building/preloader/Quantico.ttf") class PreQuanticoFont extends openfl.text.Font {}
@:font("building/preloader/Inconsolata-Black.ttf") class PreBlackFont extends openfl.text.Font {}
@:font("building/preloader/Inconsolata-Bold.ttf") class PreBoldFont extends openfl.text.Font {}

/**
 * Pantalla de carga estilo display VFD (tomada del preloader de MultiSlice).
 * Version simplificada: no depende de los registros de V-Slice, el avance sigue la carga real
 * y los pasos de texto se reparten sobre ese avance.
 */
class VFDPreloader extends FlxBasePreloader
{
	static inline var BASE_WIDTH:Float = 1280;
	static inline var BAR_PADDING:Float = 20;
	static inline var BAR_HEIGHT:Int = 12;
	static inline var PIECES_COUNT:Int = 16;
	static inline var MIN_TIME:Float = 1.6;
	static inline var COLOR_BG:Int = 0xFF03050F;
	static inline var COLOR_BAR:Int = 0xFF3DB2FF;
	static inline var COLOR_GLOW:Int = 0xFFFF1F33;
	static inline var COLOR_RED:Int = 0xFFFF2A3C;
	var fDigital:String = "_typewriter";
	var fQuantico:String = "_typewriter";
	var fBlack:String = "_typewriter";
	var fBold:String = "_typewriter";

	static final STEPS:Array<String> = [
		"Loading", "Downloading assets", "Initializing scripts", "Caching graphics",
		"Caching fonts", "Caching audio", "Caching additional data", "Parsing game data", "Finishing up"
	];

	var ratio:Float = 1;
	var pieces:Array<Sprite> = [];
	var leftText:TextField;
	var rightText:TextField;
	var rGroup:Sprite;
	var lines:Sprite;
	var vfd:VFDOverlayShader;
	var vfdBmp:Bitmap;
	var shown:Float = 0;

	public function new()
	{
		super(MIN_TIME);
	}

	override function create():Void
	{
		super.create();
		try {
			openfl.text.Font.registerFont(PreDigitalFont); fDigital = new PreDigitalFont().fontName;
			openfl.text.Font.registerFont(PreQuanticoFont); fQuantico = new PreQuanticoFont().fontName;
			openfl.text.Font.registerFont(PreBlackFont); fBlack = new PreBlackFont().fontName;
			openfl.text.Font.registerFont(PreBoldFont); fBold = new PreBoldFont().fontName;
		} catch (e:Dynamic) {}
		Lib.current.stage.color = COLOR_BG;
		this._width = Lib.current.stage.stageWidth;
		this._height = Lib.current.stage.stageHeight;

		#if mobile
		var dpiScale:Float = 2.0;
		try dpiScale = Lib.current.stage.window.display.dpi / 160.0 catch (e:Dynamic) {}
		if (dpiScale <= 0) dpiScale = 2.0;
		ratio = (this._width / dpiScale) / BASE_WIDTH;
		#end
		if (ratio < 0.3) ratio = 0.3;

		lines = new Sprite();
		lines.graphics.lineStyle(2, COLOR_RED);
		lines.graphics.drawRect(-2, 0, this._width + 4, 30);
		lines.y = this._height * 0.67;
		addChild(lines);

		var pw:Float = (this._width - BAR_PADDING * 2) / PIECES_COUNT;
		for (i in 0...PIECES_COUNT)
		{
			var p:Sprite = new Sprite();
			p.graphics.beginFill(COLOR_BAR);
			p.graphics.drawRoundRect(0, 0, pw - 8, BAR_HEIGHT, 4, 4);
			p.graphics.endFill();
			p.filters = [glow(6)];
			p.x = i * (p.width + 8);
			p.y = lines.y + 8;
			p.alpha = 0.1;
			addChild(p);
			pieces.push(p);
		}

		leftText = text(BAR_PADDING * ratio, lines.y, "Loading \n0/8 .", COLOR_BAR);
		var lf = new TextFormat(fDigital, Std.int(36 * ratio), COLOR_BAR, false);
		lf.align = TextFormatAlign.LEFT;
		leftText.defaultTextFormat = lf;
		leftText.width = this._width - BAR_PADDING * 2;
		leftText.filters = [glow(10)];
		addChild(leftText);
		leftText.y -= leftText.textHeight * 2.5;

		rightText = text(BAR_PADDING, this._height - BAR_PADDING - BAR_HEIGHT - 20, "0%", COLOR_BAR);
		var rf = new TextFormat(fDigital, 18, COLOR_BAR, false);
		rf.align = TextFormatAlign.RIGHT;
		rightText.defaultTextFormat = rf;
		rightText.filters = [glow(6)];
		addChild(rightText);

		rGroup = new Sprite();
		rGroup.graphics.beginFill(COLOR_RED, 1);
		rGroup.graphics.drawRoundRect(0, 40, 64, 20, 5, 5);
		rGroup.graphics.drawRoundRect(70, 40, 58, 20, 5, 5);
		rGroup.graphics.endFill();
		rGroup.graphics.beginFill(COLOR_RED, 0.12);
		rGroup.graphics.drawRoundRect(0, 40, 128, 20, 5, 5);
		rGroup.graphics.endFill();
		rGroup.x = this._width * 0.64;
		rGroup.y = leftText.y;
		addChild(rGroup);

		var dsp = text(10, 40, "DSP", 0x000000);
		dsp.width = 60;
		dsp.defaultTextFormat = new TextFormat(fQuantico, 18, 0x000000, false);
		dsp.text = "DSP";
		rGroup.addChild(dsp);
		var fnf = text(78, 40, "FNF", 0x000000);
		fnf.width = 60;
		fnf.defaultTextFormat = new TextFormat(fQuantico, 18, 0x000000, false);
		fnf.text = "FNF";
		rGroup.addChild(fnf);
		var enh = text(-100, 40, "ENHANCED", COLOR_BAR);
		enh.width = 200;
		enh.defaultTextFormat = new TextFormat(fBlack, 14, COLOR_RED, false);
		enh.text = "ENHANCED";
		enh.filters = [glow(6)];
		rGroup.addChild(enh);
		var st = text(0, 0, "NATURAL STEREO", COLOR_BAR);
		st.width = this._width;
		st.defaultTextFormat = new TextFormat(fBold, 34, COLOR_BAR, false);
		st.text = "NATURAL STEREO";
		st.filters = [glow(8)];
		rGroup.addChild(st);

		vfdBmp = new Bitmap(new BitmapData(Std.int(this._width), Std.int(this._height), true, 0xFFFFFFFF));
		addChild(vfdBmp);
		vfd = new VFDOverlayShader();
		vfdBmp.shader = vfd;

		Lib.current.stage.addEventListener(openfl.events.Event.RESIZE, onResize);
		onResize(null);
	}

	function onResize(_):Void
	{
		scaleX = lime.app.Application.current.window.width / this._width;
		scaleY = lime.app.Application.current.window.height / this._height;
	}

	function glow(blur:Float):GlowFilter
	{
		var size:Float = blur * Math.max(ratio, 0.5);
		return new GlowFilter(COLOR_GLOW, 0.85, size, size, 2, 2);
	}

	function text(x:Float, y:Float, t:String, color:Int):TextField
	{
		var tf:TextField = new TextField();
		tf.selectable = false;
		tf.width = this._width - BAR_PADDING * 2;
		tf.x = x;
		tf.y = y;
		tf.text = t;
		tf.textColor = color;
		return tf;
	}

	override function update(percent:Float):Void
	{
		var elapsed:Float = (Date.now().getTime() - this._startTime) / 1000;
		if (vfd != null) vfd.elapsedTime = elapsed * 100;

		// el avance mostrado sigue a la carga real pero nunca va mas rapido que el tiempo minimo
		var target:Float = Math.min(percent, Math.min(1, elapsed / MIN_TIME));
		shown += (target - shown) * 0.25;
		var pct:Float = Math.min(1, Math.max(0, shown));

		var n:Int = Std.int(pct * pieces.length);
		for (i in 0...pieces.length) pieces[i].alpha = i <= n ? 0.9 : 0.1;

		var step:Int = Std.int(Math.min(8, Math.floor(pct * 8.99)));
		var dots:String = "";
		for (_ in 0...(Std.int(elapsed / 0.5) % 3 + 1)) dots += ".";
		var msg:String = STEPS[step] + " \n" + step + "/8 " + dots;
		if (leftText != null && leftText.text != msg) leftText.text = msg;
		if (rightText != null) rightText.text = Math.floor(pct * 100) + "%";

		super.update(percent);
	}

	override function destroy():Void
	{
		Lib.current.stage.removeEventListener(openfl.events.Event.RESIZE, onResize);
		super.destroy();
	}
}

class VFDOverlayShader extends GraphicsShader
{
	public var elapsedTime(default, set):Float = 0;

	function set_elapsedTime(value:Float):Float
	{
		u_time.value = [value];
		return value;
	}

	@:glFragmentSource('#pragma header
		const vec2 s = vec2(1, 1.7320508);
		uniform float u_time;
		float rand(vec2 co){ return fract(sin(dot(co.xy ,vec2(12.9898,78.233))) * 43758.5453); }
		void main(void) {
			vec4 col = texture2D (bitmap, openfl_TextureCoordv);
			const float tileAmount = 10.;
			vec2 uv = (2. * openfl_TextureCoordv.xy * -1.);
			uv *= 50.;
			vec4 hexCenter = floor(vec4(uv, uv - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
			vec4 offset = vec4(uv - hexCenter.xy * s, uv - (hexCenter.zw + 0.5) * s) + 0.0;
			vec4 hexInfo = dot(offset.xy, offset.xy) < dot(offset.zw, offset.zw) ? vec4(offset.xy, hexCenter.xy) : vec4(offset.zw, hexCenter.zw);
			vec2 p = abs(hexInfo.xy);
			float edgeDist = max(dot(p, normalize(vec2(1.0, sqrt(3.0)))), p.x);
			float edgeWidth = 0.05 * tileAmount;
			float edgeSharpness = 0.011 * tileAmount;
			float outline = smoothstep(edgeWidth - edgeSharpness, edgeWidth, edgeDist);
			float color_mix = mix(0.0, 0.3, outline);
			float flicker = (sin(u_time) * 0.05) + 1.0;
			float sinshit = smoothstep(-3.0, 1.0, sin(uv.y * 3.));
			col = vec4(vec3(0.0), color_mix);
			col = mix(col, vec4(0., 0., 0., sinshit), 0.5 * flicker);
			float specs = rand(uv.xy);
			vec4 noise = vec4(0., 0., 0., specs);
			col = mix(col, noise, 0.1);
			gl_FragColor = col;
		}
	')
	public function new()
	{
		super();
		this.elapsedTime = 0;
	}

	public function update(elapsed:Float):Void
	{
		this.elapsedTime += elapsed;
	}
}
