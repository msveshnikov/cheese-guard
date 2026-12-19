"""Procedural textures (numpy) -> assets/textures/*.png.  Run: python3 blender/scripts/make_textures.py"""
import os
import struct
import zlib

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures")
rng = np.random.default_rng(7)


def save_png(path, img):
    """img: float HxWx3|4 in 0..1"""
    a = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, c = a.shape
    raw = b"".join(b"\x00" + a[y].tobytes() for y in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    ct = 6 if c == 4 else 2
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ct, 0, 0, 0))
    data += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(data)
    print("wrote", os.path.relpath(path, ROOT))


def value_noise(n, cells, seed=0):
    """Tileable smooth value noise n x n."""
    r = np.random.default_rng(seed)
    g = r.random((cells, cells))
    x = np.linspace(0, cells, n, endpoint=False)
    i0 = np.floor(x).astype(int)
    t = x - i0
    t = t * t * (3 - 2 * t)
    i1 = (i0 + 1) % cells
    a = g[np.ix_(i0, i0)]
    b = g[np.ix_(i0, i1)]
    c = g[np.ix_(i1, i0)]
    d = g[np.ix_(i1, i1)]
    ty = t[:, None]
    tx = t[None, :]
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def fbm(n, base=4, octaves=4, seed=0):
    out = np.zeros((n, n))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        out += value_noise(n, base * 2 ** o, seed + o) * amp
        tot += amp
        amp *= 0.5
    return out / tot


def col(hexs):
    h = hexs.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def gingham(n=512, checks=8):
    y, x = np.mgrid[0:n, 0:n] / n * checks
    sx = ((x % 1.0) < 0.5).astype(float)
    sy = ((y % 1.0) < 0.5).astype(float)
    # soft edges
    k = sx + sy
    white = col("#fbf6ee")
    red = col("#c8283a")
    pink = white * 0.45 + red * 0.55
    img = np.where(k[..., None] == 0, white, np.where(k[..., None] == 1, pink, red))
    # woven thread texture
    weave = (np.sin(np.mgrid[0:n, 0:n][1] * np.pi * 0.5) * np.sin(np.mgrid[0:n, 0:n][0] * np.pi * 0.5)) * 0.03
    img = img * (1 - 0.06 * fbm(n, 8, 3, 1))[..., None] + weave[..., None]
    return img


def floor_tiles(n=512, tiles=4):
    y, x = np.mgrid[0:n, 0:n] / n * tiles
    cx = np.floor(x).astype(int)
    cy = np.floor(y).astype(int)
    chk = (cx + cy) % 2
    cream = col("#efe3c8")
    terra = col("#b8583a")
    base = np.where(chk[..., None] == 0, cream, terra)
    var = rng.random((tiles, tiles))[cy % tiles, cx % tiles]
    base = base * (0.93 + 0.1 * var)[..., None]
    base = base * (0.9 + 0.12 * fbm(n, 8, 4, 3))[..., None]
    fx = x % 1.0
    fy = y % 1.0
    d = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
    grout = np.clip((d - 0.012) / 0.012, 0, 1)
    gcol = col("#8d8273")
    img = base * grout[..., None] + gcol * (1 - grout[..., None])
    # bevel highlight near grout
    img = img * (1 + 0.08 * np.clip(1 - (d - 0.02) / 0.03, 0, 1) * grout)[..., None]
    return img


def wood(n=512, light="#d9a35f", dark="#9a6030"):
    y, x = np.mgrid[0:n, 0:n] / n
    warp = fbm(n, 4, 4, 11) * 3.0
    rings = np.sin((x * 14 + warp) * np.pi * 2) * 0.5 + 0.5
    fine = fbm(n, 64, 2, 12)
    t = np.clip(rings ** 3 * 0.7 + fine * 0.3, 0, 1)
    a, b = col(light), col(dark)
    img = a * (1 - t[..., None]) + b * t[..., None]
    return img * (0.92 + 0.1 * fbm(n, 16, 3, 13))[..., None]


def wallpaper(n=512):
    y, x = np.mgrid[0:n, 0:n] / n
    mint = col("#bfe3d0")
    stripe = ((x * 8) % 1.0 < 0.14).astype(float)
    img = mint * (1 - 0.25 * stripe[..., None]) + col("#ffffff") * 0.25 * stripe[..., None]
    # small dots (flowers)
    gx = (x * 8 + 0.57) % 1.0 - 0.5
    gy = (y * 8 + ((np.floor(x * 8) % 2) * 0.5)) % 1.0 - 0.5
    dot = (gx * gx + gy * gy) < 0.012
    img = np.where(dot[..., None], col("#f4a6a0"), img)
    return img * (0.95 + 0.06 * fbm(n, 8, 3, 21))[..., None]


def plaid(n=256):
    y, x = np.mgrid[0:n, 0:n] / n
    base = col("#7a4a2e")
    img = np.tile(base, (n, n, 1)).astype(float)
    def band(v, c, w, a):
        nonlocal img
        m = (np.abs(((v * 4) % 1.0) - c) < w).astype(float)[..., None]
        img = img * (1 - m * a) + col(a_col[0]) * m * a
    a_col = ["#d9b38c"]
    band(x, 0.5, 0.12, 0.55)
    band(y, 0.5, 0.12, 0.55)
    a_col = ["#c23a2b"]
    band(x, 0.15, 0.03, 0.8)
    band(y, 0.15, 0.03, 0.8)
    a_col = ["#2f2a28"]
    band(x, 0.85, 0.05, 0.5)
    band(y, 0.85, 0.05, 0.5)
    fuzz = fbm(n, 32, 3, 31)
    return img * (0.85 + 0.25 * fuzz)[..., None]


def plate_rim(n=512):
    """u: around the plate (0..1), v: radius (0 centre .. 1 rim). Cobalt rim band with a wave pattern."""
    y, x = np.mgrid[0:n, 0:n] / n
    white = col("#fbfbf8")
    blue = col("#2a4fa8")
    img = np.tile(white, (n, n, 1)).astype(float)
    rim = (y > 0.9).astype(float)
    wave = np.abs(y - (0.80 + 0.025 * np.sin(x * np.pi * 2 * 24))) < 0.008
    line = np.abs(y - 0.86) < 0.004
    m = np.clip(rim + wave + line, 0, 1)[..., None]
    img = img * (1 - m) + blue * m
    return img


def rug(n=1024):
    """Oval rug, uv 0..1 covers the ellipse: deep teal field, cream and red border rings, a medallion."""
    y, x = np.mgrid[0:n, 0:n] / n
    dx, dy = (x - 0.5) * 2, (y - 0.5) * 2
    r = np.sqrt(dx * dx + dy * dy)
    a = np.arctan2(dy, dx)
    teal = col("#1f5f6b")
    img = np.tile(teal, (n, n, 1)).astype(float)
    def ring(r0, r1, c):
        nonlocal img
        m = ((r > r0) & (r < r1))[..., None]
        img = np.where(m, col(c), img)
    ring(0.86, 0.97, "#b8352e")
    ring(0.88, 0.95, "#e9d6a8")
    zig = 0.915 + 0.02 * np.sign(np.sin(a * 60))
    m = (np.abs(r - zig) < 0.008)[..., None]
    img = np.where(m, col("#b8352e"), img)
    ring(0.78, 0.8, "#e9d6a8")
    petals = 0.28 + 0.08 * np.cos(a * 8)
    m = (r < petals)[..., None]
    img = np.where(m, col("#e0a23a"), img)
    m = (r < petals * 0.55)[..., None]
    img = np.where(m, col("#b8352e"), img)
    dots_m = ((np.sin(a * 24) > 0.9) & (np.abs(r - 0.6) < 0.03))[..., None]
    img = np.where(dots_m, col("#e9d6a8"), img)
    img = img * (0.88 + 0.16 * fbm(n, 16, 3, 41))[..., None]
    fringe = (r > 0.97)
    img[fringe] = col("#e9d6a8") * 0.9
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    save_png(os.path.join(OUT, "gingham.png"), gingham())
    save_png(os.path.join(OUT, "floor_tiles.png"), floor_tiles())
    save_png(os.path.join(OUT, "wood.png"), wood())
    save_png(os.path.join(OUT, "wood_dark.png"), wood(light="#a8704a", dark="#6b4126"))
    save_png(os.path.join(OUT, "wallpaper.png"), wallpaper())
    save_png(os.path.join(OUT, "plaid.png"), plaid())
    save_png(os.path.join(OUT, "plate.png"), plate_rim())
    save_png(os.path.join(OUT, "rug.png"), rug())


if __name__ == "__main__":
    main()
