class_name Pad
extends Node
## Steuerung mit dem Gamepad (Beschriftung wie bei Xbox). Laufen und Fahren gehen direkt über
## die Sticks. In der Planung und im Laden führt der rechte Stick den Mauszeiger und A klickt:
## So ist alles erreichbar, was die Maus erreicht. Das Steuerkreuz springt in der Planung in die
## Kachelleiste und zurück.

const BUTTONS := {
	&"jump": JOY_BUTTON_A, &"skip_way": JOY_BUTTON_A, &"interact": JOY_BUTTON_X, &"toggle_view": JOY_BUTTON_Y, &"center_view": JOY_BUTTON_Y,
	&"toggle_plan": JOY_BUTTON_BACK, &"toggle_shop": JOY_BUTTON_START, &"sprint": JOY_BUTTON_RIGHT_SHOULDER, &"quick_buy": JOY_BUTTON_DPAD_DOWN, &"turn_pack": JOY_BUTTON_DPAD_LEFT, &"take_back": JOY_BUTTON_DPAD_LEFT, &"toggle_guide": JOY_BUTTON_LEFT_STICK, &"crouch": JOY_BUTTON_RIGHT_STICK, &"toggle_help": JOY_BUTTON_MISC1,
	&"fork_up": JOY_BUTTON_RIGHT_SHOULDER, &"fork_down": JOY_BUTTON_LEFT_SHOULDER, &"put_down": JOY_BUTTON_LEFT_SHOULDER, &"call_jack": JOY_BUTTON_DPAD_UP, &"throw": JOY_BUTTON_DPAD_RIGHT,
	&"fork_level_1": JOY_BUTTON_DPAD_LEFT, &"fork_level_2": JOY_BUTTON_DPAD_UP, &"fork_level_3": JOY_BUTTON_DPAD_RIGHT,
	&"scrub": JOY_BUTTON_RIGHT_SHOULDER, &"turn_object": JOY_BUTTON_RIGHT_SHOULDER, &"take_advice": JOY_BUTTON_LEFT_SHOULDER,
	&"ui_accept": JOY_BUTTON_A, &"ui_cancel": JOY_BUTTON_B,
	&"ui_left": JOY_BUTTON_DPAD_LEFT, &"ui_right": JOY_BUTTON_DPAD_RIGHT, &"ui_up": JOY_BUTTON_DPAD_UP, &"ui_down": JOY_BUTTON_DPAD_DOWN,
}
const STICK := {
	&"move_left": [JOY_AXIS_LEFT_X, -1.0], &"move_right": [JOY_AXIS_LEFT_X, 1.0],
	&"move_forward": [JOY_AXIS_LEFT_Y, -1.0], &"move_back": [JOY_AXIS_LEFT_Y, 1.0],
}
## Feste Tasten und wie sie auf dem Gamepad heißen.
const CAPS := {"WASD": "LS", "Esc": "B", "Enter": "A", "Mausrad": "LT RT", "A": "LS", "D": "LS", "W": "LS", "Gas": "RT", "Bremse": "LT"}
## Im Spiel steht überall die Taste der Vorgabe; hier steht, welche Aktion gemeint ist. Eine Aktion darf auch selbst dastehen.
const MEANT := {"W": &"move_forward", "A": &"move_left", "D": &"move_right", "Gas": &"move_forward", "Bremse": &"move_back", "E": &"interact", "R": &"fork_up", "Q": &"take_back", "F": &"fork_down", "U": &"toggle_shop", "B": &"quick_buy", "V": &"toggle_view", "H": &"toggle_guide",
		"Tab": &"toggle_plan", "F1": &"toggle_help", "Leertaste": &"jump", "Umschalt": &"sprint", "C": &"crouch"}
const WALK: Array[StringName] = [&"move_forward", &"move_left", &"move_back", &"move_right"]
const DEADZONE := 0.18
const LOOK_SPEED := Vector2(3.0, 2.0)
## Zeigertempo in Bildhöhen je Sekunde.
const POINTER_SPEED := 1.3
const ZOOM_STEP := 0.16
## Über Knöpfen und Leuten wird der Zeiger langsamer, damit man sie trifft.
const STICKY := 0.45
## Kennzeichnet Mausereignisse, die von hier stammen.
const OWN := 77

## Wurde zuletzt das Gamepad benutzt?
static var active := false
static var device := 0
## Die Steuerung wartet auf einen Knopf: Der Stick darf dann keinen vortäuschen.
static var listening := false

var _player: Player
var _pointer := Vector2.ZERO
var _warped := -1000
var _zoom_wait := 0.0
var _boost := 0.0
## In der Planung: zuletzt gewählte Kachel, und wo der Zeiger vorher über der Halle stand.
var _tile: Control
var _from := Vector2(-1, -1)
## Im Menü: Richtung, in die der linke Stick gerade zeigt, und wann er weiterspringt.
var _way := -1
var _way_wait := 0.0


func _init(player: Player) -> void:
	_player = player


func _ready() -> void:
	active = false
	# Auch das Pausenmenü lässt sich damit bedienen.
	process_mode = PROCESS_MODE_ALWAYS
	Keymap.apply()
	for action: StringName in BUTTONS:
		if not String(action).begins_with("ui_"):
			continue
		var event := InputEventJoypadButton.new()
		event.button_index = BUTTONS[action]
		_bind(action, event)
		# Der Stick meldet beim Auslenken viele Zwischenwerte, und jeder zählte als Druck. In Menüs läuft er über _step_menu.
		for old in InputMap.action_get_events(action):
			if old is InputEventJoypadMotion:
				InputMap.action_erase_event(action, old)
	for action: StringName in STICK:
		var event := InputEventJoypadMotion.new()
		event.axis = STICK[action][0]
		event.axis_value = STICK[action][1]
		_bind(action, event)


func _bind(action: StringName, event: InputEvent) -> void:
	event.device = -1
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


static func cap(key: String) -> String:
	if key == "seiten":
		return "LB RB" if active else "Tab"
	if key == "bereiche":
		return "LT RT"
	if active and CAPS.has(key):
		return CAPS[key]
	var action: StringName = MEANT.get(key, StringName(key))
	if Keymap.ACTIONS.has(action):
		return Keymap.key_name(Keymap.PAD if active else Keymap.BOARD, Keymap.key_of(Keymap.PAD if active else Keymap.BOARD, action))
	if active:
		return Words.of(key)
	if key == "WASD":
		return "".join(WALK.map(func(way: StringName) -> String: return Keymap.key_name(Keymap.BOARD, Keymap.key_of(Keymap.BOARD, way))))
	return Words.of(key)


## Beschriftet alle Tastenkappen neu.
static func name_caps(tree: SceneTree) -> void:
	for shown: KeyCap in tree.get_nodes_in_group("keycaps"):
		shown.rename()


## Gas und Bremse über die Schultertasten, -1 bis 1.
static func triggers() -> float:
	return Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) if active else 0.0


static func rumble(strength: float, seconds: float) -> void:
	if active:
		Input.start_joy_vibration(device, strength, strength * 0.5, seconds)


## Weg vom Totbereich, feinfühlig in der Mitte.
static func _stick(x: JoyAxis, y: JoyAxis) -> Vector2:
	var raw := Vector2(Input.get_joy_axis(device, x), Input.get_joy_axis(device, y))
	var amount := clampf(inverse_lerp(DEADZONE, 1.0, raw.length()), 0.0, 1.0)
	return raw.normalized() * amount * amount


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		device = event.device
		_switch(true)
	elif event is InputEventKey or (event is InputEventMouseButton and event.device != OWN):
		_switch(false)
	elif event is InputEventMouseMotion and event.device != OWN and Time.get_ticks_msec() - _warped > 150 and event.relative.length() > 3.0:
		_switch(false)
	if event is InputEventJoypadButton and _player.rig.is_plan() and not _player.in_menu:
		if event.button_index == JOY_BUTTON_A:
			_click(MOUSE_BUTTON_LEFT, event.pressed)
			if not event.pressed and _on_tile():
				# Werkzeug gewählt: gleich wieder über die Halle. Bestellt wird oft mehrmals.
				_back_with_tool.call_deferred()
		elif event.button_index == JOY_BUTTON_B:
			_click(MOUSE_BUTTON_RIGHT, event.pressed)
		elif event.pressed and event.button_index == JOY_BUTTON_DPAD_DOWN:
			_to_tiles(0)
		elif event.pressed and event.button_index == JOY_BUTTON_DPAD_UP:
			_to_hall()
		elif event.pressed and _on_tile() and event.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			_to_tiles(1 if event.button_index == JOY_BUTTON_DPAD_RIGHT else -1)


func _process(delta: float) -> void:
	if not active:
		return
	var stick := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	var rig := _player.rig
	_boost = move_toward(_boost, 1.0, delta / Assist.PAD_BOOST_TIME) if stick.length() >= Assist.PAD_BOOST_FROM * Assist.PAD_BOOST_FROM else 0.0
	if _player.has_control():
		if stick != Vector2.ZERO:
			# Über einem passenden Platz bremst der Stick beim Antippen, voll ausgelenkt wird er schneller. Beides trifft nie zusammen.
			var pace := lerpf(1.0, Assist.PAD_BOOST, _boost)
			if _player.stacker.holds():
				pace *= lerpf(Assist.PAD_SLOW, 1.0, stick.length())
			rig.look(stick * LOOK_SPEED * pace * delta, 1.0)
	elif stick != Vector2.ZERO:
		if _player.in_menu:
			_move_pointer(stick, delta)
		else:
			_push_view(stick, delta)
	if _player.in_menu:
		if not listening:
			_step_menu(delta)
		return
	if rig.is_plan() and stick == Vector2.ZERO:
		_stay_on_helper()
	if rig.is_plan() and not _on_tile():
		var turn := int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT))
		rig.plan_yaw += turn * 1.8 * delta
	_zoom_wait -= delta
	var pull := triggers()
	if absf(pull) < 0.3:
		_zoom_wait = 0.0
	elif _zoom_wait <= 0.0 and (rig.is_plan() or not _player.vehicle):
		_zoom_wait = ZOOM_STEP
		_player.zoom(-1 if pull > 0.0 else 1)


## Der linke Stick wirkt in jedem Menü wie das Steuerkreuz, gehalten springt er weiter.
func _step_menu(delta: float) -> void:
	var stick := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	var way := -1
	# Einmal ausgelenkt, gilt er bis kurz vor der Mitte: Zittern an der Schwelle ist kein zweiter Druck.
	if stick.length() > (0.25 if _way == -1 else 0.1):
		if absf(stick.x) > absf(stick.y):
			way = JOY_BUTTON_DPAD_RIGHT if stick.x > 0.0 else JOY_BUTTON_DPAD_LEFT
		else:
			way = JOY_BUTTON_DPAD_DOWN if stick.y > 0.0 else JOY_BUTTON_DPAD_UP
	_way_wait -= minf(delta, 0.05) # Ein Ruckler ist kein langes Halten.
	if way != -1 and (way != _way or _way_wait <= 0.0):
		_way_wait = 0.4 if way != _way else 0.14
		for pressed: bool in [true, false]:
			var event := InputEventJoypadButton.new()
			event.device = device
			event.button_index = way as JoyButton
			event.pressed = pressed
			Input.parse_input_event(event)
	_way = way


## Von oben schiebt der rechte Stick die Karte unter dem Zeiger durch, der dafür in der Mitte steht.
func _push_view(stick: Vector2, delta: float) -> void:
	if _on_tile() or not _centered():
		_to_middle()
	_player.plan_view.push(stick, delta)


func _middle() -> Vector2:
	var size := get_viewport().get_visible_rect().size
	return Vector2(size.x / 2, size.y * 0.42)


func _centered() -> bool:
	return get_viewport().get_mouse_position().distance_to(_middle()) < 3.0


func _to_middle() -> void:
	_from = _middle()
	_point(_middle())


func _move_pointer(stick: Vector2, delta: float) -> void:
	var view := get_viewport()
	var size := view.get_visible_rect().size
	if view.gui_get_hovered_control() is BaseButton or (_player.rig.is_plan() and _planner().helper()):
		stick *= STICKY
	if view.get_mouse_position().distance_to(_pointer) > 3.0:
		_pointer = view.get_mouse_position()
	_point((_pointer + stick * size.y * POINTER_SPEED * delta).clamp(Vector2.ZERO, size - Vector2.ONE))


func _planner() -> Planner:
	return get_parent().get_node("Planner")


func _bar() -> PlanBar:
	return get_tree().get_first_node_in_group("plan_bar")


func _on_tile() -> bool:
	return _tile != null and _tile.get_global_rect().has_point(get_viewport().get_mouse_position())


## Zur zuletzt gewählten Kachel oder von dort way Kacheln weiter.
func _to_tiles(way: int) -> void:
	# Was es noch nicht gibt, ist unsichtbar und liegt irgendwo unter den anderen.
	var row := _bar().stops().filter(func(tile: Control) -> bool: return tile.is_visible_in_tree())
	if row.is_empty():
		return
	if not _on_tile():
		_from = get_viewport().get_mouse_position()
	_tile = row[clampi(row.find(_tile) + way, 0, row.size() - 1)]
	# Waren rollen herein, wenn sie noch außerhalb liegen; erst danach stimmt ihr Ort.
	if _bar().bring(_tile):
		await get_tree().process_frame
	_point(_tile.get_global_rect().get_center())


func _to_hall() -> void:
	if _on_tile():
		var size := get_viewport().get_visible_rect().size
		_point(_from if _from.x >= 0.0 and _from.y < _bar().global_position.y else Vector2(size.x / 2, size.y * 0.42))


func _back_with_tool() -> void:
	if _planner().tool != &"":
		_to_hall()


## Leute laufen weiter: Wer unter dem Zeiger ist, bleibt es, solange niemand die Karte schiebt.
func _stay_on_helper() -> void:
	var helper := _planner().helper()
	if helper == null:
		return
	var at := _player.rig.camera.unproject_position(helper.global_position + Vector3.UP)
	if at.distance_to(get_viewport().get_mouse_position()) > 1.0:
		_point(at)


func _point(at: Vector2) -> void:
	var view := get_viewport()
	_pointer = at
	_warped = Time.get_ticks_msec()
	var event := InputEventMouseMotion.new()
	event.device = OWN
	event.position = view.get_final_transform() * _pointer
	event.global_position = event.position
	Input.parse_input_event(event)
	view.warp_mouse(_pointer)


func _click(button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.device = OWN
	event.button_index = button
	event.pressed = pressed
	event.position = get_viewport().get_final_transform() * get_viewport().get_mouse_position()
	event.global_position = event.position
	Input.parse_input_event(event)


func _switch(to_pad: bool) -> void:
	if active == to_pad:
		return
	active = to_pad
	name_caps(get_tree())
