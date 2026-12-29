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
		check(cards[1]._load.visible and cards[1]._packs.text == "17" and cards[1]._pallets.text == "1", "Umfang: %s" % cards[1]._packs.text)
		check(not cards[1]._grid.visible and not cards[1]._minis[0].visible, "Kommender Auftrag verrät seine Waren")
		check(not cards[0]._load.visible and (cards[0]._grid.visible or cards[0]._minis[0].visible), "Jetziger Auftrag zeigt keine Waren")


func test_flow_hall_page_buys_areas() -> void:
	var hud := await _start(false)
	hud.toggle_shop()
	var shop := hud._shop
	shop._show_page(Shop.HALL)
	await physics_frames(5)
	for id: StringName in Balance.ZONES:
		check(HallPage.AREAS.has(id), "%s fehlt auf dem Plan" % id)
	_game.money = 100000
	shop.refresh()
	shop._hall.choose(&"gang")
	shop._hall.buy()
	check(_game.progress.count(&"gang") == 1, "Gang 1 lässt sich nicht kaufen")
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
