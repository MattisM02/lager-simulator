class_name PauseMenu
extends Control
## Pause: drei Knöpfe, die Regler erst hinter „Einstellungen“, dort nach Reitern. Das Lager steht still, der Spielstand ist beim
## Öffnen gesichert. Eine neue Einstellung kommt in _init unter den passenden _tab, eine neue Gruppe über _section. Die Karte ist
## immer so hoch wie der längste Reiter, damit beim Wechseln nichts springt.
## Maus, Tastatur und Gamepad bedienen dieselbe Liste: erst die Zeilen der Seite, darunter ihre Knöpfe.

signal opened
signal closed

const WIDTH := 588.0
const BUTTON := 250.0
## Reiter, den es nur in einer Runde gibt. Seine Werte stehen in Voice, bis auf Schwelle und Lautstärke.
const VOICE := "Stimme"
const LANGUAGE_NAMES: Array[String] = ["Deutsch", "English"]

var is_open := false

var _game: Game
## Vom Titelbild aus: nur die Einstellungen. Das Lager steht dort ohnehin und hat nichts zu sichern.
var _plain := false
var _rows: Dictionary[StringName, SettingRow] = {}
var _order: Array[StringName] = []
## Seite 0 sind die drei Knöpfe, Seite 1 die Einstellungen, Seite 2 die Steuerung.
var _page := 0
var _middle: CenterContainer
var _cards: Array[PanelContainer] = []
var _page_buttons: Array[Array] = [[], [], []]
var controls := ControlsPage.new()
## Mehrspieler: Code und wer dabei ist.
var _round: VBoxContainer
var _reach: Label
var _code: CodeSign
var _head: Label
var _people: VBoxContainer
## Reiter der Einstellungen: Name -> ihre Zeilen.
var _tabs: Dictionary[String, Array] = {}
var _tab_buttons: Array[Button] = []
var _tab_pages: Array[VBoxContainer] = []
var _tab_row: HBoxContainer
var _tab_room: MarginContainer
var _open_tab := 0
## Zeilen und Knöpfe der offenen Seite.
var _lines: Array:
	get:
		return _tabs.values()[_open_tab].filter(func(id: StringName) -> bool: return _rows[id].visible) if _page == 1 else []
var _buttons: Array:
	get:
		return _page_buttons[_page].filter(func(button: Button) -> bool: return button.visible)
## Erst die Zeilen, dann die Knöpfe. TABS steht für die Reiter darüber.
const TABS := -1
var _at := 0
var _sample := AudioStreamPlayer.new()


func _init(game: Game, plain := false) -> void:
	_game = game
	_plain = plain
	visible = false
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	# Nur leicht abgedunkelt: Das Sichtfeld ändert sich beim Ziehen sichtbar mit.
	shade.color = Color(0.02, 0.03, 0.05, 0.6 if plain else 0.42)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	_middle = middle
	middle.grow_horizontal = GROW_DIRECTION_BOTH
	middle.grow_vertical = GROW_DIRECTION_BOTH
	middle.resized.connect(_fit)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.set_anchors_preset(PRESET_FULL_RECT)
	for i in 3:
		_cards.append(Ui.panel(middle, Ui.box(Ui.SOLID, Ui.RADIUS, 24, Ui.EDGE)))
	var main := Ui.column(_cards[0], 12)
	_head = Ui.label(main, Ui.HEADLINE, Ui.TEXT, Ui.BOLD)
	_head.text = "Pause"
	_round = Ui.column(main, 6)
	_code = CodeSign.new(Ui.TITLE)
	_round.add_child(_code)
	_reach = Ui.label(_round, Ui.SMALL, Ui.MUTED)
	_reach.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_people = Ui.column(_round, 4)
	_button(main, 0, "Weiter", close)
	_button(main, 0, "Einstellungen", _turn.bind(1))
	# Der Host entscheidet, ob Gäste nur vorschlagen oder selbst einkaufen.
	_button(main, 0, "Gäste schlagen Einkäufe vor", _free_buying)
	_button(main, 0, "Runde verlassen", _leave_round)
	_button(main, 0, "Zusammen spielen", _open_round)
	_button(main, 0, "Online öffnen · über Cloudflare", func() -> void: NetSession.current.go_online())
	_button(main, 0, "Beenden", _quit)
	_page_buttons[0][2].hide()
	_cards[1].custom_minimum_size.x = WIDTH
	var lines := Ui.column(_cards[1], 2)
	var head := Ui.row(lines, 8)
	Ui.label(head, Ui.HEADLINE, Ui.TEXT, Ui.BOLD).text = "Einstellungen"
	Ui.spring(head)
	_tab_row = Ui.row(head, 8)
	var space := Control.new()
	space.custom_minimum_size.y = 6
	lines.add_child(space)
	_tab_room = MarginContainer.new()
	_tab_room.mouse_filter = MOUSE_FILTER_IGNORE
	lines.add_child(_tab_room)
	lines = _tab("Ton")
	_add(lines, &"gesamt", SettingRow.slider("Gesamt", 0, 100, 5, " %"))
	_add(lines, &"welt", SettingRow.slider("Lager und Fahrzeuge", 0, 100, 5, " %"))
	_add(lines, &"oberflaeche", SettingRow.slider("Münzen und Menüs", 0, 100, 5, " %"))
	lines = _tab("Bild")
	_add(lines, &"sichtfeld", SettingRow.slider("Sichtfeld", 60, 100, 1, "°"))
	_add(lines, &"grafik", SettingRow.choice("Grafik", ["Auto", "Hoch", "Mittel", "Niedrig"], Settings.AUTO))
	_add(lines, &"glaettung", SettingRow.choice("Kantenglättung", ["SMAA", "FSR 2"]))
	_add(lines, &"vollbild", SettingRow.choice("Anzeige", ["Fenster", "Vollbild"]))
	_add(lines, &"groesse", SettingRow.choice("Größe", ["Auto", "Klein", "Normal", "Groß"], Settings.AUTO))
	_add(lines, &"sprache", SettingRow.choice("Sprache", LANGUAGE_NAMES))
	lines = _tab("Spielen")
	_section(lines, "Umsehen")
	_add(lines, &"maus", SettingRow.slider("Empfindlichkeit", 20, 300, 10, " %"))
	_add(lines, &"umkehren", SettingRow.choice("Hoch und runter", ["Normal", "Umgekehrt"]))
	_section(lines, "Hilfen")
	_add(lines, &"zielhilfe", SettingRow.choice("Greifen", ["Genau zielen", "Großzügig"]))
	_add(lines, &"einfahren", SettingRow.choice("In Paletten einfahren", ["Allein", "Lenkhilfe"]))
	_add(lines, &"tasten", SettingRow.choice("Rennen, mehr Kisten", ["Halten", "Antippen"]))
	_add(lines, &"bewegung", SettingRow.choice("Bild beim Bewegen", ["Ruhig", "Lebendig"]))

	lines = _tab(VOICE)
	_add(lines, &"mikrofon", SettingRow.choice("Mikrofon", ["Aus", "Sprechtaste", "Automatisch"]))
	_add(lines, &"geraet", SettingRow.pick("Gerät", ["Standard"]))
	_add(lines, &"schwelle", SettingRow.slider("Hört ab", -60, -20, 2, " dB"))
	_section(lines, "Andere")
	_add(lines, &"stimmen", SettingRow.slider("Alle", 0, 100, 5, " %"))
	for i in NetRules.MAX_PLAYERS - 1:
		var row := SettingRow.slider("", 0, 200, 10, " %")
		row.zero = "Stumm"
		row.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_add(lines, StringName("person%d" % i), row)
		row.tapped.connect(_mute.bind(i))

	space = Control.new()
	space.custom_minimum_size.y = 14
	_cards[1].get_child(0).add_child(space)
	var foot := Ui.row(_cards[1].get_child(0), 16)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_button(foot, 1, "Steuerung", _turn.bind(2))
	_button(foot, 1, "Zurück", _back)
	Ui.dress(_page_buttons[0][0], true)
	Ui.dress(_page_buttons[1][1], true)
	_cards[2].add_child(controls)
	controls.left.connect(_back)
	add_child(_sample)


## Die Seite mit den Tasten hat ein festes Bild; ist es zu groß, wird sie als Ganzes kleiner.
func _fit() -> void:
	_middle.pivot_offset = _middle.size / 2
	Ui.shrink(_middle, _cards[_page].get_combined_minimum_size(), size - Vector2(16, 16))


func _exit_tree() -> void:
	if is_open and not _plain:
		get_tree().paused = false


func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	_show_voice()
	for id in _order:
		if Settings.DEFAULTS.has(id):
			_rows[id].value = Settings.value(id)
	for page in _tab_pages:
		_tab_room.custom_minimum_size.y = maxf(_tab_room.custom_minimum_size.y, page.get_combined_minimum_size().y)
	show_tab(0)
	_show_round()
	_turn(1 if _plain else 0)
	if not _plain:
		_game.store_now()
		# Im Mehrspieler läuft die Welt für die anderen weiter.
		get_tree().paused = NetSession.current == null
	opened.emit()


func _show_round() -> void:
	var session := NetSession.current
	_round.visible = session != null and not _plain
	# Mit Code und Namen steht alles auf einer Achse in der Mitte.
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _round.visible else HORIZONTAL_ALIGNMENT_LEFT
	_page_buttons[0][2].visible = _round.visible and session.hosts
	_page_buttons[0][3].visible = _round.visible
	_page_buttons[0][4].visible = session == null and not _plain
	_page_buttons[0][5].visible = _round.visible and TogetherMenu.can_go_online(session)
	_reach.visible = _round.visible and session.hosts
	if _reach.visible:
		_reach.text = TogetherMenu.reach_of(session)
	if session:
		_page_buttons[0][2].text = "Gäste kaufen selbst ein" if session.together.free else "Gäste schlagen Einkäufe vor"
		_code.code = session.code
		TogetherMenu.show_people(_people, session)
		_show_voice()
		if not session.changed.is_connected(_show_round):
			session.changed.connect(_show_round)


## Wer im Reiter „Stimme“ steht: Nummern der anderen, von oben.
func _others() -> Array:
	return NetSession.current.people.keys().filter(func(peer: int) -> bool: return peer != NetSession.current.me) if NetSession.current else []


func _show_voice() -> void:
	var session := NetSession.current
	var there := session != null and not _plain
	_tab_buttons[-1].visible = there
	if not there:
		if _open_tab == _tabs.size() - 1:
			show_tab(0)
		return
	_rows[&"mikrofon"].value = Voice.mode
	var devices: Array[String] = ["Standard"]
	for each in AudioServer.get_input_device_list():
		if each != String(VoiceSource.Mic.SYSTEM):
			devices.append(each)
	_rows[&"geraet"].rename("Gerät", devices)
	_rows[&"geraet"].value = maxi(devices.find(Voice.device), 0)
	var others := _others()
	for i in NetRules.MAX_PLAYERS - 1:
		var row := _rows[StringName("person%d" % i)]
		row.visible = i < others.size()
		if row.visible:
			row.rename(session.people[others[i]])
			row.value = session.voice.volume(others[i])


func _mute(i: int) -> void:
	NetSession.current.voice.toggle_quiet(_others()[i])
	_show_voice()


## Der eigene Pegel unter der Schwelle, solange der Reiter offen ist.
func _process(_delta: float) -> void:
	if is_open and _page == 1 and _tabs.keys()[_open_tab] == VOICE and NetSession.current:
		var row := _rows[&"schwelle"]
		row.meter = clampf(inverse_lerp(-60.0, -20.0, NetSession.current.voice.level), 0.0, 1.0) if Voice.mode != Voice.Mode.OFF else -1.0


## Der Host schließt die Runde und spielt allein weiter, ein Gast kommt zum Titelbild.
func _leave_round() -> void:
	var session := NetSession.current
	close()
	if session:
		session.leave()


func _free_buying() -> void:
	var together := NetSession.current.together
	together.free = not together.free
	_show_round()


## Öffnet die Runde mitten in der Schicht: Der Code steht gleich hier, und andere kommen dazu.
func _open_round() -> void:
	var session := NetSession.open(get_tree(), NetSession.saved_name())
	if session.port == 0:
		session.close()
		_game.message.emit("Kein Anschluss ist frei")
		return
	session.attach(_game)
	get_tree().paused = false
	_show_round()
	_choose(0)


func _turn(page: int) -> void:
	# Zurück steht man wieder auf dem Knopf, der dorthin führte. Vorn liegt Weiter, in den Einstellungen Zurück.
	var at := 1 if page == 0 and _page == 1 and visible and not _plain or page == 1 and _page != 2 else 0
	_page = page
	if page == 2:
		controls.open()
	for i in _cards.size():
		_cards[i].visible = i == page
	_fit()
	_choose(_lines.size() + at)


## Der Fuß bleibt stehen, nur die Zeilen darüber wechseln.
func show_tab(tab: int) -> void:
	tab = clampi(tab, 0, _tab_pages.size() - (1 if _tab_buttons[-1].visible else 2))
	var on_button := _at - _lines.size()
	_open_tab = tab
	for i in _tab_pages.size():
		_tab_pages[i].visible = i == tab
		Ui.dress_tab(_tab_buttons[i], i == tab)
	_choose(TABS if _at == TABS else _lines.size() + on_button if on_button >= 0 else 0)


## Der Reiter, in dem eine Einstellung steht.
func tab_of(id: StringName) -> int:
	for i in _tabs.size():
		if id in _tabs.values()[i]:
			return i
	return -1


## Eine Seite zurück; von der ersten aus geht das Spiel weiter.
func _back() -> void:
	if _page == 2:
		_turn(1)
	elif _page == 1 and not _plain:
		Settings.save()
		_turn(0)
	else:
		close()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	controls.stop()
	Settings.save()
	if not _plain:
		get_tree().paused = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if is_open and _page == 2:
		if controls.take(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_F11:
		_set_value(&"vollbild", 1 - Settings.value(&"vollbild"))
		if not is_open:
			Settings.save()
		get_viewport().set_input_as_handled()
		return
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		_back()
	elif event.is_action_pressed("ui_accept"):
		_press()
	elif event.is_action_pressed("ui_up", true):
		_choose(_at - 1)
	elif event.is_action_pressed("ui_down", true):
		_choose(_at + 1)
	elif _page == 1 and (event.is_action_pressed("ui_focus_next") or event is InputEventJoypadButton and event.pressed
			and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]):
		var back: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_LEFT_SHOULDER
		show_tab(posmod(_open_tab + (-1 if back else 1), _tabs.size() - (0 if _tab_buttons[-1].visible else 1)))
	elif event.is_action_pressed("ui_left", true):
		_step(-1)
	elif event.is_action_pressed("ui_right", true):
		_step(1)
	else:
		return
	get_viewport().set_input_as_handled()


func _choose(at: int) -> void:
	_at = clampi(at, TABS if _page == 1 else 0, _lines.size() + _buttons.size() - 1)
	for id in _order:
		_rows[id].chosen = _at >= 0 and _lines.find(id) == _at
	for i in _tab_buttons.size():
		(_tab_buttons[i].get_meta(&"ring") as Panel).visible = _at == TABS and i == _open_tab
	for i in _buttons.size():
		(_buttons[i].get_meta(&"ring") as Panel).visible = i == _at - _lines.size()


func _step(way: int) -> void:
	if _at == TABS:
		show_tab(_open_tab + way)
	elif _at < _lines.size():
		_rows[_lines[_at]].nudge(way)
	elif _page == 1:
		_choose(maxi(_at + way, _lines.size()))


func _press() -> void:
	if _at < _lines.size():
		if _at >= 0 and _lines[_at].begins_with("person"):
			_mute(int(String(_lines[_at]).right(1)))
		return
	# Die Leertaste springt auch. Erst wenn dieser Druck verarbeitet ist, läuft das Spiel weiter.
	var button: Button = _buttons[_at - _lines.size()]
	for i in 2:
		await get_tree().physics_frame
	# Mitten im Physikschritt darf die Pause nicht enden, das verträgt die Physik nicht.
	await get_tree().process_frame
	if is_open:
		button.pressed.emit()


func _quit() -> void:
	Settings.save()
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()


func _set_value(id: StringName, to: int) -> void:
	if not Settings.DEFAULTS.has(id):
		_set_voice(id, to)
		return
	Settings.change(id, to)
	_rows[id].value = Settings.value(id)
	match id:
		&"grafik":
			_game.choose_quality(to)
		&"glaettung":
			_game.set_quality(_game._quality)
		&"sichtfeld":
			_game.player.rig.set_view(_game.player.vehicle)
		&"gesamt", &"welt", &"oberflaeche":
			# Wer am Regler zieht, will etwas hören, auch wenn der Ton mit M aus war.
			AudioServer.set_bus_mute(0, false)
			_sample.bus = &"Welt" if id == &"welt" else &"Oberflaeche"
			_sample.stream = Noises.stream(&"crate") if id == &"welt" else Sounds.stream(&"grip")
			_sample.volume_db = -6.0 if id == &"welt" else -15.0
			_sample.play()


func _set_voice(id: StringName, to: int) -> void:
	var session := NetSession.current
	if session == null:
		return
	match id:
		&"mikrofon":
			session.voice.set_mode(to as Voice.Mode)
		&"geraet":
			var title := "" if to == 0 else _rows[id].value_text()
			session.voice.set_device(title)
			NetSession.save_device(title)
		_:
			session.voice.set_volume(_others()[int(String(id).right(1))], to)


func _tab(title: String) -> VBoxContainer:
	var page := Ui.column(_tab_room, 2)
	page.size_flags_vertical = SIZE_SHRINK_BEGIN
	var at := _tab_pages.size()
	_tab_pages.append(page)
	_tabs[title] = []
	var button := Button.new()
	button.text = title
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(96, 34)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(show_tab.bind(at))
	_tab_row.add_child(button)
	button.set_meta(&"ring", Ui.ring(button))
	_tab_buttons.append(button)
	return page


func _section(parent: Control, title: String) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = 8 if parent.get_child_count() > 0 else 0
	parent.add_child(space)
	Ui.caption(parent, title)


func _add(parent: Control, id: StringName, row: SettingRow) -> void:
	parent.add_child(row)
	_rows[id] = row
	_order.append(id)
	_tabs.values()[-1].append(id)
	row.changed.connect(func(to: int) -> void: _set_value(id, to))
	row.pointed.connect(func() -> void: _choose(_lines.find(id)))


func _button(parent: Control, page: int, text: String, action: Callable) -> void:
	var result := Button.new()
	result.text = text
	result.focus_mode = FOCUS_NONE
	result.custom_minimum_size = Vector2(BUTTON, 44)
	result.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	result.pressed.connect(action)
	parent.add_child(result)
	result.mouse_entered.connect(func() -> void: _choose(_lines.size() + _buttons.find(result)))
	_page_buttons[page].append(result)
	result.set_meta(&"ring", Ui.ring(result))
