"""Builds the chapter I marketing kit: character poses cut from the cast sheets,
background art and baked scenery sprites, each at original size and enlarged
4x with crisp pixels for carousels and posts.

Usage: python tools/marketing_kit.py <output folder>
Run tools/capture_marketing.gd first to add the clean in-game scenes.
"""
import os
import shutil
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CELL = 192
SCALE = 4

# sheet, rows {name: row}, standout poses [(name, row, column)]
CAST = {
    "01_Erasyl_Ерасыл": ("youth", {"idle": 0, "run": 1, "jump": 2, "attack": 3, "hurt": 4, "super": 5},
                          [("stand", 0, 0), ("run", 1, 3), ("jump", 2, 4), ("spear-thrust", 3, 4), ("spear-swing", 3, 8), ("power-strike", 5, 6)]),
    "02_Elder_Жылқышы-ата": ("elder", {"idle": 0, "talk": 1, "point": 2, "bless": 3},
                             [("stand", 0, 0), ("talk", 1, 4), ("point", 2, 6)]),
    "03_Boar_Қабан": ("boar", {"idle": 0, "run": 1, "windup": 2, "hurt": 3},
                      [("stand", 0, 0), ("charge", 1, 3), ("windup", 2, 5), ("hurt", 3, 2)]),
    "04_Horses_Жылқылар": ("herd", {"graze": 0, "gallop": 1, "rear": 2},
                           [("stand", 0, 0), ("gallop", 1, 3), ("gallop-2", 1, 8)]),
}
# In-game tints of the three wild boar breeds.
BOAR_KINDS = {"piglet_торай": (0xE4, 0xC4, 0xA2), "boar_қабан": (0xD9, 0xC2, 0xA8), "tusker_азулы-қабан": (0xC9, 0xB2, 0x9A)}
BACKGROUNDS = {
    "zaysan-highlands.png": "01_Zaysan-panorama_фон-Зайсан.png",
    "zaysan-willow.png": "02_willow_тал.png",
    "trail-strata.png": "03_ground-strata_жер-қабаттары.png",
    "practice-dummy.png": "04_practice-dummy_қуыршақ.png",
}


def trimmed(img):
    box = img.getbbox()
    return img.crop(box) if box else img


def save_pair(img, folder, name):
    os.makedirs(folder, exist_ok=True)
    img.save(os.path.join(folder, name + ".png"))
    big = img.resize((img.width * SCALE, img.height * SCALE), Image.NEAREST)
    os.makedirs(os.path.join(folder, "x4"), exist_ok=True)
    big.save(os.path.join(folder, "x4", name + "_x4.png"))


def tint(img, rgb):
    r, g, b, a = img.split()
    r = r.point(lambda v: v * rgb[0] // 255)
    g = g.point(lambda v: v * rgb[1] // 255)
    b = b.point(lambda v: v * rgb[2] // 255)
    return Image.merge("RGBA", (r, g, b, a))


def main(out):
    chars = os.path.join(out, "1_Characters_Кейіпкерлер")
    for folder, (sheet, rows, poses) in CAST.items():
        src = Image.open(os.path.join(ROOT, "art/animation/cast", sheet + ".png")).convert("RGBA")
        base = os.path.join(chars, folder)
        for name, row, col in poses:
            frame = trimmed(src.crop((col * CELL, row * CELL, col * CELL + CELL, row * CELL + CELL)))
            save_pair(frame, base, name)
        for name, row in rows.items():
            if row * CELL >= src.height:
                continue
            strip = src.crop((0, row * CELL, src.width, row * CELL + CELL))
            save_pair(strip, os.path.join(base, "animation-strips"), "%s_12-frames" % name)
        if sheet == "boar":
            stand = trimmed(src.crop((0, 0, CELL, CELL)))
            for kind, rgb in BOAR_KINDS.items():
                save_pair(tint(stand, rgb), os.path.join(base, "breeds"), kind)
    bg = os.path.join(out, "2_Backgrounds_Фон")
    os.makedirs(bg, exist_ok=True)
    for src, dst in BACKGROUNDS.items():
        shutil.copy(os.path.join(ROOT, "art/animation", src), os.path.join(bg, dst))
    flora = os.path.join(out, "3_Scenery_Өсімдіктер")
    baked = os.path.join(ROOT, "art/flora_baked")
    origins = {}
    for line in open(os.path.join(baked, "index.cfg"), encoding="utf-8"):
        if "=[Vector2(" in line:
            key, rest = line.split("=", 1)
            x, y = rest.split("Vector2(")[1].split(")")[0].split(",")
            origins[key] = (int(float(x)), int(float(y)))
    def sprite(key):
        return Image.open(os.path.join(baked, "f4_%s.png" % key)).convert("RGBA")
    groups = {}
    for key in origins:
        kind = key.rstrip("0123456789")
        if kind.startswith("reed") and kind != "reeds":
            continue
        groups.setdefault(kind, []).append(key)
    names = {"willowfalse": "willow-tree", "willowtrue": "dead-tree", "rock": "rock", "clay": "clay-mesa",
             "teresken": "teresken", "saxaul": "saxaul", "grass_tuft": "grass", "reeds": "reeds",
             "calligonum": "calligonum", "anabasis": "anabasis", "ferula": "ferula"}
    for key in origins:
        if key.startswith("willow"):
            groups.setdefault("willow" + ("true" if key.endswith("true") else "false"), []).append(key)
    for kind, label in names.items():
        keys = sorted(groups.get(kind, []))[:4]
        for i, key in enumerate(keys):
            img = sprite(key)
            ox, oy = origins[key]
            layers = [(img, ox, oy)]
            if label == "willow-tree":
                skey = "strands" + key[len("willow"):-len("false")]
                if skey in origins:
                    layers.append((sprite(skey),) + origins[skey])
            if label == "saxaul":
                tkey = "twigs" + key[len("saxaul"):]
                if tkey in origins:
                    layers.append((sprite(tkey),) + origins[tkey])
            left = max(o[1] for o in layers)
            top = max(o[2] for o in layers)
            w = max(left - o[1] + o[0].width for o in layers)
            h = max(top - o[2] + o[0].height for o in layers)
            canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            for im, x, y in layers:
                canvas.alpha_composite(im, (left - x, top - y))
            save_pair(trimmed(canvas), os.path.join(flora, label), "%s_%d" % (label, i + 1))
    print("Kit written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
