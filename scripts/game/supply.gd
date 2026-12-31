class_name Supply
extends Object
## Bestand gegen Bedarf, für alles, was ans Nachbestellen erinnert: Planungsleiste, Auftragskarten, Hinweis in der Halle.

## Was eine Ware gerade braucht. MISSING: bestellen. COMING: fehlt, ist aber unterwegs. TIGHT: reicht nur knapp.
enum {CALM, TIGHT, COMING, MISSING}

## Bleibt nach allen Aufträgen weniger als dieser Teil einer Palette übrig, ist es knapp.
const TIGHT_BELOW := 0.5


## Je gelisteter Ware {have, coming, need, missing, pallets, state}: Bestand mit den Händen, unterwegs, Bedarf aller offenen
## Aufträge, was danach noch fehlt, und wie viele Paletten das sind.
static func of(game: Game) -> Dictionary:
	var there := game.stock()
	var needs := {}
	for order in wanted(game):
		for good: StringName in order.lines:
			needs[good] = needs.get(good, 0) + order.lines[good]
	var result := {}
	for good in Goods.listed():
		var have: int = there.get(good, 0) + (game.player.carried.count(good) if game.player else 0)
		var coming := game.crates_coming(good)
		var need: int = needs.get(good, 0)
		var full := Goods.per_pallet(good)
		var missing := maxi(need - have - coming, 0)
		var state := CALM
		if missing > 0:
			state = MISSING
		elif coming > 0:
			state = COMING
		elif (need > 0 or have > 0) and have - need < full * TIGHT_BELOW:
			state = TIGHT
		result[good] = {"have": have, "coming": coming, "need": need, "missing": missing, "pallets": ceili(missing / float(full)), "state": state}
	return result


## Alle Paletten, die noch zu packen sind, auch die späteren eines großen Auftrags.
static func wanted(game: Game) -> Array:
	var result: Array = game.orders.duplicate()
	var jobs: Variant = game.get("jobs")
	if jobs:
		for job: Variant in jobs.list:
			result.append_array(job.ahead)
	return result


## Was der Knopf für alles Fehlende bestellen würde: {goods, price, want}. goods ist eine Zeile je Palette,
## so viele, wie Geld und Wareneingang hergeben; want zählt alle, die fehlen.
static func basket(game: Game, supply: Dictionary) -> Dictionary:
	var room := game.free_inbound_slots().size()
	var goods: Array[StringName] = []
	var price := 0
	var want := 0
	# Erst von jeder Ware eine, dann die zweite: So geht mit wenig Geld das meiste weiter.
	var most := 0
	for good: StringName in supply:
		want += supply[good].pallets
		most = maxi(most, supply[good].pallets)
	for turn in most:
		for good: StringName in supply:
			if supply[good].pallets > turn and goods.size() < room and price + game.delivery_price(good) <= game.money:
				goods.append(good)
				price += game.delivery_price(good)
	# Warum nicht alles hineinpasst: Der Wareneingang ist voll, oder das Geld reicht nicht.
	var cap := &"" if goods.size() >= want else &"platz" if goods.size() >= room else &"geld"
	return {"goods": goods, "price": price, "want": want, "cap": cap}
