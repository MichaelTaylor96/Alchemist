"""Shared helpers for the procedural pixel-art generators.

Every sprite in assets/art is drawn by these scripts so the art stays
consistent and can be regenerated. Run `python3 tools/art/build_all.py`.
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "art")


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def ramp(*hexes):
    return [hexc(h) for h in hexes]


OUTLINE = hexc("#0a0810")

# Colour ramps, darkest first. Everything is picked from these so the
# palette stays small and cohesive.
R = {
    "grass": ramp("#0c1712", "#13261b", "#1b3624", "#25482d", "#335f37", "#4b7d40", "#6b9c4a"),
    "moss": ramp("#0f1a14", "#17291d", "#203a27", "#2c4f30"),
    "dirt": ramp("#15130f", "#211d16", "#2e2a1e", "#3c3626", "#4d452f", "#625838"),
    "stone": ramp("#121019", "#1d1a26", "#2a2634", "#3a3545", "#4e4858", "#655e6e", "#827a89"),
    "flag": ramp("#16141a", "#221f28", "#302c37", "#423d49", "#58515e", "#716a76"),
    "wood": ramp("#140e0b", "#22170f", "#342316", "#4a321f", "#634329", "#7d5634"),
    "leaf": ramp("#08120e", "#0e1d15", "#152a1d", "#1d3a27", "#284d31", "#36633c", "#4c7d47"),
    "glow": ramp("#0b2630", "#134754", "#1f7480", "#36aaa9", "#7de6d6", "#d4fff4"),
    "ember": ramp("#2e0f07", "#5c1d0b", "#93330f", "#cf5c17", "#f79536", "#ffd47a", "#fff4c8"),
    "frost": ramp("#16233a", "#273f63", "#3f6a95", "#6aa1c8", "#a6d4ec", "#e4f6ff"),
    "arcane": ramp("#1b0e2c", "#331a52", "#53297c", "#7c45ae", "#a977dc", "#dcc2ff"),
    "skin": ramp("#33201c", "#5e3a2c", "#8f5a42", "#c48b66", "#e8bf96"),
    "cloak": ramp("#0d1a1f", "#152b31", "#1e4046", "#2a5a5c", "#3d7a72", "#5a9c86"),
    "hat": ramp("#160c18", "#26142a", "#3b1f3e", "#562d55", "#73406b"),
    "gold": ramp("#382609", "#704c14", "#a97c25", "#dcb246", "#fbe59a"),
    "bone": ramp("#2a2622", "#4a443c", "#7a7064", "#ada190", "#ddd3c0"),
    "fungus": ramp("#1d1210", "#3a2018", "#5e3222", "#8a4c2c", "#b9733d", "#e0a35a"),
    "bramble": ramp("#120b0a", "#221410", "#3a2018", "#552c1c", "#6e3c22"),
    "blood": ramp("#2a0a10", "#561420", "#8c2030", "#c43a3e"),
}


def blank(w, h):
    return np.zeros((h, w, 4), dtype=np.uint8)


def save(arr, name):
    path = os.path.join(OUT, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(arr, "RGBA").save(path)
    return path


# ---------------------------------------------------------------- noise

def value_noise(w, h, scale, seed=0, tile=True, octaves=3):
    """Smooth tileable value noise in 0..1, shape (h, w)."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        s = max(1, int(scale * (2 ** o)))
        grid = rng.random((s, s))
        ys = np.arange(h) * s / h
        xs = np.arange(w) * s / w
        y0 = np.floor(ys).astype(int)
        x0 = np.floor(xs).astype(int)
        fy = ys - y0
        fx = xs - x0
        fy = fy * fy * (3 - 2 * fy)
        fx = fx * fx * (3 - 2 * fx)
        y1 = (y0 + 1) % s
        x1 = (x0 + 1) % s
        y0 %= s
        x0 %= s
        a = grid[np.ix_(y0, x0)]
        b = grid[np.ix_(y0, x1)]
        c = grid[np.ix_(y1, x0)]
        d = grid[np.ix_(y1, x1)]
        top = a + (b - a) * fx[None, :]
        bot = c + (d - c) * fx[None, :]
        out += amp * (top + (bot - top) * fy[:, None])
        total += amp
        amp *= 0.5
    return out / total


BAYER4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.5


def quantize(values, ramp_colors, dither=0.0, lo=0.0, hi=1.0):
    """Maps a 0..1 field onto a colour ramp, with optional ordered dithering."""
    h, w = values.shape
    v = (values - lo) / max(hi - lo, 1e-6)
    if dither:
        by = np.tile(BAYER4, (h // 4 + 1, w // 4 + 1))[:h, :w]
        v = v + by * dither / len(ramp_colors)
    idx = np.clip((v * len(ramp_colors)).astype(int), 0, len(ramp_colors) - 1)
    pal = np.array(ramp_colors, dtype=np.uint8)
    return pal[idx]


# ---------------------------------------------------------------- shading

LIGHT = np.array([-0.55, -0.65, 0.55])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def normals_from_height(height, strength=2.0):
    gy, gx = np.gradient(height)
    n = np.dstack([-gx * strength, -gy * strength, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n


def shade(height, mask, ramp_colors, strength=2.0, ambient=0.25, dither=0.6, bias=0.0, rim=True):
    """Pre-shades a height field into pixel art lit from the top-left.

    Returns an RGBA array; pixels outside `mask` are transparent.
    """
    n = normals_from_height(height, strength)
    lit = np.clip((n @ LIGHT), 0, 1)
    v = ambient + (1 - ambient) * lit + bias
    rgba = quantize(np.clip(v, 0, 0.999), ramp_colors, dither=dither)
    rgba[~mask] = 0
    return rgba


def normal_map(height, strength=2.0):
    n = normals_from_height(height, strength)
    rgb = ((n * 0.5 + 0.5) * 255).astype(np.uint8)
    return np.dstack([rgb, np.full(height.shape, 255, np.uint8)])


def outline(arr, color=OUTLINE, diagonal=False):
    """Adds a 1px outline around the opaque silhouette (outside it)."""
    a = arr[:, :, 3] > 0
    grow = np.zeros_like(a)
    grow[1:, :] |= a[:-1, :]
    grow[:-1, :] |= a[1:, :]
    grow[:, 1:] |= a[:, :-1]
    grow[:, :-1] |= a[:, 1:]
    if diagonal:
        grow[1:, 1:] |= a[:-1, :-1]
        grow[:-1, :-1] |= a[1:, 1:]
        grow[1:, :-1] |= a[:-1, 1:]
        grow[:-1, 1:] |= a[1:, :-1]
    edge = grow & ~a
    out = arr.copy()
    out[edge] = color
    return out


def selective_outline(arr, darken=0.45):
    """Outline that takes a darker version of the neighbouring colour,
    which reads softer than pure black on lit sprites."""
    a = arr[:, :, 3] > 0
    out = arr.copy()
    h, w = a.shape
    for y in range(h):
        for x in range(w):
            if a[y, x]:
                continue
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                yy, xx = y + dy, x + dx
                if 0 <= yy < h and 0 <= xx < w and a[yy, xx]:
                    c = arr[yy, xx].astype(float)
                    out[y, x] = (c[0] * darken, c[1] * darken, c[2] * darken, 255)
                    break
    return out


def paste(dst, src, x, y):
    """Alpha-over paste of src onto dst at (x, y), clipped."""
    h, w = src.shape[:2]
    H, W = dst.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(W, x + w), min(H, y + h)
    if x0 >= x1 or y0 >= y1:
        return
    s = src[y0 - y:y1 - y, x0 - x:x1 - x]
    m = s[:, :, 3:4] > 0
    dst[y0:y1, x0:x1] = np.where(m, s, dst[y0:y1, x0:x1])


def ellipse_mask(w, h, cx, cy, rx, ry):
    yy, xx = np.mgrid[0:h, 0:w]
    return ((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2 <= 1.0


def dome(w, h, cx, cy, rx, ry, power=0.5):
    """Height of an ellipsoid dome, 0 outside."""
    yy, xx = np.mgrid[0:h, 0:w]
    d = ((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2
    return np.where(d <= 1, (1 - np.clip(d, 0, 1)) ** power, 0.0)


def from_ascii(rows, palette):
    """Builds a sprite from rows of characters; '.' and ' ' are transparent."""
    h = len(rows)
    w = max(len(r) for r in rows)
    arr = blank(w, h)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in ". ":
                continue
            arr[y, x] = palette[ch]
    return arr


def sheet(frames, cols=None):
    """Lays equally-sized frames out left to right (wrapping at cols)."""
    h, w = frames[0].shape[:2]
    cols = cols or len(frames)
    rows = (len(frames) + cols - 1) // cols
    out = blank(w * cols, h * rows)
    for i, f in enumerate(frames):
        paste(out, f, (i % cols) * w, (i // cols) * h)
    return out


def preview(arr, path, scale=4, bg=(40, 40, 48)):
    img = Image.fromarray(arr, "RGBA")
    base = Image.new("RGBA", img.size, bg + (255,))
    base.alpha_composite(img)
    base = base.resize((img.width * scale, img.height * scale), Image.NEAREST)
    base.save(path)
