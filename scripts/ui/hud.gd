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
var _notices: Notices
## Was die Pause aus dem Bild genommen hat.
var _put_away: Array[CanvasItem] = []
var _shop: Shop
var _welcome: Welcome
var _pause: PauseMenu
var _plan: PlanBar
var _effects: Control
var _prompt: PanelContainer
var _prompt_key: Label
var _prompt_text: Label
## Bei der Gabel sagt ein Pfeil statt eines Satzes, wohin.
var _prompt_arrow: Glyph
var _aim: ForkAim
var _pays := RegEx.create_from_string("\\+[\\d.]+ €")
var _prompt_shown := ""
var _gauge: Gauge
var _fork_view := ForkView.new()
var _help: PanelContainer
var _help_rows: GridContainer
var _help_shown := []
## F1: alle Tasten statt nur der wichtigsten.
var _help_full := false
## So lange ist man unterwegs, bis die Tastenhilfe zu einer Zeile zusammenklappt.
const LEARN_TIME := 75.0
## Langsamer als so viele Meter je Sekunde steht ein Fahrzeug.
const STANDING := 0.5
var _ring: GripRing
var _crosshair: Panel
var _slow := 0.0
var _started := false
## Verdienst aus der Abwesenheit: zählt erst nach "Weiter" sichtbar aufs Konto.
var _held := 0

@onready var _game: Game = get_parent()


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Ui.theme()
	add_child(_root)
	var pictures := Pictures.new()
	add_child(pictures)

	_aim = ForkAim.new()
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
	_prompt_text = Ui.label(line, Ui.BODY + 1)

	_gauge = Gauge.new()
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_gauge)
	Ui.place(_gauge, Control.PRESET_BOTTOM_RIGHT, Rect2(Vector2(-Ui.MARGIN, -Ui.MARGIN) - Gauge.SIZE, Gauge.SIZE))
	_root.add_child(_fork_view)
	_game.storing_paid.connect(_fork_view.show_pay)
	var wide := ForkView.SIZE + Vector2i(8, 8)
	Ui.place(_fork_view, Control.PRESET_BOTTOM_RIGHT, Rect2(-Ui.MARGIN - wide.x, -172 - wide.y, wide.x, wide.y))
	_help = Ui.panel(_root)
	Ui.place(_help, Control.PRESET_BOTTOM_LEFT, Rect2(Ui.MARGIN, -56, 40, 40))
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_rows = GridContainer.new()
	_help_rows.columns = 2
	_help_rows.add_theme_constant_override("h_separation", 10)
	_help_rows.add_theme_constant_override("v_separation", 5)
	_help.add_child(_help_rows)
	_crosshair = Panel.new()
	_crosshair.add_theme_stylebox_override("panel", Ui.box(Color(1, 1, 1, 0.85), 3, 0, Color(0, 0, 0, 0.45)))
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)
	Ui.place(_crosshair, Control.PRESET_CENTER, Rect2(-3, -3, 6, 6))

	_plan = PlanBar.new(_game, pictures)
	_root.add_child(_plan)
	_plan.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(Ui.MARGIN))
	_plan.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_plan.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_effects = Control.new()
	_effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_effects)
	_shop = Shop.new(_game)
	_root.add_child(_shop)
	_shop.closed.connect(_update_menu)
	_plan.report_row().helped.connect(_help_out)
	_notices = Notices.new()
	_root.add_child(_notices)
	Ui.place(_notices, Control.PRESET_CENTER_TOP, Rect2(-Notices.WIDTH / 2, Ui.MARGIN, Notices.WIDTH, 0))
	_welcome = Welcome.new()
	_root.add_child(_welcome)
	_welcome.proceeded.connect(_collect_absence)
	_day = DayView.new(_game)
	_root.add_child(_day)
	_day.toggled.connect(_update_menu)
	_meeting = MeetingView.new(_game)
	_root.add_child(_meeting)
	_meeting.toggled.connect(_update_menu)
	_game.day.stepped.connect(_hear_day)
	_game.day.board_used.connect(toggle_shop)
	_pause = PauseMenu.new(_game)
	_root.add_child(_pause)
	var photo := Photo.new(self)
	add_child(photo)
	photo.taken.connect(show_message)
	_pause.opened.connect(_clear_for_pause)
	_pause.closed.connect(_back_from_pause)
	_pause.opened.connect(_sounds.play.bind(&"open"))
	_pause.closed.connect(_sounds.play.bind(&"close"))

	_game.message.connect(show_message)
	_game.paid.connect(_on_paid)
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
	_game.rushed.connect(_notices.show_rush)
	_game.demanded.connect(_notices.show_demand)
	_game.progress.practice_leveled.connect(_notices.show_practice)
	_game.progress.practice_leveled.connect(func(_title: String, _level: int) -> void: _sounds.play(&"goal"))
	_game.progress.good_leveled.connect(_notices.show_good)
	_game.progress.good_leveled.connect(func(_good: StringName, _level: int) -> void: _sounds.play(&"goal"))
	_game.demanded.connect(func(_good: StringName) -> void: _sounds.play(&"rush"))
	_game.moved_in.connect(func() -> void: _notices.show_arrival(_game.progress))
	_game.furnished.connect(_notices.show_fitting)
	_game.rushed.connect(func(_order: Order) -> void: _sounds.play(&"rush"))
	_shop.opened.connect(_sounds.play.bind(&"open"))
	_shop.closed.connect(_sounds.play.bind(&"close"))
	_game.built.connect(func() -> void: _sounds.play(&"goal"))
	_game.row_done.connect(func(gained: bool) -> void:
		if gained:
			_sounds.play(&"goal"))
	_game.called.connect(func(done: bool) -> void: _sounds.play(&"buy" if done else &"denied"))
	_game.wall_used.connect(func(done: bool) -> void: _sounds.play(&"buy" if done else &"denied"))
	_shop.bought.connect(func(done: bool) -> void: _sounds.play(&"buy" if done else &"denied"))


func show_message(text: String) -> void:
	_notices.show_message(text)


## Klang zu den Schritten des Tages.
func _hear_day(what: StringName) -> void:
	_sounds.play({&"umziehen": &"open", &"stempeln": &"precise", &"ausstempeln": &"precise", &"feierabend": &"goal", &"heimfahrt": &"close", &"ansage": &"goal"}[what])


func toggle_shop() -> void:
	if _shop.is_open:
		_shop.close()
	elif not _welcome.visible:
		_shop.open()
		_update_menu()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_sound"):
		var muted := not AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, muted)
		show_message("Ton aus" if muted else "Ton an")
	elif event.is_action_pressed("toggle_help") and not _shop.is_open:
		_help_full = not _help_full
		_show_help(_help_lines(_game.player.vehicle))
		_status.wake()
	elif event.is_action_pressed("toggle_guide"):
		_game.guide_on = not _game.guide_on
		show_message("Wegweiser an" if _game.guide_on else "Wegweiser aus")
	elif _welcome.visible:
		if _game.curtained:
			return
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_text_submit") or event.is_action_pressed("ui_accept"):
			_welcome.proceed()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("toggle_shop"):
			_welcome.proceed(true)
			get_viewport().set_input_as_handled()
	elif _meeting.is_open:
		if _meeting.take_key(event) or event.is_action_pressed("toggle_shop"):
			get_viewport().set_input_as_handled()
	elif _day.is_open:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
			_day.proceed()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("toggle_shop"):
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("fork_down") and _plan.visible and not _shop.is_open:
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
	elif _shop.is_open and _shop.take_key(event):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _step_back(event):
		get_viewport().set_input_as_handled()


## Esc legt erst das Werkzeug der Planung weg, sonst macht es Pause.
func _step_back(event: InputEvent) -> bool:
	if _shop.is_open or _game.get_children().any(func(node: Node) -> bool: return node is Curtain):
		return false
	if _game.player.rig.is_plan():
		# B auf dem Gamepad ist dort die rechte Maustaste.
		if event is InputEventJoypadButton:
			return false
		var planner: Planner = _game.get_node("Planner")
		if planner.tool != &"":
			planner.tool = &""
			return true
	_pause.open()
	return true


func _process(delta: float) -> void:
	if not _started:
		_start()
	var player := _game.player
	var planning := player.rig.is_plan()
	var menu := _shop.is_open or _welcome.visible or _day.is_open or _meeting.is_open
	if _welcome.visible and not _game.curtained:
		_welcome.count_up()
	_notices.hold = _shop.is_open
	if _shop.warm != _game.warm_up:
		_shop.warm = _game.warm_up
		_status.warm = _game.warm_up
	_status.tick(delta, _game.money - _held)
	# In der Planung springt das Steuerkreuz in die Kachelleiste, dort kauft der Zeiger.
	_status.quick.tick(delta, not menu and not _game.curtained and not (planning and Pad.active))
	_status.fade(not planning and not menu, delta)
	var task := player.vehicle.fork_task() if player.vehicle and not planning and not menu else {}
	var prompt := "" if planning or menu else player.prompt(task)
	# Eine fertige Palette gehört ans Tor. Ein freier Lagerplatz daneben ist nicht dran, auch wenn sie hineinpasst.
	if prompt != "" and task.get("do") == &"store" and _game.finished_order(player.vehicle.load_pallet):
		prompt = Player.IDLE_DROP
		task = {}
	# Unterwegs ist Absetzen immer möglich, aber nie dran: Es steht nur da, wenn man hält und keine andere Taste dran ist.
	if prompt == Player.IDLE_DROP and (absf(player.vehicle.speed) > STANDING or _waypoint.step().has("key")):
		prompt = ""
	var aim := {} if prompt == "" or _help_full else ForkAim.read(player, task)
	_show_prompt(prompt, aim)
	_aim.show_aim(aim, player)
	_plan.visible = planning or _game.warm_up
	_ring.visible = not planning and not menu
	_crosshair.visible = not planning and not menu and player.vehicle == null and player.rig.zoom < CameraRig.THIRD_FAR + 0.02
	var shown: Vehicle = null if planning else player.vehicle
	if _game.warm_up:
		shown = get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v.fork_max > 1.0).front()
	_gauge.show_vehicle(shown, _game.progress)
	_fork_view.warm = _game.warm_up
	_fork_view.tick(delta, null if menu else shown, player.rig.zoom < lerpf(CameraRig.THIRD_NEAR, CameraRig.THIRD, 0.6))
	# Der Flug zur Ankunft gehört dem neuen Standort.
	var arriving := player.rig.is_arriving()
	_help.visible = not planning and not arriving and not menu
	# Unter dem Laden steht dasselbe noch einmal: Halb verdeckt wäre es nur Unruhe.
	_status.visible = not _shop.is_open
	_orders.visible = not _shop.is_open and _game.day.is_working()
	_day.tick(delta, _shop.is_open or _welcome.visible)
	_meeting.tick(delta)
	if not menu:
		_learn(delta)
	_waypoint.tick(delta, player, _game.guide_on and aim.is_empty() and not planning and not menu and not arriving, [_status, _orders, _help, _gauge, _fork_view, _day.clock, _day.hint])
	if _plan.visible:
		var planner: Planner = _game.get_node("Planner")
		_plan.full = _help_full
		_plan.show_tool(planner.tool, planner.can_undo())
	_slow -= delta
	if _slow <= 0.0:
		_slow = SLOW
		_refresh()


## Erst im ersten Bild: Dann hat das Spiel seinen Stand geladen.
func _start() -> void:
	_started = true
	if not _game.away.is_empty():
		_held = _game.away.amount
		_welcome.open(_game.away, _offers())
		_update_menu()
	_status.set_money(_game.money - _held)


func _refresh() -> void:
	_waypoint.show_step(Guide.next_step(_game) if _game.guide_on else {}, _help_full)
	var progress := _game.progress
	_status.refresh(_offers())
	if _plan.visible:
		_game.player.rig.covered = _plan.size.y / get_viewport().get_visible_rect().size.y
	_orders.below = _plan.size.y + _plan.strip.size.y + Ui.GAP + 2 * Ui.MARGIN if _plan.visible else 180.0 + _fork_view.size.y + Ui.GAP if _fork_view.visible else OrderCards.BELOW
	_orders.refresh()
	_game.marks.full = _help_full
	_game.marks.panels = [_status.get_global_rect(), _orders.get_global_rect(), _day.clock.get_global_rect(), _plan.get_global_rect(), _plan.strip.get_global_rect()]
	_game.marks.messages = _notices.areas()
	_show_help(_help_lines(_game.player.vehicle))
	if _shop.visible:
		_shop.refresh()
	if _plan.visible:
		_plan.refresh()


## Wie viele Ausbauten das Geld gerade hergibt.
func _offers() -> int:
	var progress := _game.progress
	return Progress.UPGRADES.keys().filter(func(id: StringName) -> bool:
			return progress.is_unlocked(id) and not progress.is_maxed(id) and _game.money >= progress.price(id)).size()


## Der Knopf neben der Lage: bestellen, Regal in die Hand nehmen, einstellen oder hinschauen.
func _help_out(advice: Dictionary) -> void:
	match advice.action:
		&"order":
			_game.order_goods(advice.good)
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
		if part != _pause and part.visible:
			part.hide()
			_put_away.append(part)
	_update_menu()


func _back_from_pause() -> void:
	for part in _put_away:
		part.show()
	_put_away.clear()
	_update_menu()


func _update_menu() -> void:
	_game.player.in_menu = _shop.is_open or _welcome.visible or _pause.is_open or _day.is_open or _meeting.is_open


func _collect_absence(spend: bool) -> void:
	_sounds.coin(3, true)
	_held = 0
	_update_menu()
	_fly_coins(_root.size / 2)
	if spend:
		toggle_shop()


func _on_paid(amount: int, at: Vector3, by_hand: bool) -> void:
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
	if text == _prompt_shown:
		return
	_prompt_shown = text
	var parts := text.split("  ", not aim.is_empty(), 1)
	# Ohne Taste davor ist es nur eine Auskunft.
	_prompt_key.visible = parts.size() == 2 and parts[0].length() == 1
	if _prompt_key.visible:
		Ui.set_key(_prompt_key, parts[0])
		# Bernstein heißt: jetzt. Grau heißt: geht, bringt hier aber nichts.
		Ui.dress_key(_prompt_key, text != Player.IDLE_DROP and not _game.player.unwanted)
		_prompt_text.text = parts[1].strip_edges()
	else:
		_prompt_text.text = text
	_prompt_text.visible = _prompt_text.text != ""
	# Grün, wenn der Handgriff Geld bringt.
	Ui.tint(_prompt_text, Ui.MONEY if _pays.search(text) else Ui.TEXT)


## [Tasten, was sie tun]
func _help_mode() -> String:
	return _game.player.vehicle.title if _game.player.vehicle else "Fuß"


func _knows_keys() -> bool:
	return _game.progress.learned.get(_help_mode(), 0.0) >= LEARN_TIME


## Zählt nur, wenn man wirklich unterwegs ist.
func _learn(delta: float) -> void:
	var player := _game.player
	_tell_of_sprint(delta)
	if player.rig.is_plan():
		return
	var pace := absf(player.vehicle.speed) if player.vehicle else player.velocity.length()
	if pace > 0.5 and not _knows_keys():
		var learned := _game.progress.learned
		learned[_help_mode()] = learned.get(_help_mode(), 0.0) + delta


## Wer schon länger spielt, hat die Tastenliste eingeklappt und erfährt es einmal so.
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
			show_message("%s halten: rennen" % ("RB" if Pad.active else "Umschalt"))


## Zuerst nur, was man gerade braucht; wer die Tasten kann, sieht eine Zeile. F1 zeigt alle.
func _help_lines(vehicle: Vehicle) -> Array:
	var lines := []
	if not _help_full and _knows_keys():
		return [["F1", "Tasten"]]
	if vehicle == null:
		# E steht an jedem Ding, mit dem man etwas tun kann.
		lines = [["WASD", "Gehen"]]
		if _help_full:
			lines.append_array([["Umschalt", "Rennen"], ["E", "Benutzen"]])
	else:
		lines = [["WASD", "Fahren"]]
		if _help_full:
			lines.append(["Leertaste", "Bremse"])
		if Pad.active and _help_full:
			lines.append(["LT  RT", "Zurück / Gas"])
		# Am BT nennt der Hinweis unten R und F, sobald sie etwas tun. Der Stapler braucht sie ständig.
		if vehicle.fork_max > 1.0 or vehicle.has_fork and _help_full:
			lines.append(["R  F", "Gabel heben / senken"])
		if vehicle.fork_max > 1.0 and _help_full:
			lines.append(["1  2  3", "Gabel auf Regalebene"])
		lines.append(["E", "Absteigen"])
	if not _help_full:
		lines.append(["F1", "Alle Tasten"])
		return lines
	lines.append_array([["V", "Ich / dritte Person"], ["Tab", "Planung von oben"], ["U", "Ausbauten"], ["B", "Besten Ausbau kaufen, halten"], ["H", "Wegweiser"]])
	if not Pad.active:
		lines.append_array([["Mausrad", "Zoom"], ["F3  M", "Grafik / Ton"], ["F11  F12", "Vollbild / Foto"]])
	lines.append_array([["Esc", "Pause"], ["F1", "Einklappen"]])
	return lines


func _show_help(lines: Array) -> void:
	if lines == _help_shown:
		return
	_help_shown = lines
	for child in _help_rows.get_children():
		_help_rows.remove_child(child)
		child.queue_free()
	for entry: Array in lines:
		var holder := Ui.row(_help_rows, 4)
		holder.alignment = BoxContainer.ALIGNMENT_END
		for key: String in (entry[0] as String).split("  "):
			Ui.key(holder, key, Ui.SMALL - 1)
		Ui.label(_help_rows, Ui.SMALL, Ui.MUTED).text = entry[1]
	_help.reset_size()
