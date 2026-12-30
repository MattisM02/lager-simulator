extends TestCase
## Anecken: Wer mit Last schräg an eine Palettenreihe gerät, kommt mit Gas und Weglenken wieder los. Frontal bleibt man stehen.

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
		var vehicle := await _board(kind, Vector3(_row[2].global_position.x, 0, ROW_Z - 3.2), PI)
		Input.action_press("move_forward")
		await physics_frames(240)
		check(absf(angle_difference(vehicle.global_rotation.y, PI)) < 0.05, "%s dreht sich frontal um %.2f" % [vehicle.title, angle_difference(vehicle.global_rotation.y, PI)])
		check(absf(vehicle.speed) < 0.1, "%s fährt durch die Reihe" % vehicle.title)
		_check_clear(vehicle)
		Input.action_release("move_forward")
		await _put_away(vehicle)


## Wie ein Mensch: voll eingeschlagen vor, bei Anstoß mit Gegeneinschlag zurück, zwischen zwei Reihen wie im Obstgang.
func test_veer_hand_jack_turns_between_the_rows() -> void:
	await _start()
	_line_up()
	for i in 8:
		var twin := _game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Transform3D(Basis.IDENTITY, _row[i].global_position - Vector3(0, 0, Balance.FLOOR_AISLE + Pallet.SIZE.z)))
		_row.append(twin)
	var vehicle := await _board(HandJack, Vector3(0, 0, ROW_Z - Pallet.SIZE.z / 2.0 - Balance.FLOOR_AISLE / 2.0), PI / 2)
	var turned := 0.0
	var last := vehicle.global_rotation.y
	var back := false
	var still := 0
	var frames := 0
	while absf(turned) < PI and frames < 60 * 20:
		for action: String in ["move_forward", "move_left", "move_back", "move_right"]:
			if (action in ["move_back", "move_right"]) == back:
				Input.action_press(action)
			else:
				Input.action_release(action)
		await physics_frames(1)
		frames += 1
		turned += angle_difference(last, vehicle.global_rotation.y)
		last = vehicle.global_rotation.y
		still = still + 1 if absf(vehicle.speed) < 0.12 else 0
		if still > 25:
			back = not back
			still = 0
	for action: String in ["move_forward", "move_left", "move_back", "move_right"]:
		Input.action_release(action)
	print("    Wenden mit der Hand-Ameise: %.1f s" % (frames / 60.0))
	check(frames < 60 * 20, "Nur %.0f° in 20 s" % rad_to_deg(turned))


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


func _board(kind: GDScript, at: Vector3, yaw: float) -> Vehicle:
	var vehicle: Vehicle = _game.add_vehicle(kind.new(), at, yaw)
	await physics_frames(3)
	_player.global_position = vehicle.to_global(Vector3(0.9, 0, 0))
	_player.enter(vehicle)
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
