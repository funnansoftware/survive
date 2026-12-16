"""Bake the field supplies, HUD icons and broken rails with Python 3 and Pillow.

Each 24px column is one item. The top row is for menus. Rows 1 and 2 share
a bottom-center anchor for the same plant or object, before and after picking.
"""
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw

OUT = Path(__file__).resolve().parents[2] / 'art/forage'
CELL = 24
INK = '#271e29'
BARK = ['#482c30', '#784731', '#ad6738', '#dc9550', '#ffc976', '#ffe5a7']
LEAF = ['#1b3936', '#305443', '#568139', '#8bae43', '#c6d368', '#e9e88f']
SLATE = ['#323142', '#4b4e60', '#697382', '#949e9e', '#c4cdc0', '#f4efd0']
RED = ['#612335', '#a42630', '#df3831', '#ff6938', '#ffaf54', '#fff6b9']


def tile():
    return Image.new('RGBA', (CELL, CELL))


def outline(image, color=INK):
    """Keep the silhouette one pixel wide without rounding pixel corners."""
    result = Image.new('RGBA', image.size)
    mask = image.getchannel('A')
    for x, y in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
        result.paste(color, (x, y, x+image.width, y+image.height), mask)
    result.alpha_composite(image)
    return result


def branch(inventory):
    art = tile()
    pen = ImageDraw.Draw(art)
    a, b, c, d, e, f = BARK
    if inventory:
        pen.polygon([(2,18),(9,12),(9,6),(11,4),(12,10),(18,3),(20,4),
                     (16,11),(19,11),(20,12),(13,14),(5,21)], fill=c)
        pen.line([(4,20),(12,13),(19,12)], fill=a, width=2)
        pen.line([(15,11),(19,5)], fill=b, width=2)
        pen.line([(2,18),(9,12),(9,6),(10,5)], fill=e)
        pen.line([(5,18),(10,13),(13,12),(19,4)], fill=d)
        pen.line([(12,10),(18,3)], fill=e)
        pen.line([(11,6),(11,10)], fill=b)
        pen.line([(17,3),(19,3)], fill=f)
        pen.line([(2,18),(5,21)], fill=a)
        pen.line([(2,19),(4,21)], fill=e)
        pen.line([(6,15),(7,16)], fill=b)
        pen.line([(16,11),(18,11)], fill=e)
        pen.polygon([(10,10),(6,9),(4,6),(8,6),(10,8)], fill=LEAF[2])
        pen.line([(4,6),(7,6),(8,7)], fill=LEAF[4])
    else:
        pen.line([(3,21),(10,17),(15,17),(21,12)], fill=a, width=3)
        pen.line([(3,21),(10,17),(15,17),(21,12)], fill=d)
        pen.line([(2,20),(9,16),(14,16),(20,11)], fill=e)
        pen.line([(9,16),(8,12),(6,11)], fill=c, width=2)
        pen.line([(8,16),(7,12),(6,11)], fill=e)
        pen.line([(17,15),(21,15)], fill=c)
        pen.line([(12,19),(17,21)], fill=b, width=2)
        pen.line([(12,18),(18,20)], fill=d)
        pen.point((2,21), fill=f)
        pen.line([(13,16),(15,12)], fill=d)
        pen.line([(5,12),(3,11)], fill=LEAF[3], width=2)
    return outline(art)


def rock(pen, x, y, size):
    a, b, c, d, e, f = SLATE

    def facet(points, color):
        pen.polygon([(x+round(u*size), y+round(v*size)) for u, v in points], fill=color)

    facet([(0,10),(2,5),(7,0),(14,0),(18,4),(19,11),(15,15),(4,15)], a)
    facet([(0,10),(2,5),(7,0),(14,0),(18,4),(18,10),(14,13),(4,14)], b)
    facet([(0,10),(2,5),(7,0),(13,0),(16,5),(10,11),(4,13)], c)
    facet([(2,5),(7,0),(14,0),(17,4),(11,8),(4,8)], d)
    facet([(2,5),(7,0),(13,0),(10,4),(4,7)], e)
    facet([(10,8),(14,5),(13,8),(9,11)], c)
    facet([(13,0),(17,4),(14,3)], e)
    facet([(6,2),(8,0),(11,0),(8,2)], f)
    pen.point((x+round(5*size), y+round(10*size)), fill=d)


def stones(inventory):
    art = tile()
    if inventory:
        rock(ImageDraw.Draw(art), 2, 4, 1)
    else:
        rock(ImageDraw.Draw(art), 3, 11, .68)
        art = outline(art)
        pebble = tile()
        rock(ImageDraw.Draw(pebble), 14, 16, .36)
        art.alpha_composite(outline(pebble))
        return art
    return outline(art)


def mushroom(x, y, scale):
    """The cap casts a band of shadow across the stem."""
    art = tile()
    pen = ImageDraw.Draw(art)

    def shape(color, *points):
        pen.polygon([(x+round(u*scale), y+round(v*scale)) for u, v in points], fill=color)

    shape('#84503c', (7,8),(12,8),(14,16),(13,18),(7,18),(5,16))
    shape('#e9ad6f', (8,10),(11,10),(12,17),(6,17))
    shape('#fff2b1', (8,11),(10,11),(9,16),(6,16))
    shape(RED[0], (0,8),(5,1),(13,0),(19,6),(19,9),(14,11),(3,11))
    shape(RED[1], (0,8),(2,4),(6,0),(13,0),(17,3),(19,8),(15,10),(6,9))
    shape(RED[2], (0,8),(2,4),(6,0),(12,0),(16,3),(17,8),(11,7),(4,8))
    shape(RED[3], (1,7),(2,4),(6,0),(12,0),(14,2),(8,2),(6,5))
    shape(RED[4], (3,4),(6,0),(10,0),(6,2))
    shape(RED[5], (4,5),(5,3),(7,3),(7,5))
    shape(RED[5], (10,1),(12,1),(12,2),(10,2))
    shape(RED[5], (13,5),(15,4),(15,6),(13,6))
    shape(RED[4], (3,9),(10,8),(14,9),(10,9))
    return outline(art)


def berry(pen, x, y, size):
    a, b, c, d, _, f = RED
    pen.ellipse((x-1,y-1,x+size,y+size), fill=a)
    pen.ellipse((x,y,x+size-1,y+size-1), fill=b)
    pen.ellipse((x,y,x+size-2,y+size-2), fill=c)
    pen.ellipse((x,y,x+size//2,y+size//2), fill=d)
    pen.line((x+1,y+1,x+max(1,size//3),y+1), fill=f)


def berry_cluster():
    art = tile()
    pen = ImageDraw.Draw(art)
    _, b, _, d, e, f = LEAF
    pen.polygon([(11,8),(10,4),(6,2),(2,2),(4,7),(9,9),(18,9),(21,3),(16,3)], fill=b)
    pen.polygon([(10,8),(5,7),(2,2),(7,3)], fill=d)
    pen.line([(2,2),(6,3),(8,4)], fill=f)
    pen.polygon([(13,8),(16,4),(21,3),(18,7)], fill=d)
    pen.line([(11,9),(14,2)], fill=BARK[3], width=2)
    pen.line([(14,7),(18,4)], fill=e)
    berry(pen, 3, 8, 8)
    berry(pen, 13, 8, 8)
    berry(pen, 8, 13, 8)
    return outline(art)


def shrub(picked):
    art = tile()
    pen = ImageDraw.Draw(art)
    a, b, c, d, e, _ = LEAF
    pen.line([(11,22),(10,14)], fill=BARK[1], width=3)
    pen.line([(11,22),(15,17)], fill=BARK[3])
    for x, y in [(2,13),(5,10),(13,9),(9,7),(16,12),(13,14),(6,15),(11,16)]:
        pen.ellipse((x,y,x+5,y+5), fill=a)
        pen.line([(x,y+2),(x+3,y),(x+5,y+1)], fill=b, width=2)
        pen.line([(x,y+2),(x+2,y)], fill=c, width=2)
        pen.line([(x,y+1),(x+2,y)], fill=d)
    for x, y in [(9,8),(4,12),(16,12),(10,14),(15,16),(3,16),(9,18)]:
        pen.line([(x,y),(x+2,y+1)], fill=e)
    if not picked:
        for x, y in [(5,12),(12,9),(10,15),(17,13)]:
            berry(pen, x, y, 4)
    return outline(art, '#172a2c')


def reeds(inventory=False, picked=False):
    art = tile()
    pen = ImageDraw.Draw(art)
    _, b, c, d, e, _ = LEAF
    if inventory:
        for x, y in [(3,5),(10,2),(17,5)]:
            pen.line([(x+1,y+5),(12,21)], fill=d, width=2)
            pen.rounded_rectangle((x,y,x+3,y+8), radius=1, fill=BARK[1])
            pen.rectangle((x+1,y,x+2,y+6), fill=BARK[2])
            pen.line((x+1,y+1,x+1,y+5), fill=BARK[4])
            pen.point((x+1,y-1), fill=BARK[3])
        pen.polygon([(11,20),(7,18),(2,11),(8,15),(12,19),(18,14),(16,18)], fill=c)
        pen.line([(2,11),(7,15),(11,20)], fill=e)
        pen.line([(12,20),(19,14)], fill=d)
        pen.line((8,18,15,18), fill=BARK[4], width=2)
    else:
        for x, top in [(5,4),(11,2),(17,6)]:
            start = 17 if picked else top
            pen.line([(x,21),(x+1,start)], fill=d)
            if picked:
                pen.line((x,start,x+1,start), fill=BARK[4])
            else:
                pen.rectangle((x,top,x+2,top+6), fill=BARK[1])
                pen.rectangle((x,top+1,x+1,top+5), fill=BARK[2])
                pen.line((x,top+1,x,top+3), fill=BARK[4])
        for i, x in enumerate(range(4,21,2)):
            lean = -1 if x < 12 else 1
            floor = 22-abs(x-12)//4
            top = floor - ((i*5)%4+3 if picked else (i*5)%8+6)
            pen.line([(x,floor),(x+lean,top+2),(x+3*lean,top)], fill=b, width=2)
            pen.line([(x,floor-1),(x+lean,top+2),(x+3*lean,top)], fill=d if i%2 else c)
            pen.point((x+3*lean,top), fill=e)
    return outline(art, INK if inventory else '#22342d')


def backpack():
    """Fill the same 24px footprint as the gear, including the ink outline."""
    art = tile()
    pen = ImageDraw.Draw(art)
    a, b, c, d, e, f = BARK
    pen.rounded_rectangle((7,1,16,7), radius=2, outline=a, width=2)
    pen.line((8,1,15,1), fill=e)
    pen.line((8,2,15,2), fill=c)
    for x in [1,18]:
        pen.rounded_rectangle((x,11,x+4,20), radius=1, fill=b)
        pen.line((x,12,x+4,12), fill=e)
        pen.line((x,14,x+4,14), fill=a)
        pen.line((x+1,15,x+1,18), fill=c)
    pen.rounded_rectangle((3,5,20,22), radius=3, fill=a)
    pen.rounded_rectangle((4,6,19,20), radius=2, fill=b)
    pen.rectangle((5,11,17,18), fill=c)
    pen.rounded_rectangle((3,5,20,13), radius=3, fill=a)
    pen.rounded_rectangle((3,5,19,11), radius=3, fill=c)
    pen.line([(3,9),(4,6),(7,5),(16,5),(18,6)], fill=e)
    pen.line([(4,9),(5,7),(15,7)], fill=d)
    pen.line((5,11,17,11), fill=d)
    pen.rectangle((7,14,16,19), fill=a)
    pen.rectangle((8,15,15,18), fill=c)
    pen.line((8,15,15,15), fill=e)
    pen.rectangle((10,8,13,16), fill=a)
    pen.rectangle((10,9,12,15), fill=b)
    pen.rectangle((9,11,14,14), fill='#ffbd40')
    pen.line((9,11,13,11), fill=f)
    pen.line((11,12,12,12), fill=a)
    return outline(art)


def hammer():
    art = tile()
    pen = ImageDraw.Draw(art)
    a, b, _, d, e, f = SLATE
    pen.line([(4,20),(16,6)], fill=BARK[1], width=4)
    pen.line([(3,19),(14,6)], fill=BARK[3], width=2)
    pen.line([(4,17),(13,7)], fill=BARK[4])
    pen.line([(2,19),(4,21)], fill=BARK[2], width=2)
    pen.polygon([(6,4),(11,2),(15,3),(20,8),(21,8),(21,10),(18,13),
                 (16,12),(16,10),(12,7),(10,5)], fill=b)
    pen.polygon([(6,4),(11,2),(15,3),(19,7),(16,10),(12,5)], fill=d)
    pen.line([(6,4),(11,2),(15,3),(18,6)], fill=f)
    pen.line([(7,6),(10,5),(12,6)], fill=b)
    pen.line([(16,10),(19,7)], fill=a)
    pen.line([(17,10),(20,7)], fill=e)
    pen.line([(19,12),(21,10)], fill=d)
    pen.line([(12,7),(14,9)], fill=BARK[3])
    return outline(art)


def broken_rail():
    """Match the two posts of the intact fence, leaving a wide passable gap."""
    base = Image.open(OUT.parent/'field/rail0.png')
    tile = Image.new('RGBA', base.size)
    pen = ImageDraw.Draw(tile)
    # Inward-sloping boards with splinters along the breaks.
    for x, y, direction, length, drop in [(6,18,1,27,4),(90,18,-1,20,6),
                                          (6,7,1,19,8),(90,7,-1,31,10)]:
        for row, extra in enumerate([1,3,0,4,1,0]):
            color = ('#262527','#a57f56','#734d38','#644537','#473634','#262527')[row]
            pen.line([(x,y+row),(x+direction*(length+extra),y+row+drop)], fill=color)
            if row in (1,3):
                edge = x+direction*(length+extra)
                pen.line((edge-direction*3,y+row+drop-1,edge,y+row+drop), fill='#ce9961')
        pen.line((x+direction*3,y+1,x+direction*10,y+4), fill='#778049')
    for left, right in [(0,9),(87,96)]:
        tile.alpha_composite(base.crop((left,0,right,30)), (left,0))
    for x,y in [(30,24),(25,26),(37,26),(52,25),(64,23),(68,26)]:
        pen.line((x,y,x+4,y+1), fill='#382b2a', width=2)
        pen.line((x,y-1,x+3,y), fill='#ab7749')
    return tile


def hud_icons():
    """Draw the 16px HUD row on its own grid, in the same order as the pack."""
    colors = BARK + LEAF + SLATE + RED
    palette = dict(zip('012345abcdefABCDEFuvwxyz', map(ImageColor.getrgb, colors)))
    # Leave one pixel on all sides for the outline. Each glyph is 14 x 14.
    glyphs = [
        (  # Stick
            '..............',
            '...........54.',
            '......4...432.',
            '.fee..31.431..',
            '..dcd.31431...',
            '...bcce331....',
            '.....c332144..',
            '.....43223110.',
            '....4322100...',
            '...43210......',
            '..43210.......',
            '.43210........',
            '.5210.........',
            '..40..........',
        ),
        (  # Stone
            '..............',
            '..............',
            '.....FFFEEE...',
            '....FFEEEDDE..',
            '...FEEEEDDDDE.',
            '..EEEEDDDDDDC.',
            '.EEEDDDDDCCCB.',
            '.DDDDDDCCCCCBA',
            'DCCCCCCCCCBBBA',
            '.CCCDCCCBBBBAA',
            '..BBBBBBBBAAA.',
            '...AAAAAAAAA..',
            '..............',
            '..............',
        ),
        (  # Mushroom
            '..............',
            '....yyyxxw....',
            '...yxxxzzww...',
            '..yxzzxzzwwv..',
            '.yxzzzxwwwvvu.',
            '.xxzzwwwzzwvu.',
            'xwwwwwvvzzvvu.',
            'vvyyyyyyvvvuuu',
            '.uuuuuuuuuuu..',
            '.....3211.....',
            '.....5531.....',
            '....555421....',
            '....554421....',
            '.....3321.....',
        ),
        (  # Berries
            '..............',
            'feee....3.....',
            '.ddcd..21.ddee',
            '..cccdb3.decdb',
            '...bbbc3ecbbb.',
            '..xxw.abuuxw..',
            '.xzzwwuuxzzww.',
            '.xwwwvuxxwwwv.',
            '.wwvvuxwwuvvu.',
            '..vvuuxzzwwu..',
            '...uuxxwwwv...',
            '.....wwwwvu...',
            '......vvvu....',
            '.......uu.....',
        ),
        (  # Cattails
            '......4.......',
            '......32......',
            '..3..1421..3..',
            '.32..1421..32.',
            '1421.1421.1421',
            '1421.1321.1421',
            '1421..11..1421',
            '1321..ec..1321',
            '.11...dc...11.',
            'e.dc..dc..dc.e',
            '.ecdb.dc.cded.',
            '...edbcdbec...',
            '....544433....',
            '.....dcdb.....',
        ),
        (  # Pack
            '.....3333.....',
            '....1....1....',
            '...44444442...',
            '..4322222221..',
            '..3333333221..',
            '..3222111221..',
            '.132210012211.',
            '31000555400013',
            '41020400402014',
            '10021444102101',
            '21044311333112',
            '21022222221112',
            '.101111111101.',
            '...00000000...',
        ),
        (  # Hammer
            '..............',
            '......FFFF....',
            '....FFDDDEE...',
            '...DBBBCDDDE..',
            '......ABCBCDE.',
            '.......32BCEE.',
            '......431.AEDC',
            '.....431..DCBB',
            '....431....BB.',
            '...431........',
            '..431.........',
            '.431..........',
            '.21...........',
            '..............',
        ),
    ]
    atlas = Image.new('RGBA', (16 * len(glyphs), 16))
    for column, rows in enumerate(glyphs):
        icon = Image.new('RGBA', (16, 16))
        assert len(rows) == 14
        for y, row in enumerate(rows, 1):
            assert len(row) == 14
            for x, color in enumerate(row, 1):
                if color != '.':
                    icon.putpixel((x, y), palette[color])
        atlas.alpha_composite(outline(icon), (16 * column, 0))
    return atlas


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    atlas = Image.new('RGBA', (7*CELL, 3*CELL))
    inventory = [branch(True), stones(True), mushroom(2,2,1), berry_cluster(),
                 reeds(inventory=True), backpack(), hammer()]
    caps = mushroom(9,10,.64)
    caps.alpha_composite(mushroom(2,14,.42))
    field = [branch(False), stones(False), caps, shrub(False), reeds()]
    leaves, gravel, stump = tile(), tile(), tile()
    pen = ImageDraw.Draw(leaves)
    for x,y in [(5,19),(11,21),(14,18)]:
        pen.line((x,y,x+3,y-1), fill=BARK[1], width=2)
        pen.line((x,y,x+2,y-1), fill=LEAF[3])
    for x,y,s in [(4,20,.12),(11,21,.1),(16,19,.16)]:
        rock(ImageDraw.Draw(gravel), x,y,s)
    pen = ImageDraw.Draw(stump)
    for x,y in [(5,21),(13,20)]:
        pen.rectangle((x,y,x+3,22), fill='#805039')
        pen.line((x,y,x+3,y), fill='#dbad73')
    remnants = [leaves, gravel, outline(stump), shrub(True), reeds(picked=True)]
    for row, items in enumerate([inventory, field, remnants]):
        for column, art in enumerate(items):
            atlas.alpha_composite(art, (column*CELL, row*CELL))
    atlas.save(OUT / 'items.png')
    broken_rail().save(OUT / 'broken_rail.png')
    ui = OUT.parent / 'ui'
    ui.mkdir(exist_ok=True)
    hud_icons().save(ui / 'supplies.png')


if __name__ == '__main__':
    main()
