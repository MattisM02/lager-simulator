class_name DrawBelt
extends Control
## Das Band der Fundkiste: Pakete laufen unter dem Scanner durch, werden langsamer, eins bleibt darunter liegen.

signal stopped

const HIGH := 158.0
const PACK := Vector2(100, 100)
const STEP := 118.0
const COUNT := 34
## Das gezogene liegt so weit hinten; danach kommen noch ein paar, damit das Band nicht endet.
const WINNER := 28
const TIME := 3.6

var _tiers: Array[int] = []
var _parts: Array[Texture2D] = []
var _at := 0.0
var _run: Tween
var _beeped := -1
var _sounds: Sounds


func _init(sounds: Sounds) -> void:
	_sounds = sounds
	custom_minimum_size = Vector2(560, HIGH)
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE


## won: was herauskommt, could: was noch fehlt. Die übrigen Pakete sind nach denselben Chancen gemischt, damit nichts mehr verspricht, als stimmt.
func run(won: StringName, chances: Array[float], could: Array[StringName]) -> void:
	_tiers.clear()
	_parts.clear()
	for i in COUNT:
		var tier: int = Wearables.LIST[won].tier if i == WINNER else _roll(chances)
		_tiers.append(tier)
		var like := could.filter(func(id: StringName) -> bool: return Wearables.LIST[id].tier == tier)
		_parts.append(PartPicture.of(won if i == WINNER or like.is_empty() else like.pick_random()))
	_at = 0.0
	_beeped = -1
	_run = create_tween()
	_run.tween_method(_move, 0.0, WINNER + randf_range(-0.3, 0.3), TIME).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_run.tween_interval(0.25)
	_run.tween_callback(func() -> void: stopped.emit())


func is_running() -> bool:
	return _run != null and _run.is_running()


func skip() -> void:
	if is_running():
		_run.kill()
		_move(WINNER)
		stopped.emit()


static func _roll(chances: Array[float]) -> int:
	var at := randf()
	for i in chances.size():
		at -= chances[i]
		if at < 0.0:
			return i
	return 0


func _move(to: float) -> void:
	_at = to
	if roundi(_at) != _beeped:
		_beeped = roundi(_at)
		_sounds.play(&"pick")
	queue_redraw()


func _draw() -> void:
	var middle := size.x / 2.0
	var ground := HIGH - 30.0
	draw_rect(Rect2(0, ground, size.x, 14), Color(0.11, 0.12, 0.14))
	for i in int(size.x / 24.0) + 2:
		var x := fposmod(i * 24.0 - _at * STEP, size.x + 24.0) - 12.0
		draw_circle(Vector2(x, ground + 7.0), 4.5, Color(0.32, 0.34, 0.37), true, -1.0, true)
	for i in _tiers.size():
		var x := middle + (i - _at) * STEP
		if absf(x - middle) > middle + PACK.x:
			continue
		var tint: Color = Wearables.TIERS[_tiers[i]].color
		var box := Rect2(Vector2(x - PACK.x / 2.0, ground - PACK.y), PACK)
		draw_rect(box, Color(tint * 0.62, 1.0))
		draw_rect(Rect2(box.position, Vector2(PACK.x, 12)), Color(tint * 0.8, 1.0))
		draw_rect(Rect2(box.position + Vector2(PACK.x / 2.0 - 7, 0), Vector2(14, 12)), Color(tint.lightened(0.35), 1.0))
		if _parts[i]:
			draw_texture_rect(_parts[i], Rect2(box.position + Vector2(16, 13), Vector2(68, 68)), false)
		TierMark.strokes(self, Rect2(box.position + Vector2(0, 83), Vector2(PACK.x, 12)), _tiers[i], Color(0.05, 0.05, 0.06), 5.0, 10.0)
	# Scanner: Bügel und roter Strich
	draw_rect(Rect2(middle - 26, 0, 52, 12), Color(0.8, 0.82, 0.85))
	draw_rect(Rect2(middle - 1, 12, 2, ground - 12), Color(1.0, 0.2, 0.15, 0.9))
