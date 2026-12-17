"""Bake Mosswood firs and Lantern Fen willows with Python 3 and Pillow.

All bough coordinates are relative to the foot of a 128px sprite. The bottom
twelve pixels stay planted when the tree is felled, just like the field oaks.
"""

from math import pi, sin
from random import Random

from PIL import Image, ImageDraw

from grove import OUT, foliage, timber

FIR = ("#0d2128", "#102e32", "#163d3d", "#20524a", "#316754",
       "#488160", "#719e72", "#9fb87e", "#cfdd95")
WILLOW = ("#14272d", "#1b3737", "#264943", "#365d4a", "#52744c",
          "#748e52", "#95a856", "#bace79", "#e1dc8f")


def fir_bough(canvas, rng, x, y, span, drop, tone):
    """A weighted branch with a ragged underside and a rim of lighter tips."""
    draw = ImageDraw.Draw(canvas)
    side = -1 if span < 0 else 1
    extent = max(abs(span), drop)
    lift = rng.uniform(0.15, 0.55)
    knots = []
    for step in range(extent + 1):
        t = step / extent
        u = x + round(t * span)
        v = y + round(drop * (t + lift * sin(pi*t) / 2))
        radius = min(6, extent / 3.7) * (1 - t**1.6) + 1
        knots.append((u, v, radius))
    for u, v, w in knots:
        draw.line((u, v - round(.6*w), u, v + round(.7*w)), FIR[1], width=3)
    # Paired, drooping fans of needles break up the straight edges of a bough.
    for upper in (False, True):
        for i in range(extent, -1, -1):
            u, v, w = knots[i]
            if rng.random() < .25:
                continue
            light = tone + rng.choice([-1, 0, 0, 1])
            for j in range(rng.randint(2, 4)):
                length = rng.uniform(.25, 1.35) * w
                dx = round(side * (length*1.05 + rng.uniform(-2, 1)))
                dy = round(-length*.51 if upper else length)
                a = u + rng.randint(-1, 1)
                level = max(0, min(7, light + (0 if upper else -2) - j % 2))
                draw.line((a, v, a+dx, v+dy), FIR[level], width=rng.choice([1, 2, 2]))
                draw.point((a+dx, v+dy+(-1 if upper else 1)), FIR[level+upper])
    for _ in range(extent // 3):
        u, v, w = rng.choice(knots)
        a = v - round(rng.uniform(.2, .65) * w)
        c = min(8, tone + rng.choice([1, 2, 2]))
        draw.line((u, a, u+2*side, a-1), FIR[c])
        draw.point((u-side, a-2), FIR[c-1])


def fir(index, tiers, limbs):
    rng = Random(9145 + index)
    canvas = Image.new("RGBA", (128, 128))
    # Each tier has branches reaching away from us, then two flanking the
    # trunk, then the nearer boughs that overlap the next tier down.
    for x, h, width, drop, tone in tiers:
        for sign in [-1, 1]:
            fir_bough(canvas, rng, 64+x, 128-h, sign*round(.59*width),
                      round(.37*drop), max(1, tone-2))
    timber(canvas, index + 30, limbs, [(-9, 7), (10, 6), (-4, 11)],
           [(-8, 19, 4), (-8, 16, 2)] if index == 1 else [(4, 24, 4)])
    for x, h, width, drop, tone in tiers:
        for sign in [-1, 1]:
            fir_bough(canvas, rng, 64+x, 128-h,
                      sign * round(width * rng.uniform(.94, 1.08)),
                      drop + rng.randint(-3, 2), tone - (sign > 0) + (sign < 0 and h > 55))
        for j in [-.46, .47, .08]:
            fir_bough(canvas, rng, 64+x, 128-h-1,
                      round(width * (j + rng.uniform(-.17, .17))),
                      round(drop * rng.uniform(.9, 1.25)),
                      tone + rng.choice([-1, 0, 0]) - (j > .4))
    canvas.save(OUT / f"fir{index}.png")


def firs():
    # Tier base, height, branch reach, drop, brightness.
    fir(1, [
        (0, 49, 39, 14, 3), (0, 61, 34, 15, 3),
        (1, 74, 34, 15, 4), (0, 85, 26, 15, 4),
        (-1, 95, 22, 13, 4), (-1, 105, 16, 12, 4),
        (-2, 114, 11, 10, 5), (-1, 121, 5, 9, 5),
    ], [
        [(0, 10, 7), (1, 19, 5), (0, 37, 5), (0, 55, 4), (1, 74, 3),
         (-1, 100, 2), (-2, 120, 0)],
        [(0, 25, 3), (-11, 34, 2), (-19, 35, 1), (-26, 39, 0)],
        [(1, 29, 2), (13, 36, 2), (21, 36, 1), (29, 42, 0)],
        [(3, 20, 2), (9, 23, 1), (12, 27, 0)],
        [(0, 18, 4), (-5, 9, 4), (-10, 5, 2), (-18, 4, 1), (-20, 5, 0)],
        [(2, 17, 4), (6, 9, 3), (13, 5, 2), (19, 4, 0)],
        [(0, 13, 3), (-1, 7, 3), (-5, 3, 1), (-8, 2, 0)],
        [(1, 15, 3), (4, 6, 2), (7, 3, 1), (11, 2, 0)],
    ])
    fir(2, [
        (1, 52, 29, 12, 3), (-1, 70, 30, 15, 4),
        (-3, 81, 23, 14, 4), (-3, 93, 18, 12, 4),
        (-1, 103, 12, 13, 5), (0, 110, 5, 8, 5),
    ], [
        [(0, 10, 6), (-1, 19, 5), (2, 39, 4), (1, 54, 4), (-3, 78, 3),
         (-3, 94, 1), (0, 110, 0)],
        [(2, 30, 2), (-8, 38, 2), (-18, 41, 1), (-25, 46, 0)],
        [(3, 34, 2), (14, 39, 1), (17, 46, 0)],
        [(1, 23, 2), (-8, 29, 1), (-10, 34, 0)],
        [(-6, 28, 1), (-12, 29, 0)],
        [(-1, 16, 4), (-6, 9, 3), (-9, 5, 2), (-15, 5, 1), (-18, 4, 0)],
        [(2, 15, 4), (6, 8, 4), (10, 6, 2), (16, 5, 0)],
        [(1, 14, 3), (-2, 5, 2), (-6, 2, 0)],
        [(1, 12, 3), (4, 5, 2), (8, 2, 0)],
    ])


def curtain(canvas, rng, x, y, w, drop, tone):
    """Loose willow fronds. Each strand sways out from the crown then back."""
    draw = ImageDraw.Draw(canvas)
    for j in range(-w, w+1, 2):
        if rng.random() < .17:
            continue
        t = j / w
        length = min(111-y, round(drop * (1 - .33*t*t) * rng.uniform(.53, 1.15)))
        spread = round(t * rng.uniform(2, 5))
        phase = rng.random() * pi
        color = tone + rng.choice([-1, 0, 0, 1]) - round(t*.65)
        for i in range(length):
            s = i / length
            dx = j + round(spread * sin(s*2.14) + .87 * sin(s*6 + phase))
            u, v = x+dx, y+i
            level = min(6, max(1, round(color - 1.7*s + .93*sin(i/4 + phase))))
            draw.point((u, v), WILLOW[level-1])
            if (i+j) % 3 == 0:
                side = 1 if (i+j) % 6 else -1
                light = level + rng.choice([0, 0, 1])
                draw.line((u, v, u+side, v+2), WILLOW[light])
                draw.point((u+side, v+3), WILLOW[level-1])
                if rng.random() < .20:
                    draw.point((u+side, v+1), WILLOW[light+1])


def willow(index, rear, limbs, front, moss, shelves):
    rng = Random(303 + index)
    canvas = Image.new("RGBA", (128, 128))

    def crown(groups):
        for x, h, width, height, drop, tone in groups:
            u, v = 64+x, 128-h
            curtain(canvas, rng, u, v, width-2, drop, tone)
            foliage(canvas, rng, u, v, width, height, tone, WILLOW)

    crown(rear)
    timber(canvas, index + 40, limbs, moss, shelves)
    if index == 2:
        curtain(canvas, Random(302), 62, 64, 7, 28, 2)
    crown(front)
    canvas.save(OUT / f"willow{index}.png")


def willows():
    # A broad old willow with low forks over the water. Canopy coordinates
    # give each tuft's midpoint, radii, hanging length and base tone.
    willow(1, [
        (-33, 55, 14, 9, 29, 2), (29, 52, 18, 10, 29, 2),
        (-5, 59, 25, 14, 28, 2), (-25, 71, 19, 13, 33, 3),
    ], [
        [(0, 11, 7), (2, 21, 7), (-6, 33, 7), (-8, 44, 6),
         (-1, 56, 4), (-6, 72, 3), (1, 87, 0)],
        [(-3, 26, 4), (-11, 37, 5), (-27, 45, 3), (-35, 55, 2), (-45, 58, 0)],
        [(-20, 42, 2), (-31, 43, 2), (-40, 47, 1), (-42, 53, 0)],
        [(-8, 38, 4), (-15, 49, 3), (-26, 56, 3), (-31, 66, 1), (-39, 72, 0)],
        [(-5, 35, 4), (7, 48, 4), (16, 61, 3), (28, 65, 1), (39, 64, 0)],
        [(0, 25, 4), (7, 34, 4), (20, 39, 3), (29, 48, 2), (41, 53, 1), (49, 50, 0)],
        [(19, 39, 2), (29, 40, 1), (37, 45, 1), (45, 45, 0)],
        [(6, 35, 3), (11, 45, 2), (17, 49, 1), (18, 57, 0)],
        [(-1, 16, 5), (-6, 8, 4), (-16, 5, 2), (-21, 6, 1), (-26, 3, 0)],
        [(2, 16, 4), (8, 8, 3), (18, 4, 2), (23, 6, 1), (25, 4, 0)],
        [(-2, 20, 3), (-7, 9, 3), (-13, 8, 2), (-19, 9, 0)],
        [(1, 15, 3), (0, 7, 3), (-4, 4, 2), (-9, 2, 0)],
        [(3, 17, 3), (5, 8, 3), (10, 3, 1), (15, 2, 0)],
    ], [
        (41, 57, 12, 9, 36, 3), (-42, 59, 13, 10, 41, 4),
        (23, 62, 15, 13, 25, 3), (-20, 67, 18, 12, 31, 4),
        (-5, 58, 11, 9, 23, 3), (32, 71, 16, 10, 34, 4),
        (-35, 72, 15, 11, 28, 4), (5, 71, 23, 11, 26, 4),
        (17, 81, 19, 13, 28, 4), (-17, 80, 20, 12, 29, 5),
        (-6, 91, 17, 12, 27, 5),
    ], [(-13, 7), (1, 10), (13, 6), (-25, 47), (12, 39), (-8, 37)],
        [(-7, 16, 4), (-7, 13, 2), (4, 22, 4)])

    # A shorter willow whose twisted trunk turns back toward the light.
    willow(2, [
        (26, 49, 12, 9, 22, 2), (-26, 56, 12, 9, 25, 2),
        (11, 68, 18, 12, 22, 2),
    ], [
        [(0, 10, 7), (-3, 19, 6), (1, 27, 6), (11, 35, 5), (14, 45, 5),
         (7, 59, 4), (11, 73, 2), (1, 88, 1)],
        [(-1, 21, 5), (-6, 32, 4), (-18, 40, 3), (-26, 53, 2), (-37, 58, 1)],
        [(-16, 39, 3), (-26, 40, 2), (-32, 45, 1), (-40, 49, 0)],
        [(-6, 31, 2), (-8, 44, 2), (-4, 53, 1), (-8, 68, 0)],
        [(6, 31, 3), (16, 34, 3), (24, 42, 2), (37, 44, 1), (43, 51, 0)],
        [(12, 42, 3), (22, 52, 3), (34, 55, 1), (44, 53, 0)],
        [(9, 36, 3), (5, 45, 2), (-3, 51, 2), (-7, 62, 0)],
        [(0, 13, 5), (8, 8, 3), (13, 5, 2), (21, 4, 0)],
        [(-3, 15, 4), (-8, 8, 3), (-16, 6, 2), (-20, 3, 0)],
        [(-2, 14, 4), (-3, 6, 3), (-10, 2, 0)],
        [(0, 14, 3), (2, 7, 2), (9, 2, 0)],
    ], [
        (-35, 55, 11, 8, 36, 4), (40, 62, 11, 8, 33, 3),
        (31, 56, 12, 8, 27, 3), (-23, 57, 11, 7, 19, 3),
        (29, 67, 13, 10, 31, 4), (11, 67, 10, 8, 21, 3),
        (-13, 68, 11, 10, 27, 4), (-2, 74, 13, 9, 32, 4),
        (20, 81, 17, 12, 27, 4), (5, 88, 14, 11, 22, 5),
    ], [(-9, 7), (8, 7), (13, 37), (-18, 42)], [(1, 19, 5), (2, 16, 2)])


if __name__ == "__main__":
    firs()
    willows()
