"""Sucht in den Dreiecken aus tools/flush_faces.gd deckungsgleiche Flächen (gleiche Ebene, gleiche Richtung, anderes
Aussehen, Abstand unter GAP) und frei schwebende Teile. Aufruf: python tools/flush_faces.py <Ordner> [Mindestfläche cm²]"""
import json
import sys
from collections import defaultdict

import numpy as np

# Bis TIGHT flackert es sicher, bis GAP kann es aus der Ferne flackern.
TIGHT = 0.0001
GAP = 0.002
FLOATS = 0.012

folder = sys.argv[1]
LEAST = float(sys.argv[2]) / 1e4 if len(sys.argv) > 2 else 4e-4
points = np.fromfile(folder + "/points.bin", "<f4").reshape(-1, 3, 3).astype(np.float64)
owner = np.fromfile(folder + "/owner.bin", "<i4")
colors = np.fromfile(folder + "/colors.bin", "<i4")
parts = json.load(open(folder + "/parts.json", encoding="utf8"))
clear = np.array([part["clear"] for part in parts])
names = [part["path"] for part in parts]

# Godot: Vorderseite im Uhrzeigersinn
normal = -np.cross(points[:, 1] - points[:, 0], points[:, 2] - points[:, 0])
double = np.linalg.norm(normal, axis=1)
big = double > 2e-4
index = np.nonzero(big)[0]
tri, own, tint = points[big], owner[big], colors[big]
normal = normal[big] / double[big][:, None]
offset = (normal * tri[:, 0]).sum(1)


def turns_left(t):
    return (t[1, 0] - t[0, 0]) * (t[2, 1] - t[0, 1]) > (t[1, 1] - t[0, 1]) * (t[2, 0] - t[0, 0])


def clip_area(a, b):
    """Fläche und Mitte, die zwei Dreiecke in der Ebene teilen."""
    shape = a if turns_left(a) else a[::-1]
    other = b if turns_left(b) else b[::-1]
    shape = list(shape)
    for i in range(3):
        p, q = other[i], other[(i + 1) % 3]
        way = q - p
        side = [way[0] * (s[1] - p[1]) - way[1] * (s[0] - p[0]) for s in shape]
        cut = []
        for k in range(len(shape)):
            n = (k + 1) % len(shape)
            if side[k] >= 0:
                cut.append(shape[k])
            if side[k] * side[n] < 0:
                cut.append(shape[k] + (shape[n] - shape[k]) * side[k] / (side[k] - side[n]))
        shape = cut
        if len(shape) < 3:
            return 0.0, None
    shape = np.array(shape)
    x, y = shape[:, 0], shape[:, 1]
    return abs(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1))) / 2, shape.mean(0)


cells = {}
least, most = tri.min(1), tri.max(1)


def around(at):
    """Alle Dreiecke in der Nähe, je Würfel von 1,5 m nur einmal gesucht."""
    cell = tuple(np.floor(at / 1.5).astype(int))
    if cell not in cells:
        low = np.array(cell) * 1.5
        cells[cell] = np.nonzero((least < low + 3.3).all(1) & (most > low - 1.8).all(1))[0]
    return cells[cell]


def buried(at, way):
    """Von der Fläche aus gesehen kommt zuerst eine Rückseite: Sie steckt in etwas drin."""
    start = at + way * 0.004
    some = around(at)
    down, far = np.zeros(len(tri)), np.zeros(len(tri))
    down[some] = normal[some] @ way
    with np.errstate(divide="ignore", invalid="ignore"):
        far[some] = (offset[some] - normal[some] @ start) / down[some]
    hit = some[(np.abs(down[some]) > 1e-3) & (far[some] > 0) & (far[some] < 1.8)]
    hit = hit[~clear[own[hit]]]
    spot = start + way * far[hit][:, None]
    inside = np.ones(len(hit), bool)
    for i in range(3):
        a, b = tri[hit, i], tri[hit, (i + 1) % 3]
        inside &= (np.cross(b - a, spot - a) * -normal[hit]).sum(1) >= -1e-9
    hit = hit[inside]
    if not len(hit):
        return False
    # Liegen Rück- und Vorderseite gleich weit weg, steht das eine auf dem anderen.
    return (down[hit[far[hit] < far[hit].min() + 0.002]] > 0).any()


def pairs():
    """Dreiecke nach Richtung und Ebene vorsortiert: Nur innerhalb einer Ebene wird verglichen, und nur bei mehreren Stoffen."""
    turn = np.round(normal * 50).astype(np.int64)
    side = (turn[:, 0] + 50) * 10201 + (turn[:, 1] + 50) * 101 + turn[:, 2] + 50
    looks = np.unique([part["look"] for part in parts], return_inverse=True)[1][own].astype(np.int64)
    looks = np.unique(looks * (1 << 33) + tint, return_inverse=True)[1]
    order = np.lexsort((offset, side))
    cuts = np.nonzero((np.diff(side[order]) != 0) | (np.diff(offset[order]) > GAP))[0] + 1
    for every in np.split(order, cuts):
        if len(every) < 2 or (looks[every] == looks[every[0]]).all():
            continue
        axis = int(np.argmax(np.abs(normal[every[0]])))
        flat = tri[every][:, :, [k for k in range(3) if k != axis]]
        low, high = flat.min(1) + 1e-4, flat.max(1) - 1e-4
        first = np.argsort(low[:, 0])
        every, flat, low, high = every[first], flat[first], low[first], high[first]
        until = np.searchsorted(low[:, 0], high[:, 0])
        for i in range(len(every) - 1):
            near = np.arange(i + 1, until[i])
            if not len(near):
                continue
            near = near[(looks[every[near]] != looks[every[i]]) & (low[near, 1] < high[i, 1]) & (high[near, 1] > low[i, 1])]
            near = near[(np.abs(offset[every[near]] - offset[every[i]]) <= GAP) & ~(clear[own[every[near]]] & clear[own[every[i]]])]
            for j in near:
                yield every[i], every[j], flat[i], flat[j], axis


def flush():
    found = {}
    for a, b, flat_a, flat_b, axis in pairs():
        way = normal[a]
        if way @ normal[b] < 0.9995 or abs(offset[a] - (way * tri[b]).sum(1).mean()) > GAP:
            continue
        area, middle = clip_area(flat_a, flat_b)
        area /= abs(way[axis])
        if area < 2e-5:
            continue
        at = np.insert(middle, axis, 0.0)
        at[axis] = (offset[a] - way @ at) / way[axis]
        pair = tuple(sorted([(names[own[a]], parts[own[a]]["surface"], int(tint[a])), (names[own[b]], parts[own[b]]["surface"], int(tint[b]))]))
        place = pair + (tuple(np.round(way, 1).tolist()), round(float(offset[a]), 2), tuple(np.round(at / 1.5).astype(int)))
        entry = found.setdefault(place, [0.0, at, way, 0.0, GAP])
        if area > entry[3]:
            entry[1], entry[3] = at, area
        entry[0] += area
        entry[4] = min(entry[4], abs(offset[a] - (way * tri[b]).sum(1).mean()))
    # Unterseiten am Boden sieht niemand.
    rows = [(entry, place) for place, entry in found.items() if entry[0] >= LEAST and not (entry[2][1] < -0.9 and entry[1][1] < 0.05)]
    rows.sort(key=lambda row: (row[0][4] > TIGHT, -row[0][0]))
    shown = [row for row in rows if not buried(row[0][1], row[0][2])]
    tight = sum(row[0][4] <= TIGHT for row in shown)
    print(f"DECKUNGSGLEICH: {tight} auf einer Ebene, {len(shown) - tight} bis {GAP * 1000:.0f} mm auseinander, {len(rows) - len(shown)} verdeckt")
    for entry, place in shown:
        text = []
        for path, surface, tone in place[:2]:
            part = next(part for part in parts if part["path"] == path and part["surface"] == surface)
            shade = "%08x" % (tone & 0xFFFFFFFF) if tone else part["tint"] or "Shader"
            text.append("%s#%d %s%s" % (path.replace("Warehouse/", ""), surface, shade, " durchsichtig" if part["clear"] else ""))
        print("%5.2f mm %7.0f cm²  bei (%.2f, %.2f, %.2f) Richtung %s  %s  |  %s" % (entry[4] * 1000, entry[0] * 1e4, *entry[1], place[2], *text))


def floating():
    """Teile mit gemeinsamen Ecken bilden ein Stück; Stücke, deren Kästen sich berühren, gehören zusammen."""
    print("SCHWEBEND:")
    solid = ~clear[owner]
    spots, keys = np.unique(np.round(points[solid].reshape(-1, 3) * 2000).astype(np.int64), axis=0, return_inverse=True)
    corner = keys.reshape(-1, 3)
    label = np.arange(len(spots))
    while True:
        least = label[corner].min(1)
        fresh = label.copy()
        for k in range(3):
            np.minimum.at(fresh, corner[:, k], least)
        fresh = fresh[fresh]
        if (fresh == label).all():
            break
        label = fresh
    piece = label[corner[:, 0]]
    ids, piece = np.unique(piece, return_inverse=True)
    low, high = np.full((len(ids), 3), np.inf), np.full((len(ids), 3), -np.inf)
    source = points[solid]
    for k in range(3):
        np.minimum.at(low, piece, source[:, k])
        np.maximum.at(high, piece, source[:, k])
    first = np.zeros(len(ids), int)
    first[piece] = owner[solid]
    count = 0
    for i in range(len(ids)):
        touch = (low <= high[i] + FLOATS).all(1) & (high >= low[i] - FLOATS).all(1)
        touch[i] = False
        size = high[i] - low[i]
        if not touch.any() and size.max() > 0.02:
            count += 1
            if count <= 150:
                print("  %s  bei (%.2f, %.2f, %.2f) Größe %.2f x %.2f x %.2f" % (names[first[i]], *((low[i] + high[i]) / 2), *size))
    print(f"  {count} Stücke")


np.seterr(all="ignore")
sys.stdout.reconfigure(encoding="utf8")
flush()
if "--schwebend" in sys.argv:
    floating()
