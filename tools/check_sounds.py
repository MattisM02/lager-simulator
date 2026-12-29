"""Prüft assets/sounds ohne Ohren. Braucht numpy und ffmpeg. Endet mit 1, wenn etwas auffällt.

python tools/check_sounds.py [Name ...]          alle oder einzelne Geräusche
python tools/check_sounds.py --gegen <Ordner>    dazu: wie weit weicht jede Datei von der gleichnamigen dort ab

Knackser      ein Sprung von einem Abtastwert zum nächsten, den die Umgebung nicht erklärt; Anfang oder Ende nicht bei null
Gleichanteil  Mittelwert neben null
Übersteuert   mehrere Werte am Stück am Anschlag
Naht          Ende und Anfang einer Schleife passen schlechter zusammen als irgendwo sonst in ihr
Lautheit      eine Variante ist deutlich lauter oder leiser als die übrigen derselben Gruppe, eine Schleife als alle
Zwilling      zwei Varianten derselben Gruppe klingen fast gleich, eine davon ist überflüssig
"""
import collections
import os
import re
import subprocess
import sys

import numpy as np

from make_sounds import HIGHER, OUT, SR, ear, rms

CENTRE = 0.004          # Gleichanteil
TOP, FLAT = 0.985, 4    # Übersteuert: so viele Werte am Stück darüber
JUMP = 6.0              # Knackser: so viel größer als das Übliche ringsum
LOW, HIGH = 0.15, 0.96    # Spitze, wie im Test des Spiels
EDGE = 0.012            # erster und letzter Wert
SEAM = 1.05             # Naht: Vielfaches des größten Wechsels, der sonst vorkommt
ONCE = {"horn"}         # klingt aus, hat keine Naht
LOUD = 2.5              # dB Abstand zur Mitte der Gruppe
TWIN = 2.2              # dB mittlerer Abstand der Klangbilder


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)


def picture(x, size=1024, step=256):
    """Pegel in dB je Zeitfenster und Terzband."""
    x = np.pad(x, (size // 2, size))
    window = np.hanning(size)
    frames = np.array([np.abs(np.fft.rfft(x[i:i + size] * window))**2 for i in range(0, len(x) - size, step)])
    edges = np.unique((40 * 2**(np.arange(0, 28) / 3) / SR * size).astype(int))
    bands = np.array([frames[:, a:max(b, a + 1)].mean(1) for a, b in zip(edges, edges[1:]) if b < size // 2]).T
    return 10 * np.log10(bands + 1e-9)


def loudness(x):
    """Lauteste 50 ms, wie make_sounds einpegelt."""
    n = int(0.05 * SR)
    power = np.convolve(np.pad(ear(x), (0, n))**2, np.ones(n) / n, "valid")
    return 10 * np.log10(power.max() + 1e-12)


def distance(a, b):
    """Mittlerer Unterschied zweier Klangbilder in dB; was in beiden unter der Hörgrenze liegt, zählt nicht."""
    n = max(len(a), len(b))
    a, b = (np.pad(p, ((0, n - len(p)), (0, 0)), constant_values=-90) for p in (a, b))
    floor = max(a.max(), b.max()) - 45
    a, b = np.maximum(a, floor), np.maximum(b, floor)
    heard = (a > floor) | (b > floor)
    return np.abs(a - b)[heard].mean()


def click(x):
    """Größter Sprung im Verhältnis zu den Sprüngen ringsum. Ein Anschlag klingt nach, ein Knackser steht allein."""
    d = np.abs(np.diff(x, 2))
    n = 220
    best, at = 0.0, 0
    for i in np.argsort(d)[-40:]:
        around = np.concatenate([d[max(i - n, 0):max(i - 4, 0)], d[i + 5:i + n]])
        if len(around) < n or d[i] < 0.03:
            continue
        ratio = d[i] / (np.sort(around)[-3] + 1e-3)
        if ratio > best:
            best, at = ratio, i
    return best, at / SR


def seam(x):
    """Wechsel des Klangs über die Naht, geteilt durch den größten üblichen Wechsel anderswo."""
    n = 512
    ring = np.concatenate([x[-8 * n:], x[:8 * n]])
    window = np.hanning(n)

    def change(y, i):
        a, b = (10 * np.log10(np.abs(np.fft.rfft(y[j:j + n] * window))[2:200]**2 + 1e-7) for j in (i - n, i))
        return np.abs(np.convolve(a - b, np.ones(12) / 12, "valid")).mean()

    usual = [change(x, i) for i in range(n, len(x) - n, max(len(x) // 300, 1))]
    sound = change(ring, 8 * n) / np.percentile(usual, 99)
    step = np.abs(np.diff(ring))[8 * n - 2:8 * n + 1].max() / (np.percentile(np.abs(np.diff(x)), 99.9) + 1e-9)
    return max(sound, step)


def check(names):
    groups = collections.defaultdict(list)
    for file in sorted(os.listdir(OUT)):
        found = re.match(r"(.+?)(?:_(\d+))?\.(wav|ogg)$", file)
        if found and (not names or found[1] in names):
            groups[found[1]].append((file, found[2] is None, read(os.path.join(OUT, file))))
    faults = []
    loops = []
    for group, files in groups.items():
        for file, loop, x in files:
            if abs(x.mean()) > CENTRE:
                faults.append((file, "Gleichanteil", f"{x.mean():+.3f}"))
            hot = np.convolve(np.abs(x) > TOP, np.ones(FLAT), "valid").max()
            if hot >= FLAT:
                faults.append((file, "Übersteuert", f"{FLAT} Werte am Stück"))
            if not LOW < (peak := np.abs(x).max()) < HIGH:
                faults.append((file, "Spitze", f"{peak:.2f}"))
            ratio, at = click(x)
            if ratio > JUMP:
                faults.append((file, "Knackser", f"bei {at:.3f} s, {ratio:.0f}-fach"))
            if loop:
                loops.append((file, 10 * np.log10(np.mean(ear(x)**2) + 1e-12) - HIGHER.get(group, 0)))
                if group not in ONCE and (gap := seam(x)) > SEAM:
                    faults.append((file, "Naht", f"{gap:.1f}-fach"))
            elif max(abs(x[0]), abs(x[-1])) > EDGE:
                faults.append((file, "Knackser", f"beginnt bei {x[0]:+.3f}, endet bei {x[-1]:+.3f}"))
        if len(files) < 2:
            continue
        loud = [loudness(x) for _, _, x in files]
        for (file, _, _), level in zip(files, loud):
            if abs(level - np.median(loud)) > LOUD:
                faults.append((file, "Lautheit", f"{level - np.median(loud):+.1f} dB zur Gruppe"))
        looks = [picture(x) for _, _, x in files]
        for i in range(len(files)):
            for j in range(i):
                if (apart := distance(looks[i], looks[j])) < TWIN:
                    faults.append((files[i][0], "Zwilling", f"von {files[j][0]}, {apart:.1f} dB"))
    middle = np.median([level for _, level in loops]) if len(loops) > 2 else 0
    faults += [(file, "Lautheit", f"{level - middle:+.1f} dB zu den Schleifen") for file, level in loops if len(loops) > 2 and abs(level - middle) > LOUD]
    for fault in faults:
        print("%-22s %-12s %s" % fault)
    print(f"{sum(map(len, groups.values()))} Dateien, {len(faults)} auffällig")
    return faults


def compare(folder):
    """Klangbild gegen einen älteren Stand, zum Beispiel vor dem Packen als OGG."""
    result = []
    for file in sorted(os.listdir(OUT)):
        for old in (os.path.join(folder, os.path.splitext(file)[0] + end) for end in (".wav", ".ogg")):
            if re.search(r"\.(wav|ogg)$", file) and os.path.exists(old):
                a, b = read(os.path.join(OUT, file)), read(old)
                result.append((distance(picture(a), picture(b)), loudness(a) - loudness(b), file))
    result.sort(reverse=True)
    for apart, louder, file in result[:8]:
        print(f"{file:22} {apart:4.1f} dB Abstand, {louder:+.1f} dB lauter")
    print(f"{len(result)} verglichen, im Mittel {np.mean([r[0] for r in result]):.2f} dB Abstand")


if __name__ == "__main__":
    arguments = sys.argv[1:]
    if arguments[:1] == ["--gegen"]:
        compare(arguments[1])
        arguments = arguments[2:]
    sys.exit(1 if check(arguments) else 0)
