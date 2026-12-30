"""Kopfbilder aus den Originalen von Microsoft Rocketbox (MIT, siehe HERKUNFT.md): Farbe in 2048, Relief in 1024 und die
Glanzkarte in 1024, dazu die Köpfe ohne Helmschatten in 2048 und Importangaben mit Mipmaps:
  python tools/head_textures.py <Ordner mit <kopf>_color.tga, _normal.tga, _specular.tga>
tools/helmet_shadow.py arbeitet mit 1024 Punkten. Deshalb wird hier nur sein Unterschied vergrößert und auf das Original übertragen."""
import os
import re
import sys
import numpy as np
from PIL import Image

FOLDER = "assets/characters/worker/"
HEADS = ["m107", "m101", "m102", "m105", "m108", "f101", "f170", "sf003", "sf004"]


def load(path, side=0):
    image = Image.open(path).convert("RGB")
    return image.resize((side, side), Image.LANCZOS) if side and image.width != side else image


def importing(path, normal):
    """Komprimiert und mit Mipmaps, sonst flimmern die Köpfe aus der Ferne."""
    note = path + ".import"
    if not os.path.exists(note):
        return
    text = open(note, encoding="utf-8").read()
    for key, value in {"compress/mode": 2, "compress/high_quality": "true", "compress/normal_map": 1 if normal else 2, "mipmaps/generate": "true"}.items():
        text = re.sub(r"(?m)^%s=.*$" % key, "%s=%s" % (key, value), text)
    open(note, "w", encoding="utf-8", newline="\n").write(text)


for name in HEADS:
    color = load(os.path.join(sys.argv[1], name + "_color.tga"))
    bare = FOLDER + name + "_head_bare.jpg"
    if os.path.exists(bare) and Image.open(bare).width < 2048:
        before = np.asarray(load(FOLDER + name + "_head_color.jpg", 1024)).astype(float) + 4
        gain = (np.asarray(load(bare, 1024)).astype(float) + 4) / before
        gain = np.stack([np.asarray(Image.fromarray(gain[..., c].astype(np.float32)).resize((2048, 2048), Image.BICUBIC)) for c in range(3)], axis=-1)
        fixed = (np.asarray(color).astype(float) + 4) * gain - 4
        Image.fromarray(np.clip(fixed, 0, 255).astype(np.uint8)).save(bare, quality=90)
    if name != "m107":
        color.save(FOLDER + name + "_head_color.jpg", quality=90)
        load(os.path.join(sys.argv[1], name + "_normal.tga"), 1024).save(FOLDER + name + "_head_normal.jpg", quality=92)
    load(os.path.join(sys.argv[1], name + "_specular.tga"), 1024).convert("L").save(FOLDER + name + "_head_gloss.jpg", quality=88)
    for part in ("color", "normal", "bare", "gloss"):
        importing(FOLDER + name + "_head_" + part + ".jpg", part == "normal")
    print(name)
for body in ("f101", "m108"):
    for part in ("color", "normal"):
        importing(FOLDER + body + "_body_" + part + ".jpg", part == "normal")
