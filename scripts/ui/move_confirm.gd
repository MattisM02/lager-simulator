class_name MoveConfirm
extends VBoxContainer
## Rückfrage vor dem Umzug, im Laden selbst: was verloren geht und was bleibt.
## Der Umzug lässt sich nicht zurücknehmen, deshalb steht "Abbrechen" vorn.

signal confirmed
signal cancelled

const PICTURE_SIZE := Vector2(676, 90)
const LOST: Array[String] = ["Dein ganzes Geld", "Halle, Lagerplätze, Fahrzeuge und Ware", "Alle übrigen Ausbauten", "Deine Lagerstufe"]

var _picture: TextureRect
var _title: Label
var _before: Label
var _after: Label
## Was mitkommt, und was es mit mehr Sternen noch gäbe.
## Was dort anders ist, siehe Variety.PLACES.
var _motto: Label
var _luggage: Label
var _later: Label
var _kept: VBoxContainer
## Heller Rahmen um den angewählten Knopf: [Abbrechen, Umziehen].
var _frames: Array[Panel] = []
var _going := false


func _init() -> void:
	visible = false
	alignment = ALIGNMENT_CENTER
	add_theme_constant_override("separation", 11)
	# Die Karte schneidet dem Foto runde Ecken.
	var mask := Panel.new()
	mask.add_theme_stylebox_override("panel", Ui.box(Color.WHITE))
	mask.clip_children = CLIP_CHILDREN_ONLY
	mask.custom_minimum_size = PICTURE_SIZE
	mask.size_flags_horizontal = SIZE_SHRINK_CENTER
	add_child(mask)
	_picture = TextureRect.new()
	_picture.set_anchors_preset(PRESET_FULL_RECT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mask.add_child(_picture)
	_title = Ui.label(self, Ui.HEADLINE, Ui.TEXT, Ui.BOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_motto = Ui.label(self, Ui.BODY, Ui.ACCENT, Ui.BOLD)
	_motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gain := Ui.row(self, 12)
	gain.alignment = BoxContainer.ALIGNMENT_CENTER
	Ui.label(gain, Ui.TITLE, Ui.MUTED).text = "Erlös durch Sterne"
	_before = Ui.label(gain, Ui.TITLE, Ui.TEXT, Ui.BOLD)
	Ui.label(gain, Ui.TITLE, Ui.MUTED).text = "→"
	_after = Ui.label(gain, Ui.TITLE, Ui.MONEY, Ui.BOLD)
	var sides := Ui.row(self, 16)
	sides.alignment = BoxContainer.ALIGNMENT_CENTER
	var lost := _side(sides, "Das geht verloren", Ui.BAD)
	for line in LOST:
		Ui.label(lost).text = line
	_kept = _side(sides, "Das bleibt", Ui.MONEY)
	_luggage = Ui.label(self, Ui.BODY, Ui.ACCENT, Ui.BOLD)
	_later = Ui.label(self, Ui.SMALL, Ui.MUTED)
	for line: Label in [_luggage, _later]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.clip_text = true
	var caption := Ui.caption(self, "Das lässt sich nicht rückgängig machen", Ui.BAD)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var buttons := Ui.row(self, 16)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	var stay := _button(buttons, "Abbrechen", false)
	stay.pressed.connect(cancelled.emit)
	stay.mouse_entered.connect(choose.bind(false))
	var go := _button(buttons, "Jetzt umziehen", true)
	go.pressed.connect(confirmed.emit)
	go.mouse_entered.connect(choose.bind(true))


func choose(going: bool) -> void:
	_going = going
	_frames[0].visible = not going
	_frames[1].visible = going


func press() -> void:
	if _going:
		confirmed.emit()
	else:
		cancelled.emit()


func show_move(progress: Progress) -> void:
	# Wer nur weiterdrückt, zieht nicht aus Versehen um.
	choose(false)
	_title.text = tr("Umziehen zum Standort %s?") % Site.title(progress.site + 1)
	for old in _kept.get_children().slice(1):
		_kept.remove_child(old)
		old.queue_free()
	var ahead := progress.stars_ahead()
	_picture.texture = Site.picture(progress.site + 1)
	_before.text = Site.star_gain(progress.stars)
	_after.text = Site.star_gain(progress.stars + ahead)
	_motto.text = Variety.place(&"motto", "", progress.site + 1)
	_motto.visible = _motto.text != ""
	_luggage.text = tr("Kommt mit: %s") % Progress.luggage_text(progress.stars + ahead)
	_later.text = Progress.next_luggage(progress.stars + ahead)
	for line: String in [
			tr_n("Deine Sterne: %d, dazu %d neuer", "Deine Sterne: %d, dazu %d neue", ahead) % [progress.stars, ahead],
			tr("Je Stern +%d %% Erlös, für immer") % roundi(Progress.STAR_BONUS * 100.0),
			"Erreichte Ziele"]:
		Ui.label(_kept).text = line
	visible = true


func _side(parent: Control, title: String, color: Color) -> VBoxContainer:
	var card := Ui.panel(parent, Ui.box(Color(color, 0.08), Ui.RADIUS, 16, Color(color, 0.5)))
	card.custom_minimum_size = Vector2(330, 0)
	var lines := Ui.column(card, 6)
	Ui.caption(lines, title, color)
	return lines


func _button(parent: Control, text: String, strong: bool) -> Button:
	var result := Button.new()
	result.text = text
	result.focus_mode = FOCUS_NONE
	result.custom_minimum_size = Vector2(220, 46)
	result.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	result.add_theme_font_size_override("font_size", Ui.TITLE)
	if strong:
		Ui.dress(result, true)
	parent.add_child(result)
	var frame := Panel.new()
	var look := Ui.box(Color.TRANSPARENT, Ui.RADIUS_SMALL + 4, 0, Color.WHITE, 2)
	look.set_expand_margin_all(5)
	frame.add_theme_stylebox_override("panel", look)
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(PRESET_FULL_RECT)
	result.add_child(frame)
	_frames.append(frame)
	return result
