class_name Inspection
## Regeln der Wareneingangsprüfung: was ein Prüfer nachsieht, wie eine Lieferung entsteht und
## was ein Urteil wert ist. Reine Rechnung ohne Szene, damit Tests jede Regel einzeln fassen.

## Die Zeilen des Prüfprotokolls in ihrer Reihenfolge. `rank`: ab diesem Rang wird sie geprüft.
const ROWS: Array[StringName] = [&"ware", &"menge", &"gewicht", &"haltbar", &"charge", &"herkunft", &"kuehlung"]
const CHECKS := {
	&"ware": {"title": "Ware", "rank": 1, "rule": "Bestellschein, Lieferschein und Palette zeigen dieselbe Ware."},
	&"menge": {"title": "Menge", "rank": 1, "rule": "Bestellt, geliefert und gezählt: überall gleich viele Kisten. Eine volle Lage hat vier."},
	&"gewicht": {"title": "Gewicht", "rank": 2, "rule": "Die Waage weicht höchstens 5 kg vom Lieferschein ab."},
	&"haltbar": {"title": "Haltbar bis", "rank": 3, "rule": "Das Datum auf dem Palettenschein liegt nicht vor dem Mindestdatum."},
	&"charge": {"title": "Charge", "rank": 4, "rule": "Palettenschein und Lieferschein nennen dieselbe Charge."},
	&"herkunft": {"title": "Herkunft", "rank": 4, "rule": "Die Ware kommt aus dem bestellten Land."},
	&"kuehlung": {"title": "Kühlkette", "rank": 6, "rule": "Das Thermometer bleibt im erlaubten Bereich der Ware."},
}
## Was man an einzelnen Kisten findet und sperrt.
const CRATE_CHECKS := {
	&"faul": {"title": "Verdorbene Kisten", "rank": 1, "rule": "Verdorbene Kisten sperren. Fliegen und braune Flecken verraten sie."},
	&"fremd": {"title": "Fremde Ware", "rank": 2, "rule": "Einzelne Kisten mit anderer Ware sperren."},
	&"schmuggel": {"title": "Schmuggelware", "rank": 5,
		"rule": "Zu schwer? Dann steckt etwas in einer Kiste. Mit dem Durchleuchter suchen und sperren."},
}
## Womit eine Lieferung verdorben wird und ab welchem Rang.
const ANOMALIES := {
	&"papiere_ware": 1, &"falsche_ware": 1, &"papiere_menge": 1, &"fehlmenge": 1, &"faul": 1,
	&"fremd": 2, &"leicht": 2, &"haltbar": 3, &"charge": 4, &"herkunft": 4, &"schmuggel": 5, &"kuehlung": 6,
}
const RANKS: Array[Dictionary] = [
	{"title": "Prüfer in Ausbildung", "points": 0},
	{"title": "Wareneingangsprüfer", "points": 500},
	{"title": "Qualitätsprüfer", "points": 1500},
	{"title": "Oberprüfer", "points": 3200},
	{"title": "Chefprüfer", "points": 5600},
	{"title": "Prüfmeister", "points": 9000},
]
## Ab diesem Rang zeigt der Durchleuchter, was in einer Kiste steckt.
const SCANNER_RANK := 5

## So viele kg darf die Waage vom Lieferschein abweichen.
const TOLERANCE := 5
## Erlaubte Temperatur am Thermometer, in Grad.
const COOLING := {&"aepfel": Vector2(1, 6), &"gurken": Vector2(8, 13), &"nektarinen": Vector2(0, 4), &"zitronen": Vector2(8, 14)}
## So viele Tage muss die Ware bei Ankunft noch halten.
const KEEPS := {&"aepfel": 14, &"gurken": 5, &"nektarinen": 6, &"zitronen": 10}
const ORIGINS := {
	&"aepfel": ["Deutschland", "Italien", "Polen"],
	&"gurken": ["Spanien", "Niederlande", "Deutschland"],
	&"nektarinen": ["Spanien", "Italien", "Griechenland"],
	&"zitronen": ["Spanien", "Italien", "Türkei"],
}
const SUPPLIERS: Array[String] = ["Obsthof Sander", "Fruchtkontor Nord", "Hansen & Söhne", "Grünland eG",
		"Sonnenhang", "Mertens Frischdienst", "Vita Verde", "Alte Mühle Obst", "Kiepenkerl Frucht", "Bio-Hof Lindner"]
const LOOT: Array[String] = ["Goldbarren", "Zigaretten", "Feuerwerk", "Gartenzwerge", "Uhren", "Parfüm",
		"Kaviar", "Spielkonsolen", "Trüffel", "Münzen", "Schnaps", "ein Leguan"]

## Was der Fahrer sagt, wenn man ihn zu Recht mit der Ware zurückschickt.
const EXCUSES := {
	&"ware": "Ist doch alles Grünzeug.",
	&"menge": "Die fehlenden Kisten kommen morgen. Bestimmt.",
	&"gewicht": "Eure Waage geht falsch.",
	&"haltbar": "Das Datum ist doch nur eine Empfehlung.",
	&"charge": "Ein Zahlendreher, das kann jedem passieren.",
	&"herkunft": "Hauptsache, da scheint die Sonne.",
	&"kuehlung": "Die Kühlung lief. Meistens.",
	&"faul": "Die waren beim Einladen noch frisch.",
	&"fremd": "Die eine Kiste gibt es gratis dazu.",
	&"schmuggel": "Keine Ahnung, wie das da hineinkommt.",
}

## Besonderheiten ohne eigene Zeile im Protokoll.
const NOTES := {
	&"eilt": {"title": "Eilsendung", "rank": 2, "rule": "Steht EILT über dem Protokoll, zählt das Tempo dreifach."},
}
const EXPRESS_RANK := 2
const EXPRESS_CHANCE := 0.16
const EXPRESS_SPEED := 3

## Punkte: ein richtiges Urteil, jeder gefundene Fehler, jeder übersehene oder erfundene.
const RIGHT := 100
const FOUND := 60
const ERROR := 60
const SPEED := 50
## Je richtigem Urteil in Folge so viel mehr, bis zum Doppelten.
const STREAK := 0.1
const MAX_STREAK := 10


## Rang (ab 1) zu so vielen Punkten.
static func rank_for(points: int) -> int:
	var result := 1
	for i in RANKS.size():
		if points >= int(RANKS[i].points):
			result = i + 1
	return result


static func rank_title(rank: int) -> String:
	return RANKS[clampi(rank, 1, RANKS.size()) - 1].title


## Die Zeilen, die ein Prüfer dieses Rangs im Protokoll hat.
static func rows(rank: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for id in ROWS:
		if rank >= int(CHECKS[id].rank):
			result.append(id)
	return result


## Was mit diesem Rang neu dazukommt, als Regeltexte.
static func news(rank: int) -> PackedStringArray:
	var result: PackedStringArray = []
	for table: Dictionary in [CHECKS, CRATE_CHECKS, NOTES]:
		for id: StringName in table:
			if int(table[id].rank) == rank:
				result.append("%s: %s" % [table[id].title, table[id].rule])
	return result


## Alle Regeln, die für diesen Rang gelten: [[Titel, Text, neu]].
static func rules(rank: int) -> Array:
	var result := []
	for table: Dictionary in [CHECKS, CRATE_CHECKS, NOTES]:
		for id: StringName in table:
			if rank >= int(table[id].rank):
				result.append([table[id].title, table[id].rule, int(table[id].rank) == rank and rank > 1])
	return result


## Stimmt diese Zeile des Protokolls nicht?
static func row_fails(delivery: Delivery, row: StringName) -> bool:
	match row:
		&"ware":
			return delivery.ordered_good != delivery.noted_good or delivery.noted_good != delivery.main_good()
		&"menge":
			return delivery.ordered_count != delivery.noted_count or delivery.noted_count != delivery.crates.size()
		&"gewicht":
			return absi(delivery.weight - delivery.noted_weight) > TOLERANCE
		&"haltbar":
			return delivery.best_before < delivery.needed
		&"charge":
			return delivery.label_lot != delivery.noted_lot
		&"herkunft":
			return delivery.label_origin != delivery.ordered_origin
		&"kuehlung":
			var allowed: Vector2 = COOLING[delivery.main_good()]
			return delivery.temperature < allowed.x or delivery.temperature > allowed.y
	return false


## Muss diese Kiste gesperrt werden?
static func crate_fails(delivery: Delivery, index: int, rank: int) -> bool:
	var flaw := delivery.flaws[index]
	if flaw != &"" and rank >= int(CRATE_CHECKS[flaw].rank):
		return true
	return rank >= int(CRATE_CHECKS[&"fremd"].rank) and delivery.crates[index] != delivery.main_good()


## Alles, was ein Prüfer dieses Rangs an der Lieferung finden muss: {rows, crates}.
static func faults(delivery: Delivery, rank: int) -> Dictionary:
	var bad_rows: Array[StringName] = []
	for row in rows(rank):
		if row_fails(delivery, row):
			bad_rows.append(row)
	var bad_crates: Array[int] = []
	for index in delivery.crates.size():
		if crate_fails(delivery, index, rank):
			bad_crates.append(index)
	return {"rows": bad_rows, "crates": bad_crates}


## Vergleicht, was angestrichen und gesperrt wurde, mit dem, was wirklich nicht stimmt.
## Ohne Anstriche und Sperren ist es eine Freigabe, sonst eine Reklamation.
static func judge(delivery: Delivery, rank: int, flags: Array[StringName], marks: Array[int]) -> Dictionary:
	var truth := faults(delivery, rank)
	var result := {"released": flags.is_empty() and marks.is_empty(), "found": 0,
			"missed_rows": [], "wrong_rows": [], "missed_crates": [], "wrong_crates": []}
	for row: StringName in truth.rows:
		if row in flags:
			result.found += 1
		else:
			result.missed_rows.append(row)
	for row in flags:
		if row not in truth.rows:
			result.wrong_rows.append(row)
	for index: int in truth.crates:
		if index in marks:
			result.found += 1
		else:
			result.missed_crates.append(index)
	for index in marks:
		if index not in truth.crates:
			result.wrong_crates.append(index)
	result.errors = result.missed_rows.size() + result.wrong_rows.size() + result.missed_crates.size() + result.wrong_crates.size()
	result.correct = result.errors == 0
	result.faulty = not truth.rows.is_empty() or not truth.crates.is_empty()
	return result


## Sekunden, in denen eine Lieferung für diesen Rang gut zu schaffen ist.
static func par_time(rank: int) -> float:
	return 16.0 + 5.0 * rows(rank).size() + (8.0 if rank >= SCANNER_RANK else 0.0)


## Die Ausrede des Fahrers zum ersten Fehler der Lieferung; leer, wenn sie einwandfrei ist.
## Einzelne Kisten gehen vor: Über die redet er am liebsten.
static func excuse(delivery: Delivery, rank: int) -> String:
	var found := faults(delivery, rank)
	if not found.crates.is_empty():
		var flaw: StringName = delivery.flaws[found.crates[0]]
		return EXCUSES[flaw if flaw != &"" else &"fremd"]
	return EXCUSES[found.rows[0]] if not found.rows.is_empty() else ""


## Ein richtiges Urteil ist umso mehr wert, je mehr dafür zu prüfen war.
static func right_points(rank: int) -> int:
	return RIGHT + 15 * (rows(rank).size() - 2) + (20 if rank >= SCANNER_RANK else 0)


## Wie viel vom Tempo-Bonus nach so vielen Sekunden noch übrig ist: 1 bis 0.
static func tempo(seconds: float, rank: int) -> float:
	var par := par_time(rank)
	return clampf((par - seconds) / (par * 0.6), 0.0, 1.0)


## Punkte für ein Urteil nach so vielen Sekunden, mit so vielen richtigen davor.
static func points(result: Dictionary, seconds: float, rank: int, streak: int, express := false) -> int:
	if not result.correct:
		return FOUND * int(result.found) / 2 - ERROR * int(result.errors)
	var speed := SPEED * (EXPRESS_SPEED if express else 1) * tempo(seconds, rank)
	return roundi((right_points(rank) + FOUND * int(result.found) + speed) * (1.0 + STREAK * mini(streak, MAX_STREAK)))


## Sagt in einem Satz, was an einer Zeile nicht stimmt. Für die Auflösung nach dem Stempel.
static func explain(delivery: Delivery, row: StringName) -> String:
	match row:
		&"ware":
			if delivery.ordered_good != delivery.noted_good:
				return "Bestellt %s, Lieferschein nennt %s" % [Goods.title(delivery.ordered_good), Goods.title(delivery.noted_good)]
			return "Auf der Palette stehen %s" % Goods.title(delivery.main_good())
		&"menge":
			if delivery.ordered_count != delivery.noted_count:
				return "Bestellt %d, Lieferschein nennt %d" % [delivery.ordered_count, delivery.noted_count]
			return "Auf der Palette stehen %d Kisten" % delivery.crates.size()
		&"gewicht":
			return "Waage %d kg, Lieferschein %d kg" % [delivery.weight, delivery.noted_weight]
		&"haltbar":
			return "Haltbar nur bis %s" % Delivery.date(delivery.best_before)
		&"charge":
			return "Palettenschein nennt %s" % delivery.label_lot
		&"herkunft":
			return "Ware kommt aus %s" % delivery.label_origin
		&"kuehlung":
			return "Thermometer zeigt %s" % degrees(delivery.temperature)
	return ""


static func degrees(value: float) -> String:
	return ("%.1f °C" % value).replace(".", ",")


## Was das Protokoll in dieser Zeile fordert: [[Quelle, Wert], ...], ein oder zwei Einträge.
static func wanted(delivery: Delivery, row: StringName) -> Array:
	match row:
		&"ware":
			return [["Bestellt", Goods.title(delivery.ordered_good)], ["Lieferschein", Goods.title(delivery.noted_good)]]
		&"menge":
			return [["Bestellt", "%d Kisten" % delivery.ordered_count], ["Lieferschein", "%d Kisten" % delivery.noted_count]]
		&"gewicht":
			return [["Lieferschein", "%d kg" % delivery.noted_weight], ["Erlaubt", "± %d kg" % TOLERANCE]]
		&"haltbar":
			return [["Mindestens bis", Delivery.date(delivery.needed)]]
		&"charge":
			return [["Lieferschein", delivery.noted_lot]]
		&"herkunft":
			return [["Bestellt", delivery.ordered_origin]]
		&"kuehlung":
			var allowed: Vector2 = COOLING[delivery.main_good()]
			return [["Erlaubt", "%d bis %d °C" % [allowed.x, allowed.y]]]
	return []


## Würfelt eine Lieferung für diesen Rang. `forced`: genau diese Abweichungen statt gewürfelter
## (leer = einwandfrei); ohne Angabe entscheidet der Zufall.
static func generate(rng: RandomNumberGenerator, rank: int, number: int, day: int, forced: Variant = null, grade := 0) -> Delivery:
	var delivery := Delivery.new()
	delivery.number = number
	delivery.supplier = SUPPLIERS[rng.randi_range(0, SUPPLIERS.size() - 1)]
	var goods := Goods.CATALOG.keys()
	var good: StringName = goods[rng.randi_range(0, goods.size() - 1)]
	# Meist gerade Zahlen: Die oberste Lage ist oft nicht voll, also muss man wirklich zählen.
	var count := rng.randi_range(4, 10) * 2
	if rng.randf() < 0.25:
		count -= 1
	var origins: Array = ORIGINS[good]
	delivery.ordered_good = good
	delivery.ordered_count = count
	delivery.ordered_origin = origins[rng.randi_range(0, origins.size() - 1)]
	delivery.noted_good = good
	delivery.noted_count = count
	delivery.noted_lot = "L-%05d" % rng.randi_range(10000, 99999)
	delivery.label_lot = delivery.noted_lot
	delivery.label_origin = delivery.ordered_origin
	delivery.needed = day + int(KEEPS[good])
	delivery.best_before = delivery.needed + rng.randi_range(1, 12)

	var chosen: Array[StringName] = []
	if forced == null:
		chosen = _draw_anomalies(rng, rank, grade)
	else:
		chosen.assign(forced)
	delivery.anomalies = chosen
	var loaded := good
	var load_count := count
	var extra := 0
	# Erst die Papiere, dann die Ladung, dann einzelne Kisten.
	if &"papiere_ware" in chosen:
		delivery.noted_good = _other(rng, goods, good)
		loaded = delivery.noted_good
	if &"papiere_menge" in chosen:
		delivery.noted_count = clampi(count + (-1 if rng.randf() < 0.7 else 1) * rng.randi_range(1, 4), 4, Pallet.MAX_CRATES)
		if delivery.noted_count == count:
			delivery.noted_count = count - 2
		load_count = delivery.noted_count
	if &"falsche_ware" in chosen:
		loaded = _other(rng, goods, loaded)
	if &"fehlmenge" in chosen:
		load_count = maxi(load_count - rng.randi_range(1, 3), 4)
	for i in load_count:
		delivery.crates.append(loaded)
		delivery.flaws.append(&"")
	if &"fremd" in chosen:
		# Auf kleinen Paletten nur eine: Sonst wäre unklar, welche Ware die eigentliche ist.
		var stranger: StringName = _other(rng, goods, loaded)
		for index: int in _pick(rng, load_count, rng.randi_range(1, 2) if load_count >= 8 else 1):
			delivery.crates[index] = stranger
	if &"faul" in chosen:
		for index: int in _pick(rng, load_count, mini(rng.randi_range(1, 3), load_count - 2)):
			delivery.flaws[index] = &"faul"
	if &"schmuggel" in chosen:
		var free := range(load_count).filter(func(index: int) -> bool: return delivery.flaws[index] == &"")
		delivery.flaws[free[rng.randi_range(0, free.size() - 1)]] = &"schmuggel"
		delivery.loot = LOOT[rng.randi_range(0, LOOT.size() - 1)]
		# Schwer genug, dass die Waage auch dann ausschlägt, wenn fremde Kisten etwas leichter sind.
		extra += rng.randi_range(12, 20)
	if &"leicht" in chosen:
		extra -= rng.randi_range(12, 28)
	if &"haltbar" in chosen:
		delivery.best_before = delivery.needed - rng.randi_range(1, 9)
	if &"charge" in chosen:
		delivery.label_lot = _garbled(rng, delivery.noted_lot)
	if &"herkunft" in chosen:
		delivery.label_origin = _other(rng, ORIGINS[delivery.main_good()], delivery.ordered_origin)
	delivery.noted_weight = Delivery.PALLET_WEIGHT + delivery.noted_count * int(Delivery.CRATE_WEIGHT[delivery.noted_good])
	delivery.weight = delivery.plain_weight() + extra
	var allowed: Vector2 = COOLING[delivery.main_good()]
	delivery.temperature = snappedf(rng.randf_range(allowed.x + 0.3, allowed.y - 0.3), 0.1)
	if &"kuehlung" in chosen:
		delivery.temperature = snappedf(allowed.y + rng.randf_range(0.6, 6.0), 0.1)
	delivery.express = forced == null and rank >= EXPRESS_RANK and rng.randf() < EXPRESS_CHANCE
	return delivery


## Gut die Hälfte der Lieferungen hat etwas; mit dem Rang kommt öfter ein zweiter Fehler dazu.
static func _draw_anomalies(rng: RandomNumberGenerator, rank: int, grade := 0) -> Array[StringName]:
	var result: Array[StringName] = []
	if rng.randf() > 0.58:
		return result
	var pool: Array[StringName] = []
	for id: StringName in ANOMALIES:
		if rank >= int(ANOMALIES[id]):
			pool.append(id)
	var wanted_count := 1
	if rank >= 3 and rng.randf() < minf(0.12 + 0.04 * rank + 0.06 * grade, 0.75):
		wanted_count = 2
		# Der Meister bekommt mit jedem Grad öfter drei Fehler auf einmal.
		if rng.randf() < minf(0.08 * grade, 0.4):
			wanted_count = 3
	while result.size() < wanted_count and not pool.is_empty():
		var id: StringName = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		if _fits(id, result):
			result.append(id)
	return result


## Manche Fehler heben sich auf oder machen einander unlesbar.
static func _fits(id: StringName, others: Array[StringName]) -> bool:
	const CLASHES: Array[Array] = [[&"papiere_ware", &"falsche_ware"], [&"papiere_menge", &"fehlmenge"],
			[&"leicht", &"schmuggel"], [&"fehlmenge", &"schmuggel"], [&"falsche_ware", &"schmuggel"], [&"fremd", &"falsche_ware"], [&"fremd", &"papiere_ware"]]
	for pair in CLASHES:
		if id in pair and others.any(func(other: StringName) -> bool: return other in pair):
			return false
	return true


static func _other(rng: RandomNumberGenerator, choices: Array, not_this: Variant) -> Variant:
	var rest := choices.filter(func(choice: Variant) -> bool: return choice != not_this)
	return rest[rng.randi_range(0, rest.size() - 1)]


## `amount` verschiedene Plätze aus `count`.
static func _pick(rng: RandomNumberGenerator, count: int, amount: int) -> Array:
	var all := range(count)
	var result := []
	while result.size() < amount and not all.is_empty():
		result.append(all.pop_at(rng.randi_range(0, all.size() - 1)))
	return result


## Fast dieselbe Charge: zwei Ziffern vertauscht oder eine verändert.
static func _garbled(rng: RandomNumberGenerator, lot: String) -> String:
	var digits := lot.substr(2)
	for attempt in 8:
		var at := rng.randi_range(0, digits.length() - 2)
		if digits[at] != digits[at + 1]:
			return "L-" + digits.substr(0, at) + digits[at + 1] + digits[at] + digits.substr(at + 2)
	var place := rng.randi_range(0, digits.length() - 1)
	var changed := (int(digits[place]) + rng.randi_range(1, 8)) % 10
	return "L-" + digits.substr(0, place) + str(changed) + digits.substr(place + 1)
