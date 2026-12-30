extends TestCase
## Springen, Fallen, Landen: siehe Leap.

var _game: Game
var _player: Player
## Tiefster Fuß im Raum der Figur, nach allen Änderungen am Skelett
var _sole := 0.0


func test_leap_starts_at_once_and_ends_on_the_feet() -> void:
	await _start()
	var skeleton: Skeleton3D = _player._avatar._rig.get_skeleton()
	skeleton.skeleton_updated.connect(func() -> void: _sole = _feet(skeleton))
	for crates: int in [0, 3]:
		await _carry(crates)
		var before := _sole
		_jump()
		await physics_frames(2)
		check(_player.velocity.y > 2.5 and _player.global_position.y > 0.02, "Der Sprung wartet")
		var top := 0.0
		var tucked := 0.0
		var lowest := 1.0
		for i in 90:
			await physics_frames(1)
			await get_tree().process_frame
			top = maxf(top, _player.global_position.y)
			tucked = maxf(tucked, _sole - before)
			lowest = minf(lowest, _player.global_position.y + _sole - before)
			if _player.is_on_floor() and _player._avatar.leap.state == Leap.GROUND:
				break
		check(_player._avatar.leap.state == Leap.GROUND and _player.is_on_floor(), "Kommt nicht zur Ruhe")
		check(tucked > 0.1, "Beine nur %.2f m angezogen" % tucked)
		check(lowest > -0.06, "Füße %.2f m im Boden" % -lowest)
		check(top > 0.7 if crates == 0 else top < 0.7 and top > 0.35, "%d Kisten: springt %.2f m hoch" % [crates, top])
		await physics_frames(20)
		await get_tree().process_frame
		check(absf(_sole - before) < 0.03, "Steht danach anders")


func test_leap_gives_more_after_a_high_fall() -> void:
	await _start()
	var depths: Array[float] = []
	for height: float in [0.15, 0.9, 3.0]:
		await _carry(0)
		_player.global_position.y = height
		var deepest := 0.0
		for i in 130:
			await physics_frames(1)
			if _player._avatar.leap.state == Leap.LANDING:
				deepest = maxf(deepest, _player._avatar.leap.sink)
		depths.append(deepest)
	check(depths[0] < 0.03 and depths[1] > 0.08 and depths[2] > depths[1] * 1.5, "Federt %s m tief" % [depths])


func test_leap_camera_gives_only_without_the_calm_picture() -> void:
	await _start()
	var before: Variant = Settings.value(&"bewegung")
	for calm: bool in [false, true]:
		Settings.change(&"bewegung", 0 if calm else 1)
		await _carry(0)
		_player.global_position.y = 2.0
		var most := 0.0
		for i in 90:
			await physics_frames(1)
			most = maxf(most, _player._give())
		check(most == 0.0 if calm else most > 0.02 and most < 0.13, "Die Augen geben %.3f m nach (ruhig: %s)" % [most, calm])
	Settings.change(&"bewegung", before)


func _feet(skeleton: Skeleton3D) -> float:
	var lowest := INF
	for name: String in ["L", "R"]:
		lowest = minf(lowest, skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 %s Foot" % name)).origin.y)
	return lowest


func _jump() -> void:
	Input.action_press("jump")
	await physics_frames(2)
	Input.action_release("jump")


func _carry(count: int) -> void:
	var goods: Array[StringName] = []
	goods.resize(count)
	goods.fill(&"aepfel")
	_player.carry(goods)
	_player.global_position = Vector3(0, 0, 5)
	_player.velocity = Vector3.ZERO
	await physics_frames(40)


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_player.crew = null
