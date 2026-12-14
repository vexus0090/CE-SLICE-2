package funkin.backend.utils;

#if lime
import lime.graphics.Image;
import lime.graphics.ImageBuffer;
import lime.utils.UInt8Array;
#end

/**
 * Limita las texturas gigantes al cargarlas (mods de PC portados con imagenes de 5000-8000 px).
 *
 *  - Lado > 4096 o mas de 12 MP: se reduce por un factor entero hasta que quepa. Muchas GPUs moviles ni siquiera
 *    soportan texturas de mas de 4096 px, y una de 28 MP ocupa ~112 MB.
 *  - ASTC con bloques grandes (8x8 o mas) y alfa suave (glows, halos, luces) y mas de 1 MP: se reduce 4x. Los
 *    bloques grandes dejan "escalones" en los degradados; al reducir, el filtrado de la GPU los suaviza.
 *
 * El tamano original se recuerda (virtualSize) y Paths lo aplica al FlxGraphic: como los UV son normalizados, el
 * sprite y los atlas (XML) siguen midiendo lo mismo, solo que con muchos menos pixeles.
 */
class TextureCap {
	public static inline var MAX_SIDE:Int = 4096;
	public static inline var MAX_PIXELS:Int = 12000000;
	public static inline var SOFT_MIN_PIXELS:Int = 1000000;
	public static inline var SOFT_FACTOR:Int = 4;

	public static var enabled:Bool = true;

	static var sizes:Map<String, Array<Int>> = [];

	/** Clave estable para un asset: sin libreria, sin extension, en minusculas. */
	public static function keyOf(id:String):String {
		if (id == null) return "";
		var k = id.toLowerCase();
		var c = k.indexOf(":");
		if (c >= 0) k = k.substr(c + 1);
		var dot = k.lastIndexOf(".");
		var slash = k.lastIndexOf("/");
		if (dot > slash) k = k.substr(0, dot);
		return k;
	}

	/** [ancho, alto] originales si la textura se redujo al cargarla, o null. */
	public static function virtualSize(id:String):Array<Int> {
		return sizes.get(keyOf(id));
	}

	#if lime
	public static function process(image:Image, id:String, astcBlock:Int):Image {
		if (!enabled || image == null || image.buffer == null || image.buffer.data == null) return image;
		if (image.buffer.bitsPerPixel != 32) return image;

		var w = image.width;
		var h = image.height;
		var k = 1;
		if (w > MAX_SIDE || h > MAX_SIDE || w * h > MAX_PIXELS) {
			k = 2;
			while (Math.ceil(w / k) > MAX_SIDE || Math.ceil(h / k) > MAX_SIDE || Math.ceil(w / k) * Math.ceil(h / k) > MAX_PIXELS) k++;
		}
		if (astcBlock >= 8 && w * h >= SOFT_MIN_PIXELS && k < SOFT_FACTOR && isSoft(image)) k = SOFT_FACTOR;
		// bloques ASTC muy grandes (10x10, 12x12) dejan ruido de bloque: al reducir 2x el filtrado de la GPU lo suaviza
		if (astcBlock >= 10 && w * h >= SOFT_MIN_PIXELS && k < 2) k = 2;
		if (k <= 1) return image;

		var reduced = downscale(image, k);
		if (reduced == null) return image;
		sizes.set(keyOf(id), [w, h]);
		funkin.backend.assets.Paths.loadTrace('texture "$id" ${w}x${h} -> ${reduced.width}x${reduced.height} (x$k)');
		return reduced;
	}

	/** Muestrea la imagen: true si la mayoria de sus pixeles visibles son semitransparentes. */
	static function isSoft(image:Image):Bool {
		var data = image.buffer.data;
		var total = image.width * image.height;
		var visible = 0;
		var soft = 0;
		var i = 0;
		while (i < total) {
			var a = data[i * 4 + 3];
			if (a > 0) {
				visible++;
				if (a < 255) soft++;
			}
			i += 7;
		}
		return visible > 0 && soft / visible >= 0.4;
	}

	/** Reduce por un factor entero k promediando (el color se pondera por el alfa). */
	static function downscale(image:Image, k:Int):Image {
		var w = image.width;
		var h = image.height;
		var nw = Math.ceil(w / k);
		var nh = Math.ceil(h / k);
		var src = image.buffer.data;
		var premul = image.buffer.premultiplied;
		var dst:UInt8Array = null;
		try {
			dst = new UInt8Array(nw * nh * 4);
		} catch (e:Dynamic) {
			return null;
		}
		for (y in 0...nh) {
			var y0 = y * k;
			var y1 = y0 + k;
			if (y1 > h) y1 = h;
			for (x in 0...nw) {
				var x0 = x * k;
				var x1 = x0 + k;
				if (x1 > w) x1 = w;
				var sa = 0;
				var sr = 0;
				var sg = 0;
				var sb = 0;
				var n = 0;
				for (yy in y0...y1) {
					var p = (yy * w + x0) * 4;
					for (xx in x0...x1) {
						var a = src[p + 3];
						if (premul) {
							sr += src[p];
							sg += src[p + 1];
							sb += src[p + 2];
						} else {
							sr += src[p] * a;
							sg += src[p + 1] * a;
							sb += src[p + 2] * a;
						}
						sa += a;
						n++;
						p += 4;
					}
				}
				var o = (y * nw + x) * 4;
				dst[o + 3] = Std.int(sa / n);
				if (premul) {
					dst[o] = Std.int(sr / n);
					dst[o + 1] = Std.int(sg / n);
					dst[o + 2] = Std.int(sb / n);
				} else if (sa > 0) {
					dst[o] = Std.int(sr / sa);
					dst[o + 1] = Std.int(sg / sa);
					dst[o + 2] = Std.int(sb / sa);
				}
			}
		}
		var buffer = new ImageBuffer(dst, nw, nh);
		buffer.format = image.buffer.format;
		buffer.premultiplied = premul;
		return new Image(buffer);
	}
	#end
}
