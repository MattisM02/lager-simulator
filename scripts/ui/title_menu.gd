class_name TitleMenu
extends Control
## Titelbild: weiterspielen, neu anfangen, einstellen, beenden. Steht auf dem Startbild, sobald die Halle geladen ist.
## Neu anfangen fragt nach und legt den alten Spielstand beiseite, statt ihn zu löschen.

## Es geht ins Lager.
signal entered

const BUTTON := Vector2(300, 46)

## Einmal ohne Titelbild ins Spiel: nach "Neu anfangen" hat man sich schon entschieden.
static var skip := false

var _game: Game
var _begun: bool
var _pages: Array[VBoxContainer] = []
## Dunkle Fläche hinter der Rückfrage: Auf dem Foto wäre ihr Text schlecht zu lesen.
var _card: PanelContainer
## Knöpfe der Seite, die gerade zu sehen ist, und ihre Rahmen.
var _buttons: Array = [[], []]
var _frames: Array = [[], []]
var _page := 0
var _at := 0
var _settings: PauseMenu
var _together: TogetherMenu
var _stand: Label
var _lost: Label
var _languages: Array[Button] = []


## begun: Es gibt einen Spielstand, zu dem man zurückkann.
func _init(game: Game, begun: bool) -> void:
	_game = game
	_begun = begun
	process_mode = PROCESS_MODE_ALWAYS
	theme = Ui.theme()
	set_anchors_preset(PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.anchor_top = 0.3
	_pages.append(Ui.column(middle, 10))
	_card = Ui.panel(middle, Ui.box(Ui.SOLID, Ui.RADIUS, 28, Ui.EDGE))
	_card.visible = false
	_pages.append(Ui.column(_card, 10))
	_button(0, "Weiterspielen" if begun else "Spielen", entered.emit, true)
	if begun:
		# Im Himmel unter dem Namen des Standorts
		var stand := Ui.label(self, Ui.BODY, Ui.TEXT)
		_stand = stand
		stand.set_anchors_preset(PRESET_TOP_WIDE)
		stand.anchor_top = 0.25
		stand.anchor_bottom = 0.25
		stand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_button(0, "Neu anfangen", _turn.bind(1))
	_button(0, "Zusammen spielen", func() -> void: _together.open())
	_button(0, "Einstellungen", _open_settings)
	_button(0, "Beenden", _quit)

	var ask := Ui.label(_pages[1], Ui.HEADLINE, Ui.TEXT, Ui.BOLD)
	ask.text = "Wirklich neu anfangen?"
	var lost := Ui.label(_pages[1], Ui.BODY, Ui.TEXT)
	_lost = lost
	for line: Label in [ask, lost]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(1, "Abbrechen", _turn.bind(0), true)
	_button(1, "Neu anfangen", _restart)

	var version := Ui.label(self, Ui.SMALL, Ui.MUTED)
	version.text = "Version %s" % ProjectSettings.get_setting("application/config/version")
	version.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, int(Ui.MARGIN))
	version.grow_horizontal = GROW_DIRECTION_BEGIN
	version.grow_vertical = GROW_DIRECTION_BEGIN
	_build_languages()
	_tell()
	_settings = PauseMenu.new(game, true)
	add_child(_settings)
	_together = TogetherMenu.new(game)
	add_child(_together)
	_together.entered.connect(entered.emit)
	_together.visibility_changed.connect(func() -> void: _pages[0].visible = _page == 0 and not _together.is_open)
	for button in _languages:
		_frames[0].append(Ui.ring(button))
	_choose(0)
	if NetSession.notice:
		_together.open(NetSession.notice, NetSession.lost)
		NetSession.lost = false
		NetSession.notice = ""


## Unten links, jede Sprache in ihren eigenen Worten: So findet sie auch, wer die andere nicht liest.
func _build_languages() -> void:
	var row := Ui.row(self, 8)
	row.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, int(Ui.MARGIN))
	row.grow_vertical = GROW_DIRECTION_BEGIN
	for i in Words.LANGUAGES.size():
		var button := Button.new()
		button.text = PauseMenu.LANGUAGE_NAMES[i]
		button.focus_mode = FOCUS_NONE
		button.custom_minimum_size = Vector2(96, 34)
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.pressed.connect(func() -> void:
			Settings.change(&"sprache", i)
			Settings.save())
		button.mouse_entered.connect(func() -> void: _choose(_buttons[0].size() + i))
		row.add_child(button)
		_languages.append(button)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _lost:
		_tell()


func _tell() -> void:
	var now := [_game.progress.level, Ui.euro(_game.money)]
	if _stand:
		_stand.text = tr("Lagerstufe %d   ·   %s") % now
	_lost.text = tr("Dein Lager auf Stufe %d mit %s ist dann weg.") % now
	for i in _languages.size():
		Ui.dress_tab(_languages[i], i == Settings.value(&"sprache"))
		if i != Settings.value(&"sprache"):
			_darken(_languages[i])


func _input(event: InputEvent) -> void:
	if _settings.is_open or _together.is_open or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_accept"):
		_reach()[_at].pressed.emit()
	elif event.is_action_pressed("ui_cancel"):
		_turn(0)
	elif event.is_action_pressed("ui_up", true):
		_choose(_at - 1)
	elif event.is_action_pressed("ui_down", true):
		_choose(_at + 1)
	elif event.is_action_pressed("ui_left", true) and _at > _buttons[_page].size():
		_choose(_at - 1)
	elif event.is_action_pressed("ui_right", true) and _at >= _buttons[_page].size():
		_choose(_at + 1)
	else:
		return
	get_viewport().set_input_as_handled()


## Was Tastatur und Gamepad der Reihe nach erreichen: unter dem letzten Knopf kommen die Sprachen.
func _reach() -> Array[Button]:
	var result: Array[Button] = []
	result.assign(_buttons[_page])
	if _page == 0:
		result.append_array(_languages)
	return result


func _turn(page: int) -> void:
	_page = page
	_pages[0].visible = page == 0
	_card.visible = page == 1
	_choose(0)


func _choose(at: int) -> void:
	_at = clampi(at, 0, _reach().size() - 1)
	for i: int in _frames[_page].size():
		(_frames[_page][i] as Panel).visible = i == _at


func _open_settings() -> void:
	_settings.open()


func _restart() -> void:
	skip = true
	_game.start_over()


func _quit() -> void:
	get_tree().quit()


func _button(page: int, text: String, action: Callable, strong := false) -> void:
	var result := Button.new()
	result.text = text
	result.focus_mode = FOCUS_NONE
	result.custom_minimum_size = BUTTON
	result.size_flags_horizontal = SIZE_SHRINK_CENTER
	result.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	result.add_theme_font_size_override("font_size", Ui.TITLE)
	Ui.dress(result, strong)
	if not strong:
		# Das Foto dahinter ist unruhig, ohne dunkle Fläche verschwimmt die Schrift.
		_darken(result)
		for color in Ui.FONT_COLORS:
			result.add_theme_color_override(color, Ui.TEXT)
	result.pressed.connect(action)
	_pages[page].add_child(result)
	var at: int = _buttons[page].size()
	result.mouse_entered.connect(func() -> void: _choose(at))
	_buttons[page].append(result)
	_frames[page].append(Ui.ring(result))


## Dunkler Grund, damit der Knopf auch vor heller Halle zu lesen ist.
func _darken(button: Button) -> void:
	button.add_theme_stylebox_override("normal", Ui.box(Ui.GLASS, Ui.RADIUS_SMALL, 4, Ui.EDGE))
	button.add_theme_stylebox_override("hover", Ui.box(Ui.SOLID.lightened(0.12), Ui.RADIUS_SMALL, 4, Ui.EDGE))
	button.add_theme_stylebox_override("pressed", Ui.box(Ui.SOLID.lerp(Ui.ACCENT, 0.22), Ui.RADIUS_SMALL, 4, Ui.ACCENT))
