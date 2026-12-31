class_name Glide
extends Node
## Blättern, überall gleich: Mausrad, Touchpad, Pfeile und Tasten bewegen eine Rollfläche in ganzen Schritten, kurz und weich.
## Hier stehen alle Geschwindigkeiten. Sie gelten je Sekunde, also bei jeder Bildrate gleich.

## Wie schnell sie ankommt: Nach 1 / QUICK Sekunden sind zwei Drittel geschafft.
const QUICK := 13.0
## Gehalten: erst nach dieser Pause läuft es weiter, dann so viele Schritte je Sekunde.
const HOLD_DELAY := 0.4
const HOLD_STEPS := 5.0
## Feine Räder und Touchpads melden Bruchteile. Nach dieser Pause zählt ein angefangener Schritt nicht mehr.
const FORGET := 0.35

var step := 100.0
var _view: ScrollContainer
var _sideways := true
var _at := 0.0
var _goal := 0.0
var _moving := false
var _rest := 0.0
var _rested := 0.0
var _way := 0
var _held := 0.0


func _init(view: ScrollContainer, by: float, sideways := true) -> void:
	_view = view
	step = by
	_sideways = sideways
	view.gui_input.connect(take)
	view.add_child(self, false, INTERNAL_MODE_BACK)


## So weit lässt sich höchstens blättern.
func far() -> float:
	var all := (_view.get_child(0) as Control).size - _view.size
	return maxf(all.x if _sideways else all.y, 0.0)


func at() -> float:
	return _view.scroll_horizontal if _sideways else _view.scroll_vertical


func goal() -> float:
	return _goal if _moving else at()


func move(steps: float) -> void:
	_start()
	_goal = clampf(snappedf(_goal + steps * step, step), 0.0, far())


## Ohne Weg dorthin, für alles, was der Spieler nicht selbst blättert.
func jump(to: float) -> void:
	_moving = false
	_way = 0
	_put(clampf(to, 0.0, far()))


## Pfeil gedrückt: ein Sprung, und gehalten läuft es ruhig weiter bis zum Loslassen.
func press(way: int, steps: float) -> void:
	move(way * steps)
	_way = way
	_held = 0.0


func release() -> void:
	if _way and _held > HOLD_DELAY:
		_goal = clampf((ceilf(_goal / step) if _way > 0 else floorf(_goal / step)) * step, 0.0, far())
	_way = 0


## Mausrad und Touchpad. Die Fläche behält das Rad auch am Ende für sich, damit dahinter nichts zoomt.
func take(event: InputEvent) -> void:
	var turned := 0.0
	if event is InputEventPanGesture:
		turned = event.delta.x + event.delta.y
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
		if event.pressed:
			turned = (event.factor if event.factor > 0.0 else 1.0) * (1.0 if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT] else -1.0)
	else:
		return
	_view.get_viewport().set_input_as_handled()
	# Jede Raste meldet sich zweimal, beim Loslassen ohne Weg.
	if turned == 0.0:
		return
	if signf(turned) != signf(_rest):
		_rest = 0.0
	_rest += turned
	_rested = 0.0
	var whole := int(_rest + signf(_rest) * 0.001)
	if whole:
		_rest -= whole
		move(whole)


func _start() -> void:
	if not _moving:
		_moving = true
		_at = at()
		_goal = _at


func _put(to: float) -> void:
	if _sideways:
		_view.scroll_horizontal = roundi(to)
	else:
		_view.scroll_vertical = roundi(to)


func _process(delta: float) -> void:
	_rested += delta
	if _rested > FORGET:
		_rest = 0.0
	if _way:
		_held += delta
		if _held > HOLD_DELAY:
			_start()
			_goal = clampf(_goal + _way * step * HOLD_STEPS * delta, 0.0, far())
	if not _moving:
		return
	_at = lerpf(_at, _goal, 1.0 - exp(-QUICK * delta))
	if absf(_at - _goal) < 0.5 and _way == 0:
		_at = _goal
		_moving = false
	_put(_at)
