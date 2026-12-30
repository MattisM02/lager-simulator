class_name Variety
extends RefCounted
## Abwechslung als Tabellen: Besonderheiten einzelner Aufträge und ganzer Tage. Rechnet nur; was auf der Palette
## und am Steuer geschieht, misst QuirkWatch. Grundwerte (Häufigkeit, Zeiten) stehen in balance.gd.
##
## Neuer Inhalt ist eine neue Zeile. Der Zufall hängt nur am Startwert und an der Nummer von Auftrag oder Tag:
## Nach dem Laden kommt dasselbe, und jeder Fall lässt sich mit denselben Zahlen wiederholen.

## Diese Besonderheit gibt es zum ersten Mal.
signal appeared(id: StringName)
## Ab jetzt kommt sie auch in der schwereren Fassung `grade` (ab 0).
signal grade_reached(id: StringName, grade: int)
signal day_began(id: StringName)
## Ein seltener Kunde hat bestellt, oder er war zufrieden: der wievielte Stempel, ab 0.
signal rare_came(id: StringName)
signal rare_won(id: StringName, tier: int)

## Besonderheiten von Aufträgen. Wer sie erfüllt, bekommt mehr; sonst zahlt der Auftrag einfach normal.
## after: ab so vielen selbst verladenen Aufträgen. steps: was verlangt wird, je Schwierigkeit ein Wert.
## pay: Faktor auf den Lohn, je Schwierigkeit. hint: steht nur beim allerersten Mal da.
## only: nur für diese Art Ware (&"boden" oder &"regal").
## folge:   So viele Sorten liegen in fester Reihenfolge, von unten gezählt.
## ruhig:   So stark darf die Ladung beim Bremsen und in Kurven höchstens gedrückt werden, in m/s².
## paar:    So viele Sekunden dürfen zwischen den beiden Paletten liegen. Den Zuschlag für beide zahlt die zweite.
## fenster: So viele Sekunden steht der Abholer am Tor. Vorher und nachher gibt es den normalen Lohn.
const QUIRKS := {
	&"folge": {"name": "Stapelfolge", "sign": &"folge", "after": 5, "only": &"boden", "steps": [1, 2, 3], "pay": [1.2, 1.4, 1.6], "hint": "von unten nach oben"},
	&"ruhig": {"name": "Zerbrechlich", "sign": &"ruhig", "after": 14, "steps": [3.2, 2.9, 2.6, 2.3, 2.0], "pay": [1.2, 1.3, 1.5, 1.7, 2.0], "hint": "sanft bremsen, weite Kurven"},
	&"paar": {"name": "Doppelfuhre", "sign": &"paar", "after": 35, "steps": Balance.PAIR_TIMES, "pay": [1.2, 1.3, 1.5, 1.7, 2.0], "hint": "beide kurz nacheinander verladen"},
	&"fenster": {"name": "Abholfenster", "sign": &"fenster", "after": 70, "steps": Balance.WINDOW_TIMES, "pay": [1.2, 1.3, 1.5, 1.7, 2.0], "hint": "verladen, solange der Abholer da ist"},
}
## Was zusammen auf einem Auftrag vorkommen kann, und ab wie vielen erfüllten Besonderheiten.
const PAIRS: Array[Dictionary] = [
	{"ids": [&"folge", &"ruhig"], "after": 30},
	{"ids": [&"folge", &"fenster"], "after": 55},
	{"ids": [&"ruhig", &"fenster"], "after": 85},
	{"ids": [&"folge", &"ruhig", &"fenster"], "after": 130},
]
## Besonderheiten ganzer Tage. after: ab diesem Tag. effects: Faktoren, siehe effect().
## interval: Zeit bis zum nächsten Auftrag. pay: jeder Lohn. own: selbst Verladenes. staff: Tempo des Personals.
## store: Prämie fürs Einlagern. buy: Einkaufspreis. clean, haste: was zum Zuschlag für saubere Fahrt und Tempo
## hinzukommt. truck: Prämie für den vollen Lkw. rush: wie viel öfter es eilt. quirks: wie viel öfter Besonderes kommt.
## visits: Um diese Uhrzeiten kommt je ein Vorfall statt einem am Tag (Incidents).
## guest: Heute gilt die Eigenheit dieses Standorts aus PLACES statt der eigenen. one_gate: Alles geht zum selben Tor. quirk: Besonders ist heute nur das. top: immer die schwerste Fassung.
const DAYS := {
	&"normal": {"name": "Normaler Tag", "sign": &"", "after": 1, "effects": {}},
	&"ernte": {"name": "Erntetag", "sign": &"palette", "after": 2, "effects": {&"store": 2.0, &"buy": 0.7}},
	&"andrang": {"name": "Andrang", "sign": &"auftraege", "after": 3, "effects": {&"interval": 0.6, &"rush": 1.5}},
	&"markt": {"name": "Markttag", "sign": &"einkauf", "after": 4, "effects": {&"demand": 2.5}},
	&"offen": {"name": "Tag der offenen Tür", "sign": &"worte", "after": 5, "effects": {&"pay": 1.05}, "visits": [8 * 60.0, 13 * 60.0]},
	&"glas": {"name": "Schontag", "sign": &"haken", "after": 7, "effects": {&"clean": 1.25}},
	&"grosskunde": {"name": "Großkunde", "sign": &"verladen", "after": 11, "effects": {&"truck": 4.0}, "one_gate": true},
	&"chefsache": {"name": "Chefsache", "sign": &"stufe", "after": 14, "effects": {&"own": 1.3, &"staff": 0.5}},
	&"rekord": {"name": "Rekordtag", "sign": &"antrieb", "after": 17, "effects": {&"haste": 1.25}},
	&"schulung": {"name": "Schulungstag", "sign": &"schulung", "after": 19, "effects": {&"learn": 3.0, &"staff": 0.8, &"own": 1.1}},
	&"gast_hafen": {"name": "Zu Gast: Hafen", "sign": &"palette", "after": 20, "effects": {}, "guest": 1},
	&"eiltag": {"name": "Eiltag", "sign": &"tor", "after": 23, "effects": {&"rush": 3.0}},
	&"weile": {"name": "Eile mit Weile", "sign": &"haken", "after": 26, "effects": {&"rush": 2.5, &"clean": 1.4}},
	&"sonder": {"name": "Sonderwünsche", "sign": &"stern", "after": 29, "effects": {&"quirks": 2.0}},
	&"gast_bahnhof": {"name": "Zu Gast: Güterbahnhof", "sign": &"auftraege", "after": 32, "effects": {}, "guest": 2},
	&"stapeltag": {"name": "Stapeltag", "sign": &"folge", "after": 35, "effects": {&"quirks": 2.5}, "quirk": &"folge"},
	&"grossmarkt": {"name": "Großmarkt", "sign": &"einkauf", "after": 38, "effects": {&"store": 2.0, &"buy": 0.7, &"truck": 4.0}, "one_gate": true},
	&"porzellan": {"name": "Porzellantag", "sign": &"ruhig", "after": 41, "effects": {&"quirks": 2.5}, "quirk": &"ruhig"},
	&"gast_flughafen": {"name": "Zu Gast: Flughafen", "sign": &"fenster", "after": 44, "effects": {}, "guest": 3},
	&"zwilling": {"name": "Zwillingstag", "sign": &"paar", "after": 47, "effects": {&"quirks": 2.5}, "quirk": &"paar"},
	&"endspurt": {"name": "Endspurt", "sign": &"antrieb", "after": 50, "effects": {&"interval": 0.6, &"haste": 1.3}},
	&"termine": {"name": "Termintag", "sign": &"fenster", "after": 53, "effects": {&"quirks": 2.5}, "quirk": &"fenster"},
	&"gast_kreuz": {"name": "Zu Gast: Autobahnkreuz", "sign": &"ruhig", "after": 56, "effects": {}, "guest": 4},
	&"allein": {"name": "Betriebsausflug", "sign": &"personal", "after": 59, "effects": {&"staff": 0.0, &"own": 2.0}},
	&"notbesetzung": {"name": "Notbesetzung", "sign": &"personal", "after": 62, "effects": {&"staff": 0.3, &"interval": 0.7, &"own": 1.5}},
	&"saison": {"name": "Hochsaison", "sign": &"serie", "after": 65, "effects": {&"interval": 0.5, &"rush": 2.0, &"truck": 3.0}},
	&"stosszeit": {"name": "Stoßzeit am Tor", "sign": &"tor", "after": 68, "effects": {&"quirks": 2.5, &"truck": 3.0}, "quirk": &"fenster", "one_gate": true},
	&"meister": {"name": "Meisterprüfung", "sign": &"ziel", "after": 72, "effects": {&"quirks": 2.5, &"own": 1.2}, "top": true},
	&"doppelschicht": {"name": "Alles im Doppel", "sign": &"paar", "after": 76, "effects": {&"quirks": 2.5, &"own": 1.2, &"interval": 0.7}, "quirk": &"paar", "top": true},
	&"raeumung": {"name": "Räumungsverkauf", "sign": &"einkauf", "after": 80, "effects": {&"buy": 0.4, &"store": 1.5}},
	&"kunststueck": {"name": "Kunststück", "sign": &"stern", "after": 84, "effects": {&"quirks": 3.0, &"clean": 1.3, &"haste": 1.3}, "top": true},
}

## Eigenheiten der Standorte, in der Reihenfolge von Site.LIST. effects wie bei den Tagen, beides malt sich mal.
## motto: steht beim Umzug und bei der Ankunft. shelf: Anteil der Aufträge mit Regalware, der Rest ist Obst.
## Wirkt erst, wenn es Regalware gibt. kinds: so viele Sorten mehr auf jeder Palette.
## quirk: Diese Besonderheit kommt hier oft (Balance.PLACE_SHARE), auch wenn man sie noch nicht kennt.
## wave: So viele Aufträge kommen auf einmal, alle zum selben Tor, dafür entsprechend seltener.
const PLACES: Array[Dictionary] = [
	{"motto": "", "effects": {}},
	{"motto": "Bunte Paletten, feste Stapelfolge", "effects": {&"quirks": 1.25}, "shelf": 0.1, "kinds": 1, "quirk": &"folge"},
	{"motto": "Aufträge kommen im Dreierpack", "effects": {&"truck": 2.0}, "wave": 3, "quirk": &"paar"},
	{"motto": "Der Abholer wartet nicht", "effects": {&"rush": 2.0, &"quirks": 1.25}, "quirk": &"fenster"},
	{"motto": "Empfindliche Ware", "effects": {&"clean": 1.15, &"quirks": 1.25}, "shelf": 0.75, "quirk": &"ruhig"},
]

var seed_value := 0
## Erfüllt je Besonderheit, je Schwierigkeit gezählt: id -> [Anzahl, …].
var done := {}
## Was es schon einmal gab: Besonderheiten, Verbindungen und Tage.
var seen := {}
var day := 1
## Stempel je seltenem Kunden, bis 3. Wann zuletzt einer da war, in selbst verladenen Aufträgen, und wer.
var stamps := {}
var rare_at := 0
var rare_last := &""
## Bestes Ergebnis je besonderem Tag, siehe DayRecords.
var records := {}
## An diesem Tag gab es zuletzt einen, den man noch nicht kannte.
var fresh_day := 1
var today := &"normal"
var day_left := Balance.VARIETY_DAY
## Läuft der Tag nach eigener Uhr? Sobald jemand von außen begin_day() ruft, nicht mehr.
var clocked := true

## Standort, dessen Eigenheit heute gilt (Stelle in PLACES), oder −1 für den eigenen.
static var guest := -1


func start(value: int) -> void:
	seed_value = value
	guest = day_data(today).get("guest", -1)


## Der Zufall für genau diesen Zweck und diese Nummer.
func _dice(what: String, number: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, what, number])
	return rng


# --- Tage --------------------------------------------------------------------------------------


## Zwei besondere Tage auf einmal heißen wie beide zusammen: „ernte+glas“.
static func parts(id: StringName) -> PackedStringArray:
	return String(id).split("+")


static func is_twin(id: StringName) -> bool:
	return "+" in id


static func is_day(id: StringName) -> bool:
	return Array(parts(id)).all(func(part: String) -> bool: return DAYS.has(StringName(part)))


## Die Zeile aus DAYS. Beim Doppeltag gelten beide: Faktoren malnehmen sich, alles andere kommt dazu.
static func day_data(id: StringName) -> Dictionary:
	if DAYS.has(id):
		return DAYS[id]
	if not _twins.has(id):
		var both := parts(id)
		var first: Dictionary = DAYS[StringName(both[0])]
		var second: Dictionary = DAYS[StringName(both[1])]
		var result: Dictionary = first.merged(second)
		result.effects = first.effects.duplicate()
		for key: StringName in second.effects:
			result.effects[key] = result.effects.get(key, 1.0) * second.effects[key]
		_twins[id] = result
	return _twins[id]


static var _twins := {}


## Wie er in der Sprache des Spielers heißt.
static func day_name(id: StringName) -> String:
	return " + ".join(Array(parts(id)).map(func(part: String) -> String: return Words.of(DAYS[StringName(part)].name)))


## Passen diese beiden zusammen? Nur, wenn sie Verschiedenes zählen: Sonst wäre das eine mit dem anderen schon geschafft.
static func _fits(one: StringName, other: StringName) -> bool:
	return DayRecords.has(one) and DayRecords.has(other) and DayRecords.counts(one) != DayRecords.counts(other) \
			and not (DAYS[one].has("guest") and DAYS[other].has("guest"))


## Der Doppeltag, der als Nächstes neu dazukommt, oder leer. Die Reihenfolge ist in jedem Spiel eine andere.
func _next_twin() -> StringName:
	var known := DAYS.keys().filter(func(id: StringName) -> bool: return seen.has(id) and not _is_home(id))
	var open: Array[StringName] = []
	for i in known.size():
		for k in range(i + 1, known.size()):
			var id := StringName("%s+%s" % [known[i], known[k]])
			if not seen.has(id) and _fits(known[i], known[k]):
				open.append(id)
	return open[_dice("doppeltag", twins_seen()).randi_range(0, open.size() - 1)] if open else &""


func twins_seen() -> int:
	return seen.keys().filter(func(id: StringName) -> bool: return is_twin(id) and is_day(id)).size()


## Doppeltage, die heute dazugehören: der nächste neue, sobald er fällig ist, sonst ab und zu einer, dem noch Marken fehlen.
func _twins_for(number: int) -> Array[StringName]:
	if number < Balance.TWIN_AFTER:
		return []
	if twins_seen() <= (number - Balance.TWIN_AFTER) / Balance.TWIN_EVERY:
		var next: Array[StringName] = [_next_twin()]
		next.erase(&"")
		return next
	var open := seen.keys().filter(func(id: StringName) -> bool:
		return is_twin(id) and is_day(id) and DayRecords.medals(id, records.get(id, 0)) < Rarities.MEDALS.size() \
				and not Array(parts(id)).any(func(part: String) -> bool: return _is_home(StringName(part))))
	var dice := _dice("nochmal", number)
	if open.is_empty() or dice.randf() >= Balance.TWIN_AGAIN:
		return []
	return [open[dice.randi_range(0, open.size() - 1)]]


## Was an diesem Tag zur Wahl stünde, lauter Verschiedenes; das Erste gilt, wenn niemand wählt.
## Dafür gedacht, dass eine Besprechung am Morgen es anbietet und die Wahl an begin_day() gibt.
func offers(number: int, count := 3) -> Array[StringName]:
	var open: Array[StringName] = []
	# Kam lange nichts Neues, etwa weil man selbst dort wohnt, wo man zu Gast wäre, rückt der nächste Tag vor.
	var waited := number >= fresh_day + (Balance.NEW_DAY_EARLY.latest if number <= Balance.NEW_DAY_EARLY.until else Balance.NEW_DAY_LATEST)
	for id: StringName in DAYS:
		if _is_home(id):
			continue
		if number >= int(DAYS[id].after) or seen.has(id) or waited:
			open.append(id)
			waited = waited and (seen.has(id) or id == &"normal")
	var result: Array[StringName] = []
	# Neues kommt an seinem ersten Tag sicher dran. Was man verpasst hat, steht daneben, eines nach dem anderen.
	for id in open:
		if int(DAYS[id].after) == number:
			result.append(id)
	for id in open:
		if id != &"normal" and not seen.has(id) and id not in result:
			result.append(id)
			break
	result.append_array(_twins_for(number))
	var dice := _dice("tag", number)
	while result.size() < count and open.any(func(id: StringName) -> bool: return id not in result):
		var id := open[dice.randi_range(0, open.size() - 1)]
		if id not in result:
			result.append(id)
	return result.slice(0, count)


## Bei sich selbst ist niemand zu Gast.
func _is_home(id: StringName) -> bool:
	return DAYS[id].get("guest", -1) == Site.current % PLACES.size()


## choice: die Wahl aus offers(). by_clock: nur für die eigene Uhr.
func begin_day(number: int, choice := &"", by_clock := false) -> void:
	clocked = by_clock
	day = number
	day_left = Balance.VARIETY_DAY
	today = choice if is_day(choice) else offers(number, 1)[0]
	if not seen.has(today):
		fresh_day = number
	seen[today] = true
	guest = day_data(today).get("guest", -1)
	day_began.emit(today)


## Der nächste Morgen, wenn ein Arbeitstag von außen den Takt vorgibt. Zählt selbst weiter: Ältere Spielstände
## haben hier schon mehr Tage hinter sich als der neue Arbeitstag. choice: die Wahl aus offers(day + 1).
func next_day(choice := &"") -> void:
	begin_day(day + 1, choice)


func tick(delta: float) -> void:
	if not clocked:
		return
	day_left -= delta
	if day_left <= 0.0:
		begin_day(day + 1, &"", true)


## Dazu der Schwerpunkt aus der Ansage am Morgen (Briefing.FOCUS), als Faktoren.
var focus := {}
## Und was für kurze Zeit wirkt: Mittagessen und kleine Vorfälle (Incidents).
var moment := {}


## Womit der heutige Tag, der Schwerpunkt und der Standort diesen Wert malnehmen.
func effect(key: StringName) -> float:
	return day_data(today).effects.get(key, 1.0) * place(&"effects", {}).get(key, 1.0) * focus.get(key, 1.0) * moment.get(key, 1.0)


## Eine Angabe aus PLACES: für Site.LIST[index], ohne index für heute und hier.
static func place(key: StringName, otherwise: Variant, index := -1) -> Variant:
	if index < 0:
		index = guest if guest >= 0 else Site.current
	return PLACES[index % PLACES.size()].get(key, otherwise)


## Das Tor, zu dem heute alles geht, oder −1.
func one_gate() -> int:
	return _dice("tor", day).randi_range(0, Hall.OUTBOUND_GATES.size() - 1) if day_data(today).has("one_gate") else -1


# --- Aufträge ----------------------------------------------------------------------------------


## Gibt einem neuen Auftrag vielleicht etwas Besonderes. own: so viele hat man selbst schon verladen.
## taken: so viele besondere sind noch offen. Wahr, wenn ein zweiter Auftrag dazugehört, siehe join().
func dress(order: Order, own: int, taken := 0) -> bool:
	if one_gate() >= 0 and not order.is_express():
		order.lane = one_gate()
	var dice := _dice("auftrag", order.number)
	# Erst würfeln, dann prüfen: So hängt das Ergebnis nicht davon ab, was gerade offen ist.
	var lucky := dice.randf() < Balance.QUIRK_SHARE * effect(&"quirks")
	var local: StringName = place(&"quirk", &"")
	var open := QUIRKS.keys().filter(func(id: StringName) -> bool: return (own >= int(QUIRKS[id].after) or id == local) and _suits(id, order))
	if taken >= Balance.QUIRK_MOST or open.is_empty():
		return false
	if day_data(today).get("quirk", &"") in open:
		open = [day_data(today).quirk]
	elif local in open and dice.randf() < Balance.PLACE_SHARE:
		open = [local]
	var fresh := open.filter(func(id: StringName) -> bool: return not seen.has(id))
	if not lucky and fresh.is_empty():
		return false
	var ids: Array = [fresh[0] if fresh else open[dice.randi_range(0, open.size() - 1)]]
	var pairs := PAIRS.filter(func(pair: Dictionary) -> bool: return total() >= int(pair.after) and (pair.ids as Array).all(_suits.bind(order)))
	if fresh.is_empty() and pairs and not day_data(today).has("quirk"):
		var new_pairs := pairs.filter(func(pair: Dictionary) -> bool: return not seen.has(_pair_name(pair.ids)))
		if new_pairs or dice.randf() < Balance.QUIRK_PAIRS:
			ids = (new_pairs[0] if new_pairs else pairs[dice.randi_range(0, pairs.size() - 1)]).ids
			seen[_pair_name(ids)] = true
	for id: StringName in ids:
		_add(order, id, dice, own)
	return order.quirk(&"paar") != null


## Ein seltener Kunde, wenn einer an der Reihe ist und dieser Auftrag zu ihm passt. Dann kommt nichts anderes dazu.
func dress_rare(order: Order, own: int) -> bool:
	if own < Balance.RARE_AFTER or own < rare_at + Balance.RARE_EVERY:
		return false
	var open := Rarities.LIST.keys().filter(func(id: StringName) -> bool:
		return id != rare_last and stamps.get(id, 0) < Rarities.MEDALS.size() and Rarities.LIST[id].kind == order.kind() \
				and (Rarities.LIST[id].quirks as Array).all(func(quirk: StringName) -> bool: return seen.has(quirk)))
	if open.is_empty():
		return false
	# Wo am meisten fehlt, zuerst. Bei Gleichstand bleibt die Reihenfolge der Liste.
	var all := Rarities.LIST.keys()
	open.sort_custom(func(one: StringName, other: StringName) -> bool:
		return stamps.get(one, 0) * all.size() + all.find(one) < stamps.get(other, 0) * all.size() + all.find(other))
	var dice := _dice("selten", order.number)
	order.rare = open[dice.randi_range(0, mini(open.size(), Balance.RARE_CHOICE) - 1)]
	order.rare_tier = stamps.get(order.rare, 0)
	if one_gate() >= 0 and not order.is_express():
		order.lane = one_gate()
	for id: StringName in Rarities.LIST[order.rare].quirks:
		_append(order, Quirk.new(id, order.rare_tier), dice)
	rare_at = own
	rare_last = order.rare
	rare_came.emit(order.rare)
	return true


## Der Kunde ist zufrieden. Mehr als drei Stempel gibt er nicht.
func win_rare(id: StringName, tier: int) -> void:
	if tier < int(stamps.get(id, 0)):
		return
	stamps[id] = mini(tier + 1, Rarities.MEDALS.size())
	rare_won.emit(id, tier)


## Das Ergebnis eines Tages. Gibt zurück, wie viele Marken neu dazugekommen sind; note() merkt sich nur das Beste.
func note(id: StringName, value: int) -> int:
	if not DayRecords.has(id):
		return 0
	var had := DayRecords.medals(id, records.get(id, 0))
	records[id] = maxi(value, records.get(id, 0))
	return DayRecords.medals(id, records[id]) - had


## Der Tag ist um: counted sagt, was heute zusammenkam (Zähler aus DayRecords.COUNTS -> Zahl). Je Rekord, für den er zählt,
## {day, value, medals, fresh, better}. Ein Doppeltag zählt für beide Tage und dazu als Ganzes, das steht dann vorn.
func score(counted: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var all := parts(today)
	if is_twin(today):
		all.insert(0, today)
	for part in all:
		var id := StringName(part)
		if not DayRecords.has(id):
			continue
		var value := DayRecords.value_of(id, counted)
		var old: int = records.get(id, 0)
		result.append({"day": id, "value": value, "fresh": note(id, value), "medals": DayRecords.medals(id, value), "better": value > old})
	return result


func _suits(id: StringName, order: Order) -> bool:
	return QUIRKS[id].get("only", order.kind()) == order.kind()


func _pair_name(ids: Array) -> StringName:
	return StringName("+".join(ids))


func _add(order: Order, id: StringName, dice: RandomNumberGenerator, own: int) -> void:
	var top := mini(grade(id), Balance.QUIRK_MUST)
	# Meist das Schwerste, was man schon kann; dazwischen etwas zum Durchatmen.
	var at := top if day_data(today).has("top") or dice.randf() < Balance.QUIRK_TOP else dice.randi_range(0, top)
	var quirk := Quirk.new(id, at)
	if at == Balance.QUIRK_MUST and own >= Balance.BRAVURA_AFTER:
		quirk.reach = grade(id)
	_append(order, quirk, dice)
	if not seen.has(id):
		seen[id] = true
		appeared.emit(id)


func _append(order: Order, quirk: Quirk, dice: RandomNumberGenerator) -> void:
	match quirk.id:
		&"folge":
			var goods := order.lines.keys()
			for i in mini(int(quirk.step()), goods.size() - 1):
				quirk.goods.append(goods.pop_at(dice.randi_range(0, goods.size() - 1)))
		&"fenster":
			quirk.wait = dice.randf_range(Balance.WINDOW_WAIT.x, Balance.WINDOW_WAIT.y)
			quirk.left = quirk.step()
	order.quirks.append(quirk)
	order.sort_lines({})


## Macht zwei Aufträge zur Doppelfuhre: dasselbe Tor, dieselbe Frist.
func join(first: Order, second: Order) -> void:
	var quirk := first.quirk(&"paar")
	quirk.twin = second.number
	second.quirks = [Quirk.new(&"paar", quirk.reach)]
	second.quirks[0].twin = first.number
	# Ein Tor mit Aufpreis zählt schon im Grundlohn, also wechselt nur, wer dort nicht liegt.
	if first.is_express() == second.is_express():
		second.lane = first.lane
	elif first.is_express():
		first.lane = second.lane
		first.reward = roundi(first.reward / Order.EXPRESS)
	else:
		second.lane = first.lane
		second.reward = roundi(second.reward / Order.EXPRESS)


## Die schwerste Fassung, die schon vorkommt, ab 0.
func grade(id: StringName) -> int:
	var counts: Array = done.get(id, [])
	var result := 0
	while result < (QUIRKS[id].steps as Array).size() - 1 and result < counts.size() and counts[result] >= Balance.QUIRK_GRADES[result]:
		result += 1
	return result


## So viele Besonderheiten hat man insgesamt schon erfüllt.
func total() -> int:
	var result := 0
	for counts: Array in done.values():
		for count: int in counts:
			result += count
	return result


## Eine Besonderheit ist geschafft. Zählt für ihre Schwierigkeit und alle leichteren, die noch fehlen.
func succeed(id: StringName, at: int) -> void:
	var before := grade(id)
	var counts: Array = done.get_or_add(id, [])
	while counts.size() <= at:
		counts.append(0)
	counts[at] += 1
	if grade(id) > before:
		grade_reached.emit(id, grade(id))


func to_save() -> Dictionary:
	return {"seed": seed_value, "done": done.duplicate(true), "seen": seen.keys(), "day": day, "today": today, "day_left": day_left, "clocked": clocked,
			"stamps": stamps.duplicate(), "rare_at": rare_at, "rare_last": rare_last, "records": records.duplicate(), "fresh_day": fresh_day}


## Leer bei älteren Spielständen: Dann beginnt es mit einem neuen Startwert am ersten Tag.
func from_save(data: Dictionary) -> void:
	seed_value = data.get("seed", seed_value if seed_value else randi())
	done = data.get("done", {}).duplicate(true)
	seen.clear()
	for id: StringName in data.get("seen", []):
		seen[id] = true
	day = maxi(data.get("day", 1), 1)
	today = data.get("today", &"normal")
	if not is_day(today):
		today = &"normal"
	guest = day_data(today).get("guest", -1)
	day_left = data.get("day_left", Balance.VARIETY_DAY)
	clocked = data.get("clocked", true)
	stamps = _known(data.get("stamps", {}), Rarities.LIST)
	rare_at = data.get("rare_at", 0)
	rare_last = data.get("rare_last", &"")
	fresh_day = data.get("fresh_day", day)
	var saved: Dictionary = data.get("records", {})
	records = _known(saved, saved.keys().reduce(func(days: Dictionary, id: Variant) -> Dictionary:
		return days.merged({StringName(id): true}) if is_day(StringName(id)) else days, {}))


## Nur was es noch gibt.
static func _known(saved: Dictionary, list: Dictionary) -> Dictionary:
	var result := {}
	for id: Variant in saved:
		if list.has(StringName(id)):
			result[StringName(id)] = int(saved[id])
	return result
