#!/usr/bin/env python3
"""
Cut the windows of the places on the open world's map (`spot-window-<art>`), and
the pieces of the chain a closed place is locked with, into Assets.xcassets/OpenWorld.

Masters are the raw Higgsfield PNGs, 16:9, named by the spot's art (job ids:
docs/08_prompts/OPEN_WORLD_PROMPTS.md). The chain, the tower with its torch out
and the eyes in the cave are cut from art already in the project.

    pip install opencv-python-headless numpy pillow
    python3 scripts/world_spot_windows.py <masters dir>
"""
import glob, os, sys
import cv2
import numpy as np
from PIL import Image

from world_point_assets import OUT, bundled, write_set

WINDOW = 380   # width, points: a little wider than the card's window
CHAIN = 26     # height of the chain across the sill, points
EYES = 55      # width of the two eyes, points


def resized(image, width, height, ext):
    def saver(scale):
        small = image.resize((round(width * scale), round(height * scale)), Image.LANCZOS)
        return (lambda path: small.save(path, quality=82)) if ext == "jpg" else (lambda path: small.save(path, optimize=True))
    return [(s, saver(s)) for s in (1, 2, 3)]


def molten(rgba, gain):
    """Red-hot iron, or wood that glows: the light of the paint kept, its colour replaced."""
    art = np.asarray(rgba).astype(np.float32)
    light = np.clip(art[..., :3].mean(-1) / 255 * gain, 0, 1)
    stops = [0, 0.25, 0.5, 0.75, 1]
    ramp = ([28, 150, 236, 255, 255], [8, 32, 96, 178, 240], [4, 10, 20, 54, 170])
    hot = [np.interp(light, stops, channel) for channel in ramp]
    return Image.fromarray(np.stack(hot + [art[..., 3]], -1).astype(np.uint8), "RGBA")


def without_torch(tower):
    """The watchtower with nobody to keep its fire. Numbers are pixels of `spot-tower@3x`."""
    art = np.asarray(tower).copy()
    y, x = np.mgrid[:art.shape[0], :art.shape[1]]
    r, g, a = (art[..., i].astype(int) for i in (0, 1, 3))
    fire = (x > 399) & (y > 125) & (y < 216) & (a > 0) & (r > 165)
    fire &= ~((y > 194) & (r < 205)) & ~((y < 149) & (x < 425))
    rim = (cv2.dilate(fire.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0) & (r > 95) & (g < 95) & (x > 397)
    fire |= rim | ((x > 397) & (y > 149) & (y < 192)) | ((x > 425) & (y <= 149))
    art[fire, 3] = 0
    return Image.fromarray(art, "RGBA")


def violet(eyes):
    """The bosses' eyes in the dragon's colour: it is his cave the watchman looks at."""
    art = np.asarray(eyes.convert("RGBA"))
    hsv = cv2.cvtColor(art[..., :3], cv2.COLOR_RGB2HSV)
    hsv[..., 0] = np.where(hsv[..., 1] > 40, 140, hsv[..., 0])
    return Image.fromarray(np.dstack([cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB), art[..., 3]]), "RGBA")


def main(masters):
    for path in sorted(glob.glob(os.path.join(masters, "*.png"))):
        art = os.path.splitext(os.path.basename(path))[0]
        window = Image.open(path).convert("RGB")
        write_set("spot-window-" + art, resized(window, WINDOW, WINDOW * window.height / window.width, "jpg"), "jpg")

    link = bundled("lair-chain").convert("RGBA").rotate(90, expand=True)
    for name, art in (("world-chain", link), ("world-chain-hot", molten(link, 1.75))):
        write_set(name, resized(art, CHAIN * link.width / link.height, CHAIN, "png"), "png")

    tower = without_torch(bundled("spot-tower").convert("RGBA"))
    write_set("spot-tower-cold", resized(tower, tower.width / 3, tower.height / 3, "png"), "png")
    eyes = violet(bundled("fx-boss-eyes"))
    write_set("spot-tower-eyes", resized(eyes, EYES, EYES * eyes.height / eyes.width, "png"), "png")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
