class_name Order
extends RefCounted
## Kundenauftrag: bestimmte Kisten auf einer Palette in die richtige WA-Bahn.

const EXPRESS := Balance.EXPRESS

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
## Zuschlag für erfüllte Besonderheiten.
var special := 1.0
## Ihre Zeilen in der Abrechnung.
var special_lines: Array[String] = []
var quirks: Array[Quirk] = []
## So lange wartet ein besonderer Auftrag schon auf dich, statt ans Personal zu gehen.
var held := 0.0


## sure: Diese Ware ist auf jeden Fall dabei.
static func random(order_number: int, rng: RandomNumberGenerator, sure := &"") -> Order:
	var order := Order.new()
	order.number = order_number
	order.lane = rng.randi_range(0, Hall.outbound_gates().size() - 1)
	var goods := Goods.of(_kind_for(order_number, rng, sure))
	# Mit der Zeit kommen mehr Sorten auf eine Palette.
	var span := Balance.ORDER_KINDS
	var kinds := mini(rng.randi_range(span.x + int(order_number >= Balance.MORE_KINDS_FROM), clampi(span.x + order_number / 3, span.x, span.y)) + int(Variety.place(&"kinds", 0)), goods.size())
	for i in kinds:
		order.lines[goods.pop_at(goods.find(sure) if i == 0 and sure else rng.randi_range(0, goods.size() - 1))] = Balance.GRIP_CRATES
	# Immer eine ganze Palette: Die übrigen Lagen verteilen sich auf die Sorten.
	var chosen := order.lines.keys()
	for layer in Balance.PALLET_LAYERS - kinds:
		order.lines[chosen[rng.randi_range(0, kinds - 1)]] += Balance.GRIP_CRATES
	order.reward = Balance.ORDER_FEE + Balance.KIND_FEE * kinds + Balance.FEE_GROWTH * clampi(order_number - 1, 0, Balance.GROWTH_ORDERS)
	for good: StringName in order.lines:
		order.reward += roundi(order.lines[good] * Goods.CATALOG[good].sell)
	if order.is_express():
		order.reward = roundi(order.reward * EXPRESS)
	return order


## Obst oder Regalware? Gemischt wird nie. Gibt es eine der beiden nicht, bleibt die andere.
static func _kind_for(order_number: int, rng: RandomNumberGenerator, sure: StringName) -> StringName:
	if sure:
		return Goods.store(sure)
	if Goods.of(&"regal").is_empty():
		return &"boden"
	if Goods.of(&"boden").is_empty():
		return &"regal"
	if order_number <= Balance.FRUIT_FIRST:
		return &"boden"
	return &"regal" if order_number == Balance.FRUIT_FIRST + 1 or rng.randf() < Variety.place(&"shelf", Balance.SHELF_SHARE) else &"boden"


## Obst (&"boden") oder Regalware (&"regal").
func kind() -> StringName:
	return Goods.store(lines.keys()[0]) if lines else &"boden"


## Bringt die Sorten in die Reihenfolge, in der man an ihnen vorbeikommt: Alle Anzeigen folgen ihr.
## ways: Ware -> Stelle auf dem Weg.
func sort_lines(ways: Dictionary) -> void:
	var goods := lines.keys()
	var fixed := fixed_goods()
	goods.sort_custom(func(a: StringName, b: StringName) -> bool:
		# Was unten liegen muss, kommt zuerst, auch wenn der Weg länger wird.
		if a in fixed or b in fixed:
			return a in fixed and (b not in fixed or fixed.find(a) < fixed.find(b))
		var first: float = ways.get(a, INF)
		var second: float = ways.get(b, INF)
		return first < second if first != second else Goods.CATALOG.keys().find(a) < Goods.CATALOG.keys().find(b))
	if goods == lines.keys():
		return
	var sorted := {}
	for good: StringName in goods:
		sorted[good] = lines[good]
	lines = sorted


## Was eine gefragte Ware auf den Grundpreis aufschlägt.
func extra_for(good: StringName, factor: float) -> int:
	return roundi(lines.get(good, 0) * Goods.CATALOG[good].sell * (factor - 1.0) * (EXPRESS if is_express() else 1.0)) if good else 0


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
		# Bei Gleichstand gewinnt, was drängt.
		var wrong := (order.misfit(pallet, hand) if started else 0) - order.pull()
		if wrong < least:
			least = wrong
			best = order
	return best


## Wie sehr der Auftrag drängt, unter 1: die zweite Palette einer begonnenen Doppelfuhre zuerst, dann ein
## Abholer, für den man jetzt losfahren muss, dann der Eilauftrag.
func pull() -> float:
	var pair := quirk(&"paar")
	if pair and pair.left > 0.0:
		return 0.8
	var window := quirk(&"fenster")
	if window and window.wait <= Balance.WINDOW_LEAD:
		return 0.6
	return 0.5 if rush > 0.0 else 0.0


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


## Die Besonderheit dieser Art oder null.
func quirk(id: StringName) -> Quirk:
	for each in quirks:
		if each.id == id:
			return each
	return null


## Sorten, deren Reihenfolge auf der Palette festliegt, von unten nach oben.
func fixed_goods() -> Array[StringName]:
	var stacked := quirk(&"folge")
	return stacked.goods if stacked else ([] as Array[StringName])


## Liegt alles bisher Gepackte in der verlangten Reihenfolge?
func is_stacked(pallet: Pallet) -> bool:
	var at := 0
	for good in fixed_goods():
		for i in int(lines[good]):
			if at >= pallet.crates.size():
				return true
			if pallet.crates[at] != good:
				return false
			at += 1
	return true


## Käme diese Ware jetzt zu früh, weil darunter noch etwas fehlt?
func is_early(good: StringName, contents: Dictionary) -> bool:
	for below in fixed_goods():
		if below == good:
			return false
		if contents.get(below, 0) < lines[below]:
			return true
	return false


func matches(pallet: Pallet) -> bool:
	return pallet.contents() == lines


## Was auf der Palette noch fehlt oder zu viel ist.
func difference(pallet: Pallet) -> String:
	var parts: PackedStringArray = []
	var contents := pallet.contents()
	var goods := lines.keys()
	goods.append_array(contents.keys().filter(func(good: StringName) -> bool: return not lines.has(good)))
	for good: StringName in goods:
		var missing: int = lines.get(good, 0) - contents.get(good, 0)
		if missing > 0:
			parts.append(tr("%d× %s fehlt") % [missing, Goods.title(good)])
		elif missing < 0:
			parts.append(tr("%d× %s zu viel") % [-missing, Goods.title(good)])
	return ", ".join(parts)
