"""Lays out the Gloamwood chapter map and writes game/levels/gloamwood.txt.

The map is plain text so it can be edited by hand too. Terrain:
  T thicket (trees, solid)   # ruin wall (solid)    = iron grate (solid, thin)
  . grass   , dirt path   _ flagstones   : forest floor
Things (stand on the terrain of the cell to their left):
  @ start   F campfire (checkpoint)   B alchemy bench   L lore lectern
  e emberbloom  f frostlily  m moonpetal  h heartmoss  g galepod
  p bog puffball (marsh vapor)  q spark quartz  w saltwell (brine)
  k spare flask  S shambler  W cinder wisp  R the Rootwarden
  x bramble  X warden's thorns  i ice wall  D rune door (left cell)  P copper plate
  Z shrine  b brazier  o rock  u glow mushrooms  t tree  c pillar
  r grave  l log  n bones  v broken pillar
"""
import math, os, random

W, H = 104, 76
g = [["T"] * W for _ in range(H)]
rnd = random.Random(7)


def put(x, y, ch):
    if 0 <= x < W and 0 <= y < H:
        g[y][x] = ch


def blob(cx, cy, rx, ry, ch, rough=0.15):
    for y in range(int(cy - ry - 2), int(cy + ry + 3)):
        for x in range(int(cx - rx - 2), int(cx + rx + 3)):
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            if d <= 1 + rnd.uniform(-rough, rough):
                put(x, y, ch)


def path(points, width, ch, only_on=None):
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for i in range(n + 1):
            t = i / n
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            for dy in range(-width, width + 1):
                for dx in range(-width, width + 1):
                    if dx * dx + dy * dy <= width * width + 1:
                        xx, yy = int(round(x + dx)), int(round(y + dy))
                        if 0 <= xx < W and 0 <= yy < H and (only_on is None or g[yy][xx] in only_on):
                            g[yy][xx] = ch


def rect(x0, y0, x1, y1, ch):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(x, y, ch)


def room(x0, y0, x1, y1, floor="_", wall="#"):
    rect(x0, y0, x1, y1, wall)
    rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, floor)


# --- A: the camp, south-west
blob(14, 64, 10, 7, ".")
# --- B: the path north through the woods
path([(14, 58), (12, 50), (16, 42), (14, 34)], 2, ":")
path([(14, 60), (12, 50), (16, 42), (14, 35)], 1, ",")
blob(18, 47, 5, 4, ":")
# bramble choke point at y=33
rect(12, 32, 16, 33, ":")
# --- C: graveyard and bog beyond the brambles, north-west
blob(16, 22, 12, 9, ".")
blob(8, 14, 5, 4, ":")
path([(14, 31), (16, 22), (26, 20), (36, 22)], 1, ",")
# --- D: the ruins, centre
room(36, 14, 66, 40)
rect(37, 15, 65, 39, "_")
# entrance from the west
rect(36, 21, 36, 23, "_")
path([(30, 22), (37, 22)], 1, ",")
# inner walls
rect(37, 28, 52, 28, "#")
rect(56, 28, 65, 28, "#")      # gap at 53-55 is the ice wall
rect(50, 15, 50, 24, "#")
# sanctum (north part of the ruins) is behind the rune door at x=58..59, y=24
rect(51, 24, 65, 24, "#")
# grate in front of the plate inside the west hall
rect(40, 16, 46, 16, "=")
put(39, 15, "#")
put(47, 15, "#")
# fork south-east toward the grove, behind the sanctum: exit at top right
rect(62, 14, 63, 14, "_")
# --- E: path from the sanctum north-east to the grove
path([(62, 13), (66, 8), (78, 8), (84, 14)], 1, ":")
# --- F: the Rootwarden's grove, north-east
blob(86, 24, 13, 10, ":", 0.1)
blob(86, 24, 9, 7, ".", 0.1)
# shrine beyond the grove, south-east
blob(98, 40, 4, 5, "_", 0.0)
path([(92, 30), (97, 36)], 1, ",")
# --- a loop back from the ruins' south hall to the camp (east woods)
path([(44, 40), (40, 50), (30, 58), (22, 62)], 1, ":")
rect(44, 40, 45, 40, "_")

# ------------------------------------------------------------ things
things = []
def thing(x, y, ch):
    things.append((x, y, ch))

# camp
thing(12, 64, "@")
thing(15, 63, "F")
thing(18, 62, "B")
thing(9, 62, "L")
thing(19, 66, "k")
thing(8, 67, "e"); thing(21, 60, "e")
thing(7, 64, "h")
thing(17, 68, "u"); thing(6, 60, "u")
thing(22, 65, "o"); thing(10, 69, "l")
# path north
thing(19, 47, "S"); thing(17, 45, "l")
thing(20, 49, "e"); thing(16, 50, "g"); thing(9, 52, "u")
thing(18, 39, "u"); thing(11, 44, "o")
for x in range(12, 17):
    thing(x, 33, "x")
thing(10, 38, "e")
# graveyard + bog
for (x, y) in ((10, 20), (12, 18), (14, 20), (10, 24), (12, 26)):
    thing(x, y, "r")
thing(16, 17, "L")
thing(20, 25, "m"); thing(22, 18, "h"); thing(6, 15, "p"); thing(9, 12, "p"); thing(11, 15, "p")
thing(8, 16, "n")
thing(19, 22, "S"); thing(23, 23, "S"); thing(17, 27, "S")
thing(26, 26, "u"); thing(24, 15, "k")
thing(28, 21, "e"); thing(5, 13, "u")
# ruins west hall (below the grate), with braziers and pillars
for x in (40, 44, 48):
    thing(x, 19, "c")
thing(38, 26, "b"); thing(48, 26, "b")
thing(43, 15, "P")         # the plate, behind the grate
thing(38, 17, "w")         # saltwell (brine) in the corner
thing(46, 24, "q")
thing(41, 23, "v")
# east hall (y 15..23, x 51..65) is the sanctum behind the door at y=24
thing(58, 24, "D")
thing(56, 18, "q"); thing(60, 17, "h")
thing(55, 21, "F"); thing(53, 19, "B")
thing(63, 21, "L"); thing(64, 16, "k")
thing(52, 16, "c"); thing(64, 23, "c")
# south hall (y 29..39) with the ice wall at the gap and wisps
for x in (53, 54, 55):
    thing(x, 28, "i")
thing(42, 33, "W"); thing(58, 35, "W"); thing(50, 37, "W")
thing(60, 31, "f"); thing(62, 37, "f"); thing(39, 37, "f")
thing(47, 31, "c"); thing(55, 33, "v"); thing(63, 33, "c")
thing(40, 30, "b"); thing(64, 30, "b")
thing(46, 38, "q")
thing(57, 30, "n")
# path to the grove
thing(70, 8, "e"); thing(76, 9, "u"); thing(66, 7, "m")
# grove
thing(86, 22, "R")
for (x, y) in ((77, 20), (79, 30), (94, 18), (95, 29), (82, 16), (90, 33)):
    thing(x, y, "p")
thing(80, 25, "e"); thing(92, 24, "e"); thing(86, 31, "h")
thing(76, 24, "u"); thing(96, 22, "u")
# thorns that wither when the Rootwarden falls
for y in range(31, 34):
    for x in range(91, 97):
        if g[y][x] in ".,:_":
            thing(x, y, "X")
thing(98, 40, "Z")
thing(96, 37, "b"); thing(100, 37, "b")
# woods loop
thing(38, 50, "e"); thing(32, 55, "u"); thing(34, 57, "S"); thing(27, 59, "g")

grid = [row[:] for row in g]
for x, y, ch in things:
    grid[y][x] = ch

out = os.path.join(os.path.dirname(__file__), "..", "..", "game", "levels", "gloamwood.txt")
with open(out, "w") as f:
    f.write("\n".join("".join(r) for r in grid) + "\n")
print("\n".join("".join(r) for r in grid))
