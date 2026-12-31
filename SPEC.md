# Pick’n Pack (früher „Lager Simulator“) — Spezifikation & Regeln

## Projekt
3D-Spiel (Godot 4.8, GDScript), Repo `MattisM02/lager-simulator` (öffentlich). Kernsäulen:
1. **Lagerbau** — Regale/Lagerflächen/Förderwege/Tore/Verladung platzieren und ausbauen.
2. **Selbst arbeiten** — Aufträge kommissionieren, zu Fuß und mit Gabelstapler, Ameise und Fahrrad (Maus/Tastatur; Controller später). Gutes Fahrgefühl ist wichtig.
3. **Nahtlose Kamera** — Vogelperspektive ↔ dritte Person ↔ Ich-Perspektive ohne Schnitt. Das ist das Besondere am Spiel: eine einzige Kamera (`CameraRig`), nie auf eine zweite umschalten.

Ablauf: Wareneingang → einlagern → kommissionieren → Warenausgang → Geld → ausbauen.

Stil: Low Poly, klare, lesbare Formen, warmes/neutrales Licht.

## Regeln für Worker
- Zuerst SPEC.md und README.md lesen.
- Godot: `C:\Users\Mattis\Godot\Godot_v4.8-stable_win64_console.exe`. Tests immer `--headless --audio-driver Dummy`.
- Du committest, pushst und mergst selbst (gh pr create, dann gh pr merge --squash --auto --delete-branch), sobald die CI „tests" grün ist. Vorher immer `git fetch` und `origin/main` hineinmergen; andere Worker arbeiten parallel. Lieber mehrere kleine PRs als einen riesigen.
- Fenster-Läufe (Screenshots) auf dem Zweitbildschirm mit zusätzlich `--screen 1`, damit nichts auf Mattis' Hauptschirm aufgeht. Was ohne Fenster geht, bleibt `--headless`.
- Knöpfe/Text: Knöpfe dürfen sich nie bewegen; Text darf nie über Rahmen/Ränder laufen. Texte für Spieler auf Deutsch.
- Keine Fragen direkt an Mattis; echte Entscheidungen per `ask` an den Koordinator, währenddessen an etwas anderem weiterarbeiten.
- Prozesse: nur eigene Godot-Prozesse per PID beenden, nie alle nach Name.
- worker_done mit kurzer deutscher Zusammenfassung, PR-Nummern, Testergebnissen und Screenshot-Pfaden.

## Erste Meilensteine (Vorschlag, Koordinator priorisiert)
- M0: CI „tests" + Test-Runner + Low-Poly-Grundszene (Boden, Licht, Umgebung), Projekt startet sauber.
- M1: First-Person-Controller (Gehen, Umsehen, Kollision) in einer leeren Lagerhalle.
- M2: Bau-System — Objekte (Regal, Palette, Tor) im Raster platzieren, Vorschau, Abriss.
- M3: Lager-Logik — Lagerplätze/Kapazität, Waren ein-/auslagern.
