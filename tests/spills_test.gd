extends TestCase
## Ausgelaufene Flüssigkeit: Menge, Ausbreitung, Hindernisse, Aufsaugen, Speichern.

const AT := Vector3(1.0, 0, 5.0)
## So lange darf eine Flasche höchstens laufen (Physikschritte).
const LONG := 1500

var _spills: Spills


func _set_up() -> void:
	_spills = Spills.new()
	add_child(_spills)


func _calm() -> void:
	for i in LONG:
		await get_tree().physics_frame
		if Spills.is_calm():
			return
	check(false, "Lache kommt nicht zur Ruhe")


func _near(got: float, wanted: float, what: String) -> void:
	check(absf(got - wanted) < wanted * 0.01, "%s: %.4f statt %.4f" % [what, got, wanted])


func test_nothing_gets_lost_and_it_comes_to_rest() -> void:
	_set_up()
	for kind: StringName in Spills.KINDS:
		Spills.clear()
		Spills.pour(AT, kind, 1.0, Vector3(1.5, 0, 0))
		_near(Spills.total(), 1.0, "%s gleich nach dem Bruch" % kind)
		await physics_frames(20)
		_near(Spills.total(), 1.0, "%s beim Auslaufen" % kind)
		await _calm()
		_near(Spills.total(), 1.0, "%s in Ruhe" % kind)
		check(Spills.area() > 0.12 and Spills.area() < 1.6, "%s bedeckt %.2f m²" % [kind, Spills.area()])


func test_more_liquid_covers_more_floor() -> void:
	_set_up()
	Spills.pour(AT, &"wasser", 0.5)
	await _calm()
	var small := Spills.area()
	Spills.clear()
	check(Spills.total() == 0.0 and Spills.area() == 0.0, "Nach dem Aufräumen liegt noch etwas")
	Spills.pour(AT, &"wasser", 3.0)
	await _calm()
	check(Spills.area() > small * 3.0, "3 l bedecken %.2f m², 0,5 l schon %.2f" % [Spills.area(), small])


func test_oil_spreads_less_than_water() -> void:
	_set_up()
	Spills.pour(AT, &"wasser", 1.0)
	await _calm()
	var water := Spills.area()
	Spills.clear()
	Spills.pour(AT, &"oel", 1.0)
	await _calm()
	check(Spills.area() < water, "Öl läuft so weit wie Wasser")


func test_flows_around_obstacles() -> void:
	_set_up()
	var block := StaticBody3D.new()
	block.collision_layer = Layers.GOODS
	Geo.collider(block, Vector3(0.6, 1, 0.6), Vector3(0, 0.5, 0))
	block.position = AT + Vector3(0.45, 0, 0)
	add_child(block)
	await physics_frames(2)
	Spills.pour(AT, &"saft", 2.0)
	# Auch wenn die Flasche oben auf der Palette bricht, läuft es daneben auf den Boden.
	Spills.pour(block.position + Vector3(0, 1, 0), &"saft", 1.0)
	await _calm()
	_near(Spills.total(), 3.0, "Menge neben dem Hindernis")
	for x in range(-2, 3):
		for z in range(-2, 3):
			check(not Spills.is_wet(block.position + Vector3(x, 0, z) * 0.1), "Flüssigkeit unter dem Hindernis")


func test_puddles_mix() -> void:
	_set_up()
	Spills.pour(AT, &"rotwein", 1.5)
	Spills.pour(AT + Vector3(0.7, 0, 0), &"milch", 1.5)
	await _calm()
	_near(Spills.total(), 3.0, "Gemischte Menge")
	var pink := 0
	for cell in _spills._wet_cells():
		var tone := _spills._tone[cell]
		if tone.r > 0.25 and tone.r < 0.78:
			pink += 1
	check(pink > 3, "Milch und Wein mischen sich nicht")


func test_soaking_up_leaves_a_dry_strip() -> void:
	_set_up()
	Spills.pour(AT, &"bier", 2.0)
	await _calm()
	var got := 0.0
	for i in 60:
		got += Spills.soak_up(AT + Vector3(0, 0, 1.5 - i * 0.05), Vector3.RIGHT, 0.4, 0.15)
	_near(Spills.total() + got, 2.0, "Boden und Tank zusammen")
	check(got > 0.5, "Kaum etwas aufgesaugt: %.2f l" % got)
	check(not Spills.is_wet(AT), "In der Bahn steht noch etwas")
	Spills.clear()
	Spills.pour(AT, &"bier", 2.0)
	await _calm()
	check(is_equal_approx(Spills.soak_up(AT, Vector3.RIGHT, 3.0, 3.0, 0.3), 0.3), "Voller Tank saugt weiter")


func test_shards_protect_their_spot() -> void:
	_set_up()
	Spills.smash(AT, &"rotwein", 0.75)
	await _calm()
	var shards := get_tree().get_nodes_in_group("shards")
	check(shards.size() == 1, "Keine Scherben")
	for i in 5:
		Spills.soak_up(AT, Vector3.RIGHT, 4.0, 4.0)
	check(Spills.total() > 0.0, "Unter den Scherben ist es trocken")
	(shards[0] as Shards).pick_up()
	Spills.soak_up(AT, Vector3.RIGHT, 4.0, 4.0)
	check(Spills.total() < 0.001, "Nach dem Aufheben bleibt etwas liegen")


func test_saving_and_loading() -> void:
	_set_up()
	Spills.smash(AT, &"bier", 1.0)
	await _calm()
	Spills.pour(AT + Vector3(3, 0, 0), &"milch", 1.0)
	await physics_frames(5)
	var data: Dictionary = bytes_to_var(var_to_bytes(_spills.to_save()))
	_near(Spills.total(), 2.0, "Menge nach dem Speichern")
	var tone := _spills._tone[_spills._cell(AT)]
	_spills.free()
	for node in get_tree().get_nodes_in_group("shards"):
		node.free()
	_set_up()
	_spills.from_save(data)
	_near(Spills.total(), 2.0, "Menge nach dem Laden")
	check(Spills.kind_at(AT) == &"bier", "Sorte ist weg")
	check(_spills._tone[_spills._cell(AT)].is_equal_approx(tone) or absf(_spills._tone[_spills._cell(AT)].r - tone.r) < 0.01, "Farbe ist anders")
	check(get_tree().get_nodes_in_group("shards").size() == 1, "Scherben fehlen")
	await _calm()
	_near(Spills.total(), 2.0, "Menge in Ruhe nach dem Laden")
	_spills.from_save({})
	check(Spills.total() == 0.0, "Alter Spielstand bringt Lachen mit")


func test_calls_without_a_hall_do_nothing() -> void:
	Spills.pour(AT, &"wasser", 1.0)
	Spills.smash(AT, &"wasser", 1.0)
	check(Spills.total() == 0.0 and Spills.is_calm() and Spills.hold(AT) == 1.0, "Ohne Halle passiert etwas")
	_set_up()
	Spills.pour(Vector3(500, 0, 0), &"wasser", 1.0)
	check(Spills.total() == 0.0, "Draußen läuft etwas aus")


func test_wheels_lose_grip_in_a_puddle() -> void:
	_set_up()
	Spills.pour(AT, &"oel", 2.0)
	await _calm()
	check(Spills.hold(AT) < 1.0 and Spills.hold(AT) > 0.3, "Halt im Öl: %.2f" % Spills.hold(AT))
	check(Spills.hold(AT + Vector3(5, 0, 0)) == 1.0, "Trockener Boden rutscht")


func test_staff_walk_around_a_puddle() -> void:
	_set_up()
	var grid := WalkGrid.new()
	add_child(grid)
	grid.scan(Rect2(-6, -6, 12, 12))
	for i in 60:
		await get_tree().physics_frame
		if grid.is_usable():
			break
	var from := Vector3(-4, 0, 0)
	var to := Vector3(4, 0, 0)
	check(grid.path(from, to).size() <= 3, "Auf trockenem Boden kein gerader Weg")
	Spills.pour(Vector3.ZERO, &"wasser", 4.0)
	await _calm()
	var wet := 0
	var way := grid.path(from, to)
	for i in way.size() - 1:
		for part in 40:
			wet += int(Spills.is_wet(way[i].lerp(way[i + 1], part / 40.0)))
	check(wet == 0, "Der Weg führt durch die Lache")
	check(way[-1].distance_to(to) < 0.6, "Ziel nicht erreicht")
	Spills.clear()
	check(grid.path(from, to).size() <= 3, "Umweg, obwohl es trocken ist")
