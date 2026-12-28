class_name Quirk
extends RefCounted
## Eine Besonderheit an einem Auftrag. Was es gibt und was verlangt wird, steht in Variety.QUIRKS.

var id: StringName
## Schwierigkeit ab 0, Stelle in steps und pay.
var grade := 0
## folge: die Sorten von unten nach oben, die festliegen.
var goods: Array[StringName] = []
## paar: Nummer des anderen Auftrags.
var twin := 0
## fenster: Sekunden, bis der Abholer kommt, und wie lange er dann noch bleibt.
## paar: So lange zählt die zweite Palette noch, seit die erste verladen ist; 0 = noch keine verladen.
var wait := 0.0
var left := 0.0


func _init(what: StringName, at := 0) -> void:
	id = what
	grade = clampi(at, 0, (Variety.QUIRKS[id].steps as Array).size() - 1)


func step() -> float:
	return Variety.QUIRKS[id].steps[grade]


func sign_id() -> StringName:
	return Variety.QUIRKS[id].sign


## Der Faktor auf den Lohn. Bei der Doppelfuhre zahlt die zweite Palette den Zuschlag für beide.
func pay() -> float:
	var factor: float = Variety.QUIRKS[id].pay[grade]
	return 1.0 + (factor - 1.0) * 2.0 if id == &"paar" else factor


## Ist sie erfüllt, wenn man diese Palette jetzt verlädt?
func is_met(order: Order, pallet: Pallet) -> bool:
	match id:
		&"folge": return order.in_sequence(pallet)
		&"ruhig": return not pallet.jolted and pallet.strain <= step()
		&"paar": return left > 0.0
		&"fenster": return wait <= 0.0 and left > 0.0
	return false


## Schon verspielt? Dann verschwindet nur der Zuschlag aus der Anzeige.
func is_lost(order: Order, pallet: Pallet) -> bool:
	match id:
		&"folge": return pallet != null and not order.in_sequence(pallet)
		&"ruhig": return pallet != null and (pallet.jolted or pallet.strain > step())
	return false


func to_save() -> Array:
	return [id, grade, goods.duplicate(), twin, wait, left]


## Oder null, wenn es sie nicht mehr gibt.
static func from_save(data: Array) -> Quirk:
	if not Variety.QUIRKS.has(data[0]):
		return null
	var result := Quirk.new(data[0], data[1])
	result.goods.assign(data[2])
	result.twin = data[3]
	result.wait = data[4]
	result.left = data[5]
	return result
