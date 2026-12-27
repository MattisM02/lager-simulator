class_name Pad
extends Node
## Steuerung mit dem Gamepad (Beschriftung wie bei Xbox). Laufen und Fahren gehen direkt über
## die Sticks. In der Planung und im Laden führt der rechte Stick den Mauszeiger und A klickt:
## So ist alles erreichbar, was die Maus erreicht.

const BUTTONS := {
	&"jump": JOY_BUTTON_A, &"interact": JOY_BUTTON_X, &"toggle_view": JOY_BUTTON_Y,
	&"toggle_plan": JOY_BUTTON_BACK, &"toggle_shop": JOY_BUTTON_START, &"toggle_guide": JOY_BUTTON_LEFT_STICK, &"toggle_help": JOY_BUTTON_RIGHT_STICK,
	&"fork_up": JOY_BUTTON_RIGHT_SHOULDER, &"fork_down": JOY_BUTTON_LEFT_SHOULDER,
	&"ui_accept": JOY_BUTTON_A, &"ui_cancel": JOY_BUTTON_B,
	&"ui_left": JOY_BUTTON_DPAD_LEFT, &"ui_right": JOY_BUTTON_DPAD_RIGHT, &"ui_up": JOY_BUTTON_DPAD_UP, &"ui_down": JOY_BUTTON_DPAD_DOWN,
}
const STICK := {
	&"move_left": [JOY_AXIS_LEFT_X, -1.0], &"move_right": [JOY_AXIS_LEFT_X, 1.0],
	&"move_forward": [JOY_AXIS_LEFT_Y, -1.0], &"move_back": [JOY_AXIS_LEFT_Y, 1.0],
}
## Wie eine Taste auf dem Gamepad heißt.
const CAPS := {"WASD": "LS", "E": "X", "U": "≡", "Esc": "B", "Enter": "A", "Leertaste": "A", "R": "RB", "F": "LB",
		"1": "←", "2": "↑", "3": "→", "V": "Y", "Tab": "View", "H": "L3", "F1": "R3", "Mausrad": "LT RT"}
const DEADZONE := 0.18
const LOOK_SPEED := Vector2(3.0, 2.0)
## Zeigertempo in Bildhöhen je Sekunde.
const POINTER_SPEED := 1.3
const ZOOM_STEP := 0.16
## Kennzeichnet Mausereignisse, die von hier stammen.
const OWN := 77

## Wurde zuletzt das Gamepad benutzt?
static var active := false
static var device := 0

var _player: Player
var _pointer := Vector2.ZERO
var _warped := -1000
var _zoom_wait := 0.0
## Im Laden: Richtung, in die der linke Stick gerade zeigt, und wann er weiterspringt.
var _way := -1
var _way_wait := 0.0


func _init(player: Player) -> void:
	_player = player


func _ready() -> void:
	active = false
	# Auch das Pausenmenü lässt sich damit bedienen.
	process_mode = PROCESS_MODE_ALWAYS
	for action: StringName in BUTTONS:
		var event := InputEventJoypadButton.new()
		event.button_index = BUTTONS[action]
		_bind(action, event)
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
	return CAPS.get(key, key) if active else key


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
		elif event.button_index == JOY_BUTTON_B:
			_click(MOUSE_BUTTON_RIGHT, event.pressed)


func _process(delta: float) -> void:
	if not active:
		return
	var stick := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	var rig := _player.rig
	if _player.has_control():
		if stick != Vector2.ZERO:
			rig.look(stick * LOOK_SPEED * delta, 1.0)
	elif stick != Vector2.ZERO:
		_move_pointer(stick, delta)
	if _player.in_menu:
		_step_menu(delta)
		return
	if rig.is_plan():
		var turn := int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT))
		rig.plan_yaw += turn * 1.8 * delta
	_zoom_wait -= delta
	var pull := triggers()
	if absf(pull) < 0.3:
		_zoom_wait = 0.0
	elif _zoom_wait <= 0.0 and (rig.is_plan() or not _player.vehicle):
		_zoom_wait = ZOOM_STEP
		_player.zoom(-1 if pull > 0.0 else 1)


## Der linke Stick wirkt im Laden wie das Steuerkreuz, gehalten springt er weiter.
func _step_menu(delta: float) -> void:
	var stick := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	var way := -1
	if stick.length() > 0.25:
		if absf(stick.x) > absf(stick.y):
			way = JOY_BUTTON_DPAD_RIGHT if stick.x > 0.0 else JOY_BUTTON_DPAD_LEFT
		else:
			way = JOY_BUTTON_DPAD_DOWN if stick.y > 0.0 else JOY_BUTTON_DPAD_UP
	_way_wait -= delta
	if way != -1 and (way != _way or _way_wait <= 0.0):
		_way_wait = 0.4 if way != _way else 0.14
		for pressed: bool in [true, false]:
			var event := InputEventJoypadButton.new()
			event.device = device
			event.button_index = way as JoyButton
			event.pressed = pressed
			Input.parse_input_event(event)
	_way = way


func _move_pointer(stick: Vector2, delta: float) -> void:
	var view := get_viewport()
	var size := view.get_visible_rect().size
	if view.get_mouse_position().distance_to(_pointer) > 3.0:
		_pointer = view.get_mouse_position()
	_pointer = (_pointer + stick * size.y * POINTER_SPEED * delta).clamp(Vector2.ZERO, size - Vector2.ONE)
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
	for label: Label in get_tree().get_nodes_in_group("keycaps"):
		label.text = cap(label.get_meta("key"))
