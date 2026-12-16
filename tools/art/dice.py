"""Bake rotating tabletop dice at native HUD resolution with NumPy and Pillow."""
from itertools import product
from math import cos, pi, sin, sqrt
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CELL = 26
FRAMES = 12
INK = "#191526"
# Shadow through highlight, with a brighter bevel on the lit edges.
AMETHYST = "312449 483270 65409d 8050b5 a57be1 cfadff"
JADE = "123645 14545a 24836a 46af83 90db96 d6ffb0"
AMBER = "58233a 863443 bb4f36 e88433 f5a63c ffdd76"


def stone(sides):
    """Return a mesh, its resting tilt and its projected radius."""
    if sides == 6:
        points = np.array(list(product((-1, 1), repeat=3)))
        faces = [[i for i, p in enumerate(points) if p[axis] == sign]
                 for axis in range(3) for sign in (-1, 1)]
        return points, [[a, b, d, c] for a, b, c, d in faces], (0.29, -0.32, 0), 6
    if sides == 8:
        points = np.concatenate((np.eye(3), -np.eye(3)))
        faces = list(product((0, 3), (1, 4), (2, 5)))
        return points, faces, (-0.19, pi / 4, 0), 10

    # Two staggered pentagons capped at the poles. Joining the equator
    # with triangles gives an icosahedron, with kites a trapezohedron.
    pole = sqrt(5) / 2 if sides == 20 else 1.22
    step = 0.5 if sides == 20 else pole * (1 - cos(pi / 5)) / (1 + cos(pi / 5))
    points = [(sin(i * pi / 5), (-1)**(i + 1) * step, cos(i * pi / 5)) for i in range(10)]
    points.extend([(0, -pole, 0), (0, pole, 0)])
    faces = []
    for i in range(10):
        a, b, c = i, (i + 1) % 10, (i + 2) % 10
        p = 10 + i % 2
        if sides == 20:
            faces.extend([[p, a, c], [a, b, c]])
        else:
            faces.append([p, a, b, c])
    if sides == 20:
        return np.array(points), faces, (0.19, 0, 0), 10
    return np.array(points), faces, (0.1, 0, 0), 9


def rotate(points, angles):
    for i, angle in enumerate(angles):
        a, b = (i + 1) % 3, (i + 2) % 3
        points[:, [a, b]] = points[:, [a, b]] @ [
            [cos(angle), sin(angle)], [-sin(angle), cos(angle)]]
    return points


def render(sides, colors, remaining):
    points, faces, rest, radius = stone(sides)
    angles = np.array(rest) + remaining * np.array([3.65, -4.5, 1.75])
    vertices = rotate(points.astype(float), angles)
    xy = np.rint(vertices[:, :2] * radius + (CELL - 1) / 2).astype(int)
    image = Image.new("RGBA", (CELL, CELL))
    draw = ImageDraw.Draw(image)
    edges = set()
    for face in faces:
        a, b, c = vertices[list(face[:3])]
        n = np.cross(b - a, c - a)
        n = n * np.sign(n @ a) / np.linalg.norm(n)
        if n[2] < 0.001:
            continue
        light = n @ [-0.49, -0.79, 0.36]
        shade = int(np.clip(round(2 + light * 3), 0, len(colors) - 1))
        draw.polygon([tuple(xy[i]) for i in face], "#" + colors[shade])
        for i, j in zip(face, face[1:] + face[:1]):
            edges.add(tuple(sorted((i, j))))
    for i, j in sorted(edges):
        a, b = xy[i], xy[j]
        level = (a[1] + b[1]) / 2 + (a[0] + b[0] - CELL) / 6
        color = "#fffada" if level < 8 else "#ffd784" if level < 17 else "#d78a54"
        draw.line([tuple(a), tuple(b)], fill=color)
    # Recess the front face on landing for the game's 7-pixel numerals.
    if not remaining and sides == 20:
        draw.polygon([(6, 9), (12, 6), (19, 9), (19, 16), (13, 19), (6, 16)], "#" + colors[2])
        draw.polygon([(6, 12), (19, 10), (19, 16), (13, 19), (6, 16)], "#" + colors[1])
    # A pixel of dark ink keeps the silhouette intact against grass and water.
    mask = image.getchannel("A").filter(ImageFilter.MaxFilter(3))
    result = Image.new("RGBA", image.size, INK)
    result.putalpha(mask)
    return Image.alpha_composite(result, image)


def main():
    atlas = Image.new("RGBA", (FRAMES * CELL, 4 * CELL))
    for row, (sides, palette) in enumerate([(20, AMETHYST), (10, JADE), (8, AMBER), (6, AMBER)]):
        for frame in range(FRAMES):
            remaining = (1 - frame / (FRAMES - 1)) ** 1.45
            tile = render(sides, palette.split(), remaining)
            atlas.paste(tile, (frame * CELL, row * CELL))
    atlas.save(Path(__file__).resolve().parents[2] / "art/ui/dice.png")


if __name__ == "__main__":
    main()
