extends RefCounted
## Rechnet Spielstunden ohne Grafik durch: echter Fortschritt (Progress), echte Aufträge (Order), echte Preise
## und Löhne (Balance). Nur wie schnell und wie sauber jemand arbeitet, ist angenommen, siehe PLAYERS.
## Aufruf mit Bericht: tools/curve.gd. Ein Test hält damit die Kurve bis Stunde 15 fest.

## Angenommene Spielertypen.
## order: Sekunden je eigenem Auftrag ohne Ausbau, vom Holen der Palette bis zum Tor. Der Bot misst 54 s im
## eingerichteten Lager ohne Umwege; Menschen schauen, planen und verfahren sich.
## store: Sekunden je selbst eingelagerter Palette. idle: Anteil der Zeit für Planung, Laden und Umsehen.
## around: Sekunden je Arbeitstag vor und nach der Schicht, also Umziehen, Ansage, Heimweg und Bilanz.
## haste, clean, precise, rush, call: Anteil der Gelegenheiten, die gelingen. keep: Anteil der Aufträge, bei
## denen die Serie hält. quirk: Anteil der Besonderheiten, die auf der leichtesten Stufe gelingen.
const PLAYERS := {
	&"ruhig": {"order": 150.0, "store": 60.0, "idle": 0.35, "haste": 0.15, "clean": 0.5, "precise": 0.1, "rush": 0.4, "call": 0.2, "keep": 0.3, "quirk": 0.5, "save": 1.6, "around": 170.0},
	&"normal": {"order": 95.0, "store": 40.0, "idle": 0.25, "haste": 0.35, "clean": 0.7, "precise": 0.25, "rush": 0.7, "call": 0.5, "keep": 0.65, "quirk": 0.7, "save": 1.3, "around": 130.0},
	&"geuebt": {"order": 62.0, "store": 28.0, "idle": 0.12, "haste": 0.6, "clean": 0.9, "precise": 0.5, "rush": 0.9, "call": 0.8, "keep": 0.9, "quirk": 0.85, "save": 1.1, "around": 60.0},
	# Nur zum Abgleich mit tools/play_first_order.gd: Der packt und fährt, kauft aber nichts und lagert nichts ein.
	&"bot": {"order": 54.0, "store": 0.0, "idle": 0.0, "haste": 0.75, "clean": 1.0, "precise": 0.0, "rush": 1.0, "call": 0.0, "keep": 1.0, "quirk": 0.0, "save": INF, "around": 0.0},
}
## Woraus die Zeit für einen Auftrag besteht. Fahren wird mit Motoren kürzer, Gehen mit Schuhen, Greifen mit dem Tragegurt.
const DRIVING := 0.45
## Ein zweiter Stapel leerer Paletten steht zwischen den Toren: gemessen 57,0 statt 60,3 s je Auftrag.
const SECOND_STACK := 57.0 / 60.3
const WALKING := 0.3
## So viel der gemessenen Arbeit an der ersten Palette entfällt auf den Weg: Mit jeder Halle wird er länger.
## Gemessen mit tools/play_long.gd: Trotz Motoren und Schuhen blieb es in drei Läufen über zwei Stunden bei 100 bis 130 s.
const LONGER_WAY := 0.15
## Mehr Aufträge je Sekunde schafft das Personal nicht: Der Wareneingang steht voll, bis jemand einlagert.
## Gemessen mit tools/play_long.gd gerechnet, vier Läufe über fünf Stunden: ab vier Leuten im Schnitt 24 je Schicht.
const SUPPLY := 24.0 / 600.0
## So viel mehr schaffen je ein Staplerfahrer und ein BT-Fahrer zusammen: 14 s Handgriffe und 20 m hin und zurück mit 2,2 m/s
## (Balance.FLOW_HANDLING, FLOW_SPEED) sind gut 32 s je Palette. Gerechnet, nicht vom Bot gemessen.
const SUPPLY_PER_PAIR := 1.0 / 32.0
## So viele Paletten lagert man je eigenem Auftrag höchstens ein, sobald Leute mitpacken. Gemessen: 8 bis 9 je Schicht.
const STORING_MOST := 3
## Was man sich neben den Ausbauten einmal anschafft: Preis und ab welcher Lagerstufe der Spieler daran denkt.
const EXTRAS: Array[Dictionary] = [
	{"id": &"ameise", "price": Balance.PALLET_JACK.price, "level": 1},
	{"id": &"lange_ameise", "price": 3500, "level": 5},
	{"id": &"grosser_bt", "price": Balance.LONG_JACK.price, "level": 8},
]
## So viele Minuten spart man höchstens auf einen neuen Bereich.
const SAVES_FOR := 12.0
## Diesen Teil der Kasse gibt man dabei trotzdem für Kleines aus.
const SMALL_CHANGE := 0.15
## So viel länger dauert eine Palette mit der Hand-Ameise.
const HAND_JACK := 1.35
## Wer an der knappsten Stelle hilft, in der Reihenfolge, in der man es versucht.
const HELP := {
	&"packen": [&"kommi_doppel", &"kuehl_profi", &"personal", &"kommi_hand"], &"stapler": [&"fahrer_stapler"],
	&"bt": [&"fahrer_bt"], &"platz": [&"gang", &"obst", &"aktuell"], &"kunden": [&"auftraege"],
}
## Vorschläge, die es im Spiel nicht gibt, nur zum Durchrechnen mit curve.gd probe=<Name>. Je Standort einmal zu kaufen.
## store: so viel vom eigenen Einlagern fällt weg. supply: so viel mehr schafft das Personal.
## Tor: Obergrenze, 77 statt 56 bei immer leerem Wareneingang.
const TRIALS := {
	&"tor3": {"price": 250000, "level": 16, "store": 0.0, "supply": 77.0 / 56.0},
}
## Dasselbe für den ersten Gabelstaplerfahrer (Stower, früher der Ausbau „Einlagerer“), in der alten Halle gemessen mit play_long.gd ab=1.6 typ=normal gerechnet:
## in je sechs Schichten im Schnitt 49 statt 27 Aufträge des Personals. store ist angenommen.
const STOWER := {"store": 0.8, "supply": 1.8}
## Ausbauten, die nur beim Selberarbeiten helfen: Der Kaufberater kann sie nicht bewerten. Gekauft wird,
## was höchstens diesen Anteil des Geldes kostet.
const HANDY := 0.3
## Jede schwerere Fassung einer Besonderheit gelingt so viel seltener.
const HARDER := 0.85

## So viele verschiedene Aufträge, bevor sie sich wiederholen.
const DRAWN := 60

var progress := Progress.new()
var rng := RandomNumberGenerator.new()
var money := float(Balance.START_MONEY)
## Gespielte Sekunden.
var time := 0.0
## Neues: {time, id, kind}. "gross" sieht oder spielt sich anders und kommt zum ersten Mal, "stempel" ist ein Rekord oder ein zufriedener seltener Kunde, "koennen" verlangt mehr
## vom Spieler, "zahl" ist nur eine Stufe mehr von Bekanntem.
var news: Array[Dictionary] = []
## Je volle Stunde: {money, income, level, stars, bought}.
var hours: Array[Dictionary] = []
var own_orders := 0
var own_pay := 0.0
var wages := 0.0
var _shopped := 0.0
var staff_orders := 0

var _type: Dictionary
var _seen := {}
var _extras := 0
var player := &""
var _drawn: Array[Order] = []
## Der Vorschlag, der mitgerechnet wird (TRIALS), und ob er an diesem Standort schon steht.
var trial := {}
var _has_trial := false
## Sekunden der laufenden Schicht und die Zähler von heute Morgen, für die Tagesrekorde.
var _shift := 0.0
var _morning := {}
var _number := 0
var _due := 0.0
var _earned_hour := 0.0
var _rates: Array[float] = []
var _hot := &""
var _rush_left := Balance.RUSH_PAUSE.x
## Aufträge mit gemessener Zeit an diesem Standort.
var _timed := 0


func _init(who: StringName, seed_value := 1) -> void:
	player = who
	_type = PLAYERS[player]
	rng.seed = seed_value
	Hall.express = false
	progress.goal_reached.connect(func(goal: Dictionary) -> void:
		money += goal.reward
		if not goal.has("task") and not goal.has("fresh"):
			_note("ziel " + goal.text, &"gross"))
	progress.leveled.connect(func(level: int) -> void:
		_note("stufe %d" % level, &"zahl")
		for fitting: Dictionary in Fittings.LIST:
			if fitting.level == level:
				_note("halle " + fitting.name, &"gross"))
	progress.milestone_reached.connect(func(id: StringName, tier: int) -> void: _note("meilenstein %s %d" % [id, tier], &"zahl"))
	progress.variety.start(seed_value)
	progress.variety.appeared.connect(func(id: StringName) -> void: _note("besonders %s" % id, &"koennen"))
	progress.variety.grade_reached.connect(func(id: StringName, grade: int) -> void: _note("besonders %s Stufe %d" % [id, grade + 1], &"koennen"))
	progress.variety.day_began.connect(func(id: StringName) -> void:
		time += float(_type.around)
		if id != &"normal":
			_note("tag %s" % id, &"koennen"))
	progress.good_leveled.connect(func(good: StringName, level: int) -> void: _note("ware %s %d" % [good, level], &"zahl"))


## Rechnet bis zu so vielen Stunden.
func run(until: float) -> void:
	while time < until * 3600.0:
		Site.current = progress.site
		Goods.level = progress.level
		_cycle()
	Site.current = 0
	Goods.level = 1
	Variety.guest = -1


## Der Arbeitstag dauert auch hier eine Schicht. Am Ende zählt der Tagesrekord, am Morgen wählt man den nächsten Tag.
func _pass_day(span: float) -> void:
	_shift += span
	if _shift < Balance.DAY_LENGTH:
		return
	_shift -= Balance.DAY_LENGTH
	var variety := progress.variety
	var now := {&"own": progress.stat(&"own"), &"clean": progress.stat(&"clean"), &"quirks": variety.total()}
	var counted := {}
	for id: StringName in now:
		counted[id] = now[id] - int(_morning.get(id, 0))
	for score in variety.score(counted):
		for at in range(score.medals - score.fresh, score.medals):
			_note("rekord %s %d" % [score.day, at], &"stempel")
	_morning = now
	while progress.at_evening and progress.raise_level():
		pass
	variety.next_day(_choose_day())


## Erst, was man noch nicht kennt, dann, wo am meisten Marken fehlen.
func _choose_day() -> StringName:
	var variety := progress.variety
	var days := Briefing.days(variety, variety.day + 1)
	var missing := func(id: StringName) -> int: return DayRecords.medals(id, variety.records.get(id, 0)) if variety.seen.has(id) else -1
	var best := days[0]
	for id in days:
		if missing.call(id) < missing.call(best):
			best = id
	return best


## Der längste Abstand zwischen zwei Neuigkeiten dieser Arten bis zur Stunde, in Minuten, und wann er beginnt.
func longest_gap(kinds: Array, until: float, since := 0.0) -> Dictionary:
	var last := since * 3600.0
	var result := {"minutes": 0.0, "from": since}
	var marks := news.filter(func(entry: Dictionary) -> bool: return entry.kind in kinds and entry.time >= since * 3600.0 and entry.time <= until * 3600.0).map(func(entry: Dictionary) -> float: return entry.time)
	marks.append(until * 3600.0)
	for at: float in marks:
		if (at - last) / 60.0 > result.minutes:
			result = {"minutes": (at - last) / 60.0, "from": last / 3600.0}
		last = at
	return result


func count_news(kinds: Array, from: float, to: float) -> int:
	return news.filter(func(entry: Dictionary) -> bool: return entry.kind in kinds and entry.time >= from * 3600.0 and entry.time < to * 3600.0).size()


## Wann das letzte Mal etwas dieser Art kam, in Stunden.
func last_news(kinds: Array) -> float:
	var result := 0.0
	for entry in news:
		if entry.kind in kinds:
			result = entry.time / 3600.0
	return result


func income_per_minute() -> float:
	var sum := 0.0
	for rate in _rates:
		sum += rate
	return sum / maxi(_rates.size(), 1) * 60.0


## So lange packt dieser Spielertyp an einem Auftrag, mit allem, was er ausgebaut hat.
static func packing_time(who: StringName, now: Progress, halls: int) -> float:
	return PLAYERS[who].order * SECOND_STACK * (DRIVING / now.drive_factor() + WALKING / now.walk_factor()
			+ (1.0 - DRIVING - WALKING) / (1.0 + 0.25 * now.count(&"tragen"))) * (1.0 + LONGER_WAY * halls)


## Ein eigener Auftrag samt allem, was währenddessen nebenher läuft.
func _cycle() -> void:
	var packing := packing_time(player, progress, progress.count(&"gang")) * (HAND_JACK if _extras == 0 else 1.0)
	var storing: float = float(_type.store) / lerpf(1.0, progress.drive_factor(&"stapler") * progress.fork_factor(&"stapler"), 0.5)
	var pallets := clampi(progress.count(&"personal"), 1, STORING_MOST)
	storing *= pallets
	if progress.count(&"fahrer_stapler"):
		storing *= 1.0 - float(STOWER.store)
	if _has_trial:
		storing *= 1.0 - float(trial.store)
	var span := (packing + storing) / (1.0 - float(_type.idle))
	# Mehr als hereinkommt, kann niemand verladen.
	span = maxf(span, progress.order_interval() if progress.count(&"personal") == 0 else 0.0)
	if _type.store == 0.0:
		span = packing
	var before := money
	time += span
	_pass_day(span)
	var due := progress.wages_due(roundi(money), span / Balance.DAY_LENGTH)
	money -= due
	wages += due
	_own_order(span)
	for i in pallets if _type.store > 0.0 else 0:
		_store_pallet()
	_staff(span)
	var passive := progress.passive_income() * span
	if passive > 0.0:
		money += passive
		progress.earn(roundi(passive))
	for i in 4:
		progress.check_goal()
		progress.check_milestones()
	_rates.append((money - before) / span)
	if _rates.size() > 30:
		_rates.pop_front()
	_earned_hour += money - before
	_shop()
	_maybe_move()
	if time >= (hours.size() + 1) * 3600.0:
		hours.append({"money": money, "income": _earned_hour, "level": progress.level, "stars": progress.stars, "bought": progress.stats[&"bought"]})
		_earned_hour = 0.0


func _order() -> Order:
	_number += 1
	# Gefragte Ware: So lange sie es ist, steckt sie in jedem neuen Auftrag.
	_hot = &""
	if progress.stat(&"shipped") >= 3 and rng.randf() < Balance.DEMAND_TIME / (Balance.DEMAND_TIME + _middle(Balance.DEMAND_PAUSE)):
		_hot = Goods.CATALOG.keys()[rng.randi_range(0, Goods.CATALOG.size() - 1)]
	# Regalware so auszudenken, dass sie aufgeht, dauert: Ist die Anlaufzeit vorbei, kehren frühere Aufträge wieder.
	var before := _drawn.filter(func(old: Order) -> bool: return _hot == &"" or old.lines.has(_hot)) if _drawn.size() >= DRAWN else []
	if before:
		return _again(before[rng.randi_range(0, before.size() - 1)])
	var order := Order.random(_number, rng, _hot)
	if _number > maxi(Balance.GROWTH_ORDERS, Balance.MORE_KINDS_FROM):
		_drawn.append(_again(order))
	return order


func _again(order: Order) -> Order:
	var result := Order.new()
	result.number = _number
	result.lane = order.lane
	result.lines = order.lines.duplicate()
	result.reward = order.reward
	return result


func _middle(span: Vector2) -> float:
	return (span.x + span.y) / 2.0


## Grundlohn mit Warenkunde, Regen und Boni, wie Game.reward_for.
func _base(order: Order) -> float:
	var known := 0
	for good: StringName in order.lines:
		known += order.extra_for(good, progress.good_factor(good))
	var hot := order.extra_for(_hot, Balance.DEMAND_FACTOR) * (Balance.PROMO_PAY if progress.count(&"aktuell") else 1.0) * progress.good_factor(_hot) if _hot else 0.0
	var rain := _middle(Balance.RAIN_LENGTH) / (_middle(Balance.RAIN_LENGTH) + _middle(Balance.RAIN_PAUSE))
	return (order.reward + known + hot) * progress.income_factor() * (1.0 + rain * (Balance.RAIN_PAY - 1.0))


func _buy_goods(order: Order) -> void:
	for good: StringName in order.lines:
		money -= Goods.buy(good) * order.lines[good] * progress.buy_factor() * progress.variety.effect(&"buy")
		progress.sell(good, roundi(Goods.in_crates(good, order.lines[good])))


## Der laufende eigene Auftrag und alle fertigen: Zeit, Stufe, Paletten, Lohn, Dauer in Sekunden.
var _job_left := 0
var _job_size := 1
var _job_pay := 0.0
var _job_from := 0.0
var jobs: Array[Dictionary] = []
## Wann es eigenes Geld gab, eilige eingeschlossen, und wann jede Lagerstufe erreicht war.
var payouts: Array[float] = []
var level_at := {}


func _own_order(seconds: float) -> void:
	if not level_at.has(progress.level):
		level_at[progress.level] = time
	var order := _order()
	var quirk := _quirk_pay(order)
	progress.streak = progress.streak + 1 if rng.randf() < float(_type.keep) else 1
	progress.streak_left = Balance.STREAK_TIME
	var pay := _base(order) * progress.streak_factor() * quirk * progress.variety.effect(&"own")
	# Die Pausen dazwischen laufen nach der Uhr: Wer langsamer packt, trifft öfter auf einen eiligen.
	_rush_left -= seconds * progress.variety.effect(&"rush")
	var rush := _rush_left <= 0.0 and progress.stat(&"shipped") >= 2
	if rush:
		_rush_left = rng.randf_range(Balance.RUSH_PAUSE.x, Balance.RUSH_PAUSE.y)
	var hurried := rush and rng.randf() < float(_type.rush)
	if hurried:
		pay *= Balance.RUSH_FACTOR
		progress.stats[&"rushed"] += 1
	elif rng.randf() < minf(seconds / Balance.CALL_PAUSE, 1.0) * float(_type.call):
		pay *= Balance.CALL_FACTOR
	# Neue Bestzeiten werden selten, je öfter man schon gemessen hat; nach einem Umzug beginnt das von vorn.
	_timed += 1
	if _timed > 1 and rng.randf() < 1.0 / _timed:
		pay *= Balance.HASTE[0].factor * progress.variety.effect(&"haste")
	elif _timed > 1 and rng.randf() < float(_type.haste):
		pay *= Balance.HASTE[1].factor * progress.variety.effect(&"haste")
	if rng.randf() < float(_type.clean):
		pay *= Balance.CLEAN_FACTOR * progress.variety.effect(&"clean")
		progress.stats[&"clean"] += 1
	pay *= progress.practice_factor("Ameise")
	progress.drive("Ameise", 45.0)
	progress.stats[&"driven"] += 90
	# Sieben Griffe, jeder in der Folge zahlt einen Euro mehr.
	pay += Balance.GRIP_PAY * 28.0 * progress.income_factor()
	progress.stats[&"gripped"] += order.sold()
	_buy_goods(order)
	own_orders += 1
	# Bezahlt wird der ganze Auftrag, wenn seine letzte Palette dasteht.
	if hurried:
		# Ein eiliger kommt zwischendurch dran und zahlt gleich, der große wartet so lange.
		own_pay += pay
		progress.ship(order.sold(), roundi(pay * (1.0 + _truck())), true)
		money += pay * (1.0 + _truck())
		payouts.append(time)
		return
	if _job_left == 0:
		_job_size = 1 if own_orders == 1 else Order.job_size(progress.level, rng)
		# Wer absieht, dass der große heute nicht mehr fertig wird, nimmt den kleineren.
		var since: float = time - (payouts.back() if payouts else 0.0)
		if own_orders > 1 and (rng.randf() < 0.33 or since + _job_size * seconds > Balance.DAY_LENGTH * 1.3):
			_job_size = Order.small_job(progress.level, seconds)
		_job_left = _job_size
		_job_pay = 0.0
		_job_from = time - seconds
	pay *= 1.0 + Balance.JOB_BONUS[_job_size]
	own_pay += pay
	_job_pay += pay * (1.0 + _truck(_job_size))
	_job_left -= 1
	progress.ship(order.sold(), roundi(pay * (1.0 + _truck(_job_size))) if _job_left == 0 else 0, true)
	if _job_left == 0:
		progress.earn(roundi(_job_pay - pay * (1.0 + _truck(_job_size))))
		money += _job_pay
		payouts.append(time)
		jobs.append({"time": time, "level": progress.level, "size": _job_size, "pay": _job_pay, "seconds": time - _job_from})


## Der Lkw fährt nach jedem Auftrag ab, meist nicht ganz voll. Eilige Paletten fahren bei einem anderen mit.
func _truck(size := 1) -> float:
	return Balance.FULL_TRUCK * minf((size + 0.5) / Truck.CAPACITY, 1.0) * progress.variety.effect(&"truck")


## Kommt eine Besonderheit, und gelingt sie? Je schwerer, desto seltener.
func _quirk_pay(order: Order) -> float:
	var result := 1.0
	# Kühlaufträge zahlen mehr, sobald es die Kühle gibt (Order.mix).
	if progress.count(&"kuehle") and rng.randf() < Balance.COOL_SHARE:
		result = Balance.COOL_PAY
	if progress.variety.dress_rare(order, progress.stat(&"own")):
		return result * _rare_pay(order)
	var known := progress.variety.seen.keys()
	progress.variety.dress(order, progress.stats[&"own"])
	for id: StringName in progress.variety.seen.keys():
		if id not in known and "+" in String(id):
			_note("verbunden %s" % id, &"koennen")
	for quirk in order.quirks:
		if rng.randf() < float(_type.quirk) * pow(HARDER, quirk.grade):
			# Kür: Jede Stufe darüber gelingt seltener, versucht wird sie immer.
			var at := quirk.grade
			while at < quirk.reach and rng.randf() < float(_type.quirk) * HARDER:
				at += 1
			var factor: float = Variety.QUIRKS[quirk.id].pay[at]
			result *= 1.0 + (factor - 1.0) * (2.0 if quirk.id == &"paar" else 1.0)
			progress.variety.succeed(quirk.id, at)
	return result


## Beim seltenen Kunden muss alles zugleich gelingen. Einzelnes zahlt trotzdem.
func _rare_pay(order: Order) -> float:
	var result := 1.0
	var also: StringName = Rarities.LIST[order.rare].get("also", &"")
	var whole := also == &"" or rng.randf() < float(_type[also])
	for quirk in order.quirks:
		if rng.randf() < float(_type.quirk) * pow(HARDER, quirk.grade):
			result *= Variety.QUIRKS[quirk.id].pay[quirk.grade]
			progress.variety.succeed(quirk.id, quirk.grade)
		else:
			whole = false
	if whole:
		result *= Balance.RARE_PAY[order.rare_tier]
		progress.variety.win_rare(order.rare, order.rare_tier)
		_note("kunde %s %d" % [order.rare, order.rare_tier], &"stempel")
	return result


func _store_pallet() -> void:
	var precise := rng.randf() < float(_type.precise)
	var pay := roundi(Balance.STORE_PAY * progress.variety.effect(&"store") * (2.0 if precise else 1.0) * progress.practice_factor("Gabelstapler") * progress.income_factor())
	progress.drive("Gabelstapler", 25.0)
	progress.stats[&"stored"] += 1
	progress.stats[&"precise"] += int(precise)
	money += pay
	progress.earn(pay)


## Was das Personal in dieser Zeit schafft: höchstens, was es packen kann, und höchstens, was hereinkommt.
func _staff(span: float) -> void:
	var people := progress.count(&"personal")
	var links := progress.chain()
	links.erase(&"kunden")
	if links[&"packen"] <= 0.0:
		return
	var pace: float = links.values().min()
	_due += maxf(minf(span * pace * progress.variety.effect(&"staff") / progress.work_time(),
			span * minf(1.0 / (progress.order_interval() * progress.variety.effect(&"interval")), _supply() * (float(trial.supply) if _has_trial else 1.0) * (float(STOWER.supply) if progress.count(&"fahrer_stapler") else 1.0)) - 1.0), 0.0)
	while _due >= 1.0:
		_due -= 1.0
		var order := _order()
		_buy_goods(order)
		var size := Order.job_size(progress.level, rng)
		var pay := _base(order) * (1.0 + _truck(size)) * (1.0 + Balance.JOB_BONUS[size])
		# Kühlware packen nur die Spezialisten.
		if rng.randf() < progress.count(&"kuehl_profi") / links[&"packen"]:
			pay *= Balance.COOL_PAY
		money += pay
		# Eine Palette hinaus heißt eine leere im Lager: Ihren Karton kauft die Pappresse an.
		if progress.count(&"presse"):
			var cardboard := maxi(roundi(Progress.USUAL_PROFIT * progress.income_factor() * Balance.PRESS_PAY), 1)
			money += cardboard
			progress.earn(cardboard)
		progress.ship(order.sold(), roundi(pay), false)
		if people:
			progress.train(rng.randi_range(0, people - 1), 1)
		staff_orders += 1


func _shop() -> void:
	if is_inf(_type.save):
		return
	if _extras < EXTRAS.size() and progress.level >= EXTRAS[_extras].level and money >= EXTRAS[_extras].price * (2.0 if _extras else 1.1):
		money -= EXTRAS[_extras].price
		_note("anschaffung %s" % EXTRAS[_extras].id, &"gross")
		_extras += 1
	if trial and not _has_trial and progress.level >= int(trial.level) and money >= float(trial.price) * float(_type.save):
		money -= trial.price
		_has_trial = true
		_note("vorschlag", &"gross")
	if _extras == 0:
		# Erst Gang 1, dann die Ameise zum Mitfahren, dann alles andere.
		if progress.count(&"gang") == 0 and progress.stat(&"shipped") > 0 and money >= progress.price(&"gang"):
			_acquire(&"gang")
		return
	_shop_zones()
	# Wer auf Großes spart, nimmt Kleines trotzdem mit.
	var saving := _saves_up()
	# Einen Ausbau je Minute, mindestens fünf je Auftrag: Wer länger packt, sitzt danach nicht auf vollem Konto.
	var clicks := maxi(5, int((time - _shopped) / 60.0))
	_shopped = time
	for i in clicks:
		var id := wish(progress, money * SMALL_CHANGE, _type.save, _seen, income_per_minute() / 60.0, _extras >= 2) if saving else _wish()
		if id == &"" or money * (SMALL_CHANGE if saving else 1.0) < progress.price(id) * float(_type.save):
			return
		money -= progress.price(id)
		progress.add(id)
		if id == &"tor":
			Hall.express = true
		_note("ausbau %s" % id, &"gross")
		_note("ausbau %s %d" % [id, progress.count(id)], &"zahl")


## Bereiche und Rollen: Neues, sobald es bequem geht, sonst Hilfe an der knappsten Stelle.
func _shop_zones() -> void:
	for i in 8:
		var id := next_zone(progress, money, _type.save, income_per_minute())
		if id == &"":
			return
		_acquire(id)


func _saves_up() -> bool:
	return saves_up(progress, money, _type.save, income_per_minute())


## Der nächste Bereich oder die nächste Rolle, leer, wenn gerade nichts passt. Auch für den Bot.
static func next_zone(progress: Progress, money: float, save: float, per_minute: float) -> StringName:
	for table: Dictionary in [Balance.ZONES, Balance.ROLES]:
		for id: StringName in table:
			if (progress.count(id) == 0 or id == &"gang") and progress.is_open(id) and money >= progress.price(id) * save:
				return id
	if saves_up(progress, money, save, per_minute):
		return &""
	for id: StringName in HELP[progress.bottleneck()]:
		if progress.is_open(id) and money >= progress.price(id) * save:
			return id
	return &""


## Auf einen neuen Bereich spart man, wenn er in ein paar Minuten zu haben ist.
static func saves_up(progress: Progress, money: float, save: float, per_minute: float) -> bool:
	for id: StringName in Balance.ZONES:
		if progress.is_open(id) and (progress.count(id) == 0 or id == &"gang"):
			var short := progress.price(id) * save - money
			if short > 0.0 and short < per_minute * SAVES_FOR:
				return true
	return false


func _acquire(id: StringName) -> void:
	money -= progress.price(id)
	progress.add(id)
	_note("bereich %s" % id, &"gross")
	if Balance.ZONES.has(id):
		_note("bereich %s %d" % [id, progress.count(id)], &"gross")
	else:
		_note("rolle %s %d" % [id, progress.count(id)], &"zahl")


## Neues zuerst, sonst der Rat des Kaufberaters, dazwischen Handliches.
func _wish() -> StringName:
	return wish(progress, money, _type.save, _seen, income_per_minute() / 60.0, _extras >= 2)


## Für den BT kauft niemand etwas, bevor er einen hat.
## Auch für den Bot, der dieselben Stunden wirklich spielt (tools/play_long.gd): Beide kaufen gleich ein.
static func wish(progress: Progress, money: float, save: float, seen: Dictionary, per_second: float, has_bt := true) -> StringName:
	for id: StringName in Progress.UPGRADES:
		if progress.is_open(id) and (has_bt or Balance.UPGRADES[id].area != &"bt") and not seen.has("ausbau %s" % id) and progress.price(id) * save <= money:
			return id
	for id: StringName in [&"tragen", &"ameise_tempo", &"schuhe", &"stapler_hub", &"griff", &"stapler_tempo", &"ruf", &"serie", &"ameise_hub", &"rad_tempo", &"ansporn", &"sprint", &"rutschen", &"ameise_kurve", &"stapler_last", &"bt_tempo", &"bt_hub", &"bt_zug", &"sichern", &"leitstand"]:
		if progress.is_open(id) and (has_bt or Balance.UPGRADES[id].area != &"bt") and progress.price(id) <= money * HANDY:
			return id
	return progress.best_buy(roundi(money), per_second)


static func wants_to_move(progress: Progress) -> bool:
	return progress.can_move() and progress.stars_ahead() >= maxi(1, ceili(progress.stars * 0.25))


func _maybe_move() -> void:
	# Wer umzieht, bringt den angefangenen Auftrag erst zu Ende.
	if _job_left > 0 or not wants_to_move(progress):
		return
	var had := Progress.luggage(progress.stars)
	progress.move()
	for item in Progress.luggage(progress.stars):
		if item not in had:
			_note("gepäck %s" % item.name, &"gross")
	money = Balance.START_MONEY + Balance.STAR_MONEY * progress.stars
	Hall.express = progress.count(&"tor") > 0
	_extras = 0
	_has_trial = false
	_number = 0
	_timed = 0
	_note("umzug %d" % progress.site, &"zahl")
	if progress.site < Site.LIST.size():
		_note("standort %s" % Site.LIST[progress.site].name, &"gross")


## Jede Neuigkeit zählt einmal.
func _note(id: String, kind: StringName) -> void:
	if not _seen.has(id):
		_seen[id] = true
		news.append({"time": time, "id": id, "kind": kind})


## Was in der Sekunde eingelagert wird: Lager und Transport wachsen nur zusammen.
func _supply() -> float:
	return SUPPLY + SUPPLY_PER_PAIR * mini(progress.count(&"fahrer_stapler"), progress.count(&"fahrer_bt"))
