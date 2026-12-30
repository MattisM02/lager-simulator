extends TestCase
## Die Größe der Oberfläche: nie zu klein zum Lesen, nie größer als das Fenster, auch mit breiterer Schrift.

const WINDOWS: Array[Vector2i] = [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const WIDER := 1.2

var _game: Game
var _hud: Hud


func test_scale_never_falls_below_the_smallest_readable_size() -> void:
	for window in WINDOWS:
		var fit := window.y / UiScale.DRAWN_FOR.y
		for choice: int in [Settings.AUTO, 0, 1, 2]:
			var points := Ui.TINY * fit * UiScale.factor(window, choice)
			check(points >= UiScale.LEAST - 0.01, "Kleinste Schrift nur %.1f Punkte bei %s, Wahl %d" % [points, window, choice])
	check(Ui.TINY * 1.5 * UiScale.factor(Vector2(1920, 1080), 2) >= 26.0, "Groß ist auf dem Fernseher zu klein")
	check(Ui.TINY * 1.5 * UiScale.factor(Vector2(1920, 1080), 0) >= 18.0, "Klein ist am Rechner zu klein")
	check(is_equal_approx(UiScale.factor(Vector2(1920, 1080), Settings.AUTO), 1.0), "Automatik ändert ein gewöhnliches Fenster")
	check(is_equal_approx(UiScale.factor(Vector2(1920, 1080), Settings.AUTO, true), 1.25), "Automatik lässt den Fernseher klein")


func test_scale_follows_the_setting_and_the_window() -> void:
	await _start()
	var window := get_window()
	Settings.change(&"groesse", 2)
	check(is_equal_approx(window.content_scale_factor, 1.25), "Groß wirkt nicht: %s" % window.content_scale_factor)
	Settings.change(&"groesse", 1)
	check(is_equal_approx(window.content_scale_factor, 1.0), "Normal wirkt nicht")
	window.size = Vector2i(960, 540)
	await _frames(2)
	check(window.content_scale_factor > 1.1, "Kleines Fenster bekommt keine größere Schrift")
	window.size = Vector2i(1280, 720)
	await _frames(2)
	check(is_equal_approx(window.content_scale_factor, 1.0), "Bleibt groß, wenn das Fenster wieder größer ist")


## Startet das Spiel gleich im kleinen Fenster, passt es ebenso.
func test_scale_fits_from_the_first_frame() -> void:
	get_window().size = Vector2i(960, 540)
	await _start()
	_game.player.rig.toggle_plan()
	await _frames(5)
	var screen := _hud._root.get_viewport_rect().grow(1)
	check(screen.encloses(_hud._plan.get_global_rect()), "Leiste ragt hinaus: %s in %s" % [_hud._plan.get_global_rect(), screen])


func test_scale_everything_fits_in_german() -> void:
	await _everything_fits(0)


func test_scale_everything_fits_in_english() -> void:
	await _everything_fits(1)


## „lohnt nach 12 min“ und Verwandte: immer Luft an beiden Seiten, notfalls mit kürzerem Text.
func test_scale_upgrade_details_never_get_cut_off() -> void:
	var usual := _widen()
	await _start()
	_game.progress.level = 60
	for language in 2:
		Settings.change(&"sprache", language)
		for choice in 3:
			Settings.change(&"groesse", choice)
			_hud._shop.open()
			await _frames(4)
			var page := _hud._shop.skills()
			for id: StringName in Progress.UPGRADES:
				_hud._shop.choose(id)
				await _frames(1)
				check(page._effect.get_theme_font("font").get_string_size(seen(page._effect), HORIZONTAL_ALIGNMENT_LEFT, -1, page._effect.get_theme_font_size("font_size")).x <= page._effect.size.x + 0.5,
						"Größe %d: „%s“ abgeschnitten" % [choice, seen(page._effect)])
				var name_wide := Ui.width(tr(Progress.UPGRADES[id].name), Ui.SMALL, Ui.font(Ui.BOLD))
				check(name_wide <= SkillTree.CELL.x - 6, "„%s“ ist zu lang" % Progress.UPGRADES[id].name)
			_hud._shop.close()
	Ui._fonts = usual


## Ein Baum aus Zeichen ohne Namen sagt niemandem etwas: In jeder Sprache und Größe stehen sie da, sobald der Laden offen ist.
func test_scale_upgrade_names_are_there_on_opening() -> void:
	await _start()
	_game.progress.level = 60
	for window: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		get_window().size = window
		for language in 2:
			Settings.change(&"sprache", language)
			for choice: int in [0, UiScale.LARGE]:
				Settings.change(&"groesse", choice)
				_hud._shop.open()
				await _frames(6)
				var tree := _hud._shop.skills().tree
				var knot := tree._knots[tree.picked]
				var what := "%s, Sprache %d, Größe %d" % [window, language, choice]
				check(knot.title.visible, "Keine Namen: %s, Zoom %.2f, längster %.0f, Baum %s, Ausschnitt %s, alles %s, schmal %s" % [what, tree.zoom, tree._widest, tree.size, tree._framed, tree.shows_all(), _hud._shop._narrow()])
				check(tree.get_global_rect().encloses(Rect2(knot.get_global_transform() * SkillTree.Knot.middle(), Vector2.ZERO)), "Gewählter Ausbau nicht zu sehen: %s" % what)
				_hud._shop.close()


## Über dem Laden stehen nur Antworten und Dringendes, Neuigkeiten kommen danach.
func test_scale_news_wait_until_the_window_is_closed() -> void:
	await _start()
	var notices := _hud._notices
	await _frames(300)
	_hud._shop.open()
	await _frames(3)
	var shown := func() -> Array: return notices.toasts().filter(func(toast: Control) -> bool: return toast.visible).map(func(toast: Control) -> String: return toast.get_meta(&"text"))
	notices._pressed = -10000
	for i in 5:
		_game.message.emit("Neues %d" % i)
	check(shown.call().is_empty(), "Verdeckt den Laden: %s" % [shown.call()])
	_game.warned.emit("Dringend")
	check(shown.call() == ["Dringend"], "Dringendes fehlt: %s" % [shown.call()])
	notices._pressed = Time.get_ticks_msec()
	_game.message.emit("Zu teuer")
	check(shown.call() == ["Dringend", "Zu teuer"], "Antwort fehlt: %s" % [shown.call()])
	_hud._shop.close()
	await _frames(3)
	# Die drei neuesten, so viele wie Platz haben, der Rest danach.
	check(shown.call() + notices._waiting == ["Dringend", "Zu teuer", "Neues 2", "Neues 3", "Neues 4"], "Nach dem Schließen: %s, dann %s" % [shown.call(), notices._waiting])


## Echter Ablauf: Der Arbeitstag geht zu Ende, während man im Laden stöbert.
func test_scale_the_end_of_the_day_shows_over_the_shop() -> void:
	await _start()
	var notices := _hud._notices
	var day := _game.day
	day.running = true
	day.phase = Day.Phase.WORK
	day.minutes = Balance.DAY_END - 30.0
	day._said_end = false
	_hud._shop.open()
	await _frames(10)
	notices._pressed = -10000
	check(notices.hold and not day.is_over(), "Laden zu oder Tag schon vorbei")
	day.minutes = Balance.DAY_END
	await _frames(20)
	var seen_now := notices.toasts().filter(func(toast: Control) -> bool: return toast.is_visible_in_tree() and toast.modulate.a > 0.5 and "Feierabend" in toast.get_meta(&"text"))
	check(seen_now.size() == 1, "Feierabend nicht zu sehen: %s" % [notices.toasts().map(func(toast: Control) -> String: return toast.get_meta(&"text"))])
	check(_hud._shop.is_open and notices.get_index() > _hud._shop.get_index(), "Meldung liegt unter dem Laden")


func clean_up() -> void:
	Settings.close()
	get_window().size = Vector2i(1280, 720)
	get_window().content_scale_factor = 1.0
	await super()


func _everything_fits(language: int) -> void:
	Settings.change(&"sprache", language)
	await _start()
	_late()
	for window in WINDOWS:
		for choice: int in [0, 2]:
			Settings.change(&"groesse", choice)
			get_window().size = window
			await _frames(12)
			var where := "%s %s" % [window, "Klein" if choice == 0 else "Groß"]
			var screen := _hud._root.get_viewport_rect().grow(1)
			_apart([_hud._status, _hud._orders], screen, where)
			_hud.toggle_shop()
			# Beim Öffnen federt das Fenster kurz.
			await _frames(20)
			var head := Vector2.ZERO
			for page in _hud._shop._pages().size():
				_hud._shop._show_page(page)
				await _frames(4)
				var tab := _hud._shop._tabs[0].global_position
				check(page == 0 or absf(tab.x - head.x) < 1.0 and absf(tab.y - head.y) < 1.0, "Reiter rückt beim Umblättern, Seite %d bei %s: %s statt %s" % [page, where, tab, head])
				head = tab if page == 0 else head
				if page:
					# Auch wenn sich die Größe ändert, während diese Seite offen ist.
					Settings.change(&"groesse", 1)
					await _frames(3)
					Settings.change(&"groesse", choice)
					await _frames(3)
				check(screen.encloses(_hud._shop._window.get_global_rect()),
						"Laden ragt hinaus, Seite %d bei %s: %s in %s" % [page, where, _hud._shop._window.get_global_rect(), screen])
				check(page != 1 or not _hud._shop._scroll.clip_contents, "Meilensteine angeschnitten bei %s" % where)
				var more: Shop.More = _hud._shop.find_children("*", "", true, false).filter(func(part: Node) -> bool: return part is Shop.More).front()
				check((more.modulate.a == 1.0) == (more.left() > 1.0), "Anschnitt ohne Hinweis, Seite %d bei %s" % [page, where])
			_hud.toggle_shop()
			_game.player.rig.toggle_plan()
			await _frames(30)
			_apart([_hud._status, _hud._orders, _hud._plan], screen, where + " Planung")
			check_fits(_hud._plan)
			check(absf(_hud._plan.size.x - _hud._plan.get_combined_minimum_size().x) < 1.0, "Leere Ränder an der Leiste bei %s" % where)
			_game.player.rig.toggle_plan()
			await _frames(30)
			_hud._pause.open()
			for page in 3:
				_hud._pause._turn(page)
				await _frames(3)
				for card: Control in _hud._pause._cards:
					check(not card.visible or screen.encloses(card.get_global_rect()),
							"Pause %d ragt hinaus bei %s: %s in %s" % [page, where, card.get_global_rect(), screen])
			_hud._pause.close()


func _apart(parts: Array[Control], screen: Rect2, where: String) -> void:
	for i in parts.size():
		var mine := parts[i].get_global_rect()
		check(screen.encloses(mine), "%s ragt hinaus bei %s: %s in %s" % [parts[i], where, mine, screen])
		for other: Control in parts.slice(i + 1):
			check(not mine.intersects(other.get_global_rect()), "%s überdeckt %s bei %s: %s %s" % [parts[i], other, where, mine, other.get_global_rect()])


## Was noch nichts bringt, tritt zurück, und was für alle gilt, steht nur einmal da.
func test_shop_pages_do_not_repeat_themselves() -> void:
	await _start()
	_hud.toggle_shop()
	await _frames(20)
	var shop := _hud._shop
	shop._show_page(1)
	await _frames(3)
	var texts := shop._milestones.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	check(texts.filter(func(text: String) -> bool: return "+2 %" in text).size() == 1, "Der Lohn einer Stufe steht nicht genau einmal da: %s" % [texts])
	check(not texts.has("Stufe 0") and texts.has("0 / 10"), "Stufe 0 steht da oder das Ziel fehlt: %s" % [texts])
	shop._show_page(2)
	await _frames(3)
	var lines: Dictionary = shop._bonuses._lines
	for id: StringName in lines:
		var line: BonusPage.Line = lines[id]
		check(line.value.text != "×1,00" and line.how.text != "", "%s: „%s“, „%s“" % [id, line.value.text, line.how.text])
	var place: Vector2 = lines[&"level"].how.global_position
	_game.progress.level = 6
	shop._bonuses.refresh(_game.progress)
	await _frames(3)
	check(lines[&"level"].value.text == "×1,25" and lines[&"level"].meter.modulate.a == 1.0, "Lagerstufe: %s" % lines[&"level"].value.text)
	check(lines[&"level"].how.global_position.is_equal_approx(place), "Die Zeile springt, sobald sie etwas bringt")


## Der Aufstieg kommt erst nach der Zahl, die ihn auslöst. Die offene Seite darf nicht bei „25 / 25“ stehen bleiben.
func test_milestones_follow_the_tier_while_open() -> void:
	await _start()
	_hud.toggle_shop()
	var page := _hud._shop._milestones
	_hud._shop._show_page(1)
	_game.progress.stats[&"shipped"] = 10
	page.refresh(_game.progress)
	_game.progress.check_milestones()
	page.refresh(_game.progress)
	var card: MilestonePage.Card = page._cards.filter(func(each: MilestonePage.Card) -> bool: return each.id == &"shipped")[0]
	check(card._value.text == "10 / 25" and card._tier.text == "Stufe 1", "Seite zeigt „%s“ auf „%s“" % [card._value.text, card._tier.text])


## Sprachwechsel mitten im Spiel: Nichts bleibt in der alten Sprache oder im alten Zahlenformat stehen, auch wenn sich
## sein Wert nicht ändert. Gilt auch für verborgene Fenster und Schilder in der Halle.
func test_every_text_follows_the_language() -> void:
	await _start()
	_late()
	await _frames(40)
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		pallet.bonus = "+12 €"
		pallet.show_bonus()
	var german := {}
	for good: StringName in Goods.CATALOG:
		german[Goods.CATALOG[good].name] = true
	var words := RegEx.create_from_string("\\b(Einlagern|Sauber|Auftrag|Stufe|Serie|noch|Kisten|zahlt|und|oder|der|die|das|frei|fehlen|Schicht|Halle)\\b|\\d (€|Mio|Mrd)|\\d,\\d( |$|\\D)|\\d\\.\\d{3}\\b")
	var numbers := RegEx.create_from_string("€\\d|\\dM\\b|\\dB\\b|\\d,\\d{3}\\b|\\d\\.\\d( |$|\\D)")
	for plan: bool in [false, true]:
		if plan:
			_game.player.rig.toggle_plan()
			await _frames(30)
		# Einmal hin und zurück: Manche Aushänge schreiben sich dabei auf den neuesten Stand.
		Settings.change(&"sprache", 1)
		Settings.change(&"sprache", 0)
		var before := _texts()
		Settings.change(&"sprache", 1)
		var left := []
		for said: String in _texts().values():
			if words.search(said) or german.keys().any(func(name: String) -> bool: return Words.of(name) != name and name in said):
				left.append(said)
		check(left.is_empty(), "Auf Englisch steht noch da:\n%s" % "\n".join(left))
		Settings.change(&"sprache", 0)
		var after := _texts()
		var changed := before.keys().filter(func(part: Node) -> bool: return after.get(part, before[part]) != before[part])
		check(changed.is_empty(), "Zurück auf Deutsch steht etwas anderes da:\n%s" % "\n".join(changed.map(func(part: Node) -> String: return "%s -> %s" % [before[part], after[part]])))
		left = after.values().filter(func(said: String) -> bool: return numbers.search(said) != null)
		check(left.is_empty(), "Auf Deutsch englische Zahlen:\n%s" % "\n".join(left))


func _texts() -> Dictionary:
	var result := {}
	for type: String in ["Label", "Label3D", "Button"]:
		for part: Node in _game.find_children("*", type, true, false):
			result[part] = part.atr(part.text)
	return result


func test_messages_end_without_a_full_stop() -> void:
	await _start()
	_hud.show_message("Erst das Regal leer räumen.")
	check((_hud._notices._toasts[-1].get_meta(&"text") as String) == "Erst das Regal leer räumen", "Meldung endet mit Punkt")


## Lange Meldungen brechen in kleinen Fenstern um, statt über Konto oder Aufträge zu laufen.
func test_long_messages_stay_between_the_cards() -> void:
	await _start()
	Settings.change(&"groesse", 2)
	get_window().size = Vector2i(960, 540)
	await _frames(10)
	_hud.show_message("Feierabend · Angefangenes noch fertig machen, dann ausstempeln")
	await _frames(20)
	var toast := _hud._notices._toasts[-1].get_global_rect()
	for card: Control in [_hud._status, _hud._orders]:
		var side := card.get_global_rect()
		check(toast.position.x >= side.end.x or toast.end.x <= side.position.x, "Meldung %s liegt auf der Karte %s" % [toast, side])
	Settings.change(&"groesse", 1)
	get_window().size = Vector2i(1280, 720)


func test_plan_bar_has_one_left_edge() -> void:
	await _start()
	_game.get_node("Player").rig.toggle_plan()
	for goal: int in [0, 5]:
		_game.progress.goal = goal
		await _frames(30)
		var top := _hud._plan.report_row().get_global_rect().position.x
		var tile := _hud._plan.tiles().map(func(each: Control) -> float: return each.global_position.x if each.is_visible_in_tree() else INF)
		check(absf(tile.min() - top) < 0.6, "Ziel %d: Kacheln beginnen bei %.1f, die Zeile darüber bei %.1f" % [goal, tile.min(), top])


## Fehlt, knapp und da unterscheiden sich auch ohne Farbe, und keine Zahl rückt dabei.
func test_urgency_has_a_shape() -> void:
	await _start()
	_game.get_node("Player").rig.toggle_plan()
	await _frames(10)
	var tile: PlanBar.Tile = _hud._plan._goods.values()[0]
	var looks := []
	var places := []
	for color: Color in [Ui.MUTED, Ui.ACCENT, Ui.BAD]:
		tile.show_badge("4", color)
		var look := tile._badge.get_theme_stylebox("normal") as StyleBoxFlat
		looks.append([look.bg_color == Ui.BAD, look.border_color.a > 0.5 and look.get_border_width(SIDE_LEFT) > 0])
		places.append(tile._badge.get_global_rect())
		check(tile.get_global_rect().encloses(tile._badge.get_global_rect().grow(4)), "Der Rahmen ragt aus der Kachel")
	check(looks == [[false, false], [false, true], [true, false]], "Formen: %s" % [looks])
	check(places[0] == places[1] and places[1] == places[2], "Die Zahl rückt: %s" % [places])


## Macht die Schriften der Oberfläche um ein Fünftel breiter und gibt die alten zurück.
func _widen() -> Dictionary:
	Ui.font()
	Ui.font(Ui.BOLD)
	Ui.body_font()
	Ui.body_font(Ui.BOLD)
	var usual := Ui._fonts.duplicate()
	for id: StringName in [&"text", &"bold", &"body", &"body_bold"]:
		var face := (Ui._fonts[id] as FontVariation).duplicate() as FontVariation
		var axes := face.variation_opentype.duplicate()
		axes[TextServerManager.get_primary_interface().name_to_tag("wdth")] = 125
		face.variation_opentype = axes
		Ui._fonts[id] = face
	var part: float = Ui.width("lohnt nach 12 min", 100, Ui.font(Ui.BOLD)) / (usual[&"bold"] as Font).get_string_size("lohnt nach 12 min", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
	check(part >= WIDER - 0.01, "Die Schrift ist nur %.2f mal so breit" % part)
	return usual


## Später Spielstand: lange Beträge, alle Karten offen.
func _late() -> void:
	var progress := _game.progress
	_game.money = 123456789
	progress.level = 48
	progress.stars = 12
	progress.streak = 7
	progress.streak_left = 400.0
	for id: StringName in progress.stats:
		progress.stats[id] = 1234567
	for id: StringName in Progress.UPGRADES:
		progress.owned[id] = int(Progress.UPGRADES[id].max) / 2
	while _game.orders.size() < 8:
		_game.orders.append(Order.random(_game.orders.size() + 1, _game.rng))
	_hud._status.set_money(_game.money)


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	(_game.get_node("Player") as Player).capture_mouse = false
	_hud = _game.get_node("Hud")
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
