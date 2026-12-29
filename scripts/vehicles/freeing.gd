class_name Freeing
## Befreit verkeilte Fahrzeuge: Wer vor und zurück versucht hat und trotzdem nicht vom Fleck kam, rutscht sanft auf den
## nächsten Platz, von dem es weitergeht. Wer nur vor der Wand steht, muss selbst zurücksetzen.

var _tried := {}
var _since := 0.0
var _at := Vector3.INF


func watch(vehicle: Vehicle, throttle: float, delta: float) -> void:
	if not Assist.docks() or _at.distance_to(vehicle.global_position) > Assist.WEDGE_MOVE:
		_forget(vehicle)
		return
	if is_zero_approx(throttle):
		return
	_since += delta
	var way := signf(throttle)
	_tried[way] = _tried.get(way, 0.0) + delta
	if _since >= Assist.WEDGE_TIME and _tried.size() == 2 and _tried.values().min() > Assist.WEDGE_TIME * 0.25:
		_free(vehicle)
		_forget(vehicle)


func _forget(vehicle: Vehicle) -> void:
	_tried.clear()
	_since = 0.0
	_at = vehicle.global_position


## Der nächste Platz ringsum, an dem nichts anstößt und von dem man vor oder zurück kommt.
func _free(vehicle: Vehicle) -> void:
	if _leads_out(vehicle, 0.0, Vector3.ZERO):
		return
	for ring in range(1, 9):
		for turn: float in [0.0, 6.0, -6.0, 12.0, -12.0, 20.0, -20.0]:
			for i in 12:
				var shift := Vector3(Assist.WEDGE_FAR * ring / 8.0, 0, 0).rotated(Vector3.UP, i * TAU / 12.0)
				if _leads_out(vehicle, deg_to_rad(turn), shift):
					_glide(vehicle, deg_to_rad(turn), shift)
					return


func _leads_out(vehicle: Vehicle, turn: float, shift: Vector3) -> bool:
	if vehicle.would_hit(turn, shift):
		return false
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn)
	return [1.0, -1.0].any(func(way: float) -> bool:
		return range(1, 6).all(func(i: int) -> bool: return not vehicle.would_hit(turn, shift + ahead * way * i * 0.15)))


func _glide(vehicle: Vehicle, turn: float, shift: Vector3) -> void:
	var axle := Vector3(0, 0, vehicle.axle_z)
	var goal := vehicle.global_transform * Transform3D(Basis(Vector3.UP, turn), axle + shift - axle.rotated(Vector3.UP, turn))
	vehicle.speed = 0.0
	Pad.rumble(0.3, 0.2)
	vehicle.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
			.tween_property(vehicle, "global_transform", goal, 0.35).set_trans(Tween.TRANS_SINE)
