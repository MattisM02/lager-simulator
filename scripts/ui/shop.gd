class_name Shop
extends Control
## Der Laden für Ausbauten, über dem Spiel. U, Esc oder ein Klick daneben schließt ihn.
## Zuunterst der Umzug an einen neuen Standort.

signal opened
signal closed
## Ein Preisknopf wurde gedrückt; `done` = das Geld hat gereicht.
signal bought(done: bool)

var is_open := false
## Hinter dem Startbild einmal zeichnen, ohne ihn zu öffnen.
var warm := false:
	set(value):
		warm = value
		visible = is_open or warm

var _game: Game
var _window: PanelContainer
var _money: Label
var _level: Label
var _cards := {}
var _groups: HBoxContainer
var _move: MoveCard
var _confirm: MoveConfirm
var _shown := []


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
	var title := Ui.label(head, Ui.HEADLINE, Ui.TEXT, Ui.BOLD)
	title.text = "Ausbauten"
	_level = Ui.label(head, Ui.BODY, Ui.MUTED)
	_level.size_flags_vertical = SIZE_SHRINK_END
	Ui.spring(head)
	var purse := Ui.row(Ui.panel(head, Ui.box(Ui.RAISED, 18, 7, Ui.EDGE)), 8)
	purse.add_child(Glyph.new(&"muenze", 24))
	_money = Ui.label(purse, Ui.TITLE, Ui.MONEY, Ui.BOLD)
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
		card.wanted.connect(_buy)
		columns[group].add_child(card)
		_cards[id] = card
	_confirm = MoveConfirm.new()
	rows.add_child(_confirm)
	_confirm.cancelled.connect(_ask_move.bind(false))
	_confirm.confirmed.connect(_move_on)
	_move = MoveCard.new()
	rows.add_child(_move)
	_move.wanted.connect(_ask_move.bind(true))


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
	refresh()
	_window.pivot_offset = _window.size / 2
	var tween := _window.create_tween().set_parallel()
	tween.tween_property(_window, "scale", Vector2.ONE, 0.16).from(Vector2(0.96, 0.96)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_window, "modulate:a", 1.0, 0.12).from(0.0)


## Esc: aus der Rückfrage zurück zu den Karten, sonst hinaus.
func cancel() -> void:
	if _confirm.visible:
		_ask_move(false)
	else:
		close()


func close() -> void:
	_ask_move(false)
	is_open = false
	visible = warm
	closed.emit()


## Schreibt nur neu, wenn sich Geld oder Fortschritt geändert haben.
func refresh() -> void:
	var progress := _game.progress
	var now := [_game.money, progress.level, progress.owned.hash(), progress.site, progress.stars, progress.stars_ahead()]
	if now == _shown:
		return
	_shown = now
	_money.text = Ui.euro(_game.money)
	_level.text = "Lagerstufe %d" % progress.level
	for card: UpgradeCard in _cards.values():
		card.refresh(progress, _game.money)
	_move.refresh(progress)


## Die Rückfrage nimmt den Platz der Karten ein; das Fenster bleibt so groß, wie es ist.
func _ask_move(asking: bool) -> void:
	if asking:
		_confirm.custom_minimum_size = _groups.size + Vector2(0, _move.size.y + 14)
		_confirm.show_move(_game.progress)
	_confirm.visible = asking
	_groups.visible = not asking
	_move.visible = not asking


func _move_on() -> void:
	if _game.move_on():
		close()
	else:
		_ask_move(false)


func _buy(id: StringName) -> void:
	var done := _game.buy_upgrade(id)
	bought.emit(done)
	if done:
		(_cards[id] as UpgradeCard).celebrate()
		refresh()
