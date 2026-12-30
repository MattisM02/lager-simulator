class_name EveningView
extends Control
## Feierabend am Auto: Der Motor springt an, das Bild wird weich, davor zählt erst das Geld des Tages hoch, dann füllt
## sich die Lagerstufe. Gebucht und gespeichert ist da schon alles (Day._settle), hier wird nur gezeigt.
## Einmal drücken zeigt gleich alles, noch einmal geht zum nächsten Tag. Von selbst geht es nie weiter.
## Zeiten und Stärke stehen in Balance unter „Feierabend am Auto“.

## Ein Ton aus Sounds ist fällig.
signal rang(id: StringName)
signal finished

const BLUR := preload("res://assets/shaders/evening_blur.gdshader")
## Der Druck, mit dem man eingestiegen ist, zählt noch nicht.
const PATIENCE := 0.35
const MOST_SIGNS := 4
const CARD := 340.0
const HIGH := 330.0

## Steht alles da?
var is_done := false

var _result := {}
var _steps: Array = []
var _time := 0.0
var _closed := false
var _look := ShaderMaterial.new()
var _tween: Tween
var _pop: Tween
var _middle: VBoxContainer
var _money: PanelContainer
var _sum: Label
var _trend: Label
var _facts: Array[Label] = []
## Woraus die Summe besteht: Zeichen und Betrag, eine kleine Zeile.
var _parts: HBoxContainer
var _rise: PanelContainer
var _badge: Glyph
var _title: Label
var _reward: Label
var _bar: Meter
var _caption: Label
var _signs: HBoxContainer
var _button: Button
var _button_text: Label
var _cap: KeyCap


func _init(result: Dictionary) -> void:
	name = "EveningView"
	_result = result
	_steps = result.rise.steps
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	_look.shader = BLUR
	_look.set_shader_parameter("reach", Balance.EVENING_SOFT)
	_look.set_shader_parameter("dark", Balance.EVENING_DARK)
	_look.set_shader_parameter("amount", 0.0)
	veil.material = _look
	add_child(veil)
	_middle = Ui.column(self, 16)
	_middle.mouse_filter = MOUSE_FILTER_IGNORE
	var cards := Ui.row(_middle, 16)
	_build_money(cards)
	_build_rise(cards)
	_build_button()
	resized.connect(_fit)
	_middle.minimum_size_changed.connect(_fit)


func _ready() -> void:
	_fill_money()
	_show_level(result_level(), result_part())
	_money.modulate.a = 0.0
	_rise.modulate.a = 0.0
	_fit()
	_play()


func _process(delta: float) -> void:
	_time += delta


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press()


## Der Tag, der hier zu Ende geht. Beim Gast kann der Host schon weiter sein.
func number() -> int:
	return _result.number


func result_level() -> int:
	return _result.rise.level


func result_part() -> float:
	return _result.rise.from


## Was der Tag unterm Strich gebracht hat: Einnahmen ohne Lohn und verlorene Wette. Einkäufe zählen nicht mit.
static func net(result: Dictionary) -> int:
	return result.earned - result.get("wages", 0) + mini(result.get("bet", {}).get("pay", 0), 0)


## Zeigt gleich alles; steht schon alles da, geht es weiter.
func press() -> void:
	if _closed or _time < PATIENCE:
		return
	_time = 0.0
	if not is_done:
		_finish()
		return
	_closed = true
	finished.emit()


## So lange dauert eine von so vielen Stufen.
static func pace(steps: int) -> float:
	return clampf(Balance.EVENING_LEVELS / maxi(steps, 1), Balance.EVENING_LEVEL.x, Balance.EVENING_LEVEL.y)


# --- Ablauf -------------------------------------------------------------------------------------


func _play() -> void:
	var sum := net(_result)
	_tween = create_tween()
	# Erst springt der Motor an, dann wird das Bild weich.
	_tween.tween_interval(Balance.EVENING_SOUNDS[&"car_start"])
	_tween.tween_method(_blur, 0.0, 1.0, Balance.EVENING_FADE).set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(Balance.EVENING_WAIT)
	_tween.tween_property(_money, "modulate:a", 1.0, 0.25)
	if sum != 0:
		_tween.tween_method(func(value: float) -> void: _show_sum(roundi(value)), 0.0, float(sum), Balance.EVENING_COUNT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_callback(rang.emit.bind(&"payout" if sum > 0 else &"payout_less"))
	_tween.tween_property(_parts, "modulate:a", 1.0, 0.25)
	_tween.tween_interval(Balance.EVENING_BETWEEN)
	_tween.tween_property(_rise, "modulate:a", 1.0, 0.25)
	var each := pace(_steps.size())
	var from := result_part()
	for step: Dictionary in _steps:
		_tween.tween_property(_bar, "shown", 1.0, each * 0.45).from(from).set_trans(Tween.TRANS_SINE)
		_tween.tween_callback(_reach.bind(step))
		_tween.tween_interval(each * 0.55)
		from = 0.0
	_tween.tween_property(_bar, "shown", _result.rise.to, Balance.EVENING_REST).from(from).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_finish)


func _blur(amount: float) -> void:
	_look.set_shader_parameter("amount", amount)


func _reach(step: Dictionary) -> void:
	_show_level(step.level, 0.0)
	_show_gain(1, step.signs)
	rang.emit(&"level")
	if _pop:
		_pop.kill()
	_badge.scale = Vector2.ONE * 1.4
	_pop = create_tween()
	_pop.tween_property(_badge, "scale", Vector2.ONE, minf(pace(_steps.size()) * 0.5, 0.45)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Der letzte Stand, ob von selbst erreicht oder abgekürzt.
func _finish() -> void:
	if is_done:
		return
	is_done = true
	_tween.kill()
	_blur(1.0)
	var skipped := not _steps.is_empty() and _badge.text != str(_steps[-1].level)
	_show_sum(net(_result))
	for part: Control in [_money, _parts, _rise]:
		part.modulate.a = 1.0
	if _steps:
		_show_level(_steps[-1].level, _result.rise.to)
		if _steps.size() > 1:
			_title.text = tr("Lagerstufe %d → %d") % [result_level(), _steps[-1].level]
		var ids: Array = []
		for step: Dictionary in _steps:
			ids.append_array(step.signs)
		_show_gain(_steps.size(), ids)
	else:
		_show_level(result_level(), _result.rise.to)
	if skipped:
		rang.emit(&"level")
	_dress_button()


# --- Geld ---------------------------------------------------------------------------------------


func _card(parent: Node) -> Array:
	var card := Ui.panel(parent, Ui.glass(24))
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(CARD, HIGH)
	var lines := Ui.column(card, 12)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	return [card, lines]


func _line(parent: Node, size: int, color: Color) -> Label:
	var label := Ui.label(parent, size, color, Ui.BOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _build_money(cards: Control) -> void:
	var made := _card(cards)
	_money = made[0]
	var lines: VBoxContainer = made[1]
	Ui.caption(lines, (tr("Tag %d geschafft") % _result.number).to_upper()).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sum = _line(lines, Ui.BANNER, Ui.MONEY)
	_trend = _line(lines, Ui.SMALL, Ui.MUTED)
	_parts = Ui.row(lines, 14)
	_parts.alignment = BoxContainer.ALIGNMENT_CENTER
	_parts.modulate.a = 0.0
	var facts := Ui.row(lines, 10)
	for text: String in ["Aufträge", "Selbst", "Kisten"]:
		var box := Ui.panel(facts, Ui.box(Ui.RAISED, Ui.RADIUS_SMALL, 10))
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		box.mouse_filter = MOUSE_FILTER_IGNORE
		var cell := Ui.column(box, 0)
		_facts.append(_line(cell, Ui.TITLE, Ui.TEXT))
		var under := Ui.label(cell, Ui.SMALL, Ui.MUTED)
		under.text = text
		under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _fill_money() -> void:
	_show_sum(0)
	var amounts := [_result.shipped, _result.own, _result.crates]
	for i in _facts.size():
		_facts[i].text = Ui.number(amounts[i])
	var before: int = _result.before.get("net", 0)
	var now := net(_result)
	_trend.visible = before > 0 and now > 0
	if _trend.visible:
		var change := roundi((float(now) / before - 1.0) * 100.0)
		_trend.text = tr("%s%d %% zu gestern") % ["+" if change >= 0 else "−", absi(change)]
		Ui.tint(_trend, Ui.MONEY if change >= 0 else Ui.BAD)
	var goal: Dictionary = _result.get("goal", {})
	if goal:
		_part(Briefing.FOCUS[goal.focus].sign if goal.done >= goal.target else &"ziel", goal.bonus if goal.done >= goal.target else 0, "verfehlt" if goal.done < goal.target else "")
	var record: Dictionary = _result.get("record", {})
	if record.get("pay", 0) > 0:
		_part(&"stern", record.pay)
	var bet: Dictionary = _result.get("bet", {})
	if bet:
		_part(&"worte", bet.pay)
	if _result.get("wages", 0) > 0:
		_part(&"personal", -_result.wages)
	_parts.visible = _parts.get_child_count() > 0


## Ein Posten: Zeichen und Betrag, oder ein Wort dafür.
func _part(sign: StringName, amount: int, word := "") -> void:
	var row := Ui.row(_parts, 5)
	var glyph := Glyph.new(sign, 18, Ui.TEXT if word == "" else Ui.MUTED)
	glyph.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(glyph)
	var label := Ui.label(row, Ui.SMALL, Ui.MUTED if word else Ui.BAD if amount < 0 else Ui.MONEY, Ui.BOLD)
	label.text = word if word else signed(amount)


func _show_sum(value: int) -> void:
	_sum.text = signed(value)
	Ui.tint(_sum, Ui.MONEY if value > 0 else Ui.BAD if value < 0 else Ui.TEXT)


static func signed(value: int) -> String:
	return ("+" if value > 0 else "−" if value < 0 else "") + Ui.euro(absi(value))


# --- Lagerstufe ---------------------------------------------------------------------------------


func _build_rise(cards: Control) -> void:
	var made := _card(cards)
	_rise = made[0]
	var lines: VBoxContainer = made[1]
	_badge = Glyph.new(&"stufe", 104)
	_badge.pivot_offset = Vector2(52, 52)
	_badge.size_flags_horizontal = SIZE_SHRINK_CENTER
	lines.add_child(_badge)
	_title = _line(lines, Ui.TITLE, Ui.TEXT)
	_bar = Meter.new(8)
	lines.add_child(_bar)
	_reward = _line(lines, Ui.BODY, Ui.MONEY)
	_caption = _line(lines, Ui.SMALL, Ui.ACCENT)
	_signs = Ui.row(lines, 14)
	_signs.alignment = BoxContainer.ALIGNMENT_CENTER
	if _steps:
		# Der Platz bleibt, damit zwischen den Stufen nichts springt.
		_reward.text = " "
		_caption.text = " "
		_signs.custom_minimum_size.y = 34
	else:
		for line: Control in [_reward, _caption, _signs]:
			line.hide()


func _show_level(level: int, part: float) -> void:
	_badge.text = str(level)
	_title.text = tr("Lagerstufe %d") % level
	_bar.shown = part


func _show_gain(steps: int, ids: Array) -> void:
	_reward.text = (tr("Heute +%d %% Erlös") if steps > 1 else tr("+%d %% Erlös")) % roundi(steps * Progress.LEVEL_BONUS * 100.0)
	_caption.text = "Neu ab morgen" if ids else " "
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


# --- Knopf und Platz ----------------------------------------------------------------------------


func _build_button() -> void:
	_button = Button.new()
	_button.focus_mode = FOCUS_NONE
	_button.custom_minimum_size = Vector2(260, 44)
	_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_button.pressed.connect(press)
	_middle.add_child(_button)
	var row := Ui.row(_button, 9)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_preset(PRESET_FULL_RECT)
	_cap = Ui.key(row, "skip_way")
	_button_text = Ui.label(row, Ui.BODY, Ui.TEXT, Ui.BOLD)
	for part: Control in row.get_children():
		part.size_flags_vertical = SIZE_SHRINK_CENTER
		part.mouse_filter = MOUSE_FILTER_IGNORE
	row.mouse_filter = MOUSE_FILTER_IGNORE
	_dress_button()


func _dress_button() -> void:
	Ui.dress(_button, is_done)
	if is_done:
		_cap.flat = Ui.INK
	_button_text.text = "Nächster Tag" if is_done else "Überspringen"
	Ui.tint(_button_text, Ui.INK if is_done else Ui.TEXT)


## Mitten im Bild; im engen Bild als Ganzes kleiner.
func _fit() -> void:
	var need := _middle.get_combined_minimum_size()
	_middle.size = need
	Ui.shrink(_middle, need, size - Vector2.ONE * Ui.MARGIN * 2.0)
	_middle.position = ((size - need * _middle.scale) / 2.0).round()
