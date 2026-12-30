"""Baut assets/sounds aus CC0-Aufnahmen (Datensatz FSD50K) und eigener Synthese. Braucht numpy und ffmpeg.

python tools/make_sounds.py <Ordner mit <Nummer>.wav aus FSD50K> [Name ...]

Welche Aufnahme wofür steht und woher sie kommt: assets/sounds/HERKUNFT.md. Im Spiel wird nichts davon gebraucht.
Kurze Geräusche haben Varianten (_1, _2 …), Häufiges als WAV, der Rest und Schleifen als OGG. Die Schleifen entstehen auf einem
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


# Gleichmäßige Töne haben kaum Spitzen und lägen sonst zu nah am Rauschen. In den Tabellen im Spiel abgezogen.
HIGHER = {"ui_ready": 4, "gull": 5, "ui_rush": 5, "ui_won_1": 4, "ui_won_2": 1, "jack_answer": 5, "jack_stop": 5, "blinker": -8}


# Was oft oder mehrfach zugleich losgeht, bleibt WAV: Ein OGG zu starten kostet Godot bis zu 0,7 ms, ein WAV fast nichts.
# Seltenes und Schleifen werden OGG, das ist etwa ein Sechstel so groß.
PLAIN = {"jump", "land", "light_switch", "hand_grip", "thumb_spring", "thumb_click", "fork_button", "bt_pedal", "staff_grab", "staff_put", "step_load", "crate", "crate_put", "step", "step_out", "step_wet", "joint", "drip", "brake",
         "put_box", "put_carton", "put_cans", "put_rolls", "put_sack", "put_shrink", "impact", "rattle_hit",
         "bottle_break", "wobble", "bt_joint", "step_tile", "step_concrete",
         "drop_carton", "put_empty", "put_glass", "drop_glass", "drop_box", "drop_crate", "drop_shrink", "drop_cans", "drop_sack", "put_pouch", "drop_pouch", "slide_carton", "slide_crate", "slide_foil"}


def trim(x):
    """Schneidet das Ende ab, sobald nichts mehr über 60 dB unter der Spitze liegt."""
    last = np.where(np.abs(x) > max(np.abs(x).max() / 1000, 2 / 32768))[0][-1]
    return fade(x[:last + int(0.008 * SR)], 0.0, 0.008)


def lean_rate(x):
    """Kleinste Abtastrate, bei der gehörrichtig höchstens ein Hunderttausendstel des Klangs fehlt."""
    power = np.abs(np.fft.rfft(ear(x)))**2
    hertz = np.fft.rfftfreq(len(x), 1 / SR)
    for rate in (22050, 32000):
        if power[hertz > 0.45 * rate].sum() < 1e-5 * power.sum():
            return rate
    return SR


def save(name, x, loop):
    ogg = loop or not (name.startswith("ui_") or name.rsplit("_", 1)[0] in PLAIN)
    # Stille davor und dahinter, sonst läuft der Filter am Ende in den Anfang.
    x = band(x, 25.0) if loop else band(np.pad(x, SR // 4), 25.0)[SR // 4:-SR // 4]
    heard = ear(x)
    if loop:
        x = x * 10**((HIGHER.get(name, 0) - 23) / 20) / rms(heard)
    else:
        n = int(0.05 * SR)
        power = np.convolve(np.pad(heard, (0, n))**2, np.ones(n) / n, "valid")
        x = fade(x, 0.001, 0.03) * 10**((HIGHER.get(name.rsplit("_", 1)[0], 0) - 20) / 20) / np.sqrt(power.max())
    # Einzelne Spitzen weich begrenzen statt das Ganze leiser zu machen.
    knee, top = 0.7, 0.9
    over = np.abs(x) > knee
    loudest = 20 * np.log10(np.abs(x).max())
    x[over] = np.sign(x[over]) * (knee + (top - knee) * np.tanh((np.abs(x[over]) - knee) / (top - knee)))
    rate = SR
    if not ogg:
        x = trim(x)
        rate = lean_rate(x)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    path = os.path.join(OUT, name + (".ogg" if ogg else ".wav"))
    how = ["-c:a", "libvorbis", "-q:a", "5"] if ogg else ["-c:a", "pcm_s16le", "-ar", str(rate)]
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
    for i in range(3):
        k = rng.uniform(0.9, 1.12)
        yield mix(0.22, (0, 0.8, hit(105055, [0.413, 0.372, 0.435][i % 3], 0.13, 0.85 * k, 90, 9000)), (0, 0.5, modes(0.14, [[118, 0.8, 42], [236, 0.4, 55], [610, 0.14, 90]])),
                  (0.012, 0.12, hit(386218, 0.21, 0.12, 0.8 * k, 500, 8000)))


def brake():
    """Die Magnetbremse fällt ein: zwei trockene Klacks."""
    for k, gap in [(1.0, 0.022), (0.86, 0.034), (1.14, 0.015)]:
        click = modes(0.09, [[390 * k, 0.7, 75], [1130 * k, 0.5, 95], [2470 * k, 0.35, 130]])
        yield mix(0.2, (0, 0.7, click), (0, 0.3, hit(386402, 0.28, 0.09, 1.1 * k, 200, 8000)), (gap, 0.5, click), (gap, 0.4, modes(0.1, [[130, 0.8, 50]])))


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
    for k in (1.0, 0.72):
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


# ---- Runde 2: Ladung, Nässe, draußen ----

def rattle_hit():
    """Klappern der Kisten, wenn die Achse über eine Fuge geht."""
    for i in range(5):
        k = rng.uniform(0.95, 1.2)
        layers = [(0.0, 0.8, hit(426266, DRAWER[i], 0.1, 1.2 * k, 200)), (0.0, 0.4, plastic(1.1 * k))]
        for start in np.cumsum(rng.uniform(0.03, 0.07, 4)):
            layers.append((start, 0.6 * np.exp(-start * 9), hit(426266, DRAWER[rng.integers(5)], 0.07, rng.uniform(1.2, 1.7), 300)))
        yield mix(0.45, *layers)


def step_wet():
    """Sohle auf nassem Boden: weicher Schritt, dazu ein Spritzer."""
    for i, at in enumerate([0.14, 0.73, 1.44, 1.99, 2.79, 3.52]):
        k = rng.uniform(0.95, 1.08)
        t = np.arange(int(0.2 * SR)) / SR
        splash = unit(band(noise(0.2) * wander(len(t), 25, 0.9), 1500, 7000)) * np.minimum(t / 0.012, 1) * np.exp(-t * 26)
        yield mix(0.36, (0.0, 0.9, hit(335760, at, 0.28, k, 80, 12000)), (rng.uniform(0.01, 0.03), 0.4, splash))


def lively(x, floor=0.12):
    """Drückt das Rauschen zwischen den Rufen weg."""
    n = int(0.02 * SR)
    loud = np.sqrt(np.convolve(x**2, np.ones(n) / n, "same"))
    return x * np.clip((loud / loud.max() - floor) / 0.2, 0, 1)


def bird():
    """Vogelstimmen einzeln, damit sich draußen nichts erkennbar wiederholt."""
    for number, at, length in [(427040, 0.62, 1.5), (427040, 2.7, 1.9), (427040, 4.75, 1.5), (427040, 9.6, 1.1), (394851, 5.6, 1.9), (394851, 7.4, 2.2)]:
        yield fade(lively(band(clip(number, at, length), 1900, 11000, 0.1)), 0.03, 0.2)


def gull():
    """Möwen am Hafen."""
    for number, at, length in [(331685, 2.7, 1.7), (331685, 5.1, 1.8), (331685, 6.9, 2.4), (174905, 2.9, 2.0), (174905, 5.2, 1.7)]:
        yield fade(lively(band(clip(number, at, length), 900, 9000, 0.1), 0.08), 0.03, 0.25)


# ---- Fürs Ankommen und den Arbeitstag vorgesehen ----

def door_open():
    """Haustür auf: Klinke, Falle, Dichtung."""
    for i, k in enumerate([1.0, 0.94, 1.07]):
        yield mix(0.7, (0.0, 0.5, hit(394946, 0.42, 0.18, 1.1 * k, 150)), (0.13, 0.7, hit(428347, 0.4, 0.09, k, 120)),
                  (0.2, 0.22, fade(unit(band(noise(0.4), 250, 1600)), 0.1, 0.28)))


def door_close():
    """Haustür zu: Blatt im Rahmen, Schloss."""
    for i, (number, at) in enumerate([(394946, 1.03), (428347, 0.5), (424160, 5.92)]):
        yield mix(0.9, (0.0, 0.9, hit(number, at, 0.55, rng.uniform(0.95, 1.03), 60)), (0.05, 0.3, hit(394946, 0.42, 0.18, 1.0, 200)))


def glass_door():
    """Schwere Glastür mit Metallrahmen fällt zu, die Scheibe schwingt nach."""
    for i, k in enumerate([1.0, 0.93, 1.06]):
        pane = modes(0.8, [[118 * k, 0.8, 9], [203 * k, 0.5, 12], [391 * k, 0.3, 16], [1270 * k, 0.10, 22], [2380 * k, 0.06, 28]], 0.02)
        yield mix(1.1, (0.0, 0.4, hit(360497, 4.5, 0.2, k, 200)), (0.22, 0.9, hit(330276, 1.13, 0.5, k, 60)), (0.22, 0.3, pane),
                  (0.27, 0.35, hit(340494, 0.0, 0.2, 1.3 * k, 400)))


def tin(k, length=0.5):
    """Dünnes Blech einer Spindtür."""
    return modes(length, [[143 * k, 0.7, 13], [231 * k, 0.6, 15], [377 * k, 0.5, 18], [612 * k, 0.3, 22], [1130 * k, 0.2, 30], [2210 * k, 0.1, 42]], 0.05)


def locker_open():
    """Spind auf: Riegel, Blech federt."""
    for i, k in enumerate([1.0, 1.08, 0.94]):
        yield mix(0.7, (0.0, 0.6, hit(386402, 0.0, 0.1, 1.2 * k, 400)), (0.05, 0.6, hit(209656, 0.37, 0.25, 1.1 * k, 120)), (0.05, 0.4, tin(1.1 * k)))


def locker_close():
    """Spind zu."""
    for i, k in enumerate([1.0, 0.93, 1.06]):
        yield mix(0.9, (0.0, 0.9, hit(209656, 0.03, 0.6, k, 80)), (0.0, 0.35, tin(k, 0.7)), (0.09, 0.35, hit(386402, 0.0, 0.1, k, 400)))


def clothes():
    """Jacke an: Stoff raschelt, Reißverschluss."""
    for at, length in [(2.0, 0.95), (5.1, 0.9), (4.05, 0.7)]:
        t = np.arange(int(1.0 * SR)) / SR
        rub = unit(band(noise(1.0), 300, 3800)) * np.clip(np.sin(t * 9) * wander(len(t), 14, 0.7), 0, 1) * 0.5
        yield mix(1.9, (0.0, 0.5, fade(rub, 0.05, 0.2)), (0.95, 0.8, fade(unit(band(clip(388477, at, length), 200)), 0.02, 0.1)))


def punch_clock():
    """Stempeluhr: Karte rein, Werk schlägt, kurzer Ton."""
    for i, k in enumerate([1.0, 0.96, 1.05]):
        yield mix(1.0, (0.0, 0.25, hit(*CARTON[i], 0.15, 1.8, 500)), (0.2, 0.9, hit(396467, 0.17, 0.4, 1.1 * k, 90)),
                  (0.22, 0.5, hit(386226, 0.0, 0.2, 0.9 * k, 80)), (0.6, 0.18, fade(modes(0.16, [[1960, 1, 3], [3920, 0.2, 5]], 0), 0.005, 0.03)))


def coffee():
    """Kaffeemaschine: Taste, die Pumpe arbeitet, Kaffee läuft in den Becher, Dampf zum Schluss."""
    for i, k in enumerate([1.0, 0.94]):
        pump = fade(unit(band(speed(clip(327900, 1.4 + 0.5 * i, 3.2), 0.62 * k), 90, 2600)), 0.12, 0.5)
        yield mix(6.0, (0.0, 0.3, hit(414763, 0.14, 0.12, 0.9 * k, 250, 9000)), (0.25, 0.22, pump),
                  (0.95, 0.8, fade(unit(band(clip(432775, 0.75, 3.9), 250)), 0.3, 0.6)),
                  (4.9, 0.25, fade(unit(band(clip(153290, 1.0 + i, 0.9), 900)), 0.03, 0.7)))


def water_cooler():
    """Wasserspender: Becher aus dem Halter, Hebel, Wasser läuft in den Becher, Hebel zurück."""
    for i, k in enumerate([1.0, 1.07]):
        cup = unit(fade(band(speed(clip(*BAGS[i], 0.25), 1.3 * k), 900, 9000), 0.02, 0.12))
        water = fade(unit(band(speed(clip(414077, 2.4 + 2.2 * i, 3.0), k), 250, 11000)), 0.12, 0.25)
        yield mix(4.1, (0.0, 0.2, cup), (0.55, 0.35, hit(386402, 0.0, 0.08, 1.2 * k, 300)), (0.65, 0.6, water),
                  (3.45, 0.4, hit(386402, 0.0, 0.08, 1.05 * k, 250)))


def vending():
    """Getränkeautomat: Münzen fallen durch, Taste, die Dose poltert ins Fach. Ein echter Automat."""
    for i, k in enumerate([1.0, 0.95]):
        coins = unit(fade(band(speed(clip(250194, 0.95, 1.0), k), 200), 0.05, 0.15))
        fall = unit(fade(band(speed(clip(250194, 3.55, 1.35), k), 70), 0.05, 0.1))
        flap = unit(fade(band(speed(clip(250194, 4.95, 1.2), k), 120), 0.05, 0.2))
        yield mix(4.4, (0.0, 0.3, coins), (1.05 + 0.1 * i, 0.3, hit(414763, 0.14, 0.12, 0.8, 200, 8000)),
                  (1.45 + 0.1 * i, 0.95, fall), (2.95 + 0.15 * i, 0.3, flap))


def light_switch():
    """Lichtschalter: die Wippe kippt, der Kontakt schnappt."""
    for at, k in ((0.7, 0.92), (1.06, 0.9), (0.7, 0.86)):
        yield mix(0.25, (0.0, 0.85, hit(249931, at, 0.16, k, 220, 11000)), (0.012, 0.3, hit(426266, DRAWER[1], 0.06, 1.5 * k, 250, 5000)))


def cubicle_bolt():
    """Riegel der WC-Kabine: der Knauf dreht, das Blech gleitet und schlägt an."""
    for i, k in enumerate([1.0, 0.93, 1.07]):
        rub = fade(unit(band(clip(*STONE[i % 3]), 900, 7000)), 0.02, 0.04)
        yield mix(0.4, (0.0, 0.3, hit(398919, (0.3, 0.95, 1.42)[i], 0.1, 1.25 * k, 300)), (0.03, 0.14, rub),
                  (0.12, 0.8, hit(386402, 0.0, 0.1, 1.25 * k, 250)), (0.12, 0.25, hit(340494, STEEL[i], 0.14, 1.5 * k, 400, 7000)))


def hand_grip():
    """Hände fassen den Griff: zwei weiche Schläge auf Gummi, der Handschuh reibt kurz."""
    for i in range(4):
        k = rng.uniform(0.92, 1.1)
        rub = fade(unit(band(noise(0.16) * wander(int(0.16 * SR), 11, 0.7), 350, 2600)), 0.03, 0.1)
        yield mix(0.35, (0.0, 0.6, hit(*CARTON[i], 0.09, 1.25 * k, 120, 2200)), (rng.uniform(0.06, 0.1), 0.7, hit(*CARTON[i + 1], 0.1, 1.1 * k, 110, 2000)),
                  (0.03, 0.18, rub))


def thumb_spring():
    """Der Daumen lässt los, die Feder zieht den Schalter zurück: ein feines Schnarren."""
    for k in (1.0, 0.86, 1.14):
        ticks = [(at / k, rng.uniform(0.25, 0.6) * (1 - 6 * at), hit(414763, 0.14, 0.03, 1.7 * k, 900, 8000)) for at in (0.0, 0.017, 0.037, 0.06, 0.086)]
        yield mix(0.16, (0.0, 0.1, fade(unit(band(noise(0.1), 700, 3200)), 0.02, 0.06)), *ticks)


def thumb_click():
    """Der grüne Schalter rastet in der Mitte ein."""
    for i, k in enumerate([1.0, 0.9, 1.1]):
        yield mix(0.16, (0.0, 0.8, hit(414763, 0.14, 0.09, 1.15 * k, 250, 9000)), (0.004 * i, 0.35, hit(426266, DRAWER[i], 0.05, 1.8 * k, 400)))


def fork_button():
    """Knopf für die Gabel: Gummikappe drückt, darunter ein satter Taster."""
    for i in range(3):
        k = rng.uniform(0.94, 1.06)
        yield mix(0.22, (0.0, 0.3, hit(*CARTON[i], 0.05, 1.7 * k, 200, 2500)), (0.018, 0.8, hit(249931, 1.06, 0.1, 1.12 * k, 300, 7000)))


def bt_pedal():
    """Fußpedal: die Sohle setzt auf das Riffelgummi, das Pedal gibt nach und stößt unten an."""
    for i in range(3):
        k = rng.uniform(0.94, 1.06)
        sole = unit(fade(band(clip(STEPS[i], 0.0, 0.16), 90, 3500), 0.004, 0.09))
        yield mix(0.4, (0.0, 0.5, sole), (0.07, 0.6, hit(386402, 0.0, 0.1, 0.62 * k, 90, 3500)), (0.07, 0.4, thump(1.2 * k)))


def crank():
    """Lenkkurbel des BT: Lager und Kette laufen, der Knauf reibt in der Hand."""
    count = 4 * SR
    chain = grains(4.0, [band(clip(410557, 0.05, 1.7), 300, 6500)], 0.6, (0.72, 0.8), 0.9)
    bed = noise_loop(4.0, 180, 1500)
    return calm(chain / rms(chain) + 0.15 * bed[:count] / rms(bed))


def load_sway():
    """Die Ladung kippelt: Pappe und Folie reiben, Kanten setzen auf und heben sich wieder."""
    count = 6 * SR
    rub = grains(6.0, [band(clip(13842, 0.1, 1.8), 220, 3200)], 0.4, (0.75, 0.95), 0.9)
    x = 0.6 * rub / rms(rub) * wander(count, 13, 0.6)
    at = 0
    while at < count:
        knock = hit(*CARTON[rng.integers(6)], 0.2, rng.uniform(0.6, 0.85), 80, 2800) * rng.uniform(0.3, 1.0)
        x[(at + np.arange(len(knock))) % count] += 9 * knock
        at += int(rng.uniform(0.16, 0.42) * SR)
    return calm(x)


def staff_grab():
    """Hände greifen eine Kiste: Finger an der Pappe, sie löst sich vom Stapel."""
    for i in range(4):
        k = rng.uniform(0.94, 1.1)
        rub = fade(unit(band(clip(13842, 0.2 + 0.35 * i, 0.32), 350, 5000)), 0.05, 0.18)
        yield mix(0.5, (0.0, 0.5, hit(*CARTON[i], 0.1, 1.3 * k, 150, 5000)), (0.05, 0.4, hit(*CARTON[i + 1], 0.1, 1.45 * k, 150, 5000)),
                  (0.1, 0.35, rub))


def staff_put():
    """Kiste sanft abgesetzt: erst die Kante, dann die Fläche, die Hände lösen sich."""
    for i in range(4):
        k = rng.uniform(0.92, 1.06)
        yield mix(0.5, (0.0, 0.4, hit(*CARTON[i], 0.12, 1.05 * k, 100, 4500)), (0.07, 0.8, hit(*CARTON[i + 1], 0.24, 0.8 * k, 70, 3800)),
                  (0.07, 0.3, thump(0.9 * k)), (0.24, 0.12, hit(*CARTON[(i + 2) % 6], 0.08, 1.6 * k, 300, 5000)))


def step_load():
    """Unter Last: die Ware ruckt bei jedem Schritt in den Armen, Stoff der Jacke reibt an der Pappe."""
    for i in range(4):
        k = rng.uniform(0.92, 1.1)
        cloth = fade(unit(band(noise(0.22) * wander(int(0.22 * SR), 14, 0.7), 300, 2800)), 0.06, 0.14)
        yield mix(0.34, (0.02, 0.3, cloth), (0.05, 0.6, hit(*CARTON[i], 0.12, 0.95 * k, 100, 3000)), (0.0, 0.35, thump(1.1 * k)))


def ui_ready():
    """Palette bereitgestellt: ein Haken auf dem Klemmbrett, der Scanner bestätigt. Steigt im Spiel je Palette."""
    yield mix(0.3, (0.0, 0.5, hit(414763, 0.14, 0.09, 1.0, 300, 9000)), (0.03, 0.45, pip(587.3, 0.16)))


def ui_payout():
    """Auftrag komplett: Stempel, dann ein Griff in die volle Kasse, der Gong dazu."""
    yield mix(1.9, (0.0, 0.7, hit(*CARTON[1], 0.2, 0.85, 80, 5000)), (0.0, 0.4, thump(1.0)),
              *[(0.16 + at, level, hit(number, start, 0.4, k, 900, 11000)) for at, level, number, start, k in
                [(0.0, 0.5, 400112, 0.02, 1.0), (0.07, 0.35, 400115, 0.2, 1.1), (0.15, 0.4, 400112, 0.02, 1.14), (0.24, 0.3, 400115, 0.2, 0.95), (0.36, 0.35, 400112, 0.02, 1.06)]],
              (0.2, 0.4, gong(523.3, 1.2)), (0.4, 0.45, gong(784.0, 1.4)))


def ui_payout_less():
    """Auftrag mit Mängeln abgegeben: derselbe Stempel, eine Münze, ein ruhiger Ton. Kein Tadel."""
    yield mix(1.0, (0.0, 0.7, hit(*CARTON[1], 0.2, 0.85, 80, 5000)), (0.0, 0.4, thump(1.0)),
              (0.18, 0.4, hit(400112, 0.02, 0.4, 0.95, 900, 9000)), (0.2, 0.35, soft_tone(523.3, 0.75)))


def car_door():
    """Autotür zu."""
    for number, at in [(157257, 0.02), (387983, 2.8), (404300, 1.08)]:
        yield mix(0.7, (0.0, 1.0, hit(number, at, 0.45, rng.uniform(0.97, 1.03), 45)))


def car_start():
    """Anlasser dreht, Motor springt an und läuft im Stand aus dem Bild."""
    for number, length in [(401558, 2.45), (404299, 3.4)]:
        yield fade(band(clip(number, 0.0, length), 40), 0.02, 1.2)


def keys():
    """Schlüsselbund."""
    for at, length in [(0.4, 0.8), (1.25, 0.75), (2.75, 0.8), (3.9, 0.7)]:
        yield fade(band(clip(433669, at, length), 500, 14000), 0.01, 0.2)


def stair():
    """Schritt auf einer Treppenstufe aus Gitterrost, das Geländer singt leise mit."""
    for i in range(4):
        k = rng.uniform(0.92, 1.08)
        number, at = [(421134, 0.04), (421147, 0.02), (421141, 0.78)][i % 3]
        ring = modes(0.6, [[187 * k, 0.6, 10], [313 * k, 0.5, 12], [548 * k, 0.35, 15], [971 * k, 0.2, 20], [1730 * k, 0.1, 26]], 0.05)
        yield mix(0.65, (0.0, 0.9, hit(number, at, 0.33, k, 70)), (0.0, 0.22, ring), (0.0, 0.3, hit(STEPS[i], 0.0, 0.2, k, 90)))


# ---- Oberfläche: Klemmbrett, Stempel, Handscanner und Hallengong ----

def pip(hertz, length=0.09):
    """Ton eines Handscanners, weich angespielt."""
    return fade(modes(length, [[hertz, 1.0, 6], [2 * hertz, 0.18, 14], [3 * hertz, 0.05, 20]], 0), 0.004, 0.04)


def gong(hertz, length=1.3):
    """Ein Ton des Gongs vor einer Durchsage."""
    return fade(modes(length, [[hertz, 1.0, 3.6], [2 * hertz, 0.3, 6], [3.01 * hertz, 0.1, 9], [4.2 * hertz, 0.04, 16]], 0), 0.006, 0.3)


def ui_open():
    yield mix(0.16, (0.0, 0.5, hit(*CARTON[1], 0.08, 1.9, 350)), (0.045, 0.6, hit(386402, 0.0, 0.06, 1.5, 500, 9000)))


def ui_close():
    yield mix(0.17, (0.0, 0.5, hit(386402, 0.0, 0.05, 1.3, 500, 9000)), (0.04, 0.8, hit(*CARTON[2], 0.11, 1.4, 250)))


def ui_buy():
    """Stempel auf Papier, dann die Kasse."""
    yield mix(0.6, (0.0, 0.9, hit(386226, 0.0, 0.16, 0.95, 90, 6000)), (0.0, 0.3, hit(*CARTON[0], 0.1, 1.3, 300)),
              (0.13, 0.45, hit(400115, 0.2, 0.4, 1.0, 900, 11000)))


def ui_denied():
    """Zweimal dumpf auf den Karton geklopft."""
    yield mix(0.32, (0.0, 0.8, hit(*KNOCKS[0], 0.12, 0.7, 80, 1400)), (0.12, 0.7, hit(*KNOCKS[1], 0.14, 0.62, 80, 1200)))


def ui_coin():
    yield mix(0.55, (0.0, 0.8, hit(400112, 0.02, 0.4, 1.0, 900, 11000)), (0.07, 0.5, hit(400115, 0.2, 0.42, 1.1, 900, 11000)))


def ui_grip():
    """Die Kiste sitzt, der Scanner nimmt sie an."""
    yield mix(0.2, (0.0, 0.55, hit(426266, DRAWER[2], 0.08, 1.5, 300, 7000)), (0.02, 0.35, pip(698.5)))


def ui_precise():
    yield mix(0.75, (0.0, 0.6, hit(340494, 0.0, 0.12, 1.4, 400, 9000)), (0.05, 0.4, pip(784.0)), (0.15, 0.45, gong(1174.7, 0.6)))


def ui_goal():
    yield mix(1.3, (0.0, 0.6, gong(523.3, 0.9)), (0.18, 0.7, gong(784.0, 1.1)))


def ui_rush():
    """Sprechanlage: dreimal kurz."""
    yield mix(0.6, (0.0, 0.5, pip(880.0, 0.1)), (0.14, 0.5, pip(880.0, 0.1)), (0.28, 0.6, pip(1174.7, 0.24)))


def ui_level():
    """Der große Gong der Halle."""
    yield mix(2.2, (0.0, 0.6, gong(392.0)), (0.24, 0.6, gong(493.9)), (0.48, 0.7, gong(587.3, 1.6)), (0.48, 0.3, gong(196.0, 1.6)))


def ui_tick():
    """Fundkiste: eine Karte läuft unter dem Strich durch, ein trockener Tipp wie eine Ratsche."""
    yield mix(0.04, (0.0, 0.7, modes(0.035, [[1650, 0.7, 150], [2900, 0.35, 220], [640, 0.5, 130]], 0)))


def ui_won_1():
    """Fundkiste, Karton: ein kurzer Ton."""
    yield mix(0.6, (0.0, 0.6, gong(392.0, 0.5)))


def ui_won_2():
    """Holz: zwei Töne."""
    yield mix(0.8, (0.0, 0.6, gong(392.0, 0.6)), (0.12, 0.6, gong(493.9, 0.6)))


def ui_won_3():
    """Kupfer: drei Töne."""
    yield mix(1.2, *[(i * 0.11, 0.6, gong(hertz, 0.9)) for i, hertz in enumerate([392.0, 493.9, 587.3])])


def ui_won_4():
    """Silber: vier Töne über einem tiefen."""
    yield mix(1.9, (0.0, 0.35, gong(196.0, 1.7)), *[(i * 0.11, 0.6, gong(hertz, 1.3)) for i, hertz in enumerate([392.0, 493.9, 587.3, 784.0])])


def ui_won_5():
    """Gold: erst der tiefe Gong, dann läuft es zwei Oktaven hinauf und klingt voll aus."""
    run = [392.0, 493.9, 587.3, 784.0, 987.8, 1174.7, 1568.0]
    yield mix(4.2, (0.0, 0.8, gong(98.0, 3.8)), (0.0, 0.5, gong(196.0, 3.4)),
              *[(0.12 + i * 0.09, 0.5, gong(hertz, 1.6)) for i, hertz in enumerate(run)],
              *[(0.9, 0.45, gong(hertz, 3.0)) for hertz in (392.0, 587.3, 784.0, 987.8)],
              *[(1.2 + i * 0.13, 0.13, gong(hertz, 0.8)) for i, hertz in enumerate([1568.0, 1975.5, 2349.3, 1975.5, 2349.3, 3136.0])])


# ---- Schleifen, Runde 2 ----

def rattle():
    """Volle Palette in Fahrt: viele kleine Stöße von Kunststoff auf Kunststoff, mal dichter, mal lockerer."""
    count = 9 * SR
    x, dense = np.zeros(count), wander(count, 11, 0.4)
    at = 0
    while at < count:
        k = rng.uniform(1.1, 1.8)
        tap = hit(426266, DRAWER[rng.integers(5)], 0.08, k, 250)
        tap = mix(0.14, (0, 0.8, tap), (0, 0.35, plastic(1.2 * k))) * rng.uniform(0.15, 1.0)**1.5
        x[(at + np.arange(len(tap))) % count] += tap
        at += int(rng.exponential(0.035) / dense[at] * SR) + 200
    return x


def roll_wet():
    """Reifen ziehen Wasser vom Asphalt."""
    return band(grains(9.0, [clip(396488, 1.0, 10.0), clip(396489, 1.0, 13.0)], 0.6), 700, 9000)


def wind():
    """Wind über den Hof, in Böen."""
    low = grains(16.0, [clip(337692, 1.0, 7.0)], 1.6, (0.9, 1.1), 0.5)
    leaves = band(grains(16.0, [clip(79253, 0.8, 6.6)], 1.2, (0.9, 1.1)), 700, 7000)
    return (unit(band(low, 90, 1500)) + 0.25 * unit(leaves)) * wander(16 * SR, 7, 0.35)


def crickets():
    """Grillen in der Nacht, zwei weit auseinander."""
    near = band(clip(428679, 0.3, 23.5), 2800, 11000, 0.1)
    return circle(near[:int(13 * SR)] + 0.5 * near[int(9.6 * SR):int(22.6 * SR)], 11.5, 0.8)


def canteen():
    """Gemurmel ohne verständliche Worte, ab und zu Geschirr."""
    x = band(circle(clip(260123), 20.0, 1.2), 120, 2600)
    y = band(circle(speed(clip(260122), 0.93), 20.0, 1.2), 120, 2200)
    n = min(len(x), len(y))
    x = x[:n] / rms(x) + 0.7 * np.roll(y[:n], n // 3) / rms(y)
    for at, start in [(2.3, 0.06), (7.9, 1.6), (12.4, 1.04), (17.1, 0.06)]:
        dish = hit(214850, start, 0.5, rng.uniform(0.85, 1.1), 900, 9000) * rng.uniform(0.8, 1.4)
        x[(int(at * SR) + np.arange(len(dish))) % n] += dish
    return x


def office():
    """Büro: leise Lüftung, dahinter die Halle durch Wand und Scheibe."""
    n = 16 * SR
    air = band(grains(16.0, [clip(136251, 1.0, 10.0)], 1.0), 90, 700, 0.4)
    work, pallets = np.zeros(n), list(pallet_down())
    for start in [0.5, 4.2, 7.0, 11.3, 13.9]:
        thud = pallets[rng.integers(len(pallets))]
        work[(int(start * SR) + np.arange(len(thud))) % n] += unit(thud) * rng.uniform(0.3, 0.8)
    machines = band(grains(16.0, [clip(105053)], 0.8), 60, 420)
    hall_side = band(work, 45, 380) * 6 + 0.5 * machines / rms(machines) * wander(n, 5, 0.6)
    return air / rms(air) + 0.8 * hall_side


# ---- Runde 3: Bruch und Pfützen ----

PUDDLE = [1.41, 3.19, 3.93, 4.62, 5.29, 6.61]
SHARDS = [(331927, 0.36), (331927, 0.95), (331925, 0.17), (194698, 0.55), (378321, 2.4), (164539, 1.42)]


def shard_rain(length, count, begin=0.0):
    """Einzelne Splitter springen nach, erst dicht, dann vereinzelt."""
    layers = []
    for start in begin + (length - begin - 0.2) * np.sort(rng.random(count))**1.7:
        number, at = SHARDS[rng.integers(len(SHARDS))]
        layers.append((start, rng.uniform(0.2, 0.8) * np.exp(-1.6 * start / length), hit(number, at, 0.16, rng.uniform(1.0, 1.7), 900)))
    return mix(length, *layers)


def splat(length=0.35, dark=1.0):
    """Ein Schwall klatscht auf den Boden."""
    t = np.arange(int(length * SR)) / SR
    return unit(band(noise(length) * wander(len(t), 40, 0.8), 350 * dark, 5200)) * np.minimum(t / 0.008, 1) * np.exp(-t * 13)


def bottle_break():
    """Eine Flasche fällt und zerspringt, der Inhalt klatscht hinterher."""
    for number, at, length in [(378285, 1.24, 1.2), (401619, 0.0, 0.9), (127543, 0.07, 0.8), (378321, 1.56, 1.1), (389804, 0.3, 0.7)]:
        yield mix(1.3, (0.0, 0.9, hit(number, at, length, rng.uniform(0.94, 1.04), 120)), (0.02, 0.35, splat()), (0.1, 0.35, shard_rain(1.1, 7)))


def shards():
    """Scherben rieseln nach."""
    for count in (9, 13, 8, 16, 11):
        yield shard_rain(1.5, count)


def spill():
    """Der Rest läuft auf den Beton: kurzer Schwall, dann rieselt es gleichmäßig und versiegt. Nichts gluckert."""
    for i, (begin, k) in enumerate([(2.0, 1.0), (7.5, 0.9), (13.0, 1.1)]):
        t = np.arange(int(2.6 * SR)) / SR
        run = band(speed(clip(202529, begin, 3.2), k), 450, 9000)[:len(t)]
        run = unit(run) * np.minimum(t / 0.05, 1) * (np.exp(-t * 2.4) * 0.9 + 0.12 * np.exp(-t * 0.9))
        gush = band(noise(0.7) * wander(int(0.7 * SR), 30, 0.7), 300 * k, 4200) * np.exp(-np.arange(int(0.7 * SR)) / SR * 7)
        drops = [(0.4 + 1.9 * rng.random()**1.4, rng.uniform(0.04, 0.14), band(noise(0.03), 1200, 7000) * np.exp(-np.arange(int(0.03 * SR)) / SR * 160)) for _ in range(14)]
        yield fade(mix(2.6, (0.0, 0.55, unit(gush)), (0.03, 0.8, run), *[(at, level, unit(drop)) for at, level, drop in drops]), 0.004, 0.5)


def drip():
    """Ein Tropfen fällt in die Pfütze."""
    for number, at in [(418010, 0.29), (418010, 1.23), (418010, 2.15), (418009, 0.72), (418009, 1.4), (418009, 2.35)]:
        yield hit(number, at, 0.2, rng.uniform(0.9, 1.15), 350, 9000)


def fizz():
    """Sprudel: Druck entweicht, dann perlt es fein aus."""
    for i, k in enumerate([1.0, 1.12, 0.9]):
        t = np.arange(int(3.0 * SR)) / SR
        gas = band(noise(3.0), 2600 * k, 14000) * (0.9 * np.exp(-t * 7) + 0.12 * np.exp(-t * 1.1)) * np.minimum(t / 0.01, 1)
        pearls = np.where(rng.random(len(t)) < 0.004 * np.exp(-t * 0.8), rng.uniform(-1, 1, len(t)), 0)
        yield mix(3.0, (0, 0.7, unit(gas)), (0, 0.35, unit(band(pearls, 2500, 13000))))


def step_spill():
    """Schritt durch eine Pfütze in der Halle."""
    for at in PUDDLE:
        k = rng.uniform(0.95, 1.08)
        yield mix(0.42, (0.0, 0.8, hit(249911, at, 0.34, k, 150)), (0.0, 0.35, hit(335760, 0.14, 0.2, k, 80, 6000)))


def wheel_spill():
    """Eine Rolle fährt durch die Pfütze."""
    for i, k in enumerate([1.0, 0.9, 1.1, 0.96]):
        t = np.linspace(0, 1, int(0.7 * SR))
        hiss = unit(band(clip(396488, 1.5 + 2 * i, 0.7), 900, 9000)) * np.sin(np.pi * t**0.6)**2
        yield mix(0.8, (0.0, 0.8, hiss), (0.08, 0.35, hit(249911, PUDDLE[i], 0.3, 0.85 * k, 200)))


def sweep():
    """Ein Besenstrich schiebt Scherben vor sich her."""
    for i, (number, at, length) in enumerate([(409608, 0.05, 0.5), (409608, 0.7, 0.55), (409608, 0.05, 0.5), (409608, 0.7, 0.55), (409608, 0.05, 0.5)]):
        brush = fade(speed(band(clip(number, at, length), 500, 9000), rng.uniform(0.72, 0.95)), 0.05, 0.15)
        yield mix(0.95, (0.0, 0.8, unit(brush)), (0.08, 0.45, shard_rain(0.8, 9)))


def bin_throw():
    """Ein Teil fliegt in die große Mülltonne."""
    for i, k in enumerate([1.0, 0.92, 1.07, 0.97]):
        yield mix(0.8, (0.0, 0.9, hit(427390, 0.19, 0.45, 0.85 * k, 50)), (0.0, 0.35, hit(*CARTON[i], 0.28, 0.9 * k)), (0.13, 0.35, hit(427390, 0.32, 0.3, k, 60)))


def bin_glass():
    """Eine Schaufel Scherben in die Tonne."""
    for i, k in enumerate([1.0, 0.93, 1.06]):
        yield mix(1.3, (0.0, 0.6, shard_rain(1.0, 26)), (0.0, 0.6, hit(427390, 0.19, 0.4, 0.9 * k, 60)), (0.07, 0.5, hit(*SHARDS[3 + i], 0.4, 0.9 * k, 200)))


# ---- Alte Aufsitz-Scheuersaugmaschine ----

def scrub_key():
    """Zündschlüssel: rein, drehen, das Schütz zieht an."""
    for i, k in enumerate([1.0, 1.07]):
        yield mix(0.9, (0.0, 0.3, hit(433669, 0.42, 0.14, k, 700)), (0.24, 0.5, hit(386402, 0.0, 0.07, 1.4 * k, 500)), (0.4, 0.9, hit(386402, 0.0, 0.1, 0.8 * k, 120)),
                  (0.4, 0.5, modes(0.3, [[96 * k, 1, 18], [192 * k, 0.5, 24]])))


def squeegee():
    """Die Sauglippe klappt auf den Boden: Hebel, Gummi, Nachfedern."""
    for i, k in enumerate([1.0, 0.94, 1.06]):
        yield mix(0.7, (0.0, 0.5, hit(340494, 0.0, 0.15, 1.1 * k, 200, 8000)), (0.14, 0.9, hit(*KNOCKS[i], 0.2, 0.7 * k, 60, 2500)), (0.17, 0.3, hit(249911, PUDDLE[i], 0.25, 0.9 * k, 300, 5000)),
                  (0.31, 0.3, hit(*KNOCKS[i + 1], 0.15, 0.8 * k, 80, 2000)))


def vacuum(at, length):
    """Echter Staubsauger, etwas tiefer als aufgenommen: ein großes Gerät. Der eine Pfeifton trägt sonst alles andere."""
    x = speed(clip(146200, at, length), 0.92)
    return x - 0.6 * band(x, 440, 600)


def rush(length):
    """Luftrauschen eines zweiten echten Saugers, das breite Zischen über dem Motorton."""
    x = band(grains(length, [clip(386774, 1.7, 3.6)], 1.2, (0.94, 0.96)), 700, 11000)
    # Aus dem Gehäuse kommen die Höhen leicht gedämpft.
    return x - 0.35 * band(x, 4500, 11000)


def scrub_stop():
    """Der Sauger läuft aus: dieselbe Aufnahme wie die Schleife, zweimal abgeschaltet."""
    for at in (11.55, 23.1):
        x = vacuum(at, 2.6)
        air = rush(len(x) / SR + 0.1)[:len(x)]
        yield fade(x / rms(x[:SR // 4]) + AIR * air / rms(air) * np.exp(-np.arange(len(x)) / SR * 2.2), 0.03, 0.8)


# So laut ist das Luftrauschen gegen den Motor.
AIR = 0.9


def tank_drain():
    """Schmutzwasser läuft aus dem Schlauch in den Abfluss, nur ab und zu ein Gluckser."""
    flow = band(grains(6.0, [clip(202529, 1.0, 14.0)], 0.8), 350, 6500)
    pipe = band(grains(6.0, [clip(417992, 0.5, 2.0)], 0.6), 250, 2500)
    glug = band(grains(6.0, [clip(411761, 8.0, 4.0)], 0.9), 150, 1800) * np.maximum(wander(6 * SR, 5, 1.2) - 0.8, 0)
    return flow / rms(flow) + 0.5 * pipe / rms(pipe) + 0.25 * glug / rms(glug)


def thump(k, soft=1.0):
    """Gewicht setzt sich, ohne zu klingen."""
    return modes(0.2, [[74 * k, 0.9, 26], [121 * k, 0.6, 34], [205 * k, 0.3, 50 * soft]], 0.08)


def put_carton():
    for i in range(5):
        k = rng.uniform(0.92, 1.08)
        yield mix(0.4, (0.0, 0.5, hit(*CARTON[i], 0.2, 1.1 * k, 120)), (rng.uniform(0.03, 0.05), 0.9, hit(*CARTON[i + 1], 0.28, 0.8 * k, 70, 6000)), (0.04, 0.35, thump(k)))


def put_shrink():
    """Sechserpack in Folie: PET gibt nach, die Folie knistert."""
    for i in range(3):
        k = [1.0, 0.86, 1.16][i]
        crackle = fade(unit(band(clip(388572, 0.4 + 0.9 * i, 0.3), 1200, 13000)), 0.01, 0.2)
        yield mix(0.45, (0.0, 0.35, crackle), (0.02, 0.7, thump(1.2 * k)), (0.02, 0.6, plastic(0.75 * k)), (0.05, 0.4, hit(13842, 1.05, 0.2, k, 300)))


def put_box():
    """Getränkekasten: harter Kunststoff rastet ein, die Flaschen klirren."""
    for i in range(5):
        k = rng.uniform(0.94, 1.06)
        yield mix(0.55, (0.0, 0.7, hit(426266, DRAWER[i], 0.16, 0.8 * k, 110)), (0.0, 0.6, plastic(0.8 * k)), (0.0, 0.4, thump(k)),
                  (0.02, 0.22, hit(416288, 0.25, 0.14, 0.9 * k, 900)), (rng.uniform(0.05, 0.09), 0.16, hit(416288, 0.41, 0.14, 1.05 * k, 900)))


def put_sack():
    """Sack Mehl oder Reis: dumpf, der Inhalt rutscht nach."""
    for i in range(3):
        k = [1.0, 0.82, 1.2][i]
        t = np.arange(int(0.35 * SR)) / SR
        slide = unit(band(noise(0.35) * wander(len(t), 30, 0.7), 1500, 8000)) * np.minimum(t / 0.03, 1) * np.exp(-t * 14)
        yield mix(0.5, (0.0, 0.9, thump(0.85 * k, 0.7)), (0.0, 0.45, hit(409608, 0.05, 0.2, 0.7 * k, 150, 3500)), (0.02, 0.3, slide), (0.01, 0.12, hit(388650, 0.02, 0.2, 0.8 * k, 1500)))


def put_cans():
    """Tray mit Dosen: viele kleine Blechböden."""
    for i in range(5):
        k = rng.uniform(0.95, 1.08)
        layers = [(0.0, 0.5, thump(1.1 * k)), (0.0, 0.4, hit(*CARTON[i], 0.2, k, 150))]
        for start in np.sort(rng.uniform(0.0, 0.05, 4)):
            j = k * rng.uniform(0.9, 1.12)
            layers.append((start, 0.3, modes(0.14, [[1180 * j, 0.6, 55], [1930 * j, 0.5, 65], [3260 * j, 0.3, 80], [5100 * j, 0.15, 95]], 0.03)))
        yield mix(0.4, *layers, (0.03, 0.2, hit(398981, 0.02, 0.07, 1.2 * k, 800)))


def put_rolls():
    """Küchenrollen oder Toilettenpapier: weich, fast nur Luft und Folie."""
    for i in range(5):
        k = rng.uniform(0.92, 1.1)
        puff = unit(band(noise(0.18), 120, 900)) * np.exp(-np.arange(int(0.18 * SR)) / SR * 28)
        yield mix(0.38, (0.0, 0.8, fade(puff, 0.012, 0.05)), (0.0, 0.3, thump(1.3 * k)), (0.01, 0.16, fade(unit(band(clip(388572, 1.0 + 0.8 * i, 0.25), 1500, 11000)), 0.02, 0.18)))


def layer_full():
    """Die Lage ist voll und eben: alles rückt zusammen, zweimal mit der flachen Hand darauf."""
    for i in range(3):
        k = rng.uniform(0.96, 1.05)
        yield mix(0.8, (0.0, 0.5, hit(*CARTON[i], 0.3, 0.7 * k, 70, 3500)), (0.05, 0.5, thump(0.9 * k)), (0.27, 0.8, hit(*CARTON[i + 2], 0.18, 1.25 * k, 130, 7000)),
                  (0.27, 0.4, thump(1.5 * k)), (0.44, 0.65, hit(*CARTON[i + 1], 0.18, 1.3 * k, 130, 7000)), (0.44, 0.35, thump(1.6 * k)))


def wobble():
    """Der Stapel wankt: es knarrt und ruckt, noch fällt nichts."""
    for i in range(4):
        k = rng.uniform(0.92, 1.1)
        t = np.arange(int(1.1 * SR)) / SR
        stick = np.zeros(len(t))
        for at in np.cumsum(rng.uniform(0.035, 0.09, 14)):
            if at < 1.0:
                j = int(at * SR)
                tick = modes(0.05, [[310 * k, 1, 90], [560 * k, 0.7, 110], [1240 * k, 0.4, 150]], 0.12) * rng.uniform(0.3, 1)
                stick[j:j + len(tick)] += tick[:len(stick) - j]
        rub = unit(band(clip(13842, 0.1 + 0.3 * i, 1.1), 250, 3000)) * np.sin(np.pi * t / 1.1)
        yield mix(1.2, (0.0, 0.7, unit(stick)), (0.0, 0.35, rub), (0.15, 0.4, hit(*CARTON[i], 0.25, 0.7 * k, 90, 2500)), (0.7, 0.35, hit(*CARTON[i + 1], 0.25, 0.65 * k, 90, 2500)))


# ---- Schleifen der Scheuersaugmaschine ----

def scrub_motor():
    """Alter Fahrmotor, fast nur Getriebe und Rollen; er steht hinter dem Sauger zurück."""
    real = band(grains(6.0, [clip(329611, 2.65, 2.7)], 0.5, (0.8, 0.82), 0.9), 90, 2600)
    howl = tones(6.0, 148, [[1, 0.7], [2, 0.5], [3, 0.2]], 0.006)
    x = real / rms(real) + 0.35 * howl / rms(howl)
    return x * (1 + 0.1 * np.sin(np.arange(len(x)) / len(x) * 2 * np.pi * 24))


def scrub_brush():
    """Zwei Bürstenteller drehen auf nassem Beton."""
    n = int(6.0 * SR)
    turn = np.arange(n) / n * 2 * np.pi
    rub = band(grains(6.0, [clip(409608, 0.05, 0.5), clip(409608, 0.7, 0.55)], 0.3, (0.8, 1.1)), 250, 7500)
    wet = band(grains(6.0, [clip(396489, 1.0, 13.0)], 0.4), 900, 7000)
    x = rub / rms(rub) * (1 + 0.45 * np.sin(turn * 6 * 3.5)) + 0.45 * wet / rms(wet) * (1 + 0.35 * np.sin(turn * 6 * 3 + 2))
    return x


def scrub_vac():
    """Sauger: Motor zehn Sekunden am Stück aus einer echten Aufnahme, darüber die Luft."""
    x = vacuum(1.5, 10.2)
    x = circle(x, len(x) / SR - 0.9, 0.8)
    air = rush(len(x) / SR + 1e-6)
    return x / rms(x) + AIR * np.resize(air, len(x)) / rms(air)


def scrub_vac_wet():
    """Die Lippe zieht Wasser: derselbe Sauger unter Last, im Rohr reißt die Luft ab und spritzt."""
    x = scrub_vac()
    n = len(x)
    torn = np.maximum(wander(n, int(n / SR * 13), 0.9), 0)
    spray = band(noise(n / SR + 0.1)[:n], 500, 5500) * torn**2
    slurp = band(np.concatenate([x[SR:], x[:SR]]), 250, 1600) * np.maximum(wander(n, int(n / SR * 9), 0.9), 0)
    y = x / rms(x) + 0.5 * spray / rms(spray) + 0.6 * slurp / rms(slurp)
    # Die Naht an eine Stelle ohne Spritzer legen.
    calm = int(np.argmin(np.convolve(torn[SR:-SR], np.ones(SR // 5), "valid"))) + SR + SR // 10
    return np.concatenate([y[calm:], y[:calm]])


# ---- Runde 4: Tagesablauf, Besprechung, Büro, Heimfahrt, gerufene Ameise ----

VOWELS = {"m": [(260, 1.0), (1100, 0.05), (2200, 0.02)], "a": [(700, 1.0), (1150, 0.5), (2500, 0.12)], "o": [(430, 1.0), (820, 0.45), (2400, 0.08)],
          "e": [(400, 1.0), (1900, 0.3), (2550, 0.15)]}


def voice(pitch, length, first, last):
    """Künstlicher Laut aus Stimmbandimpulsen und Resonanzen: „mhm“, „jo“. Gehört niemandem und sagt nichts."""
    n = int(length * SR)
    t = np.linspace(0, 1, n)
    hertz = pitch * np.interp(t, *zip(*[(0, 1.0), (0.35, 0.9), (0.55, 0.88), (0.8, 1.12), (1, 1.02)])) * (1 + 0.012 * np.interp(t, np.linspace(0, 1, 12), rng.uniform(-1, 1, 12)))
    cycle = np.cumsum(hertz) / SR
    source = np.zeros(n)
    for k in range(1, int(3800 / pitch)):
        source += np.sin(2 * np.pi * k * cycle + rng.uniform(0, 0.4)) / k**1.25
    source += 0.04 * rng.standard_normal(n)
    parts = []
    for name in (first, last):
        f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1)
        gain = sum(level / (1 + ((f - at) / (60 + at * 0.09))**2) for at, level in VOWELS[name])
        parts.append(np.fft.irfft(np.fft.rfft(source) * gain, n))
    blend = 1 / (1 + np.exp(-(t - 0.45) * 22))
    dip = 1 - 0.75 * np.exp(-((t - 0.45) / 0.06)**2)
    return unit(fade((parts[0] * (1 - blend) + parts[1] * blend) * dip, 0.04, 0.12))


def agree():
    """Das Team stimmt zu: mehrere brummen durcheinander."""
    for people in (3, 5, 4, 6):
        layers = []
        for i in range(people):
            low = rng.random() < 0.6
            pitch = rng.uniform(95, 135) if low else rng.uniform(170, 230)
            layers.append((rng.uniform(0, 0.4), rng.uniform(0.4, 0.9), band(voice(pitch, rng.uniform(0.32, 0.6), "m", rng.choice(["m", "m", "a", "o"])), 90, rng.uniform(1800, 3800))))
        yield mix(1.1, *layers)


def meeting():
    """Kleine Runde vor der Besprechung: Gemurmel aus Schnipseln, zu kurz und zu dumpf für Worte."""
    people = [clip(260123), speed(clip(260122), 0.94)]
    x = band(grains(14.0, people, 0.42, (0.9, 1.1), 0.35), 130, 1500) + 0.5 * band(grains(14.0, people, 0.3, (0.96, 1.18), 0.2), 200, 1900)
    x = x / rms(x) * wander(len(x), 11, 0.45)
    for at in (3.1, 8.4, 11.9):
        foot = hit(STEPS[int(at) % len(STEPS)], 0.0, 0.2, 0.9, 90, 3500) * 1.1
        x[(int(at * SR) + np.arange(len(foot))) % len(x)] += foot
    return x


def typing():
    """Ein paar Anschläge auf der Tastatur, am Ende die große Taste."""
    for i, begin in enumerate([0.0, 0.9, 1.7]):
        keys = band(clip(423648, [0.03, 0.55, 1.1][i], [1.35, 0.95, 1.3][i]), 180, 9000)
        end = len(keys) / SR
        yield mix(end + 0.5, (0.0, 0.8, unit(fade(speed(keys, [1.0, 0.94, 1.06][i]), 0.01, 0.05))), (end + 0.12, 0.6, hit(389512, 0.39, 0.2, 1.05, 150, 9000)))


def chair():
    """Bürostuhl: Rollen, Polster gibt nach, die Feder knarrt."""
    for i, (number, at, length) in enumerate([(371023, 0.62, 0.65), (400385, 3.3, 0.7), (264154, 0.04, 0.42)]):
        yield mix(1.0, (0.0, 0.4, hit(105055, 0.41, 0.15, 0.7, 80, 2500)), (0.06, 0.45, unit(fade(band(noise(0.35), 150, 1200), 0.05, 0.25))), (0.16, 0.6, unit(fade(band(clip(number, at, length), 200, 6000), 0.02, 0.2))))


def lights_on():
    """Hallenleuchten gehen Reihe für Reihe an: Schütz, dann brummen und klicken die Röhren."""
    for rows in (4, 5):
        layers = []
        for i in range(rows):
            start = 0.42 * i + rng.uniform(0, 0.05)
            layers.append((start, 0.9 * 0.85**i, hit(386402, 0.0, 0.1, 0.62, 80, 3500 - 450 * i)))
            for _ in range(3):
                layers.append((start + rng.uniform(0.1, 0.4), 0.12, modes(0.05, [[2900, 0.6, 130], [4300, 0.4, 150]])))
        hum = fade(tones(2.6, 100, [(1, 0.6), (2, 0.5), (3, 0.3), (5, 0.15)], 0.0), 0.8, 0.9)
        yield mix(2.8, (0.1, 0.12, unit(hum)), *layers)


def shift_bell():
    """Pausenklingel an der Hallenwand, elektrisch und kurz."""
    for i, k in enumerate([1.0, 0.93]):
        strokes = [(0.055 * j, 0.7 + 0.2 * (j % 2), modes(0.5, [[1240 * k, 0.8, 9], [2570 * k, 0.6, 12], [3890 * k, 0.4, 16], [5480 * k, 0.2, 24]], 0.001)) for j in range(20)]
        yield fade(mix(1.8, *strokes), 0.002, 0.5)


def bustle():
    """Betrieb im Hintergrund: Rollen, Stimmen und Paletten irgendwo zwischen den Regalen, alles dumpf."""
    length = 24.0
    n = int(length * SR)
    rolls = band(grains(length, [clip(105053)], 0.8), 70, 700)
    people = band(grains(length, [clip(260123), clip(260122)], 0.5, (0.9, 1.05), 0.4), 150, 900)
    x = rolls / rms(rolls) * wander(n, 9, 0.7) + 0.5 * people / rms(people) * wander(n, 7, 0.8)
    pieces = [band(p, 60, 1100) for p in list(crate_put()) + list(pallet_down())]
    for at in np.arange(1.0, length, 1.9) + rng.uniform(-0.7, 0.7, len(np.arange(1.0, length, 1.9))):
        thud = fade(unit(pieces[rng.integers(len(pieces))]), 0.01, 0.12) * rng.uniform(0.8, 2.2)
        x[(int(at * SR) + np.arange(len(thud))) % n] += thud
    return x


def car_inside():
    """Heimfahrt im Auto: Motor, Reifen und Wind, durch Blech und Dämmung."""
    ride = band(grains(12.0, [clip(404975, 8.0, 15.0)], 2.0, (0.99, 1.01), 0.5), 45, 1400)
    tyres = band(noise(len(ride) / SR + 0.1)[:len(ride)], 120, 700) * wander(len(ride), 17, 0.25)
    return ride / rms(ride) + 0.35 * tyres / rms(tyres)


def rain_car():
    """Regen auf dem Autodach, von innen."""
    x = band(circle(clip(420469, 5.0, 14.0), 12.0, 0.8), 90, 6000)
    drops = np.zeros(len(x))
    for at in rng.integers(0, len(x), 260):
        drop = modes(0.05, [[rng.uniform(260, 620), 0.8, 90], [rng.uniform(900, 1700), 0.4, 140]], 0.05) * rng.uniform(0.1, 1)**2
        drops[(at + np.arange(len(drop))) % len(x)] += drop
    return x / rms(x) + 0.5 * drops / rms(drops)


def wipers():
    """Scheibenwischer: hin, her, Pause."""
    n = int(6.0 * SR)
    x = np.zeros(n)
    for i in range(5):
        for start, factor, level in [(0.0, 1.0, 1.0), (0.52, 0.93, 0.8)]:
            t = np.linspace(0, 1, int(0.42 * SR))
            rub = band(rng.standard_normal(len(t)), 250, 1500) * np.sin(np.pi * t)**1.5
            stroke = mix(0.55, (0.0, 0.55 * level, unit(rub)), (0.38, 0.6 * level, hit(349188, 0.52, 0.12, factor, 70, 2200)))
            x[(int((1.2 * i + start + 0.06) * SR) + np.arange(len(stroke))) % n] += stroke
    return x


def blinker():
    """Blinker im Armaturenbrett: Relais an, Relais aus."""
    n = int(2.8 * SR)
    x = np.zeros(n)
    for i in range(8):
        tick = hit(414763, 0.145, 0.08, 1.25 if i % 2 else 1.0, 300, 7000) * (0.75 if i % 2 else 1.0)
        x[(int(0.35 * i * SR) + np.arange(len(tick))) % n] += tick
    return x


def jack_answer():
    """Die gerufene Ameise bestätigt: zwei kurze, freundliche Töne."""
    for low, high in [(1320, 1760), (1245, 1865)]:
        yield mix(0.32, (0.0, 0.7, pip(low, 0.08)), (0.13, 0.8, pip(high, 0.11)))


def jack_stop():
    """Sie ist da: die Bremse fällt ein, ein einzelner tiefer Ton."""
    for i, tone in enumerate([1320, 1245]):
        yield mix(0.45, (0.0, 0.6, list(brake())[i]), (0.12, 0.45, pip(tone, 0.16)))


def jack_drive():
    """Fahrton ohne Fahrer: ruhig und langsam, der Motor surrt nur, die Rollen laufen leise mit."""
    x = band(grains(6.0, [clip(329611, 2.65, 2.7)], 0.6, (0.6, 0.62), 0.9), 90, 2200)
    x -= 0.8 * band(x, 330, 540, 0.05)
    tone = tones(6.0, 74, [(1, 0.5), (2, 0.5), (4, 0.2), (5.4, 0.18)], 0.001)
    rolls = band(grains(6.0, [clip(105053)], 0.6), 90, 800)
    return 0.6 * x / rms(x) + 0.5 * tone / rms(tone) + 0.45 * rolls / rms(rolls)


# ---- Runde 6: Packungen fallen, prallen auf und rutschen ----

# Echte Kartons, die auf den Boden fallen; Weinflaschen, die aneinanderstoßen; Dosen, die in eine Kiste fliegen; ein Plastiksack.
FALLS = [(215473, 0.98), (215473, 4.67), (215472, 2.44), (215472, 6.83)]
CLINKS = [(253337, 0.94), (253337, 1.87), (253337, 2.88), (253337, 5.3), (253337, 6.0), (253337, 9.77), (419471, 1.26), (419471, 5.17)]
TINS = [(141680, 1.96), (141680, 3.76), (141680, 6.42), (141680, 9.65)]
BAGS = [(178846, 2.03), (178846, 6.12), (178846, 8.16)]


def clinks(count, spread, loud, k):
    """Flaschen und Gläser stoßen im Karton aneinander, ohne zu brechen."""
    picks = rng.permutation(len(CLINKS))
    return [(0.012 + spread * rng.random()**1.6, loud * rng.uniform(0.5, 1), hit(*CLINKS[picks[i % len(CLINKS)]], 0.22, k * rng.uniform(0.92, 1.1), 700, 9000)) for i in range(count)]


def drop_carton():
    """Voller Karton knallt auf den Boden."""
    for i, k in enumerate([1.0, 0.92, 1.06, 0.97]):
        yield mix(0.6, (0.0, 0.9, hit(*FALLS[i], 0.5, 0.9 * k, 50)), (0.0, 0.55, thump(0.8 * k)), (0.02, 0.3, hit(*CARTON[i], 0.25, 0.8 * k, 200)))


def put_empty():
    """Leerer Karton: hohl und leicht, fast nur Pappe."""
    for i, at in enumerate([0.27, 0.83, 1.27]):
        k = [1.0, 1.1, 0.93][i]
        yield mix(0.35, (0.0, 0.6, hit(364734, at, 0.2, 1.1 * k, 220, 8000)), (0.0, 0.5, hit(*CARTON[i + 3], 0.2, 1.35 * k, 260)), (0.0, 0.25, modes(0.12, [[210 * k, 0.7, 45], [390 * k, 0.4, 55]], 0.05)))


def put_glass():
    """Karton mit Flaschen oder Gläsern, abgesetzt: Pappe, dazu ein, zwei leise Klirrer."""
    for i in range(4):
        k = [1.0, 0.9, 1.08, 0.95][i]
        yield mix(0.45, (0.0, 0.7, hit(*CARTON[i], 0.24, 0.85 * k, 80, 7000)), (0.0, 0.4, thump(0.95 * k)), *clinks(2, 0.06, 0.22, k))


def drop_glass():
    """Dasselbe hart: es klirrt durcheinander, aber nichts bricht."""
    for i in range(4):
        k = [1.0, 0.92, 1.07, 0.96][i]
        yield mix(0.7, (0.0, 0.8, hit(*FALLS[(i + 1) % 4], 0.45, 0.95 * k, 60, 8000)), (0.0, 0.5, thump(0.85 * k)), *clinks(7, 0.2, 0.5, k))


def drop_box():
    """Getränkekasten fällt: Kunststoff schlägt auf, kippelt nach, die Flaschen scheppern."""
    for i in range(3):
        k = [1.0, 0.9, 1.1][i]
        body = mix(0.3, (0.0, 0.8, hit(426266, DRAWER[i], 0.22, 0.6 * k, 80)), (0.0, 0.8, plastic(0.65 * k)), (0.0, 0.6, thump(0.75 * k)))
        yield mix(0.8, (0.0, 0.9, body), (rng.uniform(0.13, 0.18), 0.4, speed(body, 1.15)), *clinks(8, 0.3, 0.45, 0.95 * k))


def drop_crate():
    """Leere oder volle Klappkiste aus Kunststoff schlägt auf und springt einmal nach."""
    for i in range(4):
        k = [1.0, 0.9, 1.1, 0.95][i]
        body = mix(0.3, (0.0, 0.9, hit(426266, DRAWER[i + 1], 0.24, 0.72 * k, 90)), (0.0, 0.8, plastic(0.8 * k)), (0.0, 0.45, thump(0.85 * k)))
        yield mix(0.65, (0.0, 0.9, body), (rng.uniform(0.11, 0.17), 0.35, speed(body, 1.2)), (rng.uniform(0.22, 0.28), 0.12, speed(body, 1.35)))


def drop_shrink():
    """Sechserpack Plastikflaschen prallt auf: dumpf, die Flaschen beulen, die Folie knistert."""
    for i in range(3):
        k = [1.0, 0.88, 1.12][i]
        crackle = fade(unit(band(clip(388572, 2.4 + 0.9 * i, 0.4), 1200, 12000)), 0.004, 0.3)
        dents = [(0.01 + 0.05 * j + rng.uniform(0, 0.03), 0.4 * 0.7**j, plastic(rng.uniform(0.9, 1.3) * k)) for j in range(4)]
        yield mix(0.6, (0.0, 0.9, thump(0.9 * k)), (0.0, 0.5, hit(*CARTON[i], 0.2, 0.7 * k, 60, 2500)), (0.01, 0.35, crackle), *dents)


def drop_cans():
    """Tray mit Dosen knallt hin: Blech gegen Blech."""
    for i in range(4):
        k = [1.0, 0.93, 1.07, 0.97][i]
        yield mix(0.65, (0.0, 0.8, hit(*TINS[i], 0.4, 0.9 * k, 90, 11000)), (0.0, 0.5, thump(0.9 * k)), (0.0, 0.45, hit(*FALLS[i], 0.3, k, 60, 5000)))


def drop_sack():
    """Schwerer Sack klatscht auf: dumpf und breit, der Inhalt rutscht nach."""
    for i in range(3):
        k = [1.0, 0.86, 1.13][i]
        t = np.arange(int(0.5 * SR)) / SR
        settle = unit(band(noise(0.5) * wander(len(t), 45, 0.8), 900, 6000)) * np.minimum(t / 0.04, 1) * np.exp(-t * 9)
        yield mix(0.65, (0.0, 0.5, thump(0.85 * k, 0.8)), (0.0, 0.8, hit(*BAGS[i], 0.3, 0.7 * k, 60, 3500)), (0.02, 0.28, settle))


def put_pouch():
    """Beutel oder Folienpack: weich, es knistert kurz."""
    for i, at in enumerate([1.2, 3.1, 4.6]):
        k = [1.0, 1.1, 0.92][i]
        yield mix(0.35, (0.0, 0.7, fade(unit(band(clip(400927, at, 0.25), 700, 12000)), 0.006, 0.18)), (0.0, 0.45, thump(1.4 * k)), (0.0, 0.2, hit(388650, 0.02, 0.15, k, 400, 6000)))


def drop_pouch():
    """Folienpack klatscht auf den Boden."""
    for i, at in enumerate([3.6, 5.2, 6.3]):
        k = [1.0, 0.9, 1.1][i]
        yield mix(0.5, (0.0, 0.8, fade(unit(band(clip(400927, at, 0.4), 500, 12000)), 0.002, 0.3)), (0.0, 0.7, thump(1.05 * k)), (0.0, 0.5, hit(*BAGS[i], 0.25, 1.1 * k, 150, 6000)))


def scrape(k, low, high, rough, steps):
    """Reiben auf Beton: Rauschen, das ruckelt. Anfang und Ende weich, damit sich mehrere aneinanderreihen lassen."""
    x = band(noise(0.55) * np.maximum(wander(int(0.55 * SR), steps, rough), 0.05), low * k, high * k)
    return fade(unit(x), 0.09, 0.2)


def slide_carton():
    """Karton rutscht über den Boden."""
    for i, k in enumerate([1.0, 0.85, 1.15]):
        yield mix(0.55, (0.0, 0.8, scrape(k, 350, 3800, 0.7, 34)), (0.0, 0.3, fade(unit(band(clip(364734, 0.4 + 0.4 * i, 0.5), 250, 5000)), 0.09, 0.2)))


def slide_crate():
    """Kunststoff schabt über Beton, rauer und mit Körper."""
    for i, k in enumerate([1.0, 0.88, 1.12]):
        yield mix(0.55, (0.0, 0.7, scrape(k, 600, 6000, 0.95, 60)), (0.0, 0.5, fade(unit(band(speed(clip(188204, 4.0 + 2 * i, 0.6), 1.2 * k), 300, 3000)), 0.09, 0.2)))


def slide_foil():
    """Folie oder Beutel wischt über den Boden."""
    for i, k in enumerate([1.0, 0.87, 1.14]):
        yield mix(0.55, (0.0, 0.5, scrape(k, 900, 7000, 0.4, 24)), (0.0, 0.6, fade(unit(band(clip(388572, 3.0 + i, 0.5), 1200, 11000)), 0.09, 0.2)))


# ---- Runde 7: der BT, ein Quersitz-Niederhubwagen von gut zwei Tonnen ----

STEEL = [0.11, 0.48, 0.83, 1.17]


def calm(x):
    """Dreht die Schleife so, dass die Naht an der ruhigsten Stelle liegt."""
    quiet = int(np.argmin(np.convolve(np.concatenate([x, x[:2400]])**2, np.ones(2400), "valid")[:len(x)])) + 1200
    return np.concatenate([x[quiet:], x[:quiet]])


def bt_motor():
    """Fahrmotor des BT unter Last: ein echtes Elektroauto, darüber das Knurren eines anfahrenden Zugs."""
    x = grains(9.0, [band(clip(133751, 1.2, 3.2), 45, 5000)], 0.7, (0.98, 1.02), 0.9)
    train = grains(9.0, [band(clip(364866, 1.2, 3.4), 150, 6000)], 0.55, (0.72, 0.76), 0.8)
    return x / rms(x) + 0.9 * train / rms(train) + 0.1 * noise_loop(9.0, 600, 4000)


def bt_roll():
    """Zwei Tonnen auf Vulkollan: dasselbe Rollen wie bei der Ameise, tiefer, darunter das Grollen einer Straßenbahn."""
    wheels = grains(9.0, [speed(band(clip(105053, 0.4, 1.9), 60, 9000), 0.62), speed(band(clip(105059, 0.05, 1.45), 60, 9000), 0.62)], 0.4, (0.9, 1.05))
    tram = grains(9.0, [band(clip(398683, 7.0, 6.0), 50, 1800)], 0.7, (0.75, 0.85))
    return (wheels / rms(wheels) + 0.9 * tram / rms(tram)) * wander(9 * SR, 34, 0.16)


def bt_pump():
    """Hydraulikpumpe des BT: große Pumpe, die gegen den Druck arbeitet."""
    x = grains(6.0, [band(clip(340686, 4.2, 1.3), 80, 6000), band(clip(340686, 8.8, 1.4), 80, 6000)], 0.5, (0.96, 1.02), 0.9)
    small = grains(6.0, [speed(band(clip(327900, 1.3, 6.2), 110, 8000), 0.7)], 0.5, (0.98, 1.02), 0.9)
    return x / rms(x) + 0.8 * small / rms(small)


def steel(i, k, length=0.4):
    """Lange Stahlgabel schlägt an."""
    return fade(mix(length, (0, 0.7, hit(340494, STEEL[i % 4], length, 0.5 * k, 80, 6500)), (0, 0.35, hit(386218, 0.02, length, 0.6 * k, 250, 6000))), 0.0, length * 0.4)


def bt_empty():
    """Leere Gabel in Fahrt: Die beiden langen Zinken klappern in ihren Lagern."""
    count = 9 * SR
    x, dense = np.zeros(count), wander(count, 13, 0.5)
    at = 0
    while at < count:
        tap = steel(rng.integers(4), rng.uniform(1.1, 1.6), 0.25) * rng.uniform(0.12, 1.0)**1.6
        x[(at + np.arange(len(tap))) % count] += tap
        at += int(rng.exponential(0.075) / dense[at] * SR) + 700
    x = x / rms(x) + 0.09 * noise_loop(9.0, 250, 2500)
    return calm(x)


def bt_heavy():
    """Beladen: Die Ladung drückt, Holz und Rahmen arbeiten, alles klingt dumpf und satt."""
    count = 9 * SR
    low = grains(9.0, [speed(band(clip(398683, 7.0, 6.0), 60, 900), 0.7)], 0.8, (0.92, 1.05))
    x, dense = np.zeros(count), wander(count, 11, 0.4)
    at = 0
    while at < count:
        tap = mix(0.3, (0, 0.8, slab(rng.uniform(0.55, 0.8))), (0, 0.4, plastic(rng.uniform(0.6, 0.9)))) * rng.uniform(0.15, 1.0)**1.5
        x[(at + np.arange(len(tap))) % count] += tap
        at += int(rng.exponential(0.11) / dense[at] * SR) + 700
    return low / rms(low) + 0.8 * x / rms(x)


def bt_joint():
    """Der BT fährt über Fuge oder Stoßkante: ein kurzer, tiefer Doppelschlag, der Rumpf wummert nach."""
    for i in range(4):
        k = [1.0, 0.92, 1.08, 0.96][i]
        wheel = hit(105055, [0.413, 0.372, 0.435][i % 3], 0.2, 0.55 * k, 50, 7000)
        yield mix(0.42, (0, 0.9, wheel), (0, 0.45, modes(0.3, [[62 * k, 0.8, 18], [104 * k, 0.6, 24], [188 * k, 0.3, 32]])), (rng.uniform(0.035, 0.05), 0.5, wheel),
                  (0.012, 0.2, hit(54850, [0.18, 1.5, 2.92, 4.36][i], 0.25, 0.55 * k, 80, 3500)))


def bt_fork():
    """Leere Gabel schlägt nach der Fuge nach."""
    for i in range(4):
        k = [1.0, 0.93, 1.08, 1.03][i]
        yield mix(0.55, (0, 0.9, steel(i, k)), (rng.uniform(0.06, 0.09), 0.5, steel(i + 1, 1.12 * k)), (rng.uniform(0.14, 0.19), 0.22, steel(i + 2, 1.25 * k)))


def bt_thud():
    """Schwere Paletten setzen nach der Fuge auf: dumpf, die Kisten rucken einmal."""
    for i in range(4):
        k = [1.0, 0.92, 1.07, 0.96][i]
        yield mix(0.5, (0, 0.8, slab(0.6 * k)), (0, 0.5, hit(*FALLS[i], 0.35, 0.75 * k, 50, 4000)), (rng.uniform(0.03, 0.06), 0.4, slab(0.72 * k)),
                  (rng.uniform(0.05, 0.08), 0.25, hit(426266, DRAWER[i], 0.15, 0.8 * k, 150)))


def bt_brake():
    """Haltebremse des BT: großer Magnet, das Getriebe setzt sich."""
    for i, k in enumerate([1.0, 0.92, 1.07]):
        yield mix(0.45, (0, 0.7, hit(386402, 0.28, 0.12, 0.6 * k, 120, 7000)), (0, 0.6, modes(0.25, [[84 * k, 0.9, 22], [171 * k, 0.5, 30]])),
                  (0.05, 0.6, steel(i, 0.8 * k, 0.3)))


def bt_on():
    """Einschalten: Schlüssel, dann zieht das große Schütz an und der Lüfter läuft hoch."""
    for k, wait in ((1.0, 0.3), (0.86, 0.42)):
        t = np.arange(int(0.9 * SR)) / SR
        fan = unit(band(clip(340686, 5.7, 0.9), 200, 3500)) * np.minimum(t / 0.5, 1) * np.minimum((0.9 - t) / 0.35, 1)
        clack = mix(0.3, (0, 0.9, hit(386402, 0.0, 0.12, 0.55 * k, 90)), (0, 0.7, modes(0.28, [[71 * k, 1, 17], [142 * k, 0.5, 24], [530 * k, 0.15, 60]])), (0.018, 0.5, hit(386402, 0.28, 0.1, 0.7 * k, 150)))
        yield mix(1.4, (0.0, 0.25, hit(433669, 0.42, 0.14, k, 700)), (wait, 0.9, clack), (wait + 0.1, 0.16, speed(fan, k)))


def bt_off():
    """Ausschalten: Das Schütz fällt ab."""
    for k in (1.0, 0.94):
        yield mix(0.45, (0, 0.8, hit(386402, 0.0, 0.12, 0.65 * k, 100)), (0, 0.5, modes(0.25, [[88 * k, 1, 22], [176 * k, 0.4, 30]])))


def bt_step():
    """Fuß auf der Trittstufe: geriffeltes Blech, der hohle Rumpf klingt mit."""
    for i in range(4):
        k = [1.0, 0.93, 1.07, 0.97][i]
        number, at = [(421134, 0.04), (421147, 0.02), (421141, 0.78)][i % 3]
        yield mix(0.5, (0.0, 0.9, hit(number, at, 0.33, 0.72 * k, 60, 7000)), (0.0, 0.35, modes(0.35, [[96 * k, 0.8, 15], [163 * k, 0.5, 20], [287 * k, 0.25, 28]], 0.05)))


def bt_seat():
    """In den Fahrersitz fallen: Polster und Federung, dann rastet die Armlehne ein."""
    for i, (number, at, length) in enumerate([(371023, 0.62, 0.65), (400385, 3.3, 0.6)]):
        puff = unit(fade(band(noise(0.4), 110, 1000), 0.03, 0.3))
        yield mix(1.0, (0.0, 0.7, puff), (0.02, 0.6, thump(0.8)), (0.1, 0.35, unit(fade(band(clip(number, at, length), 200, 6000), 0.05, 0.25))), (0.6, 0.4, hit(386402, 0.28, 0.1, 0.9, 200)))


def bt_honk():
    """Hupe des BT: zwei große Fanfaren, tiefer als die der Ameise."""
    for length in (0.6, 0.42):
        t = np.arange(int(length * SR)) / SR
        x = np.zeros(len(t))
        for hertz, level in ((277.0, 1.0), (349.0, 0.8)):
            phase = np.cumsum(hertz * (1 + 0.02 * (1 - np.exp(-t / 0.03)))) / SR * 2 * np.pi
            x += level * np.tanh(2.8 * np.sin(phase) + 1.0 * np.sin(2 * phase + 0.6))
        yield fade(band(x, 220, 4200) * np.minimum(t / 0.012, 1), 0.004, 0.09)


# ---- Zu Fuß rutschen ----

def drags():
    """Echte Sohle, die über den Boden schleift, viermal."""
    return [band(clip(221650, at, length), 110, 12000) for at, length in [(1.45, 0.7), (3.6, 0.85), (5.8, 0.9), (8.0, 1.0)]]


def slide():
    """Aus dem Sprint über den Hallenboden rutschen: Sohle und Hosenbein auf Beton."""
    sole = grains(4.0, drags(), 0.4, (0.82, 0.95), 0.8)
    cloth = noise_loop(4.0, 900, 5000) * wander(4 * SR, 26, 0.5)
    return calm(sole / rms(sole) + 0.3 * cloth / rms(cloth))


def slide_wet():
    """Dasselbe auf nassem Boden: Das Wasser zischt vor der Sohle weg und spritzt, die Reibung ist fast fort."""
    sole = grains(4.0, drags(), 0.4, (0.8, 0.9), 0.8)
    water = grains(4.0, [band(clip(249911, at, 0.3), 700, 12000) for at in PUDDLE], 0.2, (0.8, 1.15), 0.8)
    hiss = noise_loop(4.0, 1600, 9000) * wander(4 * SR, 60, 0.7)
    return 0.45 * sole / rms(sole) + 0.7 * water / rms(water) + 0.5 * hiss / rms(hiss)


def duck():
    """In die Hocke gehen: Stoff raschelt kurz, die Sohle setzt nach."""
    for i, k in enumerate([1.0, 0.9, 1.1]):
        t = np.arange(int(0.36 * SR)) / SR
        cloth = unit(band(noise(0.36) * wander(len(t), 16, 0.6), 350 * k, 4200 * k)) * np.sin(np.pi * np.minimum(t / 0.36, 1))**1.5
        yield mix(0.45, (0.0, 0.8, cloth), (0.12, 0.35, fade(unit(band(clip(221650, [1.6, 3.8, 6.0][i], 0.22), 200, 7000)), 0.04, 0.12)))


# ---- Runde 8: Paletten schieben, Gabel einfahren, Türen von Hand ----

STONE = [(390858, 0.38, 0.22), (390858, 0.8, 0.2), (390858, 1.24, 0.32)]


def pallet_scrape():
    """Leere Palette wird geschoben: neun Klötze schaben hohl über den Beton und ruckeln."""
    stone = grains(5.0, [speed(band(clip(*one), 250, 9000), 0.7) for one in STONE], 0.2, (0.8, 1.05), 0.8)
    sole = grains(5.0, drags(), 0.35, (0.6, 0.7), 0.8)
    count = 5 * SR
    knocks, at = np.zeros(count), 0
    while at < count:
        tap = boards(rng.uniform(0.9, 1.3)) * rng.uniform(0.2, 1.0)**2
        knocks[(at + np.arange(len(tap))) % count] += tap
        at += int(rng.exponential(0.07) * SR) + 900
    x = stone / rms(stone) + 0.7 * sole / rms(sole) + 0.7 * knocks / rms(knocks)
    return calm(x * wander(count, 38, 0.35))


def pallet_drag():
    """Volle Palette wird geschoben: dasselbe unter einer halben Tonne, dumpf und schwer, fast ohne Höhen."""
    slide_low = grains(5.0, [speed(band(clip(325585, 0.5, 1.5), 60, 2500), 0.6)], 0.5, (0.85, 1.0), 0.8)
    stone = grains(5.0, [speed(band(clip(*one), 200, 4000), 0.45) for one in STONE], 0.35, (0.85, 1.05), 0.8)
    x = slide_low / rms(slide_low) + 0.6 * stone / rms(stone)
    return calm(x * wander(5 * SR, 30, 0.4))


def fork_enter():
    """Gabel fährt in die Palette: Stahl gleitet unter den Brettern entlang und streift sie."""
    for i in range(3):
        k = [1.0, 0.92, 1.08][i]
        rub = fade(unit(band(speed(clip(*STONE[i]), 0.5 * k), 300, 6000)), 0.06, 0.15)
        yield mix(0.7, (0.0, 0.6, rub), (0.04, 0.35, slab(1.4 * k)), (0.04, 0.16, hit(340494, STEEL[i], 0.25, 0.9 * k, 400, 8000)), (0.3, 0.22, slab(1.6 * k)))


def fork_bump():
    """Gabelspitze oder Gabelrücken stößt an die Palette: Stahl auf Holzklotz."""
    for i in range(4):
        k = [1.0, 0.9, 1.08, 0.95][i]
        yield mix(0.55, (0.0, 0.8, slab(0.8 * k)), (0.0, 0.45, hit(340494, STEEL[i], 0.3, 0.6 * k, 120, 6000)), (0.0, 0.4, thump(0.9 * k)), (rng.uniform(0.05, 0.08), 0.25, slab(1.2 * k)))


def pallet_up_full():
    """Volle Palette hebt ab: Die Gabel nimmt das Gewicht, die Bretter knarren unter der Last."""
    for i in range(3):
        k = [1.0, 0.93, 1.06][i]
        creaky = band(clip(159645, [0.62, 3.98, 4.98][i], 0.45), 150, 3500)
        yield mix(1.0, (0.0, 0.6, slab(0.7 * k)), (0.0, 0.2, hit(340494, STEEL[i], 0.3, 0.6 * k, 150, 6000)), (0.08, 0.55, unit(speed(fade(creaky, 0.06, 0.2), 0.45 * k))),
                  (0.3, 0.2, hit(426266, DRAWER[i], 0.15, 0.8 * k, 150)))


def pallet_down_full():
    """Volle Palette setzt auf: kurz, tief, nichts klappert frei, die Kisten rücken einmal nach."""
    for i in range(4):
        k = [1.0, 0.93, 1.06, 0.97][i]
        yield mix(0.75, (0.0, 0.8, slab(0.55 * k)), (0.0, 0.7, modes(0.4, [[49 * k, 0.9, 15], [78 * k, 0.6, 19], [131 * k, 0.3, 28]])), (rng.uniform(0.02, 0.04), 0.5, slab(0.65 * k)),
                  (0.05, 0.3, hit(*FALLS[i], 0.35, 0.8 * k, 60, 4000)), (0.09, 0.16, hit(426266, DRAWER[i], 0.15, 0.85 * k, 150)))


def pallet_ram():
    """Fahrzeug rammt mit oder gegen eine Palette: Holz kracht, die Palette rutscht einen Ruck."""
    for i in range(4):
        k = [1.0, 0.92, 1.07, 0.96][i]
        rub = fade(unit(band(speed(clip(*STONE[i % 3]), 0.55 * k), 150, 4000)), 0.03, 0.2)
        yield mix(0.85, (0.0, 0.9, slab(0.6 * k)), (0.0, 0.6, hit(54850, [0.18, 1.5, 2.92, 4.36][i], 0.35, 0.65 * k, 60, 6000)), (0.02, 0.5, slab(0.85 * k)), (0.06, 0.35, rub),
                  (rng.uniform(0.08, 0.13), 0.3, slab(1.1 * k)))


def handle_wood():
    """Klinke einer Zimmertür: Drücker runter, Falle zieht zurück."""
    for at, k in ((0.3, 1.0), (0.95, 0.94), (1.42, 1.05)):
        yield mix(0.4, (0.0, 0.8, hit(398919, at, 0.2, k, 200)), (0.09, 0.5, hit(413272, 0.54, 0.1, k, 250)))


def handle_steel():
    """Klinke einer Stahltür: schwerer Drücker, großes Schloss."""
    for i, k in enumerate([1.0, 0.92, 1.06]):
        yield mix(0.45, (0.0, 0.7, hit(429130, [0.62, 0.95, 1.55][i], 0.15, 0.9 * k, 200, 9000)), (0.1, 0.7, hit(386402, 0.28, 0.1, 0.75 * k, 150)))


def handle_glass():
    """Griffstange der Glastür: Hand am Metall, der Rollenschnapper gibt nach."""
    for i, k in enumerate([1.0, 0.94, 1.07]):
        yield mix(0.35, (0.0, 0.4, hit(STEPS[i], 0.0, 0.12, 1.3 * k, 200, 5000)), (0.06, 0.6, hit(386402, 0.0, 0.08, 1.3 * k, 300)))


def swing(low, high, creak_level, k, pick):
    """Türblatt schwingt auf: Luft, dazu ein wenig Band."""
    air = fade(unit(band(noise(0.6), low, high)), 0.2, 0.35)
    band_creak = unit(fade(band(clip(429130, 3.0 + 0.6 * pick, 0.5), 300, 5000), 0.12, 0.3))
    return mix(0.65, (0.0, 0.5, air), (0.03, creak_level, band_creak))


def swing_wood():
    for i, k in enumerate([1.0, 0.93, 1.07]):
        yield mix(0.7, (0.0, 0.6, swing(200 * k, 1500 * k, 0.1, k, i)), (0.0, 0.3, hit(413272, 0.68, 0.12, 0.9 * k, 90, 2500)))


def swing_steel():
    for i, k in enumerate([1.0, 0.93, 1.07]):
        yield mix(0.7, (0.0, 0.6, swing(120 * k, 900 * k, 0.35, k, i)), (0.0, 0.35, hit(406197, 0.3, 0.2, 0.9 * k, 70, 1500)))


def swing_glass():
    for i, k in enumerate([1.0, 0.93, 1.07]):
        yield mix(0.7, (0.0, 0.6, swing(300 * k, 2600 * k, 0.05, k, i)), (0.0, 0.3, hit(360497, 4.5, 0.2, k, 200)))


def shut_wood():
    """Zimmertür fällt ins Schloss: Blatt an der Dichtung, dann schnappt die Falle."""
    for number, at, latch, k in ((413272, 0.66, 0.54, 1.0), (413274, 0.6, None, 0.95), (398919, 4.62, None, 1.0)):
        snap = hit(413272, 0.54, 0.1, k, 300)
        yield mix(0.6, (0.0, 0.9, hit(number, at, 0.42, k, 60)), (0.03, 0.35, snap))


def shut_steel():
    """Stahltür fällt zu: Das Blatt schlägt an die Zarge und dröhnt kurz, das Schloss schnappt."""
    for i, k in enumerate([1.0, 0.92, 1.07]):
        yield mix(0.8, (0.0, 0.9, hit(406197, 0.3, 0.6, k, 55, 9000, 0.4)), (0.0, 0.35, hit(429130, 6.72, 0.25, 0.9 * k, 150)), (0.04, 0.35, hit(386402, 0.28, 0.1, 0.7 * k, 200)))


def shut_glass():
    """Glastür mit Türschließer kommt an: Bürstendichtung, Metallrahmen, die Scheibe brummt kaum hörbar."""
    for i, k in enumerate([1.0, 0.94, 1.06]):
        pane = modes(0.5, [[118 * k, 0.8, 14], [203 * k, 0.5, 18], [391 * k, 0.3, 24]], 0.02)
        yield mix(0.7, (0.0, 0.8, hit(330276, 1.13, 0.45, k, 60)), (0.0, 0.25, pane), (0.03, 0.35, hit(386402, 0.0, 0.08, 1.1 * k, 300)))


def door_closer():
    """Türschließer drückt das Blatt langsam zu: Öl presst sich durchs Ventil, das Band reibt."""
    oil = noise_loop(4.0, 500, 3800) * wander(4 * SR, 9, 0.2)
    hinge = grains(4.0, [band(clip(406190, 4.7, 0.8), 250, 4000)], 0.4, (0.6, 0.75), 0.9)
    return calm(oil / rms(oil) + 0.35 * hinge / rms(hinge))


def passage():
    """Die Halle, durch einen offenen Durchgang gehört: dumpfes Rauschen, weit weg Stimmen, Rollen und ein Schlag."""
    air = noise_loop(12.0, 60, 700)
    work = grains(12.0, [band(clip(398683, 7.0, 6.0), 100, 1200), band(clip(105053, 0.4, 1.9), 150, 1500)], 1.2, (0.7, 0.9), 0.5) * wander(12 * SR, 7, 0.6)
    x = air / rms(air) + 0.35 * work / rms(work)
    for at in (2.3, 6.9, 9.6):
        knock = fade(band(slab(rng.uniform(0.7, 1.0)), 80, 1100), 0.01, 0.2)
        i = int(at * SR)
        x[i:i + len(knock)] += 0.7 * unit(knock)
    return calm(x)


# ---- Runde 9: WC und Umkleide, Rampe, Skilltree, der alte Chef ----

def tap():
    """Wasserhahn läuft ins Keramikbecken."""
    return calm(grains(6.0, [band(clip(433886, 3.0, 9.0), 180, 11000)], 0.8, (0.98, 1.05), 0.9) + 0.4 * grains(6.0, [band(clip(397252, 2.0, 5.0), 200, 6000)], 0.8, (0.98, 1.02), 0.9))


def tap_turn():
    """Hahn auf oder zu: Hebel klackt, Keramik reibt."""
    for i, k in enumerate([1.0, 0.9, 1.1]):
        rub = fade(unit(band(noise(0.12) * wander(int(0.12 * SR), 9, 0.8), 1200 * k, 6000 * k)), 0.03, 0.06)
        yield mix(0.25, (0.0, 0.25, rub), (0.09, 0.7, hit(386402, 0.0, 0.08, 1.7 * k, 500)), (0.09, 0.2, hit(340494, STEEL[i], 0.12, 1.8 * k, 600)))


def flush():
    """Spülung: Knopf, das Wasser stürzt, dann gurgelt der Rest weg."""
    for number, at, length, k in ((389447, 0.15, 3.3, 1.0), (202049, 0.02, 3.1, 0.95)):
        yield mix(3.8, (0.0, 0.3, hit(386402, 0.0, 0.08, 1.1 * k, 300)), (0.1, 0.9, fade(unit(band(speed(clip(number, at, length), k), 90, 10000)), 0.03, 1.1)))


def soap():
    """Seifenspender: Taste, Feder, ein Klecks."""
    for i, k in enumerate([1.0, 0.92, 1.08]):
        squirt = fade(unit(band(noise(0.13) * wander(int(0.13 * SR), 14, 0.9), 700 * k, 4200 * k)), 0.02, 0.07)
        yield mix(0.45, (0.0, 0.5, hit(*CARTON[i], 0.1, 1.9 * k, 400)), (0.06, 0.35, squirt), (0.24, 0.55, hit(386402, 0.28, 0.08, 1.5 * k, 400)))


def hand_dryer():
    """Händetrockner läuft."""
    return calm(grains(5.0, [band(clip(352266, 1.0, 1.9), 120, 10000), band(clip(352271, 1.5, 3.6), 120, 10000)], 0.7, (0.99, 1.01), 0.9))


def hand_dryer_stop():
    """Händetrockner läuft aus."""
    for number, at, length in ((352266, 2.75, 3.6), (352271, 5.2, 3.6)):
        yield fade(band(clip(number, at, length), 120, 10000), 0.05, 1.5)


def paper_towel():
    """Papiertuch aus dem Spender ziehen."""
    for i, (number, at, k) in enumerate([(397448, 0.3, 0.85), (390864, 1.45, 0.9), (390864, 0.45, 0.85)]):
        pull = fade(unit(band(speed(clip(number, at, 0.5), k), 300, 9000)), 0.05, 0.1)
        yield mix(0.65, (0.0, 0.8, pull), (0.42, 0.3, hit(*CARTON[i], 0.12, 1.6, 400)))


def wc_fan():
    """Kleiner Deckenlüfter im WC."""
    x = grains(6.0, [band(clip(406448, 1.0, 12.0), 110, 4500)], 1.2, (1.08, 1.12), 0.9)
    return calm(x)


def hanger():
    """Kleiderbügel: Haken klickt auf die Stange und rutscht ein Stück, Stoff streift."""
    for i, k in enumerate([1.0, 0.9, 1.12, 0.96]):
        rod = hit(386218, 0.21, 0.16, 1.5 * k, 900, 12000)
        cloth = fade(unit(band(noise(0.35) * wander(int(0.35 * SR), 12, 0.6), 400, 3500)), 0.1, 0.2)
        yield mix(0.55, (0.0, 0.6, rod), (rng.uniform(0.05, 0.08), 0.35, speed(rod, 1.12)), (0.08, 0.12, fade(unit(band(speed(clip(*STONE[i % 3]), 1.6), 1500, 9000)), 0.03, 0.08)), (0.12, 0.3, cloth))


def step_tile():
    """Sicherheitsschuh auf Fliesen: hart, hell, ein kurzer Klick der Kante."""
    for i, number in enumerate(STEPS[:6]):
        k = [1.0, 0.94, 1.06, 0.97, 1.03, 0.92][i]
        yield mix(0.3, (0.0, 0.9, fade(unit(band(clip(number, 0.0, 0.26), 110, 13000)), 0.003, 0.14)), (0.042, 0.16, modes(0.1, [[1450 * k, 0.8, 70], [2600 * k, 0.5, 90]], 0.05)),
                  (0.042, 0.3, hit(138058, [2.95, 3.48, 4.13, 4.77, 5.4, 4.92][i], 0.12, k, 700, 12000)))


def step_concrete():
    """Schritt auf der Außentreppe aus Beton: harte Ferse, Sand unter der Sohle."""
    for i, number in enumerate(STEPS[:6]):
        k = [1.0, 0.94, 1.05, 0.97, 1.03, 0.92][i]
        grit = fade(unit(band(clip(221650, [1.6, 3.8, 6.0, 8.2, 4.1, 8.6][i], 0.14), 1200, 9000)), 0.02, 0.09)
        yield mix(0.34, (0.0, 0.9, fade(unit(band(speed(clip(number, 0.0, 0.3), 0.92 * k), 80, 9000)), 0.003, 0.15)), (0.06, 0.22, grit))


def plate_hit(i, k, length):
    """Stahlplatte über dem Spalt: Schlag, tiefes Dröhnen, die Kante klappert auf der Lkw-Ladefläche."""
    boom = modes(length, [[61 * k, 0.9, 9], [97 * k, 0.7, 11], [158 * k, 0.45, 14], [274 * k, 0.25, 19], [455 * k, 0.12, 28]], 0.05)
    return [(0.0, 0.8, hit(54850, [0.18, 1.5, 2.92, 4.36][i], 0.4, 0.75 * k, 60, 6000)), (0.0, 0.5, boom), (0.05, 0.3, steel(i, 0.9 * k, 0.35)), (0.12, 0.16, steel(i + 1, 1.1 * k, 0.3))]


def dock_plate():
    """Die Ameise rollt auf die Überladebrücke oder herunter."""
    for i, k in enumerate([1.25, 1.15, 1.35, 1.2]):
        yield mix(0.7, *plate_hit(i, k, 0.5))


def dock_plate_big():
    """Der BT auf der Überladebrücke: Die ganze Platte federt durch."""
    for i, k in enumerate([0.85, 0.78, 0.92, 0.82]):
        yield mix(1.0, *plate_hit(i, k, 0.8), (0.03, 0.6, hit(54850, [1.5, 2.92, 4.36, 0.18][i], 0.4, 0.5 * k, 45, 2500)), (0.2, 0.2, steel(i + 2, 0.8 * k, 0.35)))


def ui_pick():
    """Skilltree, Auswahl: ein trockener, leiser Tipp."""
    yield mix(0.09, (0.0, 0.7, hit(*CARTON[2], 0.05, 1.7, 300, 5000)), (0.0, 0.3, modes(0.07, [[620, 0.7, 60]], 0)))


def soft_tone(hertz, length):
    """Ruhiger, warmer Ton ohne Anschlag, wie eine große Klangschale weit weg."""
    return fade(modes(length, [[hertz, 1.0, 5.5], [2 * hertz, 0.16, 9], [2.98 * hertz, 0.04, 14]], 0), 0.018, 0.25)


def ui_learn():
    """Skilltree, Kauf: Etwas rastet satt ein, darunter ein warmer Ton."""
    yield mix(0.75, (0.0, 0.6, hit(386402, 0.28, 0.1, 0.8, 150, 5000)), (0.0, 0.4, thump(1.1)), (0.03, 0.42, soft_tone(293.7, 0.7)))


def ui_branch():
    """Skilltree, ein Zweig wird frei: zwei ruhige Töne übereinander, eine Quinte."""
    yield mix(1.3, (0.0, 0.5, hit(386402, 0.28, 0.1, 0.7, 120, 4000)), (0.03, 0.45, soft_tone(220.0, 1.2)), (0.2, 0.42, soft_tone(329.6, 1.05)))


def mouth(x, low, high, level=0.4):
    """Halb geschlossener Mund: nimmt Höhen weg, hebt die Kehle an."""
    return unit(band(x, low, high) + level * band(x, 180, 420))


def matze_grumble():
    """Der alte Chef brummt missmutig, Mund zu. Echte Seufzer ohne Namen, weit heruntergezogen, damit keine bestimmte Stimme bleibt."""
    for i, (at, length, k) in enumerate([(0.4, 0.5, 0.4), (0.5, 0.42, 0.36), (0.35, 0.3, 0.41), (0.45, 0.6, 0.35)]):
        x = speed(clip(403936, at, length), k)
        rough = 1 + 0.4 * np.tanh(2 * np.sin(2 * np.pi * 26 * np.arange(len(x)) / SR)) * np.linspace(0.1, 1, len(x))
        x = mouth(x * rough, 70, [900, 700, 1100, 800][i])
        yield mix(1.5, (0.0, 0.9, fade(x, 0.06, 0.2)))


def matze_throat():
    """Räuspern, tief und kratzig."""
    for parts in ([(12.1, 0.5)], [(7.15, 0.42), (8.05, 0.3)], [(8.05, 0.3), (12.15, 0.45)]):
        layers, at = [], 0.0
        for start, length in parts:
            x = fade(unit(band(speed(clip(432377, start, length), 0.78), 90, 4200)), 0.02, 0.12)
            layers.append((at, 0.85, x))
            at += len(x) / SR + 0.06
        yield mix(1.5, *layers)


def matze_sigh():
    """Genervtes Ausatmen."""
    for number, at, length, k in ((399642, 1.35, 1.0, 0.8), (399641, 1.15, 1.0, 0.78), (398944, 0.25, 1.05, 0.82)):
        yield fade(unit(band(speed(clip(number, at, length), k), 110, 6500)), 0.06, 0.45)


def matze_keys():
    """Schwerer Schlüsselbund am Gürtel, ungeduldig geschüttelt."""
    for at, length in [(1.65, 0.7), (3.05, 0.75), (4.2, 0.65)]:
        yield mix(1.0, (0.0, 0.9, fade(unit(band(speed(clip(433669, at, length), 0.86), 350, 11000)), 0.01, 0.2)))


def matze_tap():
    """Ungeduldiges Tippen mit der Schuhspitze, 2,6 Schläge je Sekunde wie der wippende Fuß."""
    for beats in ((0.0, 0.385, 0.77), (0.0, 0.385, 0.77, 1.155), (0.0, 0.385)):
        yield mix(beats[-1] + 0.25, *[(at, rng.uniform(0.7, 0.95), hit(STEPS[(i + len(beats)) % 6], 0.0, 0.14, 1.15 * rng.uniform(0.96, 1.05), 110, 7000)) for i, at in enumerate(beats)])


# ---- Runde 11: Hand-Ameise, lange Ameise, Sprung und Landung ----

def hj_motor():
    """Hand-Ameise: kleiner Motor in einem dicken Gehäuse, weich und dunkel. Er läuft stundenlang mit, deshalb kein Pfeifton."""
    x = band(grains(8.0, [clip(329611, 2.65, 2.7)], 0.7, (0.5, 0.53), 0.95), 70, 1100)
    x -= 0.9 * band(x, 270, 440, 0.05)
    return calm(x / rms(x) + 0.55 * noise_loop(8.0, 70, 420) * wander(8 * SR, 20, 0.12))


def hj_roll():
    """Kleine Rollen aus weichem Kunststoff auf glattem Beton."""
    x = grains(9.0, [band(clip(105053, 0.4, 1.9), 60, 3400), band(clip(105059, 0.05, 1.45), 60, 3400)], 0.32, (0.82, 0.95), 0.9)
    return calm(x / rms(x) * wander(len(x), 30, 0.14) + 0.5 * noise_loop(9.0, 80, 500))


def hj_pump():
    """Kleine Hubpumpe der Hand-Ameise, gedämpft im Gehäuse."""
    x = grains(4.0, [speed(band(clip(327900, 1.3, 6.2), 110, 3600), 0.86)], 0.5, (0.98, 1.02), 0.9)
    x -= 0.55 * band(x, 950, 1900, 0.05)
    return calm(x / rms(x) + 0.3 * noise_loop(4.0, 90, 500))


def tiller_grab():
    """Deichsel fassen und herunterziehen: Hand auf dem Griff, das Gelenk gibt nach."""
    for i, k in enumerate([1.0, 0.93, 1.07]):
        rub = fade(unit(band(clip(*STONE[i]), 300, 2600)), 0.05, 0.1)
        yield mix(0.45, (0.0, 0.6, hit(*CARTON[i], 0.09, 1.25 * k, 120, 2200)), (0.08, 0.12, rub), (0.2, 0.5, hit(386402, 0.0, 0.1, 0.85 * k, 130, 4500)))


def tiller_up():
    """Deichsel losgelassen: Die Gasfeder zieht sie hoch, oben schlägt sie weich an, die Bremse fällt ein."""
    for i, k in enumerate([1.0, 0.94, 1.06]):
        rise = np.linspace(0.2, 1.0, int(0.24 * SR))**2
        air = fade(unit(band(noise(0.24) * rise, 400, 2400)), 0.05, 0.03)
        yield mix(0.75, (0.0, 0.2, hit(*CARTON[i], 0.07, 1.4 * k, 150, 2400)), (0.0, 0.12, air),
                  (0.24, 0.7, hit(386402, 0.0, 0.1, 0.7 * k, 90, 4200)), (0.24, 0.45, thump(1.1 * k)),
                  (0.33, 0.45, hit(414763, 0.14, 0.1, 0.62 * k, 120, 4000)))


def tj_pump():
    """Lange Ameise hebt die Schere: Pumpe unter Last, dazu arbeiten die Bolzen in den Gelenken."""
    x = grains(6.0, [speed(band(clip(327900, 1.3, 6.2), 110, 7000), 0.84)], 0.5, (0.98, 1.02), 0.9)
    y = 0.4 * noise_loop(6.0, 90, 600) + x / rms(x)
    at = 0
    while at < len(y):
        creak = hit(398919, (0.3, 0.95, 1.42)[rng.integers(3)], 0.12, rng.uniform(0.5, 0.65), 150, 2600) * rng.uniform(0.4, 1.2)
        y[(at + np.arange(len(creak))) % len(y)] += creak
        at += int(rng.uniform(0.35, 0.8) * SR)
    return calm(y)


def tj_sink():
    """Die Schere kommt sanft herunter: Öl strömt gedrosselt zurück, nichts schlägt."""
    x = noise_loop(5.0, 260, 1500) + 0.4 * noise_loop(5.0, 90, 260)
    return x * wander(len(x), 24, 0.1)


def tj_stop():
    """Schere am Anschlag: Stahl setzt sich satt in die Lager."""
    for i, k in enumerate([1.0, 0.94, 1.05]):
        yield mix(0.5, (0.0, 0.5, steel(i, 0.95 * k, 0.4)), (0.0, 0.6, thump(0.9 * k)), (0.05, 0.3, hit(386402, 0.0, 0.1, 0.7 * k, 100, 4000)))


def feet(i, k, low, high):
    """Beide Schuhe kommen kurz nacheinander auf."""
    return [(0.0, 0.8, hit(STEPS[i], 0.0, 0.24, 0.8 * k, low, high)), (rng.uniform(0.014, 0.035), 0.7, hit(STEPS[(i + 3) % len(STEPS)], 0.0, 0.24, 0.76 * k, low, high))]


def cloth(length, k):
    return fade(unit(band(noise(length) * wander(int(length * SR), 12, 0.7), 300 * k, 2600 * k)), length * 0.3, length * 0.6)


def jump():
    """Absprung: Die Sohlen drücken sich ab, die Jacke geht mit."""
    for i in range(3):
        k = rng.uniform(0.95, 1.08)
        scuff = fade(unit(band(clip(*STONE[i]), 500, 6000)), 0.02, 0.1)
        yield mix(0.4, (0.0, 0.5, hit(STEPS[i], 0.0, 0.16, 0.95 * k, 90, 5000)), (0.02, 0.22, scuff), (0.04, 0.18, cloth(0.28, k)))


def land():
    """Landung auf Beton: beide Sohlen, trocken, kaum Nachklang."""
    for i in range(4):
        k = rng.uniform(0.92, 1.06)
        yield mix(0.45, *feet(i, k, 70, 7000), (0.0, 0.4, thump(0.9 * k)), (0.06, 0.1, cloth(0.24, k)))


def land_wood():
    """Landung auf einer Palette: Die Bretter federn und die Klötze schlagen auf den Boden."""
    for i in range(3):
        k = rng.uniform(0.92, 1.06)
        yield mix(0.55, *feet(i, k, 80, 5000), (0.0, 0.6, boards(1.05 * k)), (0.03, 0.55, slab(k)), (0.09, 0.2, slab(1.2 * k)))


def land_metal():
    """Landung auf Stahl: Gitterrost oder Fahrzeug, das Blech dröhnt kurz."""
    for i in range(3):
        k = rng.uniform(0.92, 1.06)
        number, at = [(421134, 0.04), (421147, 0.02), (421141, 0.78)][i]
        ring = modes(0.5, [[121 * k, 0.7, 11], [203 * k, 0.6, 13], [341 * k, 0.4, 17], [702 * k, 0.2, 24]], 0.05)
        yield mix(0.6, *feet(i, k, 80, 5000), (0.0, 0.8, hit(number, at, 0.33, 0.8 * k, 60, 8000)), (0.0, 0.35, ring))


def land_heavy():
    """Aus großer Höhe: Das ganze Gewicht geht in die Knie, die Ausrüstung schlägt an."""
    for i in range(3):
        k = rng.uniform(0.94, 1.06)
        yield mix(0.6, (0.0, 0.9, thump(0.62 * k)), (0.02, 0.5, hit(*FALLS[i], 0.3, 0.8 * k, 60, 1800)), (0.05, 0.2, cloth(0.35, k)),
                  (0.09, 0.12, hit(386218, 0.21, 0.12, 1.3 * k, 600, 7000)))


def land_load():
    """Die Ware auf den Armen staucht sich beim Aufkommen: Kisten schlagen aufeinander."""
    for i in range(3):
        k = rng.uniform(0.94, 1.06)
        yield mix(0.5, (0.02, 0.6, hit(426266, DRAWER[i], 0.12, 0.95 * k, 130)), (0.02, 0.4, plastic(0.9 * k)), (0.05, 0.7, hit(*CARTON[i], 0.24, 0.8 * k, 80, 4500)),
                  (0.12, 0.3, hit(426266, DRAWER[i + 1], 0.08, 1.3 * k, 250)), (0.17, 0.2, plastic(1.2 * k)))


SHOTS = [crate, crate_put, crate_wood, wood, pallet_up, pallet_down, pallet_rack, step, step_out, joint, brake, impact, clank, honk, hiss, shutter,
         far, far_beep, creak, collapse]
SHOTS += [rattle_hit, step_wet, bird, gull, door_open, door_close, glass_door, locker_open, locker_close, clothes, punch_clock, coffee, car_door,
          car_start, keys, stair]
SHOTS += [bottle_break, shards, spill, drip, fizz, step_spill, wheel_spill, sweep, bin_throw, bin_glass, scrub_key, squeegee, scrub_stop,
          put_carton, put_shrink, put_box, put_sack, put_cans, put_rolls, layer_full, wobble]
SHOTS += [agree, typing, chair, lights_on, shift_bell, jack_answer, jack_stop]
SHOTS += [drop_carton, put_empty, put_glass, drop_glass, drop_box, drop_crate, drop_shrink, drop_cans, drop_sack,
          put_pouch, drop_pouch, slide_carton, slide_crate, slide_foil]
SHOTS += [bt_joint, bt_fork, bt_thud, bt_brake, bt_on, bt_off, bt_step, bt_seat, bt_honk, duck]
SHOTS += [fork_enter, fork_bump, pallet_up_full, pallet_down_full, pallet_ram, handle_wood, handle_steel, handle_glass,
          swing_wood, swing_steel, swing_glass, shut_wood, shut_steel, shut_glass]
SHOTS += [tap_turn, flush, soap, hand_dryer_stop, paper_towel, hanger, step_tile, step_concrete, dock_plate, dock_plate_big,
          matze_grumble, matze_throat, matze_sigh, matze_keys, matze_tap]
SHOTS += [tiller_grab, tiller_up, tj_stop, jump, land, land_wood, land_metal, land_heavy, land_load]
SHOTS += [light_switch, cubicle_bolt, water_cooler, vending, hand_grip, thumb_spring, thumb_click, fork_button, bt_pedal,
          staff_grab, staff_put, step_load]
UI = [ui_ready, ui_payout, ui_payout_less, ui_pick, ui_learn, ui_branch, ui_open, ui_close, ui_buy, ui_denied, ui_coin, ui_grip, ui_precise, ui_goal, ui_rush, ui_level, ui_tick, ui_won_1, ui_won_2, ui_won_3, ui_won_4, ui_won_5]
LOOPS = [hj_motor, hj_roll, hj_pump, tj_pump, tj_sink, crank, load_sway, tap, hand_dryer, wc_fan, pallet_scrape, pallet_drag, door_closer, passage, slide, slide_wet, bt_motor, bt_roll, bt_pump, bt_empty, bt_heavy, meeting, bustle, car_inside, rain_car, wipers, blinker, jack_drive, scrub_motor, scrub_brush, scrub_vac, scrub_vac_wet, tank_drain, rattle, roll_wet, wind, crickets, canteen, office,
         motor, roll, roll_out, fork, sink, squeal, freewheel, whirr, diesel, beep, road, belt, train, jet, rain, rain_roof, hall, horn]

if __name__ == "__main__":
    SOURCE = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    for make in SHOTS + UI + LOOPS:
        if len(sys.argv) > 2 and make.__name__ not in sys.argv[2:]:
            continue
        # Jedes Geräusch hat seinen eigenen Zufall, sonst ändert eines alle folgenden.
        rng = np.random.default_rng(sum(map(ord, make.__name__)))
        if make in LOOPS:
            save(make.__name__, make(), True)
        else:
            for number, sound in enumerate(make(), 1):
                save(f"{make.__name__}_{number}", sound, False)
