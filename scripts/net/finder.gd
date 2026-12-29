class_name Finder
extends RefCounted
## Findet zu einem Code die Adresse des Gastgebers im eigenen Netz, siehe LanFinder. Übers Internet geht es ohne Adresse: RelayTransport.

## Der Gastgeber ist gefunden.
signal found(address: String, port: int)
## Es gibt ihn, aber es geht nicht: &"version" oder &"voll".
signal refused(reason: StringName)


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
