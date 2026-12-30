extends SceneTree
## Fotografiert Anzeigen, die man selten sieht: Sonderfälle des Wegweisers, Zielhilfe am Stapler, Planung und Laden.
##   godot --path . --audio-driver Dummy --screen 1 [--resolution 960x540] -s res://tools/ui_scenes.gd -- <Ordner> [en] [gross] [spaet]
## spaet: nur Planung und Laden in einem weiten Spielstand.

var _game: Game
var _player: Player
var _hud: Hud
var _folder := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# Bricht ein Schritt ab, soll das Fenster trotzdem zugehen.
	create_timer(160.0).timeout.connect(quit.bind(1))
	_folder = OS.get_cmdline_user_args()[0]
	if "en" in OS.get_cmdline_user_args():
		Settings.change(&"sprache", 1)
	if "gross" in OS.get_cmdline_user_args():
		Settings.change(&"groesse", UiScale.LARGE)
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	_hud = _game.get_node("Hud")
	# Fest auf Hoch: Sonst stuft die Automatik mitten im Lauf ab, und die Bilder sind nicht vergleichbar.
	_game.choose_quality(0)
	# Schläft der Bildschirm, wartet VSync eine Viertelsekunde je Bild.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _wait(1.5)
	if "spaet" not in OS.get_cmdline_user_args():
		await _plan("a_planung_neu")
		await _shop("b_laden_neu")
		_player.rig.toggle_plan()
		await _wait(2.0)
		await _guide()
		await _fork()
		await _vehicles()
		await _pause()
	_game.progress.goal = 5
	_game.progress.level = 5
	_game.progress.stars = 2
	_game.progress.streak = 3
	_game.progress.streak_left = 30.0
	_game.money = 5000
	_game.progress.owned[&"gang"] = 1
	Goods.shelved = true
	_game.progress.changed.emit()
	await _cards()
	await _plan("a_planung_spaeter")
	for item: StringName in [&"boden", &"regal", &"stapler"].filter(func(id: StringName) -> bool: return _hud._plan._tools.has(id)):
		_hud._plan.point_at(_hud._plan._tools[item])
		await _wait(0.4)
		await _shot("a_zeigt_" + item)
	# Es fehlt etwas: Die Zeile nennt es, die Bestellansicht zeigt es zuerst.
	var lines: Dictionary = _game.orders[0].lines.duplicate()
	_game.orders[0].lines = {&"aepfel": 400}
	await _wait(0.4)
	await _shot("a_es_fehlt_eins")
	_game.orders[0].lines = {&"aepfel": 400, &"gurken": 600}
	await _wait(0.4)
	await _shot("a_es_fehlt")
	if "_sheet" in _hud:
		_hud._open_sheet()
		await _wait(0.8)
		await _shot("a_waren")
		_hud._sheet.field.ask("mil")
		await _wait(0.4)
		await _shot("a_waren_suche")
		_hud._sheet.field.ask("")
		_hud._sheet.close()
	_game.orders[0].lines = lines
	_hud._plan.point_at(_hud._plan._goods[&"aepfel"])
	await _wait(0.4)
	await _shot("a_zeigt_ware")
	_hud._plan.point_at(null)
	await _shop("b_laden_stufe_5")
	_player.rig.toggle_plan()
	await _wait(2.0)
	# Ohne die Feiern, die sich bis hier angestaut haben.
	_hud._notices._banners.clear()
	if _hud._notices._banner:
		_hud._notices._banner_tween.kill()
		_hud._notices._banner.free()
		_hud._notices._banner = null
	_hud._notices.show_level(5, _game.progress)
	_game.message.emit(tr("Auftrag #%d verladen: +%s") % [9, Ui.euro(1500)])
	await _wait(1.0)
	await _shot("g_aufstieg")
	await _large()
	_hud.hide()
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var title := TitleMenu.new(_game, true)
	layer.add_child(title)
	await _wait(1.0)
	await _shot("j_titel")
	title._choose(5)
	await _shot("j_titel_sprache")
	quit()


## Bildzeiten über zwei Sekunden: Mittel und schlimmstes Bild. Nur zum Vergleich zweier Ansichten im selben Lauf.
func _pace(what: String) -> void:
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	while times.reduce(func(sum: float, one: float) -> float: return sum + one, 0.0) < 2000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	print("%s: Mitte %.1f ms, 95 %% unter %.1f ms, schlimmstes %.1f ms" % [what, times[times.size() / 2], times[int(times.size() * 0.95)], times[-1]])


## Spätes Spiel: lange Beträge, Eilauftrag, alle Seiten im Laden, Planung mit ganzen Sätzen.
func _large() -> void:
	var progress := _game.progress
	_game.money = 1234567
	progress.stars = 12
	progress.level = 48
	progress.goal = 12
	for id: StringName in Progress.MILESTONES:
		progress._tiers[id] = 7
		progress.stats[id] = roundi(Progress.tier_target(id, 7) * 0.62)
	for good: StringName in Goods.CATALOG:
		progress.sold[good] = 5000
	progress.practice["Ameise"] = 60000.0
	for id: StringName in Progress.UPGRADES:
		progress.owned[id] = int(Progress.UPGRADES[id].max) / 2
	if not _game.orders.is_empty():
		_game.orders[-1].rush = Game.RUSH_TIME * 0.6
		_hud._notices.show_practice("Gabelstapler", 3)
	_hud._status.set_money(_game.money)
	await _wait(1.2)
	await _shot("k_spaet")
	_hud.toggle_shop()
	var pages := ["ausbauten", "meilensteine", "boni", "sammlung", "halle", "personal"]
	for page: String in pages:
		_hud._shop._show_page(pages.find(page))
		await _wait(0.6)
		await _shot("k_laden_" + page)
		if page == "personal":
			await _people()
	_hud.toggle_shop()
	_player.rig.toggle_plan()
	_hud._help_full = true
	await _wait(2.0)
	await _shot("k_planung_worte")
	_hud._help_full = false
	Goods.level = 30
	_game.progress.changed.emit()
	await _wait(3.0)
	await _pace("Planung")
	var begun := Time.get_ticks_usec()
	_hud._open_sheet()
	for i in 2:
		await process_frame
	print("Bestellansicht offen nach %.1f ms" % ((Time.get_ticks_usec() - begun) / 1000.0))
	await _shot("k_waren_sofort")
	await _wait(3.0)
	await _shot("k_waren")
	await _pace("Bestellansicht")
	Pad.active = true
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.DOWN]:
		_hud._sheet.step(way)
	await _wait(0.4)
	await _shot("k_waren_gamepad")
	Pad.active = false
	_hud._sheet.close()
	_player.rig.toggle_plan()
	await _wait(1.0)


## Einzeln wählen: mit dem Steuerkreuz auf einem Kopf, dann herausgehoben mit den Preisen fürs Umteilen.
func _people() -> void:
	var staff: StaffPage = _hud._shop._staff
	staff.choose_role(&"kommissionierer")
	while staff._posts[staff.chosen].count == 0:
		staff.step(Vector2.DOWN)
	for i in 3:
		staff.step(Vector2.LEFT)
	await _wait(0.3)
	await _shot("k_personal_rahmen")
	staff.press()
	staff.step(Vector2.DOWN)
	await _wait(0.3)
	await _shot("k_personal_umteilen")


## Die große Auftragskarte: alles fehlt, nur eine Ware fehlt, halb gepackt.
func _cards() -> void:
	var before := _game.orders.duplicate()
	var packs := Goods.listed().filter(Goods.is_pack)
	var order := Order.random(12, _game.rng)
	order.quirks.clear()
	order.lines = {}
	for good: StringName in packs.slice(0, 4):
		order.lines[good] = Goods.unit(good) * 4
	_game.orders.assign([order] + before)
	await _wait(1.5)
	await _shot("i_karte_alles_fehlt")
	order.lines = {&"aepfel": 12, &"gurken": 8, packs[1]: Goods.unit(packs[1]) * 2, &"zitronen": 3}
	await _wait(1.0)
	await _shot("i_karte_eins_fehlt")
	var jack: Vehicle = get_nodes_in_group("vehicles")[0]
	jack.grab(Pallet.create(&"aepfel", 12))
	for i in 5:
		jack.load_pallet.add_crate(&"gurken")
	await _wait(1.0)
	await _shot("i_karte_halb")
	jack.load_pallet.free()
	jack.load_pallet = null
	_game.orders.assign(before)


## Was in der Ameise und auf dem Fahrrad vom Auftrag zu sehen ist.
func _vehicles() -> void:
	var jack: Vehicle = get_nodes_in_group("vehicles")[0]
	var order := Order.random(1, _game.rng)
	order.lane = 0
	order.lines = {&"zitronen": 3, &"aepfel": 1}
	var next := Order.random(2, _game.rng)
	next.lines = {&"gurken": 2}
	_game.orders.assign([order, next])
	for i in 6:
		_game._add_pallet([&"zitronen", &"aepfel"], Transform3D(Basis.IDENTITY, Vector3(-6 + i, 0, -4)))
	jack.grab(Pallet.create(&"zitronen", 2))
	_put(jack, Vector3.ZERO, 0.0)
	_player.enter(jack)
	_player.rig.pitch = -0.25
	await _wait(1.5)
	await _shot("e_bt_packen")
	jack.load_pallet.add_crate(&"zitronen")
	jack.load_pallet.add_crate(&"aepfel")
	await _wait(1.5)
	await _shot("e_bt_fertig")
	_player.leave()
	jack.load_pallet.free()
	jack.load_pallet = null
	var bike: Vehicle = get_nodes_in_group("vehicles").filter(func(one: Vehicle) -> bool: return one is Bicycle)[0]
	_player.enter(bike)
	_put(bike, Vector3(0, 0, 8), 0.0)
	_player.rig.pitch = -0.2
	await _wait(1.5)
	await _shot("e_fahrrad")
	_player.leave()


func _pause() -> void:
	_hud._pause.open()
	await _wait(0.5)
	await _shot("f_pause")
	if _hud._pause.has_method("_turn"):
		_hud._pause.call("_turn", 1)
		await _wait(0.3)
		await _shot("f_einstellungen")
		if _hud._pause.has_method("show_tab"):
			for i in [1, 2]:
				_hud._pause.call("show_tab", i)
				await _wait(0.2)
				await _shot("f_einstellungen_%d" % (i + 1))
	if "controls" in _hud._pause:
		var page: ControlsPage = _hud._pause.controls
		_hud._pause.call("_turn", 2)
		await _wait(0.3)
		await _shot("h_steuerung_tastatur")
		page.wait_for(&"fork_up")
		await _wait(0.2)
		await _shot("h_steuerung_wartet")
		page._put(KEY_V)
		await _wait(0.2)
		await _shot("h_steuerung_getauscht")
		page.wait_for(&"interact")
		page._put(-MOUSE_BUTTON_LEFT)
		page.wait_for(&"jump")
		page._put(-MOUSE_BUTTON_XBUTTON1)
		# So etwas kommt nur aus einer alten Datei oder von einer neuen Aktion.
		Keymap._changed[Keymap.BOARD][&"toggle_sound"] = KEY_H
		page._say("")
		page._fresh.clear()
		page.refresh()
		await _wait(0.2)
		await _shot("h_steuerung_doppelt")
		Keymap.reset_all()
		page.show_device(Keymap.PAD)
		await _wait(0.3)
		await _shot("h_steuerung_gamepad")
	_hud._pause.close()


## Zu viel gepackt, Ware nur noch oben, Ware ganz aus.
func _guide() -> void:
	var jack: Vehicle = get_nodes_in_group("vehicles")[0]
	var order: Order = _game.orders[0]
	order.lines = {&"zitronen": 1, &"aepfel": 1}
	_game.orders.assign([order])
	jack.grab(Pallet.create(&"zitronen", 2))
	_put(jack, Vector3(-5, 0, 2), 0.0)
	_player.global_position = Vector3(-3, 0, 5)
	_player.rig.yaw = 0.6
	await _wait(1.0)
	await _shot("c_zu_viel")
	jack.load_pallet.remove_crate(&"zitronen")
	for pallet in _game.sources_of(&"aepfel"):
		if (pallet as Pallet).global_position.y < Guide.HAND_HEIGHT:
			pallet.free()
	_player.global_position = Vector3(-10, 0, 6)
	await _wait(1.0)
	await _shot("c_liegt_oben")
	for pallet in _game.sources_of(&"aepfel"):
		pallet.free()
	await _wait(1.0)
	await _shot("c_fehlt")
	jack.load_pallet.free()
	jack.load_pallet = null


func _fork() -> void:
	var lift: Vehicle = get_nodes_in_group("vehicles")[1]
	# Obst braucht kein Regal: Hier zeigt eines, wie die Gabel hoch hinauf zielt.
	Goods.moved = {&"gurken": &"regal"}
	var rack := _game.add_rack(Vector3(15, 0, 1), 0.0)
	var index := Rack.PER_LEVEL
	for i in rack.slots.size():
		if rack.slots[i]:
			(rack.slots[i] as Pallet).free()
			rack.slots[i] = null
	rack.put(_game._add_pallet([&"gurken"], rack.slot_transform(0)), 0)
	var slot := rack.slot_transform(index)
	var pallet := Pallet.create(&"gurken", 20)
	pallet.fresh = true
	lift.grab(pallet)
	_player.enter(lift)
	_place(lift, slot, Vector3(0, 0, 2.2), 0.2)
	await _wait(1.0)
	await _shot("d_gabel_hoch")
	_place(lift, slot, Vector3(0, 0, 1.6), slot.origin.y + 0.1)
	await _wait(0.6)
	await _shot("d_hinein")
	_place(lift, slot, Vector3(0.22, 0, 0.1), slot.origin.y + 0.1)
	await _wait(0.6)
	await _shot("d_daneben")
	_player.rig.zoom_target = CameraRig.THIRD
	await _wait(1.0)
	await _shot("d_daneben_dritte_person")
	_player.rig.zoom_target = 0.0
	_place(lift, slot, Vector3.ZERO, slot.origin.y + 0.1)
	await _wait(1.0)
	await _shot("d_genau")
	lift.load_pallet.free()
	lift.load_pallet = null
	_player.leave()


## aside: wie weit die Last vom Fach weg ist, im Maß des Regals.
func _place(lift: Vehicle, slot: Transform3D, aside: Vector3, height: float) -> void:
	lift.fork_height = height
	lift.fork.position.y = height
	var at := slot.origin + slot.basis * (aside - Vector3(0, 0, lift.load_z))
	_put(lift, at, slot.basis.get_euler().y)


func _put(vehicle: Vehicle, at: Vector3, yaw: float) -> void:
	vehicle.speed = 0.0
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0, at.z))
	vehicle.reset_physics_interpolation()
	_player.rig.yaw = 0.0
	_player.rig.pitch = 0.1


func _plan(file: String) -> void:
	if not _player.rig.is_plan():
		_player.rig.toggle_plan()
	await _wait(2.5)
	await _shot(file)


func _shop(file: String) -> void:
	_hud.toggle_shop()
	await _wait(0.8)
	await _shot(file)
	_hud.toggle_shop()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(_folder.path_join(file + ".png"))
	print("%s %s" % [file, error_string(error)])
