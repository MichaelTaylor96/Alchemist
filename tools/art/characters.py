"""The alchemist (hand-authored pixel grids) and the creatures (shaded
procedurally)."""
import numpy as np
from common import *

PAL = {
    "o": OUTLINE,
    "j": R["hat"][1], "h": R["hat"][2], "H": R["hat"][3],
    "g": R["gold"][2], "G": R["gold"][4],
    "z": R["skin"][2], "s": R["skin"][3], "S": R["skin"][4],
    "e": hexc("#1a1020"),
    "a": R["wood"][2], "A": R["wood"][4],
    "q": R["cloak"][1], "c": R["cloak"][2], "C": R["cloak"][3], "k": R["cloak"][4],
    "r": R["blood"][3], "R": R["blood"][2],
    "b": R["wood"][2], "p": R["wood"][4], "d": R["wood"][1],
    "v": R["glow"][4], "y": R["ember"][4], "f": R["arcane"][4],
}

HAT = [
    "................",
    ".......oo.......",
    "......ohHo......",
    "......ohhHo.....",
    ".....ohhhhHo....",
    ".....ohhhhho....",
    "....ohggGgggo...",
    "..oohhhhhhhhhoo.",
    ".ojjjhhhhhhhjjjo",
]

DOWN = HAT + [
    "...ozsssssszo...",
    "...osseSSesso...",
    "...ossssssso....",
    "..orrrrrrrrrro..",
    "..oCkkrRRrkkCo..",
    ".ocCkkkrRkkkCco.",
    ".ocCkkkkkkkkCco.",
    ".oscCkbbgbbkCso.",
    "..ocCCCppCCCco..",
    "..occCCCCCCcco..",
    "..oqccCCCCccqo..",
    "..oqqccccccqqo..",
]

UP = HAT + [
    "...oaaaaaaaao...",
    "...oaAaaaaAao...",
    "...oaaaaaaaao...",
    "..orrrrrrrrrro..",
    "..oCkppppppkCo..",
    ".ocCkpvpypfpCco.",
    ".ocCkpppppppCco.",
    ".oscCkbbbbbkCso.",
    "..ocCCCCCCCCco..",
    "..occCCCCCCcco..",
    "..oqccCCCCccqo..",
    "..oqqccccccqqo..",
]

SIDE = [
    "................",
    "......oo........",
    ".....ohHo.......",
    ".....ohhHo......",
    "....ohhhhHo.....",
    "....ohhhhho.....",
    "...ohgggGggo....",
    ".oohhhhhhhhhooo.",
    "oojjjhhhhhhjjjjo",
    "....oaazsssso...",
    "....oaasssesSo..",
    "....oaassssso...",
    "....orrrrrrro...",
    "...oCkrRrkkCo...",
    "...ocCkkkkkCo...",
    "...ocCkkkkkCso..",
    "...ocCbbgbbCo...",
    "...ocCCCCCCco...",
    "...occCCCCcco...",
    "...oqccCCccqo...",
    "...oqqccccqqo...",
]

# Legs: three rows under the cloak, per walk frame.
LEGS_FRONT = [
    ["....oddo.oddo...", "....oddo.oddo...", "....oooo.oooo..."],  # stand
    ["....oddo.oddo...", "....oooo.oddo...", ".........oooo..."],  # left up
    ["....oddo.oddo...", "....oddo.oddo...", "....oooo.oooo..."],
    ["....oddo.oddo...", "....oddo.oooo...", "....oooo........"],  # right up
]
LEGS_SIDE = [
    [".....oddddo.....", ".....odddo......", ".....ooooo......"],
    ["....oddooddo....", "...oddo..oddo...", "...ooo....ooo..."],
    [".....oddddo.....", ".....odddo......", ".....ooooo......"],
    ["....oddooddo....", "....oddoodd.....", "....oooooooo...."],
]


def frame(body, legs, bob):
    rows = [r.ljust(16, ".") for r in body] + legs
    arr = from_ascii(rows, PAL)
    out = blank(16, 24)
    # The upper body bobs down a pixel on passing frames.
    paste(out, arr[:len(body)], 0, bob)
    paste(out, arr[len(body):], 0, len(body))
    return out


def player():
    frames = []
    # Row order: down, left, right, up. 4 walk frames each (frame 0 = idle).
    for body, legs in ((DOWN, LEGS_FRONT), (SIDE, LEGS_SIDE), (SIDE, LEGS_SIDE), (UP, LEGS_FRONT)):
        for i in range(4):
            f = frame(body, legs[i], 1 if i in (1, 3) else 0)
            frames.append(f)
    # left = mirrored side
    for i in range(4, 8):
        frames[i] = frames[i][:, ::-1].copy()
    return sheet(frames, 4)


def lantern():
    rows = [
        "..o..",
        ".ogo.",
        "ogGgo",
        "oyYyo",
        "oyYyo",
        "ogggo",
        ".ooo.",
    ]
    pal = dict(PAL)
    pal["Y"] = R["ember"][6]
    pal["y"] = R["ember"][5]
    return from_ascii(rows, pal)


# ------------------------------------------------------------- creatures

def shambler_frame(t, w=24, h=26):
    """A hunched fungal creature: a spotted cap on a bulbous body."""
    out = blank(w, h)
    squash = 1 + 0.06 * np.sin(t * np.pi * 2)
    # body
    body_h = dome(w, h, w / 2, 17, 7.0 / squash, 8.0 * squash, 0.6)
    body_m = body_h > 0
    body = shade(body_h, body_m, R["bone"][0:5], strength=3, ambient=0.2)
    # legs: two stubby feet that alternate
    for side, phase in ((-1, 0), (1, 0.5)):
        lift = max(0.0, np.sin((t + phase) * np.pi * 2)) * 2
        fx = int(w / 2 + side * 4)
        fy = int(h - 3 - lift)
        for dx in range(-2, 2):
            for dy in range(3):
                if 0 <= fy + dy < h:
                    out[fy + dy, fx + dx] = R["bone"][1 if dy == 2 else 2]
    paste(out, body, 0, 0)
    # cap
    cy = 10 - squash * 1.5
    cap_h = dome(w, h, w / 2, cy, 11.0 * squash, 7.0 / squash, 0.5)
    cap_h[int(cy) + 3:, :] = 0
    cap_m = cap_h > 0
    cap = shade(cap_h, cap_m, R["fungus"][1:6], strength=3, ambient=0.15)
    # spots
    rng = np.random.default_rng(4)
    for _ in range(6):
        sx, sy = rng.integers(4, w - 4), rng.integers(4, int(cy) + 2)
        if cap_m[sy, sx]:
            cap[sy, sx] = R["bone"][4]
            if sx + 1 < w and cap_m[sy, sx + 1]:
                cap[sy, sx + 1] = R["bone"][3]
    # gills: dark band under the cap
    gy = int(cy) + 3
    for x in range(w):
        if cap_m[gy - 1, x]:
            cap[gy, x] = R["fungus"][0]
    paste(out, cap, 0, 0)
    # glowing eyes in the shadow of the cap
    ey = gy + 2
    for ex in (w // 2 - 3, w // 2 + 2):
        out[ey, ex] = R["glow"][5]
        out[ey, ex + 1] = R["glow"][4]
    return outline(out)


def shambler():
    frames = []
    for i in range(4):
        f = blank(24, 30)
        paste(f, shambler_frame(i / 4), 0, 4)
        frames.append(outline(f))
    return sheet(frames, 4)


def wisp_frame(t, w=16, h=20):
    """A cinder wisp: a flickering flame with a hot core and two eyes."""
    yy, xx = np.mgrid[0:h, 0:w]
    cx = w / 2 + np.sin(t * np.pi * 2) * 0.8
    # teardrop: radius shrinks toward the top, with a flicker
    rel = (yy - 6) / (h - 7)
    radius = np.clip(5.5 * np.sqrt(np.clip(rel, 0, 1)), 0, None) + np.where(rel < 0, 0, 0)
    flick = 0.8 * np.sin(yy * 0.9 + t * np.pi * 4)
    d = np.abs(xx + 0.5 - cx - flick * (1 - rel)) - radius
    m = (d < 0) & (yy < h - 1)
    heat = np.clip(-d / 4.0, 0, 1) * np.clip(rel + 0.4, 0, 1)
    col = quantize(0.15 + heat * 0.85, R["ember"][1:7], dither=0.5)
    col[~m] = 0
    # eyes
    ey = 13
    for ex in (int(cx) - 2, int(cx) + 1):
        if m[ey, ex]:
            col[ey, ex] = OUTLINE
    return col


def wisp():
    return sheet([wisp_frame(i / 6) for i in range(6)], 6)


def warden_frame(t, w=48, h=52):
    """The Rootwarden: a hulking stump of a creature, the chapter's guardian."""
    out = blank(w, h)
    breathe = 1 + 0.03 * np.sin(t * np.pi * 2)
    trunk_h = dome(w, h, w / 2, 30, 15 * breathe, 20, 0.5)
    yy, xx = np.mgrid[0:h, 0:w]
    bark = value_noise(w, h, 6, 21, tile=False, octaves=2)
    stripes = (np.sin(xx * 1.3 + bark * 6) * 0.5 + 0.5) * 0.15
    trunk_h = trunk_h + (trunk_h > 0) * (stripes + bark * 0.1)
    m = trunk_h > 0.02
    trunk = shade(trunk_h, m, R["wood"][0:6], strength=3, ambient=0.18)
    # roots
    for i, dx in enumerate((-14, -6, 6, 14)):
        x0 = w // 2 + dx
        sway = int(np.sin(t * np.pi * 2 + i) * 1)
        for y in range(h - 8, h - 1):
            for k in range(3):
                xx_ = x0 + k - 1 + (y - (h - 8)) * (1 if dx > 0 else -1) // 3 + sway
                if 0 <= xx_ < w:
                    out[y, xx_] = R["wood"][2 if k == 0 else 1]
    paste(out, trunk, 0, 0)
    # mossy crown with mushrooms
    crown_h = dome(w, h, w / 2, 12, 17 * breathe, 9, 0.6)
    cm = crown_h > 0
    crown = shade(crown_h + value_noise(w, h, 5, 3, octaves=2) * 0.2 * cm, cm, R["leaf"][1:7], strength=3)
    paste(out, crown, 0, 0)
    rng = np.random.default_rng(8)
    for _ in range(5):
        mx, my = rng.integers(10, w - 10), rng.integers(6, 14)
        out[my, mx] = R["glow"][4]
        out[my, mx + 1] = R["glow"][3]
        out[my + 1, mx] = R["bone"][2]
    # face: a dark hollow with burning eyes
    for y in range(24, 31):
        for x in range(w // 2 - 7, w // 2 + 7):
            if (x - w / 2) ** 2 / 49 + (y - 27) ** 2 / 12 < 1:
                out[y, x] = R["wood"][0]
    glow = 0.5 + 0.5 * np.sin(t * np.pi * 2)
    for ex in (w // 2 - 4, w // 2 + 3):
        out[26, ex] = R["ember"][5]
        out[26, ex + 1] = R["ember"][6] if glow > 0.5 else R["ember"][5]
        out[27, ex] = R["ember"][4]
        out[27, ex + 1] = R["ember"][4]
    return outline(out)


def warden():
    return sheet([warden_frame(i / 4) for i in range(4)], 4)


def build():
    p = player()
    save(p, "characters/alchemist.png")
    save(lantern(), "characters/lantern.png")
    s = shambler()
    save(s, "characters/shambler.png")
    wsp = wisp()
    save(wsp, "characters/wisp.png")
    wd = warden()
    save(wd, "characters/warden.png")
    return p, s, wsp, wd


if __name__ == "__main__":
    p, s, wsp, wd = build()
    preview(p, "/tmp/player_preview.png", 6)
    preview(s, "/tmp/shambler_preview.png", 6)
    preview(wsp, "/tmp/wisp_preview.png", 6)
    preview(wd, "/tmp/warden_preview.png", 4)
