extends TestCase
## Anecken: Wer mit Last schräg an eine Palettenreihe gerät, kommt mit Gas und Weglenken wieder los. Frontal bleibt man stehen.

## Hier steigt man auf oder greift zur Deichsel. Frontal gegen etwas läuft nur, wer vor dem Gerät steht.
const BESIDE := Vector3(0.9, 0, 0)
const ROW_Z := 5.0

var _game: Game
var _player: Player
var _row: Array[Pallet] = []


func test_veer_hand_jack_comes_free() -> void:
	await _start()
	await _graze(HandJack)


func test_veer_jack_comes_free() -> void:
	await _start()
	await _graze(PalletJack)


func test_veer_twin_jack_comes_free() -> void:
	await _start()
	await _graze(TwinJack)


func test_veer_head_on_stands_still() -> void:
	await _start()
	for kind: GDScript in [PalletJack, HandJack]:
		_line_up()
		var vehicle := await _board(kind, Vector3(_row[2].global_position.x, 0, ROW_Z - 3.2), PI, Vector3(0, 0, -1.7) if kind == HandJack else BESIDE)
		Input.action_press("move_forward")
		await physics_frames(240)
		check(absf(angle_difference(vehicle.global_rotation.y, PI)) < 0.05, "%s dreht sich frontal um %.2f" % [vehicle.title, angle_difference(vehicle.global_rotation.y, PI)])
		check(absf(vehicle.speed) < 0.1, "%s fährt durch die Reihe" % vehicle.title)
		_check_clear(vehicle)
		Input.action_release("move_forward")
		await _put_away(vehicle)


## Wer die Hand-Ameise an einer Wand führt, rückt zur Seite, statt in ihr zu stehen. Die Hände bleiben dran.
func test_veer_walker_stays_out_of_the_wall() -> void:
	await _start()
	for turn: String in ["move_left", "move_right"]:
		for angle: float in [15.0, 40.0]:
			var vehicle := await _board(HandJack, Vector3(0, 0, ROW_Z - 2.4), PI + deg_to_rad(angle))
			Input.action_press("move_forward")
			await physics_frames(120)
			Input.action_press(turn)
			var deep := 0
			var held := 0
			for i in 240:
				await physics_frames(1)
				deep += int(_stands_in_something(0.05))
				held += int(not vehicle.hands.is_empty())
			Input.action_release(turn)
			Input.action_release("move_forward")
			check(deep <= 6, "%s %.0f°: %d Bilder in der Wand" % [turn, angle, deep])
			check(held > 120, "%s %.0f°: Hände nur %d Bilder am Griff" % [turn, angle, held])
			await _put_away(vehicle)


func _stands_in_something(deep: float) -> bool:
	var body := CylinderShape3D.new()
	body.radius = Balance.HAND_WALK.figure - deep
	body.height = 1.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform = Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP * 0.9)
	query.collision_mask = Layers.SOLID
	query.exclude = [_player.get_rid(), _player.vehicle.get_rid()]
	return not _player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Im echten Obstgang und aus mehreren leicht versetzten Plätzen: An einem einzigen gelingt es leicht zufällig.
func test_veer_hand_jack_turns_in_the_fruit_aisle() -> void:
	await _turn_from(HandJack, [Vector2(-14.0, 0.25), Vector2(-13.6, 0.25), Vector2(-13.2, 0.25)])


func test_veer_hand_jack_turns_further_down_the_fruit_aisle() -> void:
	await _turn_from(HandJack, [Vector2(-12.8, -0.25), Vector2(-12.8, 0.25), Vector2(-13.6, -0.25)])


func test_veer_jack_turns_in_the_fruit_aisle() -> void:
	await _turn_from(PalletJack, [Vector2(-14.0, 0.25), Vector2(-13.2, -0.25), Vector2(-12.8, 0.25)])


func test_veer_twin_jack_turns_in_the_fruit_aisle() -> void:
	await _turn_from(TwinJack, [Vector2(-14.0, -0.25), Vector2(-13.6, 0.25), Vector2(-13.2, 0.25)])


func _turn_from(kind: GDScript, spots: Array[Vector2]) -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(30)
	_game._order_timer = 1000.0
	_player.crew = null
	_game.hall.open_zone(&"obst")
	_row.assign(get_tree().get_nodes_in_group("pallets").filter(func(one: Node) -> bool: return is_ancestor_of(one)))
	var places := _row.map(func(one: Pallet) -> Transform3D: return one.global_transform)
	var times: Array[float] = []
	for spot in spots:
		times.append(await _turn_around(kind, spot))
		for i in _row.size():
			_row[i].global_transform = places[i]
		await physics_frames(5)
	print("    Wenden: ", times)


## Wie ein Mensch: voll eingeschlagen vor, und wenn sich nichts mehr rührt, mit Gegeneinschlag zurück. spot: x, und wie
## weit neben der Mitte des Gangs. Gibt die Sekunden.
func _turn_around(kind: GDScript, spot: Vector2) -> float:
	var vehicle := await _board(kind, Vector3(spot.x, 0, 4.4 - Balance.FLOOR_AISLE / 2.0 + spot.y), PI / 2)
	var turned := 0.0
	var last := vehicle.global_rotation.y
	var back := false
	var still := 0
	var at := _player.global_position
	var frames := 0
	while absf(turned) < PI and frames < 60 * 20:
		if vehicle.walks:
			# Beim Ziehen schaut man voraus in die Kurve.
			_player.rig.yaw = vehicle.global_rotation.y + (0.0 if back else 0.6)
		for action: String in ["move_forward", "move_left", "move_back", "move_right"]:
			if (action in ["move_back", "move_right"]) == back:
				Input.action_press(action)
			else:
				Input.action_release(action)
		await physics_frames(1)
		frames += 1
		var step := angle_difference(last, vehicle.global_rotation.y)
		turned += step
		last = vehicle.global_rotation.y
		# Zu Fuß steht man erst, wenn auch die Person nicht mehr vorankommt.
		var stands := not vehicle.walks or _player.global_position.distance_to(at) < 0.005
		at = _player.global_position
		still = still + 1 if absf(vehicle.speed) < 0.3 and absf(step) < 0.003 and stands else maxi(still - 1, 0)
		if still > 25:
			back = not back
			still = 0
	for action: String in ["move_forward", "move_left", "move_back", "move_right"]:
		Input.action_release(action)
	check(frames < 60 * 20, "%s von %s aus: nur %.0f° in 20 s" % [vehicle.title, spot, rad_to_deg(turned)])
	_check_clear(vehicle)
	await _put_away(vehicle)
	return snappedf(frames / 60.0, 0.1)


func _graze(kind: GDScript) -> void:
	for side: float in [1.0, -1.0]:
		for angle: float in [10.0, 30.0, 45.0]:
			_line_up()
			# Fahrt nach −x an der Reihe entlang, schräg auf sie zu; side −1 gespiegelt nach +x.
			var yaw := side * (PI / 2 + deg_to_rad(angle))
			var vehicle := await _board(kind, Vector3(side * 3.0, 0, ROW_Z - 2.0), yaw)
			Input.action_press("move_forward")
			await physics_frames(240)
			var from := vehicle.global_position
			var away := "move_right" if side > 0.0 else "move_left"
			Input.action_press(away)
			var frames := 0
			while vehicle.global_position.distance_to(from) < 1.0 and frames < 300:
				await physics_frames(1)
				frames += 1
			Input.action_release(away)
			Input.action_release("move_forward")
			check(frames <= 130, "%s %.0f° (%.0f): 1 m erst nach %.1f s" % [vehicle.title, angle, side, frames / 60.0])
			_check_clear(vehicle)
			await _put_away(vehicle)


## Nichts steckt in einer Palette.
func _check_clear(vehicle: Vehicle) -> void:
	for box in vehicle.contact._boxes(vehicle.global_transform):
		for pallet in _row:
			var hit := Shoving.overlap(box.rect, Shoving.rect_of(pallet))
			check(hit.is_empty() or hit.depth < 0.03, "%s steckt %.2f m in einer Palette" % [vehicle.title, hit.get("depth", 0.0)])


func _board(kind: GDScript, at: Vector3, yaw: float, from := BESIDE) -> Vehicle:
	var vehicle: Vehicle = _game.add_vehicle(kind.new(), at, yaw)
	await physics_frames(3)
	_player.global_position = vehicle.to_global(from)
	_player.enter(vehicle)
	if vehicle.walks:
		_player.rig.yaw = vehicle.global_rotation.y
	vehicle.grab(Pallet.create(&"aepfel", 28))
	await physics_frames(5)
	return vehicle


func _put_away(vehicle: Vehicle) -> void:
	_player.leave()
	await physics_frames(5)
	vehicle.free()


## Eine Reihe voller Paletten vor einer Wand, damit sie nicht nachgibt.
func _line_up() -> void:
	for i in 8:
		if _row.size() <= i:
			_row.append(_game._add_pallet([], Transform3D.IDENTITY))
			var crates: Array[StringName] = []
			crates.resize(28)
			crates.fill(&"aepfel")
			_row[i].crates = crates
			_row[i]._refresh()
		_row[i].global_transform = Transform3D(Basis.IDENTITY, Vector3(-4.0 + i * 0.95, 0, ROW_Z))


func _start() -> void:
	_row.clear()
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_player.crew = null
	for group: String in ["vehicles", "pallets", "stores"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.SOLID
	Geo.collider(wall, Vector3(12, 2, 0.2), Vector3(0, 1, 0))
	wall.position = Vector3(0, 0, ROW_Z + 0.75)
	_game.add_child(wall)
