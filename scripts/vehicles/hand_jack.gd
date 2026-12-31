class_name HandJack
extends PalletJack
## Hand-Ameise: Man fährt nicht mit, sondern geht mit der Deichsel in der Hand voraus und zieht oder geht hinterher und schiebt.
## Ihr Platz (seat) ist die Stelle am Boden, an der man gerade geht. Losgelassen richtet sich die Deichsel auf und bremst.

const Walk := Balance.HAND_WALK
const Pose := Balance.HAND_POSE
var model: HandJackModel
## Geht jemand vom Personal an der Deichsel? Für Spieler genügt driver.
var staffed := false
## Tempo der Füße (m/s), unter 0 rückwärts.
var steps_pace := 0.0
## Wohin man geht, im Raum der Figur (x rechts, y nach vorn), Länge 0 bis 1.
var walk_way := Vector2.ZERO
## Wie stark man gerade am Gerät zieht (1) oder es schiebt und bremst (−1).
var pulls := 0.0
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
## Der Platz an der Deichsel; seat weicht davon ab, wo Wand oder Regal im Weg sind (siehe _step_aside).
var _spot := Vector3.ZERO
var _aside := Vector3.ZERO
var _figure := CylinderShape3D.new()
## Wer spielt, läuft wie zu Fuß, und die Ameise folgt: wo die Person steht (im Raum der Halle), wie schnell sie geht und wie
## schnell das Vorderrad gerade rollt (über 0 gezogen).
var _stand := Vector3.ZERO
var _walk := Vector3.ZERO
var _drawn := 0.0
var _pushes := false
## Hat sie die Deichsel schon in der Hand? Vorher geht sie das letzte Stück hin.
var _joined := false
## Welche Hand beim Ziehen am Griff bleibt. Man geht auf der anderen Seite, der Arm liegt dann schräg hinter dem Körper.
var _left_pulls := false
## Die Seite wechselt: Erst fasst in der Mitte die andere Hand mit zu, dann lässt die erste los.
var _swaps := false
var _wrong := 0.0
## So weit (m) ist man seit dem Losgehen schon rückwärts gegangen, und so lange (s) steht man.
var _backed := 0.0
var _still := 0.0
## So weit ist man in der Haltung rückwärts mit gestreckteren Armen, 0 bis 1.
var _tugs := 0.0
var _both := false
var _spin := 0.0
## Hält das Personal gerade, und bei welchem Einschlag zuletzt?
var _grips := false
## Reicht der Arm schon bis zum Griff?
var _reaches := false
## Etwas schiebt die Person gerade weg: Wand, Regal oder jemand anderes.
var _hemmed := false
## Wie weit der haltende Arm gestreckt ist, 0 bis 1: So weit hebt man den Griff an. Stufenlos, sonst pendelt es.
var _strains := 0.0
## Kommt man nicht weiter, zwängt man sich dichter am Gerät vorbei, 0 bis 1.
var _tight := 0.0
## Schulter der Person: neben der Körpermitte und über dem Boden (m). So weit reicht der Arm von ihr bis zum Griff.
const SHOULDER := Vector2(0.19, 1.33)
const SPANS := 0.62
## So weit ist der Griff für den Handwechsel angehoben, 0 bis 1.
var _lifted := 0.0
## Ab 1 halten beide Hände fest, vorher greift eine noch hin.
var _firm := 0.0
## So weit reicht der Arm gerade (m).
var _arm := 0.4
var _swung := 0.0
var _loosened := 0.0
var _thumb := 0.0
## So lange kommt man schon nicht dorthin, wohin man will (s).
var _blocked := 0.0
## So viel schneller als Gehen ist Rennen. Einzige Stelle, an der Schuhe das Tempo mit der Hand-Ameise erhöhen.
var run_factor := Balance.HAND_RUN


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
	RollerArms.put(model, fork, 1.06, model.metal, model.plate)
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
	if driver:
		return _lean_to_hand()
	return lerpf(HandJackModel.HELD if _to_fork else HandJackModel.PULLED, Pose.steep if staffed else Walk.near_tilt, nearness)


## Die Deichsel neigt sich so weit, wie die Hand vom Gelenk weg ist. So bleibt der Griff in Reichweite, auch beim Umdrehen.
func _lean_to_hand() -> float:
	var turned := smoothstep(0.0, 1.0, _loosened)
	var held := lerpf(-(Walk.push as Vector3).z, Pose.arms, _tugs) - (Balance.CREW_DRAWBAR_NEAR * nearness if staffed else 0.0)
	var hand := Drawbar.length(HandJackModel.JOINT, _spot) - lerpf(held, -(Walk.pull as Vector3).z, turned)
	# Beim Handwechsel hinter dem Rücken hebt man den Griff ein Stück, damit beide Hände hinkommen.
	var steepest := lerpf(Pose.steep, Walk.low - float(Pose.lifts) * _lifted, turned if driver else 0.0)
	return clampf(asin(clampf((hand + HandJackModel.PIVOT.z) / HandJackModel.LONG, 0.1, 1.0)), steepest, float(Pose.lowest) - float(Pose.lifts) * _lifted)


## Wo man beim Schieben oder Ziehen steht.
func _goal(swing := steer) -> Vector3:
	var at := HandJackModel.handle(swing, _lean_goal())
	var beside: Vector3 = Walk.push if _to_fork else Walk.pull
	# Die Deichsel steht nie steiler, als man greifen kann. Wo es eng ist, geht das Personal dafür dichter an ihr.
	if staffed:
		beside.z += Balance.CREW_DRAWBAR_NEAR * nearness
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
	if driver:
		_follow(brake, delta)
		return
	# Das Tempo gilt am Antriebsrad, wo man geht: Eingeschlagen dreht sie fast auf der Stelle, und niemand muss rennen.
	super.drive(throttle * cos(steer), turn, brake or not is_led() and pilot == null, delta)


## Wohin die Person will, als Gas: 1 zieht, −1 schiebt.
func push_or_pull() -> float:
	var wish := driver.walk_wish() if driver else Vector3.ZERO
	return clampf(wish.dot((_stand - to_global(HandJackModel.JOINT)).normalized()), -1.0, 1.0)


## Die Person geht ihren Weg wie zu Fuß, das Gerät folgt an der Deichsel. Hängt es fest, hält es sie auf.
func _follow(brake: bool, delta: float) -> void:
	var joint := HandJackModel.JOINT
	if not _joined:
		if _led:
			var there := global_transform * Drawbar.hold(joint, to_local(_stand), Walk.reach, max_steer)
			there.y = _stand.y
			_stand = _stand.move_toward(there, Walk.pace * delta)
			_joined = _stand.distance_to(there) < 0.05
		super.drive(0.0, 0.0, true, delta)
		return
	var heavy := heft() * load_share
	var wish := Vector3.ZERO if brake else driver.walk_wish()
	var before := _stand
	var from := global_transform
	var old_speed := speed
	var at := from.affine_inverse() * _stand
	var out := (_stand - from * joint) * Vector3(1, 0, 1)
	out = out.normalized()
	# Auf die Deichsel zu schiebt man. Dabei bleibt es, bis man klar von der Gabel weg geht: Beim Schieben schwenkt man selbst
	# um die Deichsel, sonst spränge es ständig hin und her. Wer nur seitlich vorbei will, geht herum, solange Platz ist.
	var ways := wish.normalized()
	var fits: bool = ways.dot(out) < -Walk.begins and ways.dot(from.basis.z) > Walk.begins
	if _pushes:
		fits = ways.dot(from.basis.z) > Walk.stays
	elif _blocked > Walk.gives_up:
		fits = ways.dot(out) < -Walk.stays
	_pushes = wish != Vector3.ZERO and fits
	if _pushes and not driver.rig.is_in_eyes():
		_to_fork = true
	var pace := (max_reverse if _pushes else max_forward) * lerpf(Balance.LOAD_SPEED.x, Balance.LOAD_SPEED.y, heavy) * drive_factor \
			* (run_factor if driver.sprinting and not _pushes else 1.0) * remap(clampf(fork_height, raised.x, raised.y), raised.x, raised.y, 1.0, Balance.RAISED_PACE)
	if _to_fork and not _pushes and not driver.rig.is_in_eyes():
		# Rückwärts geht niemand so schnell wie vorwärts.
		pace = minf(pace, Pose.back_pace)
	var rush: float = (acceleration * start_factor if wish else braking) * lerpf(1.0, Balance.LOAD_START, heavy) * Walk.nimble
	if not _pushes and contact.stuck and at.distance_to(joint) > Walk.reach.y:
		# Das Gerät hängt am gestreckten Arm. Wer zur Seite will, tritt zügig um den Griff herum.
		var round := out.cross(Vector3.UP)
		var share := wish.dot(round)
		if absf(share) > Walk.sideways * wish.length():
			wish = round * signf(share) * wish.length()
	_walk = _walk.move_toward(wish * pace, rush * delta)
	if _pushes and _to_fork and not _faces_jack():
		# Erst umdrehen, dann schieben. So lange bremst das Gerät.
		_walk = Vector3.ZERO
		_drawn = move_toward(_drawn, 0.0, braking * delta)
		at = Drawbar.place(joint, steer, Drawbar.length(joint, at))
	elif _pushes:
		_drawn = -minf(_walk.length(), pace)
		var off := (from.basis.z).signed_angle_to(wish, Vector3.UP)
		var goal := Drawbar.push_swing(off, Walk.guide, max_steer)
		if absf(off) < Walk.straight and Assist.docks():
			speed = minf(speed, -0.01)
			goal = lerpf(goal, Docking.steer(self, -1.0, 0.0) * max_steer, 0.0 if contact.inside else 1.0) if Docking.steer(self, -1.0, 0.0) != 0.0 else goal
		var swung := move_toward(steer, goal, pace * Walk.round / Walk.reach.x * delta)
		at = Drawbar.place(joint, swung, move_toward(Drawbar.length(joint, at), Walk.reach.x, pace * delta))
	else:
		at = from.affine_inverse() * _clear_of_walls(_stand + _walk * delta)
		var held := Drawbar.hold(joint, at, Vector2(0.0, INF), max_steer)
		var wanted := Drawbar.pull(Drawbar.length(joint, held), Walk.reach, delta)
		# Weiter schwenkt die Deichsel nicht: Dann nimmt sie das Gerät mit herum.
		var beyond := absf(angle_difference(Drawbar.swing(joint, held), Drawbar.swing(joint, at)))
		wanted = maxf(maxf(wanted, 0.0), beyond * wheelbase / delta if wish else 0.0)
		# Das Gerät ist träge: Es ruckt nicht an, und losgelassen rollt es aus.
		_drawn = move_toward(_drawn, clampf(wanted, -max_reverse, pace * 1.2), (braking if absf(wanted) < absf(_drawn) else acceleration * 3.0) * delta)
		if _drawn > 0.0 and Drawbar.length(joint, held) < Walk.squeezes:
			# Kommt die Person nicht weiter, fährt das Gerät ihr nicht in die Beine.
			_drawn = move_toward(_drawn, 0.0, braking * 3.0 * delta)
		at = held
	var turned := Drawbar.swing(joint, at)
	var held_up := false
	if turned != steer:
		var deep := _head_depth(turned)
		held_up = deep > Walk.grazes and deep >= _head_depth(steer)
	if not held_up:
		steer = turned
		_head.position = _fit_head(_head.shape, steer)
	speed = _drawn * cos(steer)
	_brakes = brake and absf(speed) > 0.1
	if absf(_drawn) > 0.001:
		_roll(_drawn * sin(steer) / wheelbase * delta, signf(_drawn), steer / max_steer, brake, old_speed, delta)
		# Was das Gerät nicht schafft, schafft auch das Vorderrad nicht.
		if absf(speed) < absf(_drawn * cos(steer)) - 0.001:
			_drawn = speed / maxf(cos(steer), 0.2)
	else:
		_sway(Vector2.ZERO, delta)
	at = Drawbar.hold(joint, global_transform.affine_inverse() * (to_global(at) if _pushes else _stand + _walk * delta), Walk.reach if _pushes else Vector2(_closest(), (Walk.reach as Vector2).y), max_steer)
	if _pushes or held_up:
		at = Drawbar.place(joint, steer, Drawbar.length(joint, at))
	elif wish == Vector3.ZERO and _still > Pose.waits and _to_fork and not driver.rig.is_in_eyes():
		# Wer steht, tritt an den Griff heran. Beim nächsten Losgehen macht man so den ersten Schritt vor dem Gerät.
		at = Drawbar.place(joint, steer, move_toward(Drawbar.length(joint, at), minf(Pose.stands, Drawbar.length(joint, at)), Pose.steps_in * delta))
	# Der Körper geht neben der Deichsel. Stößt er an, weicht man auf seiner Seite aus, sonst geriete der Pfosten zwischen ihn und den Weg.
	var beside := Vector3.ZERO if _pushes else global_basis * _aside
	var stands := global_transform * at
	if _out_of(stands, Layers.SOLID | Layers.LOOSE | Layers.STAFF).length() > 0.0:
		stands = _clear_of_walls(stands + beside) - beside
	stands = _clear_of_walls(stands)
	_hemmed = stands.distance_to(global_transform * at) > 0.01
	_stand = Vector3(stands.x, global_position.y, stands.z)
	var went := (_stand - before) / delta
	_blocked = _blocked + delta if wish and went.length() < pace * 0.3 else 0.0
	# Nur wer seitlich um die Deichsel herum will, zwängt sich durch. Wer gegen ein Hindernis läuft, bleibt stehen.
	var passes := _blocked > 0.0 and absf(ways.dot(out)) < 0.6
	_tight = move_toward(_tight, 1.0 if passes else 0.0, delta * (5.0 if passes else 0.3))
	if went.length() < _walk.length():
		_walk = _walk.move_toward(went * Vector3(1, 0, 1), braking * 4.0 * delta)


## So dicht kommt man an das Gelenk, ohne zu schieben: mit Blick zum Gerät hinter der steilen Deichsel, sonst mit dem Arm nach hinten.
func _closest() -> float:
	var near_by: float = lerpf(Walk.beside, Walk.squeezes, _tight)
	var far := Drawbar.length(HandJackModel.JOINT, _spot)
	# Man geht nie innen am Griff vorbei, sonst läge er hinter dem Rücken: Näher kommt man erst, wenn die Deichsel steiler steht.
	var grip := HandJackModel.LONG * sin(_tilt_now) - HandJackModel.PIVOT.z
	# Im Bogen kürzt die Person auf der Sehne ab. Darum führt der kleine Zuschlag sie weich wieder nach außen.
	var outward := 0.0 if _to_fork and _faces_jack() or _hemmed else float(Pose.outward) * (1.0 - _tight)
	near_by = maxf(near_by, minf(far + outward, grip + (Pose.gap as Vector4).x))
	return near_by if _to_fork else clampf(far, near_by, maxf(near_by, (Walk.reach as Vector2).x))


## Schiebt die Person aus Wänden, Regalen, Paletten und anderen Leuten heraus.
func _clear_of_walls(place: Vector3) -> Vector3:
	return place + _out_of(place, Layers.SOLID | Layers.LOOSE | Layers.STAFF)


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


## Wie tief der Rollkopf mit diesem Einschlag irgendwo steckt. Heraus darf er immer, tiefer hinein nie.
func _head_depth(swing: float) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	var at := _fit_head(_probe, swing)
	query.shape = _probe
	query.transform = global_transform * Transform3D(Basis.IDENTITY, at)
	query.collision_mask = Layers.WORLD | Layers.VEHICLE
	query.exclude = [get_rid()]
	var points := get_world_3d().direct_space_state.collide_shape(query, 8)
	var deep := 0.0
	for i in range(0, points.size(), 2):
		deep = maxf(deep, ((points[i + 1] - points[i]) * Vector3(1, 0, 1)).length())
	# Eine flache Palette läge nur in der Höhe an: Für Paletten zählt der Grundriss.
	var rect := Shoving.rect(query.transform, Vector2(_probe.size.x, _probe.size.z))
	for pallet: Pallet in contact._near():
		deep = maxf(deep, Shoving.overlap(rect, Shoving.rect_of(pallet)).get("depth", 0.0))
	return deep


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


func _middle(place: Vector3) -> Vector3:
	return place * Vector3(1, 0, 1) + Vector3.UP * (Walk.body.y / 2.0 + 0.06)


func _animate(delta: float) -> void:
	var led := is_led()
	nearness = move_toward(nearness, 1.0 if near else 0.0, delta * Balance.CREW_CLOSES_IN)
	if led and not _led:
		# Wer zugreift, geht das letzte Stück zur Deichsel, statt zu springen.
		if driver:
			_stand = driver.global_position
			_walk = Vector3.ZERO
			_drawn = 0.0
			_joined = false
			_spot = (global_transform.affine_inverse() * driver.global_position) * Vector3(1, 0, 1)
		elif is_instance_valid(worker):
			_spot = (global_transform.affine_inverse() * (worker as Node3D).global_position) * Vector3(1, 0, 1)
			# Der Versatz vom letzten Mal steckt darin schon.
			_aside = Vector3.ZERO
			seat = _spot
		# Gegriffen wird die stehende Deichsel von vorn, mit Blick zum Gerät.
		_to_fork = true
		_backed = 0.0
		_swaps = false
		_spin = 0.0
		walker_turn = steer + PI
	_led = led
	if led:
		_face(delta)
		var last := seat
		if driver:
			_spot = (global_transform.affine_inverse() * _stand) * Vector3(1, 0, 1)
		else:
			if _grips:
				# Wer hält, geht mit, wenn die Deichsel schwenkt.
				var hinge := HandJackModel.JOINT * Vector3(1, 0, 1)
				_spot = hinge + (_spot - hinge).rotated(Vector3.UP, steer - _swung)
			_spot = _spot.move_toward(_goal(), maxf(Balance.CREW_AT_THE_DRAWBAR - absf(speed) * 0.5, 0.8) * delta if staffed else maxf(Walk.pace * delta, _spot.distance_to(_goal()) * 0.12))
		# Gezogen geht man neben der Deichsel, der Arm liegt schräg nach hinten.
		# Beim Umdrehen bleibt man daneben, sonst ginge der Griff durch den Bauch.
		var beside := Vector3(0.0 if _to_fork and _faces_jack() else _side() * float(Pose.beside), 0, 0)
		if staffed and not _to_fork:
			beside.x -= (Walk.pull as Vector3).x
		beside = Basis(Vector3.UP, steer) * beside
		var room := _room_beside(beside) if driver else 1.0
		beside *= room
		# Wo es eng wird, rückt man zügig an die Deichsel heran.
		_aside = _aside.move_toward(beside, float(Pose.sidles) * (2.0 if room < 1.0 else 1.0) * delta)
		_lifted = move_toward(_lifted, 1.0 if _swaps else _strains, 3.0 * delta)
		_aside += _step_aside(_spot + _aside)
		# Zieht eine Hand hinter dem Rücken, reicht sie weiter, als wenn beide vor dem Bauch greifen.
		var gap: Vector4 = Pose.gap
		_arm = move_toward(_arm, gap.w if _swaps else gap.z if _to_fork or _grip_ahead() else gap.y, Pose.sidles * delta)
		_aside += _off_the_grip(_spot + _aside)
		if not driver:
			# Schieben Regal und Arm gegeneinander, geht das Personal zügig dorthin, statt zu springen. Gegriffen wird erst am Platz.
			# Beim Rangieren wartet StaffDrive, bis er am Platz steht. Weiter daneben ginge es nie los.
			var to := _spot + (_aside.limit_length(Pose.tight) if near else _aside)
			var at := (last * Vector3(1, 0, 1)).move_toward(to, float(Pose.hurries) * delta)
			_aside = at - _spot
			_reaches = _grips or at.distance_to(to) < 0.02
		seat = _spot + _aside
		# Auf der Auffahrt steht man höher oder tiefer als das Gerät.
		seat.y = Hall.ground_at(to_global(seat)) - global_position.y
		_pace(last, delta)
	var close := led and (_joined if driver else _reaches and _spot.distance_to(_goal()) < Walk.close)
	_grips = close
	_swung = steer
	_walker.position = _middle(_spot)
	_walker.disabled = not close
	hands.assign(_held() if close else [])
	_tilt_now = move_toward(_tilt_now, _lean_to_hand() if close else HandJackModel.UPRIGHT, delta * (Pose.tilt if close else Walk.tilt))
	# Auch beim Personal springt der Daumen nicht von einem Anschlag zum anderen.
	_thumb = move_toward(_thumb, wish if close else 0.0, Balance.THUMB_BACK * delta)
	model.point(steer, _tilt_now, _thumb)
	# Die Deichsel steigt erst, wenn man ihr zugewandt ist. Vorher zöge sie den Ellbogen hinter dem Rücken hoch.
	_loosened = move_toward(_loosened, 0.0 if _to_fork and _faces_jack() else 1.0, Pose.settles * delta)
	model.loosen(smoothstep(0.0, 1.0, _loosened))
	model.press(0 if _to_fork or _left_pulls else 1, lifting, delta)


## Auf welcher Seite der Deichsel man beim Ziehen geht: −1, wenn die rechte Hand hält.
func _side() -> float:
	return 1.0 if _left_pulls != _swaps else -1.0


## Schaut man schon zum Gerät, soweit es zum Greifen mit beiden Händen nötig ist?
func _faces_jack(slack := 0.0) -> bool:
	return absf(angle_difference(walker_turn, steer + PI)) < Pose.joins + slack


## [links, rechts]. Jede Hand hat ihr Ende des Bügels und behält es, auch wenn der Körper sich umdreht. Zum Gerät hin halten beide.
func _held() -> Array[Node3D]:
	var result: Array[Node3D] = [model.grips[1], model.grips[0]]
	if _to_fork and _swaps and _both:
		# Wer sich mitten im Handwechsel umdreht, bringt ihn zu Ende.
		pass
	elif _to_fork:
		# Die zweite Hand kommt erst dazu, wenn man sich dem Griff zugewandt hat und er hoch genug ist.
		if not _both and _tilt_now > Pose.raised or not _faces_jack(0.3 if _both else 0.0):
			result[1 if _left_pulls else 0] = null
	else:
		var across := _across()
		if not _swaps or absf(across) > Pose.overlap and across * _side() < 0.0:
			result[1 if _left_pulls else 0] = null
	_both = result[0] != null and result[1] != null
	_firm = _firm + get_physics_process_delta_time() * Balance.HAND_REACHES if _both else 0.0
	return result


## Der Körper zeigt dorthin, wohin man geht, in der Ich-Ansicht dorthin, wohin man schaut. Wer schiebt, schaut zur Gabel.
func _face(delta: float) -> void:
	var goal := 0.0
	var turns := _to_fork
	# Der Weg der Person, nach links positiv, von der Deichsel aus gesehen
	var way := NAN
	if driver:
		_still = 0.0 if _walk.length() > 0.2 else _still + delta
		if driver.rig.is_in_eyes():
			way = angle_difference(global_rotation.y, driver.rig.yaw)
			var away := cos(way - steer)
			if absf(away) > Walk.look:
				_to_fork = away < 0.0
		elif _still == 0.0:
			way = angle_difference(global_rotation.y, atan2(-_walk.x, -_walk.z))
			if _pushes:
				_to_fork = true
				_backed = 0.0
			elif _to_fork:
				# Losgegangen wird rückwärts, mit beiden Händen. Erst nach einem Schritt dreht man sich um, langsam rangiert nie.
				_backed += _walk.length() * delta
				_to_fork = _backed < Pose.backs or _walk.length() < Pose.slow or _tilt_now < Pose.lowered
				if _to_fork:
					way += PI
			elif Drawbar.length(HandJackModel.JOINT, _spot) < Pose.close:
				# Dicht davor führt man die steile Deichsel mit beiden Händen vor der Brust.
				_to_fork = true
				_backed = 0.0
		elif _still > Pose.waits:
			_to_fork = true
			_backed = 0.0
		_tugs = move_toward(_tugs, 1.0 if _to_fork and _drawn > 0.05 else 0.0, 3.0 * delta)
		if not is_nan(way):
			var off := angle_difference(steer + (PI if _to_fork else 0.0), way)
			# Rückwärts schaut man zum Gerät, gleich wohin man geht.
			goal = clampf(off, -Walk.twists, Walk.twists) * (0.4 if _to_fork else 1.0)
			_choose_hand(off, turns != _to_fork)
			if not _to_fork and goal * _side() < 0.0:
				# Dreht man sich von der Hand am Griff weg, reicht der Arm sonst nicht.
				goal *= 0.5
			if _swaps or _wrong > 0.0:
				# Beim Handwechsel steht man gerade vor dem Griff, damit beide Hände hinkommen.
				goal = 0.0
		elif not _to_fork:
			goal = clampf(angle_difference(steer, walker_turn), -Walk.twists, Walk.twists)
	elif near or absf(speed) > 0.2:
		# Ganz nah am Gerät steht die Deichsel steil. Dann schaut man zu ihr hin, statt hinter dem Rücken auf Schulterhöhe zu greifen.
		# Auch das Personal geht erst einen Schritt rückwärts und lässt die Deichsel dabei sinken, bevor es sich umdreht.
		_backed = 0.0 if near or speed < 0.0 else _backed + absf(speed) * delta
		_to_fork = near or speed < 0.0 or _to_fork and (_backed < Pose.backs or _tilt_now < Pose.lowered)
	var left := angle_difference(walker_turn, steer + (PI if _to_fork else 0.0) + goal)
	# Man dreht sich immer von der haltenden Hand weg. So bleibt sie am Griff, statt sich um den Körper zu wickeln.
	var free := _side() * (1.0 if _to_fork else -1.0)
	if absf(left) > PI * 0.6 and signf(left) != free and not (driver and driver.rig.is_in_eyes()):
		left += free * TAU
	# In der Ich-Ansicht folgt der Körper dem Blick und darf nicht nachhinken.
	var most: float = Walk.turn if driver and driver.rig.is_in_eyes() else Pose.turn
	_spin = move_toward(_spin, clampf(left * 6.0, -most, most), Pose.turns * delta)
	walker_turn = wrapf(walker_turn + (left if absf(left) < absf(_spin * delta) else _spin * delta), -PI, PI)


## off: So weit nach links weicht der Weg von der Deichsel ab. Beim Umdrehen nimmt man die Hand, die danach hinten liegt.
func _choose_hand(off: float, turns_round: bool) -> void:
	if turns_round and not _to_fork:
		_swaps = false
		if _firm < 1.0:
			# Nur eine Hand hält schon fest: Die lässt jetzt nicht los.
			pass
		elif driver.rig.is_in_eyes():
			_left_pulls = angle_difference(walker_turn, steer) < 0.0
		elif absf(off) > 0.2:
			_left_pulls = off > 0.0
	elif not _to_fork and not _swaps:
		_wrong = _wrong + get_physics_process_delta_time() if absf(off) > Walk.swaps and _left_pulls != (off > 0.0) else 0.0
		_swaps = _wrong > Pose.puts_up
	elif _to_fork and _swaps and not _both:
		_swaps = false
	if _swaps and _firm >= 1.0 and (_to_fork or _across() * _side() > 0.0):
		_swaps = false
		_left_pulls = not _left_pulls


## So weit rückt man vom Platz an der Deichsel weg, um nicht in Wand, Regal oder Palette zu stehen. Das Fahrzeug merkt davon nichts.
func _step_aside(from: Vector3) -> Vector3:
	return (global_basis.inverse() * _out_of(to_global(from), _blockers())).limit_length(float(Walk.aside) * (0.3 if driver else 1.0))


func _blockers() -> int:
	return Layers.SOLID | (Layers.STAFF if driver else 0)


## Wie viel vom Schritt neben die Deichsel (0 bis 1) hier Platz hat.
## Man sieht voraus: Passt der Weg an einem Pfosten vorbei, der Körper daneben aber nicht, rückt man vorher heran.
func _room_beside(beside: Vector3) -> float:
	var ahead := global_basis.inverse() * _walk.normalized() * float(Pose.foresees) if _walk.length() > 0.2 else Vector3.ZERO
	if _out_of(to_global(_spot + ahead), _blockers()).length() > 0.02:
		ahead = Vector3.ZERO
	for part: float in [1.0, 0.75, 0.5, 0.25]:
		# Der freie Arm steht etwas weiter ab als der Körper.
		var place := _spot + beside * part + beside.normalized() * 0.06
		if _out_of(to_global(place), _blockers()).length() < 0.02 and (not ahead or _out_of(to_global(place + ahead), _blockers()).length() < 0.02):
			return part
	return 0.0


## Mitte des Griffs, senkrecht auf den Boden gelotet. Auf der Schräge kippt das Gerät, die Person steht gerade.
func _grip_middle() -> Vector3:
	var grip := to_local((model.grips[0].global_position + model.grips[1].global_position) / 2.0)
	var up := global_basis.inverse() * Vector3.UP
	return grip - up * grip.y / up.y


## Liegt der Griff vor dem Bauch statt hinter dem Rücken?
func _grip_ahead() -> bool:
	return (Basis(Vector3.UP, walker_turn) * Vector3.FORWARD).dot(_grip_middle() - _spot - _aside) > 0.0


## So weit steht die Person rechts von der Mitte des Griffs.
func _across() -> float:
	return (Basis(Vector3.UP, -steer) * (_spot + _aside - _grip_middle())).x


## Der Griff stößt nie in den Bauch und bleibt immer in Reichweite, auch wenn eine Wand die Person an ihn drängt.
func _off_the_grip(from: Vector3) -> Vector3:
	# Auf der Schräge kippt der Griff mit dem Gerät. Darum zählt, wo er wirklich ist.
	var grip := _grip_middle()
	var off := (from - grip) * Vector3(1, 0, 1)
	if off.length() < 0.02:
		off = Basis(Vector3.UP, steer) * Vector3(0, 0, -0.02)
	var nearest := (Pose.gap as Vector4).x
	var to := off.normalized() * clampf(off.length(), nearest, _arm)
	# Es zählt die Schulter der Hand, die hält. Liegt der Griff auf der anderen Seite, rückt man nach, bis der Arm reicht.
	var right := Basis(Vector3.UP, walker_turn) * Vector3.RIGHT * SHOULDER.x
	# Je tiefer der Griff, desto weniger bleibt dem Arm zur Seite.
	var drop := SHOULDER.y - (model.grips[0].global_position.y - Hall.ground_at(to_global(from)))
	var spans := sqrt(maxf(SPANS * SPANS - drop * drop, 0.04))
	_strains = 0.0
	for side: float in [-1.0, 1.0]:
		if _both or (side < 0.0) == _left_pulls:
			var arm := to + right * side
			_strains = maxf(_strains, smoothstep(spans - 0.08, spans + 0.04, arm.length()))
			to -= arm.normalized() * maxf(arm.length() - spans, 0.0)
	if to.length() < nearest:
		to = (to if to.length() > 0.02 else off).normalized() * nearest
	return to - off


func _out_of(place: Vector3, mask: int) -> Vector3:
	_figure.radius = Walk.figure
	_figure.height = 1.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _figure
	query.collision_mask = mask
	query.exclude = [get_rid()]
	var out := Vector3.ZERO
	for turn in 4:
		query.transform = Transform3D(Basis.IDENTITY, place + Vector3.UP * 0.9 + out)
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
	return out


## Tempo der Füße über dem Boden, in Blickrichtung des Körpers.
func _pace(last: Vector3, delta: float) -> void:
	var over := (seat - last) * Vector3(1, 0, 1) / maxf(delta, 0.001)
	var yaw := speed * tan(steer) / wheelbase
	over += Vector3(0, 0, -speed) + Vector3(yaw * (seat.z - axle_z), 0, -yaw * seat.x)
	var facing := Basis(Vector3.UP, -walker_turn) * over
	var ahead := -facing.z
	walk_way = walk_way.lerp(Vector2(facing.x, ahead).limit_length(1.0), 1.0 - exp(-12.0 * delta))
	var going := _drawn if driver else speed
	pulls = lerpf(pulls, clampf(going / maxf(max_forward, 0.1), -1.0, 1.0), 1.0 - exp(-12.0 * delta))
	var wanted := over.length() * (-1.0 if ahead < -0.05 else 1.0)
	steps_pace = lerpf(steps_pace, wanted, 1.0 - exp(-12.0 * delta))
