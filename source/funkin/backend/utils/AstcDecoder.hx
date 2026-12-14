package funkin.backend.utils;

import haxe.io.Bytes;

/**
 * Decodificador software de texturas ASTC (LDR, 2D, bloques de 4x4 hasta 12x12).
 * Lee archivos `.astc` (cabecera de 16 bytes) y devuelve pixeles RGBA de 8 bits.
 * Los bloques HDR o invalidos se pintan en magenta.
 */
class AstcDecoder {
	public static inline var MAGIC:Int = 0x5CA1AB13;
	public static inline var MAX_SIDE:Int = 8192;

	/** Ancho de bloque del ultimo ASTC decodificado (lo usa TextureCap para detectar compresion agresiva). */
	public static var lastBlock:Int = 0;

	static final WEIGHT_A:Array<Int> = [0, 0, 0, 3, 0, 5, 3, 0, 0, 0, 5, 3, 0, 5, 3, 0];
	static final WEIGHT_B:Array<Int> = [0, 0, 1, 0, 2, 0, 1, 3, 0, 0, 1, 2, 4, 2, 3, 5];
	static final CEM_A:Array<Int> = [0, 3, 5, 0, 3, 5, 0, 3, 5, 0, 3, 5, 0, 3, 5, 0, 3, 0, 0];
	static final CEM_B:Array<Int> = [8, 6, 5, 7, 5, 4, 6, 4, 3, 5, 3, 2, 4, 2, 1, 3, 1, 2, 1];

	static inline var MAGENTA:Int = 0xFFFF00FF; // 0xAABBGGRR escrito como R=255,G=0,B=255,A=255

	// ---------- estado del bloque que se esta decodificando ----------
	var buf:Bytes;
	var off:Int;
	var bw:Int;
	var bh:Int;

	var width:Int; // rejilla de pesos
	var height:Int;
	var partNum:Int;
	var dualPlane:Bool;
	var planeSel:Int;
	var weightRange:Int;
	var weightNum:Int;
	var cem:Array<Int> = [0, 0, 0, 0];
	var cemRange:Int;
	var endpointNum:Int;
	var endpoints:Array<Array<Int>> = [for (_ in 0...4) [for (_ in 0...8) 0]];
	var weights:Array<Int> = [for (_ in 0...288) 0]; // [texel*2 + plano]
	var partition:Array<Int> = [for (_ in 0...144) 0];
	var seqBits:Array<Int> = [for (_ in 0...128) 0];
	var seqNon:Array<Int> = [for (_ in 0...128) 0];
	var ev:Array<Int> = [for (_ in 0...32) 0];
	var wv:Array<Int> = [for (_ in 0...128) 0];

	public function new() {}

	// ---------- API ----------
	public static function isAstc(b:Bytes):Bool {
		if (b == null || b.length < 16) return false;
		return b.get(0) == 0x13 && b.get(1) == 0xAB && b.get(2) == 0xA1 && b.get(3) == 0x5C;
	}

	/** Devuelve {width, height, rgba} o null si el archivo no es un ASTC 2D valido. */
	public static function decode(file:Bytes):{width:Int, height:Int, rgba:Bytes} {
		if (!isAstc(file)) return null;
		var bx = file.get(4);
		var by = file.get(5);
		var bz = file.get(6);
		var w = file.get(7) | (file.get(8) << 8) | (file.get(9) << 16);
		var h = file.get(10) | (file.get(11) << 8) | (file.get(12) << 16);
		var d = file.get(13) | (file.get(14) << 8) | (file.get(15) << 16);
		if (bz != 1 || d != 1 || bx < 4 || bx > 12 || by < 4 || by > 12) return null;
		if (w <= 0 || h <= 0 || w > MAX_SIDE || h > MAX_SIDE) return null;
		var nbx = Std.int((w + bx - 1) / bx);
		var nby = Std.int((h + by - 1) / by);
		if (file.length < 16 + nbx * nby * 16) return null;

		lastBlock = bx;
		var out = Bytes.alloc(w * h * 4);
		var dec = new AstcDecoder();
		dec.buf = file;
		dec.bw = bx;
		dec.bh = by;
		var px:Array<Int> = [for (_ in 0...(bx * by)) 0];
		for (j in 0...nby) {
			for (i in 0...nbx) {
				dec.off = 16 + (j * nbx + i) * 16;
				dec.decodeBlock(px);
				var x0 = i * bx;
				var y0 = j * by;
				for (y in 0...by) {
					var yy = y0 + y;
					if (yy >= h) break;
					for (x in 0...bx) {
						var xx = x0 + x;
						if (xx >= w) break;
						var c = px[y * bx + x];
						var p = (yy * w + xx) * 4;
						out.set(p, c & 0xFF);
						out.set(p + 1, (c >> 8) & 0xFF);
						out.set(p + 2, (c >> 16) & 0xFF);
						out.set(p + 3, (c >>> 24) & 0xFF);
					}
				}
			}
		}
		if (deblockEnabled && bx >= 10 && by >= 10 && w >= 3 * bx && h >= 3 * by && w * h <= 40000000) deblock(out, w, h, bx, by);
		return {width: w, height: h, rgba: out};
	}

	/** Activa el filtro que suaviza los bordes de bloque de las texturas ASTC de bloque grande (8x8 o mas). */
	public static var deblockEnabled:Bool = true;
	static inline var DEBLOCK_T:Int = 44;

	/**
	 * Quita el "efecto cuadricula" de los bloques grandes: suaviza 2 pixeles a cada lado de cada borde
	 * de bloque, pero solo si el salto de color es pequeno (asi no se borran los bordes reales del dibujo).
	 */
	static function deblock(px:Bytes, w:Int, h:Int, bx:Int, by:Int):Void {
		// bordes verticales (entre columnas)
		var x = bx;
		while (x < w) {
			if (x >= 3 && x + 2 < w) {
				for (y in 0...h) {
					var row = y * w * 4;
					var a = row + (x - 1) * 4;
					var b = row + x * 4;
					var diff = 0;
					for (c in 0...4) {
						var d = px.get(a + c) - px.get(b + c);
						if (d < 0) d = -d;
						if (d > diff) diff = d;
					}
					if (diff > DEBLOCK_T) continue;
					for (c in 0...4) {
						var p0 = px.get(row + (x - 3) * 4 + c);
						var p1 = px.get(row + (x - 2) * 4 + c);
						var p2 = px.get(a + c);
						var p3 = px.get(b + c);
						var p4 = px.get(row + (x + 1) * 4 + c);
						var p5 = px.get(row + (x + 2) * 4 + c);
						px.set(row + (x - 2) * 4 + c, (p0 + 2 * p1 + p2 + 2) >> 2);
						px.set(a + c, (p1 + 2 * p2 + p3 + 2) >> 2);
						px.set(b + c, (p2 + 2 * p3 + p4 + 2) >> 2);
						px.set(row + (x + 1) * 4 + c, (p3 + 2 * p4 + p5 + 2) >> 2);
					}
				}
			}
			x += bx;
		}
		// bordes horizontales (entre filas)
		var y = by;
		var stride = w * 4;
		while (y < h) {
			if (y >= 3 && y + 2 < h) {
				for (xx in 0...w) {
					var col = xx * 4;
					var a = (y - 1) * stride + col;
					var b = y * stride + col;
					var diff = 0;
					for (c in 0...4) {
						var d = px.get(a + c) - px.get(b + c);
						if (d < 0) d = -d;
						if (d > diff) diff = d;
					}
					if (diff > DEBLOCK_T) continue;
					for (c in 0...4) {
						var p0 = px.get((y - 3) * stride + col + c);
						var p1 = px.get((y - 2) * stride + col + c);
						var p2 = px.get(a + c);
						var p3 = px.get(b + c);
						var p4 = px.get((y + 1) * stride + col + c);
						var p5 = px.get((y + 2) * stride + col + c);
						px.set((y - 2) * stride + col + c, (p0 + 2 * p1 + p2 + 2) >> 2);
						px.set(a + c, (p1 + 2 * p2 + p3 + 2) >> 2);
						px.set(b + c, (p2 + 2 * p3 + p4 + 2) >> 2);
						px.set((y + 1) * stride + col + c, (p3 + 2 * p4 + p5 + 2) >> 2);
					}
				}
			}
			y += by;
		}
	}

	#if lime
	public static function toImage(file:Bytes):lime.graphics.Image {
		var r = decode(file);
		if (r == null) return null;
		// Pixeles totalmente transparentes: el encoder deja basura en el RGB y, con la
		// mezcla premultiplicada de OpenFL, ese color se SUMA y se ven rayas de colores.
		var rgba = r.rgba;
		var n = r.width * r.height;
		for (i in 0...n) {
			var o = i << 2;
			if (rgba.get(o + 3) == 0) {
				rgba.set(o, 0);
				rgba.set(o + 1, 0);
				rgba.set(o + 2, 0);
			}
		}
		var buffer = new lime.graphics.ImageBuffer(lime.utils.UInt8Array.fromBytes(rgba), r.width, r.height);
		buffer.premultiplied = false;
		return new lime.graphics.Image(buffer);
	}
	#end

	/** Para pruebas: true si el ultimo bloque se pinto como error. */
	public var lastError:Bool = false;

	// ---------- lectura de bits ----------
	inline function bit(i:Int):Int
		return (buf.get(off + (i >> 3)) >> (i & 7)) & 1;

	function bits(pos:Int, len:Int):Int {
		var r = 0;
		for (k in 0...len) r |= bit(pos + k) << k;
		return r;
	}

	inline function rbit(i:Int, reverse:Bool):Int
		return reverse ? bit(127 - i) : bit(i);

	function rbits(pos:Int, len:Int, reverse:Bool):Int {
		var r = 0;
		for (k in 0...len) r |= rbit(pos + k, reverse) << k;
		return r;
	}

	// ---------- Integer Sequence Encoding ----------
	// Lee `count` valores. a = 0 (solo bits), 3 (trits) o 5 (quints); b = bits bajos por valor.
	// Resultado: seqBits (bits bajos) y seqNon (valor del trit/quint).
	function decodeIntSeq(start:Int, a:Int, b:Int, count:Int, reverse:Bool):Void {
		if (count <= 0) return;
		var pos = start;
		var n = 0;
		if (a == 3) {
			var tcount = [2, 2, 1, 2, 1];
			var toff = [0, 2, 4, 5, 7];
			while (n < count) {
				var t = 0;
				var j = 0;
				var base = n;
				while (j < 5 && n < count) {
					seqBits[n] = rbits(pos, b, reverse);
					pos += b;
					t |= rbits(pos, tcount[j], reverse) << toff[j];
					pos += tcount[j];
					n++;
					j++;
				}
				var tr = decodeTrits(t);
				for (k in 0...j) seqNon[base + k] = tr[k];
			}
		} else if (a == 5) {
			var qcount = [3, 2, 2];
			var qoff = [0, 3, 5];
			while (n < count) {
				var q = 0;
				var j = 0;
				var base = n;
				while (j < 3 && n < count) {
					seqBits[n] = rbits(pos, b, reverse);
					pos += b;
					q |= rbits(pos, qcount[j], reverse) << qoff[j];
					pos += qcount[j];
					n++;
					j++;
				}
				var qu = decodeQuints(q);
				for (k in 0...j) seqNon[base + k] = qu[k];
			}
		} else {
			while (n < count) {
				seqBits[n] = rbits(pos, b, reverse);
				seqNon[n] = 0;
				pos += b;
				n++;
			}
		}
	}

	static function decodeTrits(T:Int):Array<Int> {
		var c:Int;
		var t4:Int;
		var t3:Int;
		if (((T >> 2) & 7) == 7) {
			c = (((T >> 5) & 7) << 2) | (T & 3);
			t4 = 2;
			t3 = 2;
		} else {
			c = T & 0x1F;
			if (((T >> 5) & 3) == 3) {
				t4 = 2;
				t3 = (T >> 7) & 1;
			} else {
				t4 = (T >> 7) & 1;
				t3 = (T >> 5) & 3;
			}
		}
		var t2:Int;
		var t1:Int;
		var t0:Int;
		if ((c & 3) == 3) {
			t2 = 2;
			t1 = (c >> 4) & 1;
			var c3 = (c >> 3) & 1;
			var c2 = (c >> 2) & 1;
			t0 = (c3 << 1) | (c2 & (c3 ^ 1));
		} else if (((c >> 2) & 3) == 3) {
			t2 = 2;
			t1 = 2;
			t0 = c & 3;
		} else {
			t2 = (c >> 4) & 1;
			t1 = (c >> 2) & 3;
			var c1 = (c >> 1) & 1;
			var c0 = c & 1;
			t0 = (c1 << 1) | (c0 & (c1 ^ 1));
		}
		return [t0, t1, t2, t3, t4];
	}

	static function decodeQuints(Q:Int):Array<Int> {
		var q0:Int;
		var q1:Int;
		var q2:Int;
		if (((Q >> 1) & 3) == 3 && ((Q >> 5) & 3) == 0) {
			q0 = 4;
			q1 = 4;
			var q0b = Q & 1;
			var q3 = (Q >> 3) & 1;
			var q4 = (Q >> 4) & 1;
			q2 = (q0b << 2) | ((q4 & (q0b ^ 1)) << 1) | (q3 & (q0b ^ 1));
		} else {
			var c:Int;
			if (((Q >> 1) & 3) == 3) {
				q2 = 4;
				c = (((Q >> 3) & 3) << 3) | (((~(Q >> 5)) & 3) << 1) | (Q & 1);
			} else {
				q2 = (Q >> 5) & 3;
				c = Q & 0x1F;
			}
			if ((c & 7) == 5) {
				q1 = 4;
				q0 = (c >> 3) & 3;
			} else {
				q1 = (c >> 3) & 3;
				q0 = c & 7;
			}
		}
		return [q0, q1, q2];
	}

	// ---------- bloque ----------
	static inline function clamp(n:Int):Int
		return n < 0 ? 0 : (n > 255 ? 255 : n);

	static inline function color(r:Int, g:Int, b:Int, a:Int):Int
		return (a << 24) | (b << 16) | (g << 8) | r;

	function fill(px:Array<Int>, c:Int):Void {
		for (i in 0...(bw * bh)) px[i] = c;
	}

	function decodeBlock(px:Array<Int>):Void {
		lastError = false;
		var b0 = buf.get(off);
		var b1 = buf.get(off + 1);
		if (b0 == 0xFC && (b1 & 1) == 1) {
			// void-extent
			if ((b1 & 2) != 0) {
				lastError = true;
				fill(px, MAGENTA);
			} else {
				fill(px, color(buf.get(off + 9), buf.get(off + 11), buf.get(off + 13), buf.get(off + 15)));
			}
			return;
		}
		if (((b0 & 0xC3) == 0xC0 && (b1 & 1) == 1) || (b0 & 0xF) == 0) {
			lastError = true;
			fill(px, MAGENTA);
			return;
		}
		if (!decodeParams() || !decodeEndpoints()) {
			lastError = true;
			fill(px, MAGENTA);
			return;
		}
		decodeWeights();
		if (partNum > 1) selectPartition();
		applyColor(px);
	}

	function decodeParams():Bool {
		var b0 = buf.get(off);
		var b1 = buf.get(off + 1);
		var w16 = b0 | (b1 << 8);
		dualPlane = (b1 & 4) != 0;
		weightRange = ((b0 >> 4) & 1) | ((b1 << 2) & 8);

		if ((b0 & 3) != 0) {
			weightRange |= (b0 << 1) & 6;
			switch (b0 & 0xC) {
				case 0:
					width = ((w16 >> 7) & 3) + 4;
					height = ((b0 >> 5) & 3) + 2;
				case 4:
					width = ((w16 >> 7) & 3) + 8;
					height = ((b0 >> 5) & 3) + 2;
				case 8:
					width = ((b0 >> 5) & 3) + 2;
					height = ((w16 >> 7) & 3) + 8;
				default:
					if ((b1 & 1) != 0) {
						width = ((b0 >> 7) & 1) + 2;
						height = ((b0 >> 5) & 3) + 2;
					} else {
						width = ((b0 >> 5) & 3) + 2;
						height = ((b0 >> 7) & 1) + 6;
					}
			}
		} else {
			weightRange |= (b0 >> 1) & 6;
			switch (w16 & 0x180) {
				case 0:
					width = 12;
					height = ((b0 >> 5) & 3) + 2;
				case 0x80:
					width = ((b0 >> 5) & 3) + 2;
					height = 12;
				case 0x100:
					width = ((b0 >> 5) & 3) + 6;
					height = ((b1 >> 1) & 3) + 6;
					dualPlane = false;
					weightRange &= 7;
				default:
					width = (b0 & 0x20) != 0 ? 10 : 6;
					height = (b0 & 0x20) != 0 ? 6 : 10;
			}
		}

		partNum = ((b1 >> 3) & 3) + 1;
		if (dualPlane && partNum == 4) return false;
		if (width > bw || height > bh) return false;

		weightNum = width * height;
		if (dualPlane) weightNum *= 2;
		if (weightNum > 64) return false;

		var wa = WEIGHT_A[weightRange];
		var wb = WEIGHT_B[weightRange];
		if (wa == 0 && wb == 0) return false;
		var weightBits:Int;
		if (wa == 3) weightBits = weightNum * wb + Std.int((weightNum * 8 + 4) / 5);
		else if (wa == 5) weightBits = weightNum * wb + Std.int((weightNum * 7 + 2) / 3);
		else weightBits = weightNum * wb;
		if (weightBits < 24 || weightBits > 96) return false;

		var configBits:Int;
		var cemBase = 0;
		if (partNum == 1) {
			cem[0] = bits(13, 4);
			configBits = 17;
		} else {
			cemBase = bits(23, 2);
			if (cemBase == 0) {
				var c = bits(25, 4);
				for (i in 0...partNum) cem[i] = c;
				configBits = 29;
			} else {
				for (i in 0...partNum) cem[i] = (bit(25 + i) + cemBase - 1) << 2;
				switch (partNum) {
					case 2:
						cem[0] |= bits(25 + 2, 2);
						cem[1] |= bits(126 - weightBits, 2);
					case 3:
						cem[0] |= bit(25 + 3);
						cem[0] |= bits(122 - weightBits, 2) & 2;
						cem[1] |= bits(124 - weightBits, 2);
						cem[2] |= bits(126 - weightBits, 2);
					default:
						for (i in 0...4) cem[i] |= bits(120 + i * 2 - weightBits, 2);
				}
				configBits = 25 + partNum * 3;
			}
		}

		if (dualPlane) {
			configBits += 2;
			planeSel = bits(cemBase != 0 ? 130 - weightBits - partNum * 3 : 126 - weightBits, 2);
		}

		var remain = 128 - configBits - weightBits;
		endpointNum = 0;
		for (i in 0...partNum) {
			if (isHdrCem(cem[i])) return false;
			endpointNum += ((cem[i] >> 1) & 6) + 2;
		}
		if (endpointNum > 18 + 14) return false;

		cemRange = -1;
		for (i in 0...CEM_A.length) {
			var ca = CEM_A[i];
			var cb = CEM_B[i];
			var eb:Int;
			if (ca == 3) eb = endpointNum * cb + Std.int((endpointNum * 8 + 4) / 5);
			else if (ca == 5) eb = endpointNum * cb + Std.int((endpointNum * 7 + 2) / 3);
			else eb = endpointNum * cb;
			if (eb <= remain) {
				cemRange = i;
				break;
			}
		}
		return cemRange >= 0;
	}

	static inline function isHdrCem(c:Int):Bool
		return c == 2 || c == 3 || c == 7 || c == 11 || c == 14 || c == 15;

	static function bitTransferSigned(v:Array<Int>, ia:Int, ib:Int):Void {
		// (a, b) = (v[ia], v[ib]) -> el original recibe (&b, &a)
		var a = v[ia];
		var b = v[ib];
		b = (b >> 1) | (a & 0x80);
		a = (a >> 1) & 0x3F;
		if ((a & 0x20) != 0) a -= 0x40;
		v[ia] = a;
		v[ib] = b;
	}

	function setEp(e:Array<Int>, r1:Int, g1:Int, b1:Int, a1:Int, r2:Int, g2:Int, b2:Int, a2:Int):Void {
		e[0] = r1; e[1] = g1; e[2] = b1; e[3] = a1; e[4] = r2; e[5] = g2; e[6] = b2; e[7] = a2;
	}

	function setEpClamp(e:Array<Int>, r1:Int, g1:Int, b1:Int, a1:Int, r2:Int, g2:Int, b2:Int, a2:Int):Void {
		setEp(e, clamp(r1), clamp(g1), clamp(b1), clamp(a1), clamp(r2), clamp(g2), clamp(b2), clamp(a2));
	}

	function setEpBlue(e:Array<Int>, r1:Int, g1:Int, b1:Int, a1:Int, r2:Int, g2:Int, b2:Int, a2:Int):Void {
		setEp(e, (r1 + b1) >> 1, (g1 + b1) >> 1, b1, a1, (r2 + b2) >> 1, (g2 + b2) >> 1, b2, a2);
	}

	function setEpBlueClamp(e:Array<Int>, r1:Int, g1:Int, b1:Int, a1:Int, r2:Int, g2:Int, b2:Int, a2:Int):Void {
		setEp(e, clamp((r1 + b1) >> 1), clamp((g1 + b1) >> 1), clamp(b1), clamp(a1), clamp((r2 + b2) >> 1), clamp((g2 + b2) >> 1), clamp(b2), clamp(a2));
	}

	function decodeEndpoints():Bool {
		var trC = [0, 204, 93, 44, 22, 11, 5];
		var quC = [0, 113, 54, 26, 13, 6];
		var ca = CEM_A[cemRange];
		var cb = CEM_B[cemRange];
		decodeIntSeq(partNum == 1 ? 17 : 29, ca, cb, endpointNum, false);

		if (ca == 3) {
			var c = trC[cb];
			for (i in 0...endpointNum) {
				var a = (seqBits[i] & 1) * 0x1FF;
				var x = seqBits[i] >> 1;
				var b = 0;
				switch (cb) {
					case 1: b = 0;
					case 2: b = 0x116 * x; // 0b100010110
					case 3: b = (x << 7) | (x << 2) | x;
					case 4: b = (x << 6) | x;
					case 5: b = (x << 5) | (x >> 2);
					case 6: b = (x << 4) | (x >> 4);
				}
				ev[i] = (a & 0x80) | (((seqNon[i] * c + b) ^ a) >> 2);
			}
		} else if (ca == 5) {
			var c = quC[cb];
			for (i in 0...endpointNum) {
				var a = (seqBits[i] & 1) * 0x1FF;
				var x = seqBits[i] >> 1;
				var b = 0;
				switch (cb) {
					case 1: b = 0;
					case 2: b = 0x10C * x; // 0b100001100
					case 3: b = (x << 7) | (x << 1) | (x >> 1);
					case 4: b = (x << 6) | (x >> 1);
					case 5: b = (x << 5) | (x >> 3);
				}
				ev[i] = (a & 0x80) | (((seqNon[i] * c + b) ^ a) >> 2);
			}
		} else {
			for (i in 0...endpointNum) {
				var v = seqBits[i];
				ev[i] = switch (cb) {
					case 1: v * 0xFF;
					case 2: v * 0x55;
					case 3: (v << 5) | (v << 2) | (v >> 1);
					case 4: (v << 4) | v;
					case 5: (v << 3) | (v >> 2);
					case 6: (v << 2) | (v >> 4);
					case 7: (v << 1) | (v >> 6);
					default: v;
				}
			}
		}

		var vi = 0;
		for (p in 0...partNum) {
			var e = endpoints[p];
			// copia local de los valores de esta particion
			var v = [for (k in 0...8) (vi + k < 32) ? ev[vi + k] : 0];
			switch (cem[p]) {
				case 0:
					setEp(e, v[0], v[0], v[0], 255, v[1], v[1], v[1], 255);
				case 1:
					var l0 = (v[0] >> 2) | (v[1] & 0xC0);
					var l1 = clamp(l0 + (v[1] & 0x3F));
					setEp(e, l0, l0, l0, 255, l1, l1, l1, 255);
				case 4:
					setEp(e, v[0], v[0], v[0], v[2], v[1], v[1], v[1], v[3]);
				case 5:
					bitTransferSigned(v, 1, 0);
					bitTransferSigned(v, 3, 2);
					v[1] += v[0];
					setEpClamp(e, v[0], v[0], v[0], v[2], v[1], v[1], v[1], v[2] + v[3]);
				case 6:
					setEp(e, (v[0] * v[3]) >> 8, (v[1] * v[3]) >> 8, (v[2] * v[3]) >> 8, 255, v[0], v[1], v[2], 255);
				case 8:
					if (v[0] + v[2] + v[4] <= v[1] + v[3] + v[5]) setEp(e, v[0], v[2], v[4], 255, v[1], v[3], v[5], 255);
					else setEpBlue(e, v[1], v[3], v[5], 255, v[0], v[2], v[4], 255);
				case 9:
					bitTransferSigned(v, 1, 0);
					bitTransferSigned(v, 3, 2);
					bitTransferSigned(v, 5, 4);
					if (v[1] + v[3] + v[5] >= 0) setEpClamp(e, v[0], v[2], v[4], 255, v[0] + v[1], v[2] + v[3], v[4] + v[5], 255);
					else setEpBlueClamp(e, v[0] + v[1], v[2] + v[3], v[4] + v[5], 255, v[0], v[2], v[4], 255);
				case 10:
					setEp(e, (v[0] * v[3]) >> 8, (v[1] * v[3]) >> 8, (v[2] * v[3]) >> 8, v[4], v[0], v[1], v[2], v[5]);
				case 12:
					if (v[0] + v[2] + v[4] <= v[1] + v[3] + v[5]) setEp(e, v[0], v[2], v[4], v[6], v[1], v[3], v[5], v[7]);
					else setEpBlue(e, v[1], v[3], v[5], v[7], v[0], v[2], v[4], v[6]);
				case 13:
					bitTransferSigned(v, 1, 0);
					bitTransferSigned(v, 3, 2);
					bitTransferSigned(v, 5, 4);
					bitTransferSigned(v, 7, 6);
					if (v[1] + v[3] + v[5] >= 0) setEpClamp(e, v[0], v[2], v[4], v[6], v[0] + v[1], v[2] + v[3], v[4] + v[5], v[6] + v[7]);
					else setEpBlueClamp(e, v[0] + v[1], v[2] + v[3], v[4] + v[5], v[6] + v[7], v[0], v[2], v[4], v[6]);
				default:
					return false;
			}
			vi += ((cem[p] >> 2) + 1) * 2;
		}
		return true;
	}

	function decodeWeights():Void {
		var wa = WEIGHT_A[weightRange];
		var wb = WEIGHT_B[weightRange];
		decodeIntSeq(0, wa, wb, weightNum, true);
		for (i in 0...weightNum) {
			var bv = seqBits[i];
			var nb = seqNon[i];
			var w:Int;
			if (wa == 0) {
				w = switch (wb) {
					case 1: bv != 0 ? 63 : 0;
					case 2: (bv << 4) | (bv << 2) | bv;
					case 3: (bv << 3) | bv;
					case 4: (bv << 2) | (bv >> 2);
					default: (bv << 1) | (bv >> 4);
				}
				if (w > 32) w++;
			} else if (wb == 0) {
				w = nb * (wa == 3 ? 32 : 16);
				// sin bits bajos: no hay paso de mezcla
			} else {
				if (wa == 3) {
					switch (wb) {
						case 1: w = nb * 50;
						case 2:
							w = nb * 23;
							if ((bv & 2) != 0) w += 0x45; // 0b1000101
						default:
							w = nb * 11 + (((bv << 4) | (bv >> 1)) & 0x63); // 0b1100011
					}
				} else {
					switch (wb) {
						case 1: w = nb * 28;
						default:
							w = nb * 13;
							if ((bv & 2) != 0) w += 0x42; // 0b1000010
					}
				}
				var a = (bv & 1) * 0x7F;
				w = (a & 0x20) | ((w ^ a) >> 2);
				if (w > 32) w++;
			}
			wv[i] = w;
		}

		var ds = Std.int((1024 + Std.int(bw / 2)) / (bw - 1));
		var dt = Std.int((1024 + Std.int(bh / 2)) / (bh - 1));
		var pn = dualPlane ? 2 : 1;
		var i = 0;
		for (t in 0...bh) {
			for (s in 0...bw) {
				var gs = (ds * s * (width - 1) + 32) >> 6;
				var gt = (dt * t * (height - 1) + 32) >> 6;
				var fs = gs & 0xF;
				var ft = gt & 0xF;
				var v = (gs >> 4) + (gt >> 4) * width;
				var w11 = (fs * ft + 8) >> 4;
				var w10 = ft - w11;
				var w01 = fs - w11;
				var w00 = 16 - fs - ft + w11;
				for (p in 0...pn) {
					var p00 = wAt(v * pn + p);
					var p01 = wAt((v + 1) * pn + p);
					var p10 = wAt((v + width) * pn + p);
					var p11 = wAt((v + width + 1) * pn + p);
					weights[i * 2 + p] = (p00 * w00 + p01 * w01 + p10 * w10 + p11 * w11 + 8) >> 4;
				}
				i++;
			}
		}
	}

	inline function wAt(i:Int):Int
		return i < weightNum ? wv[i] : 0;

	function selectPartition():Void {
		var small = bw * bh < 31;
		var seed = bits(13, 10) | ((partNum - 1) << 10);
		var rnum = seed;
		rnum ^= rnum >>> 15;
		rnum -= rnum << 17;
		rnum += rnum << 7;
		rnum += rnum << 4;
		rnum ^= rnum >>> 5;
		rnum += rnum << 16;
		rnum ^= rnum >>> 7;
		rnum ^= rnum >>> 3;
		rnum ^= rnum << 6;
		rnum ^= rnum >>> 17;

		var seeds = [for (i in 0...8) 0];
		for (i in 0...8) {
			var s = (rnum >>> (i * 4)) & 0xF;
			seeds[i] = s * s;
		}
		var sh0 = (seed & 2) != 0 ? 4 : 5;
		var sh1 = partNum == 3 ? 6 : 5;
		if ((seed & 1) != 0) {
			for (i in 0...8) seeds[i] >>= (i % 2 == 0 ? sh0 : sh1);
		} else {
			for (i in 0...8) seeds[i] >>= (i % 2 == 0 ? sh1 : sh0);
		}

		var i = 0;
		for (t in 0...bh) {
			for (s in 0...bw) {
				var x = small ? s << 1 : s;
				var y = small ? t << 1 : t;
				var a = (seeds[0] * x + seeds[1] * y + (rnum >>> 14)) & 0x3F;
				var b = (seeds[2] * x + seeds[3] * y + (rnum >>> 10)) & 0x3F;
				var c = partNum < 3 ? 0 : (seeds[4] * x + seeds[5] * y + (rnum >>> 6)) & 0x3F;
				var d = partNum < 4 ? 0 : (seeds[6] * x + seeds[7] * y + (rnum >>> 2)) & 0x3F;
				partition[i] = (a >= b && a >= c && a >= d) ? 0 : ((b >= c && b >= d) ? 1 : ((c >= d) ? 2 : 3));
				i++;
			}
		}
	}

	/** Misma formula que astcenc (verificada bit a bit contra su decodificador de referencia). */
	static inline function selectColor(v0:Int, v1:Int, weight:Int):Int
		return (((((v0 << 8) | v0) * (64 - weight) + ((v1 << 8) | v1) * weight + 32) >> 6) >> 8) & 0xFF;

	function applyColor(px:Array<Int>):Void {
		var ps0 = 0;
		var ps1 = 0;
		var ps2 = 0;
		var ps3 = 0;
		if (dualPlane) {
			switch (planeSel) {
				case 0: ps0 = 1;
				case 1: ps1 = 1;
				case 2: ps2 = 1;
				default: ps3 = 1;
			}
		}
		for (i in 0...(bw * bh)) {
			var p = partNum > 1 ? partition[i] : 0;
			var e = endpoints[p];
			var r = selectColor(e[0], e[4], weights[i * 2 + ps0]);
			var g = selectColor(e[1], e[5], weights[i * 2 + ps1]);
			var b = selectColor(e[2], e[6], weights[i * 2 + ps2]);
			var a = selectColor(e[3], e[7], weights[i * 2 + ps3]);
			px[i] = color(r, g, b, a);
		}
	}
}
