class_name Transport
extends RefCounted
## Die Leitung zwischen Gastgeber und Gästen. Alles darüber kennt nur diese Schnittstelle; ENet lässt sich so gegen
## Steam oder WebRTC tauschen. Der Gastgeber hat immer die Nummer 0, Gäste zählen ab 1 und kennen nur die 0.

signal joined(peer: int)
signal left(peer: int)
signal received(peer: int, data: PackedByteArray, lane: int)

## SURE kommt vollständig und der Reihe nach an. LATEST darf verloren gehen, Überholtes fällt weg.
## VOICE darf auch verloren gehen und kommt in beliebiger Reihenfolge; es hält das andere nie auf.
enum { SURE, LATEST, VOICE }

## Gesendete und empfangene Bytes, zum Messen.
var sent := 0
var got := 0
## Die Gegenseite hat ordentlich aufgelegt, statt nur zu verstummen.
var ended := false


## Holt ab, was angekommen ist, und meldet es über die Signale. Jedes Bild.
func poll() -> void:
	pass


func send(_peer: int, _data: PackedByteArray, _lane := SURE) -> void:
	pass


## Trennt eine Gegenstelle, sobald alles Gesendete bei ihr ist.
func drop(_peer: int) -> void:
	pass


## Dieselbe Leitung heißt ab jetzt anders: Wer zurückkommt, bekommt seine alte Nummer. Unter der hängt dann nichts anderes mehr.
func renumber(_peer: int, _to: int) -> void:
	pass


## Trennt alle, sofort.
func close() -> void:
	pass


## Laufzeit hin und zurück in Sekunden.
func ping(_peer: int) -> float:
	return 0.0


## Woher die Gegenstelle kommt, nur um falsche Codes zu zählen. Wird nie gespeichert oder gezeigt.
func origin(_peer: int) -> String:
	return ""


## Wie lange die Gegenstelle schweigen darf.
func allow_silence(_peer: int, _seconds: float) -> void:
	pass
