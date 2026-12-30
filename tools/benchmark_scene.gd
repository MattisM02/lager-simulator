extends RefCounted
## Grundlage für eine eigene Szene in benchmark.gd. Jede Datei in tools/benchmark_scenes ist eine Szene
## und läuft unter ihrem Dateinamen nach den eingebauten mit; am Benchmark selbst ändert sich nichts:
##   extends "res://tools/benchmark_scene.gd"
##   func fill(save: Dictionary) -> void: …          Spielstand ergänzen, bevor das Lager entsteht
##   func set_up() -> void: bench.stand(…)           Spieler und Fahrzeuge aufstellen
##   func move(at: float) -> void: …                 läuft je Bild, at: Sekunden seit Beginn
##   func tear_down() -> void: …                     aufräumen, damit die nächste Szene gleich beginnt
## Was fill() ergänzt, steht auch in allen anderen Szenen: Zahlen davor und danach nur dann vergleichen,
## wenn beide Seiten dieselben Szenendateien haben.

## Der laufende Benchmark, das Spiel und der Spieler; stehen erst ab is_possible() bereit.
var bench: SceneTree
var game: Game
var player: Player
var seconds := 12.0


func fill(_save: Dictionary) -> void:
	pass


## Falsch: Die Szene wird übersprungen, etwa weil es den Raum im kleinen Lager noch nicht gibt.
func is_possible() -> bool:
	return true


func set_up() -> void:
	pass


func move(_at: float) -> void:
	pass


func tear_down() -> void:
	pass
