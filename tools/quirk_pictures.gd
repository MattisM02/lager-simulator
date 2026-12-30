extends SceneTree
## Fotografiert, wie Besonderheiten von Aufträgen und Tagen angezeigt werden:
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/quirk_pictures.gd -- <Ordner> [en] [doppeltage]

var _game: Game
var _folder := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	create_timer(120.0).timeout.connect(quit.bind(1))
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	(_game.get_node("Player") as Player).capture_mouse = false
	root.add_child(_game)
	Words.use(1 if "en" in OS.get_cmdline_user_args() else 0)
	await _wait(1.5)
	if "doppeltage" in OS.get_cmdline_user_args():
		await _show_twins()
		quit()
		return
	var first := _order(41, 0, {&"gurken": 8, &"aepfel": 12, &"zitronen": 8}, [[&"folge", 1], [&"ruhig", 0]])
	first.quirk(&"folge").goods.assign([&"gurken", &"aepfel"])
	first.sort_lines({})
	var second := _order(42, 1, {&"nektarinen": 28}, [[&"fenster", 0]])
	second.quirk(&"fenster").wait = 95.0
	second.quirk(&"fenster").left = 90.0
	var pair := [_order(43, 0, {&"aepfel": 28}, [[&"paar", 0]]), _order(44, 0, {&"gurken": 12, &"aepfel": 16}, [[&"paar", 0]])]
	_game.progress.variety.join(pair[0], pair[1])
	await _show("a_verbunden", [first, second], &"glas", [])
	await _show("b_verbunden_begonnen", [first, second], &"glas", [&"gurken", &"gurken", &"aepfel"], 2.6)
	await _show("c_verspielt", [first, second], &"glas", [&"aepfel", &"gurken"], 4.0)
	await _show("d_abholfenster", [second, first], &"eiltag", [])
	second.quirk(&"fenster").wait = 0.0
	await _show("e_abholfenster_offen", [second, first], &"eiltag", [&"nektarinen"])
	await _show("f_doppelfuhre", pair, &"zwilling", [])
	pair[1].quirk(&"paar").left = 60.0
	await _show("g_doppelfuhre_laeuft", [pair[1], pair[0]], &"grosskunde", [])
	second.quirks = [Quirk.new(&"fenster", 4), Quirk.new(&"ruhig", 4)]
	second.quirks[0].left = second.quirks[0].step()
	await _show("g_kuer", [second, first], &"gast_hafen", [&"nektarinen"], 2.1)
	_game.player.rig.toggle_plan()
	await _wait(2.5)
	await _show("h_planung", [first, second, pair[0], pair[1]], &"chefsache", [])
	await _show_places()
	await _show_collection()
	quit()


## Seltener Kunde auf der Karte, Marken am Morgen, Rekord in der Bilanz und die Sammlung im Laden.
func _show_collection() -> void:
	var hud: Hud = _game.get_node("Hud")
	var variety := _game.progress.variety
	hud._shop.close()
	for id: StringName in Variety.DAYS:
		variety.seen[id] = Variety.DAYS[id].after < 60
	for id: StringName in variety.seen.keys():
		if not variety.seen[id]:
			variety.seen.erase(id)
	variety.stamps = {&"zoo": 3, &"schule": 2, &"feuerwehr": 1, &"zirkus": 1, &"kita": 2}
	variety.records = {&"ernte": 6, &"andrang": 3, &"glas": 7, &"eiltag": 2, &"sonder": 3}
	var order := _order(151, 0, {&"gurken": 8, &"aepfel": 12, &"zitronen": 8}, [[&"folge", 1], [&"ruhig", 1]])
	order.quirk(&"folge").goods.assign([&"gurken", &"aepfel"])
	order.rare = &"hotel"
	order.rare_tier = 1
	var other := _order(152, 1, {&"nektarinen": 28}, [[&"fenster", 0]])
	other.rare = &"feuerwehr"
	await _show("k_seltener_kunde", [order, other], &"normal", [])
	hud._shop.open()
	hud._shop._show_page(3)
	await _wait(0.6)
	await _shot("l_sammlung")
	hud._shop.close()
	hud._meeting.ids.assign([&"ernte", &"glas", &"sonder"])
	hud._meeting._fill()
	hud._meeting.show()
	hud._meeting._panel.modulate.a = 1.0
	await _wait(0.4)
	await _shot("m_ansage")
	hud._meeting.hide()
	hud._day.open({"number": 31, "before": {"earned": 9000}, "earned": 11200, "shipped": 31, "own": 6, "crates": 740,
			"goal": {"focus": &"tempo", "done": 4, "target": 3, "bonus": 1120}, "record": {"day": &"ernte", "value": 6, "medals": 2, "fresh": 1, "pay": 2240}})
	await _wait(1.2)
	await _shot("n_bilanz")
	hud._day.is_open = false
	hud._day._shade.hide()
	await _show_twins()


## Doppeltage: zur Wahl am Morgen, in der Bilanz und in der Sammlung.
func _show_twins() -> void:
	var hud: Hud = _game.get_node("Hud")
	var variety := _game.progress.variety
	for id: StringName in Variety.DAYS:
		variety.seen[id] = true
	variety.seen[&"ernte+glas"] = true
	variety.seen[&"grossmarkt+kunststueck"] = true
	variety.seen[&"allein+weile"] = true
	variety.seen[&"andrang+sonder"] = true
	variety.records.merge({&"ernte+glas": 2, &"allein+weile": 1})
	hud._meeting.ids.assign([&"grossmarkt+kunststueck", &"ernte+glas", &"saison"])
	hud._meeting._fill()
	hud._meeting.show()
	hud._meeting._panel.modulate.a = 1.0
	await _wait(0.4)
	await _shot("o_doppeltag_wahl")
	hud._meeting.hide()
	hud._day.open({"number": 92, "before": {"earned": 9000}, "earned": 11200, "shipped": 31, "own": 6, "crates": 740,
			"goal": {"focus": &"tempo", "done": 4, "target": 3, "bonus": 1120}, "record": {"day": &"ernte+glas", "value": 2, "medals": 2, "fresh": 1, "pay": 2240}})
	await _wait(1.2)
	await _shot("p_doppeltag_bilanz")
	hud._day.is_open = false
	hud._day._shade.hide()
	hud._shop.open()
	hud._shop._show_page(3)
	await _wait(0.6)
	await _shot("q_doppeltag_sammlung")


## Die Eigenheit des nächsten Standorts in der Rückfrage zum Umzug.
func _show_places() -> void:
	var hud: Hud = _game.get_node("Hud")
	_game.player.rig.toggle_plan()
	await _wait(2.0)
	for site in range(1, Site.LIST.size()):
		var progress := _game.progress
		progress.level = Progress.MOVE_LEVEL
		progress.site = site - 1
		progress.stars = site * 3
		progress.star_earned = pow(progress.stars, Balance.STAR_POWER) * Balance.STAR_PRICE
		progress.site_earned = progress.star_left()
		hud.toggle_shop()
		await _wait(0.8)
		hud._shop.move_card()._go.pressed.emit()
		await _wait(0.8)
		root.get_texture().get_image().save_png(_folder.path_join("i_umzug_%d.png" % site))
		hud.toggle_shop()
		if hud._shop.is_open:
			hud.toggle_shop()


func _order(number: int, lane: int, lines: Dictionary, quirks: Array) -> Order:
	var order := Order.new()
	order.number = number
	order.lane = lane
	order.lines = lines
	order.reward = 190
	for quirk: Array in quirks:
		order.quirks.append(Quirk.new(quirk[0], quirk[1]))
	return order


func _show(title: String, orders: Array, day: StringName, packed: Array, strain := 0.0) -> void:
	_game.orders.assign(orders)
	_game._order_timer = 100.0
	_game._rush_timer = 100.0
	_game.progress.variety.begin_day(20, day)
	if not _game.player.rig.is_plan():
		var jack: Vehicle = get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
		if jack.load_pallet:
			jack.load_pallet.free()
			jack.load_pallet = null
		var pallet := Pallet.create()
		for good: StringName in packed:
			for i in 4:
				pallet.crates.append(good)
		_game.add_child(pallet)
		jack.grab(pallet)
		pallet.strain = strain
		if _game.player.vehicle != jack:
			_game.player.enter(jack)
	await _wait(3.0)
	root.get_texture().get_image().save_png(_folder.path_join(title + ".png"))


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(title + ".png"))
