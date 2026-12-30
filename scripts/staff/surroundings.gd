class_name Surroundings
extends RefCounted
## Was dem Personal im Weg steht und sich bewegen kann: Fahrzeuge, lose Paletten, Leute, geworfene Kisten. Einmal je Bild
## für alle zusammengetragen, damit nicht jeder selbst sucht.

## Paletten rühren sich selten: So viele Bilder gilt die letzte Liste.
const PALLETS_EVERY := 12
const VEHICLES_EVERY := 15


## Ein Rechteck auf dem Boden, das sich verschiebt und dreht.
class Block:
	var thing: Node3D
	var middle := Vector2.ZERO
	## Richtung der eigenen Breite und Länge, und die halben Maße.
	var side := Vector2.RIGHT
	var long := Vector2.DOWN
	var half := Vector2.ZERO
	var moves := Vector2.ZERO
	## Fahrzeuge weichen niemandem aus.
	var drives := false
	## Dreht sich um pivot, in Bogenmaß je Sekunde: Eine Hand-Ameise schwenkt weit aus, auch wenn sie nicht vom Fleck kommt.
	var spin := 0.0
	var pivot := Vector2.ZERO


	## Abstand vom Rand nach t Sekunden, innen negativ.
	func gap(at: Vector2, t := 0.0) -> float:
		var way := at - middle - moves * t
		if spin != 0.0 and t > 0.0:
			# Statt des Rechtecks dreht sich die Stelle andersherum.
			way = (at - moves * t - pivot).rotated(spin * t) + pivot - middle
		var off := Vector2(absf(way.dot(side)), absf(way.dot(long))) - half
		return Vector2(maxf(off.x, 0.0), maxf(off.y, 0.0)).length() + minf(maxf(off.x, off.y), 0.0)


## Jemand zu Fuß oder eine fliegende Kiste.
class Walker:
	var thing: Object
	var at := Vector2.ZERO
	var moves := Vector2.ZERO
	var radius := 0.0


var blocks: Array[Block] = []
## Fahrzeug -> [so viele Bilder gilt das noch, Stelle, Ladung, Umriss]. Was steht, wird nicht jedes Bild neu vermessen.
var _standing := {}
var walkers: Array[Walker] = []
## Steigt, sobald ein Fahrzeug anders steht oder eine Palette woanders ist: Dann kann ein Weg versperrt sein.
var version := 0
var _pallets: Array[Block] = []
var _age := 0
var _known := 0
## Ort, Drehung, Bild und Ergebnis von eben, je Fahrzeug und je Mitarbeiter.
var _before := {}


static func flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func refresh(game: Game, members: Array[CrewMember]) -> void:
	blocks.clear()
	walkers.clear()
	var parked := []
	var vehicles := game.get_tree().get_nodes_in_group("vehicles")
	for he in game.stowers():
		if he.truck:
			vehicles.append(he.truck)
	vehicles.append_array(game.crew.jacks())
	for vehicle: Vehicle in vehicles:
		var block: Block = null
		var known: Array = _standing.get(vehicle, [])
		if known and known[0] > 0 and vehicle.speed == 0.0 and known[1] == vehicle.global_transform and known[2] == vehicle.load_pallet:
			block = known[3]
			if block:
				block.spin = 0.0
			known[0] -= 1
		else:
			block = _of_vehicle(vehicle)
			_standing[vehicle] = [VEHICLES_EVERY, vehicle.global_transform, vehicle.load_pallet, block]
		if block:
			blocks.append(block)
			var turned: float = _since(vehicle, vehicle.global_position, vehicle.global_rotation.y)[1]
			if absf(turned) > 0.3:
				block.spin = turned
				block.pivot = flat(vehicle.global_position)
			if not block.drives:
				parked.append([block.middle.snappedf(0.2), block.long.snappedf(0.2)])
	_age -= 1
	if _age <= 0:
		_age = PALLETS_EVERY
		_note_pallets(game, members)
		for vehicle: Variant in _standing.keys():
			if not is_instance_valid(vehicle):
				_standing.erase(vehicle)
	for block in _pallets:
		blocks.append(block)
		parked.append(block.middle.snappedf(0.1))
	var now := hash(parked)
	if now != _known:
		_known = now
		version += 1
	if game.player.vehicle == null:
		add_walker(game.player, game.player.global_position, game.player.velocity, Balance.CREW_BODY)
	for thing: Node3D in game.get_tree().get_nodes_in_group("lying"):
		if thing is LooseCrate and thing.flying:
			add_walker(thing, thing.global_position, thing.linear_velocity, 0.3)
	for member in members:
		# Wer ein Gerät zieht, geht nicht selbst, sondern mit ihm.
		var pulled: Vector3 = _since(member, member.global_position, 0.0)[0]
		add_walker(member, member.global_position, pulled if member.jack and member.errand.rides() else member.gait.moves(), Balance.CREW_BODY)


## [Geschwindigkeit, Drehung je Sekunde] seit dem letzten Mal. Liegt kein Physikschritt dazwischen, gilt das Ergebnis von eben.
func _since(thing: Node3D, at: Vector3, yaw: float) -> Array:
	var frame := Engine.get_physics_frames()
	var last: Array = _before.get(thing, [at, yaw, frame, [Vector3.ZERO, 0.0]])
	if frame == last[2] and _before.has(thing):
		return last[3]
	var time := (frame - int(last[2])) / float(Engine.physics_ticks_per_second)
	var found := [Vector3.ZERO, 0.0]
	if time > 0.0 and time < 0.2:
		found = [((at - last[0]) / time).limit_length(3.0), clampf(angle_difference(last[1], yaw) / time, -3.0, 3.0)]
	_before[thing] = [at, yaw, frame, found]
	return found


func add_walker(thing: Object, at: Vector3, moves: Vector3, radius: float) -> void:
	var walker := Walker.new()
	walker.thing = thing
	walker.at = flat(at)
	walker.moves = flat(moves)
	walker.radius = radius
	walkers.append(walker)


## Umriss samt Gabel und Ladung.
func _of_vehicle(vehicle: Vehicle) -> Block:
	var area := Rect2()
	var first := true
	for shape in vehicle._shapes:
		if shape.disabled or not shape.shape is BoxShape3D:
			continue
		var size: Vector3 = (shape.shape as BoxShape3D).size
		var own := Rect2(shape.position.x - size.x / 2, shape.position.z - size.z / 2, size.x, size.z)
		area = own if first else area.merge(own)
		first = false
	if first:
		return null
	var block := _block(vehicle, vehicle.global_transform, area)
	block.moves = flat(-vehicle.global_basis.z) * vehicle.speed
	block.drives = absf(vehicle.speed) > 0.15
	return block


func _note_pallets(game: Game, members: Array[CrewMember]) -> void:
	_pallets.clear()
	const DECK := Rect2(-0.4, -0.6, 0.8, 1.2)
	for pallet: Node3D in game.get_tree().get_nodes_in_group("loose"):
		if pallet is Pallet and pallet.collision_layer != 0 and pallet.global_position.y < 0.5:
			_pallets.append(_block(pallet, pallet.global_transform, DECK))
	for member in members:
		if is_instance_valid(member.pallet) and member.pallet.collision_layer != 0:
			_pallets.append(_block(member.pallet, member.pallet.global_transform, DECK))


static func _block(thing: Node3D, at: Transform3D, area: Rect2) -> Block:
	var block := Block.new()
	block.thing = thing
	var middle := area.get_center()
	block.middle = flat(at * Vector3(middle.x, 0, middle.y))
	block.side = flat(at.basis.x).normalized()
	block.long = flat(at.basis.z).normalized()
	block.half = area.size / 2
	return block
