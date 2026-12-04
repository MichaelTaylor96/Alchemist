"""World props: trees, plants that can be harvested, ruins, puzzle pieces."""
import numpy as np
from common import *


def tree(seed, w=56, h=72):
    rng = np.random.default_rng(seed)
    out = blank(w, h)
    # trunk with flared roots
    tw = 8
    tx = w // 2
    trunk_h = np.zeros((h, w))
    for y in range(34, h - 2):
        flare = 0 if y < h - 10 else (y - (h - 10)) * 0.8
        half = tw / 2 + flare
        for x in range(w):
            d = abs(x + 0.5 - tx) / half
            if d < 1:
                trunk_h[y, x] = np.sqrt(1 - d * d)
    bark = value_noise(w, h, 8, seed, octaves=2)
    tm = trunk_h > 0
    trunk = shade(trunk_h + bark * 0.15 * tm, tm, R["wood"][0:6], strength=2.5, ambient=0.15, dither=0.3)
    paste(out, trunk, 0, 0)
    # canopy: a cluster of leaf balls
    can = np.zeros((h, w))
    balls = [(tx, 22, 20, 16)]
    for _ in range(9):
        a = rng.random() * np.pi * 2
        r = rng.random() * 12
        balls.append((tx + np.cos(a) * r * 1.3, 22 + np.sin(a) * r * 0.8, 8 + rng.random() * 6, 7 + rng.random() * 5))
    for bx, by, rx, ry in balls:
        can = np.maximum(can, dome(w, h, bx, by, rx, ry, 0.5) * (0.8 + 0.2 * rng.random()))
    detail = value_noise(w, h, 7, seed + 1, tile=False, octaves=2)
    cm = can > 0.02
    leaves = shade(can + detail * 0.25 * cm, cm, R["leaf"][0:7], strength=4, ambient=0.1, dither=0.5)
    # stray light-green leaf highlights
    for _ in range(25):
        x, y = rng.integers(0, w), rng.integers(0, h)
        if cm[y, x] and can[y, x] > 0.5:
            leaves[y, x] = R["leaf"][6]
    paste(out, leaves, 0, 0)
    return outline(out)


def bush(seed, w=20, h=16):
    rng = np.random.default_rng(seed)
    hgt = np.zeros((h, w))
    for _ in range(5):
        hgt = np.maximum(hgt, dome(w, h, 4 + rng.random() * 12, 6 + rng.random() * 5, 5 + rng.random() * 3, 4 + rng.random() * 2, 0.5))
    m = hgt > 0.02
    img = shade(hgt + value_noise(w, h, 5, seed, tile=False) * 0.2 * m, m, R["leaf"][1:7], strength=4, ambient=0.15)
    return outline(img)


def mushroom_cluster(seed, ramp_name="glow", w=16, h=16):
    """Small glowing mushrooms, used as decoration and light sources."""
    rng = np.random.default_rng(seed)
    out = blank(w, h)
    for _ in range(3):
        x = rng.integers(3, w - 4)
        stem = rng.integers(3, 7)
        base = h - 1 - rng.integers(0, 3)
        for y in range(base - stem, base):
            out[y, x] = R["bone"][3]
            out[y, x + 1] = R["bone"][2]
        cap_r = rng.integers(2, 4)
        cy = base - stem
        cap = dome(w, h, x + 1, cy, cap_r + 0.5, cap_r * 0.7, 0.5)
        cap[cy + 1:, :] = 0
        m = cap > 0
        paste(out, shade(cap, m, R[ramp_name][1:6], strength=3, ambient=0.35), 0, 0)
    return outline(out)


def plant(kind, frame=0):
    """Harvestable materials, 16x20, two frames for a gentle sway."""
    w, h = 16, 20
    out = blank(w, h)
    sway = (0, 1)[frame]
    rng = np.random.default_rng({"ember": 1, "frost": 2, "moon": 3, "heart": 4, "gale": 5}.get(kind, 0))
    leaves = R["leaf"]
    if kind in ("ember", "frost", "moon", "heart"):
        petal = {"ember": R["ember"], "frost": R["frost"], "moon": R["arcane"], "heart": R["blood"] + [hexc("#f07a7a")]}[kind]
        # leaves at the base
        for side in (-1, 1):
            for i in range(6):
                x = w // 2 + side * (1 + i // 1)
                y = h - 2 - i // 2
                if 0 <= x < w:
                    out[y, x] = leaves[4 if i < 3 else 5]
                    out[y + 1, x] = leaves[2]
        # stems with blossoms
        for k, (dx, top) in enumerate(((0, 6), (-4, 9), (4, 10))):
            x = w // 2 + dx
            for y in range(top, h - 2):
                xx = x + (sway if y < top + 4 else 0)
                out[y, xx] = leaves[3]
            bx = x + sway
            bl = dome(w, h, bx + 0.5, top, 2.6, 2.3, 0.5)
            m = bl > 0
            out_b = shade(bl, m, petal[1:], strength=3, ambient=0.4)
            paste(out, out_b, 0, 0)
            out[top, bx] = petal[-1]
    elif kind == "gale":
        # a puffball pod on a stalk
        for y in range(9, h - 1):
            out[y, w // 2 + (sway if y < 13 else 0)] = leaves[3]
        pod = dome(w, h, w / 2 + sway, 7, 5, 5, 0.5)
        m = pod > 0
        paste(out, shade(pod, m, ramp("#2c3a2c", "#4a5e45", "#76896a", "#a5b494", "#d0dcc0"), strength=3, ambient=0.3), 0, 0)
        for _ in range(5):
            x, y = rng.integers(4, 12), rng.integers(3, 11)
            if m[y, x]:
                out[y, x] = hexc("#e8f0d8")
    return outline(out)


def crystal(seed, ramp_name="gold", w=18, h=22):
    """Spark quartz: angular crystals."""
    rng = np.random.default_rng(seed)
    out = blank(w, h)
    pal = R[ramp_name]
    shards = [(w // 2, h - 2, 4, 16), (w // 2 - 5, h - 2, 3, 10), (w // 2 + 5, h - 3, 3, 11)]
    for cx, base, half, height in shards:
        for y in range(base - height, base):
            t = (y - (base - height)) / height
            hw = half * min(1.0, t * 2.2)
            for x in range(int(cx - hw), int(cx + hw) + 1):
                if 0 <= x < w:
                    face = 0 if x < cx else 1
                    v = 4 - face * 2 - (1 if t > 0.75 else 0)
                    out[y, x] = pal[max(0, min(4, v))]
        out[base - height + 2, cx - 1 if cx - 1 >= 0 else cx] = pal[4]
    return outline(out)


def rock(seed, w=16, h=12):
    rng = np.random.default_rng(seed)
    hgt = dome(w, h, w / 2, h / 2 + 1, w / 2 - 1, h / 2 - 1, 0.5)
    hgt += value_noise(w, h, 4, seed, tile=False) * 0.3 * (hgt > 0)
    m = hgt > 0.05
    img = shade(hgt, m, R["stone"][1:7], strength=3, ambient=0.2)
    # moss on top
    for y in range(h):
        for x in range(w):
            if m[y, x] and hgt[y, x] > 0.55 and rng.random() < 0.5:
                img[y, x] = R["moss"][3]
    return outline(img)


def pillar(broken=False, w=16, h=40):
    out = blank(w, h)
    top = 14 if broken else 4
    hgt = np.zeros((h, w))
    for y in range(top, h - 3):
        for x in range(3, w - 3):
            d = abs(x + 0.5 - w / 2) / (w / 2 - 3)
            hgt[y, x] = np.sqrt(max(0, 1 - d * d)) * (0.9 + 0.1 * np.sin(x * 2.5))
    m = hgt > 0
    img = shade(hgt, m, R["stone"][1:7], strength=2, ambient=0.25, dither=0.3)
    paste(out, img, 0, 0)
    # base and capital
    for y in range(h - 4, h):
        for x in range(1, w - 1):
            out[y, x] = R["stone"][3 if y == h - 4 else 2]
    if not broken:
        for y in range(1, 5):
            for x in range(1, w - 1):
                out[y, x] = R["stone"][5 if y == 1 else 3]
    else:
        rng = np.random.default_rng(3)
        for x in range(3, w - 3):
            for y in range(top, top + rng.integers(0, 4)):
                out[y, x] = 0
    # ivy
    rng = np.random.default_rng(9)
    x = 5
    for y in range(h - 5, top + 2, -1):
        x = int(np.clip(x + rng.integers(-1, 2), 3, w - 4))
        if out[y, x, 3]:
            out[y, x] = R["leaf"][4 if rng.random() < 0.5 else 3]
    return outline(out)


def brazier(lit=True, w=16, h=20):
    out = blank(w, h)
    # bowl
    bowl = dome(w, h, w / 2, 9, 7, 4, 0.5)
    bowl[:9, :] = 0
    m = bowl > 0
    paste(out, shade(bowl, m, R["stone"][1:6], strength=2, ambient=0.3), 0, 0)
    out[8, 1:w - 1] = R["stone"][5]
    # legs
    for x in (4, w - 5):
        for y in range(12, h - 1):
            out[y, x] = R["stone"][2]
    for x in range(w // 2 - 1, w // 2 + 1):
        for y in range(12, h - 1):
            out[y, x] = R["stone"][3]
    if lit:
        out[7, 4:12] = R["ember"][4]
        out[6, 5:11] = R["ember"][3]
    else:
        out[7, 4:12] = R["bone"][1]
    return outline(out)


def bench(w=40, h=32):
    """The alchemy bench: a sturdy table with an alembic, bottles and a book."""
    out = blank(w, h)
    # table top
    top_y = 14
    for y in range(top_y, top_y + 4):
        for x in range(2, w - 2):
            out[y, x] = R["wood"][4 if y == top_y else (3 if y < top_y + 3 else 2)]
    for x in range(2, w - 2, 7):
        out[top_y + 1, x] = R["wood"][2]
    # front panel and legs
    for y in range(top_y + 4, h - 1):
        for x in range(3, w - 3):
            out[y, x] = R["wood"][2]
        for x in (3, 4, w - 5, w - 4):
            out[y, x] = R["wood"][3]
    for y in range(top_y + 6, h - 3, 4):
        for x in range(6, w - 6):
            out[y, x] = R["wood"][1]
    # alembic (glass flask with green liquid) on the left
    fl = dome(w, h, 10, 9, 5, 5, 0.5)
    fm = fl > 0
    glass = shade(fl, fm, ramp("#183a3a", "#2a6b5e", "#46a07c", "#7fd6a0", "#d8ffe8"), strength=3, ambient=0.4)
    paste(out, glass, 0, 0)
    for y in range(1, 5):
        out[y, 10] = R["frost"][4]
        out[y, 11] = R["frost"][3]
    for x in range(11, 17):  # condenser arm
        out[2 + (x - 11) // 2, x] = R["frost"][4]
    # bottles
    for i, (x, c) in enumerate(((20, R["ember"]), (24, R["arcane"]), (28, R["glow"]))):
        bh = 7 - i % 2 * 2
        for y in range(top_y - bh, top_y):
            for xx in range(x, x + 3):
                out[y, xx] = c[3 if xx == x else 2]
        out[top_y - bh - 1, x + 1] = R["wood"][4]
        out[top_y - bh + 1, x] = c[5]
    # open book on the right
    for y in range(top_y - 3, top_y):
        for x in range(31, 38):
            out[y, x] = R["bone"][4 if x != 34 else 2]
    out[top_y - 2, 32:34] = R["bone"][2]
    out[top_y - 2, 35:37] = R["bone"][2]
    return outline(out)


def campfire(w=16, h=12):
    out = blank(w, h)
    for i, (y, x0, x1) in enumerate(((8, 2, 13), (9, 3, 14), (7, 4, 12))):
        for x in range(x0, x1):
            out[y, x] = R["wood"][3 if (x + i) % 3 else 2]
            out[y + 1, x] = R["wood"][1]
    rng = np.random.default_rng(2)
    for a in range(10):
        ang = a / 10 * np.pi * 2
        x, y = int(w / 2 + np.cos(ang) * 6.5), int(9 + np.sin(ang) * 2.5)
        if 0 <= x < w and 0 <= y < h:
            out[y, x] = R["stone"][3 + rng.integers(0, 2)]
    return outline(out)


def bramble(seed, w=16, h=24):
    """A tangle of thorny vines that blocks a tile. Burns."""
    rng = np.random.default_rng(seed)
    out = blank(w, h)
    for _ in range(9):
        x, y = rng.random() * w, h - 1.0
        ang = -np.pi / 2 + (rng.random() - 0.5) * 1.6
        for step in range(28):
            xi, yi = int(x), int(y)
            if 0 <= xi < w and 0 <= yi < h:
                out[yi, xi] = R["bramble"][2 + (step % 3 == 0)]
                if step % 4 == 2 and 0 <= xi + 1 < w:
                    out[yi, xi + 1] = R["bone"][3]  # thorn
            ang += (rng.random() - 0.5) * 0.9
            x += np.cos(ang)
            y += np.sin(ang)
            if y < 2:
                break
    for _ in range(8):
        x, y = rng.integers(1, w - 1), rng.integers(4, h - 2)
        if out[y, x, 3]:
            out[y, x] = R["leaf"][3]
    return outline(out)


def ice_wall(seed, w=16, h=26):
    rng = np.random.default_rng(seed)
    out = blank(w, h)
    hgt = np.zeros((h, w))
    for _ in range(4):
        cx = rng.random() * w
        top = rng.integers(0, 8)
        for y in range(top, h - 1):
            for x in range(w):
                d = abs(x + 0.5 - cx) / (3 + rng.random() * 0.3 + (y - top) * 0.15)
                if d < 1:
                    hgt[y, x] = max(hgt[y, x], (1 - d) * 0.8 + 0.2)
    m = hgt > 0
    img = shade(hgt, m, R["frost"][1:6], strength=4, ambient=0.35, dither=0.4)
    for _ in range(10):
        x, y = rng.integers(0, w), rng.integers(0, h)
        if m[y, x]:
            img[y, x] = R["frost"][5]
    return outline(img, R["frost"][0])


def rune_door(open_frac=0.0, w=32, h=40):
    """A stone gate with a glowing rune. open_frac 0 = shut, 1 = sunk away."""
    out = blank(w, h)
    # frame
    for y in range(h):
        for x in range(w):
            if x < 4 or x >= w - 4 or y < 5:
                v = 4 if (y < 5 and y % 4 == 0) or x in (0, w - 1) else 3
                out[y, x] = R["stone"][v if y > 1 else 5]
    # door slab
    sink = int(open_frac * (h - 7))
    for y in range(5 + sink, h):
        for x in range(4, w - 4):
            yy = y - sink
            out[y, x] = R["stone"][2 if (yy - 5) % 8 else 1]
    if open_frac < 0.5:
        cy = 20 + sink
        for a in range(24):
            ang = a / 24 * np.pi * 2
            x, y = int(w / 2 + np.cos(ang) * 5), int(cy + np.sin(ang) * 5)
            if 5 + sink <= y < h:
                out[y, x] = R["arcane"][3]
        for y in range(cy - 3, cy + 4):
            if 5 + sink <= y < h:
                out[y, w // 2] = R["arcane"][4]
    return outline(out)


def plate(w=16, h=16):
    """A conductive copper plate set in the floor: the rune door's switch."""
    out = blank(w, h)
    copper = ramp("#2a160e", "#5a2e18", "#8e4f28", "#c27a3e", "#e8aa6a")
    hgt = dome(w, h, w / 2, h / 2, 6.5, 5, 0.3)
    m = hgt > 0
    paste(out, shade(hgt, m, copper, strength=2, ambient=0.35), 0, 0)
    for a in range(16):
        ang = a / 16 * np.pi * 2
        out[int(h / 2 + np.sin(ang) * 2.5), int(w / 2 + np.cos(ang) * 3.5)] = R["arcane"][3]
    return outline(out)


def shrine(w=40, h=48):
    """The chapter's goal: an altar holding the Phoenix Ember."""
    out = blank(w, h)
    # steps
    for i, (y0, x0) in enumerate(((h - 6, 0), (h - 10, 4), (h - 14, 8))):
        for y in range(y0, y0 + 4):
            for x in range(x0, w - x0):
                out[y, x] = R["stone"][5 - i if y == y0 else 3 - (i > 1)]
    # altar body
    for y in range(14, h - 14):
        for x in range(11, w - 11):
            out[y, x] = R["stone"][3 if x > 12 else 4]
    for x in range(9, w - 9):
        out[14, x] = R["stone"][5]
        out[15, x] = R["stone"][4]
    # carved sigil
    for a in range(20):
        ang = a / 20 * np.pi * 2
        out[int(24 + np.sin(ang) * 4), int(w / 2 + np.cos(ang) * 4)] = R["gold"][2]
    return outline(out)


def phoenix_ember(frame, w=12, h=14):
    t = frame / 6
    hgt = dome(w, h, w / 2, 8, 4, 5, 0.5)
    m = hgt > 0
    img = shade(hgt, m, R["ember"][2:7], strength=3, ambient=0.5)
    out = blank(w, h)
    paste(out, img, 0, 0)
    tip = int(2 + np.sin(t * np.pi * 2))
    for y in range(tip, 5):
        out[y, w // 2] = R["ember"][5]
    return outline(out, R["ember"][0])


def lectern(w=16, h=22):
    out = blank(w, h)
    for y in range(8, h - 1):
        for x in range(6, 10):
            out[y, x] = R["wood"][3 if x < 8 else 2]
    for x in range(4, 12):
        out[h - 2, x] = R["wood"][2]
    for y in range(3, 9):
        for x in range(2, 14):
            if y - 3 <= (x - 2) * 0.5 + 3:
                out[y, x] = R["wood"][4] if y == 3 else R["wood"][3]
    for y in range(2, 7):
        for x in range(3, 13):
            out[y, x] = R["bone"][4 if x != 8 else 2]
    for y in (3, 5):
        out[y, 4:7] = R["bone"][2]
        out[y, 9:12] = R["bone"][2]
    return outline(out)


def flask_pickup(w=10, h=12):
    out = blank(w, h)
    body = dome(w, h, w / 2, 7.5, 4, 4, 0.5)
    m = body > 0
    paste(out, shade(body, m, R["frost"][1:6], strength=3, ambient=0.5), 0, 0)
    out[0:3, 4:6] = R["frost"][4]
    out[0, 4:6] = R["wood"][4]
    return outline(out)


def grave(seed, w=14, h=18):
    rng = np.random.default_rng(seed)
    out = blank(w, h)
    for y in range(3, h - 2):
        for x in range(2, w - 2):
            if y > 5 or (x - w / 2 + 0.5) ** 2 + (y - 6) ** 2 < 20:
                out[y, x] = R["stone"][4 if x < 5 else 3]
    out[7, 5:9] = R["stone"][1]
    out[9, 5:9] = R["stone"][1]
    for x in range(1, w - 1):
        out[h - 2, x] = R["moss"][3]
    return outline(out)


def tuft(seed, w=8, h=8):
    rng = np.random.default_rng(seed)
    out = blank(w, h)
    for _ in range(5):
        x = rng.integers(1, w - 1)
        ln = rng.integers(3, 7)
        lean = rng.choice([-1, 0, 1])
        for i in range(ln):
            xx = int(x + lean * i / 3)
            if 0 <= xx < w:
                out[h - 1 - i, xx] = R["grass"][3 + min(3, i // 2)]
    return out


def fern(seed, w=14, h=12):
    rng = np.random.default_rng(seed)
    out = blank(w, h)
    for k in range(5):
        ang = np.pi + k / 4 * np.pi
        for i in range(7):
            x = int(w / 2 + np.cos(ang) * i)
            y = int(h - 1 + np.sin(ang) * i * 0.7)
            if 0 <= x < w and 0 <= y < h:
                out[y, x] = R["leaf"][4 + (i < 3)]
    return out


def log(w=28, h=12):
    out = blank(w, h)
    hgt = np.zeros((h, w))
    for y in range(2, h - 2):
        d = abs(y + 0.5 - h / 2) / (h / 2 - 2)
        hgt[y, 3:w - 3] = np.sqrt(max(0, 1 - d * d))
    m = hgt > 0
    paste(out, shade(hgt + value_noise(w, h, 6, 2, tile=False) * 0.1 * m, m, R["wood"][0:6], strength=2, ambient=0.2), 0, 0)
    end = dome(w, h, 3.5, h / 2, 2.5, h / 2 - 2, 0.6)
    em = end > 0
    paste(out, quantize(0.3 + end * 0.6, R["fungus"][2:6]) * em[:, :, None], 0, 0)
    for x in range(8, w - 5, 5):
        out[2, x] = R["glow"][4]
    return outline(out)


def bones(w=14, h=8):
    out = blank(w, h)
    for x in range(2, 11):
        out[5, x] = R["bone"][4]
        out[6, x] = R["bone"][2]
    for (x, y) in ((1, 4), (1, 6), (11, 4), (11, 6)):
        out[y, x] = R["bone"][3]
    sk = dome(w, h, 10, 3, 2.5, 2.5, 0.5)
    m = sk > 0
    paste(out, shade(sk, m, R["bone"][1:5], strength=2, ambient=0.5), 0, 0)
    out[3, 9] = OUTLINE
    return outline(out)


def build():
    items = {
        "tree_0": tree(1), "tree_1": tree(2), "tree_2": tree(3),
        "bush_0": bush(1), "bush_1": bush(2),
        "mushrooms_glow": mushroom_cluster(1, "glow"), "mushrooms_arcane": mushroom_cluster(2, "arcane"),
        "crystal_spark": crystal(1, "gold"), "crystal_frost": crystal(2, "frost"),
        "rock_0": rock(1), "rock_1": rock(2, 12, 9),
        "pillar": pillar(False), "pillar_broken": pillar(True),
        "brazier": brazier(True), "brazier_cold": brazier(False),
        "bench": bench(), "campfire": campfire(),
        "plate": plate(), "shrine": shrine(), "lectern": lectern(), "flask_pickup": flask_pickup(),
        "grave_0": grave(1), "grave_1": grave(2), "log": log(), "bones": bones(),
    }
    for k, v in items.items():
        save(v, f"props/{k}.png")
    for i in range(4):
        save(tuft(i), f"props/tuft_{i}.png")
        save(bramble(i), f"props/bramble_{i}.png")
        save(ice_wall(i), f"props/ice_{i}.png")
    for i in range(2):
        save(fern(i), f"props/fern_{i}.png")
    for kind in ("ember", "frost", "moon", "heart", "gale"):
        save(sheet([plant(kind, 0), plant(kind, 1)]), f"props/plant_{kind}.png")
    save(sheet([rune_door(f / 5) for f in range(6)]), "props/rune_door.png")
    save(sheet([phoenix_ember(f) for f in range(6)]), "props/phoenix_ember.png")
    return items


if __name__ == "__main__":
    items = build()
    # contact sheet
    from PIL import Image
    imgs = list(items.values())
    W = 400
    canvas = blank(W, 260)
    x = y = 2
    rowh = 0
    for im in imgs:
        h, w = im.shape[:2]
        if x + w > W:
            x = 2
            y += rowh + 2
            rowh = 0
        paste(canvas, im, x, y)
        x += w + 3
        rowh = max(rowh, h)
    preview(canvas, "/tmp/props_preview.png", 3)
