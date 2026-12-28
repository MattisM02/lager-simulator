class_name Finder
extends RefCounted
## Findet zu einem Code die Adresse des Gastgebers. Austauschbar wie die Leitung: LanFinder sucht im lokalen Netz,
## NetFinder fragt eine Vermittlung im Internet.

## Der Gastgeber ist gefunden.
signal found(address: String, port: int)
## Es gibt ihn, aber es geht nicht: &"version" oder &"voll".
signal refused(reason: StringName)
## Die Vermittlung hat dem Gastgeber diesen Code gegeben.
signal named(code: String)


## Als Gastgeber unter diesem Code zu finden sein. seats() nennt die freien Plätze.
func announce(_code: String, _transport: Transport, _port: int, _seats: Callable) -> void:
	pass


func seek(_code: String, _transport: Transport) -> void:
	pass


## Jedes Bild.
func poll(_delta: float) -> void:
	pass


func stop() -> void:
	pass
