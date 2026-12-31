class_name Steering
extends RefCounted
## Wie sich ein Fahrzeug unter dem Personal bewegt: Erst schlägt das Rad ein, dann folgt das Gerät um seine Lastachse, die
## selbst nie quer rutscht. Tempo, Einschlag und Drehung laufen weich an und aus.
## Rechnet nur die nächste Lage aus. Ob dort Platz ist und wohin es geht, weiß StaffDrive.
## Alle Werte stehen in Balance.CREW_STEERING.

var vehicle: Vehicle
## Tempo des gelenkten Rads (m/s), dazu die Beschleunigung und wie schnell Lenkung und Gerät sich gerade drehen.
var speed := 0.0
var _gain := 0.0
var _bending := 0.0
var _spinning := 0.0
## Einschlag, den der letzte Schritt verlangt. NAN: Er ergibt sich aus der Bewegung.
var _bend := NAN
## So viel vom Einschlag passt, etwa weil die Person an der Deichsel sonst im Regal stünde.
var room := 1.0


func _init(target: Vehicle) -> void:
	vehicle = target


## Wo das Gerät vor einer Drehung am Platz stehen soll, damit es sich um die Lastachse dreht und danach genau in goal steht.
## heading: Richtung, aus der es ankommt. share: 1 = um die Lastachse, 0 = um den eigenen Ursprung, für enge Stellen.
static func before_turn(goal: Vector3, yaw: float, heading: float, axle: float, share := 1.0) -> Vector3:
	var pivot := Vector3(0, 0, axle * share)
	return goal + Basis(Vector3.UP, yaw) * pivot - Basis(Vector3.UP, heading) * pivot


## Der Punkt, der dem Weg folgt: das gelenkte Rad vorn, beim Stapler, der hinten lenkt, ein gedachtes.
func lead() -> float:
	var ahead := vehicle.wheelbase - vehicle.axle_z
	return vehicle.axle_z - (vehicle.wheelbase if ahead > 0.0 and vehicle.axle_z > 0.0 else Balance.CREW_STEERING.feeler)


## Bringt das Tempo weich auf want. hard: Vor ihm ist jemand, dann zählt nur der Bremsweg.
func pace(want: float, delta: float, hard := false) -> float:
	var most: float = vehicle.braking if hard else Balance.CREW_STEERING.slows
	var gain := clampf((want - speed) / Balance.CREW_STEERING.eases, -most, vehicle.acceleration)
	_gain = move_toward(_gain, gain, Balance.CREW_STEERING.jerk * (4.0 if hard else 1.0) * delta)
	var before := speed
	speed += _gain * delta
	# Nicht über das Ziel hinausschwingen.
	if (want - before) * (want - speed) <= 0.0:
		speed = want
		_gain = 0.0
	return speed


## So schnell darf es sein, damit es nach left Metern steht oder das Tempo then hat.
func slows_to(then: float, left: float) -> float:
	return sqrt(then * then + 2.0 * Balance.CREW_STEERING.slows * 0.8 * maxf(left, 0.0))


## Tempo in einer Ecke, an der der Weg um angle abbiegt.
func corner(angle: float, top: float) -> float:
	return lerpf(top, minf(top, Balance.CREW_STEERING.corner), clampf(absf(angle) / (PI / 2.0), 0.0, 1.0))


## Die Lagen auf dem Bogen von hier auf target zu, alle 25 cm, bis es gerade darauf zufährt. Rechnet wie arc().
func foresee(target: Vector3) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var at := vehicle.transform
	var long := vehicle.axle_z - lead()
	var axle := Vector3(0, 0, vehicle.axle_z)
	var sharp := atan(tan(vehicle.max_steer) / vehicle.wheelbase * long)
	var now := atan(tan(vehicle.steer) / vehicle.wheelbase * long)
	for i in 18:
		var gap := target - at * Vector3(0, 0, lead())
		var off := angle_difference(at.basis.get_euler().y, atan2(-gap.x, -gap.z))
		if absf(off) < 0.04 and absf(now) < 0.04 or gap.length() < 0.4:
			break
		now = move_toward(now, clampf(off, -sharp, sharp), Balance.CREW_STEERING.steers * 0.25 / Balance.CREW_STEERING.corner)
		var turned := Basis(Vector3.UP, sin(now) / long * 0.25) * at.basis
		at = Transform3D(turned, at * axle - at.basis.z * cos(now) * 0.25 - turned * axle)
		result.append(at)
	return result


## Kommt es im engsten Bogen an target heran, oder kreiste es darum herum?
func reaches(target: Vector3) -> bool:
	var long := vehicle.axle_z - lead()
	var at := vehicle.transform.affine_inverse() * target
	var sharp := atan(tan(vehicle.max_steer) / vehicle.wheelbase * long)
	var middle := Vector2(signf(at.x) * long / tan(sharp), vehicle.axle_z)
	return Vector2(at.x, at.z).distance_to(middle) > long / sin(sharp) - Balance.CREW_DRIVE.ahead * 0.7


## Fährt im Bogen auf target zu: nächste Lage des Fahrzeugs.
func arc(target: Vector3, want: float, delta: float) -> Transform3D:
	var from := vehicle.transform
	var long := vehicle.axle_z - lead()
	var gap := target - from * Vector3(0, 0, lead())
	var off := angle_difference(from.basis.get_euler().y, atan2(-gap.x, -gap.z))
	var sharp := atan(tan(vehicle.max_steer) / vehicle.wheelbase * long)
	off = clampf(off, -sharp, sharp)
	_bend = atan(tan(off) / long * vehicle.wheelbase)
	var now := atan(tan(vehicle.steer) / vehicle.wheelbase * long)
	# Solange das Rad noch nicht steht, wie es soll, rollt es nur an; je enger der Bogen, desto langsamer.
	want *= clampf(1.0 - (absf(off - now) - 0.25) / 0.7, 0.12, 1.0)
	want = minf(want, minf(Balance.CREW_STEERING.spins, turns_most()) * long / maxf(absf(sin(now)), 0.05))
	pace(want, delta)
	var turned := Basis(Vector3.UP, speed * sin(now) / long * delta) * from.basis
	var axle := Vector3(0, 0, vehicle.axle_z)
	return Transform3D(turned, from * axle - from.basis.z * speed * cos(now) * delta - turned * axle)


## Dreht um left weiter und bringt das Gerät dabei nach goal. Der Drehpunkt ergibt sich daraus: War es an before_turn, ist es
## die Lastachse. Steht das Rad noch nicht quer, wartet es darauf.
func swing(left: float, goal: Vector3, delta: float) -> Transform3D:
	var from := vehicle.transform
	_bend = signf(left) * minf(vehicle.max_steer, absf(left) * 4.0)
	var ready := clampf(signf(left) * vehicle.steer / maxf(minf(vehicle.max_steer, absf(left) * 4.0), 0.01) * 1.6 - 0.5, 0.0, 1.0)
	if absf(left) < 0.12 or room < 1.0:
		ready = maxf(ready, 0.5)
	var most := minf(minf(Balance.CREW_STEERING.spins, turns_most()) * ready, sqrt(2.0 * Balance.CREW_STEERING.spins_up * 0.7 * absf(left)))
	_spinning = move_toward(_spinning, signf(left) * most, Balance.CREW_STEERING.spins_up * delta)
	var by := clampf(_spinning * delta, minf(left, 0.0), maxf(left, 0.0))
	var gap := (goal - from.origin) * Vector3(1, 0, 1)
	var at := from.origin + gap * (by / left if left else 1.0)
	if absf(left) > 0.1:
		var middle := gap * 0.5 + gap.cross(Vector3.DOWN) * 0.5 / tan(left * 0.5)
		if middle.length() < 3.0:
			at = from.origin + middle - Basis(Vector3.UP, by) * middle
	speed = 0.0
	_gain = 0.0
	return Transform3D(Basis(Vector3.UP, by) * from.basis, at)


## Schnellste Drehung (Bogenmaß je Sekunde). Wer vor der Hand-Ameise geht, beschreibt den weitesten Bogen und soll nicht rennen.
func turns_most() -> float:
	if vehicle is HandJack:
		return maxf(Balance.CREW_STEERING.walks_most - absf(speed), 0.8) / _around()
	return deg_to_rad(Balance.CREW_DRIVE.turn)


## Danach: führt Rad, Lenkrad und Deichsel nach. moved und turned: was sich in diesem Bild wirklich bewegt hat (je Sekunde).
func settle(moved: float, turned: float, delta: float) -> void:
	if is_nan(_bend):
		_bend = atan2(turned * vehicle.wheelbase, maxf(absf(moved), 0.4)) * (1.0 if moved >= 0.0 else -1.0)
	if turned == 0.0:
		_spinning = 0.0
	var left := clampf(_bend * room, -vehicle.max_steer, vehicle.max_steer) - vehicle.steer
	var most: float = Balance.CREW_STEERING.steers
	if vehicle is HandJack:
		# Die Person geht den ganzen Bogen mit: Rollt oder dreht das Gerät, bleibt weniger Tempo zum Schwenken.
		var far := maxf(vehicle.seat.length(), 0.5)
		most = clampf((Balance.CREW_STEERING.walks_most - absf(moved) - absf(turned) * _around()) / far, 0.4, Balance.CREW_STEERING.walks_round)
	var rate := signf(left) * minf(most, minf(sqrt(1.4 * Balance.CREW_STEERING.steers_up * absf(left)), absf(left) / (delta * 3.0)))
	_bending = move_toward(_bending, rate, Balance.CREW_STEERING.steers_up * delta)
	vehicle.steer = clampf(vehicle.steer + _bending * delta, -vehicle.max_steer, vehicle.max_steer)
	_bend = NAN


## So weit geht die Person um die Lastachse herum (m), wenn sich das Gerät dreht.
func _around() -> float:
	return maxf(vehicle.seat.distance_to(Vector3(0, 0, vehicle.axle_z)), 0.5)
