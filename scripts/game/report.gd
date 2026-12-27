class_name Report
extends RefCounted
## Kennzahlen des Lagers für die Planung: Verdienst über die Zeit, Auslastung und der Engpass.

const SPAN := 10.0
const BARS := 24
const INBOUND_SLOTS := 12

## Verdienst je Zeitabschnitt, der laufende steht hinten.
var bars := PackedInt32Array()

var _time := 0.0


func _init() -> void:
	bars.resize(1)


func tick(delta: float) -> void:
	_time += delta
	while _time >= SPAN:
		_time -= SPAN
		bars.append(0)
		if bars.size() > BARS:
			bars.remove_at(0)


func note(amount: int) -> void:
	bars[-1] += amount


## Schnitt der letzten zwei Minuten. Am Anfang zählt mindestens eine volle Minute.
func per_minute() -> int:
	var sum := 0
	var spans := mini(bars.size(), 13)
	for i in spans:
		sum += bars[bars.size() - 1 - i]
	return roundi(sum * 60.0 / maxf((spans - 1) * SPAN + _time, 60.0))


## Belegte und alle Regalplätze.
static func shelf(game: Game) -> Vector2i:
	var result := Vector2i.ZERO
	for rack: Rack in game.get_tree().get_nodes_in_group("racks"):
		result += Vector2i(rack.slots.size() - rack.slots.count(null), rack.slots.size())
	return result


## Belegte und alle Plätze im Wareneingang.
static func inbound(game: Game) -> Vector2i:
	return Vector2i(INBOUND_SLOTS - game.free_inbound_slots().size(), INBOUND_SLOTS)


static func packing(game: Game) -> int:
	return game.orders.filter(func(order: Order) -> bool: return order.helper >= 0).size()


## Was das Lager gerade am meisten bremst: {text, urgent}.
static func advice(game: Game, stock: Dictionary, shelves: Vector2i, arrivals: Vector2i) -> Dictionary:
	for order in game.orders:
		for good: StringName in order.lines:
			if stock.get(good, 0) < order.lines[good] and not game.is_on_the_way(good):
				if arrivals.x >= arrivals.y:
					return {"text": "Wareneingang voll: Paletten einlagern", "urgent": true}
				return {"text": "%s fehlen für Auftrag #%d: bestellen" % [Goods.title(good), order.number], "urgent": true}
	if shelves.x >= shelves.y:
		return {"text": "Kein Regalplatz frei: Regal bauen", "urgent": true}
	if arrivals.x >= arrivals.y - 2:
		return {"text": "Wareneingang fast voll: Paletten einlagern", "urgent": true}
	var progress := game.progress
	var staff := progress.count(&"personal")
	var waiting := game.orders.size() - packing(game)
	if progress.is_unlocked(&"personal") and not progress.is_maxed(&"personal") and waiting > 0 and packing(game) >= staff:
		return {"text": "Aufträge warten: Personal einstellen (%s)" % Pad.cap("U"), "urgent": false}
	if waiting > 0:
		return {"text": "%d %s auf dich" % [waiting, "Auftrag wartet" if waiting == 1 else "Aufträge warten"], "urgent": false}
	return {"text": "Alles läuft", "urgent": false}
