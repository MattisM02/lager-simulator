extends TestCase
## Kette der Stationen, kommende Aufträge, Seiten für Halle und Personal.

var _game: Game


## Steht für die echte Kette: gleiche Form, feste Werte.
class FakeFlow extends Flow:
	var stops := &"greifplatz"

	func stations() -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		for id: StringName in FlowChain.NAMES:
			result.append({"id": id, "amount": 12, "most": 24, "state": FlowChain.STUCK if id == stops else FlowChain.CALM, "at": Vector3(2, 0, 2),
					"remedy": &"rolle:stapler" if id == stops else &""})
		return result

	func bottleneck() -> StringName:
		return stops


func _start(flow := true) -> Hud:
	_game = add_scene("res://scenes/main.tscn")
	_game.player.capture_mouse = false
	if flow:
		_game.flow = FakeFlow.new(_game)
	await physics_frames(20)
	return _game.get_node("Hud")


func test_flow_chain_shows_what_holds_everything_up() -> void:
	var hud := await _start()
	_game.player.global_position = Vector3(0, 0.1, 8)
	await physics_frames(3)
	_game.player.toggle_plan()
	await physics_frames(60)
	var chain := hud._plan.report_row().chain
	var links := chain.links()
	check(links.size() == FlowChain.NAMES.size(), "%d Stationen" % links.size())
	check(links.filter(func(link: FlowChain.Link) -> bool: return link.stops).map(func(link: FlowChain.Link) -> StringName: return link.station.id) == [&"greifplatz"],
			"Falsche Station fällt auf")
	var end: Control = hud._plan.report_row()._help
	check(links[-1].get_global_rect().end.x <= end.get_global_rect().position.x and hud._plan.get_global_rect().encloses(chain.get_global_rect()), "Kette läuft aus der Leiste")
	links[3].pressed.emit()
	await physics_frames(5)
	check(hud._shop.is_open and hud._shop._page == Shop.STAFF, "Klick führt nicht zum Personal")


func test_flow_only_the_current_order_shows_goods() -> void:
	var hud := await _start(false)
	var first := _game.orders[0]
	var second := Order.new()
	second.number = first.number + 1
	second.lines = {&"aepfel": 12, &"gurken": 5}
	_game.orders.assign([first, second])
	for slim: bool in [false, true]:
		if slim:
			_game.player.global_position = Vector3(0, 0.1, 8)
			await physics_frames(3)
			_game.player.toggle_plan()
		hud._orders.visible = true
		hud._orders.refresh()
		var cards := hud._orders.cards()
		check(cards.size() == 2, "%d Karten" % cards.size())
		check(cards[1]._load.visible and cards[1]._packs.text.begins_with("17 ") and not cards[1]._pallets.visible, "Umfang: %s" % cards[1]._packs.text)
		check(not cards[1]._grid.visible and not cards[1]._minis[0].visible, "Kommender Auftrag verrät seine Waren")
		check(not cards[0]._load.visible and (cards[0]._grid.visible or cards[0]._minis[0].visible), "Jetziger Auftrag zeigt keine Waren")


func test_flow_hall_page_buys_areas() -> void:
	var hud := await _start(false)
	hud.toggle_shop()
	var shop := hud._shop
	shop._show_page(Shop.HALL)
	await physics_frames(5)
	for id: StringName in Balance.ZONES:
		check(HallPage.AREAS.values().any(func(area: Dictionary) -> bool: return area.zone == id), "%s fehlt auf dem Plan" % id)
	_game.money = 100000
	shop.refresh()
	check(not shop._hall._states[&"gang_2"].open, "Gang 2 geht vor Gang 1")
	shop._hall.choose(&"gang_1")
	shop._hall.buy()
	check(_game.progress.count(&"gang") == 1, "Gang 1 lässt sich nicht kaufen")
	check(shop._hall._price.disabled and shop._hall._states[&"gang_2"].count == 0, "Gang 1 lässt sich doppelt kaufen")
	shop._hall.choose(&"kuehle")
	check(shop._hall._price.disabled, "Kühle ist schon zu haben")
	shop._hall.step(Vector2.DOWN)
	check(shop._hall.chosen != &"kuehle", "Das Steuerkreuz kommt nicht weiter")


## Sechs Reiter und das Geld müssen auch bei großer Schrift ins Fenster passen.
func test_flow_shop_head_fits() -> void:
	var language: int = Settings.value(&"sprache")
	var large: int = Settings.value(&"groesse")
	var hud := await _start(false)
	_game.money = 1234567
	for at in 2:
		Settings.change(&"sprache", at)
		for step in [1, 2]:
			Settings.change(&"groesse", step)
			await physics_frames(3)
			hud.toggle_shop()
			await physics_frames(20)
			var window := hud._shop._window.get_global_rect()
			check(get_viewport().get_visible_rect().encloses(window), "Laden ragt bei Größe %d, Sprache %d hinaus: %s von %s" % [step, at, window, get_viewport().get_visible_rect().size])
			hud.toggle_shop()
			await physics_frames(3)
	Settings.change(&"sprache", language)
	Settings.change(&"groesse", large)


func test_flow_staff_page_hires() -> void:
	var hud := await _start(false)
	_game.progress.level = 3
	_game.money = 100000
	hud.toggle_shop()
	var shop := hud._shop
	shop._show_page(Shop.STAFF)
	await physics_frames(5)
	var rows := shop._staff.rows()
	check(rows.size() == Balance.ROLES.size(), "%d Zeilen" % rows.size())
	var before := _game.progress.count(&"personal")
	shop._staff._rows[&"personal"].plus.pressed.emit()
	check(_game.progress.count(&"personal") == before + 1, "Plus stellt niemanden ein")
	check(shop._staff._rows[&"kuehl_profi"].plus.disabled, "Gesperrte Rolle lässt sich einstellen")


class FakeStaff extends Node:
	var counts := {&"hand": 2, &"stapler": 0}

	func posts() -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		for id: StringName in counts:
			result.append({"id": id, "name": "Kommissionierer", "role": &"stapler", "device": &"", "count": counts[id], "most": 4, "price": 500,
					"wage": 90, "idle": 0, "waits": &"", "level": 0})
		return result

	func wages() -> int:
		return 180

	func people() -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		for id: StringName in counts:
			for i: int in counts[id]:
				result.append({"index": result.size(), "name": "P%d" % result.size(), "post": id, "idle": false, "waits": &""})
		return result

	func price_to(_index: int, _to: StringName) -> int:
		return 0

	func assign(index: int, to: StringName) -> bool:
		counts[people()[index].post] -= 1
		counts[to] += 1
		return true


## Kopf anklicken, Pfeil in der anderen Zeile: Umteilen kostet nichts.
func test_flow_staff_page_moves_people() -> void:
	var hud := await _start(false)
	var staff := FakeStaff.new()
	staff.name = "staff"
	_game.add_child(staff)
	hud.toggle_shop()
	var page := hud._shop._staff
	hud._shop._show_page(Shop.STAFF)
	var money := _game.money
	page.take(0)
	check(page._rows[&"stapler"].plus.text.strip_edges() == "→" and page._rows[&"hand"].plus.disabled, "Kein Pfeil: %s" % page._rows[&"stapler"].plus.text)
	page._rows[&"stapler"].plus.pressed.emit()
	check(staff.counts == {&"hand": 1, &"stapler": 1} and _game.money == money and page.taken.is_empty(), "Umteilen: %s" % staff.counts)
	page.take(0)
	page.take(0)
	check(page.taken.is_empty(), "Zweiter Klick setzt nicht zurück")


## Jeder ist einzeln wählbar, mit der Maus und nur mit Steuerkreuz und A: umteilen und entlassen treffen genau den Gemeinten.
func test_flow_staff_page_picks_one_person() -> void:
	var hud := await _start(false)
	_game.progress.level = 8
	_game.progress.owned[&"gang"] = 1
	_game.money = 90000
	for i in 3:
		_game.staff.hire(&"kommi_hand")
	hud.toggle_shop()
	var page := hud._shop._staff
	hud._shop._show_page(Shop.STAFF)
	await physics_frames(3)
	var row := page._rows[&"kommi_hand"]
	var names := func(post: StringName) -> Array: return _game.staff.people().filter(func(one: Dictionary) -> bool: return one.post == post) \
			.map(func(one: Dictionary) -> String: return one.name)
	var before: Array = names.call(&"kommi_hand")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(StaffPage.HEAD * 0.5, 12)
	row.heads.gui_input.emit(click)
	check(page.taken.get("name") == before[0], "Klick auf den ersten Kopf wählt %s" % page.taken)
	row.minus.pressed.emit()
	check(names.call(&"kommi_hand") == before.slice(1), "Entlassen traf jemand anderen: %s von %s" % [names.call(&"kommi_hand"), before])
	# Steuerkreuz: über Minus zum hinteren, dann zum vorderen Kopf, A, hinunter bis zum Stapler, A.
	page.choose_role(&"kommissionierer")
	for i in 3:
		page.step(Vector2.LEFT)
	page.press()
	check(page.taken.get("name") == before[1], "Steuerkreuz wählt %s" % page.taken)
	while page._posts[page.chosen].id != &"fahrer_stapler":
		page.step(Vector2.DOWN)
	page.press()
	check(before[1] in names.call(&"fahrer_stapler") and names.call(&"kommi_hand") == [before[2]], "Umgeteilt: %s" % [names.call(&"fahrer_stapler")])
	check_fits(hud._shop)


## Vom Personal fertig gepackt: Der Auftrag zeigt den Transport und ist nicht mehr der nächste zum Packen.
func test_flow_packed_order_waits_for_transport() -> void:
	var hud := await _start(false)
	var order := _game.orders[0]
	order.packed = true
	check(hud._orders._current(_game.orders, {}, null) != order, "Fertiger Auftrag wird zum Packen angeboten")
	var card := hud._orders.cards()[0]
	card.show_order(order, 100, {}, {}, true, &"", false, false)
	check(card._load.visible and card._pack_sign.id == &"unterwegs" and card._packs.text == "", "Transport nicht zu sehen")


## Dem Fahrer fehlt sein Gerät: Die Zeile verkauft es, danach ist der Knopf weg.
func test_flow_staff_page_sells_missing_gear() -> void:
	var hud := await _start(false)
	_game.progress.level = 8
	_game.progress.owned[&"gang"] = 1
	_game.money = 50000
	check(_game.staff.hire(&"fahrer_stapler"), "Lässt sich nicht einstellen")
	_game.staff.gear[&"stapler"] = 0
	await physics_frames(60)
	hud.toggle_shop()
	hud._shop._show_page(Shop.STAFF)
	var row := hud._shop._staff._rows[&"fahrer_stapler"]
	check(row.gear.text == Ui.euro(_game.staff.price_of_gear(&"stapler")) and not row.gear.disabled, "Kein Gerät im Angebot: „%s“ %s" % [row.gear.text, row.post])
	row.gear.pressed.emit()
	check(int(_game.staff.gear[&"stapler"]) == 1, "Gerät nicht gekauft")
	await physics_frames(60)
	hud._shop._show_page(Shop.STAFF)
	check(row.gear.disabled and row.gear.modulate.a == 0.0, "Knopf bleibt stehen")
	check_fits(hud._shop)


## Ein Spielstand lädt vollständig, samt Einteilung. Auch einer von früher, der noch keine kennt.
func test_flow_saved_staff_comes_back() -> void:
	await _start(false)
	_game.progress.level = 8
	_game.progress.owned[&"gang"] = 1
	_game.money = 50000
	_game.staff.hire(&"kommi_hand")
	_game.staff.hire(&"fahrer_stapler")
	var data: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	var names := _game.staff.people().map(func(one: Dictionary) -> String: return one.name)
	var pallets := get_tree().get_nodes_in_group("pallets").size()
	for old: bool in [false, true]:
		if old:
			data.erase("staff")
		_game.free()
		await get_tree().process_frame
		var again: Game = load("res://scenes/main.tscn").instantiate()
		again._saved = data.duplicate(true)
		_game = again
		add_child(again)
		again.player.capture_mouse = false
		await physics_frames(20)
		check(get_tree().get_nodes_in_group("pallets").size() == pallets, "Paletten: %d statt %d" % [get_tree().get_nodes_in_group("pallets").size(), pallets])
		check(again.staff.people().size() == 2, "Belegschaft: %s" % [again.staff.people()])
		if not old:
			check(again.staff.people().map(func(one: Dictionary) -> String: return one.name) == names, "Andere Leute als vorher")


## Umteilen nennt den Preis für genau den Herausgehobenen. Reicht das Geld nicht, ist der Pfeil gesperrt.
func test_flow_staff_page_prices_a_move() -> void:
	var hud := await _start(false)
	_game.progress.level = 8
	_game.progress.owned[&"gang"] = 1
	_game.money = 50000
	_game.staff.hire(&"kommi_hand")
	hud.toggle_shop()
	hud._shop._show_page(Shop.STAFF)
	var page := hud._shop._staff
	var row := page._rows[&"fahrer_stapler"]
	var price: int = _game.staff.move_price(&"kommi_hand", &"fahrer_stapler")
	page.take(_game.staff.people().filter(func(one: Dictionary) -> bool: return one.post == &"kommi_hand")[0].index)
	check(price > 0 and row.plus.text.ends_with(Ui.euro(price)) and not row.plus.disabled, "Preis %d, Knopf „%s“" % [price, row.plus.text])
	_game.money = price - 1
	hud._shop._refresh_hall()
	check(row.plus.disabled, "Zu teuer, aber anklickbar")
	_game.money = price
	hud._shop._refresh_hall()
	row.plus.pressed.emit()
	check(_game.money == 0 and _game.staff.count_of(&"fahrer_stapler") == 1, "Nicht umgeteilt, Geld %d" % _game.money)
