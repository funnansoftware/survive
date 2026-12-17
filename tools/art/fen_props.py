"""Bake the causeway, trail marker and beacon for Lantern Fen. Requires Pillow."""

from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / "art/props"


def ramp(colors):
    return ["#" + c for c in colors.split()]


WOOD = ramp("1b1d24 302329 453032 583e37 694e41 81614c 957659 af916c c4a87a")
MOSS = ramp("15272a 263c30 39523a 556940 7a8945 a1a755 c8c878")
HEMP = ramp("271f24 583e32 82603a a5804e d5ab65 ffe3a1")
BRASS = ramp("221822 44252a 723827 935128 bd7733 dd9843 f7c763 fff1a8")
STONE = ramp("141c26 212533 303241 434759 565d6a 6b7379 898e88 acaea0 d2c9a6")
PATINA = ramp("16272d 234543 31615c 3d8176 6bad92 a1d6a6")


def moss(d, rng, x, y, size, hang=0):
    """Lichen at a horizontal edge, with occasional hanging strands."""
    for i in range(size):
        px, py = x + rng.randint(-size//2, size//2), y + rng.randint(-1, 1)
        if hang and i % 3 == 0:
            length = rng.randint(2, hang)
            d.line((px, py, px, py+length), MOSS[0], width=2)
            d.line((px, py, px, py+length-1), MOSS[rng.randint(1, 3)])
            d.point((px-1, py+length-2), MOSS[3])
        shade = rng.randint(2, 4)
        d.line((px-1, py+2, px+1, py+2), MOSS[0])
        d.line((px-1, py+1, px+1, py+1), MOSS[shade-1])
        d.line((px-1, py, px, py), MOSS[shade])
        d.point((px-1, py-1), MOSS[shade+1])


def piling(d, x, y, rng):
    # Hewn uprights, end grain and several turns of hand-laid rope.
    top = y - rng.randint(15, 18)
    d.rectangle((x-4, top, x+4, y), WOOD[0])
    d.rectangle((x-3, top+1, x+2, y-1), WOOD[3])
    for i, tone in enumerate([5, 6, 4, 4, 3, 2]):
        d.line((x-3+i, top+2, x-3+i, y-2), WOOD[tone])
    d.ellipse((x-4, top-2, x+4, top+2), WOOD[8], WOOD[0])
    d.ellipse((x-2, top, x+2, top+1), WOOD[4])
    d.point((x, top), WOOD[7])
    d.rectangle((x-5, top+4, x+5, top+9), HEMP[0])
    for j in range(2):
        for i in range(-4, 5):
            h = top+4+j*2+(abs(i) < 4)
            tone = (4 if i < 2 else 3) - (i % 3 == 0)
            d.point((x+i, h), HEMP[tone])
            d.point((x+i, h+1), HEMP[tone-2])
    if rng.random() < 0.68:
        moss(d, rng, x, y-2, 5)


def ropes(d, posts, y, seed):
    rng = Random(seed)
    for a, b in zip(posts, posts[1:]):
        sag = rng.randint(4, 8)
        for x in range(a, b):
            t = (x-a)/(b-a)
            h = y-11+round(4*t*(1-t)*sag)
            d.line((x, h-1, x, h+2), HEMP[0])
            d.point((x, h), HEMP[3+(x % 4 == 0)])
            d.point((x, h+1), HEMP[1+(x % 4 == 1)])
    for x in posts:
        piling(d, x, y, rng)


def bridge():
    deck = Image.new("RGBA", (256, 80))
    d = ImageDraw.Draw(deck)
    rng = Random(434)
    # Thin, broken shadows below the near edge of the beams.
    for i in range(74):
        x = rng.randrange(256)
        y = rng.randint(60, 70)
        d.line((x, y, x+rng.randint(5, 32), y), (10, 18, 28, rng.randint(50, 100)))
    d.rectangle((1, 20, 254, 63), WOOD[0])
    d.rectangle((2, 58, 253, 62), WOOD[1])
    for x in range(0, 256, 8):
        # Sagging edges and splits, light on left bevel, wet boards below.
        top, end = rng.randint(16, 20), rng.randint(58, 61)
        tone = rng.choice([4, 5, 5, 5, 6])
        skew = rng.choice([-1, 0, 0, 1])
        d.rectangle((x, top, x+7, end+2), WOOD[1])
        d.polygon([(x+1, top+1), (x+7, top+1), (x+7+skew, end),
                   (x+1+skew, end)], WOOD[tone])
        d.line((x+1, top+1, x+1+skew, end), WOOD[tone+1])
        d.line((x+1, top+1, x+6, top+1), WOOD[tone+2])
        d.line((x+7, top+2, x+7+skew, end), WOOD[tone-2])
        for _ in range(17):
            y = rng.randint(top+2, end)
            a = x+rng.randint(2, 6)+(skew if y > 37 else 0)
            d.line((a, y, a, min(end, y+rng.randint(1, 9))),
                   WOOD[tone+rng.choice([-2, -1, 1])])
        if rng.random() < .5:
            a, y = x+4, rng.randint(30, 49)
            d.ellipse((a-1, y-2, a+1, y+2), WOOD[tone+1], WOOD[tone-1])
            d.line((a, y-1, a, y+1), WOOD[2])
        for y in (23, 55):
            a = x+rng.randint(2, 5)
            d.rectangle((a, y, a+1, y+1), WOOD[1])
            d.point((a, y), STONE[7])
        for y in (top+1, end):
            a = x+rng.randint(2, 5)
            split = rng.randint(1, 7)*(1 if y < 30 else -1)
            d.line((a, y, a+1, y+split), WOOD[tone-3])
        if rng.random() < .47:
            moss(d, rng, x+4, top+2, rng.randint(3, 8))
        if rng.random() < .58:
            moss(d, rng, x+4, end, rng.randint(4, 9), 8)
    # Post shadows and cast shade under the near rope.
    shadow = Image.new("RGBA", deck.size)
    shade = ImageDraw.Draw(shadow)
    shade.rectangle((0, 52, 255, 59), (19, 16, 26, 44))
    posts = [5, 48, 90, 128, 165, 207, 250]
    for x in posts:
        shade.polygon([(x-4, 19), (x+3, 19), (x+12, 29), (x+7, 30)], (17, 17, 25, 100))
    deck.alpha_composite(shadow)
    for y, seed in [(21, 83), (65, 22)]:
        ropes(d, posts, y, seed)
    # The missing span reveals real water, including ripples and reflections.
    ruined = deck.copy()
    d = ImageDraw.Draw(ruined)
    d.rectangle((96, 0, 159, 79), (0, 0, 0, 0))
    for x, side in [(95, -1), (160, 1)]:
        for y in range(20, 61):
            depth = rng.randrange(4)
            d.line((x, y, x+side*depth, y), (0, 0, 0, 0))
            d.point((x+side*(depth+1), y), WOOD[rng.choice([1, 2, 3, 6])])
        d.line((x+side*3, 9, x+side*2, 25), HEMP[0], width=2)
        d.line((x+side*3, 9, x+side*2, 24), HEMP[3])
        d.line((x+side*4, 55, x+side*2, 67), HEMP[1], width=2)
        d.line((x+side*4, 55, x+side*2, 66), HEMP[3])
    atlas = Image.new("RGBA", (256, 160))
    atlas.paste(deck)
    atlas.paste(ruined, (0, 80))
    return atlas


def sign():
    canvas = Image.new("RGBA", (48, 48))
    d = ImageDraw.Draw(canvas)
    d.ellipse((9, 43, 39, 47), (20, 19, 27, 100))
    d.rectangle((19, 3, 27, 46), WOOD[0])
    for i, k in enumerate([6, 4, 5, 5, 4, 3, 2]):
        d.line((20+i, 4, 20+i, 45), WOOD[k])
    d.line((20, 4, 26, 4), WOOD[8])
    d.line((11, 35, 27, 19), WOOD[0], 5)
    d.line((11, 35, 27, 19), WOOD[4], 3)
    d.line((10, 34, 26, 18), WOOD[6])
    for y in (8, 30):
        d.rectangle((18, y, 28, y+3), HEMP[0])
        for i in range(9):
            d.point((19+i, y+1), HEMP[3+(i % 2)])
            d.point((19+i, y+2), HEMP[1+(i % 2)])
    d.polygon([(3, 12), (35, 12), (45, 20), (35, 28), (3, 28)], WOOD[0])
    d.polygon([(4, 13), (35, 13), (43, 20), (35, 26), (4, 26)], WOOD[3])
    d.line((4, 13, 35, 13, 42, 19), WOOD[7])
    d.line((4, 14, 32, 14), WOOD[5])
    d.line((4, 25, 32, 25), WOOD[4])
    d.line((4, 26, 35, 26), WOOD[2])
    for x, y in [(5, 16), (19, 23), (31, 21), (7, 19), (17, 18)]:
        d.line((x, y, x+6, y), WOOD[4])
    for y in (16, 24):
        d.rectangle((21, y, 22, y+1), WOOD[1])
        d.point((21, y), STONE[7])
    d.rectangle((11, 20, 12, 25), HEMP[5])
    for y, w in [(22, 5), (19, 4), (17, 2)]:
        d.polygon([(11, y-3), (11-w, y), (11+w, y)], "#b2db84")
    d.line((25, 20, 38, 20), BRASS[7], 2)
    d.line((33, 16, 38, 20, 33, 24), BRASS[7], 2)
    moss(d, Random(7), 8, 13, 6, 3)
    moss(d, Random(10), 21, 44, 9)
    return canvas


def beacon(lit):
    canvas = Image.new("RGBA", (64, 80))
    d = ImageDraw.Draw(canvas)
    rng = Random(8306)
    amber = BRASS[7] if lit else PATINA[2]
    honey = BRASS[5] if lit else PATINA[1]

    def mirror(x, y, points, tone, width=1):
        for side in (-1, 1):
            axis = 31 if side < 0 else 32
            path = [(axis + (x+u)*side, y+v) for u, v in points]
            d.line(path, tone, width=width)

    def slab(y, half, height):
        left, right = 32-half, 31+half
        end = y+height-1
        d.polygon([(left+3, y), (right-3, y), (right, y+3), (right, end-1),
                   (right-1, end), (left+1, end), (left, end-1), (left, y+3)],
                  STONE[3], STONE[0])
        d.polygon([(left+4, y+1), (right-4, y+1), (right-2, y+3),
                   (left+1, y+3)], STONE[6])
        d.line((left+2, y+3, right-2, y+3), STONE[7])
        d.line((left+1, y+4, left+1, end-1), STONE[5])
        d.line((right-1, y+4, right-1, end-1), STONE[1])
        d.line((left+2, end-1, right-2, end-1), STONE[2])
        for _ in range(half):
            px = rng.randint(left+2, right-3)
            py = rng.randint(y+4, end-1)
            d.line((px, py, px+rng.randrange(3), py), STONE[rng.randint(2, 5)])
        for _ in range(3):
            px = rng.randint(left+4, right-4)
            d.line((px-1, y+1, px+1, y+3, px+1, end), STONE[1])

    d.ellipse((0, 68, 63, 79), (15, 16, 22, 115))
    slab(68, 28, 10)
    slab(62, 22, 10)
    # Stone spire with green bronze inset and gold edges.
    slab(29, 16, 37)
    d.rectangle((19, 32, 44, 62), STONE[1])
    d.rectangle((21, 32, 42, 62), PATINA[1], STONE[0])
    for x in (17, 20, 43, 46):
        d.line((x, 34, x, 60), STONE[5 if x < 21 else 3])
        for y in (42, 53, 59):
            d.point((x, y), STONE[1])
    # Chevron channels radiate from a central lozenge. Lit seams shine through
    # the same channels as the coals flare up.
    for y in (36, 57):
        mirror(1, y, [(0, 0), (5, 0), (8, 3)], PATINA[3])
    for k in [2, 7]:
        mirror(k, 35, [(0, 1), (0, 3), (2, 5)], honey)
        mirror(k, 60, [(0, -1), (0, -3), (2, -5)], honey)
    for size, color in [(11, BRASS[0]), (10, BRASS[5]), (9, BRASS[2]), (8, PATINA[0]),
                        (6, honey), (4, amber), (2, "#fffad8" if lit else PATINA[4])]:
        d.polygon([(31, 47-size), (32, 47-size), (32+size-1, 47), (32, 47+size),
                   (31, 47+size), (31-size+1, 47)], color)
    mirror(1, 39, [(0, 0), (7, 8)], BRASS[6])
    mirror(0, 36, [(0, 0), (0, 5)], amber)
    mirror(0, 53, [(0, 0), (0, 6)], amber)
    mirror(7, 47, [(0, 0), (3, 0)], amber)
    slab(59, 18, 7)
    for x in range(17, 50, 4):
        d.line((x, 63, x, 64), STONE[1])
        d.point((x+1, 63), honey)
    slab(27, 20, 9)
    d.rectangle((18, 32, 45, 34), BRASS[2], BRASS[0])
    d.line((19, 33, 44, 33), BRASS[4])
    for x in range(21, 45, 5):
        d.point((x, 33), amber)
    # Bellied bronze bowl with a flared rim, fluted sides and swept handles.
    d.rectangle((22, 23, 41, 30), BRASS[2], BRASS[0])
    d.line((23, 29, 40, 29), BRASS[5])
    for i, color in enumerate([BRASS[0], BRASS[3], BRASS[1]]):
        d.ellipse((12+i, 7+i, 51-i, 28-i), color)
    for i in (-2, -1, 0, 1, 2):
        x = 32 + i*6
        d.line((x, 15, 32+i*4, 25-abs(i)), BRASS[3], 4)
        d.line((x-1, 16, 31+i*4, 25-abs(i)), BRASS[5 if i < 1 else 4])
        d.point((x-1, 20), BRASS[6])
    for width, tone in ((6, 0), (4, 3), (2, 5)):
        mirror(13, 20, [(0, 0), (5, 0), (10, -6), (10, -11),
                        (8, -14), (6, -11)], BRASS[tone], width)
    mirror(22, 7, [(0, 0), (1, 4)], BRASS[7])
    d.ellipse((11, 7, 52, 19), BRASS[4], BRASS[0])
    d.ellipse((11, 6, 52, 16), BRASS[6], BRASS[0])
    d.ellipse((13, 8, 50, 15), BRASS[2] if lit else STONE[0], BRASS[3])
    for _ in range(36):
        x = rng.randint(16, 47)
        y = rng.randint(10, 13)
        d.rectangle((x-1, y, x+1, y+1), BRASS[rng.randint(4, 7)] if lit else STONE[rng.randint(1, 3)])
    d.line((21, 16, 42, 16), BRASS[7 if lit else 5])
    d.line((26, 18, 36, 18), BRASS[5])
    # Small hanging chains with a crystal drop. Irregular moss softens the plinth.
    for side, length in [(-1, 12), (1, 19)]:
        x = 31+23*side
        for y in range(18, 18+length, 3):
            d.rectangle((x-1, y, x+1, y+2), BRASS[1], BRASS[0])
            d.line((x-1, y, x, y+1), BRASS[5])
        y = 18+length
        d.polygon([(x, y-1), (x+2, y+2), (x, y+6), (x-2, y+2)],
                  amber if lit else PATINA[4], BRASS[1])
    rng.seed(83)
    for cluster in [(17, 30, 7, 10), (47, 32, 4, 5), (46, 59, 5, 6),
                    (15, 66, 9, 6), (50, 71, 7, 5), (8, 75, 7, 0),
                    (28, 76, 5, 0), (55, 76, 7, 0)]:
        moss(d, rng, *cluster)
    return canvas


if __name__ == "__main__":
    bridge().save(OUT / "fen_bridge.png")
    sign().save(OUT / "fen_sign.png")
    frames = Image.new("RGBA", (128, 80))
    frames.paste(beacon(False))
    frames.paste(beacon(True), (64, 0))
    frames.save(OUT / "fen_beacon.png")
