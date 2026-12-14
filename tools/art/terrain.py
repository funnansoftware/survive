"""Build the reusable field atlas and Godot TileSet. Requires NumPy, Pillow and SciPy.

Paint each material on its own TileMapLayer. The outer pixels are transparent so a
path can lie on grass, a puddle on dirt, etc. Existing levels need no generator.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import map_coordinates


OUT = Path(__file__).resolve().parents[2] / "art/tiles"
SIZE = 32
MATERIALS = ("Grass", "Dirt", "Mud", "Water")
# The grass, soil, damp clay and sky palettes from field.py.
RAMPS = (
    "1c3430 244136 304d38 3f5c3e 536e43 67804b 829352 99a95f",
    "292b2a 373231 493b32 574337 684f3f 795d48 8f7155 a48360",
    "3b332f 493b33 534237 5c4b40 6b584b 7b695c 867769",
    "34403e 424e4c 455b5e 4d696f 5d7a82 708f99 85a3ac 9eb7bc",
)
BITS = ("right_side", "bottom_right_corner", "bottom_side", "bottom_left_corner",
        "left_side", "top_left_corner", "top_side", "top_right_corner")
Y, X = np.mgrid[:SIZE, :SIZE]
END = SIZE - 1
DX = np.minimum(X, END-X)
DY = np.minimum(Y, END-Y)
BORDER = np.minimum(DX, DY)


def patterns():
    # A corner only connects when both adjacent sides connect. This leaves
    # 47 legal shapes, including isolated cells and one-cell paths. Give
    # full tiles and the most common path/shore shapes extra variations.
    masks = [m for m in range(256) if all(
        not m & (1 << b) or (m & (1 << (b-1)) and m & (1 << ((b+1) % 8)))
        for b in (1, 3, 5, 7))]
    extras = [255]*7 + [0, 17, 68]*2 + [31, 124, 241, 199]
    return sorted(masks + extras, reverse=True)


def noise(rng, nx, ny):
    """Periodic noise. All variants share the same border, including edge cuts."""
    return map_coordinates(rng.standard_normal((ny, nx)),
                           [Y*ny/END, X*nx/END], mode="grid-wrap")


def tile(material, mask, variant):
    # Reuse the edge noise for a material. Change only interior pixels, so
    # Godot can randomly substitute variants without breaking the joins.
    fixed = np.random.default_rng(190 + material)
    rng = np.random.default_rng(1900 + 64*material + variant)

    def grain(nx, ny):
        base = noise(fixed, nx, ny)
        detail = noise(rng, nx, ny)
        return base + (detail-base)*np.clip(BORDER/2, 0, 1)

    # Distance to the closest disconnected side. Round the outside corners
    # of islands, and cut out the inside corners of banks around empty space.
    horizontal = (mask & np.where(X < SIZE/2, 16, 1)) != 0
    vertical = (mask & np.where(Y < SIZE/2, 64, 4)) != 0
    corner = (mask & np.where(Y < SIZE/2, np.where(X < SIZE/2, 32, 128),
                              np.where(X < SIZE/2, 8, 2))) != 0
    r = END/2
    distance = np.select(
        [corner, horizontal & vertical, horizontal, vertical],
        [r, np.hypot(DX, DY), DY, DX], r - np.hypot(r-DX, r-DY))
    rough, fine = grain(6, 9), grain(13, 19)
    depth = distance - 5.5 + np.clip(1.25*rough + .68*fine, -3, 3)

    # Use the same hue and value ranges as the large field. The mud's rim
    # darkens gradually. Water has a dark bank and catches light along its lip.
    if material == 3:
        value = 4.65 + .63*grain(3, 5) + .31*grain(4, 14) - np.clip(4-depth, 0, 4)*.67
    else:
        value = [3.7, 4.1, 3.55][material] + .66*grain(3, 4) + .53*rough + .41*fine
        value -= np.clip(3-depth, 0, 3)*.23
    ramp = np.array([tuple(bytes.fromhex(c)) for c in RAMPS[material].split()], np.uint8)
    pixels = ramp[np.clip(value, 0, len(ramp)-1).astype(int)]
    if material == 3:
        pixels[depth < -.8] = (89, 72, 57)
        pixels[(depth >= -.8) & (depth < 0)] = (52, 47, 42)
        sunlit = (Y > r) & ~vertical & (DY < DX+2)
        pixels[(depth >= 0) & (depth < 1.2) & sunlit] = (153, 176, 175)

    surface = Image.fromarray(pixels)
    draw = ImageDraw.Draw(surface)
    colors = (("#496238", "#6a8045", "#354b32", "#314b32", "#51683a"),
              ("#443a32", "#564639", "#93745a", "#916f50", "#705642"),
              ("#8c7d6d", "#90867b", "#a19a8f"), ("#89a6ae", "#9bb7be", "#c4d3ca"))
    for _ in range([32, 32, 3, 2][material]):
        x, y = rng.integers(1, SIZE-1, 2)
        if depth[y, x] > 3:
            length = rng.integers(1, 7 if material >= 2 else 4)
            draw.line((x, y, min(END-1, x+length), y), rng.choice(colors[material]))
    if material == 0:
        for _ in range(rng.integers(7, 20)):
            x, y = rng.integers(4, END-3), rng.integers(6, END)
            if depth[y, x] < 1:
                continue
            draw.line((x-3, y, x+3, y), "#20392f")
            greens = ["#4e743e", "#66823e"] if rng.integers(6) else ["#736c34", "#85833d"]
            for i in range(-2, 3):
                tip = y - rng.integers(2, 6)
                draw.line((x+i//2, y, x+i, tip), "#2b4735")
                draw.line((x+i//2-1, y-1, x+i-1, tip), rng.choice(greens))
                if i % 2:
                    draw.point((x+i-1, tip), "#99a95a")
    alpha = (depth > (-1.9 if material == 3 else 0)).astype('uint8')*255
    surface.putalpha(Image.fromarray(alpha))
    return surface


def bake():
    image = Image.new("RGBA", (SIZE*16, SIZE*16))
    data = ['[gd_resource type="TileSet" format=3]', '',
            '[ext_resource type="Texture2D" path="res://art/tiles/terrain.png" id="1"]', '',
            '[sub_resource type="TileSetAtlasSource" id="Atlas"]',
            'texture = ExtResource("1")', f'texture_region_size = Vector2i({SIZE}, {SIZE})']
    masks = patterns()
    assert len(masks) == 64 and len(set(masks)) == 47
    for material in range(len(MATERIALS)):
        for i, mask in enumerate(masks):
            x, y = i % 16, material*4 + i//16
            image.paste(tile(material, mask, i), (x*SIZE, y*SIZE))
            key = f"{x}:{y}/0"
            data += [f"{key} = 0", f"{key}/terrain_set = 0", f"{key}/terrain = {material}"]
            for bit, name in enumerate(BITS):
                if mask & (1 << bit):
                    data.append(f"{key}/terrains_peering_bit/{name} = {material}")
    data += ['', '[resource]', f'tile_size = Vector2i({SIZE}, {SIZE})', 'terrain_set_0/mode = 0']
    for material, name in enumerate(MATERIALS):
        key = f"terrain_set_0/terrain_{material}"
        color = bytes.fromhex(RAMPS[material].split()[4])
        rgb = ", ".join(f"{c / 255:.7f}" for c in color)
        data += [f'{key}/name = "{name}"', f'{key}/color = Color({rgb}, 1)']
    data += ['sources/0 = SubResource("Atlas")']
    OUT.mkdir(parents=True, exist_ok=True)
    image.save(OUT / "terrain.png")
    (OUT / "terrain.tres").write_text("\n".join(data) + "\n", encoding="utf-8")


if __name__ == "__main__":
    bake()
