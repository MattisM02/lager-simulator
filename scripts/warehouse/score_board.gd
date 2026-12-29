class_name ScoreBoard
extends Node3D
## Leuchttafel über dem Fahrtor: Lagerstufe, Fortschritt, verladene Aufträge und Serie.

const SIZE := Vector2(9.6, 1.75)
const BAR := 8.9
const AMBER := Color(1.0, 0.72, 0.18)
const GREEN := Color(0.35, 1.0, 0.5)

var _game: Game
var _parts: Array[GeometryInstance3D] = []
var _level: Label3D
var _missing: Label3D
var _shipped: Label3D
var _streak: Label3D
var _bar: MeshInstance3D
var _filled := 0.0


func _init(game: Game) -> void:
	name = "ScoreBoard"
	_game = game


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var frame := Geo.material(Color(0.3, 0.32, 0.35), 0.4, 0.7)
	var black := Geo.material(Color(0.012, 0.013, 0.016), 0.35)
	var geo := Geo.new()
	geo.box(frame, Vector3(SIZE.x, SIZE.y, 0.12), Vector3.ZERO, Vector3.ZERO, 0.03)
	geo.box(black, Vector3(SIZE.x - 0.14, SIZE.y - 0.14, 0.02), Vector3(0, 0, 0.06))
	geo.box(Geo.material(Color(0.05, 0.055, 0.065), 0.6), Vector3(BAR, 0.2, 0.01), Vector3(0, -0.62, 0.072))
	_parts.append(geo.instance(self, "Frame"))
	var lit := Geo.new()
	lit.box(Geo.material(AMBER, 0.5, 0.0, 1.6), Vector3(1.0, 0.16, 0.01), Vector3(0.5, 0, 0))
	_bar = lit.instance(self, "Bar")
	_bar.position = Vector3(-BAR / 2, -0.62, 0.08)
	_parts.append(_bar)
	# Dunkle Stege machen aus dem Balken einzelne Leuchtfelder.
	var gaps := Geo.new()
	for i in 47:
		gaps.box(black, Vector3(0.025, 0.2, 0.004), Vector3(-BAR / 2 + (i + 1) * BAR / 48, -0.62, 0.09))
	_parts.append(gaps.instance(self, "Gaps"))
	_level = _text(Vector3(-BAR / 2, 0.33, 0.085), Lettering.GROUND, AMBER, HORIZONTAL_ALIGNMENT_LEFT)
	_missing = _text(Vector3(-BAR / 2, -0.27, 0.085), Lettering.GATE, Color(0.75, 0.78, 0.82), HORIZONTAL_ALIGNMENT_LEFT)
	_shipped = _text(Vector3(BAR / 2, 0.33, 0.085), Lettering.HALL, GREEN, HORIZONTAL_ALIGNMENT_RIGHT)
	_streak = _text(Vector3(BAR / 2, -0.27, 0.085), Lettering.GATE, GREEN, HORIZONTAL_ALIGNMENT_RIGHT)
	for part in _parts:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_filled = _share()


func _process(delta: float) -> void:
	# In der Planung ist alles über Kopfhöhe ausgeblendet, auch die Tafel.
	var hidden := _game.hall.openness()
	visible = hidden < 0.99
	if not visible:
		return
	for part in _parts:
		part.transparency = hidden
	var progress := _game.progress
	_filled = lerpf(_filled, _share(), 1.0 - exp(-4.0 * delta))
	_bar.scale.x = maxf(_filled * BAR, 0.001)
	_level.text = tr("STUFE %d") % progress.level
	_missing.text = tr("Noch %s XP bis Stufe %d") % [Ui.short(progress.xp_needed() - progress.xp), progress.level + 1]
	_shipped.text = tr("%s verladen") % Ui.short(progress.stats[&"shipped"])
	var best: int = progress.stats[&"best_streak"]
	if progress.streak > 1:
		_streak.text = tr("Serie ×%d") % progress.streak
	else:
		_streak.text = tr("Beste Serie ×%d") % best if best > 1 else ""


## Die Stufe blinkt nach dem Aufstieg.
func flash() -> void:
	var tween := create_tween()
	for i in 5:
		tween.tween_property(_level, "modulate", Color(3.0, 3.0, 3.0), 0.12)
		tween.tween_property(_level, "modulate", AMBER, 0.28)


func _share() -> float:
	return clampf(float(_game.progress.xp) / _game.progress.xp_needed(), 0.0, 1.0)


func _text(at: Vector3, height: float, color: Color, side: HorizontalAlignment) -> Label3D:
	var label := Geo.sign_text(self, "", at, height, color)
	label.uppercase = true
	label.horizontal_alignment = side
	label.render_priority = 1
	_parts.append(label)
	return label
