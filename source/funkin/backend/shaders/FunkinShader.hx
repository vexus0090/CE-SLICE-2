package funkin.backend.shaders;

import haxe.io.Path;
import haxe.Exception;

import hscript.IHScriptCustomBehaviour;

import openfl.display.BitmapData;
import openfl.display.Shader;
import openfl.display.ShaderParameter;
import openfl.display.ShaderParameterType;
import openfl.display.ShaderPrecision;
import openfl.display.ShaderInput;
import openfl.display3D._internal.GLProgram;
import openfl.display3D._internal.GLShader;
import openfl.display3D.Program3D;
import openfl.utils._internal.Log;
import openfl.utils.GLSLSourceAssembler;

import flixel.addons.display.FlxRuntimeShader;
import flixel.graphics.tile.FlxGraphicsShader;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxSignal.FlxTypedSignal;
import flixel.util.FlxStringUtil;

import funkin.backend.assets.AssetsLibraryList;
import funkin.backend.assets.ModsFolderLibrary;

@:access(openfl.display3D.Context3D)
@:access(openfl.display3D.Program3D)
@:access(openfl.display.ShaderInput)
@:access(openfl.display.ShaderParameter)
class FunkinShader extends FlxRuntimeShader implements IHScriptCustomBehaviour {
	public var onGLUpdate:FlxTypedSignal<Void->Void> = new FlxTypedSignal<Void->Void>();

	public function new(?fragmentSource:String, ?vertexSource:String, ?version:String) {
		super(fragmentSource, vertexSource, version ?? (fragmentSource != null || vertexSource != null ? Flags.DEFAULT_GLSL_VERSION : null));
	}

	public static function fromFile(fragmentPath:String, ?vertexPath:String, ?version:String):FunkinShader {
		return new FunkinShader().loadShaderFile(fragmentPath, vertexPath, version);
	}

	public function loadShaderFile(fragmentPath:String, ?vertexPath:String, ?version:String):FunkinShader {
		if (vertexPath == null) {
			final idx = fragmentPath.lastIndexOf(".");
			if (idx == -1) vertexPath = fragmentPath;
			else vertexPath = fragmentPath.substr(0, idx);
		}

		var frag = FlxRuntimeShader._getPath(fragmentPath, false), vert = FlxRuntimeShader._getPath(vertexPath, true);
		if (frag == null) frag = FlxRuntimeShader._getPath(Paths.fragShader(fragmentPath), false);
		if (vert == null) vert = FlxRuntimeShader._getPath(Paths.vertShader(vertexPath), true);
		_fromFile(frag, vert, version ?? (frag != null || vert != null ? Flags.DEFAULT_GLSL_VERSION : null));

		return this;
	}

	#if REGION /* IHScriptCustomBehaviour */
	// 0 = other, 1 = ShaderParameter, 2 = ShaderInput
	#if cpp
	static final __paramTypeCache:haxe.ds.ObjectMap<Dynamic, Int> = new haxe.ds.ObjectMap();
	#else
	static final __paramTypeCache:Map<String, Int> = [];
	#end

	static function __paramTypeOf(?cls:Class<Dynamic>):Int {
		if (cls == null) return 0;

		#if !cpp
		final name = Type.getClassName(cls);
		#end

		var paramType = __paramTypeCache.get(cls);
		if (paramType == null) {
			#if cpp
			final name = Type.getClassName(cls);
			#end
			__paramTypeCache.set(#if cpp cls #else name #end,
				paramType = name.startsWith("openfl.display.ShaderParameter") ? 1 : (name.startsWith("openfl.display.ShaderInput") ? 2 : 0));
		}

		return paramType;
	}

	public function hget(name:String):Dynamic {
		if (__thisHasField(name) || __instanceHasField('get_$name')) return Reflect.getProperty(this, name);

		if (__glSourceDirty) __init();

		final field = Reflect.field(__data, name);
		if (field == null) return null;

		switch (__paramTypeOf(Type.getClass(field)))
		{
			case 1: return (field.__length > 1) ? field.value : field.value[0];
			case 2: return field.input;
			default: return field;
		}
	}

	public function hset(name:String, val:Dynamic):Dynamic {
		final setFuncName = 'set_$name';
		if (__instanceHasField(setFuncName)) {
			return Reflect.callMethod(this, Reflect.field(this, setFuncName), [val]);
		}
		else if (__thisHasField(name)) {
			Reflect.setProperty(this, name, val);
			return val;
		}

		if (__glSourceDirty) __init();

		final field = Reflect.field(__data, name);
		if (field == null) {
			Reflect.setField(__data, name, val);
			return val;
		}

		final isNotNull = val != null;

		switch (__paramTypeOf(Type.getClass(field))) {
			case 1:
				if (field.__length > 1) {
					if (isNotNull && !(val is Array)) {
						throw new ShaderTypeException(name, Type.getClass(val), Array);
						return null;
					}
					return field.value = val;
				}
				else {
					// that means we wait for a single number, instead of an array
					if (field.__isInt && isNotNull && !(val is Int)) {
						throw new ShaderTypeException(name, Type.getClass(val), 'Int');
						return null;
					} else
					if (field.__isBool && isNotNull && !(val is Bool)) {
						throw new ShaderTypeException(name, Type.getClass(val), 'Bool');
						return null;
					} else
					if (field.__isFloat && isNotNull && !(val is Float)) {
						throw new ShaderTypeException(name, Type.getClass(val), 'Float');
						return null;
					}
					return field.value = isNotNull ? [val] : null;
				}

			case 2:
				// shader input!!
				var bitmap:BitmapData;
				if (!isNotNull) bitmap = null;
				else if (val is BitmapData) bitmap = val;
				else if (val is FlxGraphic) bitmap = val.bitmap;
				else {
					throw new ShaderTypeException(name, Type.getClass(val), BitmapData);
					return null;
				}
				field.input = bitmap;
				return val;

			default:
				Reflect.setField(__data, name, val);
				return val;
		}
	}
	#end

	override function _fromFile(fragmentPath:Null<String>, vertexPath:Null<String>, version:Null<String>):Void {
		super._fromFile(fragmentPath, vertexPath, version);

		if (fragmentPath != null) {
			final library = AssetsLibraryList.getCleanLibrary(Paths.assetsTree.getAssetPathLibrary(fragmentPath));
			if (library is ModsFolderLibrary) __cacheProgramId += ", fragmentEditedTime: " + cast(library, ModsFolderLibrary).getEditedTime(fragmentPath);
		}

		if (vertexPath != null) {
			final library = AssetsLibraryList.getCleanLibrary(Paths.assetsTree.getAssetPathLibrary(vertexPath));
			if (library is ModsFolderLibrary) __cacheProgramId += ", vertexEditedTime: " + cast(library, ModsFolderLibrary).getEditedTime(vertexPath);
		}
	}

	override function __updateGL():Void {
		onGLUpdate.dispatch();
		super.__updateGL();
	}

	override function __createAssembler():Void {
		__glSourceAssembler = new FunkinShaderSourceAssembler(this);
	}

	override function __getParameterDefault(assign:Null<String>, type:ShaderParameterType, isSampler:Bool):Dynamic {
		if (isSampler && assign != null)
		{
			var p = assign.charAt(0);
			if ((p == "'" || p == '"') && assign.charAt(assign.length - 1) == p) assign = assign.substring(1, assign.length - 1);

			var path = Paths.image(assign);
			if (FlxG.assets.exists(path))
			{
				var graphic = FlxG.bitmap.add(path);
				if (graphic != null) return graphic.bitmap;
			}
		}

		return super.__getParameterDefault(assign, type, isSampler);
	}

	override function toString():String {
		return __cacheProgramId != null ? 'FunkinShader(${__cacheProgramId})' : 'FunkinShader';
	}

	#if REGION /* Backward Compatibility */
	private static var __instanceFields = Type.getInstanceFields(FunkinShader);
	private static var FRAGMENT_SHADER = 0;
	private static var VERTEX_SHADER = 1;

	// These not triggering shader resets is intended, or it'll cause lag spikes
	// It's recommended to use Flags
	public var shaderPrefix:String = Flags.FUNKIN_SHADER_CODE_PREFIX;
	public var fragmentPrefix:String = Flags.FUNKIN_SHADER_CODE_FRAGMENT_PREFIX;
	public var vertexPrefix:String = Flags.FUNKIN_SHADER_CODE_VERTEX_PREFIX;

	public var fileName(get, set):String;
	inline function get_fileName():String return _fragmentFilePath ?? _vertexFilePath ?? "FunkinShader";
	inline function set_fileName(v:String):String return _fragmentFilePath = _vertexFilePath = v;

	public var fragFileName(get, set):String;
	inline function get_fragFileName():String return _fragmentFilePath ?? "FunkinShader";
	inline function set_fragFileName(v:String):String return _fragmentFilePath = v;

	public var vertFileName(get, set):String;
	inline function get_vertFileName():String return _vertexFilePath ?? "FunkinShader";
	inline function set_vertFileName(v:String):String return _vertexFilePath = v;

	public var glslVer(get, set):String;
	inline function get_glslVer():String return glVersion;
	inline function set_glslVer(v:String):String return glVersion = v;

	public var glRawFragmentSource(get, set):String;
	inline function get_glRawFragmentSource():String return __glFragmentSourceRaw;
	inline function set_glRawFragmentSource(v:String):String return __glFragmentSourceRaw = v;

	public var glRawVertexSource(get, set):String;
	inline function get_glRawVertexSource():String return __glVertexSourceRaw;
	inline function set_glRawVertexSource(v:String):String return __glVertexSourceRaw = v;

	function thisHasField(v:String):Bool return __thisHasField(v);

	function registerParameter(name:String, type:String, isUniform:Bool) {
		__registerParameter(name, Shader.getParameterTypeFromGLSL(type, false), StringTools.startsWith(type, "sampler"), 1, null, isUniform, null);
	}
	#end

	#if REGION /* Deprecated */
	// Unused... cne-openfl uses a different system
	var __cancelNextProcessGLData:Bool = false;
	public var onProcessGLData:FlxTypedSignal<(String, String)->Void> = new FlxTypedSignal<(String, String)->Void>();
	#end
}

class FunkinShaderSourceAssembler extends FlxRuntimeShader.FlxShaderSourceAssembler {
	final funkinParent:FunkinShader;

	public function new(parent:FunkinShader) {
		super(funkinParent = parent);
	}

	override function __getIncludeSource(include:String, fromVertex:Bool):Null<String> {
		final path = Paths.getPath('shaders/' + include);
		if (Assets.exists(path)) return Assets.getText(path);

		final fallback = super.__getIncludeSource(include, fromVertex);
		if (fallback != null) return fallback;

		Logs.traceColored([
			Logs.logText('[Shader] ', RED),
			Logs.logText('Failed to import shader $include', RED),
		]);
		return null;
	}

	static function __dropBias(src:String):String {
		var out = new StringBuf();
		var pos = 0;
		var re = ~/\b(texture|texture2D|flixel_texture2D)\s*\(/;
		while (re.matchSub(src, pos)) {
			var mp = re.matchedPos();
			var start = mp.pos + mp.len; // justo despues del "("
			var depth = 1, j = start, commas = [];
			while (j < src.length && depth > 0) {
				var c = src.charCodeAt(j);
				if (c == 40) depth++;
				else if (c == 41) depth--;
				else if (c == 44 && depth == 1) commas.push(j);
				j++;
			}
			out.add(src.substr(pos, mp.pos + mp.len - pos));
			if (depth == 0 && commas.length == 2) {
				out.add(src.substr(start, commas[1] - start));
				out.add(")");
				pos = j;
			} else pos = start;
		}
		out.add(src.substr(pos));
		return out.toString();
	}

	override function __appendPrefix(source:String, versionNumber:Int, versionProfile:String, extensions:Map<String, String>, isVertex:Bool,
			precisionHint:Null<ShaderPrecision>):String
	{
		// GLSL ES no permite valor inicial en uniforms ("uniform float x = 0.0;"): se quita para que el shader compile en Android
		source = ~/(uniform\s+(?:lowp\s+|mediump\s+|highp\s+)?\w+\s+\w+(?:\[[^\]]*\])?)\s*=\s*[^;]+;/g.replace(source, "$1;");
		// GLSL ES: sin extensiones de escritorio ni enteros donde va decimal ("const float G = 1;" no compila en Android)
		source = ~/^[ \t]*#extension\s+GL_EXT_gpu_shader4[^\r\n]*/gm.replace(source, "");
		// texture(s, uv, bias) con 3 argumentos no existe con flixel_texture2D: se quita el bias (lee los parentesis uno por uno)
		source = __dropBias(source);
		source = ~/(\bfloat\s+\w+\s*=\s*)(-?\d+)(\s*[;,])/g.replace(source, "$1$2.0$3");
		if (!isVertex) {
			// registro de costo del shader (para saber cuales pesan en Android)
			try {
				var cnt = (r:EReg) -> { var n = 0, str = source; while (r.match(str)) { n++; str = r.matchedRight(); } return n; };
				var reads = cnt(~/texture(2D)?\s*\(/);
				var loops = cnt(~/\b(for|while)\s*\(/);
				var maths = cnt(~/\b(sin|cos|pow|exp|log|sqrt|atan)\s*\(/);
				Logs.trace('[ShaderCost] ${source.length} chars | lecturas de textura: $reads | bucles: $loops | mates: $maths', VERBOSE);
			} catch (e) {}
		}
		if (!isVertex) source = ShaderLite.apply(source);
		// shaders de glitch/blur que muestrean fuera de [0,1]: en Android devuelven negro (parpadeos oscuros); se fuerza repetir el borde como en PC
		if (!isVertex && source.indexOf("#pragma header") >= 0
			&& ((source.indexOf("randomRange") >= 0 && source.indexOf("insideRange") >= 0) || source.indexOf("blurWidth") >= 0
				|| source.indexOf("intensityChromatic") >= 0 || source.indexOf("NUM_SAMPLES") >= 0
				|| source.indexOf("GLITCH_RECT_ITR") >= 0 || source.indexOf("nsamples") >= 0)) {
			// el encabezado de Flixel ya esta dentro del texto: solo se tocan las lineas del shader, despues de la macro textureCam
			var hm = source.indexOf("#define textureCam(");
			var he = hm < 0 ? -1 : source.indexOf("\n", hm);
			if (he >= 0) {
				var head = source.substr(0, he + 1);
				var body = source.substr(he + 1);
				body = StringTools.replace(body, "#define texture flixel_texture2D", "#define texture __ct");
				body = StringTools.replace(body, "#define textureRESERVED flixel_texture2D", "#define textureRESERVED __ct");
				body = ~/\bflixel_texture2D\s*\(/g.replace(body, "__ct(");
				body = ~/\btexture2D\s*\(/g.replace(body, "__ct(");
				source = head + "vec4 __ct(sampler2D s, vec2 c) { return texture(s, clamp(c, 0.0, 1.0)); }\n" + body;
			}
		}
		source = funkinParent.shaderPrefix + '\n' + (isVertex ? funkinParent.vertexPrefix : funkinParent.fragmentPrefix) + '\n' + source;
		var out = super.__appendPrefix(source, versionNumber, versionProfile, extensions, isVertex, precisionHint);
		// GLSL ES: el fragment necesita precision por defecto antes de declarar openfl_FragColor (si no, en Android no compila)
		if (!isVertex) {
			var li = out.indexOf("layout(location = 0) out vec4 openfl_FragColor");
			if (li >= 0 && out.lastIndexOf("precision ", li) < 0)
				out = out.substr(0, li) + "precision highp float;\n" + out.substr(li);
		}
		return out;
	}
}

class ShaderTypeException extends Exception {
	var has:Class<Dynamic>;
	var want:Class<Dynamic>;
	var name:String;

	public function new(name:String, has:Class<Dynamic>, want:Dynamic) {
		this.has = has;
		this.want = want;
		this.name = name;
		super('ShaderTypeException - Tried to set the shader uniform "${name}" as a ${Type.getClassName(has)}, but the shader uniform is a ${Std.string(want)}.');
	}
}

#if REGION /* Backward Compatibility */
class ShaderTemplates {
	public static final vertHeader:String #if !macro = FlxGraphicsShader.classGLVertexPragmas.get("header") #end;

	public static final vertBody:String #if !macro = FlxGraphicsShader.classGLVertexPragmas.get("body") #end;

	public static final fragHeader:String #if !macro = FlxGraphicsShader.classGLFragmentPragmas.get("header") #end;

	public static final fragBody:String #if !macro = FlxGraphicsShader.classGLFragmentPragmas.get("body") #end;

	public static final vertBackCompatVarList:Array<EReg> = [
		~/attribute float alpha/,
		~/attribute vec4 colorMultiplier/,
		~/attribute vec4 colorOffset/,
		~/uniform bool hasColorTransform/
	];

	public static final vertHeaderBackCompat:String = "attribute float openfl_Alpha;
attribute vec4 openfl_ColorMultiplier;
attribute vec4 openfl_ColorOffset;
attribute vec4 openfl_Position;
attribute vec2 openfl_TextureCoord;

varying float openfl_Alphav;
varying vec4 openfl_ColorMultiplierv;
varying vec4 openfl_ColorOffsetv;
varying vec2 openfl_TextureCoordv;

uniform mat4 openfl_Matrix;
uniform bool openfl_HasColorTransform;
uniform vec2 openfl_TextureSize;";

	public static final vertBodyBackCompat:String = "openfl_Alphav = openfl_Alpha;
openfl_TextureCoordv = openfl_TextureCoord;

if(openfl_HasColorTransform) {
	openfl_ColorMultiplierv = openfl_ColorMultiplier;
	openfl_ColorOffsetv = openfl_ColorOffset / 255.0;
}

gl_Position = openfl_Matrix * openfl_Position;";
}
#end