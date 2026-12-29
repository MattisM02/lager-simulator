class_name RideLoad
extends Node
## Was die Fahrt mit einer Palette macht: In zu engen, schnellen Kurven und bei hartem Bremsen neigt sich die Ladung nach
## außen, schaukelt sich auf, dann rutscht die Ware oben ab, zuletzt kippt alles. Maß ist die echte Beschleunigung, gegen die
## Schwerpunkt, Verband, Folie und Gabelhöhe halten. Werte in Balance (RIDE_*). Läuft nur, solange sich etwas neigt.

## 0 = ruhig, ab 1 fällt etwas.
var swing := 0.0
## Zug an der Ladung im Raum der Palette (m/s²), geglättet.
var pull := Vector3.ZERO
## Zug geteilt durch das, was die Ladung hält.
var strain := 0.0
## Steht so schief (Drehung um die Außenkante), für die Anzeige.
var lean := Transform3D.IDENTITY

var _pallet: Pallet
var _angle := 0.0
var _way := Vector3.RIGHT
var _time := 0.0
## Oben ist in dieser Kurve schon etwas gefallen.
var _shed := false
var _speed := 0.0
var _yaw := 0.0
var _frame := -10
## Zuletzt ausgerechnet: Schwerpunkt über dem Holz und wie fest das Ganze ist.
var _middle := Vector3.ZERO
var _firm := 1.0
var _known := -1


func _init(pallet: Pallet) -> void:
	_pallet = pallet
	name = "RideLoad"
	set_physics_process(false)


## Einmal je Physikschritt für jede Palette auf einem Fahrzeug, das jemand fährt.
func ride(vehicle: Vehicle, delta: float) -> void:
	var yaw := vehicle.global_rotation.y
	var frame := Engine.get_physics_frames()
	if frame - _frame > 2:
		_speed = vehicle.speed
		_yaw = yaw
		_known = -1
	_frame = frame
	var turn := wrapf(yaw - _yaw, -PI, PI) / delta
	# Linkskurve: Es zieht nach rechts. Bremsen: nach vorn.
	var pace := smoothstep(Balance.RIDE_PACE.x, Balance.RIDE_PACE.y, absf(vehicle.speed))
	var force := Vector3(vehicle.speed * turn * pace, 0, (vehicle.speed - _speed) / delta).limit_length(Balance.RIDE_CAP)
	_speed = vehicle.speed
	_yaw = yaw
	feel(_pallet.global_basis.inverse() * vehicle.global_basis * force, vehicle.fork_height, vehicle.load_hold, delta)


## force: Zug im Raum der Palette (m/s²).
func feel(force: Vector3, fork_height: float, factor: float, delta: float) -> void:
	pull = pull.lerp(force, 1.0 - exp(-delta / Balance.RIDE_SMOOTH))
	strain = pull.length() / hold(pull.normalized(), fork_height, factor) if pull.length() > 0.05 and _pallet.crates else 0.0
	if strain > Balance.RIDE_LEANS:
		set_physics_process(true)


## So viel Querbeschleunigung (m/s²) hält die Ladung in diese Richtung aus.
func hold(way: Vector3, fork_height := 0.0, factor := 1.0) -> float:
	if _known != _pallet.crates.size():
		_weigh()
	var reach := INF
	for axis: Array in [[way.x, _middle.x, Stack.DECK.x], [way.z, _middle.z, Stack.DECK.y]]:
		if absf(axis[0]) > 0.01:
			reach = minf(reach, (axis[2] / 2 - axis[1] * signf(axis[0])) / absf(axis[0]))
	var tip := 9.81 * maxf(reach, 0.0) / maxf(_middle.y, 0.1)
	var raised := lerpf(1.0, Balance.RIDE_RAISED, clampf(fork_height / Balance.RIDE_HIGH, 0.0, 1.0))
	return clampf(minf(tip, Balance.RIDE_MOST) * _firm * raised * factor, Balance.RIDE_LEAST, 99.0)


func _weigh() -> void:
	_known = _pallet.crates.size()
	var stack := _pallet.stack
	if stack == null or stack.is_empty():
		# Obst in Klappkisten greift ineinander, Lagerware kommt ordentlich gepackt.
		_middle = Vector3.UP * (_pallet.height() - Pallet.SIZE.y) / 2
		_firm = 1.0
	else:
		var sum := Vector3.ZERO
		var kilos := 0.0
		var slip := 0.0
		for piece in stack.pieces:
			sum += (piece.at + Vector3.UP * piece.size().y / 2) * piece.weight()
			kilos += piece.weight()
			slip += Packs.CATALOG[piece.good].get("slip", 0.0) * piece.weight()
		_middle = sum / maxf(kilos, 0.01)
		_firm = lerpf(Balance.RIDE_UNBONDED, 1.0, stack.bond()) * lerpf(1.0, Balance.RIDE_SHAKY, clampf(stack.risk(), 0.0, 1.0)) \
				* lerpf(1.0, Balance.RIDE_SLIPPERY, slip / maxf(kilos, 0.01))
	if _pallet.is_wrapped():
		_firm *= Balance.RIDE_FILM


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() - _frame > 2:
		# Niemand fährt mehr damit.
		pull = pull.lerp(Vector3.ZERO, 1.0 - exp(-delta / Balance.RIDE_SMOOTH))
		strain = 0.0
	if strain > 1.0:
		swing += (strain - 1.0 + Balance.RIDE_KICK) * Balance.RIDE_RATE * Stack.rules().ride * delta
	else:
		swing = maxf(swing - (1.2 - strain) * Balance.RIDE_CALM * delta, 0.0)
	if pull.length() > 0.3:
		_way = pull.normalized()
	if swing == 0.0:
		_shed = false
	if swing >= 1.0 and _pallet.crates:
		_give_way()
		return
	_time += delta
	var goal := Balance.RIDE_LEAN * smoothstep(Balance.RIDE_LEANS, 1.0, strain) + Balance.RIDE_FALL * swing
	_angle = lerpf(_angle, goal, 1.0 - exp(-8.0 * delta))
	var shown := _angle * (1.0 + (0.3 * sin(_time * 8.0) if swing > 0.02 else 0.0))
	if shown < 0.0008 and goal == 0.0:
		_angle = 0.0
		_show(Transform3D.IDENTITY)
		set_physics_process(false)
		return
	var edge := Vector3(_way.x * Stack.DECK.x / 2, 0, _way.z * Stack.DECK.y / 2)
	_show(Transform3D(Basis.IDENTITY, edge) * Transform3D(Basis(Vector3.UP.cross(_way).normalized(), shown), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -edge))
	var loud := maxf(swing, 0.35 * smoothstep(0.7, 1.0, strain))
	PackNoises.wobble(_pallet.get_parent(), _pallet.global_position + Vector3.UP, loud)


## Erst rutscht ab, was oben steht; wer dann noch immer so fährt, verliert alles.
func _give_way() -> void:
	var all := _shed
	_shed = true
	swing = 0.0 if all else Balance.RIDE_AFTER
	_known = -1
	_angle = 0.0
	_show(Transform3D.IDENTITY)
	_pallet.slide_off(all, _way)


func _show(to: Transform3D) -> void:
	lean = to
	_pallet.show_lean()
