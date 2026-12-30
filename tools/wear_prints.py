"""Malt assets/textures/wear_prints.png: die Etiketten auf den Dosen und Fläschchen der Spaßhelme (FunHelmets).

Aufruf im Projektordner: python tools/wear_prints.py
Erfundene Marken im Stil der Waren. Jedes Etikett legt sich zweimal um sein Gefäß, vorn und hinten; die Ränder links und
rechts gehen deshalb ineinander über. Die Ausschnitte stehen in FunHelmets.PRINTS_*.
"""
import pathlib
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / "assets" / "fonts"
SIZE = (1024, 512)
# Gemalt wird doppelt so groß und dann verkleinert: glatte Kanten.
ZOOM = 2

CREAM = (243, 232, 204)
AMBER = (236, 160, 28)
INK = (26, 22, 18)
WHITE = (250, 248, 242)
PALE = (238, 246, 252)
SUN = (255, 205, 40)
ROSE = (232, 40, 124)
SEA = (0, 160, 172)
VIOLET = (88, 52, 168)


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size * ZOOM)


def fitted(draw, text, name, wide, most):
    """Größte Schrift, mit der text in die Breite wide passt."""
    size = most
    while size > 8 and draw.textlength(text, font=font(name, size)) > wide * ZOOM:
        size -= 1
    return font(name, size)


def centred(draw, text, face, middle, top, fill):
    left, upper, right, lower = draw.textbbox((0, 0), text, font=face)
    draw.text((middle * ZOOM - (left + right) / 2, top * ZOOM - upper), text, font=face, fill=fill)
    return (lower - upper) / ZOOM


def box(draw, x0, y0, x1, y1, fill):
    draw.rectangle([x0 * ZOOM, y0 * ZOOM, x1 * ZOOM - 1, y1 * ZOOM - 1], fill=fill)


def badger(draw, cx, cy, r):
    """Dachskopf von vorn: weißes Gesicht, zwei schwarze Streifen über die Augen, schwarze Nase."""
    def oval(x, y, rx, ry, fill):
        draw.ellipse([(cx + x - rx) * ZOOM, (cy + y - ry) * ZOOM, (cx + x + rx) * ZOOM, (cy + y + ry) * ZOOM], fill=fill)

    def shape(points, fill):
        draw.polygon([((cx + x * r) * ZOOM, (cy + y * r) * ZOOM) for x, y in points], fill=fill)

    for side in (-1, 1):
        oval(side * r * 0.72, -r * 0.74, r * 0.26, r * 0.26, INK)
        oval(side * r * 0.72, -r * 0.74, r * 0.12, r * 0.12, WHITE)
    # Kopf: oben breit, zur Schnauze schmal
    shape([(-0.92, -0.45), (-0.6, -0.86), (0, -0.98), (0.6, -0.86), (0.92, -0.45), (0.74, 0.2), (0.3, 0.86), (0, 0.98),
           (-0.3, 0.86), (-0.74, 0.2)], INK)
    shape([(-0.8, -0.44), (-0.52, -0.76), (0, -0.86), (0.52, -0.76), (0.8, -0.44), (0.64, 0.16), (0.24, 0.76), (0, 0.86),
           (-0.24, 0.76), (-0.64, 0.16)], WHITE)
    for side in (-1, 1):
        shape([(side * 0.2, -0.84), (side * 0.56, -0.74), (side * 0.6, -0.1), (side * 0.3, 0.52), (side * 0.12, 0.5),
               (side * 0.2, -0.1)], INK)
        oval(side * r * 0.39, -r * 0.14, r * 0.07, r * 0.07, WHITE)
    oval(0, r * 0.62, r * 0.2, r * 0.15, INK)


def beer(sheet, left, wide, high):
    """Dosenbier „Dosendachs“."""
    draw = ImageDraw.Draw(sheet)
    box(draw, left, 0, left + wide, high, CREAM)
    for top, bottom in ((0, 74), (high - 74, high)):
        box(draw, left, top, left + wide, bottom, AMBER)
    for at in (74, high - 80):
        box(draw, left, at, left + wide, at + 6, INK)
    for at in (14, high - 20):
        box(draw, left, at, left + wide, at + 6, WHITE)
    middle = left + wide / 2
    centred(draw, "SEIT  FEIERABEND", font("Barlow-Bold.ttf", 19), middle, 36, INK)
    badger(draw, middle, 190, 92)
    face = fitted(draw, "DOSENDACHS", "Barlow-Black.ttf", wide - 44, 80)
    tall = centred(draw, "DOSENDACHS", face, middle, 300, INK)
    box(draw, middle - 72, 318 + tall, middle + 72, 364 + tall, INK)
    centred(draw, "HELL", font("Barlow-Black.ttf", 34), middle, 327 + tall, AMBER)
    centred(draw, "0,5 l  ·  frisch vom Stapel", font("Barlow-Medium.ttf", 17), middle, high - 50, INK)


def bubble(draw, cx, cy, r, colour):
    """Seifenblase: farbiger Ring mit hellem Inneren und einem Glanzbogen oben links."""
    draw.ellipse([(cx - r) * ZOOM, (cy - r) * ZOOM, (cx + r) * ZOOM, (cy + r) * ZOOM], fill=PALE, outline=colour, width=round(r * 0.16 * ZOOM) + 2)
    draw.arc([(cx - r * 0.62) * ZOOM, (cy - r * 0.62) * ZOOM, (cx + r * 0.62) * ZOOM, (cy + r * 0.62) * ZOOM], 190, 262, fill=colour,
             width=round(r * 0.1 * ZOOM) + 1)


def soap(sheet, left, wide, high):
    """Seifenblasen „Blubberlies“: weißes Etikett mit bunten Blasen, passt auf beide Fläschchen."""
    draw = ImageDraw.Draw(sheet)
    box(draw, left, 0, left + wide, high, WHITE)
    box(draw, left, 0, left + wide, 12, SUN)
    box(draw, left, high - 12, left + wide, high, SUN)
    for x, y, r, colour in ((40, 62, 26, ROSE), (96, 40, 14, SEA), (wide - 46, 58, 30, VIOLET), (wide - 104, 36, 12, ROSE),
                            (wide / 2, 52, 20, SEA), (30, high - 44, 13, VIOLET), (wide - 30, high - 46, 15, SEA)):
        bubble(draw, left + x, y, r, colour)
    middle = left + wide / 2
    face = fitted(draw, "BLUBBERLIES", "Barlow-Black.ttf", wide - 30, 60)
    tall = centred(draw, "BLUBBERLIES", face, middle, 96, VIOLET)
    centred(draw, "Seifenblasen", font("Barlow-Bold.ttf", 24), middle, 108 + tall, INK)
    centred(draw, "60 ml", font("Barlow-Medium.ttf", 17), middle, high - 46, INK)


def main():
    sheet = Image.new("RGB", (SIZE[0] * ZOOM, SIZE[1] * ZOOM), (128, 128, 128))
    beer(sheet, 0, 384, 512)
    soap(sheet, 384, 320, 220)
    sheet = sheet.resize(SIZE, Image.LANCZOS)
    target = ROOT / "assets" / "textures" / "wear_prints.png"
    sheet.save(target, optimize=True)
    print(target, target.stat().st_size, "Bytes")


if __name__ == "__main__":
    main()
