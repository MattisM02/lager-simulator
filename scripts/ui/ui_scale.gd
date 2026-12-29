class_name UiScale
extends Object
## Wie groß die Oberfläche im Fenster steht: die Wahl des Spielers, aber nie so klein, dass man sie nicht mehr lesen kann.

## Klein, Normal, Groß. Groß reicht auf dem Fernseher für 26 Bildpunkte bei Full HD.
const STEPS: Array[float] = [0.9, 1.0, 1.25]
const NORMAL := 1
const LARGE := 2
## So viele Bildpunkte hat die kleinste Schrift mindestens.
const LEAST := 12.0
## Dafür ist die Oberfläche gezeichnet; größere Fenster vergrößern sie im selben Maß.
const DRAWN_FOR := Vector2(1280, 720)
## Darunter ist es kein Fenster zum Spielen: Ohne Bildschirm, etwa in Prüfungen, meldet Godot 64 x 64.
const WINDOW_LEAST := 200.0


## Passt das Fenster an, jetzt und immer, wenn sich seine Größe ändert.
static func follow(window: Window) -> void:
	if not window.size_changed.is_connected(_fit.bind(window)):
		window.size_changed.connect(_fit.bind(window))
	_fit(window)


static func refresh() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		_fit(tree.root)


static func factor(window: Vector2, choice: int, sofa := false) -> float:
	var step := choice if choice != Settings.AUTO else LARGE if sofa else NORMAL
	var fit := minf(window.x / DRAWN_FOR.x, window.y / DRAWN_FOR.y)
	if window.y < WINDOW_LEAST:
		return STEPS[step]
	return clampf(maxf(STEPS[step], LEAST / (Ui.TINY * maxf(fit, 0.01))), STEPS[0], STEPS[-1])


## Steam sagt, ob es im Fernsehmodus oder auf dem Handgerät läuft. Einen Fernseher am Rechner erkennt man sonst nicht sicher.
static func on_sofa() -> bool:
	return OS.get_environment("SteamTenfoot") == "1" or OS.get_environment("SteamDeck") == "1"


static func _fit(window: Window) -> void:
	var now := factor(window.size, Settings.value(&"groesse"), on_sofa())
	if not is_equal_approx(window.content_scale_factor, now):
		window.content_scale_factor = now
