"""Draw the field's pixel-art trees from layered, hand-placed boughs.

Run with Python 3 and Pillow to regenerate the trees and bushes in art/grove.
The game loads only the finished sprites.
"""

from math import cos, pi, sin
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / "art/grove"
# Deepest shade to sunlit sage.
GREENS = ["#12272a", "#193936", "#23463f", "#315444", "#466848",
          "#5b784f", "#749055", "#99ac68", "#bed282"]
OLIVE = ["#182b29", "#233b31", "#354e38", "#4c6039", "#69763f",
         "#889047", "#a7a34e", "#c6b45f", "#ddcc7d"]
WOOD = ["#152326", "#30292a", "#47362e", "#654937", "#815e40", "#a27b4e"]
# Each leaf spray has a lit upper edge (#) and a darker underside (o).
SPRIGS = [
    ("  ##   ", "###o## ", " #ooo##", "  o #o ", "     o "),
    ("    ## ", " ##o##o", "##o#ooo", "oo oo  "),
    ("  #   ", " ## ##", "###o#o", " oooo ", "   o  "),
    ("  ##  ", "##oo##", "o##oo ", " oo   "),
    ("##  ", "o###", " oo#"),
]


def foliage(canvas, rng, x, y, w, h, tone, palette=GREENS):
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
                               palette[color - (p == "o")])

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
        oval(x+a, y+b+1, rx, ry, palette[0])
    for a, b, rx, ry in lobes:
        oval(x+a, y+b, rx, ry, palette[1])
    for i in range(w):
        a, b, rx, ry = rng.choice(lobes)
        sprig(x+a + rng.randint(-rx, rx), y+b + rng.randint(-ry, ry), 1)
    for a, b, rx, ry in lobes:
        oval(x+a, y+b-1, rx, max(1, ry-1), palette[max(1, tone-3)])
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
        draw.line((u, v, u+1, v), palette[color])
    for i in range(w//3):
        a = rng.uniform(-.9, .4)
        b = rng.uniform(-.75, .55)
        u = x + round(a*w)
        v = y + round(b*h)
        value = min(8, tone+round(1.2-b-a))
        draw.line((u-2, v-1, u-1, v-1), palette[value])
        draw.line((u+1, v-2, u+2, v-2), palette[value])
        draw.point((u, v), palette[value-1])
    # Break up the shaded underside with a few drooping leaf clusters.
    for _ in range(w//4):
        dx = rng.randint(-int(.8*w), int(.7*w))
        dy = round(h * (.9-.3*(dx/w)**2))
        sprig(x+dx, y+dy+1, 1)
        sprig(x+dx, y+dy-1, max(2, tone-1))


def timber(canvas, seed, limbs, moss, shelves):
    """Taper from the roots into the crown. Each point is (x, height, radius)."""
    draw = ImageDraw.Draw(canvas)
    x, y = canvas.width // 2, canvas.height
    rng = Random(250 + seed)

    def line(color, *points):
        draw.line([(x + a, y - b) for a, b in points], color)

    def stroke(limb, inset, color, shift):
        # Sampling along each limb lets the wood narrow smoothly into a twig.
        for (a, b, r), (u, v, s) in zip(limb, limb[1:]):
            steps = max(abs(u - a), abs(v - b))
            for i in range(steps + 1):
                t = i / steps
                width = r + (s - r) * t
                radius = round(width * inset)
                if inset < 1 and radius >= round(width):
                    continue
                cx = x + round(a + (u - a) * t - width * shift)
                cy = y - round(b + (v - b) * t + width * shift * .6)
                if radius:
                    draw.ellipse((cx-radius, cy-radius, cx+radius, cy+radius), color)
                else:
                    draw.point((cx, cy), color)

    # Give the whole skeleton a shared silhouette. Let the lit ridges of
    # individual limbs overlap inside it, especially where the trunk forks.
    for limb in limbs:
        stroke(limb, 1, WOOD[0], 0)
    for limb in limbs:
        stroke(limb, .74, WOOD[1], 0)
        stroke(limb, .50, WOOD[2], .19)
        stroke(limb, .24, WOOD[3], .35)
        # Split the travelling highlight into irregular bark scales.
        for (a, b, r), (u, v, s) in zip(limb, limb[1:]):
            if r < 2:
                continue
            for i in range(2 * r):
                offset = rng.uniform(-.6, .46)
                light = rng.choice([2, 4, 4, 5]) if offset < -.14 else rng.choice([1, 2])
                start = rng.random() * .7
                end = min(1, start + rng.uniform(.1, .45))
                line(WOOD[light], *[
                    (round(a + (u - a) * t + offset * (r + (s - r) * t)),
                     round(b + (v - b) * t - offset * (r + (s - r) * t) * .6))
                    for t in (start, end)
                ])

    # Short shelves of bracket fungus and lichen on the rainward face.
    for a, b, w in shelves:
        line(WOOD[0], (a, b), (a+w, b))
        line("#a57442", (a, b+1), (a+w, b+1))
        line("#d3a25f", (a+1, b+2), (a+w-1, b+2))
    for a, b in moss:
        for _ in range(8):
            u, v = a + rng.randint(-3, 2), b + rng.randint(-1, 2)
            line(GREENS[1], (u, v-1), (u+2, v-1))
            line(GREENS[rng.randint(2, 5)], (u, v), (u+1, v))
            if rng.random() < .25:
                draw.point((x+u, y-v-1), GREENS[6])


def tree(seed, rear, limbs, front, moss, shelves, ivy, palette=GREENS):
    """Layer the lower sprays across the forks and the upper ones behind them."""
    rng = Random(seed)
    canvas = Image.new("RGBA", (128, 128))

    def crown(groups):
        for x, height, w, h, tone in groups:
            foliage(canvas, rng, 64 + x, 128 - height, w, h, tone, palette)

    crown(rear)
    timber(canvas, seed, limbs, moss, shelves)
    crown(front)
    draw = ImageDraw.Draw(canvas)
    for a, b, length in ivy:
        x, y = 64 + a, 128 - b
        for i in range(length):
            if i % 2 == 0:
                dx = 1 if i % 4 else -1
                draw.line((x+dx, y+i, x+2*dx, y+i), palette[3])
                draw.point((x+dx, y+i+1), palette[1])
            draw.point((x, y+i), palette[1])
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
    # Boughs are (x, height above roots, half-width, half-height, light).
    # A heavy, spreading oak with a low fork and mossy buttress roots.
    tree(1, rear=[
        (-27, 49, 17, 14, 3), (20, 48, 18, 15, 2), (-5, 58, 31, 20, 2),
    ], limbs=[
        [(0, 10, 7), (-1, 16, 6), (-5, 26, 6), (-3, 38, 5), (-7, 53, 3), (4, 73, 1)],
        [(-4, 21, 4), (-10, 29, 4), (-19, 34, 3), (-25, 46, 2), (-31, 56, 1)],
        [(-16, 33, 2), (-29, 34, 2), (-39, 40, 1), (-42, 50, 0)],
        [(-4, 30, 3), (-13, 42, 2), (-12, 55, 1)],
        [(2, 16, 4), (5, 24, 4), (14, 31, 3), (18, 43, 2), (28, 54, 1)],
        [(12, 30, 2), (25, 33, 2), (34, 42, 1), (37, 52, 0)],
        [(0, 14, 5), (6, 8, 4), (12, 5, 2), (17, 6, 1), (21, 4, 0)],
        [(-3, 16, 4), (-7, 8, 4), (-13, 5, 2), (-19, 5, 1), (-23, 3, 0)],
        [(1, 14, 3), (2, 8, 3), (6, 4, 2), (12, 2, 0)],
        [(-3, 11, 3), (-3, 7, 3), (-6, 3, 1), (-10, 2, 0)],
    ], front=[
        (-33, 63, 15, 15, 4), (27, 64, 19, 19, 3), (11, 55, 20, 16, 3),
        (-19, 79, 21, 20, 4), (24, 85, 17, 16, 4), (-14, 56, 18, 13, 4),
        (6, 75, 23, 20, 4), (-19, 91, 16, 14, 5), (3, 98, 20, 17, 5),
        (-32, 45, 9, 7, 3), (25, 42, 11, 7, 3), (-7, 42, 10, 6, 3),
        (-20, 37, 5, 3, 3), (15, 36, 5, 4, 2),
    ], moss=[(-11, 7), (-5, 10), (11, 6), (-21, 35), (13, 33)],
        shelves=[(-8, 16, 4), (-8, 13, 2)], ivy=[(-28, 38, 10), (-25, 40, 8), (18, 39, 9), (-9, 40, 8)])

    # Narrow crown and a leaning trunk with staggered forks.
    tree(2, rear=[
        (9, 52, 23, 16, 2), (-19, 59, 18, 15, 3),
    ], limbs=[
        [(0, 9, 6), (1, 17, 5), (7, 29, 5), (6, 39, 4), (11, 54, 2), (7, 78, 1)],
        [(5, 23, 3), (-4, 31, 3), (-14, 35, 2), (-22, 45, 1), (-23, 57, 0)],
        [(-11, 34, 2), (-21, 35, 1), (-29, 41, 1), (-32, 49, 0)],
        [(7, 33, 3), (18, 39, 3), (21, 51, 2), (28, 59, 1)],
        [(17, 39, 2), (26, 41, 1), (33, 49, 0)],
        [(6, 38, 2), (-3, 48, 2), (-5, 64, 1)],
        [(2, 15, 4), (-4, 8, 4), (-10, 5, 2), (-17, 5, 0)],
        [(4, 13, 3), (6, 7, 3), (14, 4, 1), (17, 4, 0)],
        [(-1, 10, 3), (0, 5, 2), (-3, 2, 1)],
        [(3, 8, 2), (6, 4, 1), (12, 2, 0)],
    ], front=[
        (-23, 56, 14, 13, 4), (21, 61, 15, 15, 3), (1, 52, 16, 12, 3),
        (-9, 73, 19, 18, 4), (15, 81, 15, 17, 4), (-1, 89, 17, 16, 5),
        (-20, 42, 9, 6, 3), (15, 46, 8, 8, 3), (24, 45, 6, 4, 3),
        (-9, 38, 5, 4, 3),
    ], moss=[(-9, 7), (7, 8), (-12, 36), (22, 42)],
        shelves=[(5, 20, 3), (6, 17, 2)], ivy=[(-18, 40, 10), (23, 44, 6), (8, 43, 9)])

    # Broad, squat crown. The heavy right fork sweeps out over a lower branch.
    tree(3, rear=[
        (-24, 52, 20, 13, 2), (15, 53, 17, 15, 2),
    ], limbs=[
        [(0, 10, 7), (2, 16, 6), (-1, 27, 6), (-5, 33, 5), (-4, 55, 3), (-14, 69, 1)],
        [(-1, 18, 4), (-12, 26, 4), (-17, 36, 3), (-25, 42, 2), (-27, 54, 1)],
        [(-12, 27, 2), (-25, 29, 2), (-32, 35, 1), (-38, 49, 0)],
        [(1, 21, 4), (4, 28, 4), (12, 34, 3), (22, 38, 2), (30, 49, 1), (38, 53, 0)],
        [(10, 34, 3), (14, 45, 2), (9, 61, 1)],
        [(4, 17, 2), (13, 23, 2), (21, 25, 1), (27, 33, 1), (28, 42, 0)],
        [(-2, 14, 4), (-7, 9, 4), (-12, 5, 2), (-19, 4, 1), (-22, 5, 0)],
        [(4, 13, 4), (7, 7, 3), (12, 5, 2), (19, 4, 0)],
        [(-1, 12, 3), (0, 7, 3), (-4, 4, 2), (-8, 2, 0)],
        [(2, 12, 2), (2, 6, 2), (6, 3, 1), (9, 2, 0)],
    ], front=[
        (-31, 64, 14, 12, 4), (25, 59, 19, 18, 3), (-16, 57, 20, 15, 3),
        (7, 63, 17, 14, 4), (21, 77, 16, 15, 4), (-8, 78, 22, 18, 5),
        (-2, 83, 12, 10, 5), (21, 82, 11, 9, 5), (-24, 40, 13, 8, 3),
        (29, 42, 12, 9, 3), (4, 45, 11, 7, 3), (20, 38, 6, 5, 3),
        (-10, 39, 6, 5, 3),
    ], moss=[(-8, 8), (-14, 6), (11, 6), (-16, 30), (15, 36)],
        shelves=[(-6, 12, 3)], ivy=[(-30, 36, 9), (-17, 35, 7), (25, 39, 9), (28, 38, 6)])

    # Wind-bent tree in early autumn. Leave windows between the leaf sprays
    # so the bare twigs and the changes of direction in the trunk read clearly.
    tree(4, rear=[
        (-28, 66, 7, 4, 3), (28, 73, 8, 5, 3), (7, 96, 11, 6, 3),
    ], limbs=[
        [(0, 9, 6), (-3, 17, 5), (-1, 27, 5), (7, 39, 4), (9, 50, 4),
         (3, 61, 3), (5, 76, 3), (14, 88, 2), (13, 97, 1), (23, 106, 0)],
        [(1, 30, 3), (-6, 42, 3), (-19, 49, 2), (-24, 60, 2), (-33, 67, 1), (-33, 76, 0)],
        [(-16, 48, 2), (-27, 48, 1), (-37, 54, 1), (-41, 64, 0)],
        [(-29, 49, 1), (-39, 46, 0), (-46, 49, 0)],
        [(-23, 59, 1), (-20, 67, 1), (-23, 76, 0)],
        [(-6, 42, 2), (-7, 52, 1), (-15, 61, 0)],
        [(8, 47, 3), (17, 55, 3), (29, 58, 2), (35, 70, 1), (46, 78, 0)],
        [(27, 58, 1), (39, 57, 1), (46, 62, 0)],
        [(17, 55, 2), (20, 68, 1), (30, 79, 0)],
        [(39, 57, 1), (47, 54, 0), (51, 55, 0)],
        [(44, 55, 0), (46, 50, 0), (50, 48, 0)],
        [(34, 68, 1), (44, 71, 0), (50, 78, 0)],
        [(19, 64, 1), (15, 70, 0), (16, 77, 0)],
        [(3, 63, 2), (-8, 70, 2), (-15, 83, 1), (-22, 87, 1), (-24, 94, 0)],
        [(-10, 74, 1), (-9, 87, 1), (-2, 97, 0)],
        [(-14, 82, 1), (-28, 80, 0), (-34, 84, 0)],
        [(5, 76, 2), (3, 89, 1), (-2, 101, 0)],
        [(-20, 81, 1), (-27, 89, 0), (-27, 96, 0)],
        [(-33, 70, 1), (-41, 76, 0), (-42, 82, 0), (-40, 86, 0)],
        [(-42, 80, 0), (-48, 82, 0), (-50, 85, 0)],
        [(-39, 46, 0), (-44, 44, 0), (-50, 45, 0)],
        [(13, 86, 1), (27, 90, 1), (34, 98, 0)],
        [(-2, 13, 4), (-8, 7, 3), (-14, 5, 1), (-18, 6, 0)],
        [(0, 16, 3), (4, 9, 3), (10, 6, 2), (16, 5, 1), (19, 3, 0)],
        [(-1, 11, 3), (0, 5, 2), (3, 3, 1), (9, 2, 0)],
        [(-3, 10, 2), (-4, 5, 2), (-10, 2, 0)],
    ], front=[
        (-40, 60, 8, 5, 4), (-30, 71, 10, 6, 4), (-12, 57, 7, 4, 3),
        (39, 78, 10, 6, 4), (43, 62, 5, 3, 3), (21, 74, 8, 5, 4),
        (-24, 92, 10, 7, 5), (-9, 87, 8, 5, 4), (29, 97, 8, 5, 4),
        (6, 104, 13, 9, 5), (18, 108, 9, 6, 5), (2, 67, 5, 3, 3),
        (-46, 83, 4, 2, 4), (46, 76, 5, 3, 4), (27, 57, 4, 2, 3),
    ], moss=[(-11, 7), (8, 7), (-5, 12), (-17, 50), (19, 57), (5, 43)],
        shelves=[(-8, 21, 4), (-8, 18, 3), (8, 40, 2)],
        ivy=[(-25, 68, 7), (23, 73, 7), (-9, 56, 7)], palette=OLIVE)

    bush(1, (36, 26), [(21, 15, 11, 8, 3), (11, 15, 7, 6, 4), (15, 11, 8, 7, 5)])
    bush(2, (34, 24), [(12, 13, 9, 8, 4), (22, 13, 8, 8, 3), (19, 10, 7, 5, 4)])
