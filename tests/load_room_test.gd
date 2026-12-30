extends TestCase
## Getragene Kisten dringen in nichts ein, halten einen vor dem Hindernis auf und sperren niemanden ein.

## So tief (m) darf eine Kiste höchstens in etwas stecken: Rechenungenauigkeit, nicht sichtbar.
const DEEP := 0.012
## Ein Stück Ostwand, vor dem nichts steht.
const BARE_WALL := Vector3(Hall.EAST, 0, 14)

var _game: Game
var _player: Player
## Kam seit _carry eine Kiste bis auf 6 cm an etwas heran?
var _touched := false


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.player
	_game.weather._left = INF
	await physics_frames(5)


func clean_up() -> void:
	for action: String in ["move_forward", "move_back", "move_left", "move_right", "sprint"]:
		Input.action_release(action)
	await super()


func _loads() -> Array:
	var tall: Array[StringName] = []
	tall.resize(Goods.grip(&"toilettenpapier"))
	tall.fill(&"toilettenpapier")
	var flat: Array[StringName] = []
	flat.resize(Goods.grip(&"tomaten") * 2)
	flat.fill(&"tomaten")
	return [[&"gurken"], [&"gurken", &"gurken"], [&"gurken", &"gurken", &"gurken", &"gurken", &"gurken", &"gurken"], [&"mehl"], flat, tall]


## Wie tief die gezeichneten Kisten gerade in Festem stecken.
func _depth() -> float:
	var worst := 0.0
	var lens := _player.rig.camera.global_position
	var space := _player.get_world_3d().direct_space_state
	for node in _player._carry_nodes:
		var box := node.mesh.get_aabb()
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = BoxShape3D.new()
		var size := node.global_basis.get_scale() * box.size
		query.shape.size = size
		query.transform = Transform3D(node.global_basis.orthonormalized(), node.global_transform * box.get_center())
		query.collision_mask = Layers.SOLID | Layers.LOAD
		query.exclude = [_player.get_rid()]
		if box.grow(0.02).has_point(node.global_transform.affine_inverse() * lens):
			check(false, "Kamera in der Kiste")
		var pairs := space.collide_shape(query, 8)
		for i in range(0, pairs.size(), 2):
			worst = maxf(worst, pairs[i].distance_to(pairs[i + 1]))
		(query.shape as BoxShape3D).size = size + Vector3.ONE * 0.12
		_touched = _touched or not space.intersect_shape(query, 1).is_empty()
	return worst


func _carry(load: Array) -> void:
	var goods: Array[StringName] = []
	goods.assign(load)
	_player.carry(goods)
	_touched = false
	await physics_frames(40)


## Stellt sich frei vor dieses Ziel und schaut hin, am liebsten von Westen: So steht er gerade vor der Ostwand. Falsch, wenn dort nirgends Platz ist.
func _face(goal: Vector3) -> bool:
	for far: float in [2.6, 3.4]:
		for i in 16:
			var at := Vector3(goal.x, 0.02, goal.z) + Vector3(0, 0, far).rotated(Vector3.UP, (i + 12) * TAU / 16)
			if Hall.room_rect().has_point(Vector2(at.x, at.z)) and _player._is_free(at) and _player._is_free(at.lerp(Vector3(goal.x, 0.02, goal.z), 0.3)):
				_player.global_position = at
				_player.velocity = Vector3.ZERO
				var way := goal - at
				_player.rig.yaw = atan2(-way.x, -way.z)
				await physics_frames(3)
				return true
	return false


## Läuft hinein, dreht sich und geht zur Seite. Gibt zurück, wie tief es dabei im schlimmsten Fall ging.
func _bump() -> float:
	var worst := 0.0
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 60:
		await physics_frames(1)
		worst = maxf(worst, _depth())
	for i in 90:
		_player.rig.yaw = wrapf(_player.rig.yaw + (0.09 if i < 45 else -0.13), -PI, PI)
		await physics_frames(1)
		worst = maxf(worst, _depth())
	Input.action_release("move_forward")
	Input.action_press("move_left")
	for i in 30:
		await physics_frames(1)
		worst = maxf(worst, _depth())
	Input.action_release("move_left")
	Input.action_release("sprint")
	return worst


func _against(name: String, goal: Vector3) -> void:
	for load: Array in _loads():
		_player.carry([] as Array[StringName])
		check(await _face(goal), "Kein Platz vor %s" % name)
		await _carry(load)
		var worst := await _bump()
		check(_touched, "%d× %s kam nie an: %s" % [load.size(), load[0], name])
		check(worst < DEEP, "%d× %s steckt %.3f m in %s" % [load.size(), load[0], worst, name])


func test_loads_stay_out_of_vehicles() -> void:
	await _start()
	var vehicle: Vehicle = get_tree().get_first_node_in_group("vehicles")
	vehicle.global_position = Vector3(0.5, 0, 4.0)
	await _against("Fahrzeug", vehicle.global_position)


func test_loads_stay_out_of_pallets() -> void:
	await _start()
	var pallet: Pallet = get_tree().get_nodes_in_group("pallets").filter(func(each: Pallet) -> bool: return each.crates.size() > 20)[0]
	await _against("Palette", pallet.global_position)


func test_loads_stay_out_of_racks() -> void:
	await _start()
	var rack: Rack = get_tree().get_nodes_in_group("stores").filter(func(each: Store) -> bool: return each is Rack)[0]
	var post: Node3D = rack.find_children("*", "CollisionShape3D", true, false)[0]
	await _against("Regal", post.global_position * Vector3(1, 0, 1))


func test_loads_stay_out_of_walls() -> void:
	await _start()
	await _against("Wand", BARE_WALL)


## Gegenprobe: Ohne LoadRoom misst _depth deutliches Eindringen.
func test_the_measure_finds_a_load_in_the_wall() -> void:
	await _start()
	await _face(BARE_WALL)
	await _carry([&"gurken", &"gurken"])
	_player.load_room._boxes.clear()
	check(await _bump() > 0.1, "Messung findet nichts")


## Auch vor anderen Leuten bleibt die Last draußen.
func test_loads_stay_out_of_people() -> void:
	await _start()
	var other := Avatar.new()
	_game.add_child(other)
	other.global_position = Vector3(0.5, 0, 5.0)
	for load: Array in _loads():
		_player.carry([] as Array[StringName])
		await _face(other.global_position)
		await _carry(load)
		Input.action_press("move_forward")
		for i in 90:
			await physics_frames(1)
			for node in _player._carry_nodes:
				var here := node.global_transform.affine_inverse() * (other.global_position + Vector3.UP * _player.carry_height())
				var box := node.mesh.get_aabb()
				var nearest := Vector3(clampf(here.x, box.position.x, box.end.x), here.y, clampf(here.z, box.position.z, box.end.z))
				if nearest.distance_to(here) < 0.18:
					check(false, "%d× %s steckt in der Person: %.2f" % [load.size(), load[0], nearest.distance_to(here)])
					Input.action_release("move_forward")
					return
		Input.action_release("move_forward")


## Auch rückwärts aus einer engen Ecke: Wer hineinkommt, kommt mit den Kisten wieder heraus.
func test_nobody_gets_locked_in() -> void:
	await _start()
	var pallet: Pallet = get_tree().get_nodes_in_group("pallets").filter(func(each: Pallet) -> bool: return each.crates.size() > 20)[0]
	for load: Array in _loads():
		_player.carry([] as Array[StringName])
		check(await _face(pallet.global_position), "Kein Platz")
		await _carry(load)
		await _bump()
		var from := _player.global_position
		var away := from - pallet.global_position
		_player.rig.yaw = atan2(-away.x, -away.z)
		Input.action_press("move_forward")
		await physics_frames(70)
		Input.action_release("move_forward")
		await physics_frames(40)
		check(_player.global_position.distance_to(from) > 1.0, "%d× %s hängt fest: %.2f m" % [load.size(), load[0], _player.global_position.distance_to(from)])
		check(absf(angle_difference(_player._avatar.rotation.y, _player.rig.yaw)) < 0.05, "Last kommt nicht mit herum")
		var needed := _player.load_room._needed(_player._avatar.rotation.y, _player.global_position)
		check(_player.load_room.pull <= needed + LoadRoom.SLACK + 0.001, "Last bleibt angezogen: %.2f statt %.2f" % [_player.load_room.pull, needed])


## Sackgasse, kaum breiter als man selbst: umdrehen geht mit der Last nicht, umschauen und hinausgehen schon.
func test_a_dead_end_lets_you_out_again() -> void:
	await _start()
	var spot := Vector3(0.5, 0, 5.0)
	for part: Array in [[Vector3(0.2, 2.5, 3.0), Vector3(-0.6, 1.25, 0)], [Vector3(0.2, 2.5, 3.0), Vector3(0.6, 1.25, 0)], [Vector3(1.4, 2.5, 0.2), Vector3(0, 1.25, -1.6)]]:
		var wall := StaticBody3D.new()
		wall.collision_layer = Layers.WORLD
		Geo.collider(wall, part[0], part[1])
		_game.add_child(wall)
		wall.global_position = spot
	for load: Array in _loads():
		_player.carry([] as Array[StringName])
		_player.global_position = spot + Vector3(0, 0.02, 2.6)
		_player.rig.yaw = 0.0
		await _carry(load)
		Input.action_press("move_forward")
		var worst := 0.0
		for i in 90:
			await physics_frames(1)
			worst = maxf(worst, _depth())
		check(_player.global_position.z < spot.z + 0.6, "%d× %s kommt nicht hinein" % [load.size(), load[0]])
		var before := _player.global_position
		_player.rig.yaw = PI
		await physics_frames(1)
		for i in 120:
			await physics_frames(1)
			worst = maxf(worst, _depth())
		Input.action_release("move_forward")
		check(is_equal_approx(_player.rig.yaw, PI) or is_equal_approx(_player.rig.yaw, -PI), "Blick hängt fest")
		check(_player.global_position.z > spot.z + 2.0, "%d× %s kommt nicht heraus: %s von %s" % [load.size(), load[0], _player.global_position, before])
		check(worst < DEEP, "%d× %s steckt %.3f m" % [load.size(), load[0], worst])


## Wer sich duckt, nimmt die Last mit hinunter, aber nicht in den Boden.
func test_crouching_keeps_the_load_off_the_floor() -> void:
	await _start()
	await _face(Vector3(0.5, 0, 5.0))
	for load: Array in _loads():
		await _carry(load)
		_player._eye = 1.0
		for i in 40:
			_player._eye = 1.0
			await physics_frames(1)
		check(_depth() < DEEP, "%d× %s steckt geduckt %.3f m im Boden" % [load.size(), load[0], _depth()])


## Ruhig vor der Wand stehen: Nichts zittert.
func test_a_load_at_the_wall_keeps_still() -> void:
	await _start()
	await _face(BARE_WALL)
	await _carry([&"gurken", &"gurken"])
	Input.action_press("move_forward")
	await physics_frames(90)
	var pull := _player.load_room.pull
	var at := _player.global_position
	check(pull > 0.5, "Kisten nicht angezogen: %.2f" % pull)
	for i in 40:
		await physics_frames(1)
		check(absf(_player.load_room.pull - pull) < 0.03 and _player.global_position.distance_to(at) < 0.01, "Zittert: %.3f statt %.3f" % [_player.load_room.pull, pull])


## Vor der Wand fallen gelassen oder abgelegt, liegt alles diesseits.
func test_dropping_at_the_wall_stays_inside() -> void:
	await _start()
	for load: Array in [[&"gurken", &"gurken"], [&"mehl", &"mehl"]]:
		_player.carry([] as Array[StringName])
		await _face(BARE_WALL)
		await _carry(load)
		Input.action_press("move_forward")
		await physics_frames(60)
		Input.action_release("move_forward")
		if Goods.is_pack(load[0]):
			_player.put_down()
		else:
			_player.throw_crate(1.0)
		await physics_frames(60)
		for thing: Node3D in get_tree().get_nodes_in_group("lying"):
			check(thing.global_position.x < Hall.EAST, "%s liegt in der Wand: %s" % [load[0], thing.global_position])


## R dreht um genau 90 Grad, Obst wie Regalware, überall und ohne irgendwo durchzustoßen. Abgestellt ist die Drehung vergessen.
func test_goods_turn_in_the_hand() -> void:
	await _start()
	for load: Array in _loads():
		_player.carry([] as Array[StringName])
		await _face(BARE_WALL)
		await _carry(load)
		var flat := _player.load_room.bounds(0.0).size
		var start := _player._carry_nodes[0].global_basis.orthonormalized()
		_player.turn_pack()
		check(_player.stacker.turned, "Vorschau dreht nicht mit")
		await physics_frames(30)
		var now := _player._carry_nodes[0].global_basis.orthonormalized()
		check(absf(rad_to_deg(start.x.angle_to(now.x)) - 90.0) < 0.5, "%s um %.1f Grad gedreht" % [load[0], rad_to_deg(start.x.angle_to(now.x))])
		var after := _player.load_room.bounds(0.0).size
		check(absf(after.x - flat.z) < 0.01 and absf(after.z - flat.x) < 0.01, "%s: %s wird %s" % [load[0], flat, after])
		Input.action_press("move_forward")
		await physics_frames(60)
		var worst := 0.0
		for i in 120:
			if i % 20 == 0:
				_player.turn_pack()
			await physics_frames(1)
			worst = maxf(worst, _depth())
		Input.action_release("move_forward")
		check(worst < DEEP, "%d× %s steckt beim Drehen %.3f m in der Wand" % [load.size(), load[0], worst])
		_player.turn_pack()
		await physics_frames(5)
		_player.carry([] as Array[StringName])
		check(not _player.stacker.turned and _player._turn == 0.0, "Drehung bleibt mit leeren Händen")


## Mit einem Karton zwischen den Paletten der schmalen Gasse eingeklemmt: Längs der Gasse kommt man immer wieder heraus.
func test_load_room_never_locks_him_in_a_narrow_gap() -> void:
	await _start()
	_game.money += 20000
	_game.buy_upgrade(&"gang")
	await physics_frames(30)
	var carton: Array[StringName] = [&"penne", &"penne", &"penne", &"penne"]
	for z: float in [0.3, -0.12, -0.2]:
		for yaw: float in [PI / 2, -PI / 2]:
			for key: String in ["move_forward", "move_back"]:
				_player.global_position = Vector3(20.995, 0.001, z)
				_player.velocity = Vector3.ZERO
				_player.carry(carton)
				_player.rig.yaw = yaw
				await physics_frames(10)
				var from := _player.global_position
				Input.action_press(key)
				await physics_frames(60)
				Input.action_release(key)
				check(_player.global_position.distance_to(from) > 1.0, "z %.2f, Blick %.1f, %s: steckt fest" % [z, yaw, key])
