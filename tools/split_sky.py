"""Trennt im Himmelsbild (HDR, CC0) Landschaft und Himmel, damit die Sonne wandern kann und der Kran stehen bleibt.
python tools/split_sky.py <aufnahme.hdr> <sky.hdr> <land.png>   braucht numpy und Pillow
sky.hdr: Aufnahme, über dem Horizont ohne Landschaft. land.png: Streifen TOP bis BOTTOM (Zeilen von 1024), Alpha = Landschaft."""
import sys
import numpy as np
from PIL import Image

TOP, BOTTOM = 384, 512  # siehe land_range in sky.gdshader


def read(path):
    data = open(path, 'rb').read()
    i = data.index(b'\n\n') + 2
    j = data.index(b'\n', i)
    size = data[i:j].split()
    h, w = int(size[1]), int(size[3])
    i = j + 1
    out = np.zeros((h, w, 4), np.uint8)
    for y in range(h):
        i += 4
        for c in range(4):
            x = 0
            while x < w:
                n = data[i]
                i += 1
                if n > 128:
                    out[y, x:x + n - 128, c] = data[i]
                    i += 1
                    x += n - 128
                else:
                    out[y, x:x + n, c] = np.frombuffer(data, np.uint8, n, i)
                    i += n
                    x += n
    return out


def decode(raw):
    scale = np.where(raw[..., 3:] > 0, np.ldexp(1.0, raw[..., 3:].astype(int) - 136), 0)
    return raw[..., :3] * scale


def encode(rgb):
    top = np.maximum(rgb.max(-1), 1e-9)
    power = np.floor(np.log2(top)).astype(int) + 1
    raw = np.clip(rgb * np.ldexp(1.0, 8 - power)[..., None], 0, 255)
    return np.dstack([raw, power + 128]).astype(np.uint8)


def write(path, raw):
    h, w, _ = raw.shape
    out = bytearray(b'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n' % (h, w))
    for row in raw:
        out += bytes([2, 2, w >> 8, w & 255])
        for c in range(4):
            line = row[:, c]
            stops = np.concatenate([[0], np.flatnonzero(np.diff(line)) + 1, [w]])
            plain = 0
            for a, b in list(zip(stops[:-1], stops[1:])) + [(w, w)]:
                if b - a < 4 and a < w:
                    continue
                while plain < a:
                    n = min(128, a - plain)
                    out += bytes([n]) + line[plain:plain + n].tobytes()
                    plain += n
                while plain < b:
                    n = min(127, b - plain)
                    out += bytes([128 + n, line[a]])
                    plain += n
    open(path, 'wb').write(out)


def slide(a, n, axis, how):
    return how([np.roll(a, k, axis) for k in range(-(n // 2), n // 2 + 1)], axis=0)


def close(a, n, axis):
    return slide(slide(a, n, axis, np.max), n, axis, np.min)


def main(source, sky_path, land_path):
    raw = read(source)
    all_ = decode(raw)
    part = all_[TOP:BOTTOM].copy()
    blue = part[..., 2]
    rows = np.arange(TOP, BOTTOM)[:, None]
    dark = blue < 0.24
    # Masten und Drähte sind schmal: dunkler als die Umgebung links und rechts oder darüber und darunter.
    thin = np.minimum(blue / close(blue, 17, 1), blue / close(blue, 7, 0))
    land = dark | ((thin < 0.86) & (rows > 455))
    # Geländer und Seile am großen Kran sind blass
    land[393 - TOP:492 - TOP, 440:830] |= thin[393 - TOP:492 - TOP, 440:830] < 0.95
    # Spitzen zweier Masten
    for top, left, right in ((425, 930, 960), (440, 1045, 1070)):
        land[top - TOP:460 - TOP, left:right] |= thin[top - TOP:460 - TOP, left:right] < 0.88
    for y in range(480 - TOP, BOTTOM - TOP):  # helle Häuser unter den Baumkronen
        land[y] |= land[y - 4:y].all(0)
    land[497 - TOP:] = True
    wide = slide(slide(land, 5, 1, np.max), 5, 0, np.max)
    wide[-1] = True
    wide[:4] = False
    # Himmel dahinter: von den Rändern her aufgefüllt, erst grob, dann fein.
    log = np.log(np.maximum(part, 1e-4))
    fill = log.copy()
    known = ~wide
    for y in range(part.shape[0]):  # Start: Wert von oben
        fill[y][wide[y]] = fill[y - 1][wide[y]] if y else log[0][wide[y]]
    for _ in range(4000):
        around = (np.roll(fill, 1, 1) + np.roll(fill, -1, 1) + np.vstack([fill[:1], fill[:-1]]) + np.vstack([fill[1:], fill[-1:]])) / 4
        fill[wide] = around[wide]
    sky = np.exp(fill)
    # Deckkraft: wie weit der Punkt vom Himmel dahinter weg ist, Kante bleibt weich.
    behind = sky[..., 2]
    alpha = np.where(land, np.clip((behind - blue) / (behind * 0.72), 0, 1), 0)
    alpha = np.where(wide & ~land, np.clip((behind - blue) / behind * 1.2 - 0.12, 0, 1), alpha)
    solid = land.copy()
    solid[1:-1] &= land[:-2] & land[2:]
    solid &= np.roll(land, 1, 1) & np.roll(land, -1, 1)
    alpha = np.where(solid & (dark | (rows >= 480)), 1.0, alpha)
    # Farbe unter der Kante ohne Himmelsanteil
    color = np.clip((part - (1 - alpha[..., None]) * sky) / np.maximum(alpha[..., None], 0.05), 0, 1)
    color = np.where(alpha[..., None] > 0.02, color, 0.08)
    srgb = np.where(color < 0.0031308, color * 12.92, 1.055 * color ** (1 / 2.4) - 0.055)
    Image.fromarray((np.dstack([srgb, alpha]) * 255 + 0.5).astype(np.uint8)).save(land_path, optimize=True)
    raw[TOP:BOTTOM][wide] = encode(sky)[wide]
    write(sky_path, raw)


if __name__ == '__main__':
    main(*sys.argv[1:4])
