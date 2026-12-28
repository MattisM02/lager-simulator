class_name Welcome
extends Control
## Nach dem Laden: was das Personal verdient hat, während niemand da war.

## spend: Es geht gleich weiter zu den Ausbauten.
signal proceeded(spend: bool)

const COUNT_TIME := 1.2

var _text: Label
var _amount: Label
var _rate: Label
var _shift: Meter
var _shift_text: Label
var _spend: Button
var _count: Tween
var _away := {}


func _init() -> void:
	visible = false
	set_anchors_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.015, 0.03, 0.6)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var style := Ui.glass(28, Color(Ui.ACCENT, 0.6))
	style.bg_color = Ui.SOLID
	style.shadow_size = 28
	var rows := Ui.column(Ui.panel(middle, style), 6)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	var caption := Ui.caption(rows, "Willkommen zurück", Ui.ACCENT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title := Ui.label(rows, Ui.HEADLINE, Ui.TEXT, Ui.BOLD)
	title.text = "Dein Lager lief weiter"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text = Ui.label(rows, Ui.BODY, Ui.MUTED)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 380
	var sum := Ui.row(rows, 10)
	sum.alignment = BoxContainer.ALIGNMENT_CENTER
	sum.add_child(Glyph.new(&"muenze", 40))
	_amount = Ui.label(sum, Ui.HERO, Ui.MONEY, Ui.BOLD)
	_rate = Ui.label(rows, Ui.SMALL, Ui.MUTED)
	_rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var shift := Ui.row(rows, 10)
	_shift = Meter.new(6, Ui.MONEY)
	shift.add_child(_shift)
	_shift_text = Ui.label(shift, Ui.SMALL, Ui.MUTED)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	rows.add_child(gap)
	var buttons := Ui.row(rows, 10)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_spend = _button(buttons, "Ausbauten", "U", false)
	_spend.pressed.connect(proceed.bind(true))
	_button(buttons, "Weiter", "Enter", true).pressed.connect(proceed)


func _button(parent: Node, text: String, key: String, strong: bool) -> Button:
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(196, 46)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Ui.dress(button, strong)
	parent.add_child(button)
	var line := Ui.row(button)
	line.set_anchors_and_offsets_preset(PRESET_CENTER)
	line.grow_horizontal = GROW_DIRECTION_BOTH
	line.grow_vertical = GROW_DIRECTION_BOTH
	Ui.label(line, Ui.TITLE, Ui.INK if strong else Ui.TEXT, Ui.BOLD).text = text
	Ui.key(line, key, Ui.SMALL, strong)
	return button


## `away` wie Game.away: {gone, seconds, amount}. offers: wie viele Ausbauten damit kaufbar sind.
func open(away: Dictionary, offers: int) -> void:
	var full: bool = away.seconds >= Game.MAX_AWAY
	_text.text = tr("Du warst %s weg.") % Ui.duration(away.gone) + " " + (tr("Dein Personal hat die ersten %d\u00a0Stunden davon weitergearbeitet.") % (Game.MAX_AWAY / 3600)
			if full else tr("Dein Personal hat in der Zeit weiter Aufträge verladen."))
	_rate.text = "Ohne dich arbeitet das Lager mit halber Kraft."
	_shift_text.text = "Schicht voll" if full else tr("%s von %d Std.") % [Ui.duration(away.seconds), Game.MAX_AWAY / 3600]
	_spend.visible = offers > 0
	visible = true
	_away = away
	_count = null
	# Der Platz für den vollen Betrag steht von Anfang an, sonst wächst die Karte beim Zählen.
	_amount.custom_minimum_size.x = 0.0
	_show_amount(away.amount)
	_amount.custom_minimum_size.x = _amount.get_combined_minimum_size().x
	_show_amount(0.0)


## Zählt den Betrag einmal hoch, sobald man die Karte auch sieht.
func count_up() -> void:
	if _count:
		return
	_shift.show_value(_away.seconds / Game.MAX_AWAY)
	_count = create_tween()
	_count.tween_method(_show_amount, 0.0, float(_away.amount), COUNT_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _show_amount(value: float) -> void:
	_amount.text = "+" + Ui.euro(roundi(value))


## spend: gleich weiter zu den Ausbauten.
func proceed(spend := false) -> void:
	if _count:
		_count.kill()
	visible = false
	proceeded.emit(spend)
