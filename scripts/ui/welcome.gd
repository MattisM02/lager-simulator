class_name Welcome
extends Control
## Nach dem Laden: was das Personal verdient hat, während niemand da war.

signal proceeded

var _text: Label
var _amount: Label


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
	var go := Button.new()
	go.focus_mode = FOCUS_NONE
	go.custom_minimum_size = Vector2(220, 46)
	go.size_flags_horizontal = SIZE_SHRINK_CENTER
	go.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Ui.dress(go, true)
	go.pressed.connect(proceed)
	rows.add_child(go)
	var line := Ui.row(go)
	line.set_anchors_and_offsets_preset(PRESET_CENTER)
	line.grow_horizontal = GROW_DIRECTION_BOTH
	line.grow_vertical = GROW_DIRECTION_BOTH
	Ui.label(line, Ui.TITLE, Ui.INK, Ui.BOLD).text = "Weiter"
	Ui.key(line, "Enter", Ui.SMALL, true)


## `away` wie Game.away: {seconds, amount}.
func open(away: Dictionary) -> void:
	_text.text = "Du warst %s weg. Dein Personal hat in der Zeit weiter Aufträge verladen." % Ui.duration(away.seconds)
	_amount.text = "+" + Ui.euro(away.amount)
	visible = true


func proceed() -> void:
	visible = false
	proceeded.emit()
