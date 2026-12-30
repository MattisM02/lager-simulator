class_name MoveCard
extends PanelContainer
## Der Umzug im Laden: Neuanfang an einem neuen Standort, dafür Sterne, die bleiben.
## Der Knopf führt erst zur Rückfrage (MoveConfirm), nie direkt zum Umzug.

signal wanted

enum State { NONE, LOCKED, EARLY, READY }
const BUTTON_SIZE := Vector2(210, 38)

## Mit Tasten oder Maus angewählt, wie bei den Ausbaukarten.
var chosen := false:
	set(value):
		if value != chosen:
			chosen = value
			_dress()
var _state := State.NONE
var _body: HBoxContainer
var _glyph: Glyph
var _title: Label
var _stars: Label
var _text: Label
var _go: Button
## Weg zum nächsten Stern.
var _way: ProgressBar


func _init() -> void:
	_body = Ui.row(self, 12)
	var tile := Ui.panel(_body, Ui.box(Color(Ui.ACCENT, 0.14), 10, 8))
	tile.size_flags_vertical = SIZE_SHRINK_CENTER
	_glyph = Glyph.new(&"stern", 30)
	tile.add_child(_glyph)
	var lines := Ui.column(_body, 2)
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Ui.row(lines, 10)
	_title = Ui.label(top, Ui.BODY, Ui.TEXT, Ui.BOLD)
	_stars = Ui.label(top, Ui.SMALL, Ui.ACCENT, Ui.BOLD)
	_text = Ui.label(lines, Ui.SMALL, Ui.MUTED)
	_text.clip_text = true
	_way = ProgressBar.new()
	_way.show_percentage = false
	_way.max_value = 1.0
	_way.step = 0.0
	_way.custom_minimum_size.y = 5
	_way.mouse_filter = MOUSE_FILTER_IGNORE
	_way.add_theme_stylebox_override("background", Ui.box(Ui.EDGE, 2))
	_way.add_theme_stylebox_override("fill", Ui.box(Ui.ACCENT, 2))
	lines.add_child(_way)
	_go = Button.new()
	_go.focus_mode = FOCUS_NONE
	_go.disabled = true
	_go.custom_minimum_size = BUTTON_SIZE
	_go.size_flags_vertical = SIZE_SHRINK_CENTER
	_go.clip_text = true
	_go.add_theme_font_override("font", Ui.body_font(Ui.BOLD))
	_go.pressed.connect(wanted.emit)
	_body.add_child(_go)


## Tastatur und Gamepad: dasselbe wie ein Klick auf den Knopf.
func press() -> void:
	if _state == State.READY:
		wanted.emit()


func state() -> State:
	return _state


func refresh(progress: Progress) -> void:
	var now := State.READY if progress.can_move() else State.EARLY
	if progress.reached_level() < Progress.MOVE_LEVEL:
		now = State.LOCKED
	if now != _state:
		_state = now
		_dress()
	_title.text = tr("Umzug: neuer Standort %s") % Site.title(progress.site + 1)
	var have := tr_n("Du hast %d Stern", "Du hast %d Sterne", progress.stars) % progress.stars if progress.stars else ""
	_stars.text = " · ".join([have, Progress.next_luggage(progress.stars)].filter(func(part: String) -> bool: return part != ""))
	var bonus := roundi(Progress.STAR_BONUS * 100.0)
	_way.value = progress.star_part()
	match now:
		State.LOCKED:
			_text.text = tr("Neuanfang an einem größeren Standort. Dafür gibt es Sterne: je +%d %% Erlös, für immer.") % bonus
			_go.text = tr("Ab Lagerstufe %d") % Progress.MOVE_LEVEL
		State.EARLY:
			_text.text = tr("Noch %s Umsatz an diesem Standort bis zum nächsten Stern. Jeder bringt +%d %% Erlös, für immer.") % [Ui.euro(progress.star_left()), bonus]
			_go.text = "Mehr Umsatz nötig"
		State.READY:
			var ahead := progress.stars_ahead()
			_text.text = tr_n("Umzug bringt jetzt %d Stern, je +%d %% Erlös. Der nächste kommt nach %s mehr Umsatz.",
					"Umzug bringt jetzt %d Sterne, je +%d %% Erlös. Der nächste kommt nach %s mehr Umsatz.", ahead) % [ahead, bonus, Ui.euro(progress.star_left())]
			_go.text = "Umziehen …"


func _dress() -> void:
	var ready := _state == State.READY
	add_theme_stylebox_override("panel", Ui.box(Color(Ui.ACCENT, 0.1) if ready else Ui.RAISED, Ui.RADIUS, 10,
			Ui.ACCENT if ready or chosen else Ui.EDGE, 3 if chosen else 1))
	_glyph.id = &"schloss" if _state == State.LOCKED else &"stern"
	_glyph.color = Ui.ACCENT if ready else Ui.MUTED
	_title.add_theme_color_override("font_color", Ui.MUTED if _state == State.LOCKED else Ui.TEXT)
	_go.disabled = not ready
	_go.mouse_default_cursor_shape = CURSOR_POINTING_HAND if ready else CURSOR_ARROW
	Ui.dress(_go, ready)
