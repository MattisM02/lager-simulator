"""Nimmt das gemalte Haar aus den Kopfbildern: python tools/scalp.py [Kopf ...]
Schreibt neben m107_head_bare.jpg ein m107_head_scalp.jpg: Kopfhaut, Schläfen und Nacken mit Haut gefüllt, für Frisuren aus
eigenen Strähnen. Gesicht und Ohren bleiben. Bilder: Microsoft Rocketbox (MIT), siehe HERKUNFT.md."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

FOLDER = "assets/characters/worker/"
# Je Kopf: Gesicht als Vieleck (Anteil des Bildes, linke Hälfte, wird gespiegelt), Ohr als Ellipse (Mitte, Halbmesser), Hals ab
HEADS = {
    "m101": dict(face=[(0.5, 0.17), (0.40, 0.18), (0.355, 0.24), (0.335, 0.30), (0.33, 0.5)], ear=(0.235, 0.345, 0.045, 0.075), neck=0.44),
    "m102": dict(face=[(0.5, 0.17), (0.41, 0.185), (0.375, 0.235), (0.345, 0.27), (0.33, 0.31), (0.33, 0.5)], ear=(0.25, 0.355, 0.04, 0.07), neck=0.47),
    "m105": dict(jaw=0.2, face=[(0.5, 0.21), (0.43, 0.22), (0.405, 0.24), (0.39, 0.27), (0.35, 0.33), (0.33, 0.5)], ear=(0.262, 0.375, 0.026, 0.05), neck=0.5),
    "m107": dict(face=[(0.5, 0.17), (0.40, 0.18), (0.36, 0.22), (0.345, 0.27), (0.34, 0.40), (0.33, 0.5)], ear=(0.242, 0.36, 0.045, 0.072), neck=0.47),
    "m108": dict(face=[(0.5, 0.17), (0.40, 0.18), (0.36, 0.22), (0.345, 0.27), (0.34, 0.40), (0.33, 0.5)], ear=(0.242, 0.36, 0.045, 0.072), neck=0.47),
    "sf003": dict(face=[(0.5, 0.155), (0.42, 0.175), (0.375, 0.215), (0.345, 0.26), (0.315, 0.32), (0.31, 0.5)], ear=(0.243, 0.36, 0.036, 0.062), neck=0.44),
    "sf004": dict(face=[(0.5, 0.165), (0.43, 0.185), (0.39, 0.225), (0.355, 0.27), (0.32, 0.32), (0.31, 0.46)], ear=(0.253, 0.36, 0.034, 0.062), neck=0.47),
    "f170": dict(face=[(0.5, 0.165), (0.42, 0.185), (0.375, 0.225), (0.345, 0.27), (0.315, 0.32), (0.31, 0.5)], ear=(0.243, 0.36, 0.038, 0.066), neck=0.44),
}


def blur(layer, wide):
    """Weichzeichner: dreimal der Mittelwert über ein Kästchen."""
    reach = max(1, round(wide))
    for axis in (0, 1) * 3:
        pad = [(0, 0)] * layer.ndim
        pad[axis] = (reach + 1, reach)
        total = np.cumsum(np.pad(layer, pad, mode="edge"), axis)
        many = layer.shape[axis]
        layer = (np.take(total, range(2 * reach + 1, 2 * reach + 1 + many), axis) - np.take(total, range(many), axis)) / (2 * reach + 1)
    return layer


def grow(mask, steps):
    return np.asarray(Image.fromarray(mask.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(steps * 2 + 1))) > 0


def around(layer):
    side = np.pad(layer, 1)
    return side[:-2, 1:-1] + side[2:, 1:-1] + side[1:-1, :-2] + side[1:-1, 2:]


def fill(image, hole, inside):
    """Setzt in die Lücke einen weichen Verlauf von ihrem Rand her, erst grob, dann fein."""
    size = image.shape[0]
    known = inside & ~hole
    if size > 16:
        half = size // 2
        weight = known.reshape(half, 2, half, 2).sum((1, 3))
        small = (image * known[..., None]).reshape(half, 2, half, 2, 3).sum((1, 3)) / np.maximum(weight, 1)[..., None]
        near = inside.reshape(half, 2, half, 2).any((1, 3))
        image = np.where(hole[..., None], fill(small, near & (weight == 0), near).repeat(2, 0).repeat(2, 1), image)
    else:
        image = np.where(hole[..., None], image[known].mean(0), image)
    count = np.maximum(around(inside.astype(float)), 1)
    for step in range(40):
        mean = np.stack([around(image[..., c] * inside) for c in range(3)], -1) / count[..., None]
        image = np.where(hole[..., None], mean, image)
    return image


for name in sys.argv[1:] or HEADS:
    place = HEADS[name]
    path = FOLDER + name + "_head_bare.jpg"
    image = np.asarray(Image.open(path if os.path.exists(path) else path.replace("_bare", "_color")).convert("RGB")).astype(float)
    size = image.shape[0]
    mask = Image.new("L", (size, size))
    draw = ImageDraw.Draw(mask)
    half = place["face"]
    draw.polygon([(x * size, y * size) for x, y in half] + [((1 - x) * size, y * size) for x, y in reversed(half)], fill=255)
    for side in (0, 1):
        x, y, wide, high = place["ear"]
        x = 1 - x if side else x
        draw.ellipse([(x - wide) * size, (y - high) * size, (x + wide) * size, (y + high) * size], fill=255)
        # Der obere und hintere Rand des Ohrs liegt oft im Haar: nur als Bild behalten, nicht als Quelle für die Haut.
    keep = np.asarray(mask) > 0
    rim = np.zeros((size, size), bool)
    down, across = np.mgrid[0:size, 0:size] / size
    # Kinn und Kiefer sind im Bild schon Haut, mit Bartschatten.
    keep |= (down > 0.42) & (np.abs(across - 0.5) < place.get("jaw", 0.26))
    for side in (0, 1):
        x, y, wide, high = place["ear"]
        far = ((across - (1 - x if side else x)) / wide) ** 2 + ((down - y) / high) ** 2
        rim |= (far > 0.55) & (far <= 1.1)
    row = np.arange(size)[:, None] / size
    # Der Hals bleibt, wo er schon Haut ist.
    cheek = np.median(image[int(size * 0.36):int(size * 0.42), int(size * 0.36):int(size * 0.40)].reshape(-1, 3), 0)
    soft = blur(image, size / 170)
    dark = np.abs(np.log((soft + 4) / (cheek + 4))).max(-1) > 0.34
    neck = (row > place["neck"]) & ~grow(dark, size // 100)
    # Außerhalb des Kopfes ist das Bild schwarz; dunkles Haar ist es nicht ganz.
    inside = (blur((image.sum(-1) > 6).astype(float), size / 250) > 0.5) & (row < 0.88) | (row < 0.5)
    hole = inside & ~keep & ~neck & (row < 0.55)
    hole |= rim & dark & keep
    done = fill(image, hole | rim, inside)
    # Der Rand zum Haar ist im Bild beschattet: zur Hautfarbe von Stirn und Wange hin aufhellen.
    brow = np.median(image[int(size * 0.2):int(size * 0.24), int(size * 0.44):int(size * 0.56)].reshape(-1, 3), 0)
    done = done * 0.35 + (cheek + brow) * 0.325
    # Poren und Flecken der Stirn, damit die Kopfhaut nicht wie Wachs aussieht
    patch = image[int(size * 0.195):int(size * 0.225), int(size * 0.43):int(size * 0.57)]
    grain = np.clip(patch - blur(patch, size / 200), -9, 9)
    grain -= grain.mean((0, 1))
    grain = np.concatenate([np.concatenate([grain, grain[:, ::-1]], 1), np.concatenate([grain[::-1], grain[::-1, ::-1]], 1)], 0)
    grain = np.tile(grain, (size // grain.shape[0] + 1, size // grain.shape[1] + 1, 1))[:size, :size]
    edge = np.clip(blur(hole.astype(float), size / 70) * 1.15, 0, 1)[..., None] * inside[..., None]
    result = image * (1 - edge) + (done + grain * 0.8) * edge
    Image.fromarray(np.clip(result, 0, 255).astype(np.uint8)).save(FOLDER + name + "_head_scalp.jpg", quality=90)
    print(name, size, "%.0f %% gefüllt" % (hole.mean() * 100))
