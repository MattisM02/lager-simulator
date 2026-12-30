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
	_draw_breath()
	_draw_swing()
	if _chain < (1 if _driving else 2):
		return
	var middle := Vector2(size.x / 2, size.y - 112.0)
	var radius := RADIUS + 8.0 * _pop
	var left := clampf(_game.tour_left / Game.TOUR_TIME if _driving else _game.grip_left / _game.grip_span, 0.0, 1.0)
	draw_circle(middle, radius, Color(0.04, 0.05, 0.07, 0.75), true, -1.0, true)
	draw_arc(middle, radius, -PI / 2, -PI / 2 + TAU * left, 48, Ui.ACCENT, 3.0, true)
	var text := Ui.times(_game.tour_factor()) if _driving else "×%d" % _chain
	Ui.write(self, text, Rect2(middle - Vector2(radius, radius), Vector2(radius, radius) * 2), HORIZONTAL_ALIGNMENT_CENTER, Ui.BODY, Ui.ACCENT, Ui.font(Ui.BOLD))


## Wie weit zum Wurf ausgeholt ist. In der Ich-Ansicht wächst dafür der Zielpunkt, sonst steht es über der Tastenanzeige.
func _draw_swing() -> void:
	var power := _game.player.throwing.power()
	if power <= 0.0 or _game.player.rig.is_in_eyes():
		return
	const WIDE := 150.0
	var from := Vector2((size.x - WIDE) / 2, size.y - 76.0)
	draw_style_box(Ui.box(Color(0.04, 0.05, 0.07, 0.75), 3), Rect2(from, Vector2(WIDE, 6)))
	if power > 0.02:
		draw_style_box(Ui.box(Ui.ACCENT, 2), Rect2(from + Vector2(1, 1), Vector2((WIDE - 2) * power, 4)))


## Puste ganz unten in der Mitte, nur solange welche fehlt.
func _draw_breath() -> void:
	var breath := _game.player.breath
	if _driving or breath >= 1.0:
		return
	const WIDE := 150.0
	var shown := smoothstep(1.0, 0.96, breath)
	var from := Vector2((size.x - WIDE) / 2, size.y - 13.0)
	draw_style_box(Ui.box(Color(0.04, 0.05, 0.07, 0.75 * shown), 3), Rect2(from, Vector2(WIDE, 6)))
	if breath > 0.02:
		var color := Ui.TEXT if breath > Player.SECOND_WIND else Ui.BAD
		draw_style_box(Ui.box(Color(color, 0.9 * shown), 2), Rect2(from + Vector2(1, 1), Vector2((WIDE - 2) * breath, 4)))
