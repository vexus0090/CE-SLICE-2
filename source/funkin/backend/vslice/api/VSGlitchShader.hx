package funkin.backend.vslice.api;

import funkin.backend.shaders.CustomShader;

/** La clase `air.shaders.GlitchShader`: usa el `shaders/glitch.frag` del mod. */
@:keep
@:noCustomClass // FunkinShader ya declara hget/hset
class VSGlitchShader extends CustomShader {
	public var prob(get, set):Float;
	public var chroma(get, set):Float;
	public var time(get, set):Float;

	var values:Map<String, Float> = [];

	public function new() {
		super("glitch");
		prob = 0;
		chroma = 0;
		time = 0;
	}

	function get_prob():Float return read("prob");
	function set_prob(v:Float):Float return write("prob", v);
	function get_chroma():Float return read("chroma");
	function set_chroma(v:Float):Float return write("chroma", v);
	function get_time():Float return read("time");
	function set_time(v:Float):Float return write("time", v);

	function read(name:String):Float {
		var v = values == null ? null : values.get(name);
		return v == null ? 0 : v;
	}

	function write(name:String, v:Float):Float {
		if (values == null) values = [];
		values.set(name, v);
		setFloat(name, v);
		return v;
	}
}
