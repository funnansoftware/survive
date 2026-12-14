"""Bake the original Field bitmap alphabet as a BMFont page using Pillow."""
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "art/ui"
SIZE = 11
BASE = 8

# Each hexadecimal number describes one row of ink, top to bottom.
# Example: the A starts with 01110, then 10001, then 10001.
# The first seven rows sit above the baseline. Up to two may descend.
GLYPHS = {
    " ": "00",
    "!": "1 1 1 1 1 0 1",
    '"': "5 5 5",
    "#": "a a 1f a 1f a a",
    "$": "4 f 14 e 5 1e 4",
    "%": "19 1a 2 4 8 b 13",
    "&": "c 12 14 8 15 12 d",
    "'": "1 1 1",
    "(": "1 2 4 4 4 2 1",
    ")": "4 2 1 1 1 2 4",
    "*": "0 4 15 e 15 4",
    "+": "0 4 4 1f 4 4",
    ",": "0 0 0 0 0 1 1 2",
    "-": "0 0 0 f",
    ".": "0 0 0 0 0 3 3",
    "/": "1 1 2 4 8 10 10",
    "0": "e 11 13 15 19 11 e",
    "1": "4 c 14 4 4 4 1f",
    "2": "e 11 1 2 4 8 1f",
    "3": "1e 1 1 e 1 1 1e",
    "4": "2 6 a 12 1f 2 2",
    "5": "1f 10 1e 1 1 11 e",
    "6": "6 8 10 1e 11 11 e",
    "7": "1f 1 2 4 4 8 8",
    "8": "e 11 11 e 11 11 e",
    "9": "e 11 11 f 1 2 c",
    ":": "0 0 1 0 0 1",
    ";": "0 0 1 0 0 1 1 2",
    "<": "0 1 2 4 2 1",
    "=": "0 0 f 0 f",
    ">": "0 4 2 1 2 4",
    "?": "e 11 1 2 4 0 4",
    "@": "1e 21 2d 35 35 2e 10 f",
    "A": "e 11 11 1f 11 11 11",
    "B": "1e 11 11 1e 11 11 1e",
    "C": "e 11 10 10 10 11 e",
    "D": "1c 12 11 11 11 12 1c",
    "E": "f 8 8 e 8 8 f",
    "F": "f 8 8 e 8 8 8",
    "G": "e 11 10 17 11 11 f",
    "H": "11 11 11 1f 11 11 11",
    "I": "7 2 2 2 2 2 7",
    "J": "7 1 1 1 1 11 e",
    "K": "11 12 14 18 14 12 11",
    "L": "8 8 8 8 8 8 f",
    "M": "21 33 2d 2d 21 21 21",
    "N": "11 19 19 15 13 13 11",
    "O": "e 11 11 11 11 11 e",
    "P": "1e 11 11 1e 10 10 10",
    "Q": "e 11 11 11 15 12 d",
    "R": "1e 11 11 1e 14 12 11",
    "S": "f 10 10 e 1 1 1e",
    "T": "1f 4 4 4 4 4 4",
    "U": "11 11 11 11 11 11 e",
    "V": "11 11 11 11 a a 4",
    "W": "41 41 41 49 49 2a 14",
    "X": "11 11 a 4 a 11 11",
    "Y": "11 11 a 4 4 4 4",
    "Z": "1f 1 2 4 8 10 1f",
    "[": "7 4 4 4 4 4 7",
    "\\": "10 10 8 4 2 1 1",
    "]": "7 1 1 1 1 1 7",
    "^": "4 a 11",
    "_": "0 0 0 0 0 0 0 1f",
    "`": "2 1",
    "a": "0 0 e 1 7 9 7",
    "b": "8 8 e 9 9 9 e",
    "c": "0 0 7 8 8 8 7",
    "d": "1 1 7 9 9 9 7",
    "e": "0 0 6 9 f 8 7",
    "f": "3 4 4 e 4 4 4",
    "g": "0 0 7 9 9 9 7 1 e",
    "h": "8 8 e 9 9 9 9",
    "i": "1 0 1 1 1 1 1",
    "j": "1 0 3 1 1 1 1 1 6",
    "k": "8 8 9 a c a 9",
    "l": "2 2 2 2 2 2 1",
    "m": "0 0 1e 15 15 15 15",
    "n": "0 0 e 9 9 9 9",
    "o": "0 0 6 9 9 9 6",
    "p": "0 0 e 9 9 9 e 8 8",
    "q": "0 0 7 9 9 9 7 1 1",
    "r": "0 0 b c 8 8 8",
    "s": "0 0 7 8 6 1 e",
    "t": "0 4 e 4 4 4 3",
    "u": "0 0 9 9 9 9 7",
    "v": "0 0 11 11 11 a 4",
    "w": "0 0 11 11 15 15 a",
    "x": "0 0 11 a 4 a 11",
    "y": "0 0 9 9 9 9 7 1 e",
    "z": "0 0 f 1 6 8 f",
    "{": "3 4 4 8 4 4 3",
    "|": "1 1 1 1 1 1 1",
    "}": "c 2 2 1 2 2 c",
    "~": "0 0 9 16",
    "×": "0 11 a 4 a 11",
    "•": "0 0 2 7 2",
    "…": "0 0 0 0 0 0 15",
    "’": "1 1 2",
    "–": "0 0 0 1f",
    "—": "0 0 0 7f",
}


def bake():
    assert all(chr(i) in GLYPHS for i in range(32, 127))
    page = Image.new("RGBA", (160, 84), (255, 255, 255, 0))
    lines = [
        f'info face="Field" size={SIZE} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1',
        f'common lineHeight={SIZE} base={BASE} scaleW={page.width} scaleH={page.height} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4',
        'page id=0 file="field.png"',
        f'chars count={len(GLYPHS)}',
    ]
    for i, (letter, data) in enumerate(GLYPHS.items()):
        rows = [int(row, 16) for row in data.split()]
        width = max(1, max(rows).bit_length())
        x, y = (i % 16) * 10 + 1, (i // 16) * 12 + 1
        assert width <= 8 and len(rows) <= 9 and y + len(rows) <= page.height
        for v, row in enumerate(rows):
            for u in range(width):
                if row & (1 << (width - u - 1)):
                    page.putpixel((x + u, y + v), (255, 255, 255, 255))
        advance = 3 if letter == " " else width + 1
        assert not letter.isdigit() or advance == 6
        lines.append(f'char id={ord(letter)} x={x} y={y} width={width} height={len(rows)} '
                     f'xoffset=0 yoffset={BASE - 7} xadvance={advance} page=0 chnl=15')
    page.save(OUT / "field.png")
    (OUT / "field.fnt").write_text("\n".join(lines) + "\n", encoding="ascii")


if __name__ == "__main__":
    bake()
