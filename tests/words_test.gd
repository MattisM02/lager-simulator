extends TestCase
## Deutsch und Englisch: Es fehlt nichts, es passt zusammen, und der Wechsel wirkt mitten im Spiel.

const FILE := "user://test_sprache.cfg"
## Eigennamen und Kürzel, die in jeder Sprache gleich bleiben.
const SAME := ["WA", "WE", "XP", "NORDHUB", "Version", "Deutsch", "English", "WASD", "min",
	"max", "kg", "Li", "Ion"]

var _tool: GDScript = load("res://tools/words.gd")
var _game: Game
var _hud: Hud


func test_words_nothing_is_missing() -> void:
	var missing: PackedStringArray = _tool.missing()
	check(missing.is_empty(), "Ohne englische Übersetzung (tools/words.gd listet sie):\n%s" % "\n".join(missing))
	var stale: PackedStringArray = _tool.stale()
	check(stale.is_empty(), "Übersetzt, steht aber nicht mehr im Code: %s" % stale)


## „selbst“ sieht aus wie eine Kennung und blieb deshalb schon einmal deutsch.
func test_words_small_ones_are_noticed_too() -> void:
	check(RegEx.create_from_string(_tool.GERMAN).search("BT rufen") != null, "„BT rufen“ gilt nicht als Text")
	for row: String in ['for text: String in ["Aufträge", "selbst", "Kisten"]:', 'label.text = "selbst"']:
		check(_tool.is_small_text(row, row.find('"selbst"')), "Nicht bemerkt: %s" % row)
	for row: String in ['for side: String in ["left", "selbst", "top"]:', 'data.get("selbst")', '[["selbst", "Drehen"], ["B", "Weg"]]'.replace("selbst", "selbst_drehen")]:
		check(not _tool.is_small_text(row, row.find('"selbst')), "Kennung für Text gehalten: %s" % row)


## Die Namen auf der Seite „Steuerung“ stehen in einer Liste, die tools/words.gd nicht vollständig erkennt.
func test_words_every_key_has_an_english_name() -> void:
	var known := ""
	for file in DirAccess.get_files_at("res://translations/en"):
		if file.ends_with(".po"):
			known += FileAccess.get_file_as_string("res://translations/en/" + file)
	for action: StringName in Keymap.ACTIONS:
		if action not in Keymap.HIDDEN:
			check('msgid "%s"' % Keymap.ACTIONS[action][1] in known, "„%s“ fehlt auf Englisch" % Keymap.ACTIONS[action][1])


func test_words_fill_in_the_same_values() -> void:
	var places := RegEx.create_from_string("%[-+0-9.*]*[a-z]|%%|\\n")
	var entries: Dictionary = _tool.entries()
	check(entries.size() > 500, "Nur %d Einträge gelesen" % entries.size())
	for german: String in entries:
		var english: String = entries[german]
		var both: Array = [german, english].map(func(text: String) -> Array:
			return places.search_all(text).map(func(found: RegExMatch) -> String: return found.get_string()))
		check(both[0] == both[1], "„%s“ und „%s“ füllen Verschiedenes ein" % [german, english])
		check(english != "", "„%s“ ist leer übersetzt" % german)


## Jeder Bereich hat seine Datei; steht ein Wort in zweien, muss es in beiden gleich heißen.
func test_words_mean_the_same_in_every_file() -> void:
	var all := {}
	for name in DirAccess.get_files_at(Words.FOLDER):
		if not name.ends_with(".po"):
			continue
		var entries: Dictionary = _tool.entries(name)
		for german: String in entries:
			check(all.get(german, entries[german]) == entries[german], "„%s“ heißt mal „%s“, mal „%s“" % [german, all.get(german), entries[german]])
			all[german] = entries[german]


func test_words_numbers_follow_the_language() -> void:
	check(Ui.euro(1500) == "1.500 €" and Ui.euro(-1500) == "−1.500 €" and Ui.euro(1234567) == "1,23 Mio. €", "Deutsch: %s, %s" % [Ui.euro(1500), Ui.euro(1234567)])
	check(Ui.times(1.05) == "×1,05" and Ui.times(10.0) == "×10" and Ui.times(1.5) == "×1,5" and Ui.times(2.0) == "×2" and Ui.rate(3) == "+3 €/s" and Ui.rate(3.08) == "+3,08 €/s" and Ui.rate(375.5) == "+376 €/s" and Ui.euro(12500000) == "12,50 Mio. €", "Deutsch: %s %s" % [Ui.times(1.5), Ui.rate(3)])
	Settings.change(&"sprache", 1)
	check(Ui.euro(1500) == "€1,500" and Ui.euro(-1500) == "−€1,500" and Ui.euro(1234567) == "€1.23M" and Ui.euro(2000000000) == "€2.00B",
			"Englisch: %s, %s, %s" % [Ui.euro(1500), Ui.euro(-1500), Ui.euro(1234567)])
	check(Ui.times(1.5) == "×1.5" and Ui.times(2.0) == "×2" and Ui.rate(3) == "+€3/s" and Ui.rate(3.5) == "+€3.50/s", "Englisch: %s %s" % [Ui.times(1.5), Ui.rate(3)])
	check(Ui.duration(24 * 3600.0) == "1 day 0 h" and Ui.duration(100 * 3600.0) == "4 days 4 h", "Dauer: %s" % Ui.duration(100 * 3600.0))
	check(Words.many("Du hast %d Stern", "Du hast %d Sterne", 1) % 1 == "You have 1 star" and Words.many("Du hast %d Stern", "Du hast %d Sterne", 3) % 3 == "You have 3 stars", "Mehrzahl falsch")


func test_words_first_start_follows_the_computer_then_the_choice() -> void:
	DirAccess.remove_absolute(FILE)
	Settings.open(FILE)
	check(Settings.value(&"sprache") == Words.of_system(), "Erster Start fragt den Rechner nicht")
	for language in [1, 0]:
		Settings.change(&"sprache", language)
		Settings.save()
		Settings.close()
		check(not Words.is_english(), "Ohne Datei ist nicht Deutsch eingestellt")
		Settings.open(FILE)
		check(Settings.value(&"sprache") == language and Words.is_english() == (language == 1), "Sprache %d nicht gemerkt" % language)
	Settings.close()
	DirAccess.remove_absolute(FILE)


func test_words_title_offers_both_languages() -> void:
	await _start()
	var layer := CanvasLayer.new()
	add_child(layer)
	var title := TitleMenu.new(_game, true)
	layer.add_child(title)
	await _frames(3)
	check(title._languages.map(func(button: Button) -> String: return seen(button)) == ["Deutsch", "English"], "Sprachen fehlen auf dem Titelbild")
	title._languages[1].pressed.emit()
	await _frames(3)
	var text := texts_of(title)
	check("Continue" in text and "Warehouse level" in text and "€" in text and not "Lagerstufe" in text, "Titelbild bleibt deutsch: %s" % text)
	check(seen(title._languages[0]) == "Deutsch" and seen(title._languages[1]) == "English", "Die Sprachen heißen nicht mehr wie sie heißen")
	title._languages[0].pressed.emit()
	await _frames(3)
	check("Weiterspielen" in texts_of(title), "Zurück auf Deutsch geht nicht: %s" % texts_of(title))


func test_words_standing_messages_move_along() -> void:
	await _start()
	var notices := _hud._notices
	for toast in notices._toasts:
		toast.free()
	notices._toasts.clear()
	var german: Array[String] = [tr("Auftrag #%d verladen: +%s") % [7, Ui.euro(1500)], "Zu teuer",
			"%s: %s" % [tr("Leichte Schuhe"), tr("+%d %% Gehtempo") % 14], tr("%s kommen mit dem nächsten Lkw") % Goods.title(&"aepfel")]
	for text in german:
		_game.message.emit(text)
	notices.show_goal({"text": "Kaufe einen Ausbau", "reward": 2500000})
	await _frames(2)
	Settings.change(&"sprache", 1)
	var shown := texts_of(notices)
	for text: String in ["Order #7 loaded: +€1,500", "Too expensive", "Light shoes: +14% walking speed", "Buy an upgrade", "+€2.50M"]:
		check(text in shown, "„%s“ fehlt nach dem Umschalten: %s" % [text, shown])
	check(notices._waiting == ["Apples arrive with the next truck"], "Was wartet, bleibt deutsch: %s" % [notices._waiting])
	Settings.change(&"sprache", 0)
	shown = texts_of(notices)
	for text: String in german.slice(0, 3) + ["Kaufe einen Ausbau", "+2,50 Mio. €"]:
		check(text in shown, "„%s“ kommt nicht zurück: %s" % [text, shown])


func test_pack_signs_keep_their_size() -> void:
	var gauge := PackSigns.Height.new()
	add_child(gauge)
	var stand := PackSigns.Stand.new()
	add_child(stand)
	await _frames(2)
	var before := [gauge.size, stand.size]
	for language in 2:
		Settings.change(&"sprache", language)
		for height: float in [0.0, 1.11, 1.8, 2.0, 2.3]:
			gauge.show_height(height)
			await _frames(1)
			check(gauge.color() == (Ui.TEXT if height < 1.8 else Ui.MONEY if height <= 2.0 else Ui.BAD), "Falsche Farbe bei %.2f m" % height)
			check(Ui.width(Words.decimal(height, 2) + " m", Ui.SMALL, Ui.font(Ui.BOLD)) <= gauge._board.size.x, "Zahl breiter als die Säule")
	for state in 3:
		stand.show_state(state)
		await _frames(1)
		check(stand.glyph.id == [&"stabil", &"wackelig", &"kippt"][state], "Falsches Zeichen für Stand %d" % state)
	check([gauge.size, stand.size] == before, "Anzeigen ändern ihre Größe")


## Jeder Eintrag wird zu ‹Eintrag›. Was danach außerhalb der Klammern Buchstaben hat, kam an der Übersetzung vorbei.
## Umgestellt wird mitten im Spiel, also muss sich auch alles erneuern, was schon dasteht.
func test_words_nothing_visible_slips_past_the_translation() -> void:
	await _start()
	_late()
	await _frames(20)
	_hud.toggle_shop()
	await _frames(5)
	# Meldungen, die schon dastehen, verschwinden von selbst.
	_hud._notices.hide()
	_mark_all()
	await _frames(40)
	_check_marked(_hud, "Laden, gerade umgestellt")
	for page in 3:
		_hud._shop._show_page(page)
		await _frames(8)
		_check_marked(_hud, "Laden, Seite %d" % page)
	_hud.toggle_shop()
	await _frames(8)
	_check_marked(_hud, "Spiel")
	for toast: Control in _hud._notices._toasts:
		toast.queue_free()
	_hud._notices._toasts.clear()
	_hud._notices.show()
	_hud._welcome.open({"gone": 8040.0, "seconds": 8040.0, "amount": 12345}, 2)
	await _frames(8)
	_check_marked(_hud, "Begrüßung")
	_hud._welcome.hide()
	_hud._notices.show_level(5, _game.progress)
	_hud._notices.show_practice("Gabelstapler", 3)
	_game.message.emit(tr("Auftrag #%d verladen: +%s") % [9, Ui.euro(1500)])
	await _frames(8)
	_check_marked(_hud, "Meldungen")
	var pause: PauseMenu = _game.find_children("*", "PauseMenu", true, false)[0]
	pause.open()
	for tab in 4:
		if tab < pause._tabs.size():
			pause.show_tab(tab)
		await _frames(4)
		_check_marked(pause, "Pause %d" % tab)
	pause.close()
	_player().rig.toggle_plan()
	_hud._help_full = true
	await _frames(60)
	_check_marked(_hud, "Planung")
	for tile: Control in _hud._plan._tools.values() + _hud._plan._goods.values():
		_hud._plan.point_at(tile)
		await _frames(2)
		_check_marked(_hud, "Planung, Kachel")
	for part: Node in get_tree().get_nodes_in_group("vehicles") + _game.find_children("*", "ScoreBoard", true, false) \
			+ _game.find_children("*", "GateBoards", true, false) + _game.find_children("*", "PlanMarks", true, false):
		_check_marked(part, "Halle")
	_player().rig.toggle_plan()
	await _frames(90)
	_check_marked(_game, "Ganze Halle", true)


## Englisch ist mal länger, mal kürzer: Es muss in dieselben Rahmen passen, auch bei späten, langen Beträgen.
func test_words_english_fits_everywhere() -> void:
	Settings.change(&"sprache", 1)
	await _start()
	_late()
	_hud._status.set_money(_game.money)
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(2560, 1080)]:
		get_window().size = size
		await _frames(12)
		check_fits(_hud._status)
		check_fits(_hud._orders)
		_hud.toggle_shop()
		for page in 3:
			_hud._shop._show_page(page)
			await _frames(12)
			check_fits(_hud._shop)
		_hud.toggle_shop()
		_player().rig.toggle_plan()
		await _frames(30)
		check_fits(_hud._plan)
		for tile: Control in _hud._plan._tools.values() + _hud._plan._goods.values():
			_hud._plan.point_at(tile)
			await _frames(2)
			check_fits(_hud._plan)
		_hud._plan.point_at(null)
		_player().rig.toggle_plan()
		await _frames(30)
		var pause: PauseMenu = _game.find_children("*", "PauseMenu", true, false)[0]
		pause.open()
		for tab in pause._tabs.size():
			pause.show_tab(tab)
			await _frames(4)
			check_fits(pause)
		pause.close()
	get_window().size = Vector2i(1280, 720)
	await _frames(2)


func clean_up() -> void:
	TranslationServer.clear()
	Words._loaded = false
	Settings.close()
	await super()


## Lange Beträge, Eilauftrag, alle Seiten mit etwas darauf.
func _late() -> void:
	var progress := _game.progress
	_game.money = 123456789
	progress.level = 48
	progress.stars = 12
	progress.streak = 7
	progress.streak_left = 40.0
	for id: StringName in progress.stats:
		progress.stats[id] = 1234567
	for id: StringName in Progress.UPGRADES:
		progress.owned[id] = int(Progress.UPGRADES[id].max) / 2
	while _game.orders.size() < 4:
		_game.orders.append(Order.random(_game.orders.size() + 1, _game.rng))
	_game.orders[-1].rush = Game.RUSH_TIME * 0.6


func _mark_all() -> void:
	var marked := Translation.new()
	marked.locale = "en"
	for german: String in _tool.entries():
		marked.add_message(german, "‹%s›" % german)
	for pair: Array in _tool.plurals():
		marked.add_plural_message(pair[0], ["‹%s›" % pair[0], "‹%s›" % pair[1]])
	TranslationServer.clear()
	TranslationServer.add_translation(marked)
	for pair in Words._pairs:
		pair[1] = "‹%s›" % pair[0]
	Settings.change(&"sprache", 1)


## painted: Gemalte Schilder bleiben deutsch und werden übergangen, sie stehen in Großbuchstaben oder an der Tafel fürs saubere Fahren.
func _check_marked(part: Node, where: String, painted := false) -> void:
	var inner := RegEx.create_from_string("‹[^‹›]*›")
	var letters := RegEx.create_from_string("[A-Za-zÄÖÜäöüß]{2,}")
	for type: String in ["Label", "Button", "Label3D"]:
		for one: Node in part.find_children("*", type, true, false):
			if not one.is_visible_in_tree() or one.text == "":
				continue
			var rest := seen(one)
			if painted and one is Label3D and (rest == rest.to_upper() and not "‹" in rest or "Sauber fahren" in rest or "ohne Anstoßen" in rest):
				continue
			while inner.search(rest):
				rest = inner.sub(rest, "", true)
			for word in letters.search_all(rest):
				check(SAME.has(word.get_string()) or Crew.NAMES.has(word.get_string()), "%s: „%s“ ist nicht übersetzt (%s)" % [where, seen(one), part.get_path_to(one)])


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player().capture_mouse = false
	_hud = _game.get_node("Hud")
	await _frames(3)


func _player() -> Player:
	return _game.get_node("Player")


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
