class_name Progress
extends RefCounted
## Der Fortschritt über den einzelnen Auftrag hinaus: Stufe, Ausbauten, Serie und Ziele.
## Rechnet nur; was die Werte im Lager bewirken, setzt Game um.

signal changed
signal leveled(level: int)
signal goal_reached(goal: Dictionary)
signal milestone_reached(id: StringName, tier: int)
signal good_leveled(good: StringName, level: int)
signal practice_leveled(title: String, level: int)

const UPGRADES := Balance.UPGRADES
const HASTE := Balance.HASTE
const SKILL_STEPS := Balance.SKILL_STEPS
const SKILL_PACE := Balance.SKILL_PACE
const CLEAN_WAY := Balance.CLEAN_WAY
const CLEAN_FACTOR := Balance.CLEAN_FACTOR
const GOOD_STEPS := Balance.GOOD_STEPS
const GOOD_BONUS := Balance.GOOD_BONUS
const PRACTICE_STEPS := Balance.PRACTICE_STEPS
const PRACTICE_BONUS := Balance.PRACTICE_BONUS
## So viel vom üblichen Lohn hängt an den Kisten, der Rest ist die Grundgebühr.
const CRATE_SHARE := 0.4
## Der Weg zählt wie so viele Kisten, damit kleine und große Aufträge vergleichbar sind.
const WAY_CRATES := 16
const MAX_STREAK := Balance.MAX_STREAK
const MOVE_LEVEL := Balance.MOVE_LEVEL
const STAR_BONUS := Balance.STAR_BONUS
const STAR_PRICE := Balance.STAR_PRICE
## Ein durchschnittlicher Auftrag hat so viele Kisten und Sorten.
const USUAL_CRATES := Balance.PALLET_LAYERS * 4
const USUAL_KINDS := 3.0
## So viel bringt ein Auftrag dem Personal im Schnitt, abzüglich Ware und auf die Arbeit einer Palette Obst gerechnet.
## Nur für Schätzungen; ein Test hält es an den wirklichen Löhnen.
const USUAL_PROFIT := 145.0
const GOALS: Array[Dictionary] = [
	{"text": "Verlade deinen ersten Auftrag", "stat": &"shipped", "target": 1, "reward": 150},
	{"text": "Kaufe einen Ausbau", "stat": &"upgrades", "target": 1, "reward": 150},
	{"text": "Verlade 3 Aufträge", "stat": &"shipped", "target": 3, "reward": 250},
	{"text": "Schaffe eine 3er-Serie", "stat": &"best_streak", "target": 3, "reward": 300},
	{"text": "Verlade 200 Kisten", "stat": &"crates", "target": 200, "reward": 400},
	{"text": "Stelle jemanden ein", "stat": &"staff", "target": 1, "reward": 500},
	{"text": "Verdiene 5.000 €", "stat": &"earned", "target": 5000, "reward": 600},
	{"text": "Verlade 25 Aufträge", "stat": &"shipped", "target": 25, "reward": 1000},
	{"text": "Erreiche Lagerstufe 8", "stat": &"level", "target": 8, "reward": 1500},
	{"text": "Beschäftige 4 Leute", "stat": &"staff", "target": 4, "reward": 2500},
	{"text": "Verdiene 50.000 €", "stat": &"earned", "target": 50000, "reward": 5000},
	{"text": "Verlade 4.000 Kisten", "stat": &"crates", "target": 4000, "reward": 8000},
	{"text": "Eröffne einen zweiten Standort", "stat": &"site", "target": 1, "reward": 10000},
	{"text": "Schaffe eine 10er-Serie", "stat": &"best_streak", "target": 10, "reward": 10000},
	{"text": "Verlade 250 Aufträge", "stat": &"shipped", "target": 250, "reward": 20000},
	{"text": "Verdiene 1.000.000 €", "stat": &"earned", "target": 1000000, "reward": 100000},
]

## Nach dem letzten Ziel folgen reihum Aufgaben ohne Ende. Gezählt wird ab Beginn der Aufgabe,
## `worth` ist der Lohn in durchschnittlichen Aufträgen.
const TASKS: Array[Dictionary] = [
	{"text": "Verlade %d Aufträge selbst", "stat": &"own", "target": 3, "worth": 2.0},
	{"text": "Lagere %d Paletten ein", "stat": &"stored", "target": 4, "worth": 2.5},
	{"text": "Greife %d richtige Kisten", "stat": &"gripped", "target": 80, "worth": 2.0},
	{"text": "Fahre %d Meter", "stat": &"driven", "target": 500, "worth": 2.0},
	{"text": "Schaffe %d Punktlandungen", "stat": &"precise", "target": 2, "worth": 3.0},
	{"text": "Verlade %d Kisten", "stat": &"crates", "target": 240, "worth": 2.0},
	{"text": "Verlade %d Eilaufträge selbst", "stat": &"rushed", "target": 2, "worth": 4.0},
	{"text": "Lagere %d-mal 3 rasch nacheinander ein", "stat": &"tours", "target": 2, "worth": 3.0},
	{"text": "Sammle %d Päckchen ein", "stat": &"parcels", "target": 5, "worth": 2.0},
]
const TASK_ORDER := Balance.TASK_ORDER
## Die ersten Schritte an jedem neuen Standort, gezählt ab dem Umzug. Danach geht es mit den
## großen Zielen weiter.
const FRESH: Array[Dictionary] = [
	{"text": "Verlade 5 Aufträge", "stat": &"shipped", "target": 5, "worth": 2.0},
	{"text": "Kaufe 5 Ausbauten", "stat": &"bought", "target": 5, "worth": 3.0},
	{"text": "Erreiche Lagerstufe 8", "stat": &"level", "target": 8, "worth": 3.0},
	{"text": "Stelle 2 Leute ein", "stat": &"staff", "target": 2, "worth": 4.0},
	{"text": "Erreiche Lagerstufe 10", "stat": &"level", "target": 10, "worth": 6.0},
	{"text": "Erreiche Lagerstufe 15", "stat": &"level", "target": 15, "worth": 10.0},
]
const TASK_GROWTH := Balance.TASK_GROWTH
## So lange ohne Fortschritt, dann kommt eine andere Aufgabe.
const TASK_PATIENCE := 600.0

## Meilensteine hören nicht auf: Jede Stufe verlangt etwa das Doppelte und hebt alle Erlöse dauerhaft.
const MILESTONES := {
	&"shipped": {"name": "Aufträge verladen", "first": 10},
	&"crates": {"name": "Kisten verladen", "first": 200},
	&"stored": {"name": "Paletten eingelagert", "first": 10},
	&"precise": {"name": "Punktlandungen", "first": 5},
	&"gripped": {"name": "Richtig gegriffen", "first": 200},
	&"driven": {"name": "Meter gefahren", "first": 1000},
	&"earned": {"name": "Euro verdient", "first": 5000},
	&"bought": {"name": "Ausbauten gekauft", "first": 5},
}
const TIER_BONUS := Balance.TIER_BONUS
const LEVEL_BONUS := Balance.LEVEL_BONUS
## Was ab so vielen Sternen bei jedem Umzug mitkommt. So beginnt jeder Standort ein Stück weiter vorn.
const LUGGAGE: Array[Dictionary] = [
	{"stars": 1, "id": &"personal", "count": 1, "name": "ein Kommissionierer"},
	{"stars": 2, "id": &"tor", "count": 1, "name": "das Express-Tor"},
	{"stars": 3, "id": &"einkaeufer", "count": 1, "name": "der Einkäufer"},
	{"stars": 5, "id": &"personal", "count": 2, "name": "zwei Kommissionierer"},
	{"stars": 8, "id": &"schulung", "count": 3, "name": "drei Schulungen"},
	{"stars": 12, "id": &"auftraege", "count": 2, "name": "zwei Stammkunden"},
	{"stars": 18, "id": &"personal", "count": 4, "name": "vier Kommissionierer"},
]
const MOST_TIERS := 18

var variety := Variety.new()
## Was über gate.x liegt, aber nicht über gate.y, ist schon verdient und gilt ab morgen. Für die Aufschriften, siehe Ui.from_level().
static var gate := Vector2i.ONE

## Die geltende Stufe. Verdientes darüber hinaus steckt noch in xp und wird erst mit raise_level() gutgeschrieben.
var level := 1:
	set(value):
		level = value
		_set_gate()
## Erfahrung seit der letzten Stufe.
var xp := 0:
	set(value):
		xp = value
		_set_gate()
## Siehe Balance.LEVELS_AT_EVENING.
var at_evening := Balance.LEVELS_AT_EVENING
## Was seit dem letzten Feierabend neu im Ausbau ist und noch nicht angesehen wurde: {Ausbau: true}.
var news := {}
var owned := {}
var rivals := Balance.RIVALS
## Steht eine Ameise zum Mitfahren in der Halle? Vorher gibt es ihre Ausbauten nicht zu sehen. Das setzt Game.
var has_jack := true
## Wie lange man sich zu Fuß und mit jedem Fahrzeug schon bewegt hat, in Sekunden bis zur ausgelernten Hilfe.
var learned := {}
## Volle Vierergruppen von Regalen, zählt RackRows. Steht nicht im Spielstand.
var rows := 0
var stats := {&"shipped": 0, &"stacked": 0, &"crates": 0, &"earned": 0, &"best_streak": 0,
		&"stored": 0, &"precise": 0, &"gripped": 0, &"driven": 0, &"bought": 0,
		&"own": 0, &"rushed": 0, &"tours": 0, &"parcels": 0, &"swift": 0, &"clean": 0, &"stowed": 0}
## Wie oft man schon umgezogen ist, die dabei gesammelten Sterne und der Umsatz am jetzigen Ort.
var site := 0:
	set(value):
		site = value
		_set_gate()
var stars := 0
var site_earned := 0
## Umsatz aller verlassenen Standorte, soweit er für Sterne zählt.
var star_earned := 0.0
## Erfahrung jeder Arbeitskraft: verladene Aufträge, angespornt zählen sie doppelt.
var skill: Array[int] = []
## Verkaufte Kisten je Sorte.
var sold := {}
## Meter mit Palette je Fahrzeug, nach dessen Titel.
var practice := {}
## Bestes eigenes Tempo in Sekunden je Kiste, 0 = noch keine Zeit gemessen. Gilt bis zum Umzug.
var pace := 0.0
## Dasselbe für Regalware: Der Vierergriff macht nur Obst schneller und darf ihr den Zuschlag nicht nehmen.
var shelf_pace := 0.0
## So viele Sekunden braucht der Spieler zuletzt für eine eigene Palette. 0 = noch keine gepackt.
var pallet_time := 0.0
var streak := 0
var streak_left := 0.0
## Index des laufenden Ziels.
var goal := 0
## Index des laufenden Schritts am neuen Standort und die Zählerstände beim Umzug.
var fresh := FRESH.size()
var _fresh_from := {}
## Für welchen Index der Zählerstand am Beginn der Aufgabe gemerkt ist, und dieser Stand.
## Ziele, bei denen lange nichts voranging. Sie zählen weiter und zahlen, sobald sie geschafft sind.
var _postponed: Array[int] = []
var _task := -1
var _task_from := 0
var _task_seen := 0
var _task_idle := 0.0
## Schon gefeierte Stufen je Meilenstein. Folgt aus den Zählern, steht deshalb nicht im Spielstand.
var _tiers := {}


func count(id: StringName) -> int:
	return owned.get(id, 0)


func is_unlocked(id: StringName) -> bool:
	# Mitgebrachtes lässt sich gleich weiter ausbauen, außer jede Stufe hat ihre eigene Lagerstufe.
	return (level >= needed(id) or count(id) > 0 and (is_maxed(id) or not entry(id).has("levels"))) and missing(id).is_empty() and blocked_by(id) == &"" and not lacks_jack(id)


## Ein Ausbau für die Ameise, die man noch nicht hat. Was schon gekauft ist, bleibt.
func lacks_jack(id: StringName) -> bool:
	return not has_jack and count(id) == 0 and entry(id).get("area", &"") == &"ameise"


## Vorgänger, die noch fehlen. Was man schon hat, darf man immer weiter ausbauen.
func missing(id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	var needs: Dictionary = entry(id).get("needs", {})
	if count(id) == 0:
		result.assign(needs.keys().filter(func(before: StringName) -> bool: return count(before) < int(needs[before])))
	return result


## Der gekaufte Rivale, der diesen Ausbau bis zum Umzug ausschließt, sonst leer.
func blocked_by(id: StringName) -> StringName:
	var other := rival(id)
	return other if other != &"" and count(other) > 0 and count(id) == 0 else &""


## Das andere von „eins von beiden“, sonst leer.
func rival(id: StringName) -> StringName:
	return entry(id).get("rival", &"") if rivals else &""


## Ab welcher Lagerstufe es den nächsten Schritt gibt.
func needed(id: StringName) -> int:
	var levels: Array = entry(id).get("levels", [entry(id).level])
	return levels[mini(count(id), levels.size() - 1)]


func is_maxed(id: StringName) -> bool:
	return count(id) >= int(entry(id).max)


## Freigeschaltet und noch nicht voll ausgebaut.
func is_open(id: StringName) -> bool:
	return is_unlocked(id) and not is_maxed(id)


## Der lohnendste Kauf ist der, der sein Geld am schnellsten zurückbringt. Was schon bezahlbar ist, geht vor.
func best_buy(money: int, measured: float) -> StringName:
	var best := &""
	var shortest := INF
	var affordable := false
	for id: StringName in UPGRADES:
		var time := payback(id, measured) if is_open(id) else INF
		if not is_finite(time):
			continue
		var open_now := money >= price(id)
		if (open_now and not affordable) or (open_now == affordable and time < shortest):
			best = id
			shortest = time
			affordable = open_now
	return best


func cheapest() -> StringName:
	var best := &""
	for id: StringName in UPGRADES:
		if is_open(id) and (best == &"" or price(id) < price(best)):
			best = id
	return best


func price(id: StringName) -> int:
	return price_at(id, count(id))


## Preis der nächsten Stufe oder Kraft, wenn schon so viele da sind.
func price_at(id: StringName, had: int) -> int:
	if entry(id).has("prices"):
		var prices: Array = entry(id).prices
		return prices[mini(had, prices.size() - 1)]
	var exact := float(entry(id).base) * pow(entry(id).growth, had)
	return roundi(exact / 10.0) * 10


## Eintrag eines Ausbaus, eines Bereichs der Halle oder einer Rolle: Alle drei werden gleich gekauft.
static func entry(id: StringName) -> Dictionary:
	return UPGRADES[id] if UPGRADES.has(id) else Balance.ZONES[id] if Balance.ZONES.has(id) else Balance.ROLES[id]


static func is_known(id: StringName) -> bool:
	return UPGRADES.has(id) or Balance.ZONES.has(id) or Balance.ROLES.has(id)


## Was jede Stelle der Kette schafft, gemessen in Kommissionierern mit Ameise: packen, stapler, bt, platz, kunden.
func chain() -> Dictionary:
	var result := {&"packen": _crew_pace(count(&"personal")), &"kunden": work_time() / order_interval()}
	for role: StringName in [&"kommi_hand", &"kommi_doppel", &"kuehl_profi"]:
		result[&"packen"] += Balance.ROLES[role].pace * count(role)
	for link: StringName in Balance.CHAIN:
		result[link] = 0.0
		for id: Variant in Balance.CHAIN[link]:
			result[link] += Balance.CHAIN[link][id] * (1.0 if id is String else float(count(id)))
	return result


## Die knappste Stelle der Kette.
func bottleneck() -> StringName:
	var links := chain()
	return links.keys().reduce(func(least: StringName, link: StringName) -> StringName: return link if links[link] < links[least] else least)


## Umteilen kostet nur, was die neue Rolle teurer ist als alles, was für diese Kraft schon bezahlt wurde (worth), samt Gerät.
## Sonst wäre jede teure Rolle über eine billige Einstellung zu haben. Zurück ist immer frei.
func switch_price(role: StringName, worth: int) -> int:
	return maxi(price(role) - worth, 0)


## Lohn einer Kraft je Arbeitstag. Er wächst mit dem, was sie einbringen kann, nicht mit dem, was sie gerade einbringt.
func wage(role: StringName) -> int:
	var day := Balance.DAY_LENGTH / work_time() * USUAL_PROFIT * income_factor() * _known()
	return maxi(roundi(day * Balance.ROLES[role].share), 1)


## Löhne aller Eingestellten für einen ganzen Arbeitstag.
func wages() -> int:
	return Balance.ROLES.keys().reduce(func(sum: int, role: StringName) -> int: return sum + (wage(role) * count(role) if count(role) else 0), 0)


## Was davon wirklich abgeht: höchstens ein fester Teil der Kasse, nie Schulden. part: Anteil des Tages, der gearbeitet wurde.
func wages_due(money: int, part := 1.0) -> int:
	return mini(roundi(wages() * clampf(part, 0.0, 1.0)), floori(maxi(money, 0) * Balance.WAGES_MOST))


## Was ein Ausbau auf einer Stufe bewirkt, für die Karte: "heute" und "danach".
func effect(id: StringName, at: int) -> String:
	match id:
		&"vertraege": return tr("+%d %% Erlös") % _percent(_contracts(at) - 1.0)
		&"schuhe": return tr("+%d %% Gehtempo") % _percent(Balance.WALK_STEP * at)
		&"tragen": return tr("+%d %% Gehtempo mit Ware in der Hand") % _percent(Balance.LADEN_STEP * at)
		&"auftraege": return tr("%d Aufträge, alle %d s") % [Game.MAX_ORDERS + at, roundi(_interval(at))]
		&"personal": return tr("%d eingestellt") % at
		&"einkauf": return tr("–%d %% Einkaufspreis") % _percent(Balance.DISCOUNT_STEP * at) if at else tr("voller Einkaufspreis")
		&"ameise_tempo", &"stapler_tempo", &"bt_tempo", &"rad_tempo": return tr("+%d %% Fahrtempo") % _percent(Balance.DRIVE_STEP * at)
		&"sprint": return tr("+%d %% beim Rennen") % _percent(Balance.SPRINT_STEP * at)
		&"ausdauer": return tr("%d s rennen") % roundi(Balance.BREATH * (1.0 + Balance.BREATH_STEP * at))
		&"rutschen": return tr("+%d %% Rutschweite") % _percent(Balance.SLIDE_STEP * at)
		&"vierergriff": return tr("bis zu %d Obstkisten je Griff") % _crates(at) if at else tr("eine Obstkiste je Griff")
		&"griff": return tr("+%s m Reichweite") % Words.decimal(Balance.ARM_STEP * at)
		&"ansporn": return tr("Ansporn hält %d s") % roundi(Balance.BOOST + Balance.BOOST_STEP * at)
		&"serie": return tr("Serie hält %d s") % roundi(Balance.STREAK_TIME + Balance.STREAK_LONGER * at)
		&"ameise_antritt": return tr("+%d %% Antritt und Bremse") % _percent(Balance.BRAKE_STEP * at)
		&"ameise_kurve", &"stapler_kurve": return tr("+%d %% Halt in Kurven") % _percent(Balance.GRIP_STEP * at)
		&"leitstand": return tr("Stapler füllen vor dem Leerlaufen nach") if at else tr("Stapler füllen erst leere Fächer nach")
		&"sichern": return tr("+%d %% Halt für die Ladung") % _percent(Balance.HOLD_STEP * at)
		&"stapler_last", &"bt_zug": return tr("–%d %% Gewicht zu spüren") % _percent(Balance.LOAD_EASE * at) if at else tr("Ladung macht träge")
		&"bt_bremse": return tr("+%d %% Bremskraft") % _percent(Balance.BT_BRAKE_STEP * at)
		&"schulung": return tr("%d s je Auftrag") % roundi(_work_time(at))
		&"ameise_hub", &"stapler_hub", &"bt_hub": return tr("+%d %% Gabeltempo") % _percent(Balance.FORK_STEP * at)
		&"ruf": return tr(["du holst sie selbst", "Ameise kommt auf Tastendruck", "kommt von überall, fährt zügiger", "fährt beim Packen mit"][at])
		&"tor": return tr("WA 3 offen, +%d %% je Auftrag") % _percent(Order.EXPRESS - 1.0) if at else tr("zwei Ausgangstore")
		&"fluegel": return tr("+%s €/s von allein") % Ui.amount(_wing_income(at)) if at else tr("noch ein Bauplatz")
		&"solar": return tr("+%s €/s aus Strom") % Ui.amount(_solar_income(at)) if at else tr("leeres Dach")
		&"bahn": return tr("+%s €/s") % Ui.amount(_belt_income(at)) if at else tr("freie Hallendecke")
		&"einkaeufer": return tr("bestellt fehlende Ware") if at else tr("du bestellst selbst")
	return ""


static func _percent(share: float) -> int:
	return roundi(share * 100.0)


## Verdienst gegenüber dem Grundpreis eines Auftrags, ohne Serie.
func income_factor() -> float:
	var total := 1.0
	for part: float in income_parts().values():
		total *= part
	return total


## Die einzelnen Boni, die auf jeden Auftrag wirken.
func income_parts() -> Dictionary:
	return {&"level": 1.0 + LEVEL_BONUS * (level - 1), &"deals": _contracts(count(&"vertraege")), &"tiers": 1.0 + milestone_bonus(),
			&"rows": 1.0 + RackRows.BONUS * rows, &"stars": 1.0 + STAR_BONUS * stars}


func streak_factor() -> float:
	return 1.0 + Balance.STREAK_STEP * clampi(streak - 1, 0, MAX_STREAK)


func walk_factor() -> float:
	return 1.0 + Balance.WALK_STEP * count(&"schuhe")


## kind: ameise, stapler, bt oder rad.
func drive_factor(kind := &"ameise") -> float:
	return 1.0 + Balance.DRIVE_STEP * count(StringName(kind + "_tempo"))


func fork_factor(kind := &"ameise") -> float:
	return 1.0 + Balance.FORK_STEP * count(StringName(kind + "_hub"))


func sprint_factor() -> float:
	return Balance.SPRINT + Balance.SPRINT_STEP * count(&"sprint")


## Sekunden, die man am Stück rennen kann.
func breath() -> float:
	return Balance.BREATH * (1.0 + Balance.BREATH_STEP * count(&"ausdauer"))


func slide_factor() -> float:
	return 1.0 + Balance.SLIDE_STEP * count(&"rutschen")


## So viel schneller folgen die Griffe aufeinander.
func laden_factor() -> float:
	return 1.0 + Balance.LADEN_STEP * count(&"tragen")


## So viele Obstkisten nimmt man auf einmal.
func fruit_grip() -> int:
	return _crates(count(&"vierergriff"))


func _crates(at: int) -> int:
	return Balance.UPGRADES[&"vierergriff"].crates if at else 1


func longer_arm() -> float:
	return Balance.ARM_STEP * count(&"griff")


func boost_time() -> float:
	return Balance.BOOST + Balance.BOOST_STEP * count(&"ansporn")


func streak_time() -> float:
	return Balance.STREAK_TIME + Balance.STREAK_LONGER * count(&"serie")


func buy_factor() -> float:
	return 1.0 - Balance.DISCOUNT_STEP * count(&"einkauf")


func max_orders() -> int:
	return Game.MAX_ORDERS + count(&"auftraege")


func order_interval() -> float:
	return _interval(count(&"auftraege"))


## Sekunden, die eine Arbeitskraft für einen Auftrag braucht.
func work_time() -> float:
	return _work_time(count(&"schulung"))


## Was das Personal ohne Zutun im Schnitt pro Sekunde einbringt, abzüglich Ware.
func idle_income() -> float:
	var rate := minf(_crew_pace(count(&"personal")) / work_time(), 1.0 / order_interval())
	# Jeder dritte Auftrag geht über das Express-Tor.
	var express := 1.0 + (Order.EXPRESS - 1.0) / 3.0 if count(&"tor") else 1.0
	return rate * USUAL_PROFIT * express * income_factor() * _known() + passive_income()


## Was die nächste Stufe geschätzt pro Sekunde mehr einbringt. measured ist der gemessene Verdienst
## pro Sekunde; was über dem Schnitt des Personals liegt, hast du selbst verladen.
## 0 heißt: bringt gerade nichts oder hilft nur beim eigenen Arbeiten.
func gain(id: StringName, measured: float) -> float:
	if is_maxed(id):
		return 0.0
	var before := idle_income()
	var own := maxf(measured - before, 0.0)
	if id == &"einkauf":
		var buy := 0.0
		var sell := 0.0
		for good: StringName in Goods.CATALOG:
			buy += Goods.buy(good) / Goods.CATALOG.size()
			sell += Goods.sell(good) / Goods.CATALOG.size()
		var pay := (sell * USUAL_CRATES + Balance.ORDER_FEE + Balance.KIND_FEE * USUAL_KINDS + Balance.FEE_GROWTH * Balance.GROWTH_ORDERS) * income_factor()
		return (before + own - passive_income()) / pay * buy * USUAL_CRATES * Balance.DISCOUNT_STEP
	var had := owned.duplicate()
	owned[id] = count(id) + 1
	var after := idle_income()
	owned = had
	match id:
		&"vertraege": after += own * (Balance.CONTRACT_STEP - 1.0)
		&"tor": after += own * (Order.EXPRESS - 1.0) / 3.0
	return maxf(after - before, 0.0)


## Sekunden, bis die nächste Stufe ihren Preis wieder eingespielt hat; INF ohne messbaren Gewinn.
func payback(id: StringName, measured: float) -> float:
	var alone := _payback_alone(id, measured)
	var partner := partner(id, measured)
	return _payback_with(id, partner, measured) if partner else alone


## Leute brauchen Aufträge und Aufträge Leute: Bringt der Ausbau erst mit einem anderen zusammen
## richtig Geld, heißt der so, sonst leer.
func partner(id: StringName, measured: float) -> StringName:
	var best := &""
	var least := _payback_alone(id, measured) * 0.9
	for other: StringName in ([&"auftraege"] if id in [&"personal", &"schulung"] else [&"personal", &"schulung"] if id == &"auftraege" else []):
		if is_unlocked(other) and not is_maxed(other):
			var both := _payback_with(id, other, measured)
			if both < least:
				least = both
				best = other
	return best


func _payback_alone(id: StringName, measured: float) -> float:
	var more := gain(id, measured)
	return price(id) / more if more > 0.001 else INF


func _payback_with(id: StringName, other: StringName, measured: float) -> float:
	var more := gain(id, measured)
	var had := owned.duplicate()
	owned[id] = count(id) + 1
	more += gain(other, measured)
	owned = had
	return (price(id) + price(other)) / more if more > 0.001 else INF


## Die zweite Halle hat eigenes Personal und eigene Lkw, sie verdient ohne Aufträge.
func wing_income() -> float:
	return _wing_income(count(&"fluegel"))


func _wing_income(at: int) -> float:
	return Balance.WING_INCOME * at * income_factor()


func _solar_income(at: int) -> float:
	return Balance.SOLAR_INCOME * at * income_factor()


func _belt_income(at: int) -> float:
	return Balance.BELT_INCOME * at * income_factor()


## Zweite Halle, Solarstrom und Förderbahn zusammen: Geld ohne Aufträge.
func passive_income() -> float:
	return wing_income() + _solar_income(count(&"solar")) + _belt_income(count(&"bahn"))


## Einnahmen, hinter denen kein einzelner Auftrag steht.
func earn(amount: int) -> void:
	stats[&"earned"] += amount
	site_earned += amount
	add_xp(amount)


func xp_needed(at := level) -> int:
	return roundi(Balance.XP_FIRST * (1.0 + Balance.XP_SITE * site) * pow(Balance.XP_GROWTH, at - 1) / 10.0) * 10


## Ein Auftrag ging hinaus. Von Hand Verladenes zählt für die Serie.
func ship(crates: int, earned: int, by_hand: bool) -> void:
	stats[&"shipped"] += 1
	stats[&"crates"] += crates
	stats[&"earned"] += earned
	site_earned += earned
	if by_hand:
		stats[&"own"] += 1
		stats[&"best_streak"] = maxi(stats[&"best_streak"], streak)
	add_xp(earned)


## So lange darf ein Auftrag dieser Größe dauern, um so weit an der Bestzeit zu bleiben.
func time_for(crates: int, within := 1.0, shelf := false) -> float:
	return (shelf_pace if shelf else pace) * (crates + WAY_CRATES) * within


## Welchen Zuschlag es nach dieser Zeit noch gibt, oder leer.
func haste(crates: int, seconds: float, shelf := false) -> Dictionary:
	if seconds < 0.0:
		return {}
	for step in HASTE:
		if seconds < time_for(crates, step.within, shelf):
			return step
	return {}


func skill_level(index: int) -> int:
	var had := skill[index] if index < skill.size() else 0
	return 1 + SKILL_STEPS.filter(func(step: int) -> bool: return had >= step).size()


func good_level(good: StringName) -> int:
	# Läuft für jede Zeile jeder Auftragskarte, deshalb ohne Zwischenliste.
	var count_sold: int = sold.get(good, 0)
	var level_now := 1
	for step: int in GOOD_STEPS:
		level_now += int(count_sold >= step)
	return level_now


func good_factor(good: StringName) -> float:
	return 1.0 + GOOD_BONUS * (good_level(good) - 1)


## Kisten bis zur nächsten Stufe, 0 = höchste erreicht.
func good_left(good: StringName) -> int:
	var at := good_level(good) - 1
	return GOOD_STEPS[at] - int(sold.get(good, 0)) if at < GOOD_STEPS.size() else 0


## Weg zur nächsten Stufe, 0 bis 1.
func good_part(good: StringName) -> float:
	var at := good_level(good) - 1
	if at >= GOOD_STEPS.size():
		return 1.0
	var from := GOOD_STEPS[at - 1] if at else 0
	return float(sold.get(good, 0) - from) / (GOOD_STEPS[at] - from)


func practice_level(title: String) -> int:
	return 1 + PRACTICE_STEPS.filter(func(step: int) -> bool: return practice.get(title, 0.0) >= step).size()


## Womit deine Übung den Lohn für Paletten malnimmt, die du mit diesem Fahrzeug bewegst.
func practice_factor(title: String) -> float:
	return 1.0 + PRACTICE_BONUS * (practice_level(title) - 1)


## Weg zur nächsten Stufe, 0 bis 1.
func practice_part(title: String) -> float:
	var at := practice_level(title) - 1
	if at >= PRACTICE_STEPS.size():
		return 1.0
	var from := PRACTICE_STEPS[at - 1] if at else 0
	return (practice.get(title, 0.0) - from) / (PRACTICE_STEPS[at] - from)


func drive(title: String, meters: float) -> void:
	var before := practice_level(title)
	practice[title] = practice.get(title, 0.0) + meters
	if practice_level(title) > before:
		practice_leveled.emit(title, practice_level(title))
		changed.emit()


func sell(good: StringName, crates: int) -> void:
	var before := good_level(good)
	sold[good] = sold.get(good, 0) + crates
	if good_level(good) > before:
		good_leveled.emit(good, good_level(good))


## Was die Warenkunde im Schnitt auf einen Auftrag bringt.
func _known() -> float:
	var sum := 0.0
	var goods := Goods.listed()
	for good in goods:
		sum += good_factor(good) - 1.0
	return 1.0 + CRATE_SHARE * sum / goods.size()


func skill_pace(index: int) -> float:
	return 1.0 + SKILL_PACE * (skill_level(index) - 1)


## So viele ungelernte Kräfte leisten zusammen dasselbe.
func _crew_pace(people: int) -> float:
	var result := 0.0
	for i in people:
		result += skill_pace(i)
	return result


## Ein Auftrag mehr für diese Kraft. Wahr, wenn sie dadurch aufsteigt.
func train(index: int, amount: int) -> bool:
	var before := skill_level(index)
	while skill.size() <= index:
		skill.append(0)
	skill[index] += amount
	return skill_level(index) > before


## Merkt sich die Zeit, wenn sie die beste ist.
func note_time(crates: int, seconds: float, shelf := false) -> void:
	var now := seconds / (crates + WAY_CRATES)
	var best := shelf_pace if shelf else pace
	if seconds >= 0.0 and (best == 0.0 or now < best):
		if shelf:
			shelf_pace = now
		else:
			pace = now
	if seconds > 0.0:
		pallet_time = lerpf(pallet_time, seconds, Balance.PALLET_TIME_LEARNS) if pallet_time > 0.0 else seconds


## Vor dem Auszahlen: verlängert die Serie, damit ihr Zuschlag schon für diesen Auftrag gilt.
func extend_streak() -> void:
	streak += 1
	streak_left = streak_time()


func tick(delta: float) -> void:
	variety.tick(delta)
	_watch_task(delta)
	if streak == 0:
		return
	streak_left -= delta
	if streak_left <= 0.0:
		streak = 0
		streak_left = 0.0
		changed.emit()


func add_xp(amount: int) -> void:
	xp += amount
	if not at_evening:
		while raise_level():
			pass
	changed.emit()


## Schreibt eine verdiente Stufe gut. false: keine mehr offen.
func raise_level() -> bool:
	if xp < xp_needed():
		return false
	xp -= xp_needed()
	level += 1
	leveled.emit(level)
	return true


## Schon verdiente, aber noch nicht gutgeschriebene Stufen.
func due_levels() -> int:
	return reached_level() - level


func reached_level() -> int:
	return level + int(_climb().x)


## Wie weit es zur nächsten noch nicht verdienten Stufe ist, 0 bis 1.
func xp_part() -> float:
	return _climb().y


## [verdiente Stufen, Anteil der nächsten]
func _climb() -> Vector2:
	var left := xp
	var at := level
	while left >= xp_needed(at):
		left -= xp_needed(at)
		at += 1
	return Vector2(at - level, float(left) / xp_needed(at))


func _set_gate() -> void:
	gate = Vector2i(level, reached_level())


## Was genau auf dieser Lagerstufe dazukommt: Ausbauten, Bereiche und Personal.
func freed_at(at: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in UPGRADES.keys() + Balance.ZONES.keys() + Balance.ROLES.keys():
		# Mitgebrachtes ist nicht neu, Nachfolger zählen erst, wenn ihr Platz im Laden frei ist.
		if id not in result and needed(id) == at and is_unlocked(id) and (count(id) == 0 or entry(id).has("levels") and not is_maxed(id)):
			result.append(id)
	return result


## Sterne, die ein Umzug jetzt brächte. Je mehr man schon hat, desto teurer wird der nächste:
## Sonst zöge man bald alle paar Minuten um.
func stars_ahead() -> int:
	return _stars_for(star_earned + site_earned) - _stars_for(star_earned)


func _stars_for(sum: float) -> int:
	return floori(pow(sum / STAR_PRICE, 1.0 / Balance.STAR_POWER) + 0.000001)


## Umsatz, der am jetzigen Ort noch bis zum nächsten Stern fehlt.
func star_left() -> int:
	return maxi(ceili(_star_cost(stars_ahead() + 1) - site_earned), 0)


## Wie weit der nächste Stern schon verdient ist, 0 bis 1.
func star_part() -> float:
	var from := maxf(_star_cost(stars_ahead()), 0.0)
	return clampf((site_earned - from) / (_star_cost(stars_ahead() + 1) - from), 0.0, 1.0)


## Umsatz an diesem Ort, ab dem es so viele neue Sterne gibt.
func _star_cost(more: int) -> float:
	return pow(_stars_for(star_earned) + more, Balance.STAR_POWER) * STAR_PRICE - star_earned


func can_move() -> bool:
	# Wer die Stufe heute verdient hat, muss mit dem Umzug nicht bis morgen warten.
	return reached_level() >= MOVE_LEVEL and stars_ahead() > 0


## Neuer Standort: Stufe und Ausbauten beginnen von vorn, Sterne, Ziele und Bilanz bleiben.
func move() -> void:
	stars += stars_ahead()
	site += 1
	star_earned += site_earned
	site_earned = 0
	level = Balance.MOVE_START_LEVEL
	xp = 0
	news.clear()
	# Ohne die Ausbauten wäre die alte Bestzeit nicht zu schlagen.
	pace = 0.0
	shelf_pace = 0.0
	pallet_time = 0.0
	owned.clear()
	for item in luggage(stars):
		owned[item.id] = item.count
	# Wer mit umzieht, vergisst nichts. Auch Warenkunde und Fahrpraxis bleiben.
	skill.resize(mini(skill.size(), count(&"personal")))
	streak = 0
	fresh = 0
	_task = -1
	for step in FRESH:
		_fresh_from[step.stat] = 0 if step.stat == &"level" else stat(step.stat)


## Was mit so vielen Sternen mitkommt, je Ausbau nur die höchste Stufe.
static func luggage(with_stars: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in LUGGAGE:
		if item.stars <= with_stars:
			result = result.filter(func(other: Dictionary) -> bool: return other.id != item.id)
			result.append(item)
	return result


static func luggage_text(with_stars: int) -> String:
	return ", ".join(luggage(with_stars).map(func(item: Dictionary) -> String: return Words.of(item.name)))


## Was als Nächstes dazukäme: "Ab 3 Sternen kommt der Einkäufer mit", oder leer.
static func next_luggage(with_stars: int) -> String:
	for item in LUGGAGE:
		if item.stars > with_stars:
			return Words.many("Ab %d Stern", "Ab %d Sternen", item.stars) % item.stars + " " \
					+ Words.of("kommt %s mit" if item.count == 1 else "kommen %s mit") % Words.of(item.name)
	return ""


func add(id: StringName) -> void:
	owned[id] = count(id) + 1
	news.erase(id)
	stats[&"bought"] += 1
	changed.emit()


func has_task() -> bool:
	return goal >= GOALS.size()


## Ob gerade die ersten Schritte am neuen Standort laufen.
func is_fresh() -> bool:
	return fresh < FRESH.size()


## Das laufende Ziel oder, wenn alle geschafft sind, die laufende Aufgabe.
func current_goal() -> Dictionary:
	if is_fresh():
		var step := FRESH[fresh]
		return {"fresh": true, "text": step.text, "stat": step.stat, "target": step.target,
				"reward": roundi(float(step.worth) * TASK_ORDER * income_factor() / 10.0) * 10}
	if not has_task():
		return GOALS[goal]
	var index := goal - GOALS.size()
	var task := TASKS[index % TASKS.size()]
	var target := roundi(int(task.target) * minf(1.0 + TASK_GROWTH * (index / TASKS.size()), 2.0))
	var size := float(target) / int(task.target)
	return {"task": true, "text": tr(task.text) % target, "stat": task.stat, "target": target,
			"reward": roundi(float(task.worth) * size * TASK_ORDER * income_factor() / 10.0) * 10}


func goal_value() -> int:
	var value := stat(current_goal().stat)
	if is_fresh():
		return value - int(_fresh_from.get(FRESH[fresh].stat, 0))
	if not has_task():
		return value
	return value - _task_from if _task == goal else 0


## Merkt sich den Stand beim Beginn einer Aufgabe und tauscht sie aus, wenn nichts vorangeht.
func _watch_task(delta: float) -> void:
	if is_fresh():
		return
	if _task != goal:
		_task = goal
		_task_from = stat(current_goal().stat)
		_task_seen = 0
		_task_idle = 0.0
	elif goal_value() != _task_seen:
		_task_seen = goal_value()
		_task_idle = 0.0
	else:
		_task_idle += delta
		if _task_idle >= TASK_PATIENCE:
			if not has_task():
				_postponed.append(goal)
			goal += 1
			changed.emit()


func stat(id: StringName) -> int:
	match id:
		&"level": return level
		&"site": return site
		&"staff": return count(&"personal")
		&"upgrades":
			var total := 0
			for each: int in owned.values():
				total += each
			return total
	return stats.get(id, 0)


## Hakt höchstens ein Ziel ab, damit jedes einzeln gefeiert wird.
func check_goal() -> void:
	var now := current_goal()
	if goal_value() >= int(now.target):
		if is_fresh():
			fresh += 1
		else:
			goal += 1
		goal_reached.emit(now)
		changed.emit()
		return
	# Große Ziele zählen auch, während die ersten Schritte noch angezeigt werden.
	if is_fresh() and not has_task() and stat(GOALS[goal].stat) >= int(GOALS[goal].target):
		goal += 1
		goal_reached.emit(GOALS[goal - 1])
		changed.emit()
		return
	for index in _postponed:
		if stat(GOALS[index].stat) >= int(GOALS[index].target):
			_postponed.erase(index)
			goal_reached.emit(GOALS[index])
			changed.emit()
			return


func tier(id: StringName) -> int:
	return _tiers.get(id, 0)


## Was für die nächste Stufe nach `at` geschafft sein muss: 10, 25, 50, 100, 250 …
static func tier_target(id: StringName, at: int) -> int:
	return roundi(int(MILESTONES[id].first) * [1.0, 2.5, 5.0][at % 3] * pow(10.0, at / 3))


## Wie weit es zur nächsten Stufe ist, 0 bis 1.
func tier_part(id: StringName) -> float:
	return 1.0 if tier(id) >= MOST_TIERS else minf(float(stat(id)) / tier_target(id, tier(id)), 1.0)


func milestone_bonus() -> float:
	var total := 0
	for each: int in _tiers.values():
		total += each
	return TIER_BONUS * total


## Der Meilenstein, der am nächsten ist, oder leer, wenn alle geschafft sind.
func next_milestone() -> StringName:
	var best := &""
	for id: StringName in MILESTONES:
		if tier(id) < MOST_TIERS and (best == &"" or tier_part(id) > tier_part(best)):
			best = id
	return best


## Höchstens eine Stufe auf einmal, damit jede einzeln gefeiert wird.
func check_milestones() -> void:
	for id: StringName in MILESTONES:
		if _is_tier_due(id):
			_tiers[id] = tier(id) + 1
			milestone_reached.emit(id, _tiers[id])
			changed.emit()
			return


func _is_tier_due(id: StringName) -> bool:
	return tier(id) < MOST_TIERS and stat(id) >= tier_target(id, tier(id))


func to_save() -> Dictionary:
	return {"pack": Repack.NOW, "zones": true, "level": level, "xp": xp, "news": news.duplicate(), "owned": owned.duplicate(), "stats": stats.duplicate(), "goal": goal, "postponed": _postponed.duplicate(), "task": _task, "task_from": _task_from,
		"fresh": fresh, "fresh_from": _fresh_from.duplicate(), "site": site, "stars": stars, "pace": pace, "shelf_pace": shelf_pace, "pallet_time": pallet_time, "skill": skill.duplicate(), "practice": practice.duplicate(), "sold": sold.duplicate(), "site_earned": site_earned, "star_earned": star_earned, "learned": learned.duplicate(), "variety": variety.to_save()}


func from_save(data: Dictionary) -> void:
	level = maxi(data.get("level", 1), 1)
	xp = data.get("xp", 0)
	news = data.get("news", {}).duplicate()
	goal = data.get("goal", 0)
	_postponed.assign(data.get("postponed", []))
	_task = data.get("task", -1)
	_task_from = data.get("task_from", 0)
	_task_idle = 0.0
	fresh = data.get("fresh", FRESH.size())
	_fresh_from = data.get("fresh_from", {}).duplicate()
	site = data.get("site", 0)
	stars = data.get("stars", 0)
	pace = data.get("pace", 0.0)
	# Ältere Stände kannten nur eine Bestzeit für beides.
	shelf_pace = data.get("shelf_pace", pace)
	pallet_time = data.get("pallet_time", 0.0)
	skill.assign(data.get("skill", []))
	sold = data.get("sold", {}).duplicate()
	practice = data.get("practice", {}).duplicate()
	site_earned = data.get("site_earned", 0)
	star_earned = data.get("star_earned", stars * stars * Balance.OLD_STAR_PRICE)
	if not data.has("star_earned"):
		# Was an diesem Standort nach alter Rechnung schon verdient war, bleibt verdient.
		var due := floori(sqrt(stars * stars + site_earned / Balance.OLD_STAR_PRICE) + 0.000001) - stars
		if due > 0:
			site_earned = maxi(site_earned, ceili(_star_cost(due)))
	owned.clear()
	for id: StringName in data.get("owned", {}):
		if is_known(id):
			owned[id] = clampi(maxi(data.owned[id], count(id)), 0, entry(id).max)
		for heir: StringName in Balance.OLD_UPGRADES.get(id, [[]])[0]:
			owned[heir] = clampi(maxi(ceili(data.owned[id] / float(Balance.OLD_UPGRADES[id][1])), count(heir)), 0, entry(heir).max)
	if data.has("owned") and not data.get("zones", false):
		# Vor den Bereichen gab es Regale, Obst und Freifläche von Anfang an.
		for id: StringName in [&"gang", &"obst", &"ladestation"]:
			owned[id] = maxi(count(id), 1)
	stats.merge(data.get("stats", {}), true)
	if Repack.is_old(data):
		_repack()
	learned = data.get("learned", {}).duplicate()
	variety.from_save(data.get("variety", {}))
	# Ältere Spielstände kennen diesen Zähler noch nicht.
	if not data.get("stats", {}).has(&"bought"):
		stats[&"bought"] = stat(&"upgrades")
	_tiers.clear()
	for id: StringName in MILESTONES:
		while _is_tier_due(id):
			_tiers[id] = tier(id) + 1
	changed.emit()


## Kisten zählen heute zu viert, was früher eine war.
func _repack() -> void:
	for id: StringName in [&"crates", &"gripped"]:
		stats[id] *= Repack.MORE
	for good: StringName in sold:
		sold[good] *= Repack.MORE
	pace /= Repack.MORE
	shelf_pace /= Repack.MORE
	if goal >= GOALS.size() and TASKS[(goal - GOALS.size()) % TASKS.size()].stat in [&"crates", &"gripped"]:
		_task_from *= Repack.MORE


func _contracts(at: int) -> float:
	return pow(Balance.CONTRACT_STEP, at)


func _interval(at: int) -> float:
	return Game.ORDER_INTERVAL * pow(Balance.INTERVAL_STEP, at)


func _work_time(at: int) -> float:
	return Balance.WORK_TIME * pow(Balance.TRAINING_STEP, at)
