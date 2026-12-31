class_name HandJack
extends PalletJack
## Hand-Ameise: Man fährt nicht mit, sondern geht mit der Deichsel in der Hand voraus und zieht oder geht hinterher und schiebt.
## Ihr Platz (seat) ist die Stelle am Boden, an der man gerade geht. Losgelassen richtet sich die Deichsel auf und bremst.

const Walk := Balance.HAND_WALK
var model: HandJackModel
## Geht jemand vom Personal an der Deichsel? Für Spieler genügt driver.
var staffed := false
## Tempo der Füße (m/s), unter 0 rückwärts.
var steps_pace := 0.0
var _tilt_now := HandJackModel.UPRIGHT
var _walker: CollisionShape3D
## Das Vorderteil schwenkt mit; sein Kasten bleibt achsenparallel und wächst mit dem Einschlag.
var _head: CollisionShape3D
var _probe := BoxShape3D.new()
var _led := false
## Blick zur Gabel: Dann greifen beide Hände zu.
var _to_fork := true
## Zum Drehen auf der Stelle und wo es eng ist, stellt das Personal die Deichsel steiler und geht dicht vor ihr.
var near := false
## Wie weit sie schon herangekommen ist, 0 bis 1.
var nearness := 0.0
var _tight := 0.0
## Der Platz an der Deichsel; seat weicht davon ab, wo Wand oder Regal im Weg sind (siehe _step_aside).
var _spot := Vector3.ZERO
var _aside := Vector3.ZERO
var _figure := CylinderShape3D.new()


func _build() -> void:
	title = "Hand-Ameise"
	key = "Hand-Ameise"
	number = "12"
	_set_drive(Balance.HAND_JACK)
	walks = true
	wheelbase = 1.06 - HandJackModel.JOINT.z
	axle_z = 1.06
	tracks = [Vector3(0, HandJackModel.JOINT.z, 0.07)]
	shades = [Rect2(-0.5, -0.8, 1.0, 1.2), Rect2(-0.36, -0.6, 0.72, 0.8), Rect2(-0.3, 0.1, 0.22, 1.2), Rect2(0.08, 0.1, 0.22, 1.2)]
	eye_height = Player.EYE_HEIGHT
	has_fork = true
	fork_max = 0.2
	load_z = 0.78
	fork_tip = 1.4
	leave_speed = INF
	hum_pitch = 1.5
	_add_tail(Vector3(0, 0.5, 0.16))
	_list.free()
	_display.free()
	model = HandJackModel.create(number)
	body.add_child(model)
	model.add_child(model.fork)
	model.fork.reparent(fork, false)
	Geo.collider(self, Vector3(0.6, 0.74, 0.27), Vector3(0, 0.39, 0.075))
	_head = Geo.collider(self, Vector3.ONE, Vector3.ZERO, "Head")
	_head.position = _fit_head(_head.shape, 0.0)
	_walker = Geo.collider(self, Walk.body, Vector3.ZERO, "Walker")
	_walker.disabled = true
	_spot = _goal()
	seat = _spot


func is_led() -> bool:
	return driver != null or staffed


func _lean_goal() -> float:
	return lerpf(HandJackModel.HELD if _to_fork else HandJackModel.PULLED, Balance.CREW_DRAWBAR_NEAR if staffed else Walk.near_tilt, nearness)


## Wo man beim Schieben oder Ziehen steht.
func _goal(swing := steer) -> Vector3:
	var at := HandJackModel.handle(swing, _lean_goal())
	var beside: Vector3 = Walk.push if _to_fork else Walk.pull
	return (at + Basis(Vector3.UP, swing) * beside) * Vector3(1, 0, 1)


## Wo man die losgelassene Deichsel greift.
func stand() -> Vector3:
	return _goal()


## Das Personal lässt los. Sein Platz an der Deichsel ist sofort wieder frei, sonst schöbe er ihn selbst zur Seite.
func let_go() -> void:
	staffed = false
	near = false
	nearness = 0.0
	_walker.disabled = true


## Steht die Deichsel wieder aufrecht?
func is_upright() -> bool:
	return is_equal_approx(_tilt_now, HandJackModel.UPRIGHT)


## Losgelassen steht sie sofort, statt auszurollen.
func roll_out() -> void:
	rolling = braking if speed != 0.0 else 0.0


func show_orders(_orders: Array[Order], _pay := Callable()) -> void:
	pass


func drive(throttle: float, turn: float, brake: bool, delta: float) -> void:
	# Das Tempo gilt am Antriebsrad, wo man geht: Eingeschlagen dreht sie fast auf der Stelle, und niemand muss rennen.
	if driver:
		# Klemmt es oder wendet man, wo Paletten stehen, dreht man sich zur Ameise und rangiert sie dicht vor sich, bis man
		# vorbei ist: Voraus stünde man selbst an und fegte die Reihe weg.
		_tight = Walk.near_time if absf(throttle) > 0.1 and (not contact.stuck.is_empty() or absf(steer) > Walk.near_steer and _is_crowded()) else maxf(_tight - delta, 0.0)
		near = _tight > 0.0
	super.drive(throttle * cos(steer), turn, brake or not is_led() and pilot == null, delta)


## Man geht nicht durch Wände: Steht dort etwas, schwenkt die Deichsel nicht weiter.
func _turn_wheel(goal: float, rate: float, delta: float) -> void:
	var before := steer
	super._turn_wheel(goal, rate, delta)
	if steer == before:
		return
	if is_led() and not _room_at(_goal()) and _room_at(_goal(before)) or not _head_fits(steer) and _head_fits(before):
		steer = before
	_head.position = _fit_head(_head.shape, steer)


## Ein wenig schmaler als der Kasten: Wer längs an der Wand steht, kommt noch weg.
func _head_fits(swing: float) -> bool:
	var at := _fit_head(_probe, swing)
	_probe.size -= Vector3(0.04, 0.1, 0.04)
	return not _overlaps(_probe, global_transform * Transform3D(Basis.IDENTITY, at))


func _fit_head(box: BoxShape3D, swing: float) -> Vector3:
	var ground := HandJackModel.footprint(swing)
	box.size = Vector3(ground.size.x, 0.62, ground.size.y)
	return Vector3(ground.get_center().x, 0.33, ground.get_center().y)


func _room_at(place: Vector3) -> bool:
	return not _overlaps(_walker.shape, global_transform * Transform3D(Basis.IDENTITY, _middle(place)))


## Steht dort, wo man mit ausgestrecktem Arm ginge, etwas im Weg?
func _is_crowded() -> bool:
	var was := nearness
	nearness = 0.0
	var place := _middle(_goal())
	nearness = was
	_probe.size = Walk.body + Vector3(1, 0, 1) * Walk.near_room
	return _overlaps(_probe, global_transform * Transform3D(Basis.IDENTITY, place))


## Käme die Person mit diesem Einschlag irgendwo tiefer hinein als mit dem vorigen?
func steps_into(before: float) -> bool:
	return _goes_into(_goal(before), _goal())


func _goes_into(from: Vector3, to: Vector3) -> bool:
	for slim: float in [0.0, 0.04, 0.08, 0.12, 0.16, 0.2, 0.26, 0.32]:
		_probe.size = (_walker.shape as BoxShape3D).size - Vector3(slim, 0.0, slim)
		if not _overlaps(_probe, global_transform * Transform3D(Basis.IDENTITY, _middle(to))):
			return false
		if not _overlaps(_probe, global_transform * Transform3D(Basis.IDENTITY, _middle(from))):
			return true
		if slim == 0.0 and _depth(to) > _depth(from) + 0.0001:
			# Die Stufen allein reichen nicht: Rücken zwei abwechselnd nach, stehen sie am Ende doch ineinander.
			return true
	# Schon tief darin: Hinaus darf sie, weiter hinein nicht. Heraus kommt sie mit dem Gerät.
	return true


## Wie tief (m) die Person dort in etwas steckt.
func _depth(place: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _walker.shape
	query.transform = global_transform * Transform3D(Basis.IDENTITY, _middle(place))
	query.collision_mask = Layers.SOLID | Layers.WALKERS_ONLY
	query.exclude = [get_rid()]
	var pairs := get_world_3d().direct_space_state.collide_shape(query)
	var most := 0.0
	for i in range(0, pairs.size() - 1, 2):
		most = maxf(most, ((pairs[i] - pairs[i + 1]) * Vector3(1, 0, 1)).length())
	return most


func _middle(place: Vector3) -> Vector3:
	return place * Vector3(1, 0, 1) + Vector3.UP * (Walk.body.y / 2.0 + 0.06)


func _animate(delta: float) -> void:
	var led := is_led()
	nearness = move_toward(nearness, 1.0 if near else 0.0, delta * Balance.CREW_CLOSES_IN)
	if led and not _led:
		# Wer zugreift, geht das letzte Stück zur Deichsel, statt zu springen.
		if driver:
			_spot = (global_transform.affine_inverse() * driver.global_position) * Vector3(1, 0, 1)
		elif is_instance_valid(worker):
			_spot = (global_transform.affine_inverse() * (worker as Node3D).global_position) * Vector3(1, 0, 1)
		walker_turn = PI if _to_fork else 0.0
	_led = led
	if led:
		_face(delta)
		var last := seat
		var next := _spot.move_toward(_goal(), maxf(Balance.CREW_AT_THE_DRAWBAR - absf(speed) * 0.5, 0.8) * delta if staffed else maxf(Walk.pace * delta, _spot.distance_to(_goal()) * 0.12))
		# Vom Personal tritt niemand in etwas hinein, auch nicht beim Nachrücken oder beim Seitenwechsel an der Deichsel.
		if not staffed or next == _spot or not _goes_into(_spot, next):
			_spot = next
		_aside = _aside.move_toward(_step_aside() if driver else Vector3.ZERO, Walk.pace * delta)
		seat = _spot + _aside
		_pace(last, delta)
	var close := led and _spot.distance_to(_goal()) < Walk.close
	_walker.position = _middle(_spot)
	# Beim Personal ist sie überall fest, sonst stünde sie auf dem Weg zur Deichsel für niemanden da.
	_walker.disabled = not (close or led and staffed)
	# Wer sich umdreht, lässt so lange los: Sonst verdreht es den Arm.
	var faces := absf(angle_difference(walker_turn, steer + (PI if _to_fork else 0.0))) < Walk.grab
	hands.assign(_held() if close and faces else [])
	_tilt_now = move_toward(_tilt_now, _lean_goal() if close else HandJackModel.UPRIGHT, delta * Walk.tilt)
	model.point(steer, _tilt_now, wish)


## Gezogen wird mit einer Hand, die andere schwingt frei; [links, rechts].
func _held() -> Array[Node3D]:
	var result: Array[Node3D] = [null, model.grips[1]]
	if _to_fork:
		result.assign([model.grips[1], model.grips[0]])
	return result


## In der Ich-Ansicht entscheidet der Blick, sonst die Fahrtrichtung.
func _face(delta: float) -> void:
	if driver and driver.rig.is_first_person():
		var away := cos(driver.rig.yaw)
		if absf(away) > Walk.look:
			_to_fork = away < 0.0
	elif absf(speed) > 0.2:
		_to_fork = speed < 0.0
	if _tight > 0.0:
		_to_fork = true
	walker_turn = rotate_toward(walker_turn, steer + (PI if _to_fork else 0.0), delta * Walk.turn)


## So weit rückt man vom Platz an der Deichsel weg, um nicht in Wand, Regal oder Palette zu stehen. Das Fahrzeug merkt davon nichts.
func _step_aside() -> Vector3:
	_figure.radius = Walk.figure
	_figure.height = 1.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _figure
	query.collision_mask = Layers.SOLID
	query.exclude = [get_rid()]
	var out := Vector3.ZERO
	for turn in 4:
		query.transform = Transform3D(Basis.IDENTITY, to_global(_spot + Vector3.UP * 0.9) + out)
		# Paare: Punkt in der Figur, Punkt am Hindernis
		var points := get_world_3d().direct_space_state.collide_shape(query, 4)
		var push := Vector3.ZERO
		for i in range(0, points.size(), 2):
			var way := (points[i + 1] - points[i]) * Vector3(1, 0, 1)
			if way.length() > push.length():
				push = way
		if push.length() < 0.005:
			break
		out += push
	return (global_basis.inverse() * out).limit_length(Walk.aside)


## Tempo der Füße über dem Boden, in Blickrichtung des Körpers.
func _pace(last: Vector3, delta: float) -> void:
	var over := (seat - last) / maxf(delta, 0.001)
	var yaw := speed * tan(steer) / wheelbase
	over += Vector3(0, 0, -speed) + Vector3(yaw * (seat.z - axle_z), 0, -yaw * seat.x)
	var ahead := over.dot(Basis(Vector3.UP, walker_turn) * Vector3.FORWARD)
	var wanted := over.length() * (-1.0 if ahead < -0.05 else 1.0)
	steps_pace = lerpf(steps_pace, wanted, 1.0 - exp(-12.0 * delta))
