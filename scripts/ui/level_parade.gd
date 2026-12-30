class_name LevelParade
extends Control
## Die Stufen des Tages, eine nach der anderen: vor der Heimfahrt, ohne Fahrt vor der Tagesbilanz. Am Ende steht, was ab
## morgen neu ist. Einmal drücken springt dorthin, noch einmal schließt.

signal stepped
signal finished

## So lange steht eine Stufe höchstens; bei vielen geht es schneller.
const EACH := 1.6
const SHORTEST := 0.4
const ALL := 5.0
## So lange bleibt die Zusammenfassung stehen, wenn niemand drückt.
const REST := 7.0
## Der Druck, mit dem man eingestiegen ist, zählt noch nicht.
const PATIENCE := 0.35
const MOST_SIGNS := 4

var is_over := false
var _feast := {}
## Was gerade steht: Platz in feast.steps, danach die Zusammenfassung.
var _at := -1
var _time := 0.0
var _left := 0.0
var _caption: Label
var _badge: Glyph
var _title: Label
var _signs: HBoxContainer
var _reward: Label
var _tween: Tween


func _init(feast: Dictionary) -> void:
	name = "LevelParade"
	_feast = feast
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var card := Ui.panel(middle, Ui.glass(24, Ui.ACCENT))
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.custom_minimum_size.x = 340
	var lines := Ui.column(card, 12)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	_badge = Glyph.new(&"stufe", 104)
	_badge.pivot_offset = Vector2(52, 52)
	_badge.size_flags_horizontal = SIZE_SHRINK_CENTER
	lines.add_child(_badge)
	_title = Ui.label(lines, Ui.TITLE, Ui.TEXT, Ui.BOLD)
	_reward = Ui.label(lines, Ui.BODY, Ui.MONEY, Ui.BOLD)
	_caption = Ui.label(lines, Ui.SMALL, Ui.ACCENT, Ui.BOLD)
	for line: Label in [_title, _reward, _caption]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_signs = Ui.row(lines, 14)
	_signs.alignment = BoxContainer.ALIGNMENT_CENTER
	# Der Platz bleibt, damit die Karte zwischen den Stufen nicht springt.
	_signs.custom_minimum_size.y = 34


func _ready() -> void:
	_go_on()


func _process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		_go_on()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press()


## Zeigt gleich alles; steht schon alles da, geht es weiter.
func press() -> void:
	if is_over or _time < PATIENCE:
		return
	_time = 0.0
	if _at < _feast.steps.size():
		_at = _feast.steps.size() - 1
	_go_on()


## So lange steht eine von so vielen Stufen.
static func pace(steps: int) -> float:
	return clampf(ALL / maxi(steps, 1), SHORTEST, EACH)


func _go_on() -> void:
	if is_over:
		return
	_at += 1
	var steps: Array = _feast.steps
	if _at > steps.size():
		is_over = true
		finished.emit()
		return
	var whole := _at == steps.size()
	var step: Dictionary = steps[mini(_at, steps.size() - 1)]
	_left = REST if whole else pace(steps.size())
	_badge.text = str(step.level)
	# Die Zusammenfassung zählt den ganzen Abend, der Aufschlag darunter also auch.
	_title.text = tr("Lagerstufe %d → %d") % [int(steps[0].level) - 1, step.level] if whole and steps.size() > 1 else tr("Lagerstufe %d") % step.level
	var rise := steps.size() if whole else 1
	_reward.text = (tr("Heute +%d %% Erlös") if rise > 1 else tr("+%d %% Erlös")) % roundi(rise * Progress.LEVEL_BONUS * 100.0)
	var ids: Array = []
	if whole:
		for one: Dictionary in steps:
			ids.append_array(one.signs)
	else:
		ids = step.signs
	_show_signs(ids)
	_caption.text = "Neu ab morgen" if ids else ""
	if not whole:
		stepped.emit()
	if _tween:
		_tween.kill()
	_badge.scale = Vector2.ONE
	if not whole:
		_badge.scale = Vector2.ONE * 1.45
		_tween = create_tween()
		_tween.tween_property(_badge, "scale", Vector2.ONE, minf(_left * 0.7, 0.5)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_signs(ids: Array) -> void:
	for old in _signs.get_children():
		_signs.remove_child(old)
		old.queue_free()
	var shown: Array[StringName] = []
	for id: StringName in ids:
		var sign := sign_of(id)
		if sign not in shown:
			shown.append(sign)
	for sign in shown.slice(0, MOST_SIGNS):
		_signs.add_child(Glyph.new(sign, 32, Ui.TEXT))
	if shown.size() > MOST_SIGNS:
		var more := Ui.label(_signs, Ui.BODY, Ui.MUTED, Ui.BOLD)
		more.text = "+%d" % (shown.size() - MOST_SIGNS)
		more.size_flags_vertical = SIZE_SHRINK_CENTER


## Dasselbe Zeichen wie im Ausbau, auf dem Hallenplan und beim Personal.
static func sign_of(id: StringName) -> StringName:
	if Progress.UPGRADES.has(id):
		return id
	if Balance.ZONES.has(id):
		for area: Dictionary in HallPage.AREAS.values():
			if area.zone == id:
				return area.sign
	return StaffPage.SIGNS[StaffPage.ROLES.get(id, &"kommissionierer")]
