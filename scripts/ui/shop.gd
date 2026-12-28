class_name Shop
extends Control
## Der Laden für Ausbauten, über dem Spiel. U, Esc oder ein Klick daneben schließt ihn.
## Zuunterst der Umzug an einen neuen Standort.

signal opened
signal closed
## Ein Preisknopf wurde gedrückt; `done` = das Geld hat gereicht.
signal bought(done: bool)

## Gedrückt halten: erst eine Pause, dann immer schneller.
const HOLD_DELAY := 0.45
const HOLD_SLOW := 0.2
const HOLD_FAST := 0.07

var is_open := false
## Hinter dem Startbild einmal zeichnen, ohne ihn zu öffnen.
var warm := false:
	set(value):
		warm = value
		visible = is_open or warm

var _game: Game
var _window: PanelContainer
var _money: Label
## Was das Lager von allein einbringt: die Zahl, die jeder Kauf hier wachsen lässt.
var _rate: Label
var _level: Label
var _cards := {}
var _groups: HBoxContainer
var _move: MoveCard
var _confirm: MoveConfirm
var _hint_action: Label
var _milestones: MilestonePage
var _tabs: Array[Button] = []
## Wie man Karten wählt und kauft; auf der Seite der Meilensteine ausgeblendet, behält aber seinen Platz.
var _hint: Control
var _shown := []
var _chosen: StringName
## Verdienst pro Sekunde beim Öffnen: So springen die Zahlen nicht, während man vergleicht.
var _earning := 0.0
var _best := &""
## Welcher Ausbau gerade gehalten wird, wie lange bis zum nächsten Kauf, und wie viele es schon waren.
var _holding := &""
var _wait := 0.0
var _repeats := 0
var _by_key := false


func _init(game: Game) -> void:
	_game = game
	visible = false
	set_anchors_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.015, 0.03, 0.6)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.is_pressed():
			close())
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var style := Ui.glass(20)
	style.bg_color = Ui.SOLID
	style.shadow_size = 28
	_window = Ui.panel(middle, style)
	var rows := Ui.column(_window, 14)

	var head := Ui.row(rows, 12)
	var pages := Ui.row(head, 6)
	for page in ["Ausbauten", "Meilensteine"]:
		var tab := Button.new()
		tab.text = page
		tab.focus_mode = FOCUS_NONE
		tab.custom_minimum_size = Vector2(126, 38)
		tab.pressed.connect(_show_page.bind(page == "Meilensteine"))
		pages.add_child(tab)
		_tabs.append(tab)
	Ui.key(pages, "R")
	var facts := Ui.column(head, 0)
	facts.size_flags_vertical = SIZE_SHRINK_CENTER
	facts.custom_minimum_size.x = 92
	_rate = Ui.label(facts, Ui.BODY, Ui.MONEY, Ui.BOLD)
	_level = Ui.label(facts, Ui.SMALL, Ui.MUTED)
	Ui.spring(head)
	var hint := Ui.row(head, 6)
	_hint = hint
	hint.size_flags_vertical = SIZE_SHRINK_CENTER
	Ui.key(hint, "WASD")
	Ui.label(hint, Ui.SMALL, Ui.MUTED).text = "Wählen"
	Ui.key(hint, "E")
	_hint_action = Ui.label(hint, Ui.SMALL, Ui.MUTED)
	_hint_action.text = "Kaufen / halten"
	Ui.spring(head)
	var purse := Ui.row(Ui.panel(head, Ui.box(Ui.RAISED, 18, 7, Ui.EDGE)), 8)
	purse.add_child(Glyph.new(&"muenze", 24))
	_money = Ui.label(purse, Ui.TITLE, Ui.MONEY, Ui.BOLD)
	# Fester Platz: Sonst wächst das Fenster mit dem Betrag, und alle Knöpfe wandern.
	_money.custom_minimum_size.x = 104
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var leave := Button.new()
	leave.focus_mode = FOCUS_NONE
	leave.custom_minimum_size = Vector2(148, 38)
	leave.pressed.connect(close)
	head.add_child(leave)
	var keys := Ui.row(leave, 6)
	keys.set_anchors_and_offsets_preset(PRESET_CENTER)
	keys.grow_horizontal = GROW_DIRECTION_BOTH
	keys.grow_vertical = GROW_DIRECTION_BOTH
	Ui.key(keys, "U")
	Ui.key(keys, "Esc")
	Ui.label(keys, Ui.BODY).text = "Schließen"

	_groups = Ui.row(rows, 16)
	var columns := {}
	for id: StringName in Progress.UPGRADES:
		var group: String = Progress.UPGRADES[id].group
		if not columns.has(group):
			columns[group] = Ui.column(_groups)
			Ui.caption(columns[group], group, UpgradeCard.GROUP_COLORS.get(group, Ui.ACCENT))
		var card := UpgradeCard.new(id)
		card.wanted.connect(_click)
		card.held.connect(_hold.bind(false))
		card.released.connect(_let_go)
		card.hovered.connect(choose)
		columns[group].add_child(card)
		_cards[id] = card
		card.visible = not Progress.UPGRADES[id].has("after")
	_confirm = MoveConfirm.new()
	rows.add_child(_confirm)
	_confirm.cancelled.connect(_ask_move.bind(false))
	_confirm.confirmed.connect(_move_on)
	_move = MoveCard.new()
	rows.add_child(_move)
	_move.wanted.connect(_ask_move.bind(true))
	_milestones = MilestonePage.new()
	rows.add_child(_milestones)
	_show_page(false)


func cards() -> Array:
	return _cards.values()


func move_card() -> MoveCard:
	return _move


func confirm() -> MoveConfirm:
	return _confirm


func open() -> void:
	is_open = true
	opened.emit()
	visible = true
	_earning = _game.report.per_minute() / 60.0
	_shown = []
	_seat_followers()
	refresh()
	if _best != &"":
		choose(_best)
	elif _chosen == &"" or not _cards[_chosen].visible:
		choose(_cards.keys()[0])
	_window.pivot_offset = _window.size / 2
	var tween := _window.create_tween().set_parallel()
	tween.tween_property(_window, "scale", Vector2.ONE, 0.16).from(Vector2(0.96, 0.96)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_window, "modulate:a", 1.0, 0.12).from(0.0)


## Ist ein einmaliger Ausbau gekauft, liegt beim nächsten Öffnen sein Nachfolger auf demselben Platz.
func _seat_followers() -> void:
	for id: StringName in Progress.UPGRADES:
		var before: StringName = Progress.UPGRADES[id].get("after", &"")
		if before != &"":
			_cards[id].visible = _game.progress.count(before) > 0
			_cards[before].visible = not _cards[id].visible


## Esc: aus der Rückfrage zurück zu den Karten, sonst hinaus.
func cancel() -> void:
	if _confirm.visible:
		_ask_move(false)
	else:
		close()


func close() -> void:
	_show_page(false)
	_let_go()
	is_open = false
	visible = warm
	closed.emit()


## Schreibt nur neu, wenn sich Geld oder Fortschritt geändert haben.
func refresh() -> void:
	var progress := _game.progress
	if _milestones.visible or warm:
		_milestones.refresh(progress)
	var now := [_game.money, progress.level, progress.owned.hash(), progress.site, progress.stars, progress.stars_ahead()]
	if now == _shown:
		return
	_shown = now
	_money.text = Ui.euro(_game.money)
	_level.text = "Lagerstufe %d" % progress.level
	_rate.visible = progress.idle_income() > 0.0
	_rate.text = Ui.rate(progress.idle_income())
	for card: UpgradeCard in _cards.values():
		card.refresh(progress, _game.money)
	_weigh()
	_move.refresh(progress)


## Der lohnendste Kauf ist der, der sein Geld am schnellsten zurückbringt. Was schon bezahlbar ist, geht vor.
func _weigh() -> void:
	_best = &""
	var shortest := INF
	var affordable := false
	var worth := {}
	for card: UpgradeCard in _cards.values():
		worth[card] = _game.progress.payback(card.id, _earning)
		var state := card.state()
		if not card.visible or not is_finite(worth[card]) or not state in [UpgradeCard.State.OPEN, UpgradeCard.State.DEAR]:
			continue
		var open_now := state == UpgradeCard.State.OPEN
		if (open_now and not affordable) or (open_now == affordable and worth[card] < shortest):
			_best = card.id
			shortest = worth[card]
			affordable = open_now
	for card: UpgradeCard in worth:
		card.show_worth(worth[card], card.id == _best, _game.progress.partner(card.id, _earning))


## Die Rückfrage nimmt den Platz der Karten ein; das Fenster bleibt so groß, wie es ist.
func _ask_move(asking: bool) -> void:
	_milestones.visible = false
	_dress_tabs()
	if asking:
		_confirm.custom_minimum_size = _groups.size + Vector2(0, _move.size.y + 14)
		_confirm.show_move(_game.progress)
		# Das kürzere Wort behält den Platz des längeren, sonst wandert die Kopfzeile.
		_hint_action.custom_minimum_size.x = _hint_action.size.x
	_confirm.visible = asking
	_hint_action.text = "Bestätigen" if asking else "Kaufen / halten"
	_groups.visible = not asking
	_move.visible = not asking


## Auch diese Seite nimmt genau den Platz der Karten ein.
func _show_page(milestones: bool) -> void:
	if milestones and not _milestones.visible:
		if _groups.visible:
			_milestones.custom_minimum_size = _groups.size + Vector2(0, _move.size.y + 14)
		else:
			_milestones.custom_minimum_size = _confirm.custom_minimum_size
	_let_go()
	_ask_move(false)
	_milestones.visible = milestones
	_groups.visible = not milestones
	_move.visible = not milestones
	_dress_tabs()
	if milestones:
		_milestones.refresh(_game.progress)


func _dress_tabs() -> void:
	for i in _tabs.size():
		Ui.dress(_tabs[i], _milestones.visible == (i == 1))
		if _milestones.visible != (i == 1):
			for color in Ui.FONT_COLORS:
				_tabs[i].add_theme_color_override(color, Ui.TEXT)
	_hint.modulate.a = 0.0 if _milestones.visible else 1.0


func _move_on() -> void:
	if _game.progress.can_move():
		# Erst schließen: Nach dem Umzug hängt der Laden nicht mehr im Baum.
		close()
		_game.move_on()
	else:
		_ask_move(false)


func chosen() -> StringName:
	return _chosen


func choose(id: StringName) -> void:
	_chosen = id
	_move.chosen = false
	for card: UpgradeCard in _cards.values():
		card.chosen = card.id == id


## WASD oder Pfeile wählen eine Karte, E oder Enter kauft. Gibt zurück, ob die Taste gemeint war.
func take_key(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	if _confirm.visible:
		return _answer_by_key(event)
	if event.is_action_pressed("fork_up"):
		_show_page(not _milestones.visible)
		return true
	if _milestones.visible:
		return false
	var ways := {"move_left": Vector2.LEFT, "move_right": Vector2.RIGHT, "move_forward": Vector2.UP, "move_back": Vector2.DOWN,
			"ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT, "ui_up": Vector2.UP, "ui_down": Vector2.DOWN}
	for action: String in ways:
		if event.is_action_pressed(action, true):
			_step(ways[action])
			return true
	for action: String in ["interact", "ui_accept"]:
		if event.is_action_pressed(action):
			if _move.chosen:
				_move.press()
				return true
			_buy(_chosen)
			_hold(_chosen, true)
			return true
		if event.is_action_released(action) and _by_key:
			_let_go()
	return false


func _answer_by_key(event: InputEvent) -> bool:
	for action: String in ["move_left", "ui_left"]:
		if event.is_action_pressed(action):
			_confirm.choose(false)
			return true
	for action: String in ["move_right", "ui_right"]:
		if event.is_action_pressed(action):
			_confirm.choose(true)
			return true
	for action: String in ["interact", "ui_accept"]:
		if event.is_action_pressed(action):
			_confirm.press()
			return true
	return false


func _step(way: Vector2) -> void:
	if _move.chosen:
		# Von der Umzugskarte geht es nur zurück nach oben.
		if way == Vector2.UP:
			choose(_chosen)
		return
	var from: Vector2 = _cards[_chosen].get_global_rect().get_center()
	var best := INF
	var next := _chosen
	for card: UpgradeCard in _cards.values():
		if not card.visible:
			continue
		var off := card.get_global_rect().get_center() - from
		var along := off.dot(way)
		var far := along + 3.0 * absf(off.dot(way.orthogonal()))
		if along > 10.0 and far < best:
			best = far
			next = card.id
	if next != _chosen:
		_let_go()
		choose(next)
	elif way == Vector2.DOWN:
		_let_go()
		for card: UpgradeCard in _cards.values():
			card.chosen = false
		_move.chosen = true


func _hold(id: StringName, by_key: bool) -> void:
	choose(id)
	_holding = id
	_by_key = by_key
	_wait = HOLD_DELAY
	_repeats = 0


func _let_go() -> void:
	_holding = &""


## Losgelassen: Wer beim Halten schon gekauft hat, kauft nicht noch einmal.
func _click(id: StringName) -> void:
	if _repeats == 0:
		_buy(id)
	_repeats = 0


func _process(delta: float) -> void:
	if _holding == &"":
		return
	# Reicht das Geld nicht mehr oder ist alles ausgebaut, hört es still auf.
	if _cards[_holding].state() != UpgradeCard.State.OPEN:
		_let_go()
		return
	_wait -= delta
	if _wait <= 0.0:
		_repeats += 1
		_wait = maxf(HOLD_SLOW * pow(0.85, _repeats), HOLD_FAST)
		_buy(_holding)


func _buy(id: StringName) -> void:
	var before := _game.progress.idle_income()
	var done := _game.buy_upgrade(id)
	bought.emit(done)
	if done:
		(_cards[id] as UpgradeCard).celebrate(_game.progress.idle_income() - before)
		refresh()
