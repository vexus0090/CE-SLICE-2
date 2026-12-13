#!/usr/bin/env python3
"""
Convierte PNG a .astc eligiendo el tamano de bloque segun el contenido de cada imagen.

  python3 tools/astc_convert.py <carpeta_entrada> <carpeta_salida> [--keep-png-if-smaller]

Requiere:  pip install astc-encoder-py pillow numpy

Reglas (se pueden ajustar abajo):
  - Alfa suave (glows, halos, vinetas, sombras)  -> 4x4, calidad THOROUGH (sin escalones)
  - Sprites con alfa normal (personajes, props)  -> 6x6, calidad MEDIUM
  - Opaco y pequeno                              -> 6x6
  - Opaco y grande (fondos)                      -> 8x8
  - Con --keep-png-if-smaller, si el PNG pesa menos que el .astc se deja el PNG.
Imagenes gigantes y suaves (glows, luces, blur): si bajar su resolucion no se nota (test de suavidad),
se reducen 2x/3x/4x y se escribe un archivo <nombre>.size con el tamano de referencia. El motor lee ese
archivo y dibuja la textura con su tamano original, asi que no hay que tocar atlas ni scripts, pero la
memoria de GPU y el tiempo de carga bajan 4x-16x.
Todo lo que no sea PNG/WEBP (xml, json, ogg, ...) se copia igual.
"""
import argparse, os, re, shutil, struct, sys
import numpy as np
from PIL import Image
import astc_encoder as A

SOFT_RATIO_GLOW = 0.35   # fraccion de pixeles visibles que son semitransparentes para considerarlo glow
MIN_SIDE_BIG = 512       # lado minimo para tratar una imagen opaca como fondo grande


SMOOTH_MIN_PIXELS = 1_500_000   # solo se intenta reducir imagenes de mas de ~1.5 MP
SMOOTH_P99 = 3.0                # error p99 permitido (0-255) al reducir y volver a subir
SMOOTH_MAX = 8.0                # error maximo permitido
MAX_TOTAL_REDUCTION = 4.0       # reduccion total maxima respecto al tamano de referencia del atlas (evita sangrado entre frames)


def reference_size(src_png, img_size):
    """Tamano 'de referencia' del atlas: el que usan las coordenadas del XML junto a la imagen."""
    xml = os.path.splitext(src_png)[0] + ".xml"
    if not os.path.isfile(xml):
        return img_size
    txt = open(xml, encoding="utf-8", errors="ignore").read()
    m = re.search(r'<TextureAtlas[^>]*\swidth="(\d+)"[^>]*\sheight="(\d+)"', txt)
    if m:
        return int(m.group(1)), int(m.group(2))
    ext_w = ext_h = 0
    for sm in re.finditer(r'<SubTexture[^>]*>', txt):
        t = sm.group(0)
        g = lambda k: float(re.search(r'\b' + k + r'="(-?[\d.]+)"', t).group(1)) if re.search(r'\b' + k + r'="(-?[\d.]+)"', t) else None
        x, y, w, h = g("x"), g("y"), g("width"), g("height")
        if None in (x, y, w, h):
            continue
        ext_w = max(ext_w, x + w); ext_h = max(ext_h, y + h)
    if ext_w and ext_h and ext_w <= img_size[0] * 1.001 and ext_h <= img_size[1] * 1.001:
        return img_size
    return img_size


def smooth_factor(img, ref_scale):
    """Mayor k en (6,4,3,2) tal que reducir k veces y volver a subir no cambia la imagen apreciablemente."""
    w, h = img.size
    if w * h < SMOOTH_MIN_PIXELS:
        return 1
    rgba = img.convert("RGBA")
    o = np.asarray(rgba).astype(np.float32)
    wgt = o[..., 3:4] / 255.0
    for k in (6, 4, 3, 2):
        if k * ref_scale > MAX_TOTAL_REDUCTION + 0.05:
            continue
        nw, nh = max(1, round(w / k)), max(1, round(h / k))
        if min(nw, nh) < 64:
            continue
        up = np.asarray(rgba.resize((nw, nh), Image.BOX).resize((w, h), Image.BICUBIC)).astype(np.float32)
        ea = np.abs(up[..., 3] - o[..., 3])
        ec = (np.abs(up[..., :3] - o[..., :3]) * wgt).max(2)  # el color solo importa donde hay alfa
        err = np.maximum(ea, ec)
        if np.percentile(err, 99) <= SMOOTH_P99 and err.max() <= SMOOTH_MAX:
            return k
    return 1


QUALITY = "high"   # high | balanced | small  (se cambia con --quality)


def choose(arr):
    h, w = arr.shape[:2]
    a = arr[..., 3]
    visible = int((a > 0).sum())
    T, M = A.ASTCQualityPreset.THOROUGH, A.ASTCQualityPreset.MEDIUM
    # high: bloques pequenos, sin "pixeles" visibles (el modo por defecto)
    # balanced: el comportamiento anterior (6x6 sprites / 8x8 fondos)
    # small: archivos mas chicos, se nota la compresion en dibujos con bordes duros
    if int((a < 255).sum()) == 0:
        big = min(w, h) >= MIN_SIDE_BIG
        if QUALITY == "high":
            return (5, 5, M, "opaca") if big else (4, 4, M, "opaca pequena")
        if QUALITY == "small":
            return (10, 10, M, "opaca") if big else (8, 8, M, "opaca pequena")
        return (8, 8, M, "opaca") if big else (6, 6, M, "opaca pequena")
    soft = int(((a > 0) & (a < 255)).sum())
    ratio = soft / max(1, visible)
    if ratio >= SOFT_RATIO_GLOW:
        return 4, 4, T, f"alfa suave {ratio:.0%}"
    if QUALITY == "high":
        return 4, 4, T, f"sprite {ratio:.0%}"
    if QUALITY == "small":
        return 8, 8, M, f"sprite {ratio:.0%}"
    return 6, 6, M, f"sprite {ratio:.0%}"


def encode(arr, bx, by, quality):
    h, w = arr.shape[:2]
    cfg = A.ASTCConfig(A.ASTCProfile.LDR, bx, by, 1, quality, A.ASTCConfigFlags.USE_APLHA_WEIGHT)
    ctx = A.ASTCContext(cfg)
    img = A.ASTCImage(A.ASTCType.U8, w, h, 1, np.ascontiguousarray(arr).tobytes())
    data = ctx.compress(img, A.ASTCSwizzle.from_str("RGBA"))
    header = b"\x13\xAB\xA1\x5C" + bytes([bx, by, 1]) + w.to_bytes(3, "little") + h.to_bytes(3, "little") + (1).to_bytes(3, "little")
    return header + data


def bleed_transparent(arr):
    """El RGB de los pixeles totalmente transparentes no importa: se rellena con el del vecino visible
    para que los bloques de borde no mezclen colores basura."""
    a = arr[..., 3]
    if not (a == 0).any() or not (a > 0).any():
        return arr
    out = arr.copy()
    rgb = out[..., :3].astype(np.float32)
    w = (a > 0).astype(np.float32)
    # dilatacion por promedio ponderado, pocas pasadas
    for _ in range(6):
        k = np.zeros_like(rgb); n = np.zeros_like(w)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                k += np.roll(np.roll(rgb * w[..., None], dy, 0), dx, 1)
                n += np.roll(np.roll(w, dy, 0), dx, 1)
        fill = (w == 0) & (n > 0)
        rgb[fill] = k[fill] / n[fill][:, None]
        w[fill] = 1
    out[..., :3] = rgb.round().astype(np.uint8)
    out[..., 3] = a
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src"); ap.add_argument("dst")
    ap.add_argument("--keep-png-if-smaller", action="store_true")
    ap.add_argument("--downscale-single", action="store_true", help="tambien reducir imagenes sin atlas (el motor las dibuja bien por loadSprite, pero no por FlxBackdrop/loadGraphic)")
    ap.add_argument("--no-downscale", action="store_true", help="no reducir imagenes grandes y suaves")
    ap.add_argument("--quality", choices=["high", "balanced", "small"], default="high", help="high = bloques 4x4/5x5 (sin pixeles, por defecto); balanced = 6x6/8x8; small = 8x8/10x10")
    o = ap.parse_args()
    global QUALITY
    QUALITY = o.quality
    tot_png = tot_out = 0
    for root, _, files in os.walk(o.src):
        for f in files:
            sp = os.path.join(root, f)
            rel = os.path.relpath(sp, o.src)
            if not f.lower().endswith((".png", ".webp")):
                dp = os.path.join(o.dst, rel); os.makedirs(os.path.dirname(dp), exist_ok=True); shutil.copy2(sp, dp); continue
            img = Image.open(sp).convert("RGBA")
            ref = reference_size(sp, img.size)
            has_atlas = any(os.path.isfile(os.path.splitext(sp)[0] + e) for e in (".xml", ".txt", ".json"))
            # imagenes sueltas (sin atlas) solo se reducen con --downscale-single: FlxBackdrop y cargas directas ignoran el .size
            k = smooth_factor(img, ref[0] / img.size[0]) if (not o.no_downscale and (has_atlas or o.downscale_single)) else 1
            note = ""
            if k > 1:
                img = img.resize((max(1, round(img.size[0] / k)), max(1, round(img.size[1] / k))), Image.BOX)
                note = f", reducida {k}x a {img.size[0]}x{img.size[1]}"
            arr = np.array(img)
            bx, by, q, why = choose(arr)
            data = encode(bleed_transparent(arr), bx, by, q)
            png_size = os.path.getsize(sp)
            stem = os.path.splitext(rel)[0]
            if o.keep_png_if_smaller and k == 1 and f.lower().endswith(".png") and png_size <= len(data):
                dp = os.path.join(o.dst, rel); os.makedirs(os.path.dirname(dp), exist_ok=True); shutil.copy2(sp, dp)
                print(f"PNG  {rel}  ({why}, png {png_size//1024}KB <= astc {len(data)//1024}KB)"); tot_png += png_size; tot_out += png_size; continue
            dp = os.path.join(o.dst, stem + ".astc"); os.makedirs(os.path.dirname(dp), exist_ok=True)
            open(dp, "wb").write(data)
            if img.size != ref:
                open(os.path.join(o.dst, stem + ".size"), "w").write(f"{ref[0]} {ref[1]}")
                note += f", tamano de referencia {ref[0]}x{ref[1]} (.size)"
            print(f"ASTC {rel}  {bx}x{by} ({why}{note})  {png_size//1024}KB -> {len(data)//1024}KB")
            tot_png += png_size; tot_out += len(data)
    print(f"TOTAL imagenes: {tot_png/1048576:.1f} MB -> {tot_out/1048576:.1f} MB")


if __name__ == "__main__":
    main()
