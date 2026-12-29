class_name Quirk
extends RefCounted
## Eine Besonderheit an einem Auftrag. Was es gibt und was verlangt wird, steht in Variety.QUIRKS.

var id: StringName
## Schwierigkeit ab 0, Stelle in steps und pay.
var grade := 0
## Bis zu dieser Stufe zahlt es mehr, wenn man besser ist als verlangt (Kür). Sonst gleich grade.
var reach := 0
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
	reach = clampi(at, 0, (Variety.QUIRKS[id].steps as Array).size() - 1)
	grade = mini(reach, Balance.QUIRK_MUST)


## Was für diese Stufe verlangt ist, ohne Angabe für die Pflicht.
func step(at := grade) -> float:
	return Variety.QUIRKS[id].steps[at]


## Die beste Stufe, die man jetzt noch schafft, mindestens die Pflicht.
func best(pallet: Pallet = null) -> int:
	for at in range(reach, grade, -1):
		if id == &"ruhig" and (pallet == null or pallet.strain <= step(at)) or id in [&"paar", &"fenster"] and _spent() <= step(at):
			return at
	return grade


## So viel Zeit bleibt noch für die beste Stufe.
func time_left() -> float:
	return step(best()) - _spent() if left > 0.0 else 0.0


## Sekunden, seit die Frist läuft.
func _spent() -> float:
	return step() - left if left > 0.0 else 0.0


func sign_id() -> StringName:
	return Variety.QUIRKS[id].sign


## Der Faktor auf den Lohn. Bei der Doppelfuhre zahlt die zweite Palette den Zuschlag für beide.
func pay(pallet: Pallet = null) -> float:
	var factor: float = Variety.QUIRKS[id].pay[best(pallet)]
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
	return [id, grade, goods.duplicate(), twin, wait, left, reach]


## Oder null, wenn es sie nicht mehr gibt.
static func from_save(data: Array) -> Quirk:
	if not Variety.QUIRKS.has(data[0]):
		return null
	var result := Quirk.new(data[0], data[1])
	result.goods.assign(data[2])
	result.twin = data[3]
	result.wait = data[4]
	result.left = minf(data[5], result.step()) if result.id != &"folge" else 0.0
	# Ältere Stände kennen die Kür nicht: Was dort eine schwere Pflicht war, ist jetzt eine.
	result.reach = data[6] if data.size() > 6 else result.reach
	return result
