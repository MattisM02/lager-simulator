class_name Hud
extends CanvasLayer
## Anzeige über dem Spiel. Setzt die Teile zusammen und sagt ihnen, wann sie sich auffrischen:
## jedes Bild nur, was sich jedes Bild ändert; alles andere zehnmal in der Sekunde.

const SLOW := 0.1
const COINS := 7

var _root: Control
var _sounds := Sounds.new()
var _waypoint: Waypoint
var _status: StatusColumn
var _orders: OrderCards
var _day: DayView
var _meeting: MeetingView
var _draw: DrawView
var _wardrobe: WardrobeView
var _notices: Notices
var _save_warning: SaveWarning
## Was die Pause aus dem Bild genommen hat.
var _put_away: Array[CanvasItem] = []
var _shop: Shop
var _sheet: GoodsSheet
var _pause: PauseMenu
var _plan: PlanBar
var _effects: Control
var _prompt: PanelContainer
var _prompt_key: KeyCap
var _prompt_text: Label
## Bei der Gabel sagt ein Pfeil statt eines Satzes, wohin.
var _prompt_arrow: Glyph
var _aim: ForkAim
var _outline := PalletOutline.new()
var _pays := RegEx.create_from_string("\\+(€[\\d.,]+|[\\d.,]+( Mio\\.)? €)")
var _prompt_shown := ""
var _gauge: Gauge
var _signs: StackSigns
var _fork_view := ForkView.new()
## F1: Hinweise in Worten statt nur in Zeichen. Welche Taste was tut, steht in den Einstellungen unter Steuerung.
var _help_full := false
## Langsamer als so viele Meter je Sekunde steht ein Fahrzeug.
const STANDING := 0.5
var _ring: GripRing
var _crosshair: Panel
## So schnell kommt und geht der Zielpunkt, je Sekunde.
const AIM_FADE := 8.0
var _slow := 0.0
var _turn := 0
var _started := false
## Verdienst aus der Abwesenheit: zählt erst nach "Weiter" sichtbar aufs Konto.
var _ask := false
var _asked := ""
var _asked_in: Vehicle

@onready var _game: Game = get_parent()


func _ready() -> void:
	UiScale.follow(get_window())
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Ui.theme()
	add_child(_root)
	var pictures := Pictures.new()
	add_child(pictures)

	_aim = ForkAim.new()
	add_child(_outline)
	_root.add_child(_aim)
	_waypoint = Waypoint.new(pictures.goods)
	_root.add_child(_waypoint)
	_status = StatusColumn.new(_game)
	_root.add_child(_status)
	_status.position = Vector2(Ui.MARGIN, Ui.MARGIN)
	_status.shop_wanted.connect(toggle_shop)
	_status.quick.bought.connect(func(done: bool) -> void: _sounds.play(&"buy" if done else &"denied"))
	_orders = OrderCards.new(_game, pictures.goods)
	_root.add_child(_orders)
	Ui.place(_orders, Control.PRESET_TOP_RIGHT, Rect2(-OrderCards.WIDTH - Ui.MARGIN, DayView.BELOW, OrderCards.WIDTH, 0))

	var middle := CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(middle)
	Ui.place(middle, Control.PRESET_CENTER_BOTTOM, Rect2(-400, -62, 800, 46))
	var pill := Ui.glass(8)
	pill.content_margin_right = 14
	_prompt = Ui.panel(middle, pill)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := Ui.row(_prompt, 10)
	_prompt_key = Ui.key(line, "E", Ui.BODY, true)
	_prompt_arrow = Glyph.new(&"pfeil", 22)
	_prompt_arrow.hide()
	line.add_child(_prompt_arrow)
	_prompt_text = Ui.label(line, Ui.BODY)

	_gauge = Gauge.new()
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_gauge)
	Ui.place(_gauge, Control.PRESET_BOTTOM_RIGHT, Rect2(Vector2(-Ui.MARGIN, -Ui.MARGIN) - Gauge.SIZE, Gauge.SIZE))
	_signs = StackSigns.new(_game, pictures.goods)
	_root.add_child(_signs)
	_signs.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(Ui.MARGIN))
	_signs.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_signs.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_fork_view)
	_game.storing_paid.connect(_fork_view.show_pay)
	var wide := ForkView.SIZE + Vector2i(8, 8)
	Ui.place(_fork_view, Control.PRESET_BOTTOM_RIGHT, Rect2(-Ui.MARGIN - wide.x, -182 - wide.y, wide.x, wide.y))
	_crosshair = Panel.new()
	_crosshair.add_theme_stylebox_override("panel", Ui.box(Color(1, 1, 1, 0.85), 3, 0, Color(0, 0, 0, 0.45)))
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)
	Ui.place(_crosshair, Control.PRESET_CENTER, Rect2(-3, -3, 6, 6))

	_plan = PlanBar.new(_game, pictures)
	_root.add_child(_plan)
	_seat_plan()
	_plan.minimum_size_changed.connect(_seat_plan)
	_plan.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_plan.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_plan.resized.connect(_fit_plan)
	_root.resized.connect(_fit_plan)
	# Startet das Spiel schon in dieser Größe, meldet sich keines von beiden.
	_fit_plan.call_deferred()
	_effects = Control.new()
	_effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_effects)
	_shop = Shop.new(_game)
	_root.add_child(_shop)
	_shop.closed.connect(_update_menu)
	_sheet = GoodsSheet.new(_game, _plan)
	_root.add_child(_sheet)
	_plan.sheet_wanted.connect(_open_sheet)
	_sheet.opened.connect(_sounds.play.bind(&"open"))
	_sheet.closed.connect(_sounds.play.bind(&"close"))
	_sheet.closed.connect(_update_menu)
	_plan.report_row().helped.connect(_help_out)
	_plan.report_row().chain.chosen.connect(_go_to_station)
	_notices = Notices.new()
	_root.add_child(_notices)
	Ui.place(_notices, Control.PRESET_CENTER_TOP, Rect2(-Notices.WIDTH / 2, Ui.MARGIN, Notices.WIDTH, 0))
	_day = DayView.new(_game)
	_root.add_child(_day)
	_day.toggled.connect(_update_menu)
	_meeting = MeetingView.new(_game)
	_root.add_child(_meeting)
	_meeting.toggled.connect(_update_menu)
	_draw = DrawView.new(_game, _sounds)
	_root.add_child(_draw)
	_draw.toggled.connect(_update_menu)
	_wardrobe = WardrobeView.new(_game, _sounds)
	_root.add_child(_wardrobe)
	_wardrobe.toggled.connect(_update_menu)
	_game.golden.came.connect(_notices.show_golden)
	_game.golden.ended.connect(_notices.show_golden_end)
	_game.day.stepped.connect(_hear_day)
	_game.day.board_used.connect(toggle_shop)
	_game.day.zone_used.connect(func(id: StringName) -> void:
		toggle_shop()
		_shop.show_remedy(StringName("bereich:%s" % id)))
	_game.day.trophies_used.connect(func() -> void:
		toggle_shop()
		_shop.show_milestones())
	_pause = PauseMenu.new(_game)
	_root.add_child(_pause)
	_save_warning = SaveWarning.new(_game)
	_root.add_child(_save_warning)
	Ui.place(_save_warning, Control.PRESET_CENTER_TOP, Rect2(-SaveWarning.WIDTH / 2, Ui.MARGIN, SaveWarning.WIDTH, 0))
	var photo := Photo.new(self)
	add_child(photo)
	photo.taken.connect(show_message)
	_pause.opened.connect(_clear_for_pause)
	_pause.closed.connect(_back_from_pause)
	_pause.opened.connect(_sounds.play.bind(&"open"))
	_pause.closed.connect(_sounds.play.bind(&"close"))

	_game.message.connect(show_message)
	_game.paid.connect(_on_paid)
	_game.staged.connect(func(order: Order) -> void:
		if order.by_hand:
			_sounds.pallet_ready(order.job.staged.size()))
	_game.job_done.connect(func(job: Job) -> void: _sounds.order_done(job.is_clean()))
	_game.gripped.connect(_sounds.grip)
	_game.stored.connect(func(precise: bool) -> void: 
			if precise:
				_sounds.play(&"precise")
			else:
				_sounds.coin(_game.tour, true))
	_ring = GripRing.new(_game)
	_root.add_child(_ring)
	_game.progress.leveled.connect(func(level: int) -> void: _notices.show_level(level, _game.progress))
	_game.progress.goal_reached.connect(_notices.show_goal)
	_game.progress.milestone_reached.connect(_notices.show_milestone)
	add_child(_sounds)
	_status.stepped.connect(func() -> void: _sounds.play(&"grip"))
	_game.progress.leveled.connect(func(_level: int) -> void: _sounds.play(&"level"))
	_game.progress.goal_reached.connect(func(_goal: Dictionary) -> void: _sounds.play(&"goal"))
	_game.progress.milestone_reached.connect(func(_id: StringName, _tier: int) -> void: _sounds.play(&"goal"))
	_game.demanded.connect(_notices.show_demand)
	_game.progress.practice_leveled.connect(_notices.show_practice)
	_game.progress.practice_leveled.connect(func(_title: String, _level: int) -> void: _sounds.play(&"goal"))
	_game.progress.good_leveled.connect(_notices.show_good)
	_game.progress.good_leveled.connect(func(_good: StringName, _level: int) -> void: _sounds.play(&"goal"))
	_game.demanded.connect(func(_good: StringName) -> void: _sounds.play(&"rush"))
	_game.moved_in.connect(func() -> void: _notices.show_arrival(_game.progress))
	_game.furnished.connect(_notices.show_fitting)
	# Keine Meldung: Die Auftragskarte zeigt den Eilauftrag schon, mit Uhr und Lohn.
	_game.rushed.connect(func(_order: Order) -> void: _sounds.play(&"rush"))
	_shop.opened.connect(_sounds.play.bind(&"open"))
	_shop.closed.connect(_sounds.play.bind(&"close"))
	_game.built.connect(func() -> void: _sounds.play(&"goal"))
	_game.row_done.connect(func(gained: bool) -> void:
		if gained:
			_sounds.play(&"goal"))
	_game.called.connect(func(done: bool) -> void: _sounds.play(&"buy" if done else &"denied"))
	_game.wall_used.connect(func(done: bool) -> void: _sounds.play(&"buy" if done else &"denied"))
	_shop.bought.connect(func(done: bool, opens: bool) -> void: _sounds.play(&"denied" if not done else &"branch" if opens else &"learn"))
	_shop.picked.connect(_sounds.play.bind(&"pick"))


func show_message(text: String) -> void:
	_notices.show_message(text)


## Klang zu den Schritten des Tages.
func _hear_day(what: StringName) -> void:
	# Spind, Stempeluhr und Auto klingen selbst, von dort, wo sie stehen.
	if what in [&"feierabend", &"ansage", &"funk"]:
		_sounds.play(&"goal")


func toggle_shop() -> void:
	if _shop.is_open:
		_shop.close()
	# Über Ansage, Bilanz oder Fahrt geht er nicht auf.
	elif not _game.player.in_menu:
		_shop.open()
		_update_menu()


func _open_sheet() -> void:
	if not _game.player.in_menu:
		_sheet.open()
		_update_menu()


## Ein Wechsel im Personal kostet etwas: Die Personalseite geht auf, die Rolle ist gewählt, dort steht der Preis.
func show_staff(role: StringName) -> void:
	if not _shop.is_open:
		toggle_shop()
	if _shop.is_open:
		_shop.show_remedy(StringName("rolle:%s" % role))


func _input(event: InputEvent) -> void:
	# Zuerst der Laden: Was in seine Suche getippt wird, darf nichts anderes auslösen.
	if _shop.is_open and _shop.take_key(event) or _sheet.is_open and _sheet.take_key(event):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_sound"):
		var muted := not AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, muted)
		show_message("Ton aus" if muted else "Ton an")
	elif event.is_action_pressed("toggle_help") and not _shop.is_open:
		_help_full = not _help_full
		_status.wake()
		_gauge.rest(false, 1.0)
	elif event.is_action_pressed("toggle_guide"):
		_game.guide_on = not _game.guide_on
		show_message("Wegweiser an" if _game.guide_on else "Wegweiser aus")
	elif _meeting.is_open:
		if _meeting.take_key(event) or event.is_action_pressed("toggle_shop"):
			get_viewport().set_input_as_handled()
	elif _draw.is_open or _wardrobe.is_open:
		if (_draw.take_key(event) if _draw.is_open else _wardrobe.take_key(event)) or event.is_action_pressed("toggle_shop"):
			get_viewport().set_input_as_handled()
	elif _day.is_open:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
			_day.proceed()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_forward") and event is not InputEventJoypadMotion:
			_day.switch_ride()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("toggle_shop"):
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("take_advice") and _plan.visible and _game.player.rig.is_plan() and not _shop.is_open:
		_plan.report_row().help()
		get_viewport().set_input_as_handled()
	elif _plan.visible and _game.player.rig.is_plan() and not _shop.is_open and _plan.take_key(event):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_shop"):
		toggle_shop()
		get_viewport().set_input_as_handled()
	elif _shop.is_open and event.is_action_pressed("ui_cancel"):
		_shop.cancel()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _step_back(event):
		get_viewport().set_input_as_handled()


## Womit man die Planung verlässt: Esc führt wie B zurück in die Halle. Mit false macht Esc dort gleich Pause.
const ESC_LEAVES_PLAN := true


## Zurück heißt überall ein Schritt: erst weglegen, dann aus der Planung in die Halle, von dort in die Pause.
func _step_back(event: InputEvent) -> bool:
	if _shop.is_open or _game.get_children().any(func(node: Node) -> bool: return node is Curtain):
		return false
	if _game.player.rig.is_plan():
		var planner: Planner = _game.get_node("Planner")
		if event is InputEventJoypadButton:
			# B ist dort die rechte Maustaste: weglegen, abbestellen. Gibt es nichts abzubrechen, führt es zurück in die Halle.
			if planner.tool == &"" and not planner.holds() and not _plan.can_take_back():
				_game.player.toggle_plan()
				return true
			return false
		if planner.put_away():
			return true
		if ESC_LEAVES_PLAN:
			_game.player.toggle_plan()
			return true
	_pause.open()
	return true


func _process(delta: float) -> void:
	if not _started:
		_start()
	var player := _game.player
	var planning := player.rig.is_plan()
	var menu := _shop.is_open or _sheet.is_open or _day.is_open or _day.drive != null or _meeting.is_open or _draw.is_open or _wardrobe.is_open
	# Vor einem Fenster in der Bildmitte tritt alles andere zurück, auch Feiern warten.
	_notices.hold = menu
	# Über dem Ausbaufenster stehen Meldungen unter dessen Reitern.
	_save_warning.position.y = _shop.tabs_end() + Ui.GAP if _shop.is_open else float(Ui.MARGIN)
	_notices.position.y = _save_warning.position.y + (_save_warning.size.y + Ui.GAP if _save_warning.visible else 0.0)
	if _shop.warm != _game.warm_up:
		_shop.warm = _game.warm_up
		_status.warm = _game.warm_up
	_status.tick(delta, _game.money)
	# In der Planung springt das Steuerkreuz in die Kachelleiste, dort kauft der Zeiger.
	_status.quick.tick(delta, not menu and not _game.curtained and not (planning and Pad.active))
	_status.fade(not planning and not menu, delta)
	var task := player.vehicle.fork_task() if player.vehicle and not planning and not menu else {}
	_outline.show_task(player.vehicle, task)
	# Suchen, was in Reichweite liegt, kostet am meisten: Jedes zweite Bild genügt.
	_ask = not _ask or player.vehicle != _asked_in
	_asked_in = player.vehicle
	if planning or menu:
		_asked = ""
	elif _ask:
		_asked = player.prompt(task)
	var prompt := _asked
	# Eine fertige Palette gehört ans Tor. Ein freier Lagerplatz daneben ist nicht dran, auch wenn sie hineinpasst.
	if prompt != "" and task.get("do") == &"store" and _game.finished_order(player.vehicle.load_pallet):
		prompt = Player.IDLE_DROP
		task = {}
	# Unterwegs ist Absetzen immer möglich, aber nie dran: Es steht nur da, wenn man hält und keine andere Taste dran ist.
	if prompt == Player.IDLE_DROP and (player.vehicle and absf(player.vehicle.speed) > STANDING or _waypoint.step().has("key")):
		prompt = ""
	var aim := {} if prompt == "" or _help_full else ForkAim.read(player, task)
	_show_prompt(prompt, aim)
	_aim.show_aim(aim, player)
	_plan.visible = planning or _game.warm_up
	_ring.visible = not planning and not menu
	_crosshair.pivot_offset = _crosshair.size / 2
	_crosshair.scale = Vector2.ONE * (1.0 + player.throwing.power() * 1.5)
	# Gezielt wird nur aus den eigenen Augen: Sobald man herauszoomt, ist der Punkt weg, zurück ist er erst unten.
	var aiming := player.rig.is_in_eyes() and not menu and not player.in_menu and not _game.curtained
	_crosshair.modulate.a = move_toward(_crosshair.modulate.a, 1.0 if aiming else 0.0, delta * AIM_FADE)
	_crosshair.visible = _crosshair.modulate.a > 0.0
	var shown: Vehicle = null if planning else player.vehicle
	if _game.warm_up:
		shown = get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v.fork_max > 1.0).pop_front()
	_gauge.show_vehicle(shown, _game.progress)
	_gauge.rest(Rest.knows_the_job(_game.progress) and not _game.warm_up, delta)
	_fork_view.warm = _game.warm_up
	_fork_view.tick(delta, null if menu else shown, player.rig.zoom < lerpf(CameraRig.THIRD_NEAR, CameraRig.THIRD, 0.6))
	# Der Flug zur Ankunft gehört dem neuen Standort.
	var arriving := player.rig.is_arriving()
	_status.visible = not menu
	_orders.visible = not menu and _game.day.is_working()
	_day.tick(delta, _shop.is_open or _sheet.is_open)
	_meeting.tick(delta)
	if not menu:
		_tell_of_sprint(delta)
	_signs.refresh(not planning and not menu and not arriving)
	_waypoint.bubble = _game.day.tour.bubble()
	_waypoint.tick(delta, player, _game.guide_on and aim.is_empty() and not planning and not menu and not arriving, [_status, _orders, _gauge, _fork_view, _day.clock, _day.hint, _signs])
	if _plan.visible:
		var planner: Planner = _game.get_node("Planner")
		_plan.full = _help_full
		_plan.show_tool(planner.tool, planner.can_undo())
	if _plan.visible:
		_plan.refresh_next()
	_slow -= delta
	if _slow <= 0.0:
		# Reihum: Alles in einem Bild hielte es spürbar auf.
		_slow = SLOW / 3.0
		_turn = (_turn + 1) % 3
		_refresh(_turn)


## So breit wie ihr Inhalt, nicht wie ihr breitester Stand: Neben wenigen Kacheln sieht man die Halle.
func _seat_plan() -> void:
	_plan.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(Ui.MARGIN))


## Zehn Kacheln nebeneinander brauchen ihre Breite. Bei großer Schrift im engen Bild schrumpft die Leiste zum unteren Rand hin.
func _fit_plan() -> void:
	_plan.pivot_offset = Vector2(_plan.size.x / 2, _plan.size.y)
	Ui.shrink(_plan, _plan.size, Vector2(_root.size.x - 2 * Ui.MARGIN, INF))


## Erst im ersten Bild: Dann hat das Spiel seinen Stand geladen.
func _start() -> void:
	_started = true
	_status.set_money(_game.money)


## part: nur ein Drittel davon, -1 = alles.
func _refresh(part := -1) -> void:
	if part <= 0:
		_waypoint.show_step(Guide.next_step(_game) if _game.guide_on else {}, _help_full)
	if part == 1 or part < 0:
		_status.refresh(_offers())
	if part == 2 or part < 0:
		_refresh_panels()
	if part < 0 and _plan.visible:
		_plan.refresh()


func _refresh_panels() -> void:
	if _plan.visible:
		_game.player.rig.covered = _plan.get_global_rect().size.y / get_viewport().get_visible_rect().size.y
	_orders.below = _plan.get_global_rect().size.y + _plan.strip.get_global_rect().size.y + Ui.GAP + 2 * Ui.MARGIN if _plan.visible else 180.0 + _fork_view.size.y + Ui.GAP if _fork_view.visible else OrderCards.BELOW
	_orders.told = _waypoint.step().get("note", "") == "bestellen"
	_orders.refresh()
	_game.marks.full = _help_full
	_game.marks.panels = [_status.get_global_rect(), _orders.get_global_rect(), _day.clock.get_global_rect(), _plan.get_global_rect()]
	if _plan.strip.visible:
		_game.marks.panels.append(_plan.strip.get_global_rect())
	_game.marks.messages = _notices.areas()
	if _shop.visible:
		_shop.refresh()
	if _plan.visible:
		_sheet.refresh()


## Wie viele Ausbauten das Geld gerade hergibt.
func _offers() -> int:
	var progress := _game.progress
	return Progress.UPGRADES.keys().filter(func(id: StringName) -> bool:
			return progress.is_unlocked(id) and not progress.is_maxed(id) and _game.money >= progress.price(id)).size()


## Der Knopf neben der Lage: bestellen, Regal in die Hand nehmen, einstellen oder hinschauen.
## Klemmt die Station, geht es gleich zu dem, was hilft, sonst schaut die Kamera hin.
func _go_to_station(station: Dictionary) -> void:
	var remedy: StringName = station.remedy
	if station.state != FlowChain.CALM and remedy == &"ware":
		_plan.order_missing()
	elif station.state != FlowChain.CALM and ":" in remedy:
		toggle_shop()
		if not _shop.show_remedy(remedy):
			toggle_shop()
	elif station.at.is_finite():
		_game.look_at_spot(station.at)


func _help_out(advice: Dictionary) -> void:
	match advice.action:
		&"order":
			_plan.order_missing(advice.good)
			_refresh()
		&"rack":
			var planner: Planner = _game.get_node("Planner")
			if planner.tool != &"boden":
				planner.select(&"boden")
		&"upgrade":
			toggle_shop()
			_shop.choose(advice.id)
		&"show":
			_game.look_at_spot(advice.at)


## In der Pause steht nur ihr Fenster im Bild. Das Spiel steht still, also muss sich niemand sonst darum kümmern.
func _clear_for_pause() -> void:
	for part: CanvasItem in _root.get_children():
		if part != _pause and part != _save_warning and part.visible:
			part.hide()
			_put_away.append(part)
	_update_menu()


func _back_from_pause() -> void:
	for part in _put_away:
		part.show()
	_put_away.clear()
	_update_menu()


func _update_menu() -> void:
	_game.player.in_menu = _shop.is_open or _sheet.is_open or _pause.is_open or _day.is_open or _day.drive != null or _meeting.is_open or _draw.is_open or _wardrobe.is_open


func _on_paid(amount: int, at: Vector3, by_hand: bool) -> void:
	if not _game.closing_job:
		_sounds.coin(_game.progress.streak, by_hand)
	var note := Ui.label(_effects, Ui.TITLE, Ui.MONEY, Ui.BOLD)
	note.text = "+" + Ui.euro(amount)
	note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	note.add_theme_constant_override("outline_size", 6)
	note.position = _status.position + Vector2(StatusColumn.WIDTH + 12, 24)
	var rise := note.create_tween()
	rise.tween_property(note, "position:y", note.position.y - 22, 1.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rise.parallel().tween_property(note, "modulate:a", 0.0, 0.5).set_delay(0.8)
	rise.tween_callback(note.queue_free)
	if not by_hand:
		_status.pop_money()
		return
	# Von der Palette aus, wenn sie im Bild ist; sonst vom unteren Rand.
	var from := Vector2(_root.size.x / 2, _root.size.y - 130)
	var camera := get_viewport().get_camera_3d()
	if camera and not camera.is_position_behind(at):
		var seen := camera.unproject_position(at)
		if Rect2(Vector2.ZERO, _root.size).has_point(seen):
			from = seen
	_fly_coins(from)


## Münzen fliegen im Bogen zum Kontostand.
func _fly_coins(from: Vector2) -> void:
	var to := _status.money_spot()
	for i in COINS:
		var coin := Glyph.new(&"muenze", 18)
		coin.size = coin.custom_minimum_size
		coin.visible = false
		_effects.add_child(coin)
		var start := from + Vector2(randf_range(-24, 24), randf_range(-16, 16))
		var bend := (start + to) / 2 + Vector2(randf_range(-90, 90), randf_range(-110, -20))
		var flight := coin.create_tween()
		flight.tween_interval(i * 0.045)
		flight.tween_callback(coin.show)
		flight.tween_method(func(part: float) -> void:
			coin.position = start.lerp(bend, part).lerp(bend.lerp(to, part), part) - coin.size / 2,
			0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		flight.tween_callback(coin.queue_free)
		if i == 0:
			flight.tween_callback(_status.pop_money)


## aim: Zielhilfe der Gabel, dann stehen nur Taste, Pfeil und Lohn da.
func _show_prompt(text: String, aim := {}) -> void:
	_prompt.visible = text != ""
	_prompt_arrow.visible = not aim.is_empty()
	if aim:
		text = "%s  %s" % [aim.key, aim.pay]
		_prompt_arrow.id = &"haken" if aim.fits else &"hydraulik" if ForkAim.lifts(aim) else &"pfeil"
		_prompt_arrow.color = Ui.MONEY if aim.fits else Ui.ACCENT
		_prompt_arrow.turn = 0.0 if aim.fits else ForkAim.turn(aim, _game.player.rig.yaw)
	# Auch die zweite Taste im Satz heißt so, wie sie auf dem Gerät in der Hand gerade heißt.
	text = _second_key(text)
	if text == _prompt_shown:
		return
	_prompt_shown = text
	var parts := text.split("  ", not aim.is_empty(), 1)
	# Ohne Taste davor ist es nur eine Auskunft.
	_prompt_key.visible = parts.size() == 2 and (parts[0].length() == 1 or Keymap.ACTIONS.has(StringName(parts[0])))
	if _prompt_key.visible:
		_prompt_key.key = parts[0]
		# Bernstein heißt: jetzt. Grau heißt: geht, bringt hier aber nichts.
		_prompt_key.strong = text != Player.IDLE_DROP and not _game.player.unwanted
		_prompt_text.text = parts[1].strip_edges()
	else:
		_prompt_text.text = text
	_prompt_text.visible = _prompt_text.text != ""
	# Ohne Taste braucht der Satz links so viel Luft wie rechts, sonst sitzt er nicht mittig.
	var pill: StyleBox = _prompt.get_theme_stylebox("panel")
	pill.content_margin_left = pill.content_margin_right if not _prompt_key.visible and not _prompt_arrow.visible else 8.0
	# Grün, wenn der Handgriff Geld bringt und nichts dabei verschenkt wird.
	Ui.tint(_prompt_text, Ui.BAD if _game.player.unwanted and _game.player.wrong_pallet() else Ui.MONEY if _pays.search(text) and not _game.player.unwanted else Ui.TEXT)


## Zweite Taste im Hinweis und was sie zu Fuß tut.
const SECOND_KEYS := {"Q": "take_back", "R": "turn_pack"}


## „E  Mehl abstellen   ·   R  drehen“: Der Buchstabe hinter dem Punkt ist Text, keine Tastenkappe.
func _second_key(text: String) -> String:
	for key: String in SECOND_KEYS:
		var mark := "·   %s  " % key
		var at := text.find(mark)
		if at >= 0:
			return text.left(at) + "·   %s  " % Pad.cap(SECOND_KEYS[key]) + text.substr(at + mark.length())
	return text


## Vom Rennen steht nirgends etwas: Wer es nach ein paar Wegen nicht gefunden hat, erfährt es einmal.
func _tell_of_sprint(delta: float) -> void:
	var learned := _game.progress.learned
	var player := _game.player
	if learned.get("rennen", 0.0) >= 4.0 or _game.progress.goal == 0:
		return
	if player.sprinting:
		learned["rennen"] = 4.0
	elif player.vehicle == null and player.has_control() and player.velocity.length() > 3.0:
		learned["rennen"] = learned.get("rennen", 0.0) + delta
		if learned["rennen"] >= 4.0:
			show_message(tr("%s halten: rennen") % Pad.cap("Umschalt"))
