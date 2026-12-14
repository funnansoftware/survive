"""Draw the field's pixel-art trees from layered, hand-placed boughs.

Run with Python 3 and Pillow to regenerate art/grove/*.png. The game
loads only the finished sprites and needs no generator at runtime.
"""

from math import cos, pi, sin
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / "art/grove"
# Deepest shade to sunlit sage.
GREENS = ["#12272a", "#193936", "#23463f", "#315444", "#466848",
          "#5b784f", "#749055", "#99ac68", "#bed282"]
WOOD = ["#152225", "#302829", "#4a3631", "#684836", "#91623d"]
# Each leaf spray has a lit upper edge (#) and a darker underside (o).
SPRIGS = [
    ("  ##   ", "###o## ", " #ooo##", "  o #o ", "     o "),
    ("    ## ", " ##o##o", "##o#ooo", "oo oo  "),
    ("  #   ", " ## ##", "###o#o", " oooo ", "   o  "),
    ("  ##  ", "##oo##", "o##oo ", " oo   "),
    ("##  ", "o###", " oo#"),
]


def foliage(canvas, rng, x, y, w, h, tone):
    """One bough, shaded across its whole volume and in little sprays."""
    def oval(cx, cy, rx, ry, color):
        draw.ellipse((cx-rx, cy-ry, cx+rx, cy+ry), color)

    def sprig(cx, cy, color):
        shape = rng.choice(SPRIGS)
        flip = rng.choice([-1, 1])
        for dy, row in enumerate(shape):
            for dx, p in enumerate(row):
                if p != " ":
                    draw.point((cx + flip * (dx - 3), cy + dy - 2),
                               GREENS[color - (p == "o")])

    draw = ImageDraw.Draw(canvas)
    # The lobes of one branch group share a single directional highlight.
    lobes = []
    for i in range(10):
        angle = (i + rng.random() * 0.6) * pi / 5
        a = round(w * cos(angle) * .72)
        b = round(h * sin(angle) * .72)
        r = rng.uniform(.26, .45)
        lobes.append((a, b, round(w * r), round(h * r)))
    lobes.append((0, 0, round(.82*w), round(.85*h)))
    for a, b, rx, ry in lobes:
        oval(x+a, y+b+1, rx, ry, GREENS[0])
    for a, b, rx, ry in lobes:
        oval(x+a, y+b, rx, ry, GREENS[1])
    for i in range(w):
        a, b, rx, ry = rng.choice(lobes)
        sprig(x+a + rng.randint(-rx, rx), y+b + rng.randint(-ry, ry), 1)
    for a, b, rx, ry in lobes:
        oval(x+a, y+b-1, rx, max(1, ry-1), GREENS[max(1, tone-3)])
    for i in range(w*2):
        a, b, rx, ry = rng.choice(lobes)
        dx = a + rng.randint(-rx, rx)
        dy = b + rng.randint(-ry, ry)
        v = tone - round(1.5 + 1.5*dy/h + dx/w) + rng.randint(0, 1)
        sprig(x+dx, y+dy, max(1, min(v, 7)))
    # Higher sprays catch more of the grey sky.
    for i in range(round(w*h*.34)):
        angle = rng.random() * pi * 2
        r = rng.random() ** .5
        a, b = r*cos(angle), r*sin(angle)
        v = round(tone - .1 - 1.5*b - .85*a + rng.uniform(-.8, .85))
        sprig(x+round(a*w), y+round(b*h), max(1, min(v, 7)))
    for i in range(w//2):
        a = rng.uniform(-.8, .25)
        b = rng.uniform(-.93, -.3)
        u = x+round(a*w)
        v = y+round(b*h)
        color = min(8, tone+rng.choice([1, 1, 2]))
        draw.line((u, v, u+1, v), GREENS[color])
    for i in range(w//3):
        a = rng.uniform(-.9, .4)
        b = rng.uniform(-.75, .55)
        u = x + round(a*w)
        v = y + round(b*h)
        value = min(8, tone+round(1.2-b-a))
        draw.line((u-2, v-1, u-1, v-1), GREENS[value])
        draw.line((u+1, v-2, u+2, v-2), GREENS[value])
        draw.point((u, v), GREENS[value-1])
    # Break up the shaded underside with a few drooping leaf clusters.
    for _ in range(w//4):
        dx = rng.randint(-int(.8*w), int(.7*w))
        dy = round(h * (.9-.3*(dx/w)**2))
        sprig(x+dx, y+dy+1, 1)
        sprig(x+dx, y+dy-1, max(2, tone-1))


def trunk(canvas, rng, offset):
    """Wet bark, roots and moss. Coordinates relative to the trunk base."""
    draw = ImageDraw.Draw(canvas)
    x = canvas.width//2
    y = canvas.height-1

    def path(c, points, width=1):
        draw.line([(x+a, y+b) for a, b in points], c, width, joint="curve")

    forks = [
        (7, [(0, -19), (offset, -26), (-14, -31), (-20, -43), (-28, -46), (-29, -57)]),
        (4, [(-12, -30), (-15, -34), (-25, -35), (-31, -40), (-38, -40), (-40, -47)]),
        (3, [(-22, -33), (-26, -31), (-32, -31), (-35, -34)]),
        (6, [(0, -14), (8+offset, -24), (11+offset, -33), (20, -38), (24, -50)]),
        (4, [(10+offset, -31), (19, -33), (26, -33), (30, -41), (35, -45), (35, -53)]),
        (3, [(4, -18), (17, -25), (19, -29)]),
        (13, [(0, -4), (-1, -12), (offset, -25), (offset-3, -32), (2, -49)]),
        (6, [(1, -12), (7, -5), (12, -3), (16, -4)]),
        (5, [(3, -10), (5, -4), (8, -2), (9, -1)]),
        (6, [(-2, -13), (-6, -6), (-10, -4), (-16, -4)]),
        (4, [(-3, -10), (-2, -5), (-5, -1)]),
    ]
    if offset > 0:
        forks[-1] = (5, [(-3, -10), (-2, -6), (1, -2), (0, 0)])
        forks[-2] = (4, [(-2, -10), (-6, -5), (-9, -4), (-12, -5)])
    if offset == 2:
        forks[-3] = (7, [(2, -13), (6, -6), (9, -4), (12, -2)])
        forks.append((6, [(-2, -10), (-6, -8), (-9, -3), (-12, -2)]))
        forks.append((4, [(-9, -3), (-14, -3), (-17, -4), (-21, -3)]))
    for k in range(3):
        for size, points in forks:
            d = size - k*2
            if d > 0:
                path(WOOD[k], [(a - k//2, b) for a, b in points], d)
    for i in range(-4, 5):
        c = 1 if i < 0 else rng.choice([1, 2])
        path(WOOD[c], [(i+offset-3, -40), (i+offset-2, -32), (i+offset, -24)])
    for i in range(-5, 5):
        c = max(1, min(4, 2+int(i<0)+rng.randint(-1, 1)))
        ty = rng.randint(-13, -6)
        path(WOOD[c], [(i, ty), (i-1, -15), (i+offset, -23), (i+offset-1, -27)])
    for spine in (
        [(-28, -38), (-25, -36), (-18, -36)],
        [(-16, -32), (-8, -28), (-5, -23)],
        [(9+offset, -30), (8+offset, -26), (5, -20)],
        [(1, -17), (3, -11), (11, -5), (14, -5)],
        [(-5, -12), (-7, -7), (-12, -5)],
        [(-3, -12), (-2, -6), (-4, -2)],
    ):
        path(WOOD[3], spine, 2)
    path(WOOD[1], [(-13, -4), (-7, -4), (-5, -7), (-1, -9)])
    path(WOOD[1], [(0, -10), (4, -5), (9, -2)])
    path(WOOD[1], [(-2, -3), (0, -6), (2, -7)])
    path(WOOD[2], [(-12, -4), (-9, -4), (-6, -7), (-7, -10)])
    path(WOOD[2], [(9, -5), (13, -4), (15, -5)])
    for a, b in [(-10, -6), (-4, -8), (8, -6), (-26, -36), (13+offset, -33)]:
        for _ in range(9):
            dx, dy = a+rng.randint(-3, 2), b+rng.randint(-1, 1)
            path(GREENS[rng.randint(2, 5)], [(dx, dy), (dx+1, dy)])


def tree(seed, size, offset, rear, front):
    rng = Random(seed)
    canvas = Image.new("RGBA", size)
    for bough in rear:
        foliage(canvas, rng, *bough)
    trunk(canvas, rng, offset)
    for bough in front:
        foliage(canvas, rng, *bough)
    draw = ImageDraw.Draw(canvas)
    # Hanging sweeps of wet ivy and low suckers on the boughs.
    for a, b, length in [
        (19, -38, 7), (21, -41, 9), (-11, -35, 8), (-32, -36, 5), (-30, -38, 9),
        (-18, -33, 5), (8, -30, 7), (5, -31, 5),
    ]:
        x = canvas.width//2 + a
        y = canvas.height + b
        dx = -1
        for i in range(length):
            if i % 2 == 0:
                dx *= -1
                draw.line((x+dx, y+i, x+2*dx, y+i), GREENS[3])
                draw.point((x+dx, y+i+1), GREENS[1])
            draw.point((x, y+i), GREENS[1])
    # Golden lichen.
    x = canvas.width//2
    y = canvas.height
    lichen = {
        1: [(-6, -15, 4), (-7, -12, 3), (-5, -11, 2)],
        2: [(4, -20, 3), (5, -17, 2)],
        3: [(-4, -9, 2)],
    }
    for dx, dy, w in lichen[seed]:
        draw.line((x+dx, y+dy, x+dx+w, y+dy), WOOD[0])
        draw.line((x+dx, y+dy-1, x+dx+w, y+dy-1), WOOD[4])
        draw.point((x+dx+1, y+dy-1), "#c2935a")
    if seed == 3:
        foliage(canvas, rng, 50, 21, 12, 10, 5)
        foliage(canvas, rng, 73, 22, 11, 9, 5)
    canvas.save(OUT / f"tree{seed}.png")


def bush(seed, size, boughs):
    canvas = Image.new("RGBA", size)
    rng = Random(seed + 200)
    for bough in boughs:
        foliage(canvas, rng, *bough)
    if seed == 2:
        draw = ImageDraw.Draw(canvas)
        for x, y in [(8, 10), (22, 11), (24, 13), (14, 16), (13, 8), (9, 17)]:
            draw.rectangle((x, y, x+1, y+2), "#6e332f")
            draw.line((x, y, x+1, y), "#c5593e")
            draw.point((x, y), "#e9a85a")
    canvas.save(OUT / f"bush{seed}.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    # Each group describes x, y, half-width, half-height and light level.
    tree(1, (108, 120), -3, [
        (27, 71, 17, 14, 3), (74, 72, 18, 15, 2), (49, 62, 31, 20, 2),
    ], [
        (21, 57, 15, 15, 4), (81, 56, 19, 19, 3), (65, 65, 20, 16, 3),
        (35, 41, 21, 20, 4), (78, 35, 17, 16, 4), (40, 64, 18, 13, 4),
        (60, 45, 23, 20, 4), (35, 29, 16, 14, 5), (57, 22, 20, 17, 5),
    ])
    tree(2, (88, 110), 4, [
        (53, 58, 23, 16, 2), (25, 51, 18, 15, 3),
    ], [
        (21, 54, 14, 13, 4), (65, 49, 15, 15, 3), (45, 58, 16, 12, 3),
        (35, 37, 19, 18, 4), (59, 29, 15, 17, 4), (43, 21, 17, 16, 5),
    ])
    tree(3, (104, 104), 2, [
        (28, 52, 20, 13, 2), (67, 51, 17, 15, 2),
    ], [
        (21, 40, 14, 12, 4), (77, 45, 19, 18, 3), (36, 47, 20, 15, 3),
        (59, 41, 17, 14, 4), (73, 27, 16, 15, 4), (44, 26, 22, 18, 5),
    ])
    bush(1, (36, 26), [(21, 15, 11, 8, 3), (11, 15, 7, 6, 4), (15, 11, 8, 7, 5)])
    bush(2, (34, 24), [(12, 13, 9, 8, 4), (22, 13, 8, 8, 3), (19, 10, 7, 5, 4)])
