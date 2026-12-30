class_name Report
extends RefCounted
## Kennzahlen des Lagers für die Planung: Verdienst über die Zeit, Auslastung und der Engpass.

const SPAN := 10.0
const BARS := 24
const INBOUND_SLOTS := 12

## Verdienst je Zeitabschnitt, der laufende steht hinten.
var bars := PackedInt32Array()

## Dasselbe je Ausgang: WA-Bahn -> Betrag.
var _lanes: Array[Dictionary] = [{}]
var _time := 0.0
## Leute ohne Arbeit, über rund 20 Sekunden gemittelt: Zwischen zwei Aufträgen steht jeder mal kurz.
var _idle := 0.0


func _init() -> void:
	bars.resize(1)


func tick(delta: float, idle := 0) -> void:
	_time += delta
	_idle = lerpf(_idle, idle, 1.0 - exp(-delta / 20.0))
	while _time >= SPAN:
		_time -= SPAN
		bars.append(0)
		_lanes.append({})
		if bars.size() > BARS:
			bars.remove_at(0)
			_lanes.remove_at(0)


func note(amount: int, lane := -1) -> void:
	bars[-1] += amount
	if lane >= 0:
		_lanes[-1][lane] = _lanes[-1].get(lane, 0) + amount


func idle() -> int:
	return roundi(_idle)


## Schnitt der letzten zwei Minuten, gesamt oder nur einer WA-Bahn. Am Anfang zählt mindestens eine volle Minute.
func per_minute(lane := -1) -> int:
	var sum := 0
	var spans := mini(bars.size(), 13)
	for i in spans:
		var at := bars.size() - 1 - i
		sum += bars[at] if lane < 0 else int(_lanes[at].get(lane, 0))
	return roundi(sum * 60.0 / maxf((spans - 1) * SPAN + _time, 60.0))


## Belegte und alle Lagerplätze, für die es Ware gibt, oder nur die einer Art.
static func shelf(game: Game, kind := &"") -> Vector2i:
	var result := Vector2i.ZERO
	# Lagerart -> zählt mit. Der ganze Katalog wird je Art nur einmal durchgesehen, nicht für jedes Regal.
	var counts := {}
	for rack: Store in game.get_tree().get_nodes_in_group("stores"):
		var its := rack.kind()
		if not counts.has(its):
			counts[its] = its == kind or kind == &"" and not Goods.of(its).is_empty()
		if counts[its]:
			result += Vector2i(rack.slots.size() - rack.slots.count(null), rack.slots.size())
	return result


## Belegte und alle Plätze im Wareneingang.
static func inbound(game: Game) -> Vector2i:
	return Vector2i(INBOUND_SLOTS - game.free_inbound_slots().size(), INBOUND_SLOTS)


static func packing(game: Game) -> int:
	return game.orders.filter(func(order: Order) -> bool: return order.helper >= 0).size()


## Was das Lager gerade am meisten bremst: {text, urgent}, dasselbe kurz als Zeichen (sign) oder Ware (good) mit note. Dazu, was der Knopf daneben tut
## ({action, button} und je nachdem good oder id), und wo es klemmt ({at, wide}).
static func advice(game: Game, stock: Dictionary, shelves: Vector2i, arrivals: Vector2i) -> Dictionary:
	var inbound_spot := (Hall.inbound_slot(0) + Hall.inbound_slot(INBOUND_SLOTS - 1)) / 2.0
	var crowded := {"urgent": true, "action": &"show", "button": "Zeigen", "at": inbound_spot, "wide": 14.0, "sign": &"abstellen"}
	# Kommt der BT-Fahrer nicht durch, geht nichts hinaus: Dann hilft weder Einstellen noch Bestellen.
	var jam := game.flow.report()
	if jam.get("why", &"") == &"versperrt":
		return {"text": "Weg versperrt", "urgent": true, "action": &"show", "button": "Zeigen", "at": jam.at, "wide": JamMark.WIDE,
				"sign": &"versperrt", "note": ""}
	var hurried := game.rush_order()
	if hurried:
		var gate := Hall.outbound_lane(hurried.lane).get_center()
		return {"text": Words.of("Auftrag #%d eilt: doppelter Lohn") % hurried.number, "urgent": true, "action": &"show", "button": "Zeigen",
				"at": Vector3(gate.x, 0, gate.y), "wide": 8.0, "sign": &"antrieb", "note": "#%d  ×2" % hurried.number}
	for order in game.orders:
		for good: StringName in order.lines:
			if stock.get(good, 0) < order.lines[good] and not game.is_on_the_way(good):
				if arrivals.x >= arrivals.y:
					return crowded.merged({"text": "Wareneingang voll: einlagern", "note": "voll"})
				return {"text": Words.of("%s fehlen für Auftrag #%d") % [Goods.title(good), order.number], "urgent": true,
						"action": &"order", "button": "Bestellen", "good": good, "note": "−%d" % (order.lines[good] - stock.get(good, 0))}
	if shelves.x >= shelves.y:
		return {"text": "Kein Lagerplatz frei", "urgent": true, "action": &"rack", "button": "Reihe bauen", "sign": &"fach", "note": "voll"}
	if arrivals.x >= arrivals.y - 2:
		return crowded.merged({"text": "Wareneingang fast voll: einlagern", "note": "fast voll"})
	var progress := game.progress
	var staff := progress.count(&"personal")
	var waiting := game.orders.filter(func(order: Order) -> bool: return order.helper < 0)
	if waiting.is_empty() and game.report.idle() >= maxi(1, staff / 3) and _can_grow(progress, &"auftraege"):
		return {"text": "Leerlauf: mehr Kunden werben", "urgent": false,
				"action": &"upgrade", "id": &"auftraege", "button": "Werben", "sign": &"personal", "note": "frei"}
	if waiting.is_empty():
		return {"text": "Alles läuft", "urgent": false, "action": &"", "button": "", "sign": &"haken"}
	var lane := Hall.outbound_lane(waiting[0].lane).get_center()
	var spot := {"urgent": false, "at": Vector3(lane.x, 0, lane.y), "wide": 8.0, "sign": &"vertraege", "note": "%d×" % waiting.size()}
	if packing(game) >= staff and _can_grow(progress, &"personal"):
		return spot.merged({"text": "Aufträge warten auf Personal", "action": &"upgrade", "id": &"personal", "button": "Einstellen"})
	if staff > 0 and packing(game) >= staff and _can_grow(progress, &"schulung"):
		return spot.merged({"text": "Personal kommt nicht hinterher", "action": &"upgrade", "id": &"schulung", "button": "Schulen"})
	return spot.merged({"text": Words.many("%d Auftrag wartet auf dich", "%d Aufträge warten auf dich", waiting.size()) % waiting.size(),
			"action": &"show", "button": "Zeigen"})


static func _can_grow(progress: Progress, id: StringName) -> bool:
	return progress.is_unlocked(id) and not progress.is_maxed(id)
