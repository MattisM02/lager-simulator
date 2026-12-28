class_name Order
extends RefCounted
## Kundenauftrag: bestimmte Kisten auf einer Palette in die richtige WA-Bahn.

## So viel mehr zahlt der Kunde am Express-Tor.
const EXPRESS := 1.5

var number := 0
var lines := {}
## Index der Warenausgangs-Bahn.
var lane := 0
## Grundpreis; was wirklich ausgezahlt wird, sagt Game.reward_for.
var reward := 0
## Wie weit das Personal mit diesem Auftrag ist, 0 bis 1.
var work := 0.0
## Welche Arbeitskraft ihn übernommen hat, −1 = keine.
var helper := -1
## So viele richtige Kisten hat man dafür schon von Hand gepackt; jede zählt nur einmal.
var gripped := 0
## Eilauftrag: So viele Sekunden zahlt der Kunde noch doppelt, wenn man selbst verlädt. 0 = normal.
var rush := 0.0
## So lange packt man schon an der Palette dafür, −1 = keine Uhr. Steht nicht im Spielstand.
var seconds := -1.0
## Zuschlag für schnelles Packen, wenn man jetzt verlädt.
var haste := 1.0
## Zuschlag, wenn die Palette ohne Anstoßen gefahren wurde.
var clean := 1.0
## Zuschlag durch deine Fahrpraxis mit dem Fahrzeug, das die Palette trägt.
var practice := 1.0


## sure: Diese Ware ist auf jeden Fall dabei.
static func random(order_number: int, rng: RandomNumberGenerator, sure := &"") -> Order:
	var order := Order.new()
	order.number = order_number
	order.lane = rng.randi_range(0, Hall.outbound_gates().size() - 1)
	var goods := Goods.CATALOG.keys()
	# Aufträge werden mit der Zeit größer.
	var kinds := rng.randi_range(1, clampi(1 + order_number / 3, 2, goods.size()))
	for i in kinds:
		var good: StringName = goods.pop_at(goods.find(sure) if i == 0 and sure else rng.randi_range(0, goods.size() - 1))
		var amount := rng.randi_range(1, clampi(2 + order_number / 4, 3, 5))
		order.lines[good] = amount
		order.reward += amount * int(Goods.CATALOG[good].sell)
	order.reward += 60 + 25 * kinds
	if order.is_express():
		order.reward = roundi(order.reward * EXPRESS)
	return order


## Was eine gefragte Ware auf den Grundpreis aufschlägt.
func extra_for(good: StringName, factor: float) -> int:
	return roundi(lines.get(good, 0) * int(Goods.CATALOG[good].sell) * (factor - 1.0) * (EXPRESS if is_express() else 1.0)) if good else 0


func is_express() -> bool:
	return lane == Hall.EXPRESS_LANE


func rush_clock() -> String:
	return clock(rush)


static func clock(time: float) -> String:
	var left := ceili(time)
	return "%d:%02d" % [left / 60, left % 60]


func crates() -> int:
	var result := 0
	for amount: int in lines.values():
		result += amount
	return result


## Der Auftrag, zu dem die Palette am besten passt; solange nichts gepackt ist, der eilige oder
## der älteste. Oder null. hand: Kisten, die man schon für die Palette trägt.
static func best_for(orders: Array[Order], pallet: Pallet, hand: Array = []) -> Order:
	var best: Order = null
	var least := INF
	var started := pallet != null and not pallet.crates.is_empty()
	for order in orders:
		# Bei Gleichstand gewinnt der eilige.
		var wrong := (order.misfit(pallet, hand) if started else 0) - (0.5 if order.rush > 0.0 else 0.0)
		if wrong < least:
			least = wrong
			best = order
	return best


## Wie schlecht die Palette passt. Fehlendes legt man noch dazu, was nicht hineingehört, wiegt schwer:
## Sonst gälte die erste Kiste für einen großen Auftrag als falsch gepackter kleiner.
func misfit(pallet: Pallet, hand: Array = []) -> int:
	var contents := pallet.contents()
	if not hand.is_empty():
		contents = contents.duplicate()
		for good: StringName in hand:
			contents[good] = contents.get(good, 0) + 1
	var result := _off(contents)
	for good: StringName in contents:
		result += maxi(contents[good] - lines.get(good, 0), 0) * 100
	return result


## Wie viele Kisten zu viel oder zu wenig auf der Palette stehen.
func crates_off(pallet: Pallet) -> int:
	return _off(pallet.contents() if pallet else {})


func _off(contents: Dictionary) -> int:
	var result := 0
	for good: StringName in Goods.CATALOG:
		result += absi(lines.get(good, 0) - contents.get(good, 0))
	return result


func matches(pallet: Pallet) -> bool:
	return pallet.contents() == lines


## Was auf der Palette noch fehlt oder zu viel ist.
func difference(pallet: Pallet) -> String:
	var parts: PackedStringArray = []
	var contents := pallet.contents()
	for good: StringName in Goods.CATALOG:
		var missing: int = lines.get(good, 0) - contents.get(good, 0)
		if missing > 0:
			parts.append(tr("%d× %s fehlt") % [missing, Goods.title(good)])
		elif missing < 0:
			parts.append(tr("%d× %s zu viel") % [-missing, Goods.title(good)])
	return ", ".join(parts)
