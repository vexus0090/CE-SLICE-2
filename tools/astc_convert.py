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
Todo lo que no sea PNG (xml, json, ogg, ...) se copia igual.
"""
import argparse, os, shutil, struct, sys
import numpy as np
from PIL import Image
import astc_encoder as A

SOFT_RATIO_GLOW = 0.35   # fraccion de pixeles visibles que son semitransparentes para considerarlo glow
MIN_SIDE_BIG = 512       # lado minimo para tratar una imagen opaca como fondo grande


def choose(arr):
    h, w = arr.shape[:2]
    a = arr[..., 3]
    visible = int((a > 0).sum())
    if int((a < 255).sum()) == 0:
        return (8, 8, A.ASTCQualityPreset.MEDIUM, "opaca") if min(w, h) >= MIN_SIDE_BIG else (6, 6, A.ASTCQualityPreset.MEDIUM, "opaca pequena")
    soft = int(((a > 0) & (a < 255)).sum())
    ratio = soft / max(1, visible)
    if ratio >= SOFT_RATIO_GLOW:
        return 4, 4, A.ASTCQualityPreset.THOROUGH, f"alfa suave {ratio:.0%}"
    return 6, 6, A.ASTCQualityPreset.MEDIUM, f"sprite {ratio:.0%}"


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
    o = ap.parse_args()
    tot_png = tot_out = 0
    for root, _, files in os.walk(o.src):
        for f in files:
            sp = os.path.join(root, f)
            rel = os.path.relpath(sp, o.src)
            if not f.lower().endswith(".png"):
                dp = os.path.join(o.dst, rel); os.makedirs(os.path.dirname(dp), exist_ok=True); shutil.copy2(sp, dp); continue
            arr = np.array(Image.open(sp).convert("RGBA"))
            bx, by, q, why = choose(arr)
            data = encode(bleed_transparent(arr), bx, by, q)
            png_size = os.path.getsize(sp)
            if o.keep_png_if_smaller and png_size <= len(data):
                dp = os.path.join(o.dst, rel); os.makedirs(os.path.dirname(dp), exist_ok=True); shutil.copy2(sp, dp)
                print(f"PNG  {rel}  ({why}, png {png_size//1024}KB <= astc {len(data)//1024}KB)"); tot_png += png_size; tot_out += png_size; continue
            dp = os.path.join(o.dst, os.path.splitext(rel)[0] + ".astc"); os.makedirs(os.path.dirname(dp), exist_ok=True)
            open(dp, "wb").write(data)
            print(f"ASTC {rel}  {bx}x{by} ({why})  {png_size//1024}KB -> {len(data)//1024}KB")
            tot_png += png_size; tot_out += len(data)
    print(f"TOTAL imagenes: {tot_png/1048576:.1f} MB -> {tot_out/1048576:.1f} MB")


if __name__ == "__main__":
    main()
