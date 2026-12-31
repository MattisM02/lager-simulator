extends TestCase
## Neigt sich die Ladung, neigt sich alles gemeinsam: Kisten, Ware, Folie, Palettenschein und Schatten. Nichts kommt durch die Folie.
## Gestoßen und gegriffen wird weiter am geraden Stapel.

const FREE := Vector3(0, 0, 4)
## So viel (m) darf eine Kiste ringsum über die Folie stehen. Unten beginnt die Folie erst über dem Holz.
const PAST := 0.003

var _game: Game


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	await physics_frames(3)


## Volle und halbe Palette Obst, volle und halbe Palette Lagerware, eine von Hand gepackte.
func _pallets() -> Dictionary:
	var result := {}
	for load_of: Array in [["Obst voll", &"aepfel", 1.0], ["Obst halb", &"aepfel", 0.5], ["Lagerware voll", &"mehl", 1.0], ["Lagerware halb", &"mehl", 0.5]]:
		result[load_of[0]] = _game._add_pallet(_goods(load_of[1], load_of[2]), Transform3D(Basis.IDENTITY, FREE))
	var packed := Pallet.create()
	packed.stack = Stack.pack({&"wasser": 24, &"mehl": 36, &"toilettenpapier": 12})
	packed.crates = packed.stack.flat()
	packed.position = FREE
	_game.add_child(packed)
	result["gepackt"] = packed
	return result


func _goods(good: StringName, share: float) -> Array[StringName]:
	var one := Pallet.create(good, 1)
	var goods: Array[StringName] = []
	goods.resize(roundi(one.capacity() * share))
	goods.fill(good)
	one.free()
	return goods


## Größter Ausschlag in acht Richtungen, dazu die Mitte davon.
func test_cargo_lean_takes_everything_along() -> void:
	await _start()
	var pallets := _pallets()
	for title: String in pallets:
		var pallet: Pallet = pallets[title]
		pallet.wrap()
		await _frames(3)
		check(pallet._film.is_visible_in_tree(), "%s: ohne Folie" % title)
		var parts := _parts(pallet)
		check(parts.size() >= 3, "%s: nur %d Teile" % [title, parts.size()])
		var rest := {}
		for part: Node3D in parts:
			rest[part] = pallet._film.global_transform.affine_inverse() * part.global_transform
		var over := _past_the_film(pallet)
		check(over <= PAST, "%s: steht schon gerade %.1f cm über" % [title, over * 100])
		var box := pallet._shape.global_transform
		var size: Vector3 = (pallet._shape.shape as BoxShape3D).size
		for step in 8:
			for share: float in [0.5, 1.0]:
				_tip(pallet, Vector3.BACK.rotated(Vector3.UP, step * PI / 4), share)
				var case := "%s, Richtung %d°, %d %%" % [title, step * 45, share * 100]
				check(pallet._film.global_basis.y.angle_to(Vector3.UP) > 0.02 * share, "%s: Folie steht gerade" % case)
				for part: Node3D in parts:
					var now := pallet._film.global_transform.affine_inverse() * part.global_transform
					check(now.is_equal_approx(rest[part]), "%s: %s neigt sich anders als die Folie" % [case, part.name])
				check(_past_the_film(pallet) <= over + 0.0005, "%s: %.1f cm durch die Folie" % [case, _past_the_film(pallet) * 100])
				check(pallet._shape.global_transform == box and (pallet._shape.shape as BoxShape3D).size == size, "%s: Stoßkasten bewegt" % case)
		pallet.ride_load._show(Transform3D.IDENTITY)
		check(pallet._cargo.transform.is_equal_approx(Transform3D.IDENTITY), "%s: bleibt schief" % title)
		pallet.free()


## Mit der Hand-Ameise, der Ameise und dem Stapler: scharfe Kurve in beide Richtungen und Vollbremsung.
func test_cargo_lean_on_the_road() -> void:
	await _start()
	for person in _game.crew.members():
		person.position.x += 60.0
	for make: GDScript in [HandJack, PalletJack, Forklift]:
		var truck := _game.add_vehicle(make.new(), FREE + Vector3(0, 0, 8), 0.0)
		var pallet := _game._add_pallet(_goods(&"aepfel", 1.0), Transform3D(Basis.IDENTITY, truck.load_point()))
		truck.grab(pallet)
		await physics_frames(3)
		var rest := _past_the_film(pallet)
		var most := 0.0
		for plan: Array in [[1.0, 0.0, false, 70], [1.0, 1.0, false, 60], [1.0, -1.0, false, 60], [0.0, 0.0, true, 50]]:
			for i in int(plan[3]):
				truck.drive(plan[0], plan[1], plan[2], 1.0 / 60.0)
				pallet.ride(truck, 1.0 / 60.0)
				# Kräftiger als erlaubt, damit sie wirklich kippelt.
				pallet.ride_load.strain = maxf(pallet.ride_load.strain, 0.99)
				await physics_frames(1)
				most = maxf(most, pallet._film.global_basis.y.angle_to(truck.global_basis.y))
				check(_past_the_film(pallet) <= rest + 0.0005, "%s: %.1f cm durch die Folie" % [truck.title, _past_the_film(pallet) * 100])
		check(most > 0.005, "%s: Die Ladung neigt sich gar nicht" % truck.title)
		truck.queue_free()
		await physics_frames(2)


## Kippt die Ladung über ihre Kante, wie RideLoad es in der Kurve tut. share 1: kurz bevor sie abrutscht, samt Schaukeln.
func _tip(pallet: Pallet, way: Vector3, share: float) -> void:
	if pallet.ride_load == null:
		pallet.ride_load = RideLoad.new(pallet)
		pallet.add_child(pallet.ride_load)
	pallet.ride_load.set_physics_process(false)
	var angle := (Balance.RIDE_LEAN + Balance.RIDE_FALL) * 1.3 * share
	var edge := Vector3(way.x * Stack.DECK.x / 2, 0, way.z * Stack.DECK.y / 2)
	pallet.ride_load._show(Transform3D(Basis.IDENTITY, edge) * Transform3D(Basis(Vector3.UP.cross(way).normalized(), angle), Vector3.ZERO)
			* Transform3D(Basis.IDENTITY, -edge))


## Alles Gezeichnete der Ladung, ohne das Holz und die Hinweise.
func _parts(pallet: Pallet) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node: Node3D in pallet.find_children("*", "GeometryInstance3D", true, false):
		if node.is_visible_in_tree() and node != pallet._film and not node.get_parent() is Wobble and node.layers == Layers.INDOOR \
				and not _is_wood(pallet, node):
			result.append(node)
	return result


func _is_wood(pallet: Pallet, node: Node3D) -> bool:
	return node.get_parent() == pallet and _box(node).end.y < Pallet.SIZE.y + 0.01


func _box(node: Node3D) -> AABB:
	return (node as GeometryInstance3D).get_aabb()


## So weit (m) steht die am weitesten überstehende Ecke der Ware seitlich über die Folie.
func _past_the_film(pallet: Pallet) -> float:
	var half: Vector3 = Pallet.film_mesh().size / 2.0
	var to_film := pallet._film.global_transform.affine_inverse()
	var most := -INF
	for part in _parts(pallet):
		if part == pallet._slip or part == pallet._shadow:
			continue
		var box := _box(part)
		for corner in 8:
			var at := to_film * part.global_transform * box.get_endpoint(corner)
			most = maxf(most, maxf(absf(at.x) - half.x, absf(at.z) - half.z))
	return most


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
