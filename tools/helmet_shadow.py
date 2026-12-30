"""Nimmt den gemalten Helmschatten aus den Kopfbildern, für Köpfe ohne Helm: python tools/helmet_shadow.py
Schreibt neben m107_head_color.jpg ein m107_head_bare.jpg. Bilder: Microsoft Rocketbox (MIT), siehe HERKUNFT.md."""
import numpy as np
from PIL import Image, ImageFilter

FOLDER = "assets/characters/worker/"
# Kopf -> Bereich der Kante: oben, unten, links, rechts als Anteil des Bildes
HEADS = {"m107": (0.208, 0.275, 0.02, 0.98), "f170": (0.168, 0.225, 0.345, 0.655),
         "m101": (0.195, 0.285, 0.02, 0.98), "m102": (0.205, 0.235, 0.37, 0.63)}

for name, (top, bottom, left, right) in HEADS.items():
    image = np.asarray(Image.open(FOLDER + name + "_head_color.jpg").convert("RGB")).astype(float)
    side = image.shape[0]
    t, b, l, r = (int(v * side) for v in (top, bottom, left, right))
    soft = Image.fromarray(image.mean(axis=2).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))
    gray = np.log(np.asarray(soft).astype(float) + 4.0)
    reach = 7
    step = np.zeros_like(gray)
    step[reach:-reach] = gray[2 * reach:] - gray[:-2 * reach]
    # Der Weg der Kante von links nach rechts: überall der größte Sprung von dunkel nach hell
    field = step[t:b, l:r]
    # Über den Augen nicht bis zu den Brauen hinunter
    for x in range(field.shape[1]):
        if abs((x + l) / side - 0.5) < 0.2:
            field[max(int(0.235 * side) - t, 0):, x] = min(field.min(), -1.0) if bottom > 0.235 else field[max(int(0.235 * side) - t, 0):, x]
    best = field.copy()
    back = np.zeros(field.shape, int)
    for x in range(1, field.shape[1]):
        around = np.stack([np.roll(best[:, x - 1], s) - abs(s) * 0.004 for s in (-2, -1, 0, 1, 2)])
        back[:, x] = around.argmax(axis=0)
        best[:, x] += around.max(axis=0)
    path = [int(best[:, -1].argmax())]
    for x in range(field.shape[1] - 1, 0, -1):
        path.append(int(np.clip(path[-1] - (-2, -1, 0, 1, 2)[back[path[-1], x]], 0, field.shape[0] - 1)))
    path = np.array(path[::-1]) + t
    wide = 9
    path = np.convolve(np.pad(path, wide, mode="edge"), np.ones(2 * wide + 1) / (2 * wide + 1), mode="valid").round().astype(int)
    middle = slice(int(len(path) * 0.38), int(len(path) * 0.62))
    ratios = [image[y + 8:y + 22, x].mean(axis=0) / image[y - 22:y - 8, x].mean(axis=0) for x, y in list(zip(range(l, r), path))[middle]]
    gain = np.median(ratios, axis=0)
    # Im Haar ist der Schatten schwächer als auf der Haut: Stirn fest, daneben nach Augenmaß der Spalten
    local = np.array([np.median([(image[y + 8:y + 22, x].mean() + 1) / (image[y - 22:y - 8, x].mean() + 1)
            for x, y in list(zip(range(l, r), path))[max(i - 60, 0):i + 60:6]]) for i in range(0, len(path), 12)])
    local = np.interp(np.arange(side), np.arange(l, r, 12)[:len(local)], np.clip(local, 1.0, 1.5))
    skin = np.clip((0.2 - np.abs(np.arange(side) / side - 0.5)) / 0.04, 0, 1)
    gain = gain[None, None, :] * skin[None, :, None] + (local * (1 - skin))[None, :, None]
    rows = np.arange(side)[:, None]
    line = np.interp(np.arange(side), np.arange(l, r), path)[None, :]
    above = line - rows
    weight = np.clip(above / 5.0 + 0.5, 0, 1) * np.clip(1.0 - (above - side * 0.10) / (side * 0.09), 0, 1)
    fade = np.interp(np.arange(side), [l - 60, l, r, r + 60], [0, 1, 1, 0])[None, :]
    weight = (weight * fade)[..., None]
    fixed = image * (1.0 + (gain - 1.0) * weight)
    # Der Saum selbst: über ein paar Punkte von oben nach unten überblenden
    for x, y in zip(range(l, r), path):
        reach_up, reach_down = y - 13, y + 13
        share = np.linspace(0, 1, 27)[:, None]
        blend = fixed[reach_up - 4:reach_up + 1, x].mean(axis=0) * (1 - share) + fixed[reach_down:reach_down + 5, x].mean(axis=0) * share
        soft_edge = np.clip((13 - np.abs(np.arange(-13, 14))) / 5.0, 0, 1)[:, None] * fade[0, x] * (0.85 if abs(x / side - 0.5) < 0.16 else 0.4)
        fixed[reach_up:reach_down + 1, x] = fixed[reach_up:reach_down + 1, x] * (1 - soft_edge) + blend * soft_edge
    Image.fromarray(np.clip(fixed, 0, 255).astype(np.uint8)).save(FOLDER + name + "_head_bare.jpg", quality=92)
    print(name, "Kante bei", path.min(), path.max(), "Faktor", gain[0, ::256].round(2).tolist())
