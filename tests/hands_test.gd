extends TestCase
## Hände am Steuer: Sie schließen sich um Griffe und Knäufe, Daumen und Füße fahren, und das Lenkrad läuft weich.

## Länge des letzten Fingerglieds
const FINGER_TIP := 0.022
const FREE := Vector3(0, 0, 8)

var _game: Game
var _player: Player


func test_hands_close_around_every_grip() -> void:
	await _start()
	for vehicle: Vehicle in [_vehicle("Ameise"), _game.add_vehicle(LongJack.new(), FREE + Vector3(6, 0, 0), 0.0)]:
		await _board(vehicle)
		for keys: Array in [[], [KEY_W], [KEY_A], [KEY_D, KEY_S]]:
			for key: Key in keys:
				_send(key, true)
			await _seconds(0.7)
			for i in 2:
				var worst := await _measure(vehicle, i)
				check(worst.near > 0.007, "%s %s, Hand %d: Finger %.1f cm im Griff" % [vehicle.title, keys, i, -worst.near * 100.0])
				check(worst.far < 0.02, "%s %s, Hand %d: Finger %.1f cm daneben" % [vehicle.title, keys, i, worst.far * 100.0])
				check(worst.bent > 1.9, "%s %s, Hand %d: Finger reichen nur %.0f Grad herum" % [vehicle.title, keys, i, rad_to_deg(worst.bent)])
				check(worst.thumb < 0.016, "%s %s, Hand %d: Daumen %.1f cm neben dem Schalter" % [vehicle.title, keys, i, worst.thumb * 100.0])
			for key: Key in keys:
				_send(key, false)
			await _seconds(0.3)
		vehicle.speed = 0.0
		_player.leave()
		_place(vehicle, Vector3(18, 0, 6))


## Tasten: Der Schalter läuft an und federt zurück. Trigger: Sein Weg gilt sofort, und halb gedrückt fährt halb so schnell.
func test_hands_thumb_switch_is_the_throttle() -> void:
	await _start()
	var jack := _vehicle("Ameise") as PalletJack
	await _board(jack)
	_send(KEY_W, true)
	await physics_frames(3)
	check(jack.wish > 0.05 and jack.wish < 0.7, "springt auf %.2f" % jack.wish)
	await _seconds(0.5)
	check(jack.wish == 1.0 and is_equal_approx(jack._tiller._switches[1].rotation.x, -Balance.THUMB_TURN), "Schalter nicht am Anschlag")
	await _seconds(1.5)
	var fast := jack.speed
	_send(KEY_W, false)
	await _seconds(0.25)
	check(jack.wish == 0.0 and jack._tiller._switches[1].rotation.x == 0.0, "federt nicht zurück: %.2f" % jack.wish)
	check(jack.speed < fast - 0.2, "bremst nach dem Loslassen nicht")
	_send(KEY_S, true)
	await physics_frames(2)
	check(jack.wish < 0.0 and jack._tiller._switches[1].rotation.x > 0.0, "dreht nicht zum Fahrer hin")
	_send(KEY_S, false)
	await _seconds(0.4)
	_place(jack, FREE)
	jack.speed = 0.0
	Pad.active = true
	_pull(0.5)
	await physics_frames(2)
	check(absf(jack.wish - 0.5) < 0.12, "Trigger halb ergibt %.2f" % jack.wish)
	await _seconds(2.0)
	check(absf(jack.speed - jack.max_forward * jack.wish) < 0.25, "halber Schalter fährt %.1f m/s" % jack.speed)
	_pull(0.0)
	Pad.active = false


## Heben: Der linke Daumen geht zur Taste, die rechte Hand bleibt am Schalter.
func test_hands_left_thumb_presses_the_keys() -> void:
	await _start()
	var jack := _vehicle("Ameise") as PalletJack
	await _board(jack)
	var left := jack.hands[0].position
	var right := jack.hands[1].position
	_send(KEY_R, true)
	await _seconds(0.22)
	check(jack._tiller._press > 0.9 and jack.hands[0].position.distance_to(left) > 0.05, "Daumen bleibt beim Heben am Schalter")
	check(jack.hands[1].position.is_equal_approx(right), "rechte Hand lässt los")
	_send(KEY_R, false)
	await _seconds(1.0)
	check(jack.hands[0].position.is_equal_approx(left), "linke Hand kommt nicht zurück")


func test_hands_bt_steers_with_a_crank_and_drives_with_pedals() -> void:
	await _start()
	var bt: LongJack = _game.add_vehicle(LongJack.new(), FREE, 0.0)
	await _board(bt)
	var turned := 0.0
	var before: float = bt._parts.knob.rotation.y
	_send(KEY_A, true)
	for i in 80:
		await physics_frames(1)
		turned += absf(angle_difference(before, bt._parts.knob.rotation.y))
		before = bt._parts.knob.rotation.y
		check(bt.hands[0].global_position.distance_to((bt._parts.knob as Node3D).to_global(BtModel.CRANK)) < 0.001, "Hand verlässt den Knauf")
	_send(KEY_A, false)
	check(turned > TAU, "Kurbel dreht nur %.1f rad" % turned)
	for key: Key in [KEY_W, KEY_S]:
		_send(key, true)
		await _seconds(0.4)
		var pressed := 0 if key == KEY_W else 1
		check(is_zero_approx(bt._parts.pedals[pressed].rotation.z) and bt._parts.pedals[1 - pressed].rotation.z > 0.2, "falsches Pedal bei %s" % OS.get_keycode_string(key))
		_send(key, false)
		await _seconds(0.3)


## Der Einschlag läuft weich an und aus, ist dabei aber kaum langsamer als ohne.
func test_hands_wheel_starts_and_stops_softly() -> void:
	await _start()
	for title: String in ["Ameise", "Gabelstapler"]:
		var vehicle := _vehicle(title)
		_place(vehicle, FREE)
		vehicle.set_physics_process(false)
		var steps: Array[float] = []
		while absf(vehicle.steer) < vehicle.max_steer - 0.001 and steps.size() < 200:
			var before := vehicle.steer
			vehicle.drive(0.0, 1.0, false, 1.0 / 60)
			steps.append(vehicle.steer - before)
		var most := vehicle.steer_speed / 60
		check(steps[0] < most * 0.5 and steps[-1] < most * 0.7 and steps.max() > most * 0.95, "%s lenkt ruckartig" % title)
		check(steps.size() / 60.0 < vehicle.max_steer / vehicle.steer_speed + 0.12, "%s braucht %.2f s" % [title, steps.size() / 60.0])
		vehicle.set_physics_process(true)
		_place(vehicle, Vector3(18, 0, 6))


## Handgelenke bleiben an jedem Fahrzeug, über den ganzen Lenkweg, beim Heben und Hupen in ihren Grenzen, ohne dass die Regel
## in WorkerRig._place_hand hart eingreifen muss. Sonst läge die Hand nicht mehr am Griff.
func test_hands_wrists_on_the_jack() -> void:
	await _start()
	await _wrists(_vehicle("Ameise"))


func test_hands_wrists_on_the_bt() -> void:
	await _start()
	await _wrists(_game.add_vehicle(LongJack.new(), FREE, 0.0))


func test_hands_wrists_on_the_forklift() -> void:
	await _start()
	await _wrists(_vehicle("Gabelstapler"))


func test_hands_wrists_on_the_bicycle() -> void:
	await _start()
	await _wrists(_vehicle("Fahrrad"))


func test_hands_wrists_on_the_scrubber() -> void:
	await _start()
	await _wrists(_vehicle("Scheuersaugmaschine"))


## Das Rad der Ameise dreht um seine Mitte. Nur die innere Hand greift um, die äußere behält das Gas.
func test_hands_wheel_turns_like_a_car() -> void:
	await _start()
	var jack := _vehicle("Ameise") as PalletJack
	await _board(jack)
	var middle := jack._tiller.global_transform * Tiller.CENTRE
	_send(KEY_A, true)
	var loose := 0
	for i in 60:
		await physics_frames(1)
		check(jack._tiller.holds.open(0) < 0.01 or jack._tiller.holds.open(1) < 0.01, "beide Hände los")
		loose += int(jack._tiller.holds.open(0) > 0.01)
	check((jack._tiller.global_transform * Tiller.CENTRE).distance_to(middle) < 0.001, "Rad schwenkt")
	check(jack._tiller.turned > deg_to_rad(90.0), "Rad dreht nur %.0f Grad" % rad_to_deg(jack._tiller.turned))
	check(loose > 5 and loose < 20 and jack._tiller.holds.at_home(0) < 0.01, "linke Hand greift nicht um")
	check(jack._tiller.holds.at_home(1) > 0.99, "rechte Hand verlässt den Schalter")
	_send(KEY_A, false)
	await _seconds(0.9)
	check(is_zero_approx(jack._tiller.turned) and jack._tiller.holds.at_home(0) > 0.99, "Rad oder Hand kommt nicht zurück")


## Losgelassen bremst das Fahrzeug von selbst: Ameise in höchstens 3, BT in höchstens 6 Metern aus voller Fahrt.
func test_hands_letting_go_brakes() -> void:
	await _start()
	var bt: LongJack = _game.add_vehicle(LongJack.new(), FREE + Vector3(6, 0, 0), 0.0)
	for pair: Array in [[_vehicle("Ameise"), 3.4], [bt, 6.0]]:
		var vehicle: Vehicle = pair[0]
		vehicle.set_physics_process(false)
		vehicle.speed = vehicle.max_forward
		var way := 0.0
		while vehicle.speed > 0.0 and way < 30.0:
			vehicle.drive(0.0, 0.0, false, 1.0 / 60)
			way += vehicle.speed / 60
		print("    Ausrollen %s: %.1f m" % [vehicle.title, way])
		check(way < pair[1], "%s rollt %.1f m" % [vehicle.title, way])


func clean_up() -> void:
	for key: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_R, KEY_F, KEY_G]:
		_send(key, false)
	Pad.active = false


## Abstand der Fingerglieder zum Mantel, wie weit sie gekrümmt sind und wie weit die Daumenkuppe daneben liegt.
func _measure(vehicle: Vehicle, i: int) -> Dictionary:
	var skeleton: Skeleton3D = _player.find_children("*", "Skeleton3D", true, false)[0]
	var side := "L" if i == 0 else "R"
	var grip := vehicle.hands[i] as HandGrip
	var rig: WorkerRig = skeleton.find_children("*", "WorkerRig", true, false)[0]
	var result := {"near": INF, "far": -INF, "bent": INF, "thumb": 0.0}
	var look := func() -> void:
		# Gezeichnet wird zwischen zwei Physikschritten, auch der Griff.
		var at_grip := grip.get_global_transform_interpolated()
		var axis := at_grip.basis.x.normalized()
		for finger: String in ["1", "2", "3"]:
			var joints: Array[Vector3] = []
			for joint: String in ["", "1", "2"]:
				joints.append(skeleton.get_global_transform_interpolated() * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Finger%s%s" % [side, finger, joint])).origin)
			for at: Vector3 in joints.slice(1):
				var off := at - at_grip.origin
				var away := (off - axis * off.dot(axis)).length() - grip.radius
				result.near = minf(result.near, away)
				result.far = maxf(result.far, away - WorkerRig.FINGER_THICK)
			# Winkel um das Rohr vom Knöchel bis zur Fingerkuppe
			var last := skeleton.find_bone("Bip01 %s Finger%s2" % [side, finger])
			var way: Vector3 = rig._bone_way(skeleton, last, skeleton.get_bone_name(last), skeleton.get_bone_global_pose(last))
			var tip := joints[2] + (skeleton.global_basis * way).normalized() * FINGER_TIP
			var angle := 0.0
			var points: Array[Vector3] = joints + ([tip] as Array[Vector3])
			for k in 3:
				angle += (points[k] - at_grip.origin).slide(axis).signed_angle_to((points[k + 1] - at_grip.origin).slide(axis), axis)
			result.bent = minf(result.bent, absf(angle))
		if grip.thumb:
			var last := skeleton.get_global_transform_interpolated() * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Finger02" % side)).origin
			result.thumb = maxf(last.distance_to(grip.thumb.get_global_transform_interpolated().origin) - WorkerRig.THUMB_TIP, 0.0)
	skeleton.skeleton_updated.connect(look, CONNECT_ONE_SHOT)
	await get_tree().process_frame
	await get_tree().process_frame
	return result


func test_hands_wrists_on_the_twin_jack() -> void:
	await _start()
	await _wrists(_game.add_vehicle(TwinJack.new(), FREE + Vector3(6, 0, 0), 0.0))


func _wrists(vehicle: Vehicle) -> void:
	await _board(vehicle)
	var rig: WorkerRig = _player.find_children("*", "WorkerRig", true, false)[0]
	# Die Ellbogen bleiben außerhalb des Oberkörpers.
	var near := INF
	var near_now := [INF, INF]
	var skeleton := rig.get_skeleton()
	var look := func() -> void:
		for i in 2:
			var elbow := skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Forearm" % ["L", "R"][i])).origin
			near_now[i] = WorkerRig.clear_of_body(skeleton, elbow)
	skeleton.skeleton_updated.connect(look)
	await physics_frames(2)
	var most := 0.0
	var little := 0.0
	var thumb := 0.0
	for key: Key in [KEY_A, KEY_D, KEY_W, KEY_S, KEY_R, KEY_F, KEY_G]:
		_send(key, true)
		for i in 40:
			await physics_frames(1)
			for side in 2:
				most = maxf(most, absf(rig.strain[side].x))
				little = maxf(little, rig.strain[side].y)
				thumb = maxf(thumb, -rig.strain[side].y)
				near = minf(near, near_now[side])
		_send(key, false)
		await _seconds(0.3)
	print("    Gelenk %s: beugt %.0f, Daumenseite %.0f, Kleinfingerseite %.0f Grad" % [vehicle.title, rad_to_deg(most), rad_to_deg(thumb), rad_to_deg(little)])
	skeleton.skeleton_updated.disconnect(look)
	print("    Ellbogen %s: Abstand %.2f (1 = am Körper)" % [vehicle.title, near])
	check(near > 1.1, "Ellbogen im Körper: %.2f" % near)
	check(most > 0.0 and most <= Balance.WRIST_BEND, "Handgelenk beugt %.0f Grad" % rad_to_deg(most))
	check(thumb <= Balance.WRIST_THUMB and little <= Balance.WRIST_LITTLE, "Handgelenk knickt zur Seite: %.0f / %.0f Grad" % [rad_to_deg(thumb), rad_to_deg(little)])


func _board(vehicle: Vehicle) -> void:
	_place(vehicle, FREE)
	_player.enter(vehicle)
	_player.rig.zoom = 0.0
	_player.rig.zoom_target = 0.0
	await _seconds(1.2)


func _place(vehicle: Vehicle, at: Vector3) -> void:
	vehicle.speed = 0.0
	vehicle.steer = 0.0
	vehicle.global_transform = Transform3D(Basis.IDENTITY, at)
	vehicle.reset_physics_interpolation()


func _pull(amount: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_TRIGGER_RIGHT
	event.axis_value = amount
	Input.parse_input_event(event)


func _vehicle(title: String) -> Vehicle:
	if title == "Gabelstapler":
		# Im neuen Spiel kommt er erst mit Gang 1.
		_game.lend_forklift()
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		if vehicle.title == title:
			return vehicle
	return null


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_player.crew = null


func _send(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func _seconds(time: float) -> void:
	await physics_frames(roundi(time * 60.0))
