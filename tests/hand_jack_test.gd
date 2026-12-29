extends TestCase
## Hand-Ameise: Man geht an der Deichsel mit, zieht, schiebt und lässt jederzeit los.

const FREE := Vector3(0, 0, 8)

var _game: Game
var _player: Player
var _jack: HandJack


func test_handjack_is_what_a_new_game_starts_with() -> void:
	await _start()
	var jacks := get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v is PalletJack)
	check(jacks == [_jack], "Am Anfang stehen da: %s" % [jacks])
	check(Planner.ITEMS[&"hand"].price < Planner.ITEMS[&"bt"].price, "Die Ameise kostet nicht mehr als die Hand-Ameise")
	var saved: Array = _game.to_save().vehicles.map(func(entry: Array) -> String: return entry[0])
	check("Hand-Ameise" in saved, "Nicht gespeichert: %s" % [saved])


func test_handjack_walks_along_pulls_and_pushes() -> void:
	await _start()
	for way: Array in [["move_forward", 0.0, -1.0, 1], ["move_back", PI, 1.0, 2]]:
		_place()
		_player.rig.yaw = way[1]
		await physics_frames(60)
		Input.action_press(way[0])
		await physics_frames(90)
		check(signf(_jack.global_position.z - FREE.z) == way[2], "%s fährt falsch herum" % way[0])
		check(absf(_jack.steps_pace - absf(_jack.speed)) < 0.12 and absf(_jack.speed) < 1.7, "Füße %.2f, Fahrt %.2f m/s" % [_jack.steps_pace, _jack.speed])
		check(_player._avatar._player.current_animation == "worker/walk", "Die Füße gehen nicht")
		check(_player.global_position.y < 0.05, "Man steigt auf")
		check(_jack.hands.filter(func(hand: Node3D) -> bool: return hand != null).size() == way[3], "Falsche Zahl Hände an der Deichsel")
		Input.action_release(way[0])
		var from := _jack.global_position
		var walker := _player.global_position
		_player.leave()
		check(_player.vehicle == null and _player.global_position.distance_to(walker) < 0.1, "Beim Loslassen springt man zur Seite")
		await physics_frames(60)
		check(_jack.speed == 0.0 and _jack.global_position.distance_to(from) < 0.4, "Rollt %.2f m weiter" % _jack.global_position.distance_to(from))
		check(_jack._tilt_now == HandJackModel.UPRIGHT, "Die Deichsel richtet sich nicht auf")


func test_handjack_takes_and_sets_down_a_pallet() -> void:
	await _start()
	_place()
	var goods: Array[StringName] = [&"aepfel", &"aepfel"]
	var pallet := _game._add_pallet(goods, Transform3D(Basis.IDENTITY, FREE + Vector3(0, 0, 3.0)))
	_player.rig.yaw = PI
	await physics_frames(40)
	Input.action_press("move_back", 0.6)
	for i in 400:
		await physics_frames(1)
		if _jack.pallet_in_reach() == pallet and _jack.to_local(pallet.global_position).z < _jack.load_z + 0.06:
			break
	Input.action_release("move_back")
	await physics_frames(20)
	Input.action_press("fork_up")
	await physics_frames(20)
	Input.action_release("fork_up")
	check(_jack.load_pallet == pallet, "Nicht aufgenommen, Palette bei %s" % _jack.to_local(pallet.global_position))
	Input.action_press("move_forward")
	await physics_frames(90)
	Input.action_release("move_forward")
	await physics_frames(40)
	Input.action_press("fork_down")
	await physics_frames(40)
	Input.action_release("fork_down")
	check(_jack.load_pallet == null and pallet.global_position.z < FREE.z + 2.0, "Nicht mitgenommen oder abgesetzt")


func test_handjack_walker_stays_out_of_walls() -> void:
	await _start()
	_place()
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	Geo.collider(wall, Vector3(0.2, 3, 8), Vector3(-0.75, 1.5, 0))
	_game.add_child(wall)
	wall.global_position = FREE
	await physics_frames(40)
	Input.action_press("move_left")
	for i in 60:
		await physics_frames(1)
		check(_player.global_position.x > FREE.x - 0.5, "Geht in die Wand: %.2f" % _player.global_position.x)
	Input.action_release("move_left")


func test_handjack_wrists_stay_natural() -> void:
	await _start()
	var rig: WorkerRig = _player._avatar._rig
	for yaw: float in [0.0, PI]:
		_place()
		_player.rig.yaw = yaw
		await physics_frames(70)
		var most := Vector3.ZERO
		for key: String in ["move_left", "move_right"]:
			Input.action_press(key)
			for i in 60:
				await physics_frames(1)
				for side in 2:
					if _jack.hands.size() == 2 and _jack.hands[side]:
						most = most.max(Vector3(absf(rig.strain[side].x), rig.strain[side].y, -rig.strain[side].y))
			Input.action_release(key)
		print("    Gelenk Hand-Ameise %.0f: beugt %.0f, Kleinfingerseite %.0f, Daumenseite %.0f" % [yaw, rad_to_deg(most.x), rad_to_deg(most.y), rad_to_deg(most.z)])
		check(most.x > 0.0 and most.x < Balance.WRIST_BEND and most.y < Balance.WRIST_LITTLE and most.z < Balance.WRIST_THUMB, "Handgelenk knickt: %s" % most)
		_player.leave()


func _place() -> void:
	if _player.vehicle:
		_player.leave()
	_jack.speed = 0.0
	_jack.steer = 0.0
	_jack.global_transform = Transform3D(Basis.IDENTITY, FREE)
	_player.global_position = FREE + Vector3(0.1, 0, -1.7)
	_player.enter(_jack)


func _start() -> void:
	starts_new = true
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_player.crew = null
	_jack = get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v is HandJack)[0]
