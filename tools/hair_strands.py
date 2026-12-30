"""Malt die Haarsträhnen für assets/shaders/hair.gdshader: python tools/hair_strands.py
Schreibt assets/textures/hair_strands.png, vier Karten nebeneinander, oben die Wurzel, unten die Spitzen:
dicht, locker, dünn, einzelne Härchen. Rot: Helligkeit der Strähne. Grün: wie weit oben sie liegt. Blau: eigener Ton. Alpha: Deckung.
Alles selbst gerechnet, keine Vorlage."""
import numpy as np
from PIL import Image

SIZE, FINE = 256, 4
#        Haare, Dicke (Bildpunkte), Büschel, Ansatz weich bis, Spitzen ab, so schnell wird ein Haar vor seinem Ende dünn
CARDS = [(300, 1.6, 9, 0.02, 0.93, 0.06), (130, 1.5, 6, 0.09, 0.82, 0.12), (46, 1.25, 4, 0.16, 0.42, 0.22), (13, 1.1, 5, 0.04, 0.35, 0.22)]
dice = np.random.default_rng(11)
high, wide = SIZE * 2 * 2, SIZE * FINE
sheet = np.zeros((SIZE * 2, SIZE * 4, 4), np.uint8)
down = (np.arange(high) + 0.5) / high
across = (np.arange(wide) + 0.5) / wide * SIZE

for card, (count, thick, tufts, soft, ragged, taper) in enumerate(CARDS):
    shade = np.full((high, wide), 0.25)
    top = np.zeros((high, wide))
    tone = np.full((high, wide), 0.5)
    cover = np.zeros((high, wide))
    centers = np.sort(dice.uniform(0.12, 0.88, tufts))
    ends = dice.uniform(min(ragged + 0.05, 0.98), 1.0, tufts)
    for i in range(count):
        level = i / count
        start = dice.uniform(0.05, 0.95)
        tuft = int(np.argmin(abs(centers - start)))
        # Zur Spitze hin laufen die Haare in Büscheln zusammen.
        pull = dice.uniform(0.25, 0.8)
        aim = start + (centers[tuft] - start) * pull
        sway = dice.uniform(-0.018, 0.018) * np.sin(down * dice.uniform(2, 7) + dice.uniform(0, 6))
        line = (start + (aim - start) * down ** 1.6 + sway) * SIZE
        end = min(ends[tuft] * dice.uniform(0.86 if ragged < 0.6 else 0.95, 1.04), 0.995)
        begin = dice.uniform(0.0, soft)
        width = thick * dice.uniform(0.7, 1.3) * np.clip((end - down) / taper, 0.0, 1.0) ** 0.6
        near = abs(across[None, :] - line[:, None])
        body = np.clip((width[:, None] - near) * 1.6, 0, 1) * ((down > begin) & (down < end))[:, None]
        round_ = np.clip(1 - (near / np.maximum(width, 0.01)[:, None]) ** 2, 0, 1)
        light = (0.35 + 0.65 * level) * dice.uniform(0.78, 1.15) * (0.72 + 0.28 * round_)
        shade = shade * (1 - body) + light * body
        top = top * (1 - body) + level * body
        tone = tone * (1 - body) + dice.uniform(0, 1) * body
        cover = np.maximum(cover, body)
    # Unter den Haaren keine schwarzen Ränder: Farbe der Nachbarn nach außen ziehen.
    out = []
    for layer in (shade, top, tone):
        full = layer * cover
        weight = cover.copy()
        for step in (1, 2, 4, 8, 16):
            for axis in (0, 1):
                full = full + np.roll(full, step, axis) + np.roll(full, -step, axis)
                weight = weight + np.roll(weight, step, axis) + np.roll(weight, -step, axis)
        out.append(np.where(cover > 0.02, layer, full / np.maximum(weight, 1e-6)))
    out.append(cover)
    for channel, layer in enumerate(out):
        small = layer.reshape(SIZE * 2, 2, SIZE, FINE).mean((1, 3))
        sheet[:, card * SIZE:(card + 1) * SIZE, channel] = np.clip(small * 255, 0, 255)
Image.fromarray(sheet).save("assets/textures/hair_strands.png", optimize=True)
