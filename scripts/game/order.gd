class_name Order
extends RefCounted
## Kundenauftrag: bestimmte Kisten auf einer Palette in die richtige WA-Bahn.

const EXPRESS := Balance.EXPRESS
## Mehr Sorten hat kein Auftrag; so viele Zeilen brauchen Karte und Pickzettel.
const MOST_KINDS := 5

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
## Vom Personal fertig gepackt: Die Palette wartet am Versandstellplatz auf den Weg zur Warenabgabe.
var packed := false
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
## Zuschlag für einen festen, dichten Stapel ohne Eingedrücktes, nur bei Regalware.
var neat := 1.0
## Zuschlag für einen Stapel im Verband.
var bond := 1.0
## Abzug für Eingedrücktes, als Anteil am Lohn.
var damage := 0.0
## Zuschlag durch deine Fahrpraxis mit dem Fahrzeug, das die Palette trägt.
var practice := 1.0
## Zuschlag für erfüllte Besonderheiten.
var special := 1.0
## Ihre Zeilen in der Abrechnung.
var special_lines: Array[String] = []
var quirks: Array[Quirk] = []
## Der seltene Kunde dahinter (Rarities.LIST) oder leer, und um welchen Stempel es geht, ab 0.
var rare := &""
var rare_tier := 0
## So lange wartet ein besonderer Auftrag schon auf dich, statt ans Personal zu gehen.
var held := 0.0
## Der größere Auftrag, zu dem diese Palette gehört, oder null: Dann ist es der ganze.
var job: Job
## Aus dem Spielstand: seine Nummer, −1 = keiner.
var job_number := -1
## Bereitgestellt: wo die Palette steht, was darauf war, was sie einbringt und ob man sie selbst gepackt hat.
var place: Pallet
var contents := {}
var earned := 0
var by_hand := false
## Serie, Bestzeit und Besonderheiten zählen je Palette nur einmal, auch wenn man sie zurückholt.
var counted := false
## Welcher Teil des Lohns nach Abzug der Mängel bleibt, und welche es sind: missing, wrong, broken (Anzahl), shaky.
var share := 1.0
var flaws := {}


## sure: Diese Ware ist auf jeden Fall dabei. ready: schon ausgedachte Mischung aus Regalware, siehe MixAhead. there: Regalware, die auf Lager ist; der Kunde nimmt zuerst davon.
static func random(order_number: int, rng: RandomNumberGenerator, sure := &"", there: Array[StringName] = [], ready := {}) -> Order:
	var order := Order.new()
	order.number = order_number
	order.lane = rng.randi_range(0, Hall.outbound_gates().size() - 1)
	var kind := _kind_for(order_number, rng, sure)
	var goods := Goods.on_sale(kind)
	# Ohne ein einziges Abteil bliebe der Kunde sonst ganz ohne Wahl.
	if goods.is_empty():
		goods = Goods.of(kind)
	if sure and sure not in goods:
		goods.append(sure)
	var packs := goods.filter(Goods.is_pack)
	if packs and (Goods.is_pack(sure) if sure else packs.size() == goods.size()):
		order.lines = ready if ready else mix(order_number, rng, sure, packs, there)
	else:
		order.lines = _crates(order_number, rng, sure, goods.filter(func(good: StringName) -> bool: return not Goods.is_pack(good)))
	order._price()
	return order


func _price() -> void:
	var pay := Balance.ORDER_FEE + Balance.KIND_FEE * lines.size() + Balance.FEE_GROWTH * clampi(number - 1, 0, Balance.GROWTH_ORDERS)
	for good: StringName in lines:
		pay += roundi(lines[good] * Goods.sell(good))
	reward = roundi(pay * (Balance.SHELF_FACTOR if is_stacked() else 1.0) * (EXPRESS if is_express() else 1.0))


## Kürzt auf so viele Kisten aus höchstens zwei Sorten, gleichmäßig in ganzen Griffen, und rechnet den Lohn neu. Für den ersten Auftrag im Rundgang.
func shorten(crates_left: int) -> void:
	if crates() <= crates_left or is_stacked():
		return
	var kinds := lines.keys().slice(0, 2)
	var short := {}
	for i in kinds.size():
		var part := ceili(float(crates_left) / kinds.size() / Balance.GRIP_CRATES) * Balance.GRIP_CRATES if i == 0 else crates_left - int(short[kinds[0]])
		short[kinds[i]] = mini(part, lines[kinds[i]])
	lines = short
	_price()


## Regalware: so viele Packungen, dass sie ordentlich gestapelt eine Palette füllen, von unten nach oben.
## Eine Mischung aus Regalware, die aufgeht: {Ware: Packungen}. Läuft auch im Hintergrund.
static func mix(order_number: int, rng: RandomNumberGenerator, sure: StringName, listed: Array[StringName], there: Array[StringName]) -> Dictionary:
	var chilled := listed.filter(Goods.is_cool)
	if chilled and (Goods.is_cool(sure) or sure == &"" and rng.randf() < Balance.COOL_SHARE):
		# Kühlware steht nie mit anderem auf einer Palette.
		var cold := Stack.invent(chilled, Balance.COOL_STAGE, rng, sure, Balance.INVENT_LONG)
		if cold:
			return cold
		sure = &""
	listed = listed.filter(func(good: StringName) -> bool: return not Goods.is_cool(good))
	var stage := stage_for(listed.size())
	var kinds: Vector2i = stage.kinds
	var pool := listed.filter(func(good: StringName) -> bool: return good in there)
	# Ist zu wenig auf Lager, fragt der Kunde auch nach anderem aus dem Sortiment.
	for good in listed:
		if good not in pool and pool.size() < kinds.y:
			pool.append(good)
	if sure == &"":
		# Reihum, sonst kämen fast nur schwere Waren vor: Leichtes und Empfindliches passt erst oben darauf.
		var news := listed.filter(func(good: StringName) -> bool: return good in Goods.unsold).slice(0, Balance.NEW_GOODS_AT_ONCE)
		var picks: Array = news if news and rng.randf() < Balance.NEW_GOOD_SHARE else pool
		sure = picks[rng.randi_range(0, picks.size() - 1)]
	var result := _gentle(pool, stage, rng, sure)
	if result.is_empty():
		result = _gentle(listed, stage, rng, sure)
	# Mit manchen Waren geht es selten auf: lange suchen, zuletzt ohne sie. Ein leerer Auftrag wäre eine Sackgasse.
	var loose := {"kinds": Vector2i(2, MOST_KINDS), "shapes": 1, "same": Balance.MOST_GRIPS}
	if result.is_empty():
		result = Stack.invent(listed, loose, rng, sure, Balance.INVENT_LONG)
	return result if result else Stack.invent(listed, loose, rng, &"", Balance.INVENT_LONG)


## Eine Mischung, in der noch nie Verkauftes nur in kleiner Menge vorkommt, wenn sich in ein paar Versuchen eine findet.
static func _gentle(pool: Array[StringName], stage: Dictionary, rng: RandomNumberGenerator, sure: StringName) -> Dictionary:
	var best := {}
	var least := INF
	for attempt in Balance.NEW_GOOD_TRIES if pool.any(func(good: StringName) -> bool: return good in Goods.unsold) else 1:
		var lines := Stack.invent(pool, stage, rng, sure)
		var most := 0.0
		for good: StringName in lines:
			if good in Goods.unsold:
				most = maxf(most, float(lines[good]) / Goods.grip(good))
		if lines and most < least:
			best = lines
			least = most
		if lines.is_empty() or least <= Balance.NEW_GOOD_GRIPS:
			break
	return best


## Wie knifflig es ist, wächst mit dem Sortiment und damit mit der Lagerstufe.
static func stage_for(listed: int) -> Dictionary:
	var level := 1
	while level < Packs.levels().size() and Goods.packs_at(level).size() < listed:
		level += 1
	level += int(Stack.strict().level)
	return Balance.SHELF_STAGES.filter(func(stage: Dictionary) -> bool: return stage.level <= maxi(level, 1)).back()


## Obst in Kisten: immer eine ganze Palette in vollen Lagen.
static func _crates(order_number: int, rng: RandomNumberGenerator, sure: StringName, goods: Array[StringName]) -> Dictionary:
	var lines := {}
	# Mit der Zeit kommen mehr Sorten auf eine Palette.
	var span := Balance.ORDER_KINDS
	var kinds := mini(rng.randi_range(span.x + int(order_number >= Balance.MORE_KINDS_FROM), clampi(span.x + order_number / 3, span.x, span.y)) + int(Variety.place(&"kinds", 0)), goods.size())
	for i in kinds:
		lines[goods.pop_at(goods.find(sure) if i == 0 and sure else rng.randi_range(0, goods.size() - 1))] = Balance.GRIP_CRATES
	# Die übrigen Lagen verteilen sich auf die Sorten.
	var chosen := lines.keys()
	for layer in Balance.PALLET_LAYERS - kinds:
		lines[chosen[rng.randi_range(0, kinds - 1)]] += Balance.GRIP_CRATES
	return lines


## Obst oder Regalware? Gemischt wird nie. Gibt es eine der beiden nicht, bleibt die andere.
static func _kind_for(order_number: int, rng: RandomNumberGenerator, sure: StringName) -> StringName:
	if sure:
		return Goods.store(sure)
	if Goods.of(&"boden").is_empty():
		return &"regal"
	if Goods.on_sale(&"regal").is_empty():
		return &"boden"
	if order_number <= Balance.FRUIT_FIRST:
		return &"boden"
	return &"regal" if order_number == Balance.FRUIT_FIRST + 1 or rng.randf() < Variety.place(&"shelf", Balance.SHELF_SHARE) else &"boden"


## Obst (&"boden") oder Regalware (&"regal").
## Auftragsgrößen auf dieser Lagerstufe: {Paletten: Gewicht}.
static func sizes_at(level: int) -> Dictionary:
	var result := {1: 1}
	for step in Balance.JOB_SIZES:
		if level >= int(step.level):
			result = step.sizes
	return result


static func smallest_job(level: int) -> int:
	return sizes_at(level).keys().min()


## So groß ist der kleinere Auftrag, den es immer zur Auswahl gibt: kleiner als die üblichen, und nie mehr, als dieses Tempo
## (Sekunden je Palette, 0 = unbekannt) in einem Arbeitstag schafft.
static func small_job(level: int, pallet_time := 0.0) -> int:
	var most := maxi(smallest_job(level) - 1, 1)
	return clampi(floori(Balance.SMALL_JOB_TIME / pallet_time), 1, most) if pallet_time > 0.0 else most


## Wie viele Paletten der nächste Auftrag auf dieser Lagerstufe hat.
static func job_size(level: int, rng: RandomNumberGenerator) -> int:
	var sizes := sizes_at(level)
	var left := rng.randi_range(1, sizes.values().reduce(func(sum: int, weight: int) -> int: return sum + weight, 0))
	for size: int in sizes:
		left -= int(sizes[size])
		if left <= 0:
			return size
	return 1


func kind() -> StringName:
	return Goods.store(lines.keys()[0]) if lines else &"boden"


## Kommt die Ware in eigenen Verpackungen, die man selbst anordnet?
func is_stacked() -> bool:
	return not lines.is_empty() and Goods.is_pack(lines.keys()[0])


## Wie gut der Stapel ist: Prämie für fest, dicht und heil, Abzug für Eingedrücktes.
func rate(pallet: Pallet) -> void:
	neat = 1.0
	bond = 1.0
	damage = 0.0
	if not is_stacked() or pallet.stack == null:
		return
	var broken := pallet.stack.hurt()
	damage = minf(Balance.CRUSH_COST * broken / maxi(crates(), 1), Balance.CRUSH_MOST)
	if broken == 0 and pallet.stack.risk() < 0.5 and pallet.stack.density() >= Balance.NEAT_DENSITY:
		neat = Balance.NEAT_FACTOR
		if pallet.stack.bond() >= Balance.BOND_SHARE:
			bond = Balance.BOND_FACTOR


## Was an der Palette nicht stimmt und was das kostet. Bezahlt wird, was richtig daraufsteht, nach Wert und nach Arbeit,
## je nachdem, was weniger ist: Nur das Teure oder nur das Einfache abzugeben lohnt sich nie.
func check(pallet: Pallet) -> void:
	share = 1.0
	flaws = {}
	var state := PalletCheck.of(self, pallet)
	var sum := func(goods: Dictionary) -> int: return goods.values().reduce(func(all: int, count: int) -> int: return all + count, 0)
	var missing: int = sum.call(state.missing)
	var wrong: int = sum.call(state.extra) + sum.call(state.wrong)
	if missing:
		flaws.missing = missing
		var value := Vector2.ZERO
		var labour := Vector2.ZERO
		for good: StringName in lines:
			var right: int = lines[good] - state.missing.get(good, 0)
			value += Vector2(right, lines[good]) * Goods.sell(good)
			labour += Vector2(Goods.in_crates(good, right), Goods.in_crates(good, lines[good]))
		var part := minf(value.x / value.y, labour.x / labour.y)
		share = maxf(part - Balance.MISSING_CUT * (1.0 - part), 0.0)
	if wrong:
		flaws.wrong = wrong
	if state.broken > 0:
		flaws.broken = state.broken
	if state.risk >= Balance.SHAKY_RISK:
		flaws.shaky = true
		share *= 1.0 - Balance.SHAKY_CUT
	if missing or wrong:
		# Alle Zuschläge gibt es nur für eine vollständige Palette.
		haste = 1.0
		clean = 1.0
		neat = 1.0
		bond = 1.0
		special = 1.0
		special_lines = []


## Die Mängel in wenigen Worten.
func flaw_text() -> String:
	var parts: PackedStringArray = []
	if flaws.has("missing"):
		parts.append(tr("%d fehlen") % flaws.missing)
	if flaws.has("wrong"):
		parts.append(tr("%d zu viel") % flaws.wrong)
	if flaws.has("broken"):
		parts.append(tr("%d kaputt") % flaws.broken)
	if flaws.has("shaky"):
		parts.append(tr("wackelt"))
	return ", ".join(parts)


## Zuschlag, weil die Palette zu einem größeren Auftrag gehört.
func size_factor() -> float:
	return 1.0 + Balance.JOB_BONUS[job.size] if job else 1.0


func to_save() -> Array:
	return [number, lane, reward, lines.duplicate(), rush, quirks.map(func(quirk: Quirk) -> Array: return quirk.to_save()),
			held, rare, rare_tier, job.number if job else -1, packed]


static func from_save(entry: Array) -> Order:
	var order := Order.new()
	order.number = entry[0]
	order.lane = entry[1]
	order.reward = entry[2]
	order.lines = entry[3]
	# Ältere Spielstände kennen den Eilauftrag noch nicht.
	order.rush = entry[4] if entry.size() > 4 else 0.0
	for quirk: Array in entry[5] if entry.size() > 5 else []:
		if Quirk.from_save(quirk):
			order.quirks.append(Quirk.from_save(quirk))
	order.held = entry[6] if entry.size() > 6 else 0.0
	if entry.size() > 8 and Rarities.LIST.has(entry[7]):
		order.rare = entry[7]
		order.rare_tier = clampi(entry[8], 0, Rarities.MEDALS.size() - 1)
	order.job_number = entry[9] if entry.size() > 9 else -1
	order.packed = entry.size() > 10 and entry[10]
	return order


## An ein anderes Tor. Der Aufpreis fürs Express-Tor steckt im Grundlohn und wandert mit.
func move_to(new_lane: int) -> void:
	var before := is_express()
	lane = new_lane
	if is_express() != before:
		reward = roundi(reward * EXPRESS if is_express() else reward / EXPRESS)


## Arbeit in Kisten gerechnet, für die Bestzeit.
func effort() -> int:
	return roundi(_in_crates() * (Balance.SHELF_EFFORT if is_stacked() else 1.0))


func _in_crates() -> float:
	var result := 0.0
	for good: StringName in lines:
		result += Goods.in_crates(good, lines[good])
	return result


## Was als verkauft zählt.
func sold() -> int:
	return roundi(_in_crates())


## Bringt die Sorten in die Reihenfolge, in der man an ihnen vorbeikommt: Alle Anzeigen folgen ihr.
## Regalware steht so, wie man sie stapelt, das Schwere zuerst. ways: Ware -> Stelle auf dem Weg.
func sort_lines(ways: Dictionary) -> void:
	if is_stacked():
		return
	var goods := lines.keys()
	var fixed := fixed_goods()
	goods.sort_custom(func(a: StringName, b: StringName) -> bool:
		# Was unten liegen muss, kommt zuerst, auch wenn der Weg länger wird.
		if a in fixed or b in fixed:
			return a in fixed and (b not in fixed or fixed.find(a) < fixed.find(b))
		var first: float = ways.get(a, INF)
		var second: float = ways.get(b, INF)
		return first < second if first != second else Goods.all().keys().find(a) < Goods.all().keys().find(b))
	if goods == lines.keys():
		return
	var sorted := {}
	for good: StringName in goods:
		sorted[good] = lines[good]
	lines = sorted


## Was eine gefragte Ware auf den Grundpreis aufschlägt.
func extra_for(good: StringName, factor: float) -> int:
	return roundi(lines.get(good, 0) * Goods.sell(good) * (factor - 1.0) * (EXPRESS if is_express() else 1.0) * (Balance.SHELF_FACTOR if is_stacked() else 1.0)) if good else 0


func is_express() -> bool:
	return lane == Hall.EXPRESS_LANE


func rush_clock() -> String:
	return clock(rush)


static func clock(time: float) -> String:
	var left := ceili(time)
	return "%d:%02d" % [left / 60, left % 60]


## So viele Griffe sind es, siehe Goods.units_in().
func units() -> int:
	var result := 0
	for good: StringName in lines:
		result += Goods.units_in(good, lines[good])
	return result


func crates() -> int:
	var result := 0
	for amount: int in lines.values():
		result += amount
	return result


## Der Auftrag, zu dem die Palette am besten passt; solange nichts gepackt ist, der eilige oder
## der älteste. Oder null. hand: Kisten, die man schon für die Palette trägt. Ist die Palette noch leer, muss der Auftrag
## wenigstens sie wollen: Sonst hielte man, sobald ein anderer eilig wird, Ware in der Hand, die nirgends mehr hingehört.
static func best_for(orders: Array[Order], pallet: Pallet, hand: Array = []) -> Order:
	var best: Order = null
	var least := INF
	var started := pallet != null and not pallet.crates.is_empty()
	for order in orders:
		# Bei Gleichstand gewinnt, was drängt.
		var wrong := (order.misfit(pallet, hand) if started else order.unwanted(hand)) - order.pull()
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


func unwanted(hand: Array) -> int:
	return hand.filter(func(good: StringName) -> bool: return not lines.has(good)).size()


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
	for good: StringName in lines:
		result += absi(lines[good] - contents.get(good, 0))
	for good: StringName in contents:
		if not lines.has(good):
			result += contents[good]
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
func in_sequence(pallet: Pallet) -> bool:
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
			parts.append(tr("%d× %s fehlt") % [Goods.units_in(good, missing), Goods.title(good)])
		elif missing < 0:
			parts.append(tr("%d× %s zu viel") % [Goods.units_in(good, -missing), Goods.title(good)])
	return ", ".join(parts)
