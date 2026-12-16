"""Bake the hunt, camp kitchen and cloak icons with Python 3 and Pillow.

The 24px inventory sprites and 16px field labels have separate pixel grids.
Their column order follows Inventory.Item from MEAT through CLOAK.
"""
from PIL import Image, ImageColor

from forage import BARK, INK, LEAF, OUT, outline

COLORS = {
    'x': INK,
    **dict(zip('abcdef', BARK)),
    **dict(zip('GHIKLM', LEAF)),
    **dict(zip('12345', ['#624143', '#a5745c', '#dfb880', '#ffe9b2', '#fffbe5'])),
    **dict(zip('rstuvw', ['#672136', '#a52436', '#e93d43', '#ff7866', '#ffb698', '#ffe4bf'])),
    **dict(zip('nopq', ['#a03727', '#e66426', '#ff9e32', '#ffe168'])),
    **dict(zip('ABCDEF', ['#22243a', '#293954', '#34576a', '#438791', '#75c9bd', '#dcffdb'])),
}

# Each pair contains the large icon and its compact counterpart.
STEAK = (
    """
    ...........wwwwvvv..
    .........wvuuuttuvv.
    ........vuutssssstuv
    .......wvutsswwvstuv
    .....wwvutttw54vsttv
    ...wwvutttttv44usstv
    ..wvuuttstttuvutssuv
    .wvutssutssstttssuvt
    .vutsstuussrrsstvvts
    wuuttsstvuttssuvvtsr
    wutttttvtttssuvvssr.
    vuttssvuutssuvvsrr..
    vvuttsssttuvvusrr...
    tvvuuutuvvvutsrr....
    stvvvvvvutssrrr.....
    rstttttssssrr.......
    .rrssssrrrr.........
    ...rrrrrr...........
    """,
    """
    ........wwvv..
    ......wvutttu.
    .....wvtsvvsuv
    ...wvutst54stv
    .wvuttstuvtsvv
    wuttstussttvut
    wutsttvtsuutsr
    vttssutuvvssr.
    vvuutuvvtsrr..
    stvvvvtssrr...
    rsssstsrr.....
    ..rrrr........
    """,
)

PELT = (
    """
    .ef.......eed......dc
    .eed.....edcd....ddcb
    .fedddeeedccddcdddcba
    .eeeedddccccccdddcdb.
    ..dedcddcdbcccdcccba.
    ...eedcccbcbbcddcba..
    ....eedcbcbbcbdcba...
    ....dedcbcbcbcdda....
    .....edcccbbcbddc....
    .....edcdcbcbdcdb....
    .....edcccbccdddb....
    .....eddccbccdcdc....
    ....eddcddccddcdb....
    ....edddcdddcdddbb...
    ...eedcdddcdcdddcba..
    ..dedddedddddcdcddb..
    .eedddedddedddccddeb.
    .fedddebbdddcbabdcdca
    eddba....dddb....bdca
    ecb.......cb.......db
    """,
    """
    ed....ed....dc
    eeddddcdddddcb
    .fedcccbdcdcb.
    ..edcbbcbccb..
    ...edcbcddba..
    ...edcbbcdc...
    ...edcbccdb...
    ...edcbdcdb...
    ...eddccddb...
    ..eddcddcdb...
    ..eddcdcdccb..
    .eededdddcccb.
    eddb.bddb.bddb
    dc....db....ba
    """,
)

BONE = (
    """
    ............45543...
    ...........4555443..
    ...........5544443..
    ...........543344433
    ...........442344443
    ...........543345544
    ..........5543344443
    .........55443223332
    ........554432..221.
    .......554432.......
    ......554432........
    .....554432.........
    ..44454432..........
    .45544432...........
    45554432............
    54444443............
    44323443............
    322.3443............
    ....4432............
    .....22.............
    """,
    """
    ........454...
    .......45543..
    .......543443.
    .......4345543
    ......55434432
    .....55432222.
    ....55432.....
    ...55432......
    .445432.......
    455443........
    543344........
    432344........
    .2.343........
    ....2.........
    """,
)

ROAST = (
    """
    .....fffee..........
    ...ffqqpppdc........
    ..fqqpecoppqd.......
    .eqppedbepopqc......
    .qpeoabppocdppc.....
    eqpeadppcbeopqd.....
    eppadppcabepqocb....
    pppdoooabpoobdob....
    dpooooooeoocbona....
    copcoodooonabooab...
    .codccoooooopooba...
    .cboocdoooooodnab...
    ..bnoooonnodcbbba...
    ...bcnonnncnbaa452..
    ....abcbbbcba.4532..
    ......aabaa....5443.
    ................4454
    ...............55443
    ..............454332
    ..............44322.
    ...............22...
    """,
    """
    ...ffqpdc.....
    ..fqpopopc....
    .eqpbepdppc...
    fqpbepcbpoc...
    ppeopcbpponb..
    dpoocdoodob...
    cpoooopodba...
    .cooooopoba...
    ..bnonncba43..
    ...abbba..543.
    ...........454
    ..........5443
    .........45332
    ..........32..
    """,
)

STEW = (
    """
    ..........D.........
    ....E....E.....D....
    ...E.....F....F.....
    ...F......F...5.....
    ....5......5...5....
    .....F....5...5.....
    ....F....F..........
    ......eeeeeffe......
    ...ffeebbaacddeee...
    .eebbpqooefbooqbcdc.
    eebeeooppdcoIKoobbdb
    feoooKIoqpoonopqobcc
    efeeopoponpeooocceeb
    deeffeeeddddeeeeedba
    cdddeeeeeeeedddccbaa
    .bbcccddddcccccbbba.
    .EEEDDDCCCCCCDDCBBB.
    ..DDEDEEDDCCDCBBBA..
    ..cbaabbbbaaaabbba..
    ...ddccccccccbbba...
    ....ddddcccbbbba....
    ......aaaaaaaa......
    """,
    """
    .......E......
    ...D..F....D..
    ..F....5..F...
    ...5...5...5..
    ...F..F....F..
    .....feee.....
    ..eeebccdeeec.
    edbpqodfoopbdb
    fdoooIopKIoodc
    efeoopooooceca
    dddfeeeeedccba
    .DEEEDDCDCBBB.
    ..bbbbbaabaa..
    ...dccccbba...
    """,
)

CLOAK = (
    """
    .......fedcba.......
    .....feebxxxabcb....
    ...ffedaxxxxxabbc...
    ..efedbxxxxxxxabeed.
    .5f4fedaxxxxxadeeed.
    .fef4fecccbccdeeedbb
    e4eddffebbbceeedccba
    edddceebq5pobedcbba.
    .edccbabeopqoxcbaca.
    .cbedBBabpooaCbbCb..
    ...EDCBBaxxaCDCBCA..
    ...DDCBCAAABCEDCCA..
    ..DECBCCBAABCDDCBBA.
    ..DEBCDCBABBCDCBCBB.
    .DDDBCDEBBABCBCBCCB.
    .EDCBDDCBBBCBBCBCDBA
    .DECBDDDBBBCBBDBCDCA
    fECBDDCCBCDCBCBCDCBA
    edcedcbabddddbaaeeba
    .baabb..cbbba...aba.
    """,
    """
    .....dba......
    ...feaxxabd...
    ..feaaxxxbee..
    .feecaxxadeec.
    feeeebbbcedcba
    edcdbq5pbedba.
    .cbabcpobbcba.
    ..ECBaaxBCDCA.
    ..DDCAABBCDCB.
    .DECBCABBDCB..
    .DCBCCBBCCBCB.
    DDCBDCBCCBBCBA
    ecbdcbacccacba
    .aaab.bba..aa.
    """,
)


def icon(pattern, size):
    rows = pattern.split()
    width = max(map(len, rows))
    assert width <= size - 2 and len(rows) <= size - 2
    tile = Image.new('RGBA', (size, size))
    for y, row in enumerate(rows, (size - len(rows)) // 2):
        assert len(row) == width, row
        for x, key in enumerate(row, (size - width) // 2):
            if key != '.':
                tile.putpixel((x, y), ImageColor.getrgb(COLORS[key]))
    return outline(tile)


def main():
    items = [STEAK, PELT, BONE, ROAST, STEW, CLOAK]
    result = Image.new('RGBA', (24 * len(items), 40))
    for column, (large, small) in enumerate(items):
        result.alpha_composite(icon(large, 24), (24 * column, 0))
        result.alpha_composite(icon(small, 16), (16 * column, 24))
    result.save(OUT / 'hunt.png')


if __name__ == '__main__':
    main()
