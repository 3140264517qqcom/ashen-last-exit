"""Generate all procedural textures, signage, decals and UI backdrops for Ashen Last Exit.

Run with the system Python (Pillow + numpy + scipy):
    python tools/gen_textures.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
TEX = ROOT / "assets" / "textures"
SIGNS = ROOT / "assets" / "signs"
DECALS = ROOT / "assets" / "decals"
UI = ROOT / "assets" / "ui"
FONT_DIR = ROOT / "assets" / "fonts"
for d in (TEX, SIGNS, DECALS, UI):
    d.mkdir(parents=True, exist_ok=True)

random.seed(30719)
np.random.seed(30719)

F_BOLD = str(FONT_DIR / "NotoSansSC-Bold.otf")
F_REG = str(FONT_DIR / "NotoSansSC-Regular.otf")
F_SERIF = str(FONT_DIR / "NotoSerifSC-VF.ttf")
F_HEAVY = str(FONT_DIR / "SourceHanSerifSC-Heavy.ttf")
F_MONO = str(FONT_DIR / "DejaVuSansMono-Bold.ttf")


def font(path: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(path, size)


def noise(size: int, sigma: float = 12.0, seed: int | None = None) -> np.ndarray:
    """Tileable smooth noise in 0..1 using FFT gaussian filtering."""
    rng = np.random.default_rng(seed)
    a = rng.standard_normal((size, size))
    f = np.fft.fft2(a)
    fy = np.fft.fftfreq(size)[:, None]
    fx = np.fft.fftfreq(size)[None, :]
    g = np.exp(-2 * (math.pi ** 2) * (sigma ** 2) * (fx ** 2 + fy ** 2))
    out = np.real(np.fft.ifft2(f * g))
    out -= out.min()
    out /= out.max() + 1e-9
    return out


def fbm(size: int, seed: int = 0) -> np.ndarray:
    acc = np.zeros((size, size), dtype=np.float32)
    amps = [(48, 1.0), (20, 0.55), (8, 0.32), (2.5, 0.16)]
    for i, (s, a) in enumerate(amps):
        acc += noise(size, s, seed + i * 17) * a
    acc -= acc.min()
    acc /= acc.max()
    return acc


def to_img(arr: np.ndarray) -> Image.Image:
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


def height_to_normal(height: np.ndarray, strength: float = 2.4) -> Image.Image:
    gy, gx = np.gradient(height.astype(np.float32))
    nx, ny, nz = -gx * strength, -gy * strength, np.ones_like(height)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([(nx / ln * 0.5 + 0.5), (ny / ln * 0.5 + 0.5), (nz / ln * 0.5 + 0.5)], axis=-1)
    return Image.fromarray((n * 255).astype(np.uint8), "RGB")


def save(arr: Image.Image, folder: Path, name: str) -> None:
    arr.save(folder / name)
    print("texture:", name, arr.size)


def grime_overlay(img: Image.Image, seed: int = 1, amount: float = 0.35) -> Image.Image:
    w, h = img.size
    n = fbm(max(w, h), seed)[:h, :w]
    arr = np.asarray(img.convert("RGB")).astype(np.float32)
    n2 = (n[..., None] - 0.5) * 2.0
    arr *= 1.0 + n2 * amount
    # brownish water stain accents
    stains = np.clip((n - 0.62) * 3.0, 0, 1)[..., None]
    arr = arr * (1 - 0.25 * stains) + np.array([62, 46, 27]) * (0.25 * stains)
    return to_img(arr)


# ---------------------------------------------------------------------------
# Base PBR-ish textures
# ---------------------------------------------------------------------------
def make_tiles_floor() -> None:
    S = 1024
    n = 4
    cell = S // n
    rng = random.Random(11)
    img = np.zeros((S, S, 3), dtype=np.float32)
    height = np.ones((S, S), dtype=np.float32) * 0.7
    nz = fbm(S, 111)
    for iy in range(n):
        for ix in range(n):
            r = rng.uniform(0.82, 1.12)
            base = np.array([29, 54, 55]) * r + np.array([rng.uniform(-4, 5), rng.uniform(-4, 6), rng.uniform(-2, 6)])
            y0, x0 = iy * cell, ix * cell
            tile = np.ones((cell, cell, 3), dtype=np.float32) * base
            yy, xx = np.mgrid[0:cell, 0:cell]
            # soft top-left bevel light, bottom/right dark
            edge_tl = np.clip(1.0 - (xx + yy) / 22.0, 0, 1) * 0.20
            edge_br = np.clip(1.0 - ((cell - 1 - xx) + (cell - 1 - yy)) / 22.0, 0, 1) * 0.32
            tile += (edge_tl - edge_br)[..., None] * np.array([120, 150, 140])
            img[y0:y0 + cell, x0:x0 + cell] = tile
            height[y0:y0 + cell, x0:x0 + cell] = 0.85
    # grout lines
    grout = np.zeros((S, S), dtype=bool)
    for i in range(n + 1):
        p = min(i * cell, S - 1)
        grout[max(0, p - 4):min(S, p + 4), :] = True
        grout[:, max(0, p - 4):min(S, p + 4)] = True
    img[grout] = np.array([10, 16, 16])
    height[grout] = 0.2
    # scuffs / wet-looking patches
    scuff = np.clip((fbm(S, 5) - 0.55) * 3.0, 0, 1)
    img = img * (1 - 0.35 * scuff[..., None]) + np.array([6, 15, 16]) * (0.35 * scuff[..., None])
    img = img * (0.78 + 0.5 * nz[..., None])
    # fine speckles
    speck = np.random.default_rng(3).random((S, S)) > 0.996
    img[speck] += 35
    # a few cracks
    pil = grime_overlay(to_img(img), 33, 0.22)
    d = ImageDraw.Draw(pil, "RGBA")
    for _ in range(8):
        x, y = rng.randint(0, S), rng.randint(0, S)
        pts = [(x, y)]
        for _ in range(rng.randint(3, 7)):
            x += rng.randint(-34, 34)
            y += rng.randint(-34, 34)
            pts.append((x, y))
        d.line(pts, fill=(4, 9, 10, 130), width=2)
    save(pil, TEX, "tiles_floor.png")
    save(height_to_normal(height * 0.6 + nz * 0.2, 1.8), TEX, "tiles_floor_n.png")


def make_tiles_wall() -> None:
    S = 1024
    cols, rows = 8, 8
    cw, ch = S // cols, S // rows
    rng = random.Random(17)
    img = np.zeros((S, S, 3), dtype=np.float32)
    height = np.ones((S, S), dtype=np.float32) * 0.8
    nz = fbm(S, 73)
    for iy in range(rows):
        for ix in range(cols):
            r = rng.uniform(0.82, 1.06)
            base = np.array([93, 122, 111]) * r + np.array([rng.uniform(-5, 5), rng.uniform(-4, 6), rng.uniform(-4, 6)])
            tile = np.ones((ch, cw, 3), dtype=np.float32) * base
            yy, xx = np.mgrid[0:ch, 0:cw]
            hi = np.clip(1.0 - (xx + yy) / 15.0, 0, 1) * 0.22
            lo = np.clip(1.0 - ((cw - 1 - xx) + (ch - 1 - yy)) / 15.0, 0, 1) * 0.25
            tile += (hi - lo)[..., None] * np.array([150, 168, 150])
            img[iy * ch:(iy + 1) * ch, ix * cw:(ix + 1) * cw] = tile
    grout = np.zeros((S, S), dtype=bool)
    for i in range(rows + 1):
        p = min(i * ch, S - 1)
        grout[max(0, p - 3):min(S, p + 3), :] = True
        grout[:, max(0, p - 3):min(S, p + 3)] = True
    img[grout] = np.array([27, 37, 34])
    height[grout] = 0.3
    # vertical water streaks and green-black mold
    streak = noise(S, 44, 99)
    streak = ndimage.gaussian_filter(streak, sigma=(0.5, 8), mode="wrap")
    streak = (streak - streak.min()) / (streak.max() - streak.min())
    mold = np.clip((streak - 0.58) * 2.6, 0, 1)
    img = img * (1 - 0.45 * mold[..., None]) + np.array([20, 38, 29]) * (0.45 * mold[..., None])
    img = img * (0.76 + 0.42 * nz[..., None])
    speck = np.random.default_rng(7).random((S, S)) > 0.994
    img[speck] *= 0.35
    save(grime_overlay(to_img(img), 53, 0.28), TEX, "tiles_wall.png")
    save(height_to_normal(height * 0.6 + nz * 0.2, 1.8), TEX, "tiles_wall_n.png")


def make_concrete() -> None:
    S = 1024
    n1, n2 = fbm(S, 41), fbm(S, 137)
    base = np.array([62, 68, 66])[None, None, :] * (0.62 + 0.7 * n2[..., None])
    # patches
    patch = np.clip((n1 - 0.52) * 4, 0, 1)[..., None]
    base = base * (1 - 0.35 * patch) + np.array([36, 42, 41]) * (0.35 * patch)
    # vertical water streaks
    streak = ndimage.gaussian_filter(np.random.default_rng(9).random((S, S)), sigma=(26, 1.2), mode="wrap")
    streak = (streak - streak.min()) / (streak.max() - streak.min())
    base *= 0.72 + 0.5 * streak[..., None]
    img = grime_overlay(to_img(base), 33, 0.28)
    d = ImageDraw.Draw(img, "RGBA")
    rng = random.Random(4)
    for _ in range(7):
        x, y = rng.randint(0, S), rng.randint(0, S // 2)
        pts = [(x, y)]
        for _ in range(rng.randint(5, 12)):
            x += rng.randint(-26, 26)
            y += rng.randint(12, 46)
            pts.append((x, y))
        d.line(pts, fill=(15, 20, 20, 180), width=2)
    save(img, TEX, "concrete.png")
    save(height_to_normal(fbm(S, 41) * 0.75 + n2 * 0.25, 2.6), TEX, "concrete_n.png")


def make_ceiling() -> None:
    S = 1024
    n = fbm(S, 61)
    img = np.zeros((S, S, 3), dtype=np.float32)
    img[:] = np.array([33, 39, 39])
    img *= 0.65 + 0.6 * n[..., None]
    pil = to_img(img)
    d = ImageDraw.Draw(pil, "RGBA")
    for i in range(0, S + 1, 256):
        d.rectangle([i - 4, 0, i + 4, S], fill=(7, 11, 11, 255))
        d.rectangle([0, i - 4, S, i + 4], fill=(7, 11, 11, 255))
        d.line([(i + 7, 0), (i + 7, S)], fill=(74, 86, 82, 90), width=2)
        d.line([(0, i + 7), (S, i + 7)], fill=(74, 86, 82, 90), width=2)
    # mold spots
    rng = random.Random(8)
    for _ in range(160):
        x, y = rng.randint(0, S), rng.randint(0, S)
        r = rng.randint(3, 26)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(16, 27, 22, rng.randint(20, 70)))
    save(pil.filter(ImageFilter.GaussianBlur(0.5)), TEX, "ceiling.png")


def make_platform() -> None:
    S = 1024
    n = fbm(S, 23)
    img = np.zeros((S, S, 3), dtype=np.float32) + np.array([37, 47, 52])
    img *= 0.66 + 0.6 * n[..., None]
    pil = to_img(img)
    d = ImageDraw.Draw(pil, "RGBA")
    for x in range(0, S + 1, 256):
        d.line([(x, 0), (x, S)], fill=(8, 13, 15, 240), width=5)
        d.line([(x + 5, 0), (x + 5, S)], fill=(87, 102, 104, 70), width=2)
    for y in range(0, S + 1, 128):
        d.line([(0, y), (S, y)], fill=(8, 13, 15, 220), width=4)
        d.line([(0, y + 4), (S, y + 4)], fill=(80, 96, 98, 55), width=2)
    # wet dark streaks
    wet = np.clip((fbm(S, 222) - 0.5) * 4, 0, 1)[..., None]
    arr = np.asarray(grime_overlay(pil, 70, 0.30)).astype(np.float32)
    arr = arr * (1 - 0.35 * wet) + np.array([12, 24, 30]) * (0.35 * wet)
    save(to_img(arr), TEX, "platform_floor.png")
    save(height_to_normal(fbm(S, 23) * 0.7 + noise(S, 7, 1) * 0.3, 2.0), TEX, "platform_floor_n.png")


def make_metal() -> None:
    S = 512
    n = fbm(S, 32)
    # painted teal steel
    arr = np.zeros((S, S, 3), dtype=np.float32) + np.array([43, 67, 64])
    arr *= 0.72 + 0.5 * n[..., None]
    rust = np.clip((fbm(S, 313) - 0.6) * 4, 0, 1)[..., None]
    arr = arr * (1 - 0.7 * rust) + np.array([98, 56, 27]) * (0.7 * rust)
    pil = to_img(arr)
    d = ImageDraw.Draw(pil, "RGBA")
    rng = random.Random(19)
    for _ in range(35):
        x, y = rng.randint(0, S), rng.randint(0, S)
        l = rng.randint(15, 120)
        d.line([(x, y), (x + rng.randint(-l, l), y + rng.randint(-10, 10))], fill=(202, 214, 200, rng.randint(25, 70)), width=1)
    save(pil, TEX, "metal_teal.png")
    # dark steel
    arr = np.zeros((S, S, 3), dtype=np.float32) + np.array([28, 33, 36])
    arr *= 0.6 + 0.7 * n[..., None]
    save(to_img(arr), TEX, "metal_dark.png")
    # rust
    rust_col = fbm(S, 31)[..., None]
    arr = np.array([120, 57, 22])[None, None, :] * (0.45 + 0.8 * rust_col)
    arr = arr * (1 - 0.3 * (fbm(S, 43)[..., None] > 0.5)) + np.array([42, 28, 21]) * 0.3
    save(to_img(arr), TEX, "rust.png")
    # hazard stripes
    img = Image.new("RGB", (512, 512), (196, 154, 36))
    d = ImageDraw.Draw(img)
    for k in range(-512, 1024, 128):
        d.polygon([(k, 0), (k + 64, 0), (k + 576, 512), (k + 512, 512)], fill=(22, 25, 23))
    save(grime_overlay(img, 81, 0.45), TEX, "hazard.png")
    # train side painted plate
    S = 1024
    n = fbm(S, 140)
    arr = np.zeros((S, S, 3), dtype=np.float32) + np.array([138, 156, 147])
    arr *= 0.7 + 0.45 * n[..., None]
    streak = ndimage.gaussian_filter(np.random.default_rng(13).random((S, S)), sigma=(22, 1.5), mode="wrap")
    streak = (streak - streak.min()) / (streak.max() - streak.min())
    arr *= 0.7 + 0.5 * streak[..., None]
    rust = np.clip((fbm(S, 300) - 0.62) * 5, 0, 1)[..., None]
    arr = arr * (1 - 0.65 * rust) + np.array([96, 54, 28]) * (0.65 * rust)
    save(to_img(arr), TEX, "train_skin.png")


def make_organic() -> None:
    # spore tissue tileable
    S = 512
    n1, n2 = fbm(S, 51), fbm(S, 95)
    veins = np.abs(n1 - 0.5) * 2
    vein = np.clip(1 - veins * 9, 0, 1) ** 2
    arr = (np.array([176, 184, 164])[None, None, :] * (0.48 + 0.52 * n2[..., None]))
    arr = arr * (1 - 0.55 * vein[..., None]) + np.array([28, 38, 35]) * (0.55 * vein[..., None])
    win = np.clip((fbm(S, 277) - 0.52) * 5, 0, 1)[..., None]
    arr = arr * (1 - 0.34 * win) + np.array([187, 116, 44]) * (0.34 * win)
    pil = to_img(arr)
    d = ImageDraw.Draw(pil, "RGBA")
    rng = random.Random(29)
    for _ in range(26):
        x, y = rng.randint(0, S), rng.randint(0, S)
        r = rng.randint(7, 24)
        d.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=(30, 37, 32, 120), outline=(225, 226, 201, 55), width=2)
    save(pil.filter(ImageFilter.GaussianBlur(0.4)), TEX, "spore_tissue.png")

    # echo skin: ashen with dark branching veins
    S = 512
    n = fbm(S, 17)
    arr = np.zeros((S, S, 3), dtype=np.float32) + np.array([177, 179, 165])
    arr *= 0.65 + 0.45 * n[..., None]
    # hand-drawn veiny network
    pil = to_img(arr)
    d = ImageDraw.Draw(pil, "RGBA")
    rng = random.Random(313)
    for _ in range(38):
        x, y = rng.randint(0, S), rng.randint(0, S)
        pts = [(x, y)]
        ang = rng.random() * math.tau
        for _ in range(rng.randint(5, 16)):
            ang += rng.uniform(-0.7, 0.7)
            x += math.cos(ang) * rng.uniform(8, 24)
            y += math.sin(ang) * rng.uniform(8, 24)
            pts.append((x, y))
        d.line(pts, fill=(35, 40, 48, rng.randint(90, 190)), width=rng.choice([1, 2, 2, 3]))
    # bruised blotches
    arr = np.asarray(pil).astype(np.float32)
    bruise = np.clip((fbm(S, 401) - 0.57) * 4.5, 0, 1)[..., None]
    arr = arr * (1 - 0.55 * bruise) + np.array([59, 43, 54]) * (0.55 * bruise)
    save(to_img(arr), TEX, "echo_skin.png")

    # cloth textures
    for name, col, seed in [("cloth_orange.png", (174, 64, 27), 21), ("cloth_yellow.png", (188, 137, 38), 22),
                            ("cloth_dark.png", (31, 40, 45), 23), ("cloth_red.png", (132, 34, 26), 24)]:
        S = 256
        n = fbm(S, seed)
        arr = np.zeros((S, S, 3), dtype=np.float32) + np.array(col)
        arr *= 0.68 + 0.55 * n[..., None]
        # woven noise
        weave = (np.add.outer(np.sin(np.arange(S) * 1.6), np.sin(np.arange(S) * 1.6)) * 3.0)[..., None]
        arr += weave
        save(grime_overlay(to_img(arr), seed + 5, 0.3), TEX, name)

    # skin
    S = 256
    n = fbm(S, 22)
    arr = np.zeros((S, S, 3), dtype=np.float32) + np.array([199, 162, 135])
    arr *= 0.78 + 0.32 * n[..., None]
    save(to_img(arr), TEX, "skin_warm.png")


def make_particles() -> None:
    def radial(size: int, color, name: str, power: float = 2.0, add_ring: bool = False) -> None:
        yy, xx = np.mgrid[0:size, 0:size]
        c = (size - 1) / 2
        r = np.sqrt((xx - c) ** 2 + (yy - c) ** 2) / c
        a = np.clip(1 - r, 0, 1) ** power
        if add_ring:
            a = 0.65 * np.exp(-((r - 0.55) ** 2) / 0.012) + 0.35 * np.clip(1 - r, 0, 1) ** 3
        rgba = np.zeros((size, size, 4), dtype=np.uint8)
        rgba[..., 0], rgba[..., 1], rgba[..., 2] = color
        rgba[..., 3] = (a * 255).astype(np.uint8)
        Image.fromarray(rgba, "RGBA").save(TEX / name)
        print("particle:", name)

    radial(64, (214, 222, 202), "dust.png", 2.2)
    radial(64, (255, 148, 48), "ember.png", 2.2)
    radial(64, (198, 224, 206), "spore.png", 1.6)
    radial(64, (255, 60, 40), "spark.png", 2.0)
    # soft smoky blob
    S = 128
    yy, xx = np.mgrid[0:S, 0:S]
    r = np.sqrt((xx - 63.5) ** 2 + (yy - 63.5) ** 2) / 64
    a = np.clip(1 - r, 0, 1) * (0.5 + 0.5 * noise(S, 4, 1))
    rgba = np.zeros((S, S, 4), dtype=np.uint8)
    rgba[..., :3] = (150, 170, 165)
    rgba[..., 3] = (a * 255).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").filter(ImageFilter.GaussianBlur(1.5)).save(TEX / "smoke.png")


# ---------------------------------------------------------------------------
# Decals
# ---------------------------------------------------------------------------
def make_decals() -> None:
    rng = random.Random(42)

    def splatter(name: str, color, size: int = 512, seed: int = 0) -> None:
        r = random.Random(seed)
        im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        cx, cy = size // 2, size // 2
        # main pool
        for _ in range(55):
            ang = r.random() * math.tau
            dist = r.random() ** 1.7 * size * 0.25
            px, py = cx + math.cos(ang) * dist, cy + math.sin(ang) * dist
            rr = r.uniform(10, 55) * (1 - dist / (size * 0.35))
            c = color + (r.randint(170, 235),)
            d.ellipse([px - rr, py - rr * r.uniform(0.6, 1.1), px + rr, py + rr], fill=c)
        # droplets
        for _ in range(90):
            ang = r.random() * math.tau
            dist = r.uniform(0.2, 0.46) * size
            px, py = cx + math.cos(ang) * dist, cy + math.sin(ang) * dist
            rr = r.uniform(1.5, 9)
            d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=color + (r.randint(120, 220),))
        im = im.filter(ImageFilter.GaussianBlur(0.8))
        im.save(DECALS / name)
        print("decal:", name)

    splatter("blood_floor.png", (82, 11, 11), 512, 7)
    splatter("blood_small.png", (92, 14, 12), 256, 8)

    # drag marks
    im = Image.new("RGBA", (512, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for k in range(4):
        y = 70 + k * 36
        pts = []
        for x in range(10, 500, 10):
            pts.append((x, y + math.sin(x / 37 + k) * 9 + rng.uniform(-2, 2)))
        d.line(pts, fill=(72, 10, 10, rng.randint(80, 150)), width=rng.randint(6, 14))
    im = im.filter(ImageFilter.GaussianBlur(3))
    im.save(DECALS / "blood_drag.png")

    # handprint
    im = Image.new("RGBA", (256, 320), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = (105, 16, 14, 220)
    d.ellipse([76, 126, 184, 248], fill=c)
    for i, (fx, fy, rx, ry) in enumerate([(46, 86, 15, 46), (88, 52, 16, 56), (132, 44, 16, 58), (176, 70, 15, 52), (210, 128, 14, 40)]):
        d.rounded_rectangle([fx - rx, fy - ry, fx + rx, fy + ry], radius=rx, fill=c)
    im = im.filter(ImageFilter.GaussianBlur(1.2))
    arr = np.asarray(im).astype(np.float32)
    arr[..., 3] *= np.clip(0.65 + 0.5 * fbm(512, 88)[:320, :256], 0, 1)
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA").save(DECALS / "handprint.png")

    # spore growth decals, radial veins
    for name, seed, size in [("spores_floor.png", 51, 512), ("spores_wall.png", 52, 512)]:
        r = random.Random(seed)
        im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        cx, cy = size // 2, size // 2
        for _ in range(22):
            ang = r.random() * math.tau
            ln = r.uniform(0.12, 0.46) * size
            x, y = cx, cy
            pts = [(x, y)]
            for i in range(14):
                ang += r.uniform(-0.55, 0.55)
                x += math.cos(ang) * ln / 14
                y += math.sin(ang) * ln / 14
                pts.append((x, y))
            d.line(pts, fill=(206, 212, 190, r.randint(90, 190)), width=r.choice([2, 3, 4]))
            # little caps
            for px, py in pts[5::3]:
                rr = r.uniform(2, 7)
                d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=(223, 224, 204, r.randint(70, 160)))
        # blob center
        for _ in range(12):
            px, py = cx + r.randint(-36, 36), cy + r.randint(-36, 36)
            rr = r.uniform(12, 38)
            d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=(160, 172, 156, r.randint(20, 65)))
        im = im.filter(ImageFilter.GaussianBlur(1.0))
        im.save(DECALS / name)

    # puddle (soft dark shape with alpha)
    S = 512
    n = fbm(S, 771)
    yy, xx = np.mgrid[0:S, 0:S]
    r = np.sqrt(((xx - 255) / 220) ** 2 + ((yy - 255) / 150) ** 2)
    a = np.clip((0.92 + 0.16 * n - r) * 5, 0, 1)
    rgba = np.zeros((S, S, 4), dtype=np.uint8)
    rgba[..., :3] = (8, 18, 21)
    rgba[..., 3] = (a * 200).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").filter(ImageFilter.GaussianBlur(3)).save(DECALS / "puddle.png")

    # mold stain
    S = 512
    n = fbm(S, 991)
    yy, xx = np.mgrid[0:S, 0:S]
    r = np.sqrt(((xx - 255) / 210) ** 2 + ((yy - 255) / 250) ** 2)
    a = np.clip((0.86 + 0.32 * (n - 0.5) - r) * 4, 0, 1)
    rgba = np.zeros((S, S, 4), dtype=np.uint8)
    rgba[..., :3] = (16, 32, 25)
    rgba[..., 3] = (a * 180).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").filter(ImageFilter.GaussianBlur(5)).save(DECALS / "mold.png")


# ---------------------------------------------------------------------------
# Signage & posters
# ---------------------------------------------------------------------------
CREAM = (232, 224, 203)
AMBER = (255, 139, 46)
ORANGE = (234, 92, 30)
INK = (12, 22, 23)
DEEP = (8, 18, 20)
TEAL = (31, 76, 74)
RED = (180, 39, 31)


def center_text(d: ImageDraw.ImageDraw, box, text, fnt, fill, spacing: int = 0) -> None:
    x0, y0, x1, y1 = box
    if spacing:
        # simple tracked text
        widths = [d.textlength(ch, font=fnt) for ch in text]
        total = sum(widths) + spacing * (len(text) - 1)
        x = (x0 + x1 - total) / 2
        asc, desc = fnt.getmetrics()
        y = (y0 + y1 - (asc + desc)) / 2
        for ch, w in zip(text, widths):
            d.text((x, y), ch, font=fnt, fill=fill)
            x += w + spacing
    else:
        bb = d.textbbox((0, 0), text, font=fnt)
        d.text(((x0 + x1 - (bb[2] - bb[0])) / 2 - bb[0], (y0 + y1 - (bb[3] - bb[1])) / 2 - bb[1]), text, font=fnt, fill=fill)


def distress(img: Image.Image, seed: int = 1, amount: float = 0.24, scratches: bool = True) -> Image.Image:
    w, h = img.size
    arr = np.asarray(img.convert("RGB")).astype(np.float32)
    n = fbm(max(w, h), seed)[:h, :w]
    arr *= 0.82 + 0.3 * n[..., None]
    # edge darkening
    yy, xx = np.mgrid[0:h, 0:w]
    ex = np.minimum(xx, w - 1 - xx) / (w * 0.07)
    ey = np.minimum(yy, h - 1 - yy) / (h * 0.07)
    edge = np.clip(np.minimum(ex, ey), 0, 1)
    arr *= (0.58 + 0.42 * edge)[..., None]
    out = to_img(arr)
    if scratches:
        d = ImageDraw.Draw(out, "RGBA")
        rng = random.Random(seed + 100)
        for _ in range(int(w * h / 22000)):
            x, y = rng.randint(0, w), rng.randint(0, h)
            ln = rng.randint(10, 90)
            ang = rng.random() * math.tau
            d.line([(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)], fill=(15, 20, 19, rng.randint(25, 80)), width=1)
    return out


def make_sign_station() -> None:
    W, H = 1024, 280
    im = Image.new("RGB", (W, H), DEEP)
    d = ImageDraw.Draw(im)
    # top/bottom hairlines
    d.rectangle([0, 0, W, 8], fill=ORANGE)
    d.rectangle([0, H - 8, W, H], fill=CREAM)
    # number block
    d.rounded_rectangle([40, 44, 208, 228], radius=22, fill=ORANGE)
    f13 = font(F_MONO, 122)
    center_text(d, (40, 44, 208, 228), "13", f13, INK)
    center_text(d, (240, 28, 750, 164), "归鸿站", font(F_BOLD, 106), CREAM, spacing=6)
    d.text((250, 176), "GUIHONG STATION", font=font(F_MONO, 34), fill=(151, 169, 162))
    d.text((780, 70), "澜城地铁", font=font(F_BOLD, 34), fill=CREAM)
    d.text((780, 120), "LINE 13", font=font(F_MONO, 27), fill=ORANGE)
    d.text((780, 164), "往 北岸 →", font=font(F_BOLD, 30), fill=(155, 173, 166))
    distress(im, 11, 0.25).save(SIGNS / "sign_station.png")


def make_direction_signs() -> None:
    def base(W: int, H: int, accent, bg=DEEP):
        im = Image.new("RGB", (W, H), bg)
        d = ImageDraw.Draw(im)
        d.rectangle([0, 0, 18, H], fill=accent)
        d.rectangle([18, 0, W, 5], fill=accent)
        return im, d

    # platform
    im, d = base(512, 180, AMBER)
    d.text((44, 24), "B2 站台", font=font(F_BOLD, 56), fill=CREAM)
    d.text((46, 100), "PLATFORM  ·  末班车 00:40", font=font(F_MONO, 20), fill=AMBER)
    d.text((404, 34), "↓", font=font(F_BOLD, 92), fill=AMBER)
    distress(im, 21).save(SIGNS / "sign_platform.png")

    # exit
    im, d = base(512, 180, (58, 190, 123), (9, 28, 22))
    d.rectangle([36, 32, 132, 148], fill=(58, 190, 123))
    d.text((48, 42), "EXIT", font=font(F_MONO, 27), fill=(9, 28, 22))
    d.text((48, 82), "出口", font=font(F_BOLD, 38), fill=(9, 28, 22))
    d.text((158, 32), "紧急疏散通道", font=font(F_BOLD, 38), fill=(125, 233, 168))
    d.text((160, 98), "EMERGENCY EXIT  →", font=font(F_MONO, 21), fill=(109, 190, 144))
    distress(im, 22).save(SIGNS / "sign_exit.png")

    # pharmacy
    im, d = base(512, 210, (91, 192, 158))
    d.rectangle([40, 48, 148, 156], fill=(88, 188, 149))
    d.rectangle([80, 62, 108, 142], fill=DEEP)
    d.rectangle([58, 88, 130, 116], fill=DEEP)
    d.text((176, 34), "医务点 · 药房", font=font(F_BOLD, 48), fill=CREAM)
    d.text((178, 110), "MEDICAL POST", font=font(F_MONO, 24), fill=(115, 193, 164))
    d.text((178, 148), "B1-02", font=font(F_MONO, 22), fill=(126, 142, 136))
    distress(im, 23).save(SIGNS / "sign_pharmacy.png")

    # power
    im, d = base(512, 210, (233, 183, 42))
    # hazard strip
    for k in range(-80, 560, 56):
        d.polygon([(k, 0), (k + 28, 0), (k + 58, 30), (k + 30, 30)], fill=(233, 183, 42))
    d.polygon([(70, 58), (120, 54), (92, 104), (132, 102), (76, 170), (94, 124), (56, 122)], fill=(238, 191, 52))
    d.text((156, 56), "配电室", font=font(F_BOLD, 68), fill=CREAM)
    d.text((160, 146), "高压危险 · 闲人免进", font=font(F_BOLD, 24), fill=(233, 183, 42))
    distress(im, 24).save(SIGNS / "sign_power.png")

    # signal room
    im, d = base(512, 210, (91, 192, 200))
    d.text((44, 38), "信号调度室", font=font(F_BOLD, 62), fill=CREAM)
    d.text((46, 126), "SIGNAL CONTROL  ·  STAFF ONLY", font=font(F_MONO, 20), fill=(108, 190, 197))
    d.text((382, 142), "B1-03", font=font(F_MONO, 25), fill=(120, 139, 137))
    distress(im, 25).save(SIGNS / "sign_signal.png")

    # relay room
    im, d = base(512, 210, (104, 180, 241))
    d.text((44, 36), "信号中继室", font=font(F_BOLD, 62), fill=CREAM)
    d.text((46, 124), "RELAY ROOM  ·  行车重地", font=font(F_MONO, 22), fill=(111, 170, 216))
    d.text((398, 144), "B2-01", font=font(F_MONO, 23), fill=(120, 139, 137))
    distress(im, 26).save(SIGNS / "sign_relay.png")


def make_posters() -> None:
    # quarantine notice
    W, H = 768, 1024
    paper = np.zeros((H, W, 3), dtype=np.float32) + np.array([205, 196, 174])
    paper *= 0.82 + 0.25 * fbm(max(W, H), 55)[:H, :W, None]
    im = to_img(paper)
    d = ImageDraw.Draw(im, "RGBA")
    d.rectangle([0, 0, W, 168], fill=(144, 30, 26))
    d.text((54, 34), "净 化 协 议", font=font(F_BOLD, 78), fill=(231, 221, 199))
    d.text((58, 128), "PROTOCOL  D-19   /   澜城防疫联合指挥部", font=font(F_MONO, 19), fill=(226, 188, 166))
    d.text((58, 214), "封城第 19 日 · 终末消杀", font=font(F_BOLD, 52), fill=(38, 30, 25))
    d.line([(56, 290), (W - 56, 290)], fill=(64, 47, 37), width=4)
    body = ["凌晨 00:40，本区将执行终末消杀。", "请所有居民留在室内，紧闭门窗。", "不要靠近窗户。", "不要回应敲门声。", "不要相信未佩戴徽章的人。"]
    y = 332
    for line in body:
        d.text((64, y), line, font=font(F_REG, 37), fill=(34, 31, 28))
        y += 68
    d.rectangle([56, 698, W - 56, 818], fill=(41, 35, 29))
    d.text((82, 718), "撤离列车：归鸿站 B2 站台  00:40", font=font(F_BOLD, 34), fill=(219, 198, 155))
    d.text((82, 768), "仅限持有效通行证者登车 · 每户限一人", font=font(F_REG, 25), fill=(181, 139, 113))
    # red seal
    d.ellipse([506, 842, 694, 992], outline=(154, 34, 28, 150), width=9)
    center_text(d, (520, 858, 680, 932), "已核准", font(F_BOLD, 39), (154, 34, 28, 180))
    center_text(d, (520, 925, 680, 976), "D-19", font(F_MONO, 26), (154, 34, 28, 180))
    d.text((70, 878), "澜城防疫联合指挥部", font=font(F_BOLD, 26), fill=(58, 47, 39))
    d.text((70, 920), "2029年11月19日", font=font(F_MONO, 23), fill=(58, 47, 39))
    # torn corners via overlay edge? simple distress
    distress(im, 31, 0.3).save(SIGNS / "poster_quarantine.png")

    # evacuation
    im = Image.new("RGB", (W, H), (226, 208, 174))
    d = ImageDraw.Draw(im, "RGBA")
    d.rectangle([0, 0, W, 214], fill=(16, 30, 31))
    d.text((48, 30), "最后撤离", font=font(F_BOLD, 74), fill=(230, 213, 178))
    d.text((52, 124), "THE LAST EVACUATION", font=font(F_MONO, 31), fill=AMBER)
    d.rectangle([0, 214, W, 236], fill=ORANGE)
    center_text(d, (0, 262, W, 480), "00:40", font(F_MONO, 198), (31, 28, 23))
    d.text((70, 494), "归鸿号 · 末班列车", font=font(F_BOLD, 58), fill=(27, 28, 24))
    d.text((74, 580), "归鸿站 B2 站台  →  北岸", font=font(F_BOLD, 34), fill=(93, 47, 23))
    d.line([(72, 642), (W - 72, 642)], fill=(67, 54, 40), width=3)
    lines = ["请携带随身药品与身份证明。", "请勿携带活体样本、宠物或未登记人员。", "列车不等人。车门关闭后不再开启。"]
    y = 674
    for line in lines:
        d.text((74, y), "— " + line, font=font(F_REG, 29), fill=(38, 35, 30))
        y += 58
    d.rectangle([72, 862, W - 72, 944], fill=(29, 34, 31))
    d.text((96, 880), "澜城市政交通联合应急中心  /  第 19 日", font=font(F_BOLD, 25), fill=(222, 204, 164))
    distress(im, 32, 0.26).save(SIGNS / "poster_evac.png")

    # missing person (林遥)
    W2, H2 = 512, 720
    im = Image.new("RGB", (W2, H2), (208, 201, 183))
    d = ImageDraw.Draw(im, "RGBA")
    d.text((28, 24), "寻 人", font=font(F_BOLD, 60), fill=(34, 31, 28))
    d.text((388, 38), "MISSING", font=font(F_MONO, 22), fill=(119, 40, 32))
    d.line([(28, 100), (484, 100)], fill=(53, 44, 36), width=3)
    # photocopied portrait placeholder
    d.rectangle([106, 122, 406, 458], fill=(94, 106, 101))
    # shoulders
    d.ellipse([124, 344, 388, 580], fill=(45, 56, 57))
    # neck and face
    d.ellipse([206, 316, 306, 426], fill=(207, 182, 157))
    d.ellipse([180, 186, 332, 374], fill=(203, 174, 149))
    # bob hair
    d.pieslice([164, 162, 348, 390], 170, 350, fill=(32, 38, 41))
    d.ellipse([158, 218, 232, 386], fill=(32, 38, 41))
    d.ellipse([284, 218, 358, 386], fill=(32, 38, 41))
    d.pieslice([184, 180, 328, 330], 185, 355, fill=(203, 174, 149))
    # eyes (noir shadow)
    d.arc([206, 252, 242, 280], 200, 340, fill=(45, 36, 34), width=4)
    d.arc([270, 252, 306, 280], 200, 340, fill=(45, 36, 34), width=4)
    d.ellipse([224, 262, 232, 270], fill=(29, 27, 27))
    d.ellipse([284, 262, 292, 270], fill=(29, 27, 27))
    d.line([(246, 318), (268, 318)], fill=(134, 73, 67), width=3)
    # photocopy grain
    arr = np.asarray(im).astype(np.float32)
    arr *= 0.8 + 0.25 * fbm(720, 98)[:H2, :W2, None]
    im = to_img(arr)
    d = ImageDraw.Draw(im, "RGBA")
    d.text((28, 492), "林遥", font=font(F_BOLD, 64), fill=(27, 28, 25))
    d.text((186, 516), "19 岁 · 158cm", font=font(F_REG, 27), fill=(58, 52, 44))
    lines = ["澜城医学院 护理系学生", "最后出现：归鸿站 B1 临时医务点", "身穿米色外套，左腕系红绳。", "", "姐姐，看到请回家。", "—— 林栖  138****0719"]
    y = 572
    for i, line in enumerate(lines):
        d.text((30, y), line, font=font(F_BOLD if i in (4, 5) else F_REG, 23), fill=(39, 35, 30))
        y += 28 if i < 4 else 25
    # tear bottom corner
    d.polygon([(512, 650), (470, 720), (512, 720)], fill=(23, 39, 39))
    distress(im, 33, 0.23).save(SIGNS / "poster_missing.png")


def make_graffiti() -> None:
    def graft(name: str, text: str, sub: str, color, seed: int, size=(900, 420), fsize=150) -> None:
        W, H = size
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        f = font(F_BOLD, fsize)
        tmp = Image.new("L", (W, H), 0)
        td = ImageDraw.Draw(tmp)
        td.text((30, 36), text, font=f, fill=255, stroke_width=2, stroke_fill=255)
        if sub:
            td.text((46, 220), sub, font=font(F_REG, int(fsize * 0.3)), fill=220)
        # rotate slightly
        tmp = tmp.rotate(random.uniform(-6, 6), resample=Image.Resampling.BICUBIC, expand=False)
        arr = np.asarray(tmp).astype(np.float32) / 255.0
        # rough paint texture and erosion
        n = fbm(max(W, H), seed)[:H, :W]
        arr *= np.clip(0.45 + n * 1.15, 0, 1)
        arr = np.clip((arr - 0.2) * 2.2, 0, 1)
        layer = np.zeros((H, W, 4), dtype=np.uint8)
        layer[..., 0], layer[..., 1], layer[..., 2] = color
        layer[..., 3] = (arr * 235).astype(np.uint8)
        out = Image.fromarray(layer, "RGBA")
        # drips
        dd = ImageDraw.Draw(out)
        rng = random.Random(seed)
        for _ in range(18):
            x = rng.randint(40, W - 40)
            y = rng.randint(120, H - 120)
            if arr[min(H - 1, y), min(W - 1, x)] > 0.5:
                ln = rng.randint(18, 72)
                dd.line([(x, y), (x + rng.randint(-2, 2), y + ln)], fill=color + (150,), width=rng.choice([2, 3, 4]))
        out.save(SIGNS / name)
        print("graffiti:", name)

    graft("graffiti_broadcast.png", "别信广播", "广播里没有活人。 —— 老顾", (216, 206, 181), 61)
    graft("graffiti_hear.png", "它听得见", "跑。别回头。", (224, 92, 40), 62)
    graft("graffiti_truth.png", "末班车是诱饵", "净化协议 00:40", (208, 198, 177), 63, (960, 420), 112)
    graft("graffiti_sister.png", "遥遥，对不起", "姐姐没能拉住你。", (206, 193, 168), 64, (960, 360), 122)


def make_screens_and_misc() -> None:
    def led_screen(name: str, lines, accent=AMBER, bg=(7, 19, 20), header=None, w=1024, h=576, big=None):
        im = Image.new("RGB", (w, h), bg)
        d = ImageDraw.Draw(im, "RGBA")
        # scanlines
        for y in range(0, h, 4):
            d.line([(0, y), (w, y)], fill=(0, 0, 0, 45), width=1)
        # border
        d.rectangle([14, 14, w - 14, h - 14], outline=accent + (100,), width=2)
        d.rectangle([36, 38, 52, 88], fill=accent)
        if header:
            d.text((68, 42), header, font=font(F_BOLD, 34), fill=(217, 215, 198))
        y = 120
        if big:
            d.text((44, y), big, font=font(F_MONO, 118), fill=accent)
            y += 160
        for i, (txt, sz) in enumerate(lines):
            d.text((46, y), txt, font=font(F_REG if i else F_BOLD, sz), fill=CREAM if i == 0 else (142, 166, 160))
            y += sz + 22
        # glitch bars
        rng = random.Random(name)
        for _ in range(10):
            yy = rng.randint(40, h - 40)
            d.rectangle([rng.randint(0, w // 2), yy, rng.randint(w // 2, w), yy + rng.randint(1, 3)], fill=accent + (40,))
        im = im.filter(ImageFilter.GaussianBlur(0.35))
        im.save(SIGNS / name)

    led_screen("screen_alert.png", [
        ("澜城防疫联合指挥部  /  应急广播", 34),
        ("净化协议 D-19 已进入终末倒计时", 32),
        ("执行时间：00:40:00", 42),
        ("唯一撤离通道：归鸿站 B2 站台", 30),
        ("发车授权：待输入   状态：封锁", 26),
    ], accent=(232, 67, 44), header="EMERGENCY BROADCAST  //  CH 07", big="00:40")

    led_screen("screen_truth.png", [
        ("归鸿计划 · 真相档案 07", 36),
        ("「回响者」不是死者。", 32),
        ("他们是被真菌改写的人类。", 32),
        ("稳定剂提取自志愿者林遥的抗体。", 30),
        ("00:40 的净化协议将封死全城。", 30),
        ("把这段记录发出去。让外面听见。", 25),
    ], accent=(82, 200, 194), header="GUIHONG PROJECT  //  ARCHIVE 07", big="07")

    led_screen("screen_relay.png", [
        ("信号中继终端  /  CARRIER LINK", 30),
        ("目标：将左侧发信端接入右侧主机", 25),
        ("点击模块，旋转线路。", 23),
        ("接通后即可写入发车授权并上传真相档案。", 22),
    ], accent=AMBER, header="RELAY TERMINAL  //  B2-01", big="LINK")

    led_screen("screen_power.png", [
        ("B1 主配电柜  /  应急回路", 30),
        ("L 站厅照明    V 排烟风机    G 检票闸机", 27),
        ("B 应急广播    S 屏蔽门电源", 27),
        ("目标：仅保留 G、B 合闸，其余分闸。", 26),
        ("闭锁：先合 G，后合 B。", 24),
    ], accent=(234, 183, 52), header="POWER CONTROL  //  MANUAL", big="B1")

    # calendar / whiteboard at pharmacy
    W, H = 900, 620
    im = Image.new("RGB", (W, H), (213, 211, 196))
    d = ImageDraw.Draw(im, "RGBA")
    d.rectangle([0, 0, W, 104], fill=(40, 77, 72))
    d.text((36, 22), "临时医务点 · 观察记录", font=font(F_BOLD, 44), fill=CREAM)
    d.line([(42, 148), (W - 42, 148)], fill=(74, 84, 78), width=3)
    d.text((46, 174), "封城第", font=font(F_BOLD, 52), fill=(33, 40, 38))
    d.text((244, 138), "19", font=font(F_MONO, 102), fill=(182, 60, 36))
    d.text((400, 174), "日", font=font(F_BOLD, 52), fill=(33, 40, 38))
    d.text((48, 292), "07 床    苏小满    11 岁", font=font(F_BOLD, 50), fill=(31, 41, 39))
    d.text((48, 378), "今日换药：稳定剂 1 支", font=font(F_BOLD, 43), fill=(31, 41, 39))
    d.text((48, 452), "药柜取药码 ＝ 封城日数 ＋ 观察床号", font=font(F_REG, 33), fill=(63, 70, 65))
    d.text((48, 520), "小满，别出声。妈妈天亮前回来。", font=font(F_SERIF, 35), fill=(109, 49, 39))
    # magnets
    for x, c in [(60, 180), (820, 189), (446, 220)]:
        d.ellipse([x, 36, x + 30, 66], fill=c)
    distress(im, 77, 0.2, False).save(SIGNS / "whiteboard_pharmacy.png")

    # train destination LED
    W, H = 768, 220
    im = Image.new("RGB", (W, H), (8, 9, 9))
    d = ImageDraw.Draw(im, "RGBA")
    # LED dots grid effect
    d.text((28, 26), "末班 00:40", font=font(F_BOLD, 72), fill=(255, 123, 35))
    d.text((32, 124), "归鸿  →  北岸   13", font=font(F_BOLD, 52), fill=(255, 162, 60))
    arr = np.asarray(im).astype(np.float32)
    # dot matrix mask
    yy, xx = np.mgrid[0:H, 0:W]
    mask = ((xx % 4 < 3) & (yy % 4 < 3)).astype(np.float32)
    arr *= mask[..., None]
    im = to_img(arr)
    im.save(SIGNS / "train_dest.png")

    # departure console label
    W, H = 800, 380
    im = Image.new("RGB", (W, H), (13, 24, 25))
    d = ImageDraw.Draw(im, "RGBA")
    d.rectangle([0, 0, W, 74], fill=(230, 98, 34))
    d.text((28, 16), "发车授权  /  DEPARTURE CONTROL", font=font(F_BOLD, 34), fill=INK)
    d.text((34, 116), "归鸿号 · 末班", font=font(F_BOLD, 48), fill=CREAM)
    d.text((36, 196), "零点四十分   /   第十三号车门", font=font(F_BOLD, 36), fill=(245, 154, 76))
    d.text((36, 266), "授权码：＿＿＿＿", font=font(F_BOLD, 38), fill=(117, 166, 163))
    d.text((36, 328), "CABIN 13  ·  ONE WAY ONLY", font=font(F_MONO, 22), fill=(106, 126, 123))
    im.save(SIGNS / "sign_departure.png")

    # help / control plaque
    W, H = 700, 240
    im = Image.new("RGB", (W, H), (24, 33, 33))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 14, H], fill=AMBER)
    d.text((42, 26), "应急操作", font=font(F_BOLD, 40), fill=CREAM)
    d.text((42, 94), "W A S D 移动   ·   鼠标 视角", font=font(F_REG, 30), fill=(156, 172, 166))
    d.text((42, 146), "E 交互   ·   F 手电   ·   Shift 奔跑", font=font(F_REG, 30), fill=(156, 172, 166))
    d.text((42, 198), "Esc 暂停", font=font(F_REG, 25), fill=(115, 133, 128))
    im.save(SIGNS / "sign_controls.png")

    # small labels
    def tag(name, lines, w=512, h=256, accent=AMBER):
        im = Image.new("RGB", (w, h), DEEP)
        d = ImageDraw.Draw(im, "RGBA")
        d.rectangle([0, 0, 16, h], fill=accent)
        y = 28
        for txt, sz, f in lines:
            d.text((44, y), txt, font=font(f, sz), fill=CREAM if f != F_MONO else accent)
            y += sz + 22
        distress(im, len(name) + 40, 0.22, True).save(SIGNS / name)

    tag("label_breaker.png", [("B1 主配电柜", 54, F_BOLD), ("MANUAL BYPASS  /  手动应急", 23, F_MONO), ("禁止湿手操作", 28, F_REG)], 640, 300, (234, 183, 52))
    tag("label_pharmacy_cabinet.png", [("药品柜 · 稳定剂", 46, F_BOLD), ("MEDICINE CABINET", 22, F_MONO), ("凭取药码开启", 26, F_REG)], 640, 290, (88, 188, 149))
    tag("label_concourse.png", [("出站通道", 58, F_BOLD), ("TO EXIT  /  CLOSED", 24, F_MONO), ("因疫情管控临时封闭", 25, F_REG)], 640, 290, (226, 86, 42))


# ---------------------------------------------------------------------------
# UI backdrops & misc
# ---------------------------------------------------------------------------
def make_ui() -> None:
    # Ending / dialogue backdrops (will be layered with Blender renders later if present)
    # Abstract smoky gradients usable behind menus.
    W, H = 1280, 720
    yy, xx = np.mgrid[0:H, 0:W]
    for name, seed, c1, c2, glow in [
        ("ui_bg_teal.png", 1, (4, 12, 15), (12, 33, 34), (255, 124, 44)),
        ("ui_bg_ember.png", 2, (12, 7, 6), (36, 20, 13), (255, 137, 46)),
    ]:
        n = fbm(2048, seed)[:H, :W]
        arr = np.zeros((H, W, 3), dtype=np.float32) + np.array(c1)
        f = (n[..., None] - 0.4) * 1.7
        arr = arr * (1 - np.clip(f, 0, 1)) + np.array(c2) * np.clip(f, 0, 1)
        # radial glow bottom right
        r = np.sqrt(((xx - W * 0.72) / (W * 0.75)) ** 2 + ((yy - H * 0.72) / (H * 0.85)) ** 2)
        g = np.clip(1 - r, 0, 1) ** 2.5
        arr += g[..., None] * np.array(glow) * 0.30
        # vignette
        rv = np.sqrt(((xx - W / 2) / (W * 0.65)) ** 2 + ((yy - H / 2) / (H * 0.7)) ** 2)
        arr *= np.clip(1.15 - rv * 0.75, 0, 1)[..., None]
        to_img(arr).filter(ImageFilter.GaussianBlur(1.0)).save(UI / name)

    # noise grain tile for UI shader-like overlay (tileable)
    g = np.random.default_rng(5).normal(128, 34, (256, 256)).clip(0, 255).astype(np.uint8)
    Image.fromarray(g, "L").save(UI / "grain.png")

    # ember/dust already in textures
    print("ui backdrops done")


def main() -> None:
    make_tiles_floor()
    make_tiles_wall()
    make_concrete()
    make_ceiling()
    make_platform()
    make_metal()
    make_organic()
    make_particles()
    make_decals()
    make_sign_station()
    make_direction_signs()
    make_posters()
    make_graffiti()
    make_screens_and_misc()
    make_ui()


if __name__ == "__main__":
    main()
