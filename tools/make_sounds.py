"""Baut assets/sounds aus CC0-Aufnahmen (Datensatz FSD50K) und eigener Synthese. Braucht numpy und ffmpeg.

python tools/make_sounds.py <Ordner mit <Nummer>.wav aus FSD50K> [Name ...]

Welche Aufnahme wofür steht und woher sie kommt: assets/sounds/HERKUNFT.md. Im Spiel wird nichts davon gebraucht.
Kurze Geräusche werden WAV mit Varianten (_1, _2 …), Schleifen OGG. Die Schleifen entstehen auf einem
Kreis (Ende = Anfang), deshalb gibt es keine Naht. Alle sind gleich laut; das Verhältnis steht in noises.gd.
"""
import os
import subprocess
import sys

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sounds")
rng = np.random.default_rng(5)
_clips = {}


def clip(number, start=0.0, length=None):
    if number not in _clips:
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(SOURCE, f"{number}.wav"), "-f", "f32le", "-ac", "1",
                              "-ar", str(SR), "-"], capture_output=True, check=True).stdout
        _clips[number] = np.frombuffer(raw, np.float32).astype(float)
    x = _clips[number][int(start * SR):]
    return (x if length is None else x[:int(length * SR)]).copy()


def band(x, low=0.0, high=20000.0, soft=0.25):
    """Weicher Bandpass über das Spektrum; auf Schleifen bleibt der Kreis geschlossen."""
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1e-3)
    gain = 1 / (1 + np.exp(-np.log2(f / low) / soft)) if low else 1.0
    gain = gain / (1 + np.exp(np.log2(f / high) / soft))
    return np.fft.irfft(np.fft.rfft(x) * gain, len(x))


def ear(x):
    """Grobe Ohrkurve: Tiefen zählen wenig, 2 bis 5 kHz etwas mehr."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    gain = f**2 / (f**2 + 100.0**2) * (1 + 0.6 * f**2 / (f**2 + 1700.0**2))
    return np.fft.irfft(np.fft.rfft(x) * gain, len(x))


def speed(x, factor):
    """Schneller und höher oder langsamer und tiefer, wie ein Tonband."""
    return np.interp(np.arange(0, len(x) - 1, factor), np.arange(len(x)), x)


def fade(x, begin=0.002, end=0.05):
    x = x.copy()
    a, b = max(int(begin * SR), 1), min(int(end * SR), len(x))
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, b))
    return x


def unit(x):
    return x / (np.abs(x).max() + 1e-12)


def hit(number, at, length=0.3, factor=1.0, low=90.0, high=18000.0, end=None):
    """Ein einzelner Schlag aus einer Aufnahme, Spitze 1."""
    x = band(clip(number, max(at - 0.006, 0), length + 0.05), low, high)[:int(length * SR)]
    return unit(speed(fade(x, 0.002, end or length * 0.6), factor))


def modes(length, tones, spread=0.03):
    """Ausschwingender Körper: [Hz, Stärke, Abklingen je s]."""
    t = np.arange(int(length * SR)) / SR
    x = np.zeros(len(t))
    for hertz, level, decay in tones:
        x += level * np.sin(2 * np.pi * hertz * (1 + rng.uniform(-spread, spread)) * t) * np.exp(-decay * t)
    return x * np.minimum(1, t / 0.0015)


def mix(length, *layers):
    """Schichten [Beginn in s, Stärke, Klang]."""
    x = np.zeros(int(length * SR))
    for start, level, sound in layers:
        i = int(start * SR)
        sound = sound[:max(len(x) - i, 0)]
        x[i:i + len(sound)] += level * sound
    return x


def noise(length):
    return rng.standard_normal(int(length * SR))


def wander(count, steps, depth):
    """Langsames Schwanken um 1, geschlossen im Kreis."""
    points = rng.uniform(-1, 1, steps)
    at = np.arange(count) / count * steps
    i = at.astype(int)
    part = 0.5 - 0.5 * np.cos((at - i) * np.pi)
    return 1 + depth * (points[i % steps] * (1 - part) + points[(i + 1) % steps] * part)


def grains(length, pieces, size=0.35, factor=(0.97, 1.03), even=0.7):
    """Endlose Fläche aus zufälligen, überlappenden Schnipseln der Aufnahmen. even zieht laute und leise Stellen an."""
    count, n = int(length * SR), int(size * SR)
    x = np.zeros(count)
    pieces = [p / np.sqrt(np.mean(p**2)) for p in pieces]
    window = np.sin(np.linspace(0, np.pi, n))
    for start in np.arange(0, count, n / 2):
        piece = pieces[rng.integers(len(pieces))]
        f = rng.uniform(*factor)
        need = int(n * f) + 2
        i = rng.integers(0, max(len(piece) - need, 1))
        grain = speed(piece[i:i + need], f)[:n]
        grain = np.pad(grain, (0, n - len(grain)))
        grain /= (np.sqrt(np.mean(grain**2)) + 1e-9)**even
        x[(int(start) + np.arange(n)) % count] += grain * window
    return x


def circle(x, length, blend=0.4, search=0.05):
    """Schließt eine Aufnahme zur Schleife: überblendet dort, wo sich Anfang und Ende am ähnlichsten sind."""
    n, b, s = int(length * SR), int(blend * SR), int(search * SR)
    head = x[:b]
    fits = np.correlate(x[n - s:n + s + b], head, "valid")
    power = np.sqrt(np.convolve(x[n - s:n + s + b]**2, np.ones(b), "valid"))
    n += int(np.argmax(fits / power)) - s
    alike = max(float(np.corrcoef(x[n:n + b], head)[0, 1]), 0.0)
    ramp = np.linspace(0, 1, b)
    into, out = np.sin(ramp * np.pi / 2), np.cos(ramp * np.pi / 2)
    y = x[:n].copy()
    y[:b] = (head * into + x[n:n + b] * out) / np.sqrt(1 + 2 * alike * into * out)
    return y


def tones(length, base, partials, sway=0.002):
    """Motorton mit Obertönen, ganze Schwingungen je Runde, leicht unruhig."""
    count = int(length * SR)
    turn = np.arange(count) / count * 2 * np.pi
    phase = sway * base * length * (np.sin(3 * turn) / 3 + 0.6 * np.sin(7 * turn + 1) / 7)
    x = np.zeros(count)
    for ratio, level in partials:
        cycles = round(base * ratio * length)
        x += level * np.sin(cycles * turn + ratio * phase + rng.uniform(0, 6)) * wander(count, 23, 0.25)
    return x


def rms(x):
    return np.sqrt(np.mean(x**2))


def save(name, x, loop):
    # Stille davor und dahinter, sonst läuft der Filter am Ende in den Anfang.
    x = band(x, 25.0) if loop else band(np.pad(x, SR // 4), 25.0)[SR // 4:-SR // 4]
    heard = ear(x)
    if loop:
        x = x * 10**(-23 / 20) / rms(heard)
    else:
        n = int(0.05 * SR)
        power = np.convolve(np.pad(heard, (0, n))**2, np.ones(n) / n, "valid")
        x = fade(x, 0.001, 0.03) * 10**(-20 / 20) / np.sqrt(power.max())
    # Einzelne Spitzen weich begrenzen statt das Ganze leiser zu machen.
    knee, top = 0.7, 0.9
    over = np.abs(x) > knee
    loudest = 20 * np.log10(np.abs(x).max())
    x[over] = np.sign(x[over]) * (knee + (top - knee) * np.tanh((np.abs(x[over]) - knee) / (top - knee)))
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    path = os.path.join(OUT, name + (".ogg" if loop else ".wav"))
    how = ["-c:a", "libvorbis", "-q:a", "5"] if loop else ["-c:a", "pcm_s16le"]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact",
                    "-flags:a", "+bitexact", *how, path], input=data, check=True)
    print(f"{name:14} {len(x) / SR:6.2f} s  Spitze {20 * np.log10(np.abs(x).max()):5.1f} dB, vor dem Begrenzen {loudest:5.1f} dB")


# ---- Kurze Geräusche: jede Funktion liefert ihre Varianten ----

def plastic(size=1.0):
    """Hohler Kistenkörper aus Kunststoff: kurz, dumpf, etwas Klappern."""
    return modes(0.22, [[168 * size, 0.7, 34], [262 * size, 0.55, 38], [417 * size, 0.4, 48], [655 * size, 0.25, 60],
                        [1010 * size, 0.14, 85], [1720 * size, 0.08, 120]], 0.06)


DRAWER = [1.21, 2.04, 2.81, 3.42, 4.16]
CARTON = [(215476, 0.7), (215476, 2.59), (215476, 2.74), (215476, 3.05), (215476, 3.37), (215476, 5.46)]


def crate():
    """Kiste greifen: Finger an den Griff, Boden löst sich, Ware rutscht."""
    for i in range(5):
        k = rng.uniform(0.92, 1.08)
        yield mix(0.34, (0.0, 0.5, hit(426266, DRAWER[i], 0.09, 1.15 * k, 250)), (0.055, 0.75, hit(426266, DRAWER[(i + 2) % 5], 0.16, k, 140)),
                  (0.06, 0.35, plastic(1.15 * k)), (0.08, 0.22, hit(*CARTON[i], 0.22, 1.2 * k, 200)))


def crate_put():
    """Kiste auf Kiste: Kante, dann Fläche, die Ränder rasten ineinander."""
    for i in range(6):
        k, gap = rng.uniform(0.9, 1.06), rng.uniform(0.028, 0.06)
        yield mix(0.45, (0.0, 0.6, hit(426266, DRAWER[i % 5], 0.12, 0.95 * k, 160)), (0.0, 0.4, plastic(k)),
                  (gap, 0.9, hit(426266, DRAWER[(i + 3) % 5], 0.2, 0.82 * k, 110)), (gap, 0.75, plastic(0.86 * k)),
                  (gap + 0.004, 0.45, hit(*CARTON[i], 0.28, 0.9 * k)))


def crate_wood():
    """Kiste auf die leere Palette: Kunststoff trifft Bretter."""
    for i in range(4):
        k, gap = rng.uniform(0.92, 1.06), rng.uniform(0.03, 0.055)
        yield mix(0.5, (0.0, 0.55, hit(426266, DRAWER[i], 0.12, 0.9 * k, 160)), (0.0, 0.35, plastic(0.9 * k)),
                  (gap, 0.7, hit(386226, 0.0, 0.3, 0.62 * k, 70, 5000)), (gap, 0.5, boards(k)), (gap, 0.5, hit(*CARTON[i], 0.28, 0.85 * k)))


def boards(size=1.0, length=0.35):
    """Bretter und Klötze einer Holzpalette."""
    return modes(length, [[92 * size, 0.6, 20], [171 * size, 0.7, 24], [238 * size, 0.5, 30], [349 * size, 0.4, 36], [521 * size, 0.25, 48],
                          [830 * size, 0.16, 70], [1290 * size, 0.09, 100]], 0.07)


KNOCKS = [(386222, 3.02), (386222, 6.0), (386222, 15.04), (386226, 0.0), (386224, 0.06), (386223, 0.41)]


def slab(k):
    """Ein Klotzfuß der Palette trifft auf."""
    number, at = KNOCKS[rng.integers(len(KNOCKS))]
    return mix(0.4, (0, 0.65, hit(number, at, 0.24, 0.62 * k, 70, 7000)), (0, 0.6, boards(k)))


def wood():
    """Allgemeiner Schlag auf Holz: Bauen, Aufhängen."""
    for i in range(5):
        k = rng.uniform(0.95, 1.1)
        yield mix(0.42, (0, 0.8, hit(*KNOCKS[i], 0.24, 0.8 * k, 80, 9000)), (0, 0.45, boards(1.15 * k)))


def pallet_up():
    """Gabel fährt unter die Bretter: Stahl an Holz, dann hebt es knarzend ab."""
    for i in range(4):
        k = rng.uniform(0.93, 1.07)
        creak = band(clip(159645, [0.62, 3.98, 4.98, 5.6][i], 0.32), 250, 5000)
        yield mix(0.75, (0, 0.55, slab(1.15 * k)), (0.0, 0.16, hit(340494, [0.11, 0.48, 0.83, 1.17][i], 0.25, 0.8 * k, 300, 9000)),
                  (0.09, 0.3, slab(1.35 * k)), (0.16, 0.2, unit(speed(fade(creak, 0.05, 0.15), 0.62 * k))))


def pallet_down():
    """Palette auf Beton: Die Klötze treffen kurz nacheinander auf, die Bretter klappern nach."""
    for i in range(5):
        k = rng.uniform(0.9, 1.05)
        a, b = rng.uniform(0.02, 0.05), rng.uniform(0.07, 0.12)
        low = modes(0.4, [[58, 0.8, 16], [83, 0.5, 20]])
        yield mix(0.75, (0, 0.75, slab(0.85 * k)), (0, 0.55, low), (a, 0.9, slab(0.95 * k)), (b, 0.4, slab(1.2 * k)),
                  (b + 0.05, 0.16, slab(1.5 * k)), (a, 0.2, hit(431902, 1.71, 0.12, 0.6, 400)))


def pallet_rack():
    """Palette auf Regalträger: Holz auf Stahlprofil, das Regal klingt nach."""
    for i in range(4):
        k = rng.uniform(0.94, 1.06)
        ring = modes(0.9, [[212, 0.4, 9], [447, 0.35, 11], [731, 0.22, 13], [1180, 0.14, 16], [2260, 0.07, 22]], 0.05)
        yield mix(1.0, (0, 0.8, slab(k)), (0.0, 0.3, ring), (0.03, 0.28, hit(340494, [0.11, 0.48, 0.83, 1.17][i], 0.3, 0.7 * k, 200, 8000)),
                  (rng.uniform(0.05, 0.09), 0.6, slab(1.1 * k)))


STEPS = [32635, 32639, 32642, 32643, 32644, 32646, 32638, 166509]


def step():
    """Sicherheitsschuh auf glattem Beton: harte Ferse, weiche Sohle, ein wenig Staub unter dem Profil."""
    for i, number in enumerate(STEPS):
        k = rng.uniform(0.86, 0.96)
        body = fade(band(clip(number, 0.0, 0.34), 75, 9000), 0.004, 0.16)
        grit = fade(band(noise(0.16), 1800, 7500), 0.03, 0.1) * rng.uniform(0.3, 1, int(0.16 * SR))
        yield mix(0.42, (0, 1.0, unit(speed(body, k))), (0.0, 0.22, modes(0.2, [[94, 0.8, 38], [143, 0.4, 45]])), (0.05, 0.012, grit))


def step_out():
    """Schritt auf dem Hof: Asphalt, trockener und körniger."""
    for i, at in enumerate([0.51, 1.16, 1.71, 2.23, 2.8, 1.16]):
        sole = hit(431902, at, 0.22, rng.uniform(0.84, 0.98), 90, 9000 if at != 0.51 else 5000)
        grit = fade(band(noise(0.2), 1200, 8000), 0.04, 0.13) * (rng.random(int(0.2 * SR)) < 0.06)
        yield mix(0.4, (0, 0.9, sole), (0, 0.22, modes(0.16, [[98, 0.7, 45]])), (0.03, 0.1, unit(grit)),
                  (0.0, 0.25, unit(fade(band(clip(STEPS[i], 0, 0.3), 100, 3000), 0.004, 0.15))))


def joint():
    """Eine harte Rolle fällt in die Bodenfuge."""
    for i in range(6):
        k = rng.uniform(0.9, 1.12)
        yield mix(0.22, (0, 0.8, hit(105055, [0.413, 0.372, 0.435][i % 3], 0.13, 0.85 * k, 90, 9000)), (0, 0.5, modes(0.14, [[118, 0.8, 42], [236, 0.4, 55], [610, 0.14, 90]])),
                  (0.012, 0.12, hit(386218, 0.21, 0.12, 0.8 * k, 500, 8000)))


def brake():
    """Die Magnetbremse fällt ein: zwei trockene Klacks."""
    for i in range(3):
        k = rng.uniform(0.94, 1.06)
        click = modes(0.09, [[390, 0.7, 75], [1130, 0.5, 95], [2470, 0.35, 130]])
        yield mix(0.2, (0, 0.7, click), (0, 0.3, hit(386402, 0.28, 0.09, 1.1 * k, 200, 8000)), (0.022, 0.5, click), (0.022, 0.4, modes(0.1, [[130, 0.8, 50]])))


def impact():
    """Fahrzeug stößt an: Blech, Rahmen, dumpfer Schlag."""
    for i in range(4):
        k = rng.uniform(0.92, 1.06)
        yield mix(1.0, (0, 0.8, hit(54850, [0.18, 1.5, 2.92, 4.36][i], 0.4, 0.6 * k, 45)), (0.004, 0.45, hit(340494, [0.11, 0.48, 0.83, 1.17][i], 0.4, 0.55 * k, 90, 7000)),
                  (0, 0.6, modes(0.5, [[64, 0.9, 14], [97, 0.5, 18]])), (0.05, 0.25, hit(386218, 0.02, 0.45, 0.75 * k, 300, 9000)))


def clank():
    """Gabel oder Mast läuft am Anschlag auf."""
    for i in range(3):
        k = rng.uniform(0.93, 1.07)
        yield mix(0.5, (0, 0.6, hit(340494, [0.11, 0.48, 1.17][i], 0.3, 0.62 * k, 120, 6000)), (0, 0.45, modes(0.4, [[151, 0.7, 17], [388, 0.4, 20], [905, 0.2, 26]])),
                  (0.03, 0.2, hit(386402, 0.1, 0.12, 0.8 * k)))


def honk():
    """Zweiklanghupe eines Flurförderzeugs: scharfe, leicht verstimmte Membran."""
    for length in (0.42, 0.3):
        n = int(length * SR)
        t = np.arange(n) / SR
        drift = 1 + 0.018 * (1 - np.exp(-t / 0.02))
        x = np.zeros(n)
        for hertz, level in ((418.0, 1.0), (503.0, 0.75)):
            phase = np.cumsum(hertz * drift) / SR * 2 * np.pi
            x += level * np.tanh(2.6 * np.sin(phase) + 0.9 * np.sin(2 * phase + 0.6))
        x = band(x, 350, 3600, 0.2) + 0.35 * band(x, 1500, 5000)
        horn = fade(x, 0.012, 0.03)
        real = band(clip(164626, 0.84, 0.4), 250, 6000)[:n]
        real = np.pad(fade(real, 0.01, 0.05), (0, n - len(real)))
        yield mix(length + 0.1, (0, 0.75, unit(horn)), (0, 0.4, unit(real)))


def hiss():
    """Druckluftbremse eines Lkw: Knall des Ventils, dann entweicht Luft."""
    for k in (1.0, 0.86):
        t = np.arange(int(1.5 * SR)) / SR
        air = band(noise(1.5), 900 * k, 9000 * k) * (np.exp(-t * 3.4 / k) + 0.25 * np.exp(-t * 1.4)) * wander(len(t), 60, 0.2)
        soda = band(clip(398077, 0.9, 1.5), 700)
        soda = np.pad(soda, (0, len(t) - len(soda))) * np.exp(-t * 2.2)
        yield mix(1.6, (0, 0.55, unit(air) * np.minimum(1, t / 0.006)), (0, 0.35, unit(soda)), (0, 0.5, modes(0.15, [[88, 0.8, 34], [190, 0.4, 44]])),
                  (0.0, 0.3, hit(386402, 0.28, 0.08, 0.7, 150)), (1.25 * k, 0.05, hit(386402, 0.1, 0.1, 0.9)))


def shutter():
    """Rolltor am Lkw, ein Lauf von rund 1,7 s, zum Schluss schlägt es an."""
    for start, k, last in ((0.55, 1.0, 0.8), (3.0, 1.05, 1.0)):
        run = unit(speed(band(clip(403546, start, 2.1), 90, 9000), 1.15 * k))
        low = unit(band(clip(383828, 1.4, 1.9), 60, 1500))
        end = 1.62
        yield mix(2.3, (0, 0.6, fade(run[:int(1.75 * SR)], 0.05, 0.2)), (0, 0.45, fade(low[:int(1.7 * SR)], 0.15, 0.2)),
                  (end, 0.75 * last, hit(153362, 0.1, 0.4, 0.85 * k, 45)), (end, 0.3 * last, hit(334683, 0.81, 0.4, 0.8 * k, 90, 6000)),
                  (end + 0.09, 0.25, hit(340494, 0.48, 0.3, 0.7, 150, 5000)))


def far():
    """Aus der Tiefe der Halle: Paletten, Blech, eine Kette, jemand räumt um. Dumpf, weil weit weg."""
    bang = clip(415333, 0.36, 4.2)
    yield fade(band(bang, 60, 1600), 0.01, 2.0)
    yield fade(speed(band(bang, 90, 2600), 1.35), 0.01, 1.6)
    yield mix(2.6, (0, 0.7, slab(0.9)), (0.13, 0.5, slab(1.0)), (0.0, 0.35, fade(speed(band(bang, 60, 1200), 1.1), 0.02, 2.0)))
    yield mix(1.6, *[(0.16 * i + rng.uniform(0, 0.05), rng.uniform(0.3, 0.7), hit(*CARTON[i], 0.28, 0.8, 90, 3000)) for i in range(6)])
    yield mix(1.6, (0, 0.6, band(clip(386172, 0.05, 0.6), 200, 3500)), (0.55, 0.5, band(clip(386173, 0.0, 0.6), 200, 3500)), (1.05, 0.5, slab(1.2)))
    yield mix(2.4, (0, 0.6, fade(band(clip(414820, 0.9, 1.9), 80, 2200), 0.1, 0.5)), (1.9, 0.12, hit(153362, 0.1, 0.4, 0.8, 50, 2000)))


def far_beep():
    """Irgendwo setzt ein Stapler zurück."""
    one = fade(band(clip(340707, 0.29, 0.37), 900, 4500), 0.008, 0.02)
    for count in (4, 6):
        yield mix(0.67 * count, *[(0.67 * i, 1.0, one) for i in range(count)])


# Für das Packen (Zweig obst-packen): Karton, Glas, Folie, knarzender und stürzender Stapel

def carton():
    """Karton abstellen: weiche Kante, hohler Bauch."""
    events = CARTON + [(215472, 0.85), (215473, 3.43)]
    for i in range(6):
        k = rng.uniform(0.95, 1.12)
        rub = fade(band(clip(334214, 1.1 + 0.35 * i, 0.18), 700, 9000), 0.04, 0.1)
        yield mix(0.45, (0, 0.12, unit(rub)), (0.05, 0.9, hit(*events[(i + 1) % 8], 0.34, k, 70)), (0.05, 0.3, modes(0.2, [[122 * k, 0.8, 32], [207 * k, 0.4, 40]])))


def glass():
    """Sechserpack Weinflaschen: Die Flaschen stoßen im Karton aneinander."""
    clinks = [(377987, 0.73), (377987, 2.48), (377987, 2.64), (377987, 3.58), (253337, 2.64), (253337, 6.0), (253337, 14.88), (253337, 21.79)]
    for i in range(5):
        k = rng.uniform(0.95, 1.05)
        yield mix(0.6, *[(rng.uniform(0.0, 0.03) + 0.045 * n, [0.5, 0.35, 0.2][n], hit(*clinks[(i + 3 * n) % 8], 0.4, k * [1, 1.06, 0.94][n], 500)) for n in range(3)],
                  (0, 0.45, hit(*CARTON[i], 0.3, 0.95 * k)))


def film():
    """Schrumpffolie knistert unter den Händen."""
    for i, (number, at) in enumerate([(431213, 1.35), (431213, 2.9), (431213, 4.1), (431211, 1.9)]):
        yield mix(0.6, (0, 0.9, unit(fade(band(clip(number, at, 0.5), 400, 14000), 0.04, 0.2))))


def creak():
    """Der Stapel arbeitet: Warnung, bevor er kippt."""
    for i, at in enumerate([0.6, 3.75, 4.6, 5.4]):
        body = speed(band(clip(159645, at, 0.75), 120, 6000), [0.5, 0.45, 0.55, 0.42][i])
        yield mix(1.7, (0, 0.8, unit(fade(body, 0.1, 0.4))), (0.2, 0.1, hit(*CARTON[i], 0.3, 0.7)), (0.7, 0.07, hit(*KNOCKS[i], 0.2, 0.6, 80, 4000)))


def collapse():
    """Die Palette stürzt ein: Kisten, Karton und Holz rutschen und schlagen auf, dann kullert der Rest aus."""
    for bottles in (False, True):
        layers = [(0, 0.35, fade(speed(band(clip(159645, 4.0, 0.6), 120, 5000), 0.6), 0.02, 0.4))]
        for n in range(26):
            at = 0.18 + 1.5 * rng.beta(1.6, 2.6)
            k = rng.uniform(0.7, 1.05)
            kind = rng.integers(3)
            sound = hit(*CARTON[rng.integers(6)], 0.34, k) if kind == 0 else mix(0.3, (0, 0.8, hit(426266, DRAWER[rng.integers(5)], 0.2, k, 110)), (0, 0.6, plastic(k))) \
                if kind == 1 else slab(k)
            layers.append((at, rng.uniform(0.35, 0.9), sound))
        layers += [(0.42, 0.7, modes(0.6, [[52, 0.9, 9], [77, 0.6, 12]])), (0.5, 0.6, hit(215472, 6.83, 0.6, 0.75))]
        for n in range(6):
            layers.append((1.7 + 0.75 * rng.random(), rng.uniform(0.1, 0.25), hit(426266, DRAWER[rng.integers(5)], 0.15, rng.uniform(0.9, 1.3), 200)))
        if bottles:
            layers += [(0.5, 0.5, band(clip(401619, 0.05, 0.9), 600)), (0.85, 0.4, band(clip(401619, 1.38, 0.9), 600))]
            layers += [(0.4 + 1.2 * rng.random(), 0.3, hit(253337, [2.64, 6.0, 13.33, 14.88][n], 0.4, 1.0, 500)) for n in range(4)]
        yield mix(3.0, *layers)


# ---- Schleifen ----

def motor():
    """Fahrmotor mit Getriebe bei vollem Tempo: Aufnahme eines Stellmotors, darunter Pol- und Zahnton."""
    count = 7.0
    real = grains(count, [band(clip(329611, 2.65, 2.7), 170, 7000)], 0.5, (0.99, 1.01), 0.9)
    # Der Pfeifton des Stellmotors trägt sonst alles andere.
    real -= 0.7 * band(real, 560, 860, 0.05)
    x = 0.55 * real / rms(real)
    tone = tones(count, 148, [(1, 0.5), (2, 0.35), (3, 0.12), (5.4, 0.3), (10.8, 0.16), (16.2, 0.06)], 0.0015)
    return x + 0.5 * tone / rms(tone) + 0.12 * noise_loop(count, 500, 5000)


def noise_loop(length, low, high):
    x = band(noise(length), low, high)
    return x / rms(x)


def roll():
    """Harte Rollen auf geschliffenem Beton."""
    sources = [band(clip(105053, 0.4, 1.9), 60, 9000), band(clip(105059, 0.05, 1.45), 60, 9000)]
    x = grains(9.0, sources, 0.28, (0.8, 1.0))
    return x * wander(len(x), 40, 0.18) + 0.35 * noise_loop(9.0, 70, 420)


def roll_out():
    """Dieselben Rollen auf Asphalt: rauer, heller, unruhiger."""
    sources = [band(clip(105059, 0.05, 1.45), 90, 12000), band(clip(262603, 2.6, 1.6), 300, 12000)]
    x = grains(9.0, sources, 0.14, (0.85, 1.2), 0.5)
    return x * wander(len(x), 160, 0.35) + 0.3 * noise_loop(9.0, 110, 900) * wander(len(x), 220, 0.6)


def fork():
    """Hydraulikpumpe hebt: Motor unter Last, die Zahnradpumpe singt."""
    pump = circle(band(clip(327900, 1.3, 6.2), 110, 9000), 5.4)
    length = len(pump) / SR
    tone = tones(length, 97, [(1, 0.5), (2, 0.3), (4, 0.18), (9, 0.3), (18, 0.1)], 0.001)
    return pump / rms(pump) + 0.45 * tone / rms(tone)


def sink():
    """Gabel senkt sich: kein Motor, nur Öl, das durch das Ventil strömt."""
    x = noise_loop(6.0, 380, 2600) + 0.5 * noise_loop(6.0, 1400, 1900) + 0.3 * noise_loop(6.0, 90, 220)
    return x * wander(len(x), 50, 0.14)


def squeal():
    """Rollenbelag rutscht über Beton."""
    rub = grains(3.0, [band(clip(128317, 0.1, 1.25), 300, 9000)], 0.2)
    cry = grains(3.0, [band(clip(128331, 1.3, 0.5), 450, 7000)], 0.24, (1.15, 1.3))
    return 0.6 * rub / rms(rub) + cry / rms(cry)


def freewheel():
    """Freilauf am Fahrrad, mittleres Tempo."""
    return circle(band(clip(433861, 3.6, 3.4), 600, 18000), 2.6, 0.02, 0.05)


def whirr():
    """Nabenmotor des E-Rads: leise und hell."""
    tone = tones(6.0, 330, [(1, 0.5), (2, 0.3), (3, 0.1), (6, 0.08)], 0.003)
    real = grains(6.0, [speed(band(clip(329611, 2.65, 2.7), 250, 6000), 1.4)], 0.4, (0.99, 1.01), 0.9)
    return 0.7 * tone / rms(tone) + 0.6 * real / rms(real)


def diesel():
    """Lkw im Leerlauf, dazu die Zündfolge eines Sechszylinders als Druck im Bauch."""
    real = circle(band(clip(370189, 0.2, 7.0), 35, 9000), 6.0)
    length = len(real) / SR
    low = tones(length, 30, [(0.5, 0.25), (1, 0.9), (1.5, 0.3), (2, 0.6), (3, 0.35), (4, 0.2)], 0.004)
    count = len(real)
    knock = np.zeros(count)
    beats = round(30 * length)
    for beat in range(beats):
        i = int((beat + rng.normal(0, 0.03)) * count / beats)
        tick = modes(0.03, [[1250, 0.6, 210], [2100, 0.4, 260], [640, 0.6, 160]], 0.12) * rng.uniform(0.5, 1.0)
        knock[(i + np.arange(len(tick))) % count] += tick
    return real / rms(real) + 0.9 * low / rms(low) + 0.4 * knock / rms(knock)


def beep():
    """Rückfahrwarner des Lkw, vier Töne je Runde."""
    x = band(clip(196567, 1.1, 5.2), 500, 9000)
    return circle(x, 4.03, 0.05, 0.03)


def road():
    """Auto fährt vorbei: Reifen auf Asphalt, wenig Motor."""
    x = grains(8.0, [band(clip(3184, 7.4, 2.8), 60, 8000)], 0.5, (0.95, 1.05), 0.9)
    return x / rms(x) + 0.4 * noise_loop(8.0, 500, 1600)


def belt():
    """Hängebahn: Kette und Rollen, aufgenommen an einer Maschine im Kartonwerk."""
    return circle(band(clip(232882, 3.0, 9.0), 90, 9000), 8.0)


def fan():
    """Deckenventilator: zehn Flügel je Runde schieben Luft vorbei, der Motor brummt leise. 0,476 s je Flügel wie Fittings.blade_time()."""
    count = int(round(10 * 2 * np.pi / 6 / 2.2 * SR))
    air = grains(count / SR, [band(clip(362431, 0.5, 13.0), 60, 5000)], 0.4)[:count]
    air = np.pad(air, (0, count - len(air)))
    turn = np.arange(count) / count * 10
    push = (0.5 - 0.5 * np.cos(2 * np.pi * turn))**1.5
    hum = np.sin(2 * np.pi * round(50 * count / SR) * np.arange(count) / count) + 0.6 * np.sin(2 * np.pi * round(100 * count / SR) * np.arange(count) / count)
    return air / rms(air) * (0.35 + 0.9 * push * wander(count, 10, 0.2)) + 0.25 * hum


def train():
    """Güterzug von Weitem."""
    return grains(10.0, [band(clip(434714, 10.9, 4.0), 50, 4000)], 1.4, (0.98, 1.02), 0.6)


def jet():
    """Verkehrsflugzeug in der Ferne."""
    return grains(9.0, [band(clip(189446, 9.0, 8.0), 50, 5000)], 1.2, (0.98, 1.02), 0.9)


def rain():
    """Schauer auf dem Hof."""
    return circle(clip(427549, 0.8, 14.5), 13.0, 0.8)


def rain_roof():
    """Derselbe Schauer von innen: Er trommelt auf das Hallendach."""
    x = circle(band(clip(420469, 9.0, 14.0), 90, 5000), 12.0, 0.8)
    return x / rms(x) + 0.25 * noise_loop(len(x) / SR, 180, 700)


def hall():
    """Grundton der Halle: Lüftung, Kühlung, ein Hauch Netzbrummen."""
    air = circle(band(clip(362431, 0.3, 13.2), 45, 3500), 12.4, 0.8)
    length = len(air) / SR
    cool = grains(length, [band(clip(413566, 0.5, 14.5), 60, 2500)], 1.5, (0.99, 1.01), 0.9)[:len(air)]
    cool = np.pad(cool, (0, len(air) - len(cool)))
    hum = tones(length, 50, [(1, 0.5), (2, 0.6), (3, 0.15), (4, 0.2), (6, 0.1)], 0.0)
    return air / rms(air) + 0.5 * cool / rms(cool) + 0.18 * hum / rms(hum)


def horn():
    """Schiffshorn, einmal. Lang, deshalb OGG."""
    x = clip(420716, 0.05, 6.0)
    return fade(band(x, 60, 5000), 0.15, 1.2)


SHOTS = [crate, crate_put, crate_wood, wood, pallet_up, pallet_down, pallet_rack, step, step_out, joint, brake, impact, clank, honk, hiss, shutter,
         far, far_beep, carton, glass, film, creak, collapse]
LOOPS = [motor, roll, roll_out, fork, sink, squeal, freewheel, whirr, diesel, beep, road, belt, fan, train, jet, rain, rain_roof, hall, horn]

if __name__ == "__main__":
    SOURCE = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    for make in SHOTS + LOOPS:
        if len(sys.argv) > 2 and make.__name__ not in sys.argv[2:]:
            continue
        # Jedes Geräusch hat seinen eigenen Zufall, sonst ändert eines alle folgenden.
        rng = np.random.default_rng(sum(map(ord, make.__name__)))
        if make in LOOPS:
            save(make.__name__, make(), True)
        else:
            for number, sound in enumerate(make(), 1):
                save(f"{make.__name__}_{number}", sound, False)
