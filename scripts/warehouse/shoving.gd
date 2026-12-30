class_name Shoving
## Paletten über den Boden schieben: wie weit, wie schwer, und wo es nicht weitergeht. Dazu Rechtecke von oben gesehen,
## die sich überschneiden. Ohne Physikkörper in Bewegung: Eine ruhende Palette kostet nichts. Werte in Balance (PUSH_*).

static func rect(at: Transform3D, size: Vector2) -> Dictionary:
	var x := Vector2(at.basis.x.x, at.basis.x.z).normalized()
	return {"at": Vector2(at.origin.x, at.origin.z), "x": x, "z": x.orthogonal(), "half": size / 2.0}


static func rect_of(pallet: Pallet) -> Dictionary:
	return rect(pallet.global_transform, Vector2(Pallet.SIZE.x, Pallet.SIZE.z))


## Leer, wenn sie sich nicht berühren, sonst {way, depth, at}: way zeigt von a nach b, at liegt mitten in der Berührung.
static func overlap(a: Dictionary, b: Dictionary) -> Dictionary:
	var between: Vector2 = b.at - a.at
	var depth := INF
	var way := Vector2.ZERO
	for axis: Vector2 in [a.x, a.z, b.x, b.z]:
		var gap := absf(between.dot(axis)) - _reach(a, axis) - _reach(b, axis)
		if gap >= 0.0:
			return {}
		if -gap < depth - 0.0001:
			depth = -gap
			way = axis if between.dot(axis) >= 0.0 else -axis
	var middle := Vector2.ZERO
	var count := 0
	for pair: Array in [[a, b], [b, a]]:
		for corner in _corners(pair[0]):
			if _holds(pair[1], corner):
				middle += corner
				count += 1
	middle = middle / count if count else (a.at + b.at) / 2.0
	return {"way": Vector3(way.x, 0, way.y), "depth": depth, "at": Vector3(middle.x, 0, middle.y)}


static func _reach(of: Dictionary, axis: Vector2) -> float:
	return absf(of.x.dot(axis)) * of.half.x + absf(of.z.dot(axis)) * of.half.y


static func _corners(of: Dictionary) -> Array[Vector2]:
	var x: Vector2 = of.x * of.half.x
	var z: Vector2 = of.z * of.half.y
	return [of.at + x + z, of.at + x - z, of.at - x + z, of.at - x - z]


static func _holds(of: Dictionary, point: Vector2) -> bool:
	var off: Vector2 = point - of.at
	return absf(off.dot(of.x)) <= of.half.x + 0.001 and absf(off.dot(of.z)) <= of.half.y + 0.001


## Kilo samt Holz.
static func kilo(pallet: Pallet) -> float:
	var result := Balance.PALLET_KILO
	for good in pallet.crates:
		result += Goods.kilo(good)
	return result


## So schnell (m/s) lässt sie sich höchstens schieben.
static func pace(pallet: Pallet) -> float:
	return lerpf(Balance.PUSH_PACE.x, Balance.PUSH_PACE.y, clampf(kilo(pallet) / Balance.PUSH_FULL, 0.0, 1.0))


## Gruppe der Paletten, die geschoben wurden und noch nicht wieder ruhen.
const PUSHED := &"pushed"


## Nur was am Boden steht und nicht im Lkw liegt.
static func can_move(pallet: Pallet) -> bool:
	return pallet.collision_layer != 0 and pallet.global_position.y < 0.05 and not pallet.get_parent() is Truck


## Schiebt am Punkt at um by. Außermittig getroffen dreht sie sich.
static func shove(pallet: Pallet, by: Vector3, at: Vector3, but: Array[RID] = []) -> bool:
	const TURNING := (0.8 * 0.8 + 1.2 * 1.2) / 12.0
	var way := by.normalized()
	var arm := at - pallet.global_position
	var lever := arm.z * way.x - arm.x * way.z
	var give := TURNING / (TURNING + lever * lever)
	# Der getroffene Punkt weicht um by aus, die Mitte um weniger, dafür dreht sie sich.
	if move(pallet, by * give, lever * by.length() / (TURNING + lever * lever), but):
		return true
	return move(pallet, by, 0.0, but)


## false, wenn dort etwas steht. Was sich vorher schon überschnitt, darf auseinander.
static func move(pallet: Pallet, by: Vector3, turn: float, but: Array[RID] = []) -> bool:
	if not can_move(pallet):
		return false
	var there := Transform3D(pallet.global_basis.rotated(Vector3.UP, turn), pallet.global_position + by)
	if not _is_free(pallet, there, but) and _is_free(pallet, pallet.global_transform, but):
		return false
	PalletNoises.push(pallet, by.length() / pallet.get_physics_process_delta_time())
	pallet.global_transform = there
	# Wo sie danach zur Ruhe kommt, sieht Jobs nach: In der Ladebahn zählt sie wie abgesetzt.
	pallet.pushed = Engine.get_physics_frames()
	pallet.add_to_group(PUSHED)
	_leave_slot(pallet)
	return true


static func _is_free(pallet: Pallet, at: Transform3D, but: Array[RID]) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(Pallet.SIZE.x - 0.02, pallet.height() - 0.06, Pallet.SIZE.z - 0.02)
	query.shape = box
	query.transform = at.translated_local(Vector3.UP * (pallet.height() / 2.0 + 0.01))
	query.collision_mask = Layers.SOLID | Layers.PLAYER
	query.exclude = but + [pallet.get_rid()]
	return pallet.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Wer ganz aus seinem Platz geschoben ist, gibt ihn frei und steht dann lose herum.
static func _leave_slot(pallet: Pallet) -> void:
	if pallet.rack == null:
		return
	var off := pallet.rack.slot_transform(pallet.rack_slot).affine_inverse() * pallet.global_position
	if absf(off.x) < Balance.PUSH_LEAVES.x and absf(off.z) < Balance.PUSH_LEAVES.y:
		return
	pallet.rack.slots[pallet.rack_slot] = null
	pallet.shoved_off = true
	pallet.rack = null
	pallet.rack_slot = -1


## Steht auf diesem leeren Platz etwas Verschobenes?
static func is_covered(tree: SceneTree, place: Transform3D) -> bool:
	if place.origin.y > 0.5:
		return false
	var there := rect(place, Vector2(Pallet.SIZE.x - 0.1, Pallet.SIZE.z - 0.1))
	for pallet: Pallet in tree.get_nodes_in_group("loose"):
		if pallet.collision_layer != 0 and pallet.is_inside_tree() \
				and pallet.global_position.distance_squared_to(place.origin) < 4.0 and overlap(there, rect_of(pallet)):
			return true
	return false
