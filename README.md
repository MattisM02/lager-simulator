# Lager Simulator

Ein 3D-Spiel mit **Lagerbau** und **First-Person-Modus**, gebaut mit **Godot 4.8** (GDScript).

## Vision
- Baue und erweitere ein Lager/Warehouse: Regale, Lagerflächen, Förderwege, Tore, Verladung.
- **First-Person-Modus**: das eigene Lager zu Fuß begehen.
- Low-Poly-3D-Stil, klar und lesbar.

## Stand
M1: Leere Lagerhalle, in der man in der Ich-Perspektive herumläuft. Bau-System folgt.

## Steuerung
WASD gehen, Maus umsehen, Leertaste springen, Esc Maus freigeben, Linksklick Maus wieder fangen.

## Entwicklung
- Engine: Godot 4.8 (`forward_plus`).
- Einmalig nach dem Klonen importieren: `godot --headless --path . --import`
- Tests: `godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tests/run_tests.gd`
- Screenshots: `godot --path . --audio-driver Dummy --screen 1 -s res://tools/screenshot.gd -- entwuerfe/<ordner>`
- Haupt-Branch: `main` (PR + Squash-Merge, grüne CI „tests").

Ein neuer Test ist eine Methode `test_*` in `tests/<name>_test.gd` (`extends TestCase`).
Engine-Fehler und Warnungen machen einen Test ebenfalls rot.

## Ordner
- `scenes/` Szenen, `scripts/` Spiel-Code, `assets/` Modelle, Texturen, Töne
- `tests/` Test-Runner und Tests, `tools/` Entwickler-Werkzeuge
- `entwuerfe/` Screenshots und Entwürfe (wird von Godot nicht importiert)
