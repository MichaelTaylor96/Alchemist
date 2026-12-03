"""Terrain tiles: a 16x16 atlas plus a matching normal-map atlas, so the
ground and walls catch the dynamic lights."""
import numpy as np
from common import *

T = 16
COLS = 4
ROWS = ["grass", "path", "flag", "forest", "wall_face", "wall_top", "thicket_face", "thicket_top"]


def grass(seed):
    rng = np.random.default_rng(seed)
    n = value_noise(T, T, 2, seed, octaves=3)
    h = n * 0.6
    col = quantize(0.2 + n * 0.55, R["grass"][1:6], dither=0.35)
    # blades
    for _ in range(14):
        x, y = rng.integers(0, T), rng.integers(1, T)
        c = R["grass"][rng.integers(4, 7)]
        col[y, x] = c
        col[y - 1, x] = R["grass"][3]
        h[y, x] += 0.4
    # a few tiny flowers / pebbles
    if rng.random() < 0.35:
        x, y = rng.integers(1, T - 1), rng.integers(1, T - 1)
        col[y, x] = hexc(["#c9a7e6", "#e8d27a", "#9fd8e8"][rng.integers(0, 3)])
    return col, h


def path(seed):
    rng = np.random.default_rng(seed + 100)
    n = value_noise(T, T, 2, seed + 7, octaves=3)
    h = n * 0.5
    col = quantize(0.25 + n * 0.5, R["dirt"][1:6], dither=0.35)
    for _ in range(5):  # pebbles
        x, y = rng.integers(1, T - 1), rng.integers(1, T - 1)
        col[y, x] = R["stone"][5]
        col[y + 1, x] = R["stone"][2]
        h[y, x] += 0.6
    return col, h


def flag(seed):
    """Worn flagstones: 2 or 3 slabs per tile with mortar gaps."""
    rng = np.random.default_rng(seed + 200)
    h = np.full((T, T), 0.7)
    slab = np.zeros((T, T), int)
    # split the tile into slabs with a horizontal line and vertical lines
    sy = rng.integers(6, 10)
    sx1 = rng.integers(4, 12)
    sx2 = rng.integers(4, 12)
    for y in range(T):
        for x in range(T):
            if y < sy:
                slab[y, x] = 0 if x < sx1 else 1
            else:
                slab[y, x] = 2 if x < sx2 else 3
    groove = np.zeros((T, T), bool)
    groove[sy, :] = True
    groove[:sy, sx1] = True
    groove[sy:, sx2] = True
    groove[0, :] = True
    groove[:, 0] = True
    n = value_noise(T, T, 3, seed + 9, octaves=2)
    tone = np.array([rng.random() * 0.25 for _ in range(4)])
    v = 0.35 + tone[slab] + n * 0.3
    h = 0.6 + n * 0.3
    h[groove] = 0.0
    col = quantize(v, R["flag"][1:6], dither=0.7)
    col[groove] = R["flag"][0]
    # moss in some grooves
    for y, x in zip(*np.where(groove)):
        if rng.random() < 0.25:
            col[y, x] = R["moss"][2]
    return col, h


def forest(seed):
    """Darker leaf-litter floor used under the trees."""
    rng = np.random.default_rng(seed + 300)
    n = value_noise(T, T, 2, seed + 11, octaves=3)
    h = n * 0.5
    col = quantize(0.15 + n * 0.55, R["moss"], dither=0.4)
    for _ in range(9):  # fallen leaves
        x, y = rng.integers(0, T - 1), rng.integers(0, T)
        c = [R["fungus"][2], R["fungus"][3], R["leaf"][4], R["dirt"][3]][rng.integers(0, 4)]
        col[y, x] = c
        col[y, x + 1] = c
        h[y, x] += 0.3
    return col, h


def bricks(seed, rows_y, lip):
    rng = np.random.default_rng(seed + 400)
    h = np.zeros((T, T))
    v = np.zeros((T, T))
    mortar = np.zeros((T, T), bool)
    for i in range(len(rows_y) - 1):
        y0, y1 = rows_y[i], rows_y[i + 1]
        off = rng.integers(0, 8)
        edges = [(off + k * 8) % T for k in range(2)]
        for y in range(y0, y1):
            for x in range(T):
                if y == y0 or x in edges:
                    mortar[y, x] = True
        # per-brick tone
        for k in range(3):
            x0 = (off + (k - 1) * 8)
            tone = rng.random() * 0.3
            for y in range(y0, y1):
                for x in range(x0, x0 + 8):
                    xx = x % T
                    v[y, xx] = 0.35 + tone
                    h[y, xx] = 0.6 + 0.4 * (1 - abs((y - y0) - (y1 - y0) / 2) / ((y1 - y0) / 2 + 1))
    n = value_noise(T, T, 4, seed + 13, octaves=2)
    v += n * 0.25
    h += n * 0.2
    h[mortar] = 0.05
    v[mortar] = 0.08
    return v, h


def wall_face(seed):
    rng = np.random.default_rng(seed + 500)
    v, h = bricks(seed, [3, 8, 13, 16], 3)
    # vertical gradient: lit near the top lip, occluded at the foot
    grad = np.linspace(0.12, -0.18, T)[:, None]
    v = v + grad
    col = quantize(v, R["stone"][1:7], dither=0.6)
    # top lip (the edge of the wall's top surface)
    col[0:2, :] = R["stone"][5]
    col[2, :] = R["stone"][2]
    h[0:2, :] = 1.0
    h[2, :] = 0.2
    col[0, :] = R["stone"][6]
    # foot shadow
    col[T - 1, :] = R["stone"][0]
    # moss drips from the lip
    for _ in range(rng.integers(1, 4)):
        x = rng.integers(0, T)
        ln = rng.integers(1, 6)
        for y in range(2, 2 + ln):
            col[y, x] = R["moss"][3] if y < 2 + ln - 1 else R["moss"][2]
        col[1, x] = R["grass"][4]
    # cracks
    if rng.random() < 0.5:
        x, y = rng.integers(3, 13), rng.integers(5, 12)
        for _ in range(4):
            col[y, x] = R["stone"][0]
            h[y, x] = 0
            x += rng.integers(-1, 2)
            y += 1
            if y >= T or x < 0 or x >= T:
                break
    return col, h


def wall_top(seed):
    rng = np.random.default_rng(seed + 600)
    n = value_noise(T, T, 2, seed + 17, octaves=3)
    h = 0.5 + n * 0.5
    col = quantize(0.15 + n * 0.6, [R["stone"][2], R["stone"][3], R["stone"][4], R["moss"][2], R["moss"][3]], dither=0.4)
    # a worn edge all round so separate wall tiles read as one wall top
    col[0, :] = R["stone"][5]
    col[:, 0] = R["stone"][4]
    for _ in range(6):
        x, y = rng.integers(0, T), rng.integers(0, T)
        col[y, x] = R["grass"][3]
    return col, h


def thicket_face(seed):
    """Tree trunks and roots between dark foliage."""
    rng = np.random.default_rng(seed + 700)
    col = quantize(value_noise(T, T, 2, seed + 19) * 0.6, R["leaf"][0:3], dither=0.8)
    h = np.full((T, T), 0.2)
    xs = rng.choice(range(1, 13), size=2, replace=False)
    for x0 in xs:
        w = rng.integers(3, 5)
        for x in range(x0, min(T, x0 + w)):
            t = (x - x0) / max(w - 1, 1)
            shade_i = 3 - int(t * 2.5)
            for y in range(T):
                col[y, x] = R["wood"][max(1, shade_i - (1 if y > 12 else 0))]
                h[y, x] = 0.6 + 0.3 * (1 - abs(t - 0.4))
        # bark lines
        for y in range(0, T, 3):
            col[y + rng.integers(0, 2) if y + 1 < T else y, x0 + 1] = R["wood"][1]
    # canopy overhang at the top
    for x in range(T):
        d = rng.integers(2, 5)
        for y in range(d):
            col[y, x] = R["leaf"][3 if y < d - 1 else 1]
    col[T - 1, :] = R["leaf"][0]
    return col, h


def thicket_top(seed):
    """Dense canopy seen from above: clumps of leaves."""
    rng = np.random.default_rng(seed + 800)
    h = np.zeros((T, T))
    for _ in range(7):
        cx, cy = rng.random() * T, rng.random() * T
        r = 3 + rng.random() * 3
        for dy in (-T, 0, T):  # tile wrap
            for dx in (-T, 0, T):
                h = np.maximum(h, dome(T, T, cx + dx, cy + dy, r, r, 0.6))
    n = normals_from_height(h, 3)
    lit = np.clip(n @ LIGHT, 0, 1)
    v = 0.15 + lit * 0.7 * (h > 0.05) + value_noise(T, T, 4, seed) * 0.1
    col = quantize(v, R["leaf"][0:6], dither=0.7)
    return col, h


GEN = {
    "grass": grass, "path": path, "flag": flag, "forest": forest,
    "wall_face": wall_face, "wall_top": wall_top,
    "thicket_face": thicket_face, "thicket_top": thicket_top,
}


def build():
    atlas = blank(T * COLS, T * len(ROWS))
    norm = blank(T * COLS, T * len(ROWS))
    for r, name in enumerate(ROWS):
        for c in range(COLS):
            col, h = GEN[name](c * 31 + r * 7 + 1)
            atlas[r * T:(r + 1) * T, c * T:(c + 1) * T] = col
            norm[r * T:(r + 1) * T, c * T:(c + 1) * T] = normal_map(h, 2.5)
    save(atlas, "tiles/terrain.png")
    save(norm, "tiles/terrain_n.png")
    return atlas


if __name__ == "__main__":
    a = build()
    preview(a, "/tmp/tiles_preview.png", 6)
