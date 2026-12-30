class_name Keymap
extends Object
## Welche Taste was tut. Vorgabe sind die Aktionen im Projekt und die Knöpfe in Pad.BUTTONS; der Spieler kann beides ändern.
## Eine neue Aktion im Projekt erscheint von selbst in der Steuerung. Ohne Eintrag in ACTIONS steht sie unter „Anzeige“.
## Was geändert ist, liegt bei den Einstellungen (siehe Settings), nie im Spielstand.

## Gerät: Tastatur und Maus zusammen oder Gamepad.
enum {BOARD, PAD}

## Wo eine Aktion gilt. Dieselbe Taste darf zweimal vorkommen, wenn sich die Orte nicht überschneiden.
const FOOT := 1
## Fahrzeuge mit Gabel und die Scheuersaugmaschine; RIDE ist beides.
const LIFT := 2
const SCRUB := 8
const RIDE := LIFT | SCRUB
const PLAN := 4
## Morgens bis zur Stempeluhr und abends zum Auto. Halten kürzt ab, Antippen bleibt beim Springen.
const WAY := 16
const PLACES := {FOOT: "zu Fuß", RIDE: "im Fahrzeug", LIFT: "mit Gabel", SCRUB: "auf der Scheuersaugmaschine", PLAN: "in der Planung", WAY: "auf dem Weg zur Schicht"}

const GROUPS := [&"gehen", &"packen", &"gabel", &"planung", &"anzeige"]
const GROUP_NAMES := {&"gehen": "Gehen und fahren", &"packen": "Packen", &"gabel": "Gabel", &"planung": "Planung", &"anzeige": "Anzeige"}
## Aktion -> [Gruppe, Name, Zeichen, wo sie gilt]
const ACTIONS := {
	&"move_forward": [&"gehen", "Vorwärts", &"hoch", FOOT | RIDE | PLAN],
	&"move_left": [&"gehen", "Links", &"links", FOOT | RIDE | PLAN],
	&"move_back": [&"gehen", "Rückwärts", &"runter", FOOT | RIDE | PLAN],
	&"move_right": [&"gehen", "Rechts", &"rechts", FOOT | RIDE | PLAN],
	&"sprint": [&"gehen", "Rennen", &"schuhe", FOOT],
	&"crouch": [&"gehen", "Ducken, rutschen", &"senken", FOOT],
	&"jump": [&"gehen", "Springen / Bremse", &"bremse", FOOT | RIDE],
	&"skip_way": [&"gehen", "Abkürzen", &"antrieb", WAY],
	&"horn": [&"gehen", "Hupe", &"hupe", RIDE],
	&"interact": [&"packen", "Greifen, einsteigen", &"hand", FOOT | RIDE],
	&"put_down": [&"packen", "Kiste abstellen", &"abstellen", FOOT],
	&"throw": [&"packen", "Kiste werfen", &"wurf", FOOT],
	&"call_jack": [&"packen", "Ameise rufen", &"ruf", FOOT],
	&"turn_pack": [&"packen", "Ware drehen", &"drehen", FOOT],
	&"take_back": [&"packen", "Wieder nehmen", &"hand", FOOT],
	&"toggle_guide": [&"packen", "Wegweiser", &"ziel", FOOT | RIDE | PLAN],
	&"toggle_shop": [&"packen", "Ausbauten", &"einkaeufer", FOOT | RIDE | PLAN],
	&"quick_buy": [&"packen", "Schnell kaufen", &"antrieb", FOOT | RIDE | PLAN],
	&"fork_up": [&"gabel", "Heben", &"hydraulik", LIFT],
	&"fork_down": [&"gabel", "Senken", &"senken", LIFT],
	&"scrub": [&"gabel", "Bürsten", &"buersten", SCRUB],
	&"fork_level_1": [&"gabel", "Ebene 1", &"ebene1", LIFT],
	&"fork_level_2": [&"gabel", "Ebene 2", &"ebene2", LIFT],
	&"fork_level_3": [&"gabel", "Ebene 3", &"ebene3", LIFT],
	&"fork_level_4": [&"gabel", "Ebene 4", &"ebene4", LIFT],
	&"fork_level_5": [&"gabel", "Ebene 5", &"ebene5", LIFT],
	&"toggle_plan": [&"planung", "Planung", &"fach", FOOT | RIDE | PLAN],
	&"center_view": [&"planung", "Zur Figur", &"ziel", PLAN],
	&"turn_object": [&"planung", "Objekt drehen", &"drehen", PLAN],
	&"rotate_right": [&"planung", "Blick rechtsrum", &"rechtsrum", PLAN],
	&"rotate_left": [&"planung", "Blick linksrum", &"linksrum", PLAN],
	&"take_advice": [&"planung", "Rat annehmen", &"haken", PLAN],
	&"toggle_view": [&"anzeige", "Ansicht", &"auge", FOOT | RIDE],
	&"toggle_help": [&"anzeige", "Hinweise in Worten", &"worte", FOOT | RIDE | PLAN],
	&"toggle_sound": [&"anzeige", "Ton", &"ton", FOOT | RIDE | PLAN],
	&"cycle_quality": [&"anzeige", "Grafik", &"stern", FOOT | RIDE | PLAN],
}
## Dürfen auf derselben Taste liegen: Das eine geht nur mit Ware in der Hand, das andere nur ohne.
const PAIRED: Array[StringName] = [&"turn_pack", &"take_back"]
## Hier steht, dass die Datei beide schon getrennt kennt.
const STATE := "belegung"
## Kein Knopf zum Umbelegen: Der Klick holt die Maus zurück ins Spiel.
const HIDDEN := [&"capture_mouse"]

## Feste Tasten. Mit Esc und B kommt man immer in die Pause und durch jedes Menü.
const FIXED_KEYS := {KEY_ESCAPE: "Pause", KEY_F11: "Vollbild", KEY_F12: "Foto"}
const FIXED_BUTTONS := {JOY_BUTTON_B: "Pause, zurück"}
## In der Planung klicken und wählen diese.
const PLAN_MOUSE := [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]
const PLAN_BUTTONS := [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
## Auf dem Gamepad fest: gehen mit dem Stick, den Blick der Planung drehen mit dem Steuerkreuz.
const NOT_ON_PAD := [&"move_forward", &"move_back", &"move_left", &"move_right", &"rotate_left", &"rotate_right"]

const NONE := 0
const NAMES := {KEY_SPACE: "Leertaste", KEY_SHIFT: "Umschalt", KEY_CTRL: "Strg", KEY_ALT: "Alt", KEY_TAB: "Tab", KEY_CAPSLOCK: "Feststell",
		KEY_BACKSPACE: "Rück", KEY_ENTER: "Enter", KEY_ESCAPE: "Esc", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→",
		KEY_INSERT: "Einfg", KEY_DELETE: "Entf", KEY_HOME: "Pos1", KEY_END: "Ende", KEY_PAGEUP: "Bild↑", KEY_PAGEDOWN: "Bild↓", KEY_MENU: "Menü",
		KEY_KP_ENTER: "Num Enter", KEY_KP_ADD: "Num +", KEY_KP_SUBTRACT: "Num -", KEY_KP_MULTIPLY: "Num *", KEY_KP_DIVIDE: "Num /", KEY_KP_PERIOD: "Num ,",
		KEY_NUMLOCK: "Num", KEY_PAUSE: "Untbr", KEY_SCROLLLOCK: "Rollen", KEY_PRINT: "Druck"}
const DEAD_KEYS := {KEY_QUOTELEFT: 94, KEY_EQUAL: 180}
const MOUSE_NAMES := {MOUSE_BUTTON_LEFT: "Maus L", MOUSE_BUTTON_RIGHT: "Maus R", MOUSE_BUTTON_MIDDLE: "Mausrad", MOUSE_BUTTON_XBUTTON1: "Maus 4", MOUSE_BUTTON_XBUTTON2: "Maus 5"}
const BUTTON_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "≡",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_DPAD_UP: "↑", JOY_BUTTON_DPAD_DOWN: "↓", JOY_BUTTON_DPAD_LEFT: "←", JOY_BUTTON_DPAD_RIGHT: "→",
		JOY_BUTTON_MISC1: "Share", JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2", JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4"}
const SECTIONS := ["tastatur", "gamepad"]

## Je Gerät: Aktion -> Taste, nur was von der Vorgabe abweicht. Tasten sind physical_keycode, Maustasten negativ,
## Knöpfe des Gamepads um eins erhöht, damit NONE frei bleibt.
static var _changed := [{}, {}]
## Vorgaben, einmal gelesen.
static var _defaults := []
## Nur für Tests: ein anderes Tastaturlayout, physische Taste -> Beschriftung.
static var layout := Callable()
static var _labels := {}


## Alle Aktionen, die der Spieler kennt, in der Reihenfolge der Steuerung.
static func actions(device := BOARD) -> Array[StringName]:
	var result: Array[StringName] = []
	for action: StringName in ACTIONS:
		if InputMap.has_action(action):
			result.append(action)
	for action in InputMap.get_actions():
		if not ACTIONS.has(action) and not action in HIDDEN and not String(action).begins_with("ui_") and ProjectSettings.has_setting("input/" + action):
			result.append(action)
	if device == PAD:
		return result.filter(func(action: StringName) -> bool: return not action in NOT_ON_PAD)
	return result


static func title(action: StringName) -> String:
	return Words.of(ACTIONS[action][1]) if ACTIONS.has(action) else String(action).capitalize()


static func group(action: StringName) -> StringName:
	return ACTIONS[action][0] if ACTIONS.has(action) else GROUPS[-1]


static func glyph_of(action: StringName) -> StringName:
	return ACTIONS[action][2] if ACTIONS.has(action) else &""


static func places(action: StringName, device := BOARD) -> int:
	# Mit dem Gamepad kauft in der Planung der Zeiger.
	if device == PAD and action == &"quick_buy":
		return FOOT | RIDE
	return ACTIONS[action][3] if ACTIONS.has(action) else FOOT | RIDE | PLAN


static func default_key(device: int, action: StringName) -> int:
	if _defaults.is_empty():
		_read_defaults()
	return _defaults[device].get(action, NONE)


static func key_of(device: int, action: StringName) -> int:
	return _changed[device].get(action, default_key(device, action))


static func on_key(device: int, key: int) -> Array[StringName]:
	return actions(device).filter(func(action: StringName) -> bool: return key != NONE and key_of(device, action) == key)


## Andere Aktionen, die dieselbe Taste am selben Ort haben.
static func clashes(device: int, action: StringName, key: int) -> Array[StringName]:
	return on_key(device, key).filter(func(other: StringName) -> bool: return other != action and _meet(device, action, other))


## Gelten beide am selben Ort und können sich also stören?
static func _meet(device: int, a: StringName, b: StringName) -> bool:
	return places(a, device) & places(b, device) != 0 and not (a in PAIRED and b in PAIRED)


static func is_changed(device: int) -> bool:
	return not _changed[device].is_empty()


## Warum die Taste nicht geht; leer, wenn sie geht.
static func refusal(device: int, action: StringName, key: int) -> String:
	if device == PAD:
		if FIXED_BUTTONS.has(key - 1) or key - 1 == JOY_BUTTON_GUIDE:
			return Words.of("%s ist fest") % key_name(device, key)
		if places(action, device) & PLAN and key - 1 in PLAN_BUTTONS:
			return Words.of("%s wird in der Planung gebraucht") % key_name(device, key)
		return ""
	if FIXED_KEYS.has(key) or key == KEY_META:
		return Words.of("%s ist fest") % key_name(device, key)
	if places(action, device) & PLAN and (-key in PLAN_MOUSE or key >= KEY_0 and key <= KEY_9):
		return Words.of("%s wird in der Planung gebraucht") % key_name(device, key)
	return ""


## Legt action auf key. Wer dort liegt und am selben Ort gilt, bekommt die alte Taste.
## Gibt zurück, was dabei gewandert ist: {done, moved: Array[StringName], why}.
static func assign(device: int, action: StringName, key: int) -> Dictionary:
	var why := refusal(device, action, key)
	if why:
		return {"done": false, "moved": [], "why": why}
	var old := key_of(device, action)
	if old == key:
		return {"done": true, "moved": [], "why": ""}
	var others := clashes(device, action, key)
	if not others.is_empty() and old == NONE:
		return {"done": false, "moved": [], "why": Words.of("%s gehört zu „%s“") % [key_name(device, key), title(others[0])]}
	var next := {action: key}
	for other in others:
		next[other] = old
	if not _fits(device, next):
		# Ein einfacher Tausch stieße an anderer Stelle an: Dann tauschen beide Tasten alles, was auf ihnen liegt.
		next = {}
		for each in on_key(device, old):
			next[each] = key
		for each in on_key(device, key):
			next[each] = old
		if not _fits(device, next):
			return {"done": false, "moved": [], "why": Words.of("%s gehört zu „%s“") % [key_name(device, key), title(others[0]) if others else title(action)]}
	for each: StringName in next:
		_put(device, each, next[each])
	apply()
	next.erase(action)
	return {"done": true, "moved": next.keys(), "why": ""}


## Bleibt nach diesen Änderungen jede Taste erlaubt und an jedem Ort eindeutig?
static func _fits(device: int, next: Dictionary) -> bool:
	for action: StringName in next:
		var key: int = next[action]
		if refusal(device, action, key):
			return false
		for other in actions(device):
			if other != action and next.get(other, key_of(device, other)) == key and _meet(device, action, other):
				return false
	return true


static func _put(device: int, action: StringName, key: int) -> void:
	if key == default_key(device, action):
		_changed[device].erase(action)
	else:
		_changed[device][action] = key


## Vorgabe für ein Gerät, das andere bleibt.
static func reset(device: int) -> void:
	_changed[device] = {}
	apply()


static func reset_all() -> void:
	_changed = [{}, {}]
	apply()


## Trägt die Belegung ein. Darf beliebig oft laufen.
static func apply() -> void:
	for device: int in [BOARD, PAD]:
		for action in actions(device):
			var wanted := event_for(device, key_of(device, action))
			var there := false
			for event in InputMap.action_get_events(action):
				if not _belongs(device, event):
					continue
				if wanted and key_from(event) == key_from(wanted) and not there:
					there = true
				else:
					InputMap.action_erase_event(action, event)
					# Wer die alte Taste noch hält, soll nicht hängen bleiben.
					Input.action_release(action)
			if wanted and not there:
				InputMap.action_add_event(action, wanted)
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		Pad.name_caps(tree)


static func event_for(device: int, key: int) -> InputEvent:
	if key == NONE:
		return null
	var result: InputEvent
	if device == PAD:
		result = InputEventJoypadButton.new()
		result.button_index = key - 1
	elif key < 0:
		result = InputEventMouseButton.new()
		result.button_index = -key
	else:
		result = InputEventKey.new()
		result.physical_keycode = key
	result.device = -1
	return result


## Die Taste eines Ereignisses, NONE wenn man sie nicht belegen kann.
static func key_from(event: InputEvent) -> int:
	if event is InputEventKey:
		return event.physical_keycode if event.physical_keycode else event.keycode
	if event is InputEventJoypadButton:
		return event.button_index + 1
	if event is InputEventMouseButton and MOUSE_NAMES.has(event.button_index):
		return -event.button_index
	return NONE


static func _belongs(device: int, event: InputEvent) -> bool:
	return event is InputEventJoypadButton if device == PAD else event is InputEventKey or event is InputEventMouseButton


## Kurze Beschriftung, wie sie auf der Taste steht. Buchstaben folgen dem Layout: Auf QWERTZ liegt Z, wo sonst Y ist.
static func key_name(device: int, key: int) -> String:
	if key == NONE:
		return "–"
	if device == PAD:
		return Words.of(BUTTON_NAMES[key - 1]) if BUTTON_NAMES.has(key - 1) else Words.of("Knopf %d") % key
	if key < 0:
		return Words.of(MOUSE_NAMES[-key]) if MOUSE_NAMES.has(-key) else Words.of("Maus %d") % -key
	if NAMES.has(key):
		return Words.of(NAMES[key])
	if key >= KEY_KP_0 and key <= KEY_KP_9:
		return Words.of("Num %d") % (key - KEY_KP_0)
	if layout.is_valid():
		return _label(key)
	if not _labels.has(key):
		_labels[key] = _label(key)
	return _labels[key]


## Wer die Tastatur umstellt, tut das meist in einem anderen Fenster.
static func forget_labels() -> void:
	_labels.clear()


## Fragt Windows. Das dauert manchmal mehrere Bilder lang, darum merkt sich key_name() die Antwort.
static func _label(key: int) -> String:
	var label := key
	if layout.is_valid():
		label = layout.call(key)
	elif DisplayServer.get_name() != "headless":
		label = DisplayServer.keyboard_get_label_from_physical(key as Key)
	# Zeichen, die erst mit dem nächsten Buchstaben erscheinen, nennt Windows nicht beim Namen.
	if label == key and DisplayServer.keyboard_get_layout_language(DisplayServer.keyboard_get_current_layout()).begins_with("de"):
		label = DEAD_KEYS.get(key, label)
	return char(label) if label > 32 and label < 256 else OS.get_keycode_string((label if label else key) as Key)


static func _read_defaults() -> void:
	_defaults = [{}, {}]
	for action in actions():
		for event: InputEvent in ProjectSettings.get_setting("input/" + action).events:
			if _belongs(BOARD, event):
				_defaults[BOARD][action] = key_from(event)
				break
		if Pad.BUTTONS.has(action):
			_defaults[PAD][action] = Pad.BUTTONS[action] + 1


## Unbekannte Aktionen aus der Datei gelten nicht. Verbotene Tasten auch nicht.
static func read(file: ConfigFile) -> void:
	_changed = [{}, {}]
	for device: int in [BOARD, PAD]:
		var known := actions(device)
		if not file.has_section(SECTIONS[device]):
			continue
		for name in file.get_section_keys(SECTIONS[device]):
			var key: Variant = file.get_value(SECTIONS[device], name)
			if StringName(name) in known and key is int and event_name_known(device, key) and refusal(device, name, key) == "":
				_put(device, name, key)
	if not file.has_section_key(STATE, "getrennt"):
		_split_turning()
	apply()


## Früher lag beides auf „Packung drehen“, ab Werk Q. Wer das umbelegt hat, behält seine Taste für beides; wer R zu Fuß
## anders belegt hat, dreht weiter mit Q.
static func _split_turning() -> void:
	for device: int in [BOARD, PAD]:
		if _changed[device].has(&"turn_pack"):
			_put(device, &"take_back", _changed[device][&"turn_pack"])
		elif not clashes(device, &"turn_pack", default_key(device, &"turn_pack")).is_empty():
			_put(device, &"turn_pack", default_key(device, &"take_back"))


static func event_name_known(device: int, key: int) -> bool:
	if device == PAD:
		return key >= 1 and key <= JOY_BUTTON_SDL_MAX
	return MOUSE_NAMES.has(-key) if key < 0 else key > 0 and OS.get_keycode_string(key as Key) != ""


static func write(file: ConfigFile) -> void:
	file.set_value(STATE, "getrennt", true)
	for device: int in [BOARD, PAD]:
		for action in actions(device):
			if _changed[device].has(action):
				file.set_value(SECTIONS[device], action, _changed[device][action])
			elif file.has_section_key(SECTIONS[device], action):
				file.erase_section_key(SECTIONS[device], action)
