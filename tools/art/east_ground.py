"""Eastern extension of the field. Run field.py to bake both halves together."""
from random import Random

import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import CubicSpline, PchipInterpolator

START, END, H = 1440, 2960, 900
W = END - START
Y, X = np.mgrid[0:H, START:END].astype('f')


def spline(x, y, v):
    return CubicSpline(x, y, bc_type='natural')(v).astype('f')


def palette(colors, value):
    ramp = np.array([tuple(bytes.fromhex(c)) for c in colors.split()], np.uint8)
    return ramp[np.clip(value, 0, len(ramp)-1).astype(int)]


def islands(features):
    """Positive inside, in foreshortened vertical pixels."""
    d = np.full_like(X, -100)
    for x, y, w, h in features:
        area = np.s_[max(y-h-30, 0):y+h+30, max(x-w-START-70, 0):x+w-START+70]
        lobe = h*(1-np.hypot((X[area]-x)/w, (Y[area]-y)/h))
        d[area] = np.maximum(d[area], lobe)
    return d


def landforms(noise):
    # The main road from the crossroads arrives between two marshes.
    main = PchipInterpolator([1440, 1500, 1700, 1880, 2080, 2240, 2820, 2960],
                             [315, 300, 390, 465, 405, 405, 405, 448])(X).astype('f')
    north = Y-spline([1440, 1540, 1650, 1780, 1900, 2040, 2140, 2240, 2960],
                     [360, 314, 183, 136, 171, 284, 405, 500, 520], X)
    south = X-spline([0, 300, 410, 540, 640, 785, 900],
                     [1660, 1690, 1720, 1670, 1710, 1930, 2010], Y)
    strand = X-spline([0, 170, 300, 405, 590, 740, 900],
                      [2330, 2410, 2280, 2310, 2230, 2380, 2290], Y)
    minor = np.minimum.reduce([abs(north)+np.maximum(1540-X, 0)+np.maximum(X-2140, 0),
                               abs(south)*.75+np.maximum(390-Y, 0), abs(strand)*.8])
    road = abs(Y-main) - np.maximum(0, 1630-X)/10
    clearing = islands([(2800, 405, 110, 66)])
    distance = np.minimum.reduce([road-30, minor-13, -clearing+5])
    rut = abs(abs(Y-main + noise(42, 14)*1.4)-16-np.maximum(0, 1600-X)/40)

    pools = islands([(1670, 237, 74, 24), (1733, 259, 57, 32), (1780, 244, 37, 16),
                     (1915, 645, 88, 35), (1845, 624, 54, 21), (1808, 607, 47, 16),
                     (2030, 60, 96, 35), (1540, 772, 60, 20), (1540, 483, 38, 14),
                     (2230, 463, 64, 20), (2190, 465, 36, 11), (2160, 290, 76, 22),
                     (2218, 258, 61, 26), (2120, 590, 69, 32),
                     (2180, 640, 45, 30), (2140, 619, 44, 28), (2168, 819, 64, 32)])
    # The fen is a braided channel. A shelf of higher ground snakes between
    # shallows, carrying a narrow footpath north and south along the near bank.
    spine = spline([0, 100, 200, 315, 405, 540, 650, 768, 900],
                   [2610, 2520, 2470, 2540, 2528, 2432, 2470, 2590, 2560], Y)
    channel = (126+25*np.sin(Y/39)+noise(78, 60)*43-abs(X-spine))*.55
    marsh = islands([(2340, 68, 140, 56), (2406, 132, 125, 45), (2280, 295, 76, 50),
                     (2830, 190, 206, 62), (2750, 232, 150, 67), (2940, 30, 112, 60),
                     (2290, 538, 157, 39), (2423, 640, 116, 57), (2520, 796, 231, 48),
                     (2620, 535, 152, 68), (2790, 620, 197, 36), (2880, 549, 119, 57),
                     (2810, 750, 134, 70), (2938, 839, 173, 60), (2190, 890, 75, 61)])
    banks = islands([(2480, 171, 81, 29), (2595, 301, 61, 30), (2762, 182, 96, 38),
                     (2420, 552, 86, 21), (2547, 627, 81, 34), (2645, 497, 47, 16),
                     (2712, 764, 95, 35), (2915, 550, 53, 21)])
    dry = islands([(x, y, 22, 16) for x, y in [(1580, 282), (2050, 374), (2368, 371),
                   (2676, 371), (1720, 356), (1880, 424), (2125, 368), (2252, 359)]])
    depth = np.maximum.reduce([pools, channel, marsh])
    depth += noise(42, 16)*4+noise(8, 6)*2.5+noise(3, 2)*1.1
    depth = np.minimum.reduce([depth, -banks+noise(28, 12)*4+noise(6, 3)*1.8,
                               0.75*abs(strand)-17+noise(18, 11)*3, -clearing])
    clay = islands([(1600, 585, 54, 19), (1850, 505, 73, 18), (1960, 324, 71, 26),
                    (1820, 71, 78, 31), (2170, 140, 62, 20), (2188, 472, 77, 28),
                    (2070, 735, 108, 24), (2296, 700, 87, 34), (2340, 231, 73, 31),
                    (2840, 508, 85, 31), (2665, 682, 143, 26), (2820, 74, 88, 19),
                    (2700, 868, 92, 26), (2945, 323, 89, 37)])
    clay += noise(11, 5)*2.7+noise(5, 2)*1.3
    # Match both abutments exactly under the walk. Soften the channel edges
    # outside the deck. Clamp near the eight permanent tree and lamp sites.
    cross = (128 - abs(X-2527.5))*.55
    weight = np.clip((65-abs(Y-405))/42, 0, 1)*np.clip((245-abs(X-2528))/90, 0, 1)
    depth = depth*(1-weight) + cross*weight
    depth = np.minimum(depth, -dry)
    clay = np.minimum.reduce([clay, road-24, -dry, -clearing, -depth-5])
    return distance, rut, depth, clay


def extend(out, west, west_water, west_mud, west_meadow):
    rng = np.random.default_rng(317)

    def noise(w, h):
        data = rng.standard_normal((H//h+1, W//w+1)).astype('f')
        return np.array(Image.fromarray(data).resize((W, H), Image.Resampling.BICUBIC))

    road, rut, depth, clay = landforms(noise)
    water = depth > 0
    mud = clay > 0
    rough, grain, fleck = noise(6, 4), noise(3, 2), noise(2, 1)
    cloud = noise(119, 83) + noise(49, 32)*.57
    light = cloud*.59+noise(18, 10)*.52+rough*.47+grain*.28+fleck*.21
    fen = X+noise(54, 45)*56+rough*6+grain*3 > 2190
    lane = road + noise(40, 23)*4 + noise(14, 6)*2.7 + rough*1.7 + grain*1.1
    woodland = (lane > 0) & (depth < -5+rough+grain) & (clay < -4+rough)
    woodland &= (noise(32, 16)+rough*.43+cloud*.26 < 1.55)
    meadow = woodland & ~water & ~mud
    masks = {"water": (west_water, water), "mud": (west_mud, mud), "meadow": (west_meadow, meadow)}
    for name, parts in masks.items():
        Image.fromarray(np.hstack(parts).astype(np.uint8)*255).save(out/f"{name}.png")
    paint(out, west, noise, meadow, fen, lane, rut, depth, clay, rough, grain, fleck, light)


def paint(out, west, noise, meadow, fen, lane, rut, depth, clay, rough, grain, fleck, light):
    """Paint the surfaces, then scatter small native-pixel flora on top."""
    water, mud = depth > 0, clay > 0
    moss = palette("10292a 16332c 204132 2a5039 3a5c3c 526f41 738347 96a455", light+3.4)
    peat = palette("192f2e 243c37 324638 44583c 536543 687749 7e894d aba864", light+3.15)
    moss[fen] = peat[fen]
    # Leaves and soft old pine needles collect in winding patches at the
    # edge of the trail. Narrow strips of damp track reflect the rain.
    ruts = np.clip(1-rut/5+grain*.16, 0, 1)
    duff = noise(59, 27)+noise(21, 11)*.44+rough*.23
    index = light*.8+noise(8, 2)*.34+fleck*.17-ruts*1.55
    index += np.clip(-lane/18, 0, 1)*1.22
    soil = palette("29272a 382f2a 49352d 574033 6c4937 815a3d 986b49 b2865e", 3.2+index)
    muck = palette("212829 312f2c 3d3731 4b4033 604e3c 745d45 8f7050 ad8866", 3.45+index)
    soil[fen] = muck[fen]
    # Lighter soil from the meadow gradually gives way to rusty pine litter
    # and dark green moss. Use an irregular colour boundary at the join.
    transition = X-START+noise(45, 43)*22+rough*6+grain*3
    grass = palette("1c3430 244136 304d38 3f5c3e 536e43 67804b 829352 99a95f", light+3.7)
    damp = np.clip(1-(X-START+rough*8)/56, 0, 1)*np.clip(2-abs(Y-310)/55, 0, 1)
    dirt = palette("292b2a 373231 493b32 574337 684f3f 795d48 8f7155 a48360", index+3.35-damp)
    warm = np.clip(transition/120, 0, 1)[:, :, None]
    soil = (dirt*(1-warm)+soil*warm).astype(np.uint8)
    moss = (grass*(1-warm)+moss*warm).astype(np.uint8)
    duff -= np.clip(1-transition/102, 0, 1)*2
    soil[(ruts > .72) & (noise(16, 3) > .7)] = (83, 76, 65)
    soil[(ruts > .77) & (noise(8, 2) > 1.4)] = (106, 101, 86)
    field = np.where(meadow[:, :, None], moss, soil)
    needles = (duff > .84) & meadow & ~fen
    litter = palette("242c27 312d28 44382c 553e30 6b5133 805b38 986c3e", 3.05+index)
    field[needles] = litter[needles]

    silver = noise(61, 29)+noise(23, 12)*.57+noise(17, 2)*.33
    slime = palette("302e2a 40362f 493e34 514639 615141 6e5e50 7f7262 938777",
                    3.9+light*.45+rough*.42+grain*.31+silver*.51)
    glaze = np.clip((clay+rough*.8+grain*.5+1.5)/6, 0, 1)[mud, None]
    field[mud] = field[mud]*(1-glaze)+slime[mud]*glaze
    # Saturated shallows and horizontal bands of broken sky. The upper
    # banks have a dark lip, the bottom edge catches light on the water.
    sky = 3.8+silver*.92+np.clip(depth/15, 0, 1)-np.clip((6-depth)*.49, 0, 2)
    liquid = palette("1c302e 203a36 27443d 2c4f47 305b54 416a64 58817b 73978d a9bfa7", sky)
    field[water] = liquid[water]
    bank = (depth > -3) & (depth <= 0)
    field[bank] = palette("2c3028 3d4030 525339 676343 85784d 96865a", 2.4+light)[bank]
    field[(depth > -1.5) & (depth < 0)] = (37, 42, 35)
    field[water & (depth < 1.4) & (np.roll(depth, 2, 0) > depth) & (rough > -.5)] = (146, 172, 139)
    field[water & (depth < 1.25) & (np.roll(depth, -2, 0) > depth)] = (30, 46, 38)

    east = Image.fromarray(field)
    details(east, meadow, fen, lane, depth, clay, duff, light, noise)
    # A broken three-pixel fringe ties loose pebbles and turf across the seam.
    seam = noise(4, 3)[:, :10]*2 + noise(2, 2)[:, :10]*1.5 + 3
    source = np.asarray(west)[:, -1:-11:-1]
    edge = np.where((np.arange(10) < seam)[:, :, None], source, np.asarray(east)[:, :10])
    east.paste(Image.fromarray(edge), (0, 0))
    result = Image.new('RGB', (END, H))
    result.paste(west, (0, 0))
    result.paste(east, (START, 0))
    result.save(out/'ground.png')


def details(image, meadow, fen, lane, depth, clay, duff, light, noise):
    r = Random(7315)
    pick, rand = r.choice, r.randint
    brush = ImageDraw.Draw(image)

    def dash(x, y, length, color):
        brush.line((x, y, x+length, y), color)

    def scatter(count, edge=10):
        for _ in range(count):
            yield rand(edge, W-1-edge), rand(edge, H-1-edge)

    def tuft(x, y, height, colors):
        shadow, base, tip, light = colors
        dash(x-height//2-1, y, height+1, shadow)
        for i in range(rand(3, 6)):
            a = x+rand(-height//2, height//2)
            b = a+rand(-2, 2)
            top = y-rand(max(1, height//3), height)
            brush.line((a, y, b, top), base)
            brush.line((a-1, y-1, b-1, top), tip)
            if i%2:
                brush.point((b-1, top), light)

    def fern(x, y, size):
        # Arching fronds of paired leaflets. A few copper tips in the shade.
        shadow, dark, green, sun = pick(fronds)
        dash(x-size, y+1, size*2, shadow)
        for side in [-1, 1]:
            for scale in (1, .68):
                length = int(size*scale)
                for i in range(length):
                    tx = x+i*side
                    ty = y-i+round(.86*scale*i*i/length)
                    brush.line((tx, ty, tx, ty+1), dark)
                    brush.point((tx, ty), green)
                    if i%3 == 1:
                        brush.line((tx, ty, tx+side, ty+2), green)
                        brush.line((tx, ty-2, tx+side, ty-1), green)
                        brush.point((tx, ty-2), sun)
                        brush.point((tx+side, ty+3), dark)
                brush.point((tx, ty), sun)
        tuft(x, y, size//2, pick(fronds))

    def lily(x, y, radius, flower):
        h = max(1, round(radius*.55))
        dark, mid, rim = pick(pads)
        dash(x-radius-1, y+h+1, radius*2+3, '#213c38')
        dash(x-radius, y+h+2, radius, '#628d78')
        box = (x-radius, y-h, x+radius, y+h)
        gap = pick((20, 75, 115, 177, 245, 310))
        brush.pieslice(box, gap+24, gap+360, dark)
        box = (x-radius+1, y-h, x+radius-1, y+h-1)
        brush.pieslice(box, gap+24, gap+360, mid)
        brush.arc(box, 200, 288, rim)
        if radius >= 5:
            dash(x-2, y-h+1, 1, rim)
        if flower:
            dash(x-3, y, 6, '#753e48')
            brush.line((x-2, y-2, x, y, x+2, y-2), '#df8186', 2)
            brush.line((x, y-3, x, y-1), '#ffeac5', 2)
            dash(x-3, y-2, 1, '#ffd4bd')
            dash(x+2, y-2, 1, '#ffd4bd')
            dash(x-1, y-1, 2, '#ffbe60')

    fronds = [
        ('#172e26', '#214734', '#46744a', '#759a52'),
        ('#16352c', '#275038', '#588040', '#9fac59'),
        ('#183127', '#315237', '#657740', '#9c9b57'),
    ]
    sedges = [
        ('#24392c', '#414d30', '#707c40', '#bab263'),
        ('#213c2e', '#354d36', '#556c3f', '#99a155'),
        ('#223627', '#45432e', '#766338', '#a7894b'),
    ]
    pads = [
        ('#263a2a', '#526b3c', '#90a359'),
        ('#18392f', '#3f6540', '#779558'),
        ('#2b3b2c', '#646d33', '#a9a953'),
    ]
    for x, y in scatter(51000, 0):
        if depth[y, x] > 0:
            if rand(0, 6) == 0:
                dash(x, y, rand(1, 7), pick(('#688f83', '#84a499', '#acc3aa')))
        elif clay[y, x] > 0:
            if rand(0, 7) == 0:
                dash(x, y, rand(1, 6), pick(('#817162', '#948675', '#a29f88')))
        elif meadow[y, x]:
            dash(x, y, rand(0, 3), pick(('#395334', '#59713e', '#314331', '#667b49')))
        else:
            dash(x, y, rand(0, 3), pick(('#47382f', '#664935', '#98714f', '#95684a')))

    # Root fans on dry, peaty banks and skittered needles under the pines.
    for x, y in scatter(920, 20):
        if fen[y, x] or not meadow[y, x] or duff[y, x] < -.2:
            continue
        sign = pick((-1, 1))
        for i in range(2):
            a, b = x, y
            for step in range(rand(2, 4)):
                u, v = a+sign*rand(2, 6), b+rand(-1, 4)
                brush.line((a, b, u, v), '#272a23', 3-step)
                brush.line((a, b-1, u, v-1), '#553d2e')
                if step == 0:
                    dash(a-2, b-2, 4, '#966540')
                a, b = u, v
    for x, y in scatter(5500):
        if fen[y, x] or depth[y, x] > -3 or clay[y, x] > 0 or duff[y, x] < .28:
            continue
        for i in range(rand(3, 8)):
            a = x+rand(-7, 7)
            b = y+rand(-4, 4)
            brush.line((a, b, a+rand(-3, 3), b+rand(0, 2)),
                       pick(('#b4743a', '#885333', '#693d26', '#54332a', '#ce9343')))

    # Loose stone chips, mossy banks, then the cluster vegetation.
    for x, y in scatter(810):
        if depth[y, x] > -3 or clay[y, x] > 0:
            continue
        size = rand(2, 4) if lane[y, x] < 0 else rand(2, 8)
        h = max(2, size//2)
        dash(x-1, y+1, size+2, '#262820')
        brush.polygon([(x-1, y), (x, y-h+1), (x+size-2, y-h), (x+size, y)], '#43423c')
        dash(x+1, y-h, size-2, '#827d65')
        dash(x, y-h+1, size//2, '#99936e')
    patch = noise(23, 11)
    for x, y in scatter(20100, 0):
        if meadow[y, x] and patch[y, x] > -.9 and (fen[y, x] or duff[y, x] < .91):
            tuft(x, y, rand(2, 5), pick(sedges if fen[y, x] else fronds))
    for x, y in scatter(2600, 18):
        if not meadow[y, x]:
            continue
        if fen[y, x]:
            style = pick(sedges)
            for i in range(rand(3, 7)):
                tuft(x+rand(-7, 7), y+rand(-2, 3), rand(3, 10), style)
        elif duff[y, x] < .85:
            fern(x, y, rand(6, 13))
        if rand(0, 5) == 0 and light[y, x] > -.45:
            color = pick(('#dec675', '#e7bf7c', '#ffdfa2', '#b6a7d8', '#b6cbd1'))
            for i in range(rand(3, 6)):
                a, b = x+rand(-6, 6), y+rand(-2, 1)
                tip = b-rand(4, 8)
                brush.line((a, b, a+1, tip), '#475a34')
                dash(a, tip+1, 1, '#795338')
                dash(a, tip, 1, color)
                brush.point((a+1, tip-1), color)
    # Duckweed rafts cling to the edge. Keep the lane below the walk clear.
    for x, y in scatter(14000, 6):
        if not 1 < depth[y, x] < 13 or patch[y, x] < -.4:
            continue
        for i in range(rand(3, 10)):
            a, b = x+rand(-5, 5), y+rand(-2, 2)
            if depth[b, a] > 0:
                dash(a, b, rand(0, 2), pick(('#7d8a46', '#627940', '#465e35', '#a7a355')))
    for x, y in scatter(2900, 24):
        if depth[y, x] < 3 or depth[y, x] > 31 or patch[y, x] < 0:
            continue
        if 2380 <= x+START <= 2670 and abs(y-405) < 33:
            continue
        for i in range(rand(2, 5)):
            a, b = x+rand(-18, 18), y+rand(-9, 9)
            if depth[b, a] > 4:
                radius = rand(2, 6)
                lily(a, b, radius, radius >= 5 and rand(0, 3) == 0)

    # A handful of rooted clumps beside the boardwalk frame its reflection.
    for cx, cy in [(2472, 352), (2510, 363), (2598, 462), (2493, 453), (2626, 350)]:
        x = cx-START
        for i in range(rand(5, 8)):
            a, b = x+rand(-23, 23), cy+rand(-10, 10)
            if depth[b, a] > 4:
                lily(a, b, rand(2, 5), False)
        lily(x, cy, 6, True)
