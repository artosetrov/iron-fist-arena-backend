#!/usr/bin/env python3
"""
Cut the things on the open world's map (the card's big figure and the marker's
small icon) and the card's windows into Assets.xcassets/OpenWorld.

Masters are the raw Higgsfield PNGs, named as in PIECES and SHEETS below (job
ids: docs/08_prompts/OPEN_WORLD_PROMPTS.md). Sheets hold nine things in a 3 x 3
grid. The windows and the blurred map are cut from art already in the project.

    pip install opencv-python-headless numpy pillow imagequant
    python3 scripts/world_point_assets.py <masters dir>
"""
import glob, json, os, sys
import cv2
import numpy as np
from PIL import Image
import imagequant

ASSETS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                      "Hexbound", "Hexbound", "Resources", "Assets.xcassets")
OUT = os.path.join(ASSETS, "OpenWorld")

FIGURE, DRAGON, ICON = 230, 300, 56  # longest side, points
PIECES = {"cart": "g", "sword": "g", "stones": "m", "rock": "m", "dragon": "g"}
SHEETS = {
    "sheet-a": "colossus bones mill camp tower pines skull bell wheel".split(),
    "sheet-b": "ice graves shallows pool lantern dice shore gallery burrow".split(),
}
# The part of a boss pit the card's window shows: top and bottom, share of its height.
PIT = (560 / 2720, 1400 / 2720)
WINDOW = 300  # width, points


def keyed(im, mode):
    """Premultiplied RGBA floats, cropped to the paint. `im` is RGB."""
    r, g, b = cv2.split(im.astype(np.float32))
    d = (g - np.maximum(r, b)) if mode == "g" else (np.minimum(r, b) - g)
    a = np.clip(1 - (d - 30) / 130, 0, 1)
    if mode == "g":
        g = np.minimum(g, np.maximum(r, b))
    else:
        spill = np.clip(np.minimum(r, b) - g, 0, None)
        r, b = r - spill, b - spill
    ys, xs = np.where(a > 0.25)
    art = np.dstack([r * a, g * a, b * a, a * 255])
    return art[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def cells(path, names):
    """Each thing of a sheet on its own, whole even where it leans over its cell."""
    im = np.asarray(Image.open(path).convert("RGB"))
    height, width = im.shape[:2]
    c = im.astype(np.int16)
    paint = (np.minimum(c[..., 0], c[..., 2]) - c[..., 1] < 90).astype(np.uint8)
    small = cv2.dilate(cv2.resize(paint, (width // 8, height // 8), interpolation=cv2.INTER_AREA), np.ones((3, 3), np.uint8))
    count, labels, _, centers = cv2.connectedComponentsWithStats(small)
    owner = np.full(count, -1, np.int16)
    for i in range(1, count):
        owner[i] = int(centers[i][1] * 3 // small.shape[0]) * 3 + int(centers[i][0] * 3 // small.shape[1])
    owner = cv2.resize(owner[labels], (width, height), interpolation=cv2.INTER_NEAREST)
    for i, name in enumerate(names):
        yield name, np.where((owner == i)[..., None], im, np.array([255, 0, 255], np.uint8))


def write_set(name, savers, ext):
    folder = os.path.join(OUT, name + ".imageset")
    os.makedirs(folder, exist_ok=True)
    images = []
    for scale, save in savers:
        filename = name + ("" if scale == 1 else f"@{scale}x") + "." + ext
        save(os.path.join(folder, filename))
        images.append({"filename": filename, "idiom": "universal", "scale": f"{scale}x"})
    with open(os.path.join(folder, "Contents.json"), "w") as fh:
        json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, fh, indent=2)
        fh.write("\n")


def write_art(name, art, points):
    def saver(scale):
        k = points * scale / max(art.shape[:2])
        small = cv2.resize(art, None, fx=k, fy=k, interpolation=cv2.INTER_AREA)
        small[:, :, :3] /= np.maximum(small[:, :, 3:] / 255, 1e-3)
        image = Image.fromarray(np.clip(small, 0, 255).astype(np.uint8), "RGBA")
        return lambda path: imagequant.quantize_pil_image(image, dithering_level=1.0, max_colors=256,
                                                          min_quality=0, max_quality=92).save(path)
    write_set(name, [(s, saver(s)) for s in (1, 2, 3)], "png")


def bundled(name):
    files = [f for f in glob.glob(os.path.join(ASSETS, "**", name + ".*set", "*"), recursive=True) if not f.endswith("json")]
    return Image.open(max(files, key=os.path.getsize))


def premultiplied(image):
    art = np.asarray(image.convert("RGBA")).astype(np.float32)
    art[:, :, :3] *= art[:, :, 3:] / 255
    ys, xs = np.where(art[:, :, 3] > 60)
    return art[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def main(masters):
    things = {name: keyed(np.asarray(Image.open(os.path.join(masters, name + ".png")).convert("RGB")), mode)
              for name, mode in PIECES.items()}
    for sheet, names in SHEETS.items():
        for name, cell in cells(os.path.join(masters, sheet + ".png"), names):
            things[name] = keyed(cell, "m")
    dragon = things.pop("dragon")
    write_art("world-dragon", dragon, DRAGON)
    side = dragon.shape[1] * 0.42  # his face, for the plate on the map
    x, y = int(dragon.shape[1] * 0.12), int(dragon.shape[0] * 0.30)
    write_art("world-dragon-face", dragon[y:int(y + side), x:int(x + side)], 34)
    for name, art in things.items():
        write_art("spot-" + name, art, FIGURE)
        write_art("spot-icon-" + name, art, ICON)
    # The wreck's chest is already in the game; it only needs the icon.
    write_art("spot-icon-chest", premultiplied(bundled("rush-ui-treasure-chest")), ICON)

    # The marker: the kit's hexagon with a dark bed for the icon.
    frame = np.asarray(bundled("fk-seal-frame").convert("RGBA")).astype(np.float32)
    frame[:, :, :3] *= frame[:, :, 3:] / 255
    height, width = frame.shape[:2]
    bed = np.zeros((height, width, 4), np.float32)
    cv2.circle(bed, (width // 2, height // 2), int(width * 0.3), (24, 22, 26, 255), -1)
    pin = frame + bed * (1 - frame[:, :, 3:] / 255)
    ys, xs = np.where(pin[:, :, 3] > 60)
    write_art("spot-pin", pin[ys.min():ys.max() + 1, xs.min():xs.max() + 1], 66)

    for folder in sorted(glob.glob(os.path.join(ASSETS, "bg-pit-*.imageset"))):
        name = os.path.basename(folder)[len("bg-pit-"):-len(".imageset")]
        pit = bundled("bg-pit-" + name).convert("RGB")
        pit = pit.crop((0, round(pit.height * PIT[0]), pit.width, round(pit.height * PIT[1])))
        write_set("world-window-" + name, [
            (s, lambda path, s=s: pit.resize((WINDOW * s, round(WINDOW * s * pit.height / pit.width)), Image.LANCZOS)
                .save(path, quality=80)) for s in (1, 2, 3)], "jpg")

    # Behind a thing on the map: the land it stands on, out of focus.
    land = np.asarray(bundled("open-world-map").convert("RGB").resize((750, 1000), Image.LANCZOS))
    write_set("open-world-blur", [(1, lambda path: Image.fromarray(cv2.GaussianBlur(land, (0, 0), 2)).save(path, quality=80))], "jpg")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
