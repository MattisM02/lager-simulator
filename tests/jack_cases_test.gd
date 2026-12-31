extends TestCase
## Sonderfälle an der Hand-Ameise, jeweils bei 15, 30, 60 und 144 Bildern je Sekunde: Immer hält eine Hand, sie rutscht nicht,
## die Füße gleiten nicht, nichts steckt im anderen und nichts zittert.

const FREE := Vector3(0, 0, 7)
const RATES := [15, 30, 60, 144]
## Knochen, die nirgends hineinragen dürfen, mit ihrer Dicke (m)
const BODY := {"Bip01 L Foot": 0.03, "Bip01 R Foot": 0.03, "Bip01 L Calf": 0.05, "Bip01 R Calf": 0.05, "Bip01 L Thigh": 0.06, "Bip01 R Thigh": 0.06,
	"Bip01 Pelvis": 0.1, "Bip01 Spine1": 0.1, "Bip01 Head": 0.08, "Bip01 L Forearm": 0.035, "Bip01 R Forearm": 0.035}

var _game: Game
var _jack: HandJack
var _skeleton: Skeleton3D
var _rig: WorkerRig
var _watch: MotionWatch
var _rate := 60
var _case := ""
var _things: Array[Node] = []
var _probe := SphereShape3D.new()
var _found := {}
var _was := {}
var _close_up := false
var _blind := 0


func clean_up() -> void:
	Engine.time_scale = 1.0
	await super()


## Deichsel bis zum Anschlag, vorwärts und rückwärts.
func test_handjack_case_full_lock() -> void:
	await _each("Voller Einschlag", func() -> void:
		await _go(0.0, 1.0)
		await _go(1.6, 1.2)
		await _go(3.0, 1.2)
		check(absf(_jack.steer) > 0.5, "Kaum eingeschlagen: %.2f" % _jack.steer)
		await _wait(0.8))


## Gleich mit der linken Hand losziehen, dann die Hand wechseln.
func test_handjack_case_starts_with_the_left_hand() -> void:
	await _each("Linke Hand", func() -> void:
		await _go(0.7, 1.8, false, false)
		await _go(-0.9, 1.8)
		await _wait(0.8))


## Immer im Kreis herum, das Gerät dreht fast auf der Stelle.
func test_handjack_case_turns_on_the_spot() -> void:
	await _each("Wenden auf der Stelle", func() -> void:
		var from := _jack.global_rotation.y
		var turned := 0.0
		for i in 12:
			await _go(0.4 * i, 0.4, false, false)
			turned += angle_difference(from, _jack.global_rotation.y)
			from = _jack.global_rotation.y
		_stop()
		check(turned > 1.5, "Dreht sich kaum: %.2f" % turned)
		await _wait(0.8))


## Ziehen, schieben, ziehen, schieben, ohne dazwischen stehen zu bleiben.
func test_handjack_case_changes_direction() -> void:
	await _each("Richtungswechsel", func() -> void:
		await _go(0.0, 1.5, false, false)
		await _go(PI, 1.3, false, false)
		await _go(0.5, 1.5, false, false)
		await _go(PI + 0.5, 1.3)
		await _wait(0.6)
		# Hier rutschten die Füße früher am stärksten. Die Grenze liegt enger als bei den übrigen Fällen und gilt auch bei 15 Bildern.
		var most := 20.0 if _rate >= 30 else 60.0
		check(_watch.slip(0.95) < most, "Richtungswechsel, %d Bilder: Füße rutschen kurz mit %.0f cm/s, erlaubt %.0f" % [_rate, _watch.slip(0.95), most]))


## Rennen und loslassen: Das Gerät bremst, die Deichsel stellt sich auf.
func test_handjack_case_lets_go_at_full_speed() -> void:
	await _each("Loslassen", func() -> void:
		await _go(0.0, 2.4, true)
		var from := _jack.global_position
		check(absf(_jack.speed) > 1.4, "Rennt nicht: %.2f" % _jack.speed)
		var low := _jack._tilt_now
		await _wait(0.9)
		check(absf(_jack.speed) < 0.02 and from.distance_to(_jack.global_position) < 1.0, "Rollt weiter: %.2f m/s nach %.2f m" % [_jack.speed, from.distance_to(_jack.global_position)])
		await _wait(0.8)
		check(_jack._tilt_now < low - 0.2, "Deichsel bleibt unten: %.2f nach %.2f" % [low, _jack._tilt_now]))


## Vor eine Wand laufen und mit dem Gerät an ihr entlang schrammen.
func test_handjack_case_hits_a_wall() -> void:
	await _each("Wand", func() -> void:
		_wall(Vector3(0, 0, -4.2), Vector3(6, 2.5, 0.2))
		await _go(0.0, 2.2, true, false)
		await _go(1.4, 1.2)
		await _wait(0.4))


## Mit der Gabel gegen eine Wand schieben: Man bleibt stehen und zappelt nicht.
func test_handjack_case_pushes_against_a_wall() -> void:
	await _each("Gegen die Wand schieben", func() -> void:
		_wall(Vector3(0, 0, 2.3), Vector3(6, 2.5, 0.2))
		await _go(0.0, 0.9, false, false)
		await _go(PI, 2.4, false, false)
		await _go(PI + 0.9, 1.2)
		await _wait(0.4))


## Am Regalpfosten hängen bleiben und wieder loskommen.
func test_handjack_case_hits_a_shelf() -> void:
	await _each("Regal", func() -> void:
		_wall(Vector3(0.55, 0, -1.6), Vector3(0.12, 2.5, 0.12))
		_wall(Vector3(0.55, 0, -4.3), Vector3(0.12, 2.5, 0.12))
		await _go(-0.35, 1.8, false, false)
		await _go(0.6, 1.4)
		await _wait(0.4))


## Jemand steht im Weg.
func test_handjack_case_meets_a_person() -> void:
	await _each("Person", func() -> void:
		var someone := StaticBody3D.new()
		someone.collision_layer = Layers.STAFF
		var round := CapsuleShape3D.new()
		round.radius = 0.25
		round.height = 1.75
		var shape := CollisionShape3D.new()
		shape.shape = round
		shape.position.y = 0.9
		someone.add_child(shape)
		_put(someone, Vector3(0.1, 0, -3.6))
		await _go(0.0, 2.0, false, false)
		await _go(0.9, 1.2)
		await _wait(0.4))


## Eine Palette schief und nur halb auf der Gabel.
func test_handjack_case_crooked_pallet() -> void:
	await _each("Schief und halb aufgenommen", func() -> void:
		var pallet := _pallet(4, Vector3(0.05, 0, 1.55), 0.16)
		await _wait(0.2)
		await _lift(0.5)
		await _go(0.0, 1.6)
		await _go(1.2, 1.2)
		check(is_instance_valid(pallet), "Palette ist weg")
		await _wait(0.5))


## Dieselbe Strecke leer, mit leerer Palette und schwer beladen.
func test_handjack_case_no_load() -> void:
	await _each("Ohne Palette", _loaded.bind(-1))


func test_handjack_case_empty_pallet() -> void:
	await _each("Leere Palette", _loaded.bind(0))


func test_handjack_case_heavy_load() -> void:
	await _each("Schwere Last", _loaded.bind(60))


## Die schräge Zufahrt vor dem Rolltor, hinunter und wieder herauf.
func test_handjack_case_ramp() -> void:
	await _each("Rampe", func() -> void:
		await _go(PI / 2, 2.2, false, false)
		await _go(PI, 1.0, false, false)
		await _go(-PI / 2, 2.0)
		await _wait(0.6), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-43.0, 0, 16)))


## Zwischen zwei Regalen, keine zwei Meter breit: durch, anhalten, zurück.
func test_handjack_case_narrow_aisle() -> void:
	await _each("Enger Gang", func() -> void:
		for side: float in [-1.0, 1.0]:
			_wall(Vector3(side * 0.95, 0, -1), Vector3(0.1, 2.5, 9))
		await _go(0.0, 1.6, false, false)
		await _go(0.9, 0.8, false, false)
		await _go(PI, 1.4)
		await _wait(0.6))


## Einzelne lange Bilder mitten in der Fahrt.
func test_handjack_case_stutters() -> void:
	await _each("Aussetzer", func() -> void:
		await _go(0.0, 1.4, false, false)
		for i in 4:
			var usual := Engine.time_scale
			_hold_still()
			Engine.time_scale = 6.0
			await physics_frames(1)
			Engine.time_scale = usual
			_hold_still()
			await _go(0.5 * i, 0.5, false, false)
		_stop()
		await _wait(0.4), Transform3D(Basis.IDENTITY, FREE), [60])


func _loaded(crates: int) -> void:
	var pallet: Pallet = null
	if crates >= 0:
		pallet = _pallet(crates, Vector3(0, 0, _jack.load_z), 0.0)
		await _wait(0.2)
		await _lift(0.5)
		check(_jack.load_pallet == pallet, "%s: nicht aufgenommen, Palette bei %s, Gabel %.2f, %s" % [_case, _jack.to_local(pallet.global_position), _jack.fork_height, _jack.load_z])
	await _go(0.0, 1.6, false, false)
	await _go(1.2, 1.2, false, false)
	await _go(PI + 1.0, 1.2)
	await _wait(0.5)


func _each(name: String, way: Callable, from := Transform3D(Basis.IDENTITY, FREE), rates: Array = RATES) -> void:
	starts_new = true
	_game = add_scene("res://scenes/main.tscn")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_game.weather._left = INF
	var player := _game.player
	player.crew = null
	_jack = _game.add_vehicle(HandJack.new(), from.origin, 0.0)
	_skeleton = player.find_children("*", "Skeleton3D", true, false)[0]
	_rig = _skeleton.find_children("*", "WorkerRig", true, false)[0]
	for rate: int in rates:
		_rate = rate
		_case = "%s, %d Bilder" % [name, rate]
		if player.vehicle:
			player.leave()
		for thing: Node in _things:
			if is_instance_valid(thing):
				thing.queue_free()
		_things.clear()
		_jack.load_pallet = null
		_jack.speed = 0.0
		_jack.steer = 0.0
		_jack.fork_height = 0.0
		_jack.global_transform = from
		_jack.rest_on_ground()
		player.rig.zoom = 0.2
		player.rig.zoom_target = 0.2
		player.rig.yaw = from.basis.get_euler().y
		player.global_position = from * Vector3(0.1, 0, -1.7)
		player.enter(_jack)
		await physics_frames(70)
		_found = {"free": 0, "count": 0, "slides": 0.0, "off": 0.0, "body": 0.0, "body_at": "", "legs": 0.0, "legs_at": "", "head": 0.0, "head_at": "", "bar": 0.0, "load": 0.0, "swings": 0, "trembles": 0.0, "lost": 0.0, "floats": 0.0}
		_was = {}
		_watch = MotionWatch.new(_skeleton)
		_watch.legs = _rig.legs
		_skeleton.skeleton_updated.connect(_look)
		Engine.time_scale = 60.0 / rate
		await way.call()
		_stop()
		Engine.time_scale = 1.0
		_skeleton.skeleton_updated.disconnect(_look)
		_judge()


## Geht so lange (s) in diese Richtung. Der Blick dreht sich weich dorthin.
func _go(yaw: float, seconds: float, runs := false, stops := true) -> void:
	Input.action_press("move_forward")
	if runs:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")
	for i in roundi(seconds * _rate):
		_game.player.rig.yaw = lerp_angle(_game.player.rig.yaw, yaw, 1.0 - pow(0.95, 60.0 / _rate))
		await physics_frames(1)
	if stops:
		_stop()


func _stop() -> void:
	Input.action_release("move_forward")
	Input.action_release("sprint")


func _wait(seconds: float) -> void:
	await physics_frames(maxi(1, roundi(seconds * _rate)))


func _lift(seconds: float) -> void:
	Input.action_press("fork_up")
	await _wait(seconds)
	Input.action_release("fork_up")


## Nach einem Aussetzer zählt der Sprung nicht als Zittern oder Rutschen.
func _hold_still() -> void:
	_was = {}


func _wall(at: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	# Diese Schicht hält alles auf außer der Kamera. Sonst rückte sie der Person auf den Leib.
	wall.collision_layer = Layers.VEHICLE
	Geo.collider(wall, size, Vector3(0, size.y / 2.0, 0))
	_put(wall, at)


func _put(thing: Node3D, at: Vector3) -> void:
	_things.append(thing)
	_game.add_child(thing)
	thing.global_position = FREE + at


func _pallet(crates: int, at: Vector3, askew: float) -> Pallet:
	var goods: Array[StringName] = []
	for i in crates:
		goods.append(&"aepfel")
	var pallet := _game._add_pallet(goods, _jack.global_transform * Transform3D(Basis(Vector3.UP, askew), at))
	_things.append(pallet)
	return pallet


func skeleton_hand(bone: int) -> Vector3:
	return _skeleton.get_bone_global_pose(bone).origin


func _look() -> void:
	if _rig._arm_step == 0.0:
		return
	var world := _skeleton.global_transform
	_watch.measure(1.0 / _rate)
	_found.count += 1
	if maxf(_rig._weights[0], _rig._weights[1]) < 1.0:
		_found.free += 1
		_worst("lost", 1.0 - maxf(_rig._weights[0], _rig._weights[1]), str(_jack.hands))
	if _game.player.rig.is_first_person() != _close_up:
		# Drängt eine Wand die Kamera an die Person, rückt der Körper aus dem Bild. Das ist kein Rutschen.
		_close_up = not _close_up
		_blind = 4
	_blind -= 1
	if _blind > 0:
		_was = {}
	for i in 2:
		var bone := _skeleton.find_bone("Bip01 %s Hand" % ("L" if i == 0 else "R"))
		if _rig._weights[i] < 1.0 or _jack.hands.size() < 2 or _jack.hands[i] == null:
			_was.erase(i)
			continue
		# Der Griff, wie ihn die Hand umschließt, liegt genau dort, wo das Gerät ihn hat, und die Handwurzel bleibt gleich weit weg.
		var tube: Transform3D = _rig._tubes[i].frame
		var far := _skeleton.get_bone_global_pose(bone).origin.distance_to(tube.origin)
		_note("slides", _skeleton.get_global_transform_interpolated() * tube.origin, _jack.hands[i].get_global_transform_interpolated().origin)
		# Nicht nur ruhig, sondern auch wirklich am Griff.
		_worst("off", skeleton_hand(bone).distance_to(_rig._wrists[i]), "i%d b%d arm %.2f griff %s dreh %.2f steer %.2f tilt %.2f" % [i, _found.count, _skeleton.get_bone_global_pose(_skeleton.find_bone("Bip01 %s UpperArm" % ("L" if i == 0 else "R"))).origin.distance_to(_rig._wrists[i]), tube.origin, _jack.walker_turn, _jack.steer, _jack._tilt_now])
		if i in _was:
			var sh := _skeleton.get_bone_global_pose(_skeleton.find_bone("Bip01 %s UpperArm" % ("L" if i == 0 else "R"))).origin
			_worst("slides", absf(far - _was[i]), "i%d arm %.2f gap %.2f left %s both %s lo %.2f gx %s kam %s %.2f" % [i, sh.distance_to(tube.origin), _jack._arm, _jack._left_pulls, _jack._both, _jack._loosened, tube.origin, _close_up, _game.player.rig.distance])
		_was[i] = far
	var state := get_tree().root.world_3d.direct_space_state
	var to_jack := _jack.global_transform.affine_inverse()
	var to_head := Transform3D(Basis(Vector3.UP, -_jack.steer), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -HandJackModel.JOINT) * to_jack
	for bone: String in BODY:
		var at := world * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin
		_probe.radius = BODY[bone]
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _probe
		query.transform.origin = at
		query.collision_mask = Layers.SOLID | Layers.STAFF
		query.exclude = [_jack.get_rid(), _game.player.get_rid()]
		var points := state.collide_shape(query, 4)
		for k in range(0, points.size(), 2):
			var part := "legs" if "Calf" in bone or "Foot" in bone else "body"
			if points[k].distance_to(points[k + 1]) > _found[part] and (points[k + 1] - points[k]).normalized().y < 0.8:
				_found[part] = points[k].distance_to(points[k + 1])
				_found[part + "_at"] = bone
		# Rollkopf: unten rund, vorn der Bügel
		var near := to_head * at
		var deep: float = minf(minf(HandJackModel.ROUND - 0.03 - absf(near.x), near.z + HandJackModel.BOW), minf(HandJackModel.ROUND - near.z, 0.5 - near.y)) + BODY[bone]
		if deep > _found.head:
			_found.head = deep
			_found.head_at = bone
	# Bügel gegen Becken und Rumpf
	for bone: String in ["Bip01 Pelvis", "Bip01 Spine", "Bip01 Spine1"]:
		var at := world * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin
		for grip: Node3D in _jack.model.grips:
			_worst("bar", 1.0 - at.distance_to(grip.global_position), bone)
	_found.floats = maxf(_found.floats, absf(world.origin.y - Hall.ground_at(world.origin)))
	# Zittern: Wie oft wechseln Einschlag, Neigung und Körper die Richtung?
	for what: Array in [["steer", _jack.steer], ["tilt", _jack._tilt_now], ["turn", _jack.walker_turn]]:
		var key: String = what[0]
		if key in _was:
			# [äußerster Wert, Richtung]: Erst ein halbes Grad zurück ist ein sichtbarer Wechsel.
			var step: float = angle_difference(_was[key][0], what[1])
			if signf(step) == _was[key][1] or absf(step) > 0.009:
				if step != 0.0 and signf(step) == -_was[key][1]:
					_found.swings += 1
					_worst("trembles", _found.swings, key)
				_was[key] = [what[1], signf(step)]
		else:
			_was[key] = [what[1], 0.0]


func _note(what: String, a: Vector3, b: Vector3) -> void:
	_worst(what, a.distance_to(b), "")


## Merkt sich den schlechtesten Wert und was dabei gerade war.
func _worst(what: String, value: float, where: String) -> void:
	if value > _found[what]:
		_found[what] = value
		_found[what + "_at"] = "%s b%d dreh %.2f steer %.2f tilt %.2f fork %s push %s weit %.2f v %.2f swaps %s" % [where, _found.count, _jack.walker_turn, _jack.steer, _jack._tilt_now, _jack._to_fork, _jack._pushes,
				Drawbar.length(HandJackModel.JOINT, _jack.seat), _jack._drawn, _jack._swaps]


func _judge() -> void:
	var seconds: float = float(_found.count) / _rate
	print("    %s: frei %d von %d, rutscht %.1f mm, Füße %.1f / %.1f cm/s, Umgebung %.1f cm %s, Gerät %.1f cm %s, Bügel ab %.0f cm, schwebt %.1f cm, Wechsel %.1f je s" % [_case, _found.free, _found.count, _found.slides * 1000,
			_watch.slip(0.5), _watch.slip(0.95), _found.body * 100, _found.body_at, _found.head * 100, _found.head_at, 100 - _found.bar * 100, _found.floats * 100, _found.swings / seconds])
	print("      Rutscht: ", _found.get("slides_at"), "\n      Bügel: ", _found.get("bar_at"), "\n      Frei: ", _found.get("lost_at"), "\n      Zittert: ", _found.get("trembles_at"))
	check(_found.count > _rate, "%s: nur %d Bilder gemessen" % [_case, _found.count])
	check(_found.free == 0, "%s: %d Bilder ohne Hand am Griff" % [_case, _found.free])
	check(_found.slides < 0.01, "%s: Hand rutscht um %.1f mm" % [_case, _found.slides * 1000])
	check(_found.off < 0.01, "%s: Hand liegt %.0f mm neben dem Griff (%s)" % [_case, _found.off * 1000, _found.get("off_at", "")])
	check(_watch.slip(0.5) < 3.0, "%s: Füße gleiten mit %.1f cm/s" % [_case, _watch.slip(0.5)])
	if _rate >= 30:
		check(_watch.slip(0.95) < 40.0, "%s: Füße rutschen kurz mit %.0f cm/s" % [_case, _watch.slip(0.95)])
	check(_found.body < 0.02, "%s: %s steckt %.1f cm in der Umgebung" % [_case, _found.body_at, _found.body * 100])
	check(_found.legs < 0.02, "%s: %s steckt %.1f cm in der Umgebung" % [_case, _found.legs_at, _found.legs * 100])
	check(_found.head < 0.02, "%s: %s steckt %.1f cm im Gerät" % [_case, _found.head_at, _found.head * 100])
	check(_found.bar < 0.86, "%s: Griff steckt im Körper, %.0f cm" % [_case, 100 - _found.bar * 100])
	check(_found.floats < 0.03, "%s: Füße %.1f cm neben dem Boden" % [_case, _found.floats * 100])
	check(_found.swings / seconds < 6.0, "%s: zittert, %.1f Wechsel je Sekunde" % [_case, _found.swings / seconds])
