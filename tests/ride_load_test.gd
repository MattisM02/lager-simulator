extends TestCase
## Paletten in der Kurve: Gut gepackt hält sie jede Kurve aus, die das Fahrzeug schafft, schlecht gepackt nur langsame.

const FREE := Vector3(0, 0, 4)

var _game: Game


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	await physics_frames(3)


func clean_up() -> void:
	Stack.mode = Balance.STACK_MODE
	await super()


## good: gepackt wie vorgeschlagen, 1,8 m hoch. middle: eine Seite doppelt so hoch. bad: hoher Turm auf der halben Palette.
func _pallet(kind: StringName) -> Pallet:
	var pallet := Pallet.create()
	var stack := Stack.new()
	if kind == &"good":
		stack = Stack.pack({&"wasser": 24, &"mehl": 36, &"toilettenpapier": 12})
	else:
		# [Seite, Lagen]
		for column: Array in [[-0.2, 3]] if kind == &"bad" else [[-0.2, 4], [0.2, 2]]:
			for i: int in column[1]:
				for z: float in [-0.3, 0.3]:
					var piece := Stack.Piece.new(&"mehl", Stack.grip(&"mehl"))
					piece.at = Vector3(column[0], 0, z)
					piece.at.y = stack.rest_height(piece.rect())
					stack.add(piece)
	pallet.stack = stack
	pallet.crates = stack.flat()
	return pallet


## Fährt seconds im Kreis, mit diesem Anteil am Höchsttempo. Gibt [größtes Aufschaukeln, wie viel gefallen ist] zurück.
func _circle(vehicle: Vehicle, share: float, seconds: float, brake := false) -> Array:
	var before: int = vehicle.loads().reduce(func(sum: int, pallet: Pallet) -> int: return sum + pallet.crates.size(), 0)
	var swing := 0.0
	vehicle.speed = 0.0
	for i in int(seconds * 60):
		await physics_frames(1)
		vehicle.global_position = FREE
		var gas := 1.0 if vehicle.speed < vehicle.max_forward * share else 0.0
		vehicle.drive(gas, -1.0 if i > 90 else 0.0, brake and i % 120 > 100, 1.0 / 60)
		_game._ride(vehicle, 1.0 / 60)
		for pallet in vehicle.loads():
			swing = maxf(swing, pallet.ride_load.swing)
	var after: int = vehicle.loads().reduce(func(sum: int, pallet: Pallet) -> int: return sum + pallet.crates.size(), 0)
	return [swing, before - after]


func _vehicle(title: String) -> Vehicle:
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicles"):
		if vehicle.title == title:
			vehicle.set_physics_process(false)
			vehicle.global_transform = Transform3D(Basis.IDENTITY, FREE)
			return vehicle
	return null


func test_three_pallets_at_three_speeds() -> void:
	await _start()
	var jack := _vehicle("Ameise")
	var fell := {}
	for kind: StringName in [&"good", &"middle", &"bad"]:
		for share: float in [0.35, 0.65, 1.0]:
			var pallet := _pallet(kind)
			jack.grab(pallet)
			pallet._refresh()
			var result: Array = await _circle(jack, share, 5.0)
			fell["%s %.2f" % [kind, share]] = result[1]
			print("FAHRT %s %.2f: hält %.2f, geschaukelt %.2f, gefallen %d" % [kind, share, pallet.ride_load.hold(Vector3.LEFT), result[0], result[1]])
			jack.load_pallet = null
			pallet.free()
			for node in get_tree().get_nodes_in_group("lying"):
				node.free()
	for share: String in ["0.35", "0.65", "1.00"]:
		check(fell["good " + share] == 0, "Gut gepackt fällt bei %s" % share)
	for kind: String in ["middle", "bad"]:
		check(fell[kind + " 0.35"] == 0, "%s fällt bei vorsichtiger Fahrt" % kind)
	check(fell["bad 1.00"] > 0, "Ein Turm auf der halben Palette hält jede Kurve aus")
	check(fell["bad 1.00"] >= fell["middle 1.00"], "Schlecht hält mehr aus als mittel: %s" % fell)


## Schlangenlinien und Vollbremsungen mit guter Palette: Sie darf sich neigen, aber nichts verlieren. Auch leicht und schwer.
func test_a_good_pallet_survives_wild_driving() -> void:
	await _start()
	for title: String in ["Ameise", "Gabelstapler"]:
		var vehicle := _vehicle(title)
		if vehicle == null:
			continue
		for mode: StringName in Balance.STACK_RULES:
			Stack.mode = mode
			var pallet := _pallet(&"good")
			vehicle.grab(pallet)
			pallet._refresh()
			var result: Array = await _circle(vehicle, 1.0, 6.0, true)
			check(result[1] == 0, "%s, %s: %d gefallen, geschaukelt %.2f" % [title, mode, result[1], result[0]])
			vehicle.load_pallet = null
			pallet.free()


## Wer rechtzeitig langsamer wird, rettet den Stapel; sonst fällt erst etwas von oben, dann alles.
func test_slowing_down_in_time_saves_the_load() -> void:
	await _start()
	var pallet := _pallet(&"bad")
	_game.add_child(pallet)
	pallet.global_position = FREE
	pallet._refresh()
	pallet.ride_load = RideLoad.new(pallet)
	pallet.add_child(pallet.ride_load)
	var ride := pallet.ride_load
	var all := pallet.crates.size()
	var out := Vector3(-1, 0, 0) * (ride.hold(Vector3.LEFT) * 1.4)
	while ride.swing < 0.7:
		ride.feel(out, 0.0, 1.0, 1.0 / 60)
		ride._frame = Engine.get_physics_frames()
		await physics_frames(1)
	check(ride.lean != Transform3D.IDENTITY and (ride.lean * Vector3(0, 1, 0)).x < -0.02, "Neigt sich nicht nach außen: %s" % ride.lean)
	await physics_frames(120)
	check(pallet.crates.size() == all and ride.swing == 0.0 and ride.lean == Transform3D.IDENTITY, "Beruhigt sich nicht: %.2f" % ride.swing)
	var steps: Array[int] = [all]
	for i in 900:
		# Leichter geworden, hält er mehr aus: Es wird entsprechend schneller gefahren.
		out = Vector3(-1, 0, 0) * (ride.hold(Vector3.LEFT) * 1.4)
		ride.feel(out, 0.0, 1.0, 1.0 / 60)
		ride._frame = Engine.get_physics_frames()
		await physics_frames(1)
		if pallet.crates.size() != steps[-1]:
			steps.append(pallet.crates.size())
		if pallet.crates.is_empty():
			break
	check(steps.size() >= 3 and steps[1] > 0 and steps[-1] == 0, "Fällt nicht erst oben und dann ganz: %s" % [steps])


## Gehobene Gabel ist empfindlicher, Folie und der Ausbau halten mehr, langsam drehen kippt nie.
func test_what_holds_a_load() -> void:
	await _start()
	var pallet := _pallet(&"good")
	_game.add_child(pallet)
	pallet._refresh()
	var ride := RideLoad.new(pallet)
	pallet.add_child(ride)
	var usual := ride.hold(Vector3.RIGHT)
	check(ride.hold(Vector3.RIGHT, 1.5) < usual * 0.6, "Gehoben fast gleich fest")
	check(ride.hold(Vector3.RIGHT, 0.0, 1.3) > usual * 1.25, "Ausbau wirkt nicht")
	check(ride.hold(Vector3.BACK) >= usual, "Längs kippt sie leichter als quer")
	pallet.wrap()
	ride._known = -1
	check(ride.hold(Vector3.RIGHT) > usual * 1.2, "Folie hält nichts")
	var low := _pallet(&"bad")
	_game.add_child(low)
	low._refresh()
	var other := RideLoad.new(low)
	low.add_child(other)
	check(other.hold(Vector3.LEFT) < usual * 0.6, "Einseitig hält fast so viel")
	check(other.hold(Vector3.LEFT, 3.0) >= Balance.RIDE_LEAST, "Weniger als bei vorsichtiger Fahrt")


## Auf dem BT zählt jede Palette für sich, und Obst verliert die obersten Kisten, ohne dass eine verschwindet.
func test_each_pallet_on_its_own_and_fruit_loses_its_top() -> void:
	await _start()
	var fruit := Pallet.create()
	_game.add_child(fruit)
	fruit.global_position = FREE
	fruit.add_crates(&"aepfel", 12)
	var good := _pallet(&"good")
	_game.add_child(good)
	good.global_position = FREE + Vector3(3, 0, 0)
	good._refresh()
	for pallet: Pallet in [fruit, good]:
		pallet.ride_load = RideLoad.new(pallet)
		pallet.add_child(pallet.ride_load)
	for i in 240:
		fruit.ride_load.feel(Vector3(9, 0, 0), 1.5, 1.0, 1.0 / 60)
		good.ride_load.feel(Vector3(2.5, 0, 0), 0.0, 1.0, 1.0 / 60)
		for pallet: Pallet in [fruit, good]:
			pallet.ride_load._frame = Engine.get_physics_frames()
		await physics_frames(1)
		if fruit.crates.size() < 12:
			break
	check(fruit.crates.size() == 12 - Balance.RIDE_SHED, "%d Kisten noch darauf" % fruit.crates.size())
	var loose := get_tree().get_nodes_in_group("lying").filter(func(node: Node) -> bool: return node is LooseCrate).size()
	check(loose == Balance.RIDE_SHED, "%d Kisten liegen lose" % loose)
	check(good.ride_load.swing == 0.0, "Die gute daneben schaukelt mit")


func test_slippery_goods_hold_less() -> void:
	await _start()
	var holds := {}
	for good: StringName in [&"toilettenpapier", &"mehl"]:
		var pallet := Pallet.create()
		_game.add_child(pallet)
		pallet.stack = Stack.new()
		var piece := Stack.Piece.new(good, Stack.grip(good))
		pallet.stack.add(piece)
		pallet.crates = pallet.stack.flat()
		pallet._refresh()
		pallet.ride_load = RideLoad.new(pallet)
		pallet.add_child(pallet.ride_load)
		holds[good] = pallet.ride_load.hold(Vector3.BACK)
	check(holds[&"toilettenpapier"] < holds[&"mehl"], "Rutschige Folie hält so gut wie Papier: %s" % holds)
