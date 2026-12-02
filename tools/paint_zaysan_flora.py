"""Paint pixel-art plants and rocks of the Zaysan basin into one sheet.

Species follow the basin's real vegetation: riverside poplar groves, saxaul
and teresken on the dry slopes near Kiin-Kerish, calligonum on the sands,
saltwort (Anabasis) and ferula on variegated clays, and banded clay
outcrops of the Kiin-Kerish kind.

Run:  python tools/paint_zaysan_flora.py
Output: art/animation/zaysan-flora.png, 4 x 2 cells of 256 px, each sprite
standing on the bottom centre of its cell. Drawn at half resolution, then
doubled with nearest-neighbour scaling so pixels stay crisp.
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image

CELL = 128  # logical pixels per cell before doubling
ORDER = ["poplar", "saxaul", "calligonum", "teresken", "anabasis", "ferula", "clay_rock", "clay_mound"]


def hexc(value):
    value = value.lstrip("#")
    return np.array([int(value[i:i + 2], 16) for i in (0, 2, 4)] + [255], dtype=np.uint8)


class Canvas:
    def __init__(self, seed):
        self.px = np.zeros((CELL, CELL, 4), dtype=np.uint8)
        self.rng = random.Random(seed)

    def dot(self, x, y, color):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < CELL and 0 <= y < CELL:
            self.px[y, x] = color

    def disc(self, cx, cy, r, color):
        for y in range(int(cy - r - 1), int(cy + r + 2)):
            for x in range(int(cx - r - 1), int(cx + r + 2)):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    self.dot(x, y, color)

    def ellipse(self, cx, cy, rx, ry, color):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                    self.dot(x, y, color)

    def line(self, x0, y0, x1, y1, color, width=1.0):
        steps = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for i in range(steps + 1):
            t = i / steps
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            if width <= 1.0:
                self.dot(x, y, color)
            else:
                self.disc(x, y, width / 2.0, color)

    def opaque(self):
        return self.px[:, :, 3] > 0

    def outline(self, color):
        solid = self.opaque()
        edge = np.zeros_like(solid)
        edge[1:, :] |= solid[:-1, :]
        edge[:-1, :] |= solid[1:, :]
        edge[:, 1:] |= solid[:, :-1]
        edge[:, :-1] |= solid[:, 1:]
        edge &= ~solid
        self.px[edge] = color


def shade(canvas, light, dark, strength=0.5):
    """Lighten pixels toward the upper left, darken toward the lower right."""
    solid = canvas.opaque()
    ys, xs = np.nonzero(solid)
    if len(xs) == 0:
        return
    cx, cy = xs.mean(), ys.mean()
    span = max(int(np.ptp(xs)), int(np.ptp(ys)), 1)
    for y, x in zip(ys, xs):
        k = ((cx - x) * 0.6 + (cy - y)) / span
        jitter = canvas.rng.random() * 0.25
        if k + jitter > 0.32 * (1.0 / strength):
            canvas.px[y, x] = light
        elif k - jitter < -0.30 * (1.0 / strength):
            canvas.px[y, x] = dark


def poplar(c):
    bark, bark_light, bark_dark = hexc("6e6150"), hexc("9c8c74"), hexc("463c31")
    leaf = [hexc("3d5e2a"), hexc("557d35"), hexc("6e9a40"), hexc("8db352"), hexc("a9c464")]
    base = CELL - 2
    # Trunk with two forks.
    for y in range(base, 56, -1):
        w = 6.5 - (base - y) * 0.04
        x = 64 + math.sin(y * 0.09) * 1.5
        c.line(x - w / 2, y, x + w / 2, y, bark)
        c.dot(x - w / 2, y, bark_light)
        c.dot(x + w / 2, y, bark_dark)
    for dx, top in ((-14, 30), (12, 26), (-4, 18)):
        c.line(64, 70, 64 + dx, top, bark, 2.2)
    # Columnar crown of overlapping leaf clumps, shaded light-to-dark.
    clumps = []
    for i in range(90):
        t = (i + c.rng.random()) / 90.0
        cy = 10 + t * 74
        half = 25 * math.sin(math.pi * min(1.0, 0.12 + t * 0.9)) + 4
        cx = 64 + ((i * 0.618) % 1.0 * 2 - 1) * half
        clumps.append((cx, cy, 4.5 + c.rng.random() * 4))
    clumps.sort(key=lambda p: p[1])
    for cx, cy, r in clumps:
        c.disc(cx, cy, r, leaf[1])
    for cx, cy, r in clumps:
        c.disc(cx - r * 0.25, cy - r * 0.3, r * 0.65, leaf[2])
    for cx, cy, r in clumps:
        if cx < 64 and cy < 60:
            c.disc(cx - r * 0.4, cy - r * 0.45, r * 0.35, leaf[3])
    for cx, cy, r in clumps:
        if cx > 66 or cy > 70:
            c.disc(cx + r * 0.35, cy + r * 0.4, r * 0.45, leaf[0])
    for _ in range(140):
        x, y = c.rng.randrange(30, 98), c.rng.randrange(8, 88)
        if c.px[y, x, 3]:
            c.dot(x, y, leaf[4] if x < 62 and y < 55 else leaf[0])
    # Trunk shows through below the crown.
    for y in range(base, 84, -1):
        c.dot(63, y, bark_light)
    c.outline(hexc("1f2b16"))


def saxaul(c):
    bark, light, dark = hexc("7d7468"), hexc("a8a091"), hexc("4b443c")
    twig = [hexc("7f8f52"), hexc("9aaa62"), hexc("b6bf7c")]
    base = CELL - 2
    tips = []

    def branch(x, y, angle, length, width, depth):
        for _ in range(int(length)):
            angle += (c.rng.random() - 0.5) * 0.5
            nx, ny = x + math.cos(angle) * 1.2, y - math.sin(angle) * 1.2
            c.line(x, y, nx, ny, bark, width)
            c.dot(nx - width * 0.4, ny, light)
            c.dot(nx + width * 0.4, ny, dark)
            x, y = nx, ny
            width = max(1.0, width * 0.985)
        if depth > 0:
            for k in range(2):
                branch(x, y, angle + (k - 0.5) * 1.1, length * 0.62, width * 0.7, depth - 1)
        else:
            tips.append((x, y))

    for start in (math.pi * 0.58, math.pi * 0.44, math.pi * 0.72):
        branch(64, base, start, 26, 4.2, 3)
    # Drooping jointed green twigs hang from each branch tip.
    for x, y in tips:
        for k in range(6):
            sx = x + c.rng.randint(-5, 5)
            sy = y + c.rng.randint(-4, 2)
            col = twig[c.rng.randrange(3)]
            for j in range(c.rng.randint(4, 9)):
                c.dot(sx + math.sin(j * 0.7 + k) * 1.2, sy + j, col)
    c.outline(hexc("2a271f"))


def calligonum(c):
    twig, twig_light = hexc("8a4b33"), hexc("b5673f")
    green = hexc("9aae5c")
    fruit, fruit_light = hexc("cf6176"), hexc("f2a3ad")
    base = CELL - 2
    for i in range(40):
        angle = math.pi * (0.12 + 0.76 * c.rng.random())
        x, y = 64 + c.rng.uniform(-6, 6), base
        length = c.rng.uniform(16, 38)
        for s in range(int(length)):
            angle += (0.35 if s % 6 < 3 else -0.35)
            x += math.cos(angle) * 1.1
            y -= abs(math.sin(angle)) * 1.1
            c.dot(x, y, twig_light if s % 5 == 0 else twig)
        c.dot(x, y, green)
        c.dot(x + 1, y - 1, green)
    for _ in range(12):
        fx, fy = 64 + c.rng.uniform(-30, 30), base - c.rng.uniform(14, 34)
        c.disc(fx, fy, 2.2, fruit)
        c.dot(fx - 1, fy - 1, fruit_light)
        for k in range(6):
            a = k * math.pi / 3
            c.dot(fx + math.cos(a) * 3.2, fy + math.sin(a) * 3.2, fruit)
    c.outline(hexc("3a2017"))


def teresken(c):
    tones = [hexc("8f907a"), hexc("aaa991"), hexc("c6c4ab"), hexc("dedbc4")]
    base = CELL - 2
    for _ in range(900):
        a = c.rng.random() * math.pi
        r = math.sqrt(c.rng.random())
        x = 64 + math.cos(a) * r * 26
        y = base - math.sin(a) * r * 17
        k = min(3, max(0, int((64 - x) / 18 + (base - y) / 10 + c.rng.random() * 1.5)))
        c.dot(x, y, tones[k])
    for k in range(9):
        c.line(64 + (k - 4) * 4, base, 64 + (k - 4) * 6, base - 12, hexc("7c6c55"))
    c.outline(hexc("3a3a2c"))


def anabasis(c):
    stem, stem_dark, tip = hexc("a7b04f"), hexc("6d7a34"), hexc("b5583d")
    base = CELL - 2
    for i in range(22):
        angle = math.pi * (0.2 + 0.6 * i / 21) + c.rng.uniform(-0.1, 0.1)
        length = c.rng.uniform(9, 20)
        x, y = 64.0, float(base)
        for s in range(int(length)):
            x += math.cos(angle) * 1.0
            y -= math.sin(angle) * 1.0
            c.dot(x, y, stem_dark if s % 4 == 0 else stem)
        c.dot(x, y, tip)
        c.dot(x, y - 1, tip)
    c.outline(hexc("2d3315"))


def ferula(c):
    stalk, stalk_dark = hexc("a0a052"), hexc("6f6f35")
    yellow, yellow_light = hexc("d9b43b"), hexc("f2d56b")
    leaf = hexc("8a9d5c")
    base = CELL - 2
    c.line(64, base, 63, base - 92, stalk, 2.4)
    c.line(65, base, 64, base - 92, stalk_dark, 1)
    for cx, cy, rays in ((63, base - 96, 9), (52, base - 74, 6), (75, base - 66, 6)):
        if (cx, cy) != (63, base - 96):
            c.line(64, cy + 14, cx, cy, stalk, 1.6)
        for k in range(rays):
            a = math.pi * (0.1 + 0.8 * k / (rays - 1))
            ex, ey = cx + math.cos(a) * 9, cy - math.sin(a) * 6
            c.line(cx, cy, ex, ey, stalk_dark)
            c.disc(ex, ey, 1.6, yellow)
            c.dot(ex - 1, ey - 1, yellow_light)
    # Feathery basal leaves.
    for k in range(10):
        a = math.pi * (0.08 + 0.84 * k / 9)
        for s in range(14):
            c.dot(64 + math.cos(a) * s * 1.4, base - math.sin(a) * s * 0.7 - 1, leaf)
            if s % 3 == 0:
                c.dot(64 + math.cos(a) * s * 1.4 + 1, base - math.sin(a) * s * 0.7 - 3, leaf)
    c.outline(hexc("2f3018"))


def clay(c, width, height, seed_shift):
    """Rounded, wind-worn badland mound with horizontal colour bands."""
    bands = [hexc("efe3cc"), hexc("e0bf93"), hexc("d58a55"), hexc("b85a34"), hexc("ead6b2"), hexc("cc7442"), hexc("a3472c")]
    base = CELL - 2
    x0 = 64 - width // 2
    profile = []
    for i in range(width):
        t = i / (width - 1)
        dome = math.sin(t * math.pi) ** 0.75
        shoulders = 0.10 * math.sin(t * math.pi * 3 + seed_shift) + 0.05 * math.sin(t * math.pi * 7 + seed_shift * 2)
        # Flat-topped, as erosion leaves the harder cap layer.
        profile.append(height * min(1.0, dome * 1.12 + shoulders))
    band_h = max(4, height // 7)
    for i, h in enumerate(profile):
        x = x0 + i
        top = int(base - h)
        for y in range(top, base + 1):
            depth = y - top
            wave = math.sin(i * 0.09 + seed_shift) * 1.5
            col = bands[int((base - y + wave) / band_h) % len(bands)].copy()
            # Light from the upper left, shadowed right flank.
            if i > width * 0.62:
                f = 0.86 - 0.12 * (i - width * 0.62) / (width * 0.38)
                col[:3] = (col[:3] * f).astype(np.uint8)
            elif i < width * 0.30 and depth < 6:
                col[:3] = np.minimum(255, col[:3].astype(int) + 18).astype(np.uint8)
            c.px[y, x] = col
        # Sparse vertical rills cut by rain.
        if i % 9 == (seed_shift % 9) and h > 10:
            for y in range(top + 3, base - 2):
                if (y + i) % 3:
                    shadowed = (c.px[y, x, :3].astype(int) * 0.74).astype(np.uint8)
                    c.px[y, x, :3] = shadowed
        if 0 <= top < CELL:
            c.px[top, x] = hexc("f7efdf") if i < width * 0.55 else hexc("dcc49d")
    c.outline(hexc("4a2419"))


PAINTERS = {
    "poplar": poplar,
    "saxaul": saxaul,
    "calligonum": calligonum,
    "teresken": teresken,
    "anabasis": anabasis,
    "ferula": ferula,
    "clay_rock": lambda c: clay(c, 112, 60, 3),
    "clay_mound": lambda c: clay(c, 74, 40, 9),
}


def main():
    root = Path(__file__).resolve().parent.parent
    sheet = Image.new("RGBA", (CELL * 4 * 2, CELL * 2 * 2), (0, 0, 0, 0))
    for index, name in enumerate(ORDER):
        canvas = Canvas(1000 + index * 17)
        PAINTERS[name](canvas)
        tile = Image.fromarray(canvas.px, "RGBA").resize((CELL * 2, CELL * 2), Image.NEAREST)
        sheet.paste(tile, ((index % 4) * CELL * 2, (index // 4) * CELL * 2))
    out = root / "art" / "animation" / "zaysan-flora.png"
    sheet.save(out)
    print("saved", out)


if __name__ == "__main__":
    main()
