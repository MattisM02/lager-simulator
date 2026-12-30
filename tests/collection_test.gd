extends TestCase
## Seltene Kunden, Tagesrekorde und die Sammlung im Laden.

var _game: Game


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	_game.orders.clear()
	_game._order_timer = INF
	_game._rush_timer = INF
	_game._demand_timer = INF
	await physics_frames(3)


func clean_up() -> void:
	Site.current = 0
	Variety.guest = -1
	await super()


func _fruit(number: int) -> Order:
	var order := Order.new()
	order.number = number
	order.lines = {&"aepfel": 8, &"gurken": 8, &"zitronen": 4}
	order.reward = 100
	return order


## Kennt alle Besonderheiten.
func _knowing() -> Variety:
	var variety := Variety.new()
	variety.start(7)
	for id: StringName in Variety.QUIRKS:
		variety.seen[id] = true
	return variety


func test_rare_customers_are_listed_right() -> void:
	var told := {}
	for id: StringName in Rarities.LIST:
		var row: Dictionary = Rarities.LIST[id]
		check(row.kind in [&"boden", &"regal"], "%s: Welche Ware?" % id)
		check(not row.has("also") or Rarities.ALSO.has(row.also), "%s verlangt Unbekanntes" % id)
		for quirk: StringName in row.quirks:
			check(quirk != &"paar" and Variety.QUIRKS[quirk].get("only", row.kind) == row.kind, "%s: %s passt nicht zur Ware" % [id, quirk])
			check((Variety.QUIRKS[quirk].steps as Array).size() >= Rarities.MEDALS.size(), "%s hat nicht für jeden Stempel eine Stufe" % quirk)
		var asks := [row.kind, row.quirks, row.get("also", &"")]
		check(not told.has(asks), "%s verlangt dasselbe wie %s" % [id, told.get(asks)])
		told[asks] = id


func test_rare_customers_come_now_and_then() -> void:
	var variety := _knowing()
	check(not variety.dress_rare(_fruit(1), Balance.RARE_AFTER - 1), "Zu früh")
	var order := _fruit(2)
	check(variety.dress_rare(order, Balance.RARE_AFTER) and order.rare != &"", "Kommt nicht")
	check(order.quirks.size() == (Rarities.LIST[order.rare].quirks as Array).size() and order.rare_tier == 0, "Verlangt etwas anderes")
	check(Rarities.LIST[order.rare].kind == &"boden", "Falsche Ware")
	check(not variety.dress_rare(_fruit(3), Balance.RARE_AFTER + Balance.RARE_EVERY - 1), "Gleich noch einer")
	var next := _fruit(4)
	check(variety.dress_rare(next, Balance.RARE_AFTER + Balance.RARE_EVERY) and next.rare != order.rare, "Zweimal derselbe hintereinander")
	var again := _knowing()
	var same := _fruit(2)
	again.dress_rare(same, Balance.RARE_AFTER)
	check(same.rare == order.rare, "Gleicher Startwert, anderer Kunde")
	var fresh := Variety.new()
	fresh.start(7)
	check(not fresh.dress_rare(_fruit(2), 500), "Verlangt, was man noch nie gesehen hat")


## Wer immer alles schafft, hat irgendwann alle Stempel, und dann kommt keiner mehr.
func test_every_stamp_can_be_won() -> void:
	var variety := _knowing()
	var tiers := []
	for i in 400:
		var order := _fruit(i + 1)
		if variety.dress_rare(order, Balance.RARE_AFTER + i * Balance.RARE_EVERY):
			tiers.append(order.rare_tier)
			variety.win_rare(order.rare, order.rare_tier)
	var fruit := Rarities.LIST.keys().filter(func(id: StringName) -> bool: return Rarities.LIST[id].kind == &"boden")
	check(fruit.all(func(id: StringName) -> bool: return variety.stamps.get(id, 0) >= 2), "Es fehlt: %s" % [variety.stamps])
	check(tiers.max() == 2, "Gold kommt nie vor")
	variety.win_rare(&"zoo", 2)
	variety.win_rare(&"zoo", 0)
	check(variety.stamps[&"zoo"] == 3, "Ein leichterer Stempel nimmt einen schwereren weg")


func test_a_rare_customer_pays_only_when_all_is_met() -> void:
	await _start()
	var pallet := Pallet.create()
	_game.add_child(pallet)
	for good: StringName in [&"aepfel", &"gurken"]:
		for i in 4:
			pallet.crates.append(good)
	var order := _fruit(5)
	order.lines = {&"aepfel": 4, &"gurken": 4}
	order.rare = &"hotel"
	order.rare_tier = 1
	var stack := Quirk.new(&"folge", 0)
	stack.goods.assign([&"aepfel"])
	order.quirks = [stack, Quirk.new(&"ruhig", 1)]
	pallet.strain = 0.0
	var plain := order.quirks[0].pay(pallet) * order.quirks[1].pay(pallet)
	order.clean = 1.0
	check(is_equal_approx(QuirkWatch.factor(order, pallet), plain), "Ohne saubere Fahrt gibt es den Stempel trotzdem")
	order.clean = 1.1
	check(is_equal_approx(QuirkWatch.factor(order, pallet), plain * Balance.RARE_PAY[1]), "Alles geschafft, aber nicht mehr Lohn")
	check(QuirkWatch.lines(order, pallet).size() == 3, "Die Abrechnung nennt den Kunden nicht: %s" % [QuirkWatch.lines(order, pallet)])
	_game.quirk_watch.settle(order, pallet)
	check(_game.progress.variety.stamps.get(&"hotel") == 2, "Kein Stempel")
	pallet.jolted = true
	check(is_equal_approx(QuirkWatch.factor(order, pallet), order.quirks[0].pay(pallet)), "Angestoßen, und trotzdem zufrieden")


func test_a_missed_window_makes_it_an_ordinary_order() -> void:
	await _start()
	var order := _fruit(6)
	order.rare = &"feuerwehr"
	var window := Quirk.new(&"fenster", 0)
	window.left = 0.5
	order.quirks = [window]
	_game.orders.append(order)
	_game.quirk_watch.run_clocks(1.0)
	check(order.rare == &"" and order.quirks.is_empty(), "Der Abholer ist weg, der Kunde noch da")


func test_the_collection_survives_a_save() -> void:
	await _start()
	var order := _fruit(7)
	order.rare = &"schule"
	order.rare_tier = 2
	order.quirks = [Quirk.new(&"ruhig", 2)]
	_game.orders.append(order)
	var variety := _game.progress.variety
	variety.stamps = {&"schule": 2}
	variety.records = {&"ernte": 5}
	variety.rare_at = 90
	variety.rare_last = &"schule"
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	variety.stamps = {}
	variety.records = {}
	data.progress.variety.stamps["gibtesnicht"] = 3
	_game.orders.clear()
	_game.from_save(data)
	check(_game.orders[0].rare == &"schule" and _game.orders[0].rare_tier == 2, "Der Kunde ist vergessen")
	var now := _game.progress.variety
	check(now.stamps == {&"schule": 2} and now.records == {&"ernte": 5}, "Sammlung: %s %s" % [now.stamps, now.records])
	check(now.rare_at == 90 and now.rare_last == &"schule", "Wann zuletzt einer da war, fehlt")
	# Ein Stand von früher kennt nichts davon.
	for key: String in ["stamps", "records", "rare_at", "rare_last"]:
		data.progress.variety.erase(key)
	data.orders[0].resize(7)
	_game.orders.clear()
	_game.from_save(data)
	check(_game.orders[0].rare == &"" and _game.progress.variety.stamps.is_empty(), "Alter Stand hat Stempel")


func test_every_special_day_has_marks() -> void:
	for id: StringName in Variety.DAYS:
		if not DayRecords.has(id):
			check(id == &"normal", "%s ohne Rekord" % id)
			continue
		var marks: Array = DayRecords.COUNTS[DayRecords.counts(id)].marks
		check(marks.size() == Rarities.MEDALS.size() and marks[0] < marks[1] and marks[1] < marks[2], "%s: %s" % [id, marks])
		check(DayRecords.medals(id, marks[0] - 1) == 0 and DayRecords.medals(id, marks[1]) == 2 and DayRecords.medals(id, 99) == 3, "%s zählt falsch" % id)
		check(DayRecords.next_mark(id, marks[0]) == marks[1] and DayRecords.next_mark(id, 99) == 0, "%s: nächste Marke" % id)
	check(DayRecords.counts(&"glas") == &"clean" and DayRecords.counts(&"sonder") == &"quirks" and DayRecords.counts(&"ernte") == &"own", "Es zählt das Falsche")


## Jede Marke zahlt einmal, ein schwächerer Tag kostet nichts.
func test_a_record_pays_once() -> void:
	await _start()
	var day := _game.day
	var results: Array[Dictionary] = []
	day.ended.connect(func(result: Dictionary) -> void: results.append(result))
	for own: int in [Balance.RECORD_OWN[1], Balance.RECORD_OWN[1], 1, Balance.RECORD_OWN[2]]:
		day.arrive()
		day.open_shift(&"ernte", &"tempo")
		await physics_frames(2)
		_game.progress.stats[&"own"] += own
		_game.progress.stats[&"earned"] += 1000
		day.come_home()
	check(results[0].record.medals == 2 and results[0].record.fresh == 2, "Erster Tag: %s" % [results[0].get("record")])
	check(results[0].record.pay == roundi(1000 * (Balance.RECORD_PAY[0] + Balance.RECORD_PAY[1])), "Zahlt %d" % results[0].record.pay)
	check(not results[1].has("record") and not results[2].has("record"), "Gleich viel oder weniger gilt als Rekord")
	check(results[3].record.fresh == 1 and results[3].record.medals == 3, "Gold: %s" % [results[3].get("record")])
	check(_game.progress.variety.records[&"ernte"] == Balance.RECORD_OWN[2], "Gemerkt: %s" % [_game.progress.variety.records])


## Ein Tag, der vor den Rekorden begonnen hat, zählt nicht alles von früher mit.
func test_an_older_day_starts_counting_from_now() -> void:
	await _start()
	var day := _game.day
	_game.progress.variety.done = {&"ruhig": [9]}
	var data := day.to_save()
	(data.before as Dictionary).erase(&"quirks")
	day.from_save(data)
	check(int(day._before[&"quirks"]) == 9, "Zählt ab %s" % [day._before.get(&"quirks")])


func test_the_card_names_the_customer_and_fits() -> void:
	await _start()
	var cards: OrderCards = _game.find_children("*", "OrderCards", true, false)[0]
	for language: String in ["de", "en"]:
		TranslationServer.set_locale(language)
		for id: StringName in Rarities.LIST:
			_game.orders.clear()
			var order := _fruit(150)
			order.rare = id
			order.rare_tier = 2
			for quirk: StringName in Rarities.LIST[id].quirks:
				order.quirks.append(Quirk.new(quirk, 0))
			_game.orders.append(order)
			for i in 3:
				await get_tree().process_frame
			cards.refresh()
			var card := cards.cards()[0]
			check(card._rare.visible and card._rare_name.text.begins_with(Words.of(Rarities.name_of(id))), "%s steht nicht da" % id)
			check(card.get_combined_minimum_size().x <= OrderCards.WIDTH, "%s (%s): Karte ist %.0f breit" % [id, language, card.get_combined_minimum_size().x])
	TranslationServer.set_locale("de")


func test_the_collection_opens_in_the_shop() -> void:
	await _start()
	var shop: Shop = (_game.get_node("Hud") as Hud)._shop
	var variety := _game.progress.variety
	variety.stamps = {&"zoo": 2}
	variety.records = {&"ernte": Balance.RECORD_OWN[0]}
	variety.seen[&"ernte"] = true
	shop.open()
	shop._show_page(3)
	await physics_frames(3)
	var page := shop._collection
	check(page.visible and page._rare_sum.text.begins_with("2 /") and page._day_sum.text.begins_with("1 /"), "%s, %s" % [page._rare_sum.text, page._day_sum.text])
	check(page._days[&"ernte"]._name.text == Words.of("Erntetag") and page._days[&"andrang"]._name.text == "?" and not page._days[&"andrang"]._row.visible, "Verrät, was man noch nicht kennt")
	check(page._days.values().filter(func(tile: Control) -> bool: return tile.visible).size() == CollectionPage.COLUMNS, "Mehr als eine Reihe Fragezeichen")
	check(not shop._scroll.clip_contents, "Passt nicht ohne Schieben: %.0f von %.0f" % [page.get_minimum_size().y, shop._room().y])


func test_the_morning_shows_what_to_beat() -> void:
	await _start()
	check(DayRecords.line(&"ernte", 0) == "Bronze ab %d selbst verladen" % Balance.RECORD_OWN[0], DayRecords.line(&"ernte", 0))
	check(DayRecords.line(&"ernte", 99) == "Rekord: 99 selbst verladen", DayRecords.line(&"ernte", 99))
	var view: MeetingView = (_game.get_node("Hud") as Hud)._meeting
	view.ids.assign([&"ernte"])
	view._second = false
	view._fill()
	var texts := view._cards.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	check(DayRecords.line(&"ernte", 0) in texts, "Die Karte nennt keine Marke: %s" % [texts])


## Neues kommt der Reihe nach, und auch wer zu Hause ist, wo man zu Gast wäre, wartet nicht länger.
func test_there_is_always_an_unknown_day_soon() -> void:
	for home in 5:
		Site.current = home
		var variety := Variety.new()
		variety.start(3)
		var last := 1
		var longest := 0
		for number in range(2, 90):
			var days := Briefing.days(variety, number)
			var unknown := days.filter(func(id: StringName) -> bool: return not variety.seen.has(id) and id != &"normal")
			check(unknown.size() <= 2, "Tag %d: Nur Unbekanntes zur Wahl" % number)
			variety.begin_day(number, unknown[0] if unknown else days[0])
			if unknown:
				longest = maxi(longest, number - last)
				last = number
		check(longest <= Balance.NEW_DAY_LATEST, "Standort %d: %d Tage nichts Neues" % [home, longest])
		check(variety.seen.size() >= Variety.DAYS.size() - 2, "Standort %d: nur %d Tage gesehen" % [home, variety.seen.size()])
	Site.current = 0


## Steht der zweite Auftrag auf dem Klemmbrett, zeigt seine Karte trotzdem, was er Besonderes verlangt.
func test_the_order_on_the_board_keeps_its_customer() -> void:
	await _start()
	var cards: OrderCards = _game.find_children("*", "OrderCards", true, false)[0]
	var orders: Array[Order] = [_fruit(150), _fruit(151)]
	orders[1].rare = &"schule"
	orders[1].quirks = [Quirk.new(&"ruhig", 0)]
	cards._lay_out(orders, 600.0, {}, false, orders[1])
	var card := cards.cards()[1]
	check(card._rare.visible and card._quirks[0].visible and not card._top.visible, "Die Karte ist leer")
	check(cards.cards()[0]._slim, "Der andere Auftrag ist nicht schmal")


# --- Doppeltage ---------------------------------------------------------------------------------


## Alle einzelnen Tage sind bekannt, Doppeltage noch keiner.
func _seasoned(value := 3) -> Variety:
	var variety := Variety.new()
	variety.start(value)
	for id: StringName in Variety.DAYS:
		variety.seen[id] = true
	return variety


func test_a_double_day_is_both_at_once() -> void:
	var variety := _seasoned()
	variety.begin_day(90, &"ernte+weile")
	check(variety.today == &"ernte+weile", "Nicht gewählt: %s" % variety.today)
	for key: StringName in [&"store", &"buy", &"rush", &"clean"]:
		var wanted: float = Variety.DAYS[&"ernte"].effects.get(key, 1.0) * Variety.DAYS[&"weile"].effects.get(key, 1.0)
		check(is_equal_approx(variety.effect(key), wanted), "%s: %.2f statt %.2f" % [key, variety.effect(key), wanted])
	variety.begin_day(91, &"andrang+saison")
	check(is_equal_approx(variety.effect(&"interval"), 0.6 * 0.5), "Gleiche Faktoren malnehmen sich nicht")
	variety.begin_day(92, &"glas+gast_hafen")
	check(Variety.guest == 1 and is_equal_approx(Briefing.day_effects(&"glas+gast_hafen").get(&"clean", 1.0),
			1.25 * Variety.PLACES[1].effects.get(&"clean", 1.0)), "Der Gast fehlt")
	check(not Variety.is_day(&"ernte+quatsch") and not Variety.is_day(&"quatsch"), "Kennt Tage, die es nicht gibt")


## Beide zählen für ihren eigenen Rekord, das Paar nur, soweit am selben Tag beides reicht.
func test_a_double_day_counts_for_all_three() -> void:
	var variety := _seasoned()
	variety.begin_day(90, &"ernte+glas")
	variety.score({&"own": Balance.RECORD_OWN[2], &"clean": Balance.RECORD_CLEAN[0], &"quirks": 0})
	check(variety.records == {&"ernte+glas": 1, &"ernte": Balance.RECORD_OWN[2], &"glas": Balance.RECORD_CLEAN[0]}, "%s" % variety.records)
	variety.score({&"own": 0, &"clean": Balance.RECORD_CLEAN[2], &"quirks": 0})
	check(variety.records[&"ernte+glas"] == 1, "Zwei halbe Tage gelten als ein ganzer")
	var last := variety.score({&"own": Balance.RECORD_OWN[2], &"clean": Balance.RECORD_CLEAN[2], &"quirks": 0})
	check(last[0].day == &"ernte+glas" and last[0].medals == 3 and last[0].fresh == 2, "Gold zählt nicht: %s" % [last])
	check(last[1].fresh == 0 and last[2].fresh == 0, "Marken zweimal bezahlt")


func test_double_days_come_one_after_another() -> void:
	var variety := _seasoned()
	for number in range(1, Balance.TWIN_AFTER):
		check(not variety.offers(number, 4).any(Variety.is_twin), "Schon am Tag %d" % number)
	var last := Balance.TWIN_AFTER - Balance.TWIN_EVERY
	for number in range(Balance.TWIN_AFTER, 400):
		var days := Briefing.days(variety, number)
		check(days.size() == 3 and days.all(func(id: StringName) -> bool: return days.count(id) == 1), "Tag %d: %s" % [number, days])
		var fresh := days.filter(func(id: StringName) -> bool: return not variety.seen.has(id))
		if fresh:
			var both := Variety.parts(fresh[0])
			check(both.size() == 2 and DayRecords.counts(both[0]) != DayRecords.counts(both[1]), "Zählt zweimal dasselbe: %s" % fresh[0])
			check(number - last <= Balance.TWIN_EVERY, "%d Tage nichts Neues" % (number - last))
			last = number
		variety.begin_day(number, fresh[0] if fresh else days[0])
	check(400 - last <= Balance.TWIN_EVERY and variety.twins_seen() == (399 - Balance.TWIN_AFTER) / Balance.TWIN_EVERY + 1, "Nur %d" % variety.twins_seen())


## Wer einen neuen auslässt, verliert ihn nicht. Und jedes Spiel mischt anders, dasselbe aber immer gleich.
func test_a_skipped_double_day_waits() -> void:
	var variety := _seasoned()
	var first := variety._twins_for(Balance.TWIN_AFTER)
	for number in range(Balance.TWIN_AFTER, Balance.TWIN_AFTER + 12):
		check(variety._twins_for(number) == first, "Weg am Tag %d" % number)
		variety.begin_day(number, &"ernte")
	check(_seasoned()._twins_for(Balance.TWIN_AFTER) == first, "Derselbe Startwert, anderer Tag")
	check(range(4, 12).any(func(value: int) -> bool: return _seasoned(value)._twins_for(Balance.TWIN_AFTER) != first), "In jedem Spiel dasselbe")


func test_a_double_day_survives_saving() -> void:
	var variety := _seasoned()
	variety.begin_day(90, &"ernte+glas")
	variety.score({&"own": 9, &"clean": 9, &"quirks": 0})
	var other := Variety.new()
	other.from_save(variety.to_save())
	check(other.today == &"ernte+glas" and other.records == variety.records and other.twins_seen() == 1, "Verloren")
	var data := variety.to_save()
	data.today = &"ernte+gibtsnicht"
	data.records[&"ernte+gibtsnicht"] = 2
	other.from_save(data)
	check(other.today == &"normal" and other.records == variety.records, "Unbekanntes nicht verworfen")


## Karte am Morgen, Bilanz am Abend und Sammlung zeigen ihn, und die Bilanz zahlt jede neue Marke.
func test_a_double_day_is_shown() -> void:
	await _start()
	var variety := _game.progress.variety
	var id := &"grossmarkt+kunststueck"
	var view: MeetingView = (_game.get_node("Hud") as Hud)._meeting
	view.ids.assign([id, &"ernte", &"glas"])
	view._second = false
	view._fill()
	var texts := view._cards.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	check("Großmarkt + Kunststück" in texts and DayRecords.line(id, 0) in texts, "Karte: %s" % [texts])
	check(DayRecords.line(id, 0) == "Bronze: %d selbst verladen + %d Besonderheiten" % [Balance.RECORD_OWN[0], Balance.RECORD_QUIRKS[0]], DayRecords.line(id, 0))
	check(DayRecords.line(id, 3).begins_with("Geschafft"), DayRecords.line(id, 3))
	variety.begin_day(90, &"ernte+glas")
	_game.day._count()
	_game.progress.stats[&"own"] += Balance.RECORD_OWN[0]
	_game.progress.stats[&"clean"] += Balance.RECORD_CLEAN[0]
	_game.progress.stats[&"earned"] += 1000
	var money := _game.money
	var result := {}
	_game.day._note_record(result)
	check(result.record.day == &"ernte+glas" and result.record.pay == roundi(1000 * Balance.RECORD_PAY[0]) * 3, "%s" % [result])
	check(_game.money - money == result.record.pay, "Nicht gezahlt")
	var page := CollectionPage.new()
	_game.add_child(page)
	page.refresh(_game.progress)
	check(page._twins[0].visible and not page._twins[1].visible and page._twins[0]._name.text == "Erntetag + Schontag", "Fehlt in der Sammlung")
	page.queue_free()
	var shop: Shop = (_game.get_node("Hud") as Hud)._shop
	for number in range(100, 100 + 3 * Balance.TWIN_EVERY):
		variety.begin_day(number, variety.offers(number, 4).filter(Variety.is_twin).front() if variety.offers(number, 4).any(Variety.is_twin) else &"ernte")
	shop.open()
	shop._show_page(3)
	await physics_frames(5)
	check_fits(shop)


## Die Karte bleibt kurz: höchstens drei Wirkungen, ein Nachteil ist immer dabei. Alles steht im Hinweis und in der Sammlung.
func test_day_cards_show_three_effects() -> void:
	var days: Array = Variety.DAYS.keys()
	var cut := 0
	for one: StringName in days:
		for other: StringName in days:
			var id := one if one == other else StringName("%s+%s" % [one, other])
			if not Variety.is_day(id):
				continue
			var effects := Briefing.day_effects(id)
			var all := Briefing.lines(effects, 4)
			var top := Briefing.top_lines(effects, 4)
			check(top.size() == mini(all.size(), Briefing.MOST_LINES), "%s: %d Zeilen" % [id, top.size()])
			check(top.all(func(line: Array) -> bool: return line in all), "%s: Karte sagt etwas anderes" % id)
			var bad := func(line: Array) -> bool: return not line[2]
			check(all.any(bad) == top.any(bad), "%s verschweigt den Nachteil" % id)
			check(Briefing.whole(id, 4).split("\n", false).size() == all.size(), "%s: Der Hinweis ist nicht vollständig" % id)
			cut += int(all.size() > Briefing.MOST_LINES)
	check(cut > 20, "Nur %d Karten sind gekürzt" % cut)
