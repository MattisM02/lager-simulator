class_name MixAhead
extends RefCounted
## Denkt sich die Mischung des nächsten Auftrags mit Regalware im Hintergrund aus: Das Probieren dauert bis zu einer
## Viertelsekunde und würde sonst das Bild anhalten.

var _task := -1
var _lines := {}


func start(order_number: int, listed: Array[StringName], there: Array[StringName], chance: int) -> void:
	if _task >= 0 or _lines or listed.is_empty():
		return
	# Was die Rechnung nachschlägt, muss fertig sein, ehe der zweite Faden liest.
	for good in listed:
		Stack.shape(good)
	var rng := RandomNumberGenerator.new()
	rng.seed = chance
	var goods := listed.duplicate()
	var stock := there.duplicate()
	_task = WorkerThreadPool.add_task(func() -> void: _lines = Order.mix(order_number, rng, &"", goods, stock))


## Die fertige Mischung, wenn es ihre Waren noch gibt, sonst leer.
func take(there: Array[StringName]) -> Dictionary:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return {}
		finish()
	var result := _lines
	_lines = {}
	return result if result.keys().all(func(good: StringName) -> bool: return good in there) else {}


func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
