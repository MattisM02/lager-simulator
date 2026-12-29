class_name MixAhead
extends RefCounted
## Denkt sich die Mischungen der nächsten Aufträge mit Regalware im Hintergrund aus: Das Probieren dauert bis zu einer
## Viertelsekunde und würde sonst das Bild anhalten.

## So viele liegen bereit.
const AHEAD := 3

var _task := -1
var _fresh := {}
var _ready: Array[Dictionary] = []


## Fehlt noch eine Mischung? sure: Ware, die gerade alle wollen.
func wants_more(sure := &"") -> bool:
	return _task < 0 and (_ready.size() < AHEAD or sure and not has(sure))


func has(sure := &"") -> bool:
	return _ready.any(func(lines: Dictionary) -> bool: return sure == &"" or lines.has(sure))


func start(order_number: int, listed: Array[StringName], there: Array[StringName], chance: int, sure := &"") -> void:
	if _task >= 0 or listed.is_empty():
		return
	# Was die Rechnung nachschlägt, muss fertig sein, ehe der zweite Faden liest.
	Stack.warm()
	var rng := RandomNumberGenerator.new()
	rng.seed = chance
	var goods := listed.duplicate()
	var stock := there.duplicate()
	_task = WorkerThreadPool.add_task(func() -> void: _fresh = Order.mix(order_number, rng, sure, goods, stock))


## Holt ab, was fertig ist. Wartet nie.
func collect() -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		finish()


## Eine fertige Mischung, am liebsten aus Waren, die alle auf Lager sind. Leer, wenn keine da ist.
func take(there: Array[StringName], sure := &"") -> Dictionary:
	var fitting := _ready.filter(func(lines: Dictionary) -> bool: return sure == &"" or lines.has(sure))
	if fitting.is_empty():
		return {}
	var stocked := fitting.filter(func(lines: Dictionary) -> bool: return lines.keys().all(func(good: StringName) -> bool: return good in there))
	var result: Dictionary = stocked[0] if stocked else fitting[0]
	_ready.erase(result)
	return result


func give_back(lines: Dictionary) -> void:
	_ready.push_front(lines)


func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _fresh:
			_ready.append(_fresh)
			_fresh = {}
