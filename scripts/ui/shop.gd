class_name Shop
extends Control
## Der Laden für Ausbauten, über dem Spiel. U, Esc oder ein Klick daneben schließt ihn.
## Die erste Seite ist der Baum (SkillPage), dort liegt auch der Umzug an einen neuen Standort.

signal opened
signal closed
## Ein Preisknopf wurde gedrückt; `done` = das Geld hat gereicht, `opens` = dadurch ist ein weiterer Ausbau frei.
signal bought(done: bool, opens: bool)
## Der Spieler hat einen Ausbau ausgewählt.
signal picked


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

## Breite des Schiebers und seine Luft.
const SLIDER := 8
const EDGE := 20
## So weit schiebt eine Taste die langen Seiten.
const STEP := 102
## Breiter wird das Fenster auch auf sehr breiten Bildern nicht.
const WIDEST := 1500.0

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
var _skills: SkillPage
## Kopf und Rand bleiben stehen; was darunter nicht ins Bild passt, lässt sich schieben.
var _scroll: ScrollContainer
var _glide: Glide
var _content: VBoxContainer
var _confirm: MoveConfirm
var _hint_action: Label
var _milestones: MilestonePage
var _bonuses: BonusPage
var _collection: CollectionPage
## 0 = Ausbauten, 1 = Meilensteine, 2 = Boni.
var _page := 0
var _tabs: Array[Button] = []
const HALL := 4
const STAFF := 5
const WAYS := {"ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT, "ui_up": Vector2.UP, "ui_down": Vector2.DOWN}
var _hall: HallPage
## Bei großer Schrift reicht das Zeichen der Taste, sonst passt die Kopfzeile nicht.
var _close_word: Label
var _pages_key: Control
var _staff: StaffPage
## Wie man Karten wählt und kauft; auf der Seite der Meilensteine ausgeblendet, behält aber seinen Platz.
var _hint: Control
## Der Umzug ist erst ein Thema, wenn er in Reichweite kommt.
const MOVE_FROM := 10
var _shown := []
## Verdienst pro Sekunde beim Öffnen: So springen die Zahlen nicht, während man vergleicht.
var _earning := 0.0
var _best := &""
## Welcher Ausbau gerade gehalten wird, wie lange bis zum nächsten Kauf, und wie viele es schon waren.
var _holding := &""
var _wait := 0.0
var _repeats := 0
var _by_key := false
## Der Trigger am Gamepad zählt einmal je Zug.
var _pulled := 0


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
	_window = Ui.panel(middle, style)
	var rows := Ui.column(_window, 14)

	var head := Ui.row(rows, 12)
	var pages := Ui.row(head, 6)
	for page in ["Ausbauten", "Meilensteine", "Boni", "Sammlung", "Halle", "Personal"]:
		var tab := Button.new()
		tab.text = page
		tab.focus_mode = FOCUS_NONE
		# So breit wie ihr Wort, sonst drückt die Kopfzeile das Fenster auseinander.
		tab.custom_minimum_size = Vector2([88, 104, 70, 88, 70, 88][_tabs.size()], 38)
		tab.set_meta(&"wide", tab.custom_minimum_size.x)
		tab.pressed.connect(_show_page.bind(_tabs.size()))
		pages.add_child(tab)
		_tabs.append(tab)
	# Halle und Personal gehören zum Ausbau und stehen gleich daneben.
	pages.move_child(_tabs[HALL], 1)
	pages.move_child(_tabs[STAFF], 2)
	_pages_key = Ui.key(pages, "seiten")
	Ui.spring(head)
	var hint := Ui.row(head, 6)
	_hint = hint
	hint.size_flags_vertical = SIZE_SHRINK_CENTER
	Ui.key(hint, "Enter")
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
	_close_word = Ui.label(keys, Ui.BODY)
	_close_word.text = "Schließen"

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var frame := MarginContainer.new()
	rows.add_child(frame)
	frame.add_child(_scroll)
	_glide = Glide.new(_scroll, STEP, false)
	frame.add_child(More.new(_scroll))
	_content = Ui.column(_scroll, 14)
	_content.minimum_size_changed.connect(_fit)
	resized.connect(_fit)
	_build_skills()
	_confirm = MoveConfirm.new()
	_content.add_child(_confirm)
	_confirm.cancelled.connect(_ask_move.bind(false))
	_confirm.confirmed.connect(_move_on)
	_milestones = MilestonePage.new()
	_content.add_child(_milestones)
	_collection = CollectionPage.new()
	_content.add_child(_collection)
	_bonuses = BonusPage.new()
	_content.add_child(_bonuses)
	_hall = HallPage.new()
	_hall.wanted.connect(_buy)
	_hall.picked.connect(func() -> void: picked.emit())
	_content.add_child(_hall)
	_staff = StaffPage.new()
	_staff.wanted.connect(_change_staff)
	_staff.gear_wanted.connect(func(kind: StringName) -> void:
		bought.emit(FlowChain.part(_game, "staff").buy_gear(kind), false)
		_refresh_hall())
	_staff.price_to = func(index: int, to: StringName) -> int: return FlowChain.part(_game, "staff").price_to(index, to)
	_staff.moved.connect(func(index: int, to: StringName) -> void:
		bought.emit(FlowChain.part(_game, "staff").assign(index, to), false)
		_refresh_hall())
	_staff.dismissed.connect(func(index: int) -> void:
		bought.emit(FlowChain.part(_game, "staff").dismiss_person(index), false)
		_refresh_hall())
	_content.add_child(_staff)
	_show_page(0)


## Die Ausbauten für die Ameise stehen erst im Baum, wenn eine da ist.
func _build_skills() -> void:
	var progress := _game.progress
	var nodes: Dictionary[StringName, Dictionary] = {}
	var areas := {}
	for id: StringName in Progress.UPGRADES:
		if not progress.lacks_jack(id):
			nodes[id] = Progress.UPGRADES[id]
	for area: StringName in Balance.AREAS:
		if nodes.values().any(func(data: Dictionary) -> bool: return data.area == area):
			areas[area] = Balance.AREAS[area]
	var before := _skills
	_skills = SkillPage.new(areas, nodes)
	_skills.wanted.connect(_click)
	_skills.held.connect(_hold.bind(false))
	_skills.released.connect(_let_go)
	_skills.picked.connect(func() -> void:
		_let_go()
		picked.emit())
	_skills.move.wanted.connect(_ask_move.bind(true))
	_content.add_child(_skills)
	_content.move_child(_skills, 0)
	if before:
		_skills.visible = before.visible
		before.free()


func skills() -> SkillPage:
	return _skills


func move_card() -> MoveCard:
	return _skills.move


func confirm() -> MoveConfirm:
	return _confirm


func open() -> void:
	is_open = true
	opened.emit()
	visible = true
	_earning = _game.report.per_minute() / 60.0
	_shown = []
	if _skills.tree.nodes.has(&"ameise_tempo") == _game.progress.lacks_jack(&"ameise_tempo"):
		_build_skills()
	_show_hint()
	_skills.clear()
	refresh()
	choose(_best if _best != &"" else chosen() if chosen() != &"" else Progress.UPGRADES.keys()[0])
	_glide.jump(0)
	_fit()
	_skills.tree.overview(true)
	# Bei großer Schrift passen in die Übersicht keine Namen: Dann beginnt es gleich beim Bereich.
	if _narrow() and not _skills.tree.names_fit():
		_skills.tree.show_area(Progress.UPGRADES[chosen()].area, true)
	_window.pivot_offset = _window.size / 2
	var tween := _window.create_tween().set_parallel()
	tween.tween_property(_window, "scale", Vector2.ONE, 0.16).from(Vector2(0.96, 0.96)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_window, "modulate:a", 1.0, 0.12).from(0.0)


## Bei großer Schrift: Die Kopfzeile lässt weg, was auch das Spiel zeigt.
func _narrow() -> bool:
	return size.x < 1180.0


## Alle Seiten sind gleich groß und füllen das Bild; geschoben wird nur, was trotzdem nicht hineinpasst.
func _fit() -> void:
	if size.x < 1.0:
		return
	_rate.visible = _rate.visible and not _narrow()
	_close_word.visible = not _narrow()
	_pages_key.visible = not _narrow()
	for tab in _tabs:
		tab.add_theme_font_size_override("font_size", Ui.SMALL if _narrow() else Ui.BODY)
		tab.custom_minimum_size.x = 0.0 if _narrow() else float(tab.get_meta(&"wide"))
	_milestones.grow(not _narrow())
	var room := _room()
	var page := _pages()[_page]
	var fits := _confirm.visible or page.get_minimum_size().y <= room.y
	var bar := _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	for each: Control in _pages() + [_confirm]:
		each.custom_minimum_size = room - Vector2(0.0 if fits else bar + SLIDER, 0)
	_scroll.custom_minimum_size = room
	# Eine Karte darf über den Rand hinaus federn; abgeschnitten wird nur, wo es sein muss.
	_scroll.clip_contents = not fits


## Platz unter der Kopfzeile, für jede Seite derselbe.
func _room() -> Vector2:
	return Vector2(minf(size.x - 2 * Ui.MARGIN, WIDEST) - 2 * EDGE, maxf(size.y - 2 * Ui.MARGIN - _frame(), 0.0))


## Esc: aus der Rückfrage zurück zum Baum, dann die Suche leeren, dann hinaus.
func cancel() -> void:
	if _confirm.visible:
		_ask_move(false)
	elif _page == 0 and _skills.is_searching():
		_skills.clear()
	else:
		close()


## Unterkante der Reiter.
func tabs_end() -> float:
	return _tabs[0].get_global_rect().end.y


func close() -> void:
	_show_page(0)
	_let_go()
	is_open = false
	visible = warm
	closed.emit()


## Schreibt nur neu, wenn sich Geld oder Fortschritt geändert haben.
func refresh() -> void:
	var progress := _game.progress
	_refresh_hall()
	if _milestones.visible or warm:
		_milestones.refresh(progress)
	if _bonuses.visible or warm:
		_bonuses.refresh(progress)
	var now := [Words.is_english(), _game.money, progress.level, progress.due_levels(), progress.news.hash(), progress.owned.hash(), progress.site, progress.stars, progress.stars_ahead(), progress.idle_income()]
	if now == _shown:
		return
	_shown = now
	_money.text = Ui.euro(_game.money)
	_rate.visible = progress.idle_income() > 0.0 and not _narrow()
	_rate.text = Ui.rate(progress.idle_income())
	_best = progress.best_buy(_game.money, _earning)
	_skills.refresh(progress, _game.money, _best, _earning, _knows_move())


func _knows_move() -> bool:
	return _game.progress.reached_level() >= MOVE_FROM or _game.progress.site > 0


## Die Rückfrage nimmt den Platz der Karten ein; das Fenster bleibt so groß, wie es ist.
func _ask_move(asking: bool) -> void:
	_page = 0
	_milestones.visible = false
	_bonuses.visible = false
	_collection.visible = false
	_dress_tabs()
	if asking:
		_confirm.show_move(_game.progress)
		# Das kürzere Wort behält den Platz des längeren, sonst wandert die Kopfzeile.
		_hint_action.custom_minimum_size.x = _hint_action.size.x
	_confirm.visible = asking
	_show_hint()
	_hint_action.text = "Bestätigen" if asking else "Kaufen / halten"
	_skills.visible = not asking
	_fit()


## Öffnet gleich bei den Meilensteinen, für die Andenken im Büro.
func show_milestones() -> void:
	_show_page(1)


func _show_page(page: int) -> void:
	_let_go()
	_ask_move(false)
	_page = page
	_glide.jump(0)
	_milestones.visible = page == 1
	_bonuses.visible = page == 2
	_collection.visible = page == 3
	_skills.visible = page == 0
	_hall.visible = page == HALL
	_staff.visible = page == STAFF
	_dress_tabs()
	_refresh_hall()
	if page == 1:
		_milestones.refresh(_game.progress)
	elif page == 2:
		_bonuses.refresh(_game.progress)
	elif page == 3:
		_collection.refresh(_game.progress)
	_fit()


func _refresh_hall() -> void:
	var areas := HallPage.states_of(_game.progress)
	if _hall.visible:
		_hall.refresh(areas, _game.money)
	if _staff.visible:
		var staff := FlowChain.part(_game, "staff")
		_staff.refresh(StaffPage.posts_of(_game), staff.wages() if staff else _game.progress.wages(), _game.money, staff.people() if staff else ([] as Array[Dictionary]))


func _change_staff(id: StringName, way: int) -> void:
	var staff := FlowChain.part(_game, "staff")
	if staff:
		bought.emit(staff.hire(id) if way > 0 else staff.dismiss(id), false)
	elif way > 0:
		_buy(id)
	_refresh_hall()


## Öffnet gleich die Seite, die eine stehende Station wieder in Gang bringt, siehe FlowChain.
func show_remedy(remedy: StringName) -> bool:
	var parts := String(remedy).split(":")
	var page := HALL if parts[0] == "bereich" else STAFF
	if parts.size() < 2:
		return false
	_show_page(page)
	if page == HALL:
		_hall.choose(parts[1])
	else:
		_staff.choose_role(parts[1])
	_refresh_hall()
	return true


func _pages() -> Array[Control]:
	return [_skills, _milestones, _bonuses, _collection, _hall, _staff]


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
	if _game.progress.can_move():
		# Erst schließen: Nach dem Umzug hängt der Laden nicht mehr im Baum.
		close()
		_game.move_on()
	else:
		_ask_move(false)


func chosen() -> StringName:
	return _skills.tree.picked


func choose(id: StringName) -> void:
	_skills.tree.choose(id)


## Tippen sucht, Pfeile oder Steuerkreuz springen von Ausbau zu Ausbau, Enter oder A kauft. Gibt zurück, ob die Taste gemeint war.
func take_key(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		return _pull(event)
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	if _confirm.visible:
		return _answer_by_key(event)
	var turn := 0
	if event is InputEventKey:
		if event.pressed and event.keycode == KEY_TAB:
			turn = -1 if event.shift_pressed else 1
	elif event.is_action_pressed("fork_up") or event.is_action_pressed("fork_down"):
		turn = 1 if event.is_action_pressed("fork_up") else -1
	if turn:
		var order := [0, HALL, STAFF, 1, 2, 3]
		_show_page(order[posmod(order.find(_page) + turn, order.size())])
		return true
	if _page in [HALL, STAFF]:
		for action: String in WAYS:
			if event.is_action_pressed(action, true):
				if _page == HALL:
					_hall.step(WAYS[action])
				else:
					_staff.step(WAYS[action])
					_refresh_hall()
				return true
		if _page == HALL and (event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")):
			_hall.buy()
			return true
		if _page == STAFF and (event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")):
			_staff.press()
			_refresh_hall()
			return true
		return false
	if _page > 0:
		for action: String in ["move_forward", "ui_up", "move_back", "ui_down"]:
			if _scroll.clip_contents and event.is_action_pressed(action, true):
				_glide.move(-1 if action in ["move_forward", "ui_up"] else 1)
				return true
		return false
	for action: String in WAYS:
		if event.is_action_pressed(action, true):
			_step(WAYS[action])
			return true
	# Leertaste und E gehören hier der Suche.
	if event is InputEventKey and not event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		return _skills.type(event)
	for action: String in ["ui_accept", "interact"]:
		if event.is_action_pressed(action):
			_confirm_choice()
			return true
		if event.is_action_released(action) and _by_key:
			_let_go()
	return false


func _confirm_choice() -> void:
	if move_card().chosen:
		move_card().press()
	elif _skills.is_searching():
		# Erst den Treffer wählen, dann kaufen: So kostet ein Tippfehler nichts.
		if _skills.tree.finds():
			_skills.settle()
			picked.emit()
	else:
		_buy(chosen())
		_hold(chosen(), true)


## LT und RT blättern durch die Bereiche.
func _pull(event: InputEventJoypadMotion) -> bool:
	if _page > 0 or _confirm.visible or not event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		return false
	var way := 1 if event.axis == JOY_AXIS_TRIGGER_RIGHT else -1
	if event.axis_value > 0.5 and _pulled != way:
		_pulled = way
		_let_go()
		_skills.turn_area(way)
	elif event.axis_value < 0.3 and _pulled == way:
		_pulled = 0
	return true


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
	_let_go()
	if move_card().chosen:
		# Vom Umzug geht es nur zurück in den Baum.
		if way == Vector2.UP:
			_skills.choose_move(false)
			picked.emit()
	elif _skills.tree.step(way):
		picked.emit()
	elif way == Vector2.DOWN and _knows_move():
		_skills.choose_move(true)
		picked.emit()


func _hold(id: StringName, by_key: bool) -> void:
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
	if _skills.tree.state_of(_holding) != SkillTree.Knot.State.OPEN:
		_let_go()
		return
	_wait -= delta
	if _wait <= 0.0:
		_repeats += 1
		_wait = maxf(HOLD_SLOW * pow(0.85, _repeats), HOLD_FAST)
		_buy(_holding)


func _buy(id: StringName) -> void:
	var before := _game.progress.idle_income()
	var locked := _locked()
	var done := _game.buy_upgrade(id)
	var freed: Array[StringName] = []
	if done:
		var still := _locked()
		freed.assign(locked.filter(func(other: StringName) -> bool: return not other in still))
		refresh()
		if _skills.visible:
			_skills.tree.celebrate(id, _game.progress.idle_income() - before, freed)
	bought.emit(done, not freed.is_empty())


func _locked() -> Array:
	return Progress.UPGRADES.keys().filter(func(id: StringName) -> bool: return not _game.progress.is_unlocked(id))
