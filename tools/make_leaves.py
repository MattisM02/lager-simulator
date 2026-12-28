"""Zeichnet assets/textures/leaves.png: Zweige mit Blättern für die Laubkärtchen der Bäume."""
import numpy as np
from PIL import Image

SIZE = 512
rng = np.random.default_rng(5)
color = np.zeros((SIZE, SIZE, 3))
alpha = np.zeros((SIZE, SIZE))
ys, xs = np.mgrid[0:SIZE, 0:SIZE].astype(float)


def put(mask, tint):
    global color, alpha
    color = color * (1 - mask[..., None]) + tint * mask[..., None]
    alpha = np.maximum(alpha, mask)


def twig(a, b, width):
    way = b - a
    part = np.clip(((xs - a[0]) * way[0] + (ys - a[1]) * way[1]) / (way @ way), 0, 1)
    far = np.hypot(xs - a[0] - part * way[0], ys - a[1] - part * way[1])
    put(np.clip(width * (1.2 - part) - far + 0.5, 0, 1), np.array([0.16, 0.12, 0.07]) * np.ones(3))


def leaf(root, turn, length):
    along = np.array([np.cos(turn), np.sin(turn)])
    u = ((xs - root[0]) * along[0] + (ys - root[1]) * along[1]) / length
    v = (-(xs - root[0]) * along[1] + (ys - root[1]) * along[0]) / length
    v = v - 0.12 * u * u * rng.choice([-1, 1])
    t = np.clip(u, 0, 1)
    half = 0.29 * np.sin(np.pi * t ** 0.75) ** 0.85 * (1 - 0.25 * t)
    mask = np.clip((half - np.abs(v)) * length + 0.3, 0, 1) * (u > 0) * (u < 1)
    base = np.array([0.15, 0.235, 0.075]) * (1 - (m := rng.random())) + np.array([0.33, 0.39, 0.14]) * m
    shade = np.where(v > 0, 1.12, 0.88) * (0.9 + 0.2 * t)
    rib = np.exp(-(v * length / 1.1) ** 2) * 0.35
    veins = 0.09 * np.sin((u - np.abs(v) * 0.9) * 42)
    put(mask, base * (shade + rib + veins)[..., None])


middle = np.array([SIZE / 2, SIZE / 2])
leaves = []
for i in range(9):
    turn = i * 2 * np.pi / 9 + rng.normal(0, 0.2)
    start = middle + rng.normal(0, 18, 2)
    end = start + np.array([np.cos(turn), np.sin(turn)]) * rng.uniform(150, 195)
    twig(start, end, 2.6)
    for k in range(17):
        t = 0.08 + 0.92 * k / 16
        side = 0 if k == 16 else (1 if k % 2 else -1)
        leaves.append((start + (end - start) * t, turn + side * rng.uniform(0.6, 1.15), rng.uniform(38, 56)))
rng.shuffle(leaves)
for root, turn, length in leaves:
    leaf(np.array(root), turn, length)

# Farbe über den Rand hinaus, sonst säumt beim Verkleinern ein dunkler Rand die Blätter.
mean = (color * alpha[..., None]).sum((0, 1)) / alpha.sum()
color = color * alpha[..., None] + mean * (1 - alpha[..., None])
out = np.dstack([np.clip(color, 0, 1), alpha])
Image.fromarray((out * 255).round().astype(np.uint8), "RGBA").save("assets/textures/leaves.png", optimize=True)
print("deckt", round(float((alpha > 0.5).mean()), 3))
