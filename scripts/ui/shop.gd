class_name Shop
extends Control
## Der Laden für Ausbauten, über dem Spiel. U, Esc oder ein Klick daneben schließt ihn.
## Zuunterst der Umzug an einen neuen Standort.

signal opened
signal closed
## Ein Preisknopf wurde gedrückt; `done` = das Geld hat gereicht.
signal bought(done: bool)


## Steht unten noch mehr, läuft der Rand weich aus und ein Pfeil zeigt hinunter.
class More extends Control:
	const HIGH := 44.0
	var _scroll: ScrollContainer
	var _fade := GradientTexture2D.new()

	func _init(scroll: ScrollContainer) -> void:
		_scroll = scroll
		mouse_filter = MOUSE_FILTER_IGNORE
		var colors := Gradient.new()
		colors.colors = [Color(Ui.SOLID, 0.0), Color(Ui.SOLID, 1.0)]
		colors.offsets = [0.0, 0.8]
		_fade.gradient = colors
		_fade.fill_to = Vector2(0, 1)

	func _process(_delta: float) -> void:
		modulate.a = 1.0 if left() > 1.0 else 0.0

	## Wie viel unter dem Rand noch liegt.
	func left() -> float:
		return (_scroll.get_child(0) as Control).size.y - _scroll.size.y - _scroll.scroll_vertical if _scroll.clip_contents else 0.0

	func _draw() -> void:
		var wide := size.x - SLIDER
		draw_texture_rect(_fade, Rect2(0, size.y - HIGH, wide, HIGH), false)
		var tip := Vector2(roundf(wide / 2), size.y - 7)
		draw_polyline([tip + Vector2(-9, -8), tip, tip + Vector2(9, -8)], Ui.TEXT, 2.5, true)


## Gedrückt halten: erst eine Pause, dann immer schneller.
const HOLD_DELAY := 0.45
const HOLD_SLOW := 0.2
const HOLD_FAST := 0.07

## Zwischen den Spalten und zum Rand des Fensters.
const GAP := 16
## Breite des Schiebers und seine Luft.
const SLIDER := 8
const EDGE := 20
const NARROWEST := 300.0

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
var _cards := {}
var _groups: HBoxContainer
## Kopf und Rand bleiben stehen; was darunter nicht ins Bild passt, lässt sich schieben.
var _scroll: ScrollContainer
var _beside: MarginContainer
var _content: VBoxContainer
## Hält den Platz des ganzen Fensters frei: So bleibt der Kopf stehen, auch wenn erst wenige Karten da sind.
var _place: VBoxContainer
var _move: MoveCard
var _confirm: MoveConfirm
var _hint_action: Label
var _milestones: MilestonePage
var _bonuses: BonusPage
var _collection: CollectionPage
## 0 = Ausbauten, 1 = Meilensteine, 2 = Boni.
var _page := 0
var _tabs: Array[Button] = []
## Wie man Karten wählt und kauft; auf der Seite der Meilensteine ausgeblendet, behält aber seinen Platz.
var _hint: Control
## Der Umzug ist erst ein Thema, wenn er in Reichweite kommt.
const MOVE_FROM := 10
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
## Stand beim Öffnen: Kommt der Umzug währenddessen dazu, rückt trotzdem nichts.
var _with_move := false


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
	var style := Ui.glass(EDGE)
	style.bg_color = Ui.SOLID
	style.shadow_size = 28
	_place = Ui.column(middle)
	_window = Ui.panel(_place, style)
	var rows := Ui.column(_window, 14)

	var head := Ui.row(rows, 12)
	var pages := Ui.row(head, 6)
	for page in ["Ausbauten", "Meilensteine", "Boni", "Sammlung"]:
		var tab := Button.new()
		tab.text = page
		tab.focus_mode = FOCUS_NONE
		# So breit wie ihr Wort, sonst drückt die Kopfzeile das Fenster auseinander.
		tab.custom_minimum_size = Vector2([88, 104, 70, 88][_tabs.size()], 38)
		tab.pressed.connect(_show_page.bind(_tabs.size()))
		pages.add_child(tab)
		_tabs.append(tab)
	Ui.key(pages, "R")
	Ui.spring(head)
	var hint := Ui.row(head, 6)
	_hint = hint
	hint.size_flags_vertical = SIZE_SHRINK_CENTER
	Ui.key(hint, "E")
	_hint_action = Ui.label(hint, Ui.SMALL, Ui.MUTED)
	_hint_action.text = "Kaufen / halten"
	Ui.spring(head)
	_rate = Ui.label(head, Ui.SMALL, Ui.MUTED)
	_rate.size_flags_vertical = SIZE_SHRINK_CENTER
	_rate.custom_minimum_size.x = 92
	_rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var purse := Ui.row(Ui.panel(head, Ui.box(Ui.RAISED, 18, 7, Ui.EDGE)), 8)
	purse.add_child(Glyph.new(&"muenze", 24))
	_money = Ui.label(purse, Ui.TITLE, Ui.MONEY, Ui.BOLD)
	# Fester Platz: Sonst wächst das Fenster mit dem Betrag, und alle Knöpfe wandern.
	_money.custom_minimum_size.x = 104
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var leave := Button.new()
	leave.focus_mode = FOCUS_NONE
	leave.custom_minimum_size = Vector2(124, 38)
	leave.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	leave.pressed.connect(close)
	head.add_child(leave)
	var keys := Ui.row(leave, 6)
	keys.set_anchors_and_offsets_preset(PRESET_CENTER)
	keys.grow_horizontal = GROW_DIRECTION_BOTH
	keys.grow_vertical = GROW_DIRECTION_BOTH
	Ui.key(keys, "Esc")
	Ui.label(keys, Ui.BODY).text = "Schließen"

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var frame := MarginContainer.new()
	rows.add_child(frame)
	frame.add_child(_scroll)
	frame.add_child(More.new(_scroll))
	_beside = MarginContainer.new()
	_beside.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_beside)
	_content = Ui.column(_beside, 14)
	_content.minimum_size_changed.connect(_fit)
	resized.connect(_fit)
	_groups = Ui.row(_content, GAP)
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
	_confirm = MoveConfirm.new()
	_content.add_child(_confirm)
	_confirm.cancelled.connect(_ask_move.bind(false))
	_confirm.confirmed.connect(_move_on)
	_move = MoveCard.new()
	_content.add_child(_move)
	_move.wanted.connect(_ask_move.bind(true))
	_milestones = MilestonePage.new()
	_content.add_child(_milestones)
	_collection = CollectionPage.new()
	_content.add_child(_collection)
	_bonuses = BonusPage.new()
	_content.add_child(_bonuses)
	_show_page(0)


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
	_seat()
	_show_hint()
	_move.visible = _knows_move()
	_with_move = _move.visible
	refresh()
	# Was andere vorschlagen, sieht der Host zuerst.
	var asked: Array = NetSession.current.together.wants.keys() if NetSession.current and not NetSession.is_guest() else []
	if asked:
		choose(asked[0])
	elif _best != &"":
		choose(_best)
	elif _chosen == &"" or not _cards[_chosen].visible:
		choose(_cards.keys()[0])
	_scroll.scroll_vertical = 0
	_fit()
	_window.pivot_offset = _window.size / 2
	var tween := _window.create_tween().set_parallel()
	tween.tween_property(_window, "scale", Vector2.ONE, 0.16).from(Vector2(0.96, 0.96)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_window, "modulate:a", 1.0, 0.12).from(0.0)


## Bei großer Schrift: Die Kopfzeile lässt weg, was auch das Spiel zeigt.
func _narrow() -> bool:
	return size.x < 1180.0


## Teilt den Platz im Bild auf: schmalere Karten, wenn es eng ist, und darunter so viel, wie hineinpasst.
func _fit() -> void:
	if size.x < 1.0:
		return
	# Bei großer Schrift läuft rechts ein Schieber mit, mit etwas Luft zu den Karten.
	var beside := SLIDER if _narrow() else 0
	_beside.add_theme_constant_override("margin_right", 0 if _page > 0 and _fits_whole(_pages()[_page - 1]) else beside)
	var wide := clampf(floorf((size.x - 2 * Ui.MARGIN - 2 * EDGE - 2 * GAP - 2 * beside) / 3.0), NARROWEST, UpgradeCard.SIZE.x)
	for card: UpgradeCard in _cards.values():
		card.custom_minimum_size.x = wide
	_rate.visible = _rate.visible and not _narrow()
	if _page > 0:
		_seat_pages()
	var frame := _frame()
	var room := _height()
	var need := _content.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = minf(need, room)
	# Eine gekaufte Karte federt über den Rand hinaus; abgeschnitten wird nur, wo es sein muss.
	_scroll.clip_contents = need > room + 0.5
	_place.custom_minimum_size.y = frame + minf(_room().y, room)


## Je Spalte liegt da, was freigeschaltet ist, und darunter die nächste gesperrte Karte. Der Rest kommt mit der Lagerstufe
## unten dazu, ohne dass sich etwas verschiebt. Ist ein einmaliger Ausbau gekauft, liegt beim nächsten Öffnen sein
## Nachfolger auf demselben Platz.
func _seat() -> void:
	_followed.clear()
	for id: StringName in Progress.UPGRADES:
		var before: StringName = Progress.UPGRADES[id].get("after", &"")
		if before != &"" and _game.progress.is_maxed(before):
			_followed[before] = id
	_reveal()


## Der gekaufte einmalige Ausbau und wer jetzt auf seinem Platz liegt.
var _followed: Dictionary[StringName, StringName] = {}


func _reveal() -> void:
	var teased := {}
	for id: StringName in Progress.UPGRADES:
		var data: Dictionary = Progress.UPGRADES[id]
		var seated: bool = id in _followed.values() if data.has("after") else not _followed.has(id)
		var open := _game.progress.is_unlocked(id)
		_cards[id].visible = seated and (open or not teased.has(data.group))
		if seated and not open:
			teased[data.group] = true


## Platz für alle Karten: So groß sind auch die anderen Seiten und die Rückfrage zum Umzug.
func _room() -> Vector2:
	var rows := {}
	for id: StringName in Progress.UPGRADES:
		if not Progress.UPGRADES[id].has("after"):
			var group: String = Progress.UPGRADES[id].group
			rows[group] = rows.get(group, 0) + 1
	var most: int = rows.values().max()
	var caption: float = _groups.get_child(0).get_child(0).get_combined_minimum_size().y
	# Die Umzugskarte braucht bei langen Worten mehr als die drei Spalten.
	var wide := maxf(_groups.get_combined_minimum_size().x, _move.get_combined_minimum_size().x if _with_move else 0.0)
	return Vector2(wide, caption + most * (UpgradeCard.SIZE.y + Ui.GAP)) \
			+ Vector2(0, _move.get_combined_minimum_size().y + 14 if _with_move else 0.0)


## Esc: aus der Rückfrage zurück zu den Karten, sonst hinaus.
func cancel() -> void:
	if _confirm.visible:
		_ask_move(false)
	else:
		close()


func close() -> void:
	_show_page(0)
	_let_go()
	is_open = false
	visible = warm
	closed.emit()


## Schreibt nur neu, wenn sich Geld oder Fortschritt geändert haben.
func refresh() -> void:
	var progress := _game.progress
	if _milestones.visible or warm:
		_milestones.refresh(progress)
	if _bonuses.visible or warm:
		_bonuses.refresh(progress)
	var now := [Words.is_english(), _game.money, progress.level, progress.owned.hash(), progress.site, progress.stars, progress.stars_ahead(),
			NetSession.current.together.wants.hash() if NetSession.current else 0]
	if now == _shown:
		return
	_shown = now
	_money.text = Ui.euro(_game.money)
	_rate.visible = progress.idle_income() > 0.0 and not _narrow()
	_rate.text = Ui.rate(progress.idle_income())
	_reveal()
	for card: UpgradeCard in _cards.values():
		card.refresh(progress, _game.money)
		card.askers.show_peers(NetSession.current.together.wants.get(card.id, []) if NetSession.current else [])
	_weigh()
	_move.refresh(progress)


func _knows_move() -> bool:
	return _game.progress.level >= MOVE_FROM or _game.progress.site > 0


func _weigh() -> void:
	_best = _game.progress.best_buy(_game.money, _earning)
	for card: UpgradeCard in _cards.values():
		card.show_worth(_game.progress.payback(card.id, _earning), card.id == _best, _game.progress.partner(card.id, _earning))


## Die Rückfrage nimmt den Platz der Karten ein; das Fenster bleibt so groß, wie es ist.
func _ask_move(asking: bool) -> void:
	_page = 0
	_milestones.visible = false
	_bonuses.visible = false
	_dress_tabs()
	if asking:
		_confirm.custom_minimum_size = _room()
		_confirm.show_move(_game.progress)
		# Das kürzere Wort behält den Platz des längeren, sonst wandert die Kopfzeile.
		_hint_action.custom_minimum_size.x = _hint_action.size.x
	_confirm.visible = asking
	_show_hint()
	_hint_action.text = "Bestätigen" if asking else "Kaufen / halten"
	_groups.visible = not asking
	_move.visible = not asking and _knows_move()


## Auch diese Seite nimmt genau den Platz der Karten ein.
## Öffnet gleich bei den Meilensteinen, für die Andenken im Büro.
func show_milestones() -> void:
	_show_page(1)


func _show_page(page: int) -> void:
	if page > 0 and _page == 0:
		_seat_pages()
	_let_go()
	_ask_move(false)
	_page = page
	_scroll.scroll_vertical = 0
	_milestones.visible = page == 1
	_bonuses.visible = page == 2
	_collection.visible = page == 3
	_groups.visible = page == 0
	_move.visible = page == 0 and _knows_move()
	_dress_tabs()
	if page == 1:
		_milestones.refresh(_game.progress)
	elif page == 2:
		_bonuses.refresh(_game.progress)
	elif page == 3:
		_collection.refresh(_game.progress)


func _pages() -> Array[Control]:
	return [_milestones, _bonuses, _collection]


## Im engen Bild rücken ihre Karten zusammen, statt unten angeschnitten zu sein.
func _seat_pages() -> void:
	var room := _room()
	room.y = minf(room.y, _height())
	# Gleich breit wie die Ausbauten, sonst rückt beim Umblättern die Kopfzeile. Ohne Schieber gehört dessen Platz den Karten.
	var cards := _groups.get_combined_minimum_size().y + (_move.get_combined_minimum_size().y + 14 if _knows_move() else 0.0)
	var bar := _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	for page: Control in _pages():
		var spare := 0.0
		if _narrow() and _fits_whole(page):
			spare = SLIDER + (bar if cards > _height() else 0.0)
		page.custom_minimum_size = room + Vector2(spare, 0)


func _fits_whole(page: Control) -> bool:
	return page.get_minimum_size().y <= _height()


## So hoch darf der Inhalt unter der Kopfzeile höchstens sein.
func _height() -> float:
	return maxf(size.y - 2 * Ui.MARGIN - _frame(), 0.0)


## Höhe von Rand und Kopfzeile.
func _frame() -> float:
	return _window.get_combined_minimum_size().y - _scroll.custom_minimum_size.y


func _dress_tabs() -> void:
	for i in _tabs.size():
		Ui.dress_tab(_tabs[i], _page == i)
	_show_hint()


## Mit der Maus erklärt sich der Laden selbst. Die Tasten stehen nur da, wo man sie braucht.
func _show_hint() -> void:
	_hint.modulate.a = 1.0 if (_confirm.visible or Pad.active) and _page == 0 else 0.0


func _move_on() -> void:
	if NetSession.refuses():
		return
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
		_show_page((_page + 1) % _tabs.size())
		return true
	if event.is_action_pressed("fork_down"):
		_show_page(posmod(_page - 1, _tabs.size()))
		return true
	if _page > 0:
		for action: String in ["move_forward", "ui_up", "move_back", "ui_down"]:
			if _scroll.clip_contents and event.is_action_pressed(action, true):
				_scroll.scroll_vertical += int(UpgradeCard.SIZE.y) * (-1 if action in ["move_forward", "ui_up"] else 1)
				return true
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
			_scroll.ensure_control_visible(_cards[_chosen])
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
		_scroll.ensure_control_visible(_cards[next])
	elif way == Vector2.DOWN:
		_let_go()
		for card: UpgradeCard in _cards.values():
			card.chosen = false
		_move.chosen = true
		_scroll.ensure_control_visible(_move)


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
	if NetSession.is_guest():
		# Ein Vorschlag oder ein Kauf beim Host; gehaltene Tasten zählen einmal.
		_let_go()
		return
	bought.emit(done)
	if done:
		(_cards[id] as UpgradeCard).celebrate(_game.progress.idle_income() - before)
		refresh()
