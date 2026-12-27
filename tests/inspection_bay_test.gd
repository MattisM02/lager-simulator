extends TestCase
## Der Prüfplatz in der echten Hauptszene, bedient über echte Tasten.

var _game: Game
var _player: Player
var _bay: InspectionBay
var _panel: InspectionPanel


## Die erste Schicht von Anfang bis Feierabend: Pult, drei Lehrlieferungen, Bericht, Lohn.
func test_first_shift_from_desk_to_report() -> void:
	await _start()
	check(_player.prompt().contains("Prüfpult"), "Kein Hinweis am Pult: „%s“" % _player.prompt())
	check(_game.career.greeted and _game.to_save().inspection.greeted, "Der Prüfplatz stellt sich nicht vor")
	_tap(KEY_E)
	await _frames(3)
	check(_panel.is_open() and _player.in_menu, "Pult öffnet kein Fenster")
	_tap(KEY_ENTER)
	await _frames(3)
	check(_bay.is_on_shift() and not _panel.is_open() and not _player.in_menu, "Schicht beginnt nicht")
	check(_panel._rows.size() == 2, "Ein Anfänger hat %d Zeilen" % _panel._rows.size())

	# 1: einwandfrei. Erst falsch stempeln wollen, dann freigeben.
	await _arrival()
	check(Inspection.faults(_bay.delivery, 1).rows.is_empty(), "Die erste Lehrlieferung ist nicht sauber")
	check(_bay.display_text().ends_with("kg"), "Waage zeigt „%s“" % _bay.display_text())
	_tap(KEY_R)
	await _frames(2)
	check(_bay.state == InspectionBay.State.CHECKING, "Reklamiert ohne Anstrich")
	_tap(KEY_F)
	await _frames(2)
	check(_bay.shift.right == 1 and _bay.shift.points >= Inspection.RIGHT, "Freigabe zählt nicht: %d P" % _bay.shift.points)
	check(_panel._stamp.visible and _panel._stamp.text == "FREIGEGEBEN", "Kein Stempel")

	# 2: Kisten fehlen. Zeile 2 anstreichen und reklamieren.
	await _arrival()
	check(_bay.delivery.crates.size() < _bay.delivery.noted_count, "Der zweiten Lehrlieferung fehlt nichts")
	_tap(KEY_2)
	await _frames(2)
	check(_bay.flags == [&"menge"], "Taste 2 streicht %s an" % [_bay.flags])
	_tap(KEY_F)
	await _frames(2)
	check(_bay.state == InspectionBay.State.CHECKING, "Freigegeben trotz Anstrich")
	_tap(KEY_R)
	await _frames(2)
	check(_bay.shift.right == 2 and _bay.shift.streak == 2 and _bay.shift.found == 1, "Reklamation zählt nicht")
	check(_panel._stamp.text == "REKLAMIERT", "Falscher Stempel")

	# 3: verdorbene Kisten. Jede ansehen und mit E sperren.
	await _arrival()
	var rotten: Array = Inspection.faults(_bay.delivery, 1).crates
	check(not rotten.is_empty(), "Die dritte Lehrlieferung ist nicht verdorben")
	for index: int in rotten:
		await _look_at_crate(index)
		check(_bay.aimed.get("index", -1) == index, "Blick trifft Kiste %s statt %d" % [_bay.aimed.get("index", -1), index])
		check(_player.prompt().contains("Kiste sperren"), "Hinweis: „%s“" % _player.prompt())
		_tap(KEY_E)
		await _frames(2)
	check(_bay.pallet.marks.size() == rotten.size(), "%d gesperrt statt %d" % [_bay.pallet.marks.size(), rotten.size()])
	check(_player.carried.is_empty() and _player.vehicle == null, "E hat nebenbei etwas anderes getan")
	var money := _game.money
	_bay.shift.time_left = 0.5
	await physics_frames(40)
	check(_bay.is_on_shift(), "Feierabend wirft die laufende Lieferung hinaus")
	_tap(KEY_R)
	await _frames(2)
	check(_bay.shift.right == 3, "Gesperrte Kisten zählen nicht")
	var waited := 0
	while not _panel.is_open() and waited < 600:
		await physics_frames(1)
		waited += 1
	check(_panel.is_open() and not _bay.is_on_shift(), "Kein Bericht zum Feierabend")
	check(_game.money > money and _game.career.shifts == 1 and _game.career.points > 0, "Kein Lohn: %d" % (_game.money - money))
	check(get_tree().get_nodes_in_group("pallets").all(func(pallet: Node) -> bool: return not pallet is CheckedPallet), "Prüfpalette im Lagerbestand")
	_check_fits(_panel)
	_tap(KEY_ENTER)
	await _frames(5)
	check(not _panel.is_open() and not _player.in_menu, "Bericht geht nicht zu")
	check(_game.to_save().inspection.shifts == 1, "Laufbahn fehlt im Spielstand")
	# Die zweite Schicht beginnt ohne Lehrlieferungen.
	await _face_desk()
	_tap(KEY_E)
	await _frames(3)
	_check_fits(_panel)
	_tap(KEY_ENTER)
	await _arrival()
	check(_bay.is_on_shift() and _bay._lessons.is_empty() and _bay.shift.day == 1, "Zweite Schicht beginnt nicht")
	check(_bay.shift.goal != &"" and _panel._goal_row.visible and _panel._goal.text == _bay.shift.goal_text(), "Zweite Schicht ohne Ziel")
	_bay.shift.set_goal(&"tempo")
	_panel._goal.text = _bay.shift.goal_text()
	await _frames(2)
	_check_fits(_panel)
	# Ein Regal aus einem alten Spielstand auf dem Prüfplatz: keine neue Schicht, bis es weg ist.
	_bay.end_shift()
	await _frames(3)
	_tap(KEY_ENTER)
	var rack := _game.add_rack(Vector3(InspectionBay.SPOT.x, 0, InspectionBay.SPOT.z + 1.0), 0.0)
	check(not _bay.start_shift() and not _bay.is_on_shift(), "Schicht beginnt trotz Regal auf dem Prüfplatz")
	rack.free()
	check(_bay.start_shift(), "Schicht beginnt nach dem Abriss nicht")


## Mit Rang kommen Zeilen dazu; Text passt in jede, auch wenn alles angestrichen ist.
func test_protocol_grows_with_rank_and_fits() -> void:
	await _start()
	_game.career.points = int(Inspection.RANKS.back().points)
	_game.career.loot.assign([Inspection.LOOT[1], Inspection.LOOT[11]])
	# Das Pult des Meisters: alle Regeln und die Asservatenkammer passen ins Fenster.
	_tap(KEY_E)
	await _frames(3)
	check(_panel.is_open() and get_tree().root.get_visible_rect().encloses(_panel._window.get_global_rect()),
			"Pultfenster ragt aus dem Bild: %s" % _panel._window.get_global_rect())
	_check_fits(_panel)
	_tap(KEY_ENTER)
	await _arrival()
	check(_panel._rows.size() == Inspection.ROWS.size(), "Der Meister hat %d Zeilen" % _panel._rows.size())
	var place: Rect2 = _panel._rows[&"ware"].panel.get_global_rect()
	for i in Inspection.ROWS.size():
		_tap(KEY_1 + i)
		await _frames(1)
	await _frames(3)
	check(_bay.flags.size() == Inspection.ROWS.size(), "Nur %d Zeilen angestrichen" % _bay.flags.size())
	check(_panel._rows[&"ware"].panel.get_global_rect().is_equal_approx(place), "Anstreichen verschiebt die Zeilen")
	check(_bay.display_text().contains("°C"), "Thermometer fehlt: „%s“" % _bay.display_text())
	_check_fits(_panel)
	# Auf den Palettenschein geschaut, erscheint er unter der Lupe.
	await _look_at(_bay.pallet.to_global(Vector3(0, 0.5, 0.6)), Vector3(0, 0, 1.6))
	check(_bay.aimed.get("front", false) and _panel._slip.visible, "Palettenschein bleibt zu: %s" % _bay.aimed)
	check(_panel._slip_lines.text.contains(_bay.delivery.label_lot), "Schein ohne Charge")
	_check_fits(_panel)


## Der Durchleuchter findet die Schmuggelkiste, wenn man sie lange genug ansieht.
func test_scanner_finds_contraband() -> void:
	await _start()
	_game.career.points = int(Inspection.RANKS[Inspection.SCANNER_RANK - 1].points)
	_bay.start_shift()
	_bay._lessons.assign([[&"schmuggel"]])
	await _arrival()
	var hidden := _bay.delivery.flaws.find(&"schmuggel")
	check(hidden >= 0 and Inspection.faults(_bay.delivery, 5).rows == [&"gewicht"], "Keine Schmuggelkiste")
	await _look_at_crate(hidden)
	await physics_frames(50)
	check(hidden in _bay.pallet.scanned, "Durchleuchter schlägt nicht an")
	check(_player.prompt().contains("Etwas steckt darin"), "Hinweis: „%s“" % _player.prompt())
	_tap(KEY_E)
	_tap(KEY_3)
	await _frames(2)
	_tap(KEY_R)
	await _frames(2)
	check(_bay.shift.right == 1 and _game.career.loot == [_bay.delivery.loot], "Fund zählt nicht: %s" % [_game.career.loot])


## Eine Eilsendung meldet sich an und zahlt für ein schnelles Urteil mehr.
func test_express_delivery_rewards_a_quick_stamp() -> void:
	await _start()
	_game.career.points = int(Inspection.RANKS[1].points)
	_game.career.shifts = 2
	var hurried := Inspection.generate(_bay.rng, 2, 1, 60, [])
	hurried.express = true
	_bay.next_delivery = hurried
	_bay.start_shift()
	await _arrival()
	check(_bay.delivery == hurried and _panel._express.visible, "Eilsendung wird nicht angesagt")
	check(_panel._tempo.value == 1.0, "Tempo-Balken beginnt bei %.2f" % _panel._tempo.value)
	_check_fits(_panel)
	_bay.shift.clock = Inspection.par_time(2) * 0.7
	await _frames(2)
	check(_panel._tempo.value > 0.2 and _panel._tempo.value < 0.8, "Tempo-Balken schmilzt nicht: %.2f" % _panel._tempo.value)
	_bay.shift.clock = 1.0
	_tap(KEY_F)
	await _frames(2)
	check(_bay.shift.points > Inspection.RIGHT + Inspection.SPEED, "Eilsendung brachte nur %d Punkte" % _bay.shift.points)
	check(_panel._verdict_lines.text.contains("Eilsendung"), "Urteil erwähnt die Eilsendung nicht")
	await _arrival()
	check(not _bay.delivery.express or _panel._express.visible, "Anzeige passt nicht zur nächsten Lieferung")


## Alles geht auch mit dem Gamepad: Pult, Zeile wählen und anstreichen, sperren, stempeln.
func test_whole_delivery_with_the_gamepad() -> void:
	await _start()
	_game.career.points = int(Inspection.RANKS[2].points)
	_game.career.shifts = 3
	_press_pad(JOY_BUTTON_X)
	await _frames(3)
	check(_panel.is_open(), "X öffnet das Pult nicht")
	_bay.next_delivery = Inspection.generate(_bay.rng, 3, 1, 60, [&"haltbar", &"faul"])
	_press_pad(JOY_BUTTON_A)
	await _frames(3)
	check(_bay.is_on_shift() and not _panel.is_open(), "A beginnt die Schicht nicht")
	await _arrival()
	check(Pad.active and _panel.help_lines().any(func(line: Array) -> bool: return line[1] == "Zeile wählen"), "Hilfe zeigt keine Gamepad-Zeilen")
	check((_panel._rows[&"ware"].key as Label).text == "1" and (_panel._rows[&"haltbar"].key as Label).text == "4", "Zeilennummern werden zu Tasten")
	# Der linke Stick geht nur: Er wählt keine Zeile und streicht nichts an.
	for value: float in [1.0, 0.0]:
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var motion := InputEventJoypadMotion.new()
			motion.axis = axis
			motion.axis_value = value
			Input.parse_input_event(motion)
		Input.flush_buffered_events()
		await _frames(2)
	check(_bay.flags.is_empty() and _bay.cursor == 0, "Stick streicht an: %s, Zeiger %d" % [_bay.flags, _bay.cursor])
	var row := Inspection.rows(3).find(&"haltbar")
	for i in row:
		_press_pad(JOY_BUTTON_DPAD_DOWN)
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	await _frames(2)
	check(_bay.cursor == row and _bay.flags == [&"haltbar"], "Steuerkreuz streicht %s an (Zeiger %d)" % [_bay.flags, _bay.cursor])
	for index: int in Inspection.faults(_bay.delivery, 3).crates:
		await _look_at_crate(index)
		_press_pad(JOY_BUTTON_X)
		await _frames(1)
		check(index in _bay.pallet.marks, "X sperrt Kiste %d nicht: gezielt %s, Hinweis „%s“" % [index, _bay.aimed, _player.prompt()])
	_press_pad(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(2)
	check(_bay.shift.checked == 0, "LB gibt frei, obwohl angestrichen ist")
	_press_pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(2)
	check(_bay.shift.right == 1 and _bay.shift.errors == 0, "RB reklamiert nicht richtig: %d Fehlgriffe" % _bay.shift.errors)
	check(_panel._verdict_lines.text.contains(Inspection.EXCUSES[&"faul"]), "Fahrer bleibt stumm: „%s“" % _panel._verdict_lines.text)
	_check_fits(_panel)
	_tap(KEY_W)
	await _frames(2)
	check(not Pad.active, "Tastatur übernimmt nicht wieder")


## Läuft die Nachfrist ab, während noch geprüft wird, endet die Schicht von selbst und räumt auf.
func test_overtime_ends_the_shift_and_clears_the_screen() -> void:
	await _start()
	_game.career.shifts = 2
	_bay.next_delivery = Inspection.generate(_bay.rng, 1, 1, 60, [])
	_bay.start_shift()
	await _arrival()
	_tap(KEY_F)
	await _frames(2)
	var last_row: Rect2 = _panel._rows[&"menge"].panel.get_global_rect()
	var first := _panel._stamp.position.y
	check(_panel._stamp.visible and _panel._verdict.visible and first >= last_row.end.y - 10.0, "Stempel verdeckt Zeilen: %.0f, Zeile endet %.0f" % [first, last_row.end.y])
	_bay.next_delivery = Inspection.generate(_bay.rng, 1, 2, 60, [])
	await _arrival()
	check(not _panel._stamp.visible and not _panel._verdict.visible, "Stempel bleibt über der nächsten Lieferung")
	_tap(KEY_F)
	await _frames(2)
	check(is_equal_approx(_panel._stamp.position.y, first), "Zweiter Stempel sitzt woanders: %.1f statt %.1f" % [_panel._stamp.position.y, first])
	await _arrival()
	_bay.shift.time_left = -Shift.OVERTIME - 1.0
	await physics_frames(3)
	await _frames(3)
	check(not _bay.is_on_shift() and _bay.pallet == null and _bay.state == InspectionBay.State.IDLE, "Schicht hängt nach der Nachfrist")
	check(_panel.is_open() and _game.career.shifts == 3, "Kein Bericht nach der Nachfrist")
	check(not _panel._stamp.visible and not _panel._verdict.visible and not _panel._side.visible, "Reste der Schicht bleiben im Bild")
	# Die Leertaste schließt den Bericht, ohne dass die Figur davon springt.
	_tap(KEY_SPACE)
	await physics_frames(1)
	check(_player.velocity.y <= 0.01, "Figur springt beim Bestätigen")
	await physics_frames(3)
	await _frames(2)
	check(not _panel.is_open() and not _player.in_menu and _player.velocity.y <= 0.01, "Bericht gibt die Figur nicht frei")


## Fährt etwas auf die Waage, während die Palette anrollt, wartet sie, statt darin zu landen.
func test_pallet_waits_while_the_scale_is_blocked() -> void:
	await _start()
	_game.career.shifts = 2
	_bay.start_shift()
	var waited := 0
	while _bay.state != InspectionBay.State.ARRIVING and waited < 300:
		await physics_frames(1)
		waited += 1
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles")[0]
	var home := jack.global_transform
	jack.global_position = InspectionBay.SPOT + Vector3.UP * 0.1
	jack.reset_physics_interpolation()
	await physics_frames(240)
	check(_bay.state == InspectionBay.State.ARRIVING and _bay.pallet != null, "Palette landet trotz Fahrzeug auf der Waage")
	jack.global_transform = home
	jack.reset_physics_interpolation()
	await physics_frames(90)
	check(_bay.state == InspectionBay.State.CHECKING, "Palette landet nicht, nachdem die Waage frei ist")


## Dauerlauf: In jedem Rang prüft ein Automat zufällige Lieferungen, mal richtig, mal absichtlich
## falsch. Das Urteil muss zur Wahrheit passen, und nichts darf dabei einen Fehler werfen.
func test_every_rank_plays_through_random_deliveries() -> void:
	await _start()
	_game.career.shifts = 5
	_bay.rng.seed = 2024
	var number := 0
	for rank in range(1, Inspection.RANKS.size() + 1):
		_game.career.points = int(Inspection.RANKS[rank - 1].points)
		await _face_desk()
		check(_bay.start_shift() and _bay.shift.rank == rank, "Schicht in Rang %d beginnt nicht" % rank)
		for round in 3:
			await _arrival()
			number += 1
			var delivery := _bay.delivery
			var faults := Inspection.faults(delivery, rank)
			var clean: bool = faults.rows.is_empty() and faults.crates.is_empty()
			check(_bay.pallet != null and _bay.pallet.get_child_count() > 0 and delivery.crates.size() >= 4, "Rang %d: leere Palette" % rank)
			check(_bay.display_text().contains(str(delivery.weight)), "Waage zeigt „%s“ statt %d kg" % [_bay.display_text(), delivery.weight])
			_check_fits(_panel)
			var botch := number % 3 == 0
			if botch and clean:
				_bay.toggle_flag(&"menge")
			elif not botch:
				for row: StringName in faults.rows:
					_bay.toggle_flag(row)
				for index: int in faults.crates:
					await _look_at_crate(index)
					check(_bay.aimed.get("index", -1) == index, "Rang %d: Kiste %d von %d nicht zu treffen (%s)" % [rank, index, delivery.crates.size(), _bay.aimed])
					_bay.toggle_mark(index)
			var before := _bay.shift.right
			check(_bay.stamp(clean != botch), "Rang %d: Stempel verweigert (sauber %s, Pfusch %s)" % [rank, clean, botch])
			check(_bay.shift.right - before == int(not botch), "Rang %d, Lieferung %d (%s): Urteil passt nicht zur Wahrheit" % [rank, number, delivery.anomalies])
			await _frames(2)
			_check_fits(_panel)
		check(_bay.shift.checked == 3, "Rang %d: %d geprüft" % [rank, _bay.shift.checked])
		_bay.shift.time_left = 0.0
		var waited := 0
		while _bay.is_on_shift() and waited < 900:
			await physics_frames(1)
			waited += 1
		await _frames(3)
		check(not _bay.is_on_shift() and _panel.is_open(), "Rang %d: kein Feierabend nach %d Bildern" % [rank, waited])
		_check_fits(_panel)
		_tap(KEY_ENTER)
		await _frames(2)
		check(not _panel.is_open() and _bay.pallet == null, "Rang %d: Bericht oder Palette bleibt stehen" % rank)
	check(_game.career.shifts == 5 + Inspection.RANKS.size(), "Laufbahn zählt %d Schichten" % _game.career.shifts)


## Wer danebenliegt, sieht, was er übersehen hat, und verliert die Serie.
func test_wrong_verdict_explains_itself() -> void:
	await _start()
	_game.career.points = int(Inspection.RANKS[3].points)
	_bay.start_shift()
	_bay._lessons.assign([[], [&"charge", &"faul"]])
	await _arrival()
	_tap(KEY_F)
	await _arrival()
	check(_bay.shift.streak == 1, "Serie beginnt nicht")
	_tap(KEY_F)
	await _frames(3)
	check(_bay.shift.streak == 0 and _bay.shift.errors >= 2 and _bay.shift.right == 1, "Fehlurteil zählt als richtig")
	check(_panel._verdict.visible and _panel._verdict_lines.text.contains("Charge"), "Auflösung fehlt: „%s“" % _panel._verdict_lines.text)
	check(_panel._verdict_lines.text.contains("Kiste"), "Übersehene Kisten fehlen: „%s“" % _panel._verdict_lines.text)
	_check_fits(_panel)
	# Vom Pult aus lässt sich die Schicht vorzeitig beenden.
	await _arrival()
	await _face_desk()
	_tap(KEY_E)
	await _frames(3)
	check(_panel.is_open(), "Pult öffnet während der Schicht nicht")
	_check_fits(_panel)
	_tap(KEY_ENTER)
	await _frames(5)
	check(not _bay.is_on_shift() and _panel.is_open() and _game.career.shifts == 1, "Schicht endet nicht am Pult")
	_tap(KEY_ESCAPE)
	await _frames(3)
	check(not _panel.is_open(), "Esc schließt den Bericht nicht")


## Auf dem Prüfplatz steht kein Regal, und ein Fahrzeug auf der Waage hält die Lieferung auf.
func test_bay_keeps_its_place() -> void:
	await _start()
	var planner: Planner = _game.get_node("Planner")
	check(not planner.can_place(&"regal", planner.snapped_position(InspectionBay.SPOT), 0.0), "Regal auf der Waage erlaubt")
	check(not planner.can_place(&"regal", planner.snapped_position(InspectionBay.DESK), 0.0), "Regal im Pult erlaubt")
	var jack: Vehicle = get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v.title == "BT")[0]
	jack.global_position = InspectionBay.SPOT
	jack.reset_physics_interpolation()
	_bay.start_shift()
	await physics_frames(30)
	check(_bay.pallet == null and _bay.state == InspectionBay.State.WAITING, "Lieferung rollt in den BT")
	jack.global_position = Vector3(5, 0, 8)
	jack.reset_physics_interpolation()
	await _arrival()
	check(_bay.pallet != null, "Nach dem Wegfahren kommt keine Lieferung")


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	_bay = _game.bay
	_panel = _game.get_children().filter(func(node: Node) -> bool: return node is Hud)[0]._inspection
	await physics_frames(5)
	await _face_desk()


func _face_desk() -> void:
	await _look_at(InspectionBay.DESK + Vector3.UP, Vector3(0, 0, 1.4))


## Stellt die Figur `offset` neben den Punkt und richtet den Blick darauf.
func _look_at(point: Vector3, offset: Vector3) -> void:
	_player.global_position = Vector3(point.x, 0.02, point.z) + offset
	_player.velocity = Vector3.ZERO
	var to := point - _player.global_position - Vector3.UP * Player.EYE_HEIGHT
	_player.rig.yaw = atan2(-to.x, -to.z)
	_player.rig.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await physics_frames(3)


## Von außen schräg auf die Kiste, so wie man um die Palette herumgeht.
func _look_at_crate(index: int) -> void:
	var out := CheckedPallet.outside(index)
	var middle := _bay.pallet.to_global(_bay.pallet.place(index).origin + Vector3(out.x * 0.19, 0.12, 0))
	await _look_at(middle, Vector3(out.x * 1.3, 0, out.y * 0.25))


## Wartet, bis die nächste Lieferung auf der Waage steht.
func _arrival() -> void:
	var before := _bay.delivery
	var waited := 0
	while (_bay.state != InspectionBay.State.CHECKING or _bay.delivery == before) and waited < 900:
		await physics_frames(1)
		waited += 1
	check(_bay.state == InspectionBay.State.CHECKING, "Keine Lieferung nach %d Bildern" % waited)
	await physics_frames(50)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _press_pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


## Kein Text ragt aus seinem Rahmen oder aus dem Bild.
func _check_fits(part: Control) -> void:
	var screen := part.get_viewport_rect().grow(1)
	for label: Label in part.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.text == "":
			continue
		var rect := label.get_global_rect()
		var wide := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		wide += label.get_theme_stylebox("normal").get_minimum_size().x
		check(label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.clip_text or label.text.contains("\n") or wide <= label.size.x + 1.0,
				"„%s“ ist %d breit, hat aber nur %d" % [label.text, wide, label.size.x])
		check(screen.encloses(rect) or label.rotation != 0.0, "„%s“ ragt aus dem Bild: %s" % [label.text, rect])
