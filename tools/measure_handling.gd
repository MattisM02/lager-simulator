extends SceneTree
## Misst, was die Bedienhilfen bringen: Tastendrücke und Sekunden für denselben Ablauf mit und ohne sie.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tools/measure_handling.gd
## Der Blick dreht sich höchstens so schnell, wie man die Maus ruhig führt.

const FREE := Vector3(0, 0, -5)
const TURN := deg_to_rad(200.0)
const CRATES: Array[Vector3] = [Vector3(-1.5, 0, -1.5), Vector3(0.6, 0, -2.4), Vector3(2.0, 0, -0.6), Vector3(-0.4, 0, -4.4), Vector3(1.6, 0, -4.0)]

var _game: Game
var _player: Player
var _presses := 0
var _held := {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	await _wait(20)
	_player.max_carried = 5
	for aid: int in [0, 1]:
		await _collect(aid)
	for aid: int in [0, 1]:
		await _tidy_up(aid)
	for aid: int in [0, 1]:
		await _get_off(aid)
	for title: String in ["Ameise", "Gabelstapler"]:
		for aid: int in [0, 1]:
			await _dock(title, aid)
	quit()


func _collect(aid: int) -> void:
	Settings.change(&"zielhilfe", aid)
	_player.carry([])
	_player.global_position = FREE
	_player.velocity = Vector3.ZERO
	_player.rig.yaw = 0.0
	_player.rig.pitch = 0.0
	for at in CRATES:
		LooseCrate.drop(_game, &"aepfel", Transform3D(Basis.IDENTITY, FREE + at))
	await _wait(30)
	_presses = 0
	var frames := 0
	while _player.carried.size() < 5 and frames < 3600:
		frames += 1
		var left := get_nodes_in_group("lying")
		left.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _far(a) < _far(b))
		var goal: Node3D = left[0]
		var way := goal.global_position - (_player.global_position + Vector3.UP * Player.EYE_HEIGHT)
		var yaw := atan2(-way.x, -way.z)
		var pitch := atan2(way.y, Vector2(way.x, way.z).length())
		_player.rig.yaw = rotate_toward(_player.rig.yaw, yaw, TURN / 60)
		_player.rig.pitch = move_toward(_player.rig.pitch, pitch, TURN / 60)
		_key(KEY_W, absf(angle_difference(_player.rig.yaw, yaw)) < 0.5 and _far(goal) > 0.7)
		_key(KEY_E, _player.find_target() == goal and frames % 12 < 3)
		await _wait(1)
	_release()
	print("Fünf Kisten aufheben, Hilfe %s: %.1f s, E %d-mal gedrückt, %d aufgehoben" % [_state(aid), frames / 60.0, _presses, _player.carried.size()])
	_player.carry([])
	for crate in get_nodes_in_group("lying"):
		crate.free()


## Platzhalter für etwas Zerbrochenes am Boden.
class Scrap extends Node3D:
	var good := &"gurken"
	var broken := true
	var count := 1

	func grip_point() -> Vector3:
		return global_position + Vector3.UP * 0.1

	func frame() -> Transform3D:
		return global_transform

	func take() -> StringName:
		remove_from_group("lying")
		queue_free()
		return good


## Eine umgekippte Palette: Heiles und Kaputtes durcheinander, sechs verschiedene Haufen. Ist der Sack voll, geht es erst
## zum Behälter vier Meter weiter; fertig ist, wer auch den Rest weggeworfen hat.
func _tidy_up(aid: int) -> void:
	Settings.change(&"zielhilfe", aid)
	var times: Array[float] = []
	var taps := 0
	var bin := Node3D.new()
	bin.add_to_group("bins")
	_game.add_child(bin)
	bin.global_position = FREE + Vector3(0, 0, -8.2)
	for number in 6:
		var rng := RandomNumberGenerator.new()
		rng.seed = number + 1
		_player.carry([])
		_player.tidy.fill([])
		_player.global_position = FREE
		_player.velocity = Vector3.ZERO
		_player.rig.yaw = 0.0
		_player.rig.pitch = 0.0
		for i in 13:
			var at := FREE + Vector3(rng.randf_range(-1.8, 1.8), 0, rng.randf_range(-4.2, -0.8))
			if i < 5:
				LooseCrate.drop(_game, &"aepfel", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at + Vector3.UP * 0.05))
			else:
				var scrap := Scrap.new()
				scrap.add_to_group("lying")
				_game.add_child(scrap)
				scrap.global_position = at
		await _wait(40)
		_presses = 0
		var frames := 0
		while frames < 5400:
			var left := get_nodes_in_group("lying")
			var full := _player.tidy.is_full() or left.is_empty()
			if left.is_empty() and _player.tidy.scraps.is_empty():
				break
			frames += 1
			# Mit vollem Sack nimmt man unterwegs noch Heiles, dann geht es zum Behälter.
			left = left.filter(func(thing: Node3D) -> bool: return not (full and Tidy.is_broken(thing)))
			left.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _far(a) < _far(b))
			var goal: Node3D = bin if left.is_empty() else left[0]
			var way: Vector3 = (goal.global_position if goal == bin else goal.grip_point()) - (_player.global_position + Vector3.UP * Player.EYE_HEIGHT)
			var yaw := atan2(-way.x, -way.z)
			var pitch := atan2(way.y, Vector2(way.x, way.z).length())
			_player.rig.yaw = rotate_toward(_player.rig.yaw, yaw, TURN / 60)
			_player.rig.pitch = move_toward(_player.rig.pitch, pitch, TURN / 60)
			var meant := _player.tidy.bin_in_reach() == bin and _player.find_target() == null if goal == bin else _player.find_target() == goal
			_key(KEY_W, absf(angle_difference(_player.rig.yaw, yaw)) < 0.5 and _far(goal) > 0.7)
			_key(KEY_E, meant and frames % 12 < 3)
			await _wait(1)
		_release()
		times.append(frames / 60.0)
		taps += _presses
		for thing in get_nodes_in_group("lying"):
			thing.free()
	_player.carry([])
	_player.tidy.fill([])
	bin.free()
	print("Haufen aus 5 heilen und 8 kaputten Teilen, Hilfe %s: im Schnitt %.1f s (%.1f bis %.1f), E %.0f-mal gedrückt" % [
		_state(aid), times.reduce(func(sum: float, one: float) -> float: return sum + one) / times.size(), times.min(), times.max(), taps / 6.0])


func _get_off(aid: int) -> void:
	var jack := _vehicle("Ameise")
	_put(jack, FREE + Vector3(0, 0, 9), 0.0)
	_player.enter(jack)
	_key(KEY_W, true)
	await _wait(150)
	_key(KEY_W, false)
	_presses = 0
	var keys := 1
	var frames := 0
	if aid == 0:
		# Früher tat E während der Fahrt nichts: erst bremsen, dann drücken.
		keys = 2
		_key(KEY_SPACE, true)
		while absf(jack.speed) > Assist.STEP_OFF:
			await _wait(1)
			frames += 1
		_key(KEY_SPACE, false)
		# So lange braucht der Finger bis zur nächsten Taste.
		await _wait(12)
		frames += 12
	_key(KEY_E, true)
	while _player.vehicle and frames < 600:
		await _wait(1)
		frames += 1
	_release()
	print("Absteigen bei voller Fahrt, %s: %.2f s, %d Tasten" % ["früher" if aid == 0 else "jetzt", frames / 60.0, keys])
	await _wait(10)


func _dock(title: String, aid: int) -> void:
	Settings.change(&"einfahren", aid)
	var vehicle := _vehicle(title)
	var way := signf(vehicle.load_z)
	var pallet := _game._add_pallet([&"aepfel"], Transform3D(Basis.IDENTITY, FREE))
	var hits := 0
	var tries := 0
	_player.enter(vehicle)
	for side: float in [-0.4, -0.3, -0.2, -0.1, 0.0, 0.1, 0.2, 0.3, 0.4]:
		for tilt: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
			_put(vehicle, FREE + Vector3(side, 0, -way * (absf(vehicle.load_z) + 2.4)), deg_to_rad(tilt))
			await _wait(2)
			_key(KEY_S if way > 0.0 else KEY_W, true)
			for i in 400:
				await _wait(1)
				if (vehicle.to_local(FREE).z - vehicle.load_z) * way < 0.12:
					break
			_release()
			_key(KEY_SPACE, true)
			await _wait(25)
			_key(KEY_SPACE, false)
			tries += 1
			hits += int(vehicle.pallet_in_reach() == pallet)
	print("%s fährt nur mit Gas in die Palette, Hilfe %s: %d von %d sitzen" % [title, _state(aid), hits, tries])
	_player.leave()
	pallet.free()
	_put(vehicle, Vector3(18, 0, 6), 0.0)


func _state(aid: int) -> String:
	return "an" if aid else "aus"


func _far(node: Node3D) -> float:
	return Vector2(node.global_position.x - _player.global_position.x, node.global_position.z - _player.global_position.z).length()


func _vehicle(title: String) -> Vehicle:
	return get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v.title == title)[0]


func _put(vehicle: Vehicle, at: Vector3, yaw: float) -> void:
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	vehicle.speed = 0.0
	vehicle.steer = 0.0


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _release() -> void:
	for key: Key in _held.keys():
		_key(key, false)


func _key(key: Key, pressed: bool) -> void:
	if _held.get(key, false) == pressed:
		return
	_held[key] = pressed
	_presses += int(pressed and key == KEY_E)
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
