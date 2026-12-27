class_name GripRing
extends Control
## Ring über der Tastenanzeige: zu Fuß, wie viele Griffe hintereinander saßen, im Fahrzeug, was die
## nächste Palette der Tour bringt. Er läuft ab, solange der nächste Griff Zeit hat.

const RADIUS := 24.0

var _game: Game
var _chain := 0
var _pop := 0.0
var _driving := false


func _init(game: Game) -> void:
	_game = game
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func _process(delta: float) -> void:
	var driving := _game.player.vehicle != null
	var chain := _game.tour if driving else _game.grips
	if chain != _chain or driving != _driving:
		_pop = 1.0 if chain > _chain and driving == _driving else 0.0
		_chain = chain
		_driving = driving
	_pop = move_toward(_pop, 0.0, delta * 4.0)
	queue_redraw()


func _draw() -> void:
	if _chain < (1 if _driving else 2):
		return
	var middle := Vector2(size.x / 2, size.y - 112.0)
	var radius := RADIUS + 8.0 * _pop
	var left := clampf(_game.tour_left / Game.TOUR_TIME if _driving else _game.grip_left / Game.GRIP_TIME, 0.0, 1.0)
	draw_circle(middle, radius, Color(0.04, 0.05, 0.07, 0.75), true, -1.0, true)
	draw_arc(middle, radius, -PI / 2, -PI / 2 + TAU * left, 48, Ui.ACCENT, 3.0, true)
	var font := Ui.font(Ui.BOLD)
	var text := Ui.times(_game.tour_factor()) if _driving else "×%d" % _chain
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	draw_string(font, middle + Vector2(-wide / 2, Ui.BODY * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY, Ui.ACCENT)
