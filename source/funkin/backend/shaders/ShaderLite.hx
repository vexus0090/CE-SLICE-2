package funkin.backend.shaders;

/**
 * Aligera (sin cambiar el aspecto) algunos shaders conocidos que pesan mucho en celular.
 * Solo toca el codigo si encuentra EXACTAMENTE el texto esperado; si el shader es distinto, lo deja igual.
 */
class ShaderLite {
	public static var enabled:Bool = #if (mobile || android) true #else false #end;

	static function has(s:String, t:String):Bool return s.indexOf(t) >= 0;

	public static function apply(src:String):String {
		if (!enabled || src == null) return src;
		var out:String = src;
		// 0) GLSL ES estricto (Mali/Adreno): no deja mezclar float con int. Pasa en el bloom de bikini-horrors
		//    ("Type mismatch ... 'float' and 'int'") y deja la camara en negro. Aqui se vuelven compatibles sin cambiar el resultado.
		if (has(out, "#define TWO_PI (PI*2)")) out = StringTools.replace(out, "#define TWO_PI (PI*2)", "#define TWO_PI (PI*2.0)");
		if (has(out, "uniform int quality;")) out = StringTools.replace(out, " / quality", " / float(quality)");
		// 1) drop shadow del mod (mindlessNight): "AA_STAGES" sin valor hacia correr 64 vueltas por pixel para nada
		if (has(out, "float AA_STAGES;") && has(out, "MAX_AA * MAX_AA"))
			out = StringTools.replace(out, "float AA_STAGES;", "const float AA_STAGES = 0.0;");
		// 2) bloom: la mitad de muestras en el radio (se corrige el divisor para que brille igual)
		if (has(out, "for (float i=1.0/Quality; i<=1.0; i+=1.0/Quality)")
			&& has(out, "Color += flixel_texture2D( bitmap, uv+vec2(ex,why));")
			&& has(out, "Color /= (dim * Quality) * Directions - 15.0;")
			&& has(out, "vec4 Color = texture2D( bitmap, uv);")) {
			out = StringTools.replace(out, "vec4 Color = texture2D( bitmap, uv);", "vec4 Color = texture2D( bitmap, uv);\n    float cnt = 0.0;");
			out = StringTools.replace(out, "i+=1.0/Quality)", "i+=2.0/Quality)");
			out = StringTools.replace(out, "Color += flixel_texture2D( bitmap, uv+vec2(ex,why));", "Color += flixel_texture2D( bitmap, uv+vec2(ex,why)); cnt += 1.0;");
			out = StringTools.replace(out, "Color /= (dim * Quality) * Directions - 15.0;", "Color /= max(1.0, (dim * cnt) - 15.0 * cnt / (Quality * Directions));");
		}
		// 3) blur: la mitad de direcciones
		if (has(out, "for( float d=0.0; d<Pi; d+=Pi/dir)") && has(out, "Color /= quality * dir - 15.0;")) {
			out = StringTools.replace(out, "d+=Pi/dir)", "d+=2.0*Pi/dir)");
			out = StringTools.replace(out, "Color /= quality * dir - 15.0;", "Color /= quality * dir * 0.5 - 7.5;");
		}
		return out;
	}
}
