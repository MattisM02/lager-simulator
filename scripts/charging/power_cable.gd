class_name PowerCable
extends Node3D
## Ladekabel mit Gewicht: Punktkette fester Länge (Verlet, feste Schritte im Physiktakt), am Ende ein Stecker.
## Sie liegt auf dem Boden und über Quadern auf und schläft, sobald sie ruht. Den Schlauch zeichnet cable.gdshader.
##
## outlet: Hier tritt das Kabel aus, entlang +Z. grip: Hier steckt oder hängt der Stecker, seine Spitze zeigt nach -Z;
## null = er fällt. Die Kette rechnet im Raum der Welt.

## Aufgeschlagen, mit so viel Tempo (m/s).
signal landed(force: float)

const TILES := 4
const SIDES := 8

var outlet: Node3D
var grip: Node3D:
	set = _set_grip
## Der Griff gibt nicht nach (Buchse, Halter): Wer daran zieht, muss selbst halten.
var firm := true
## Werte aus Balance: CABLE oder BATTERY_LEAD.
var values: Dictionary
var length: float
var floor_y := 0.0
var plug := Node3D.new()
## So weit hält das straffe Kabel den Stecker gerade vom Griff zurück (m).
var gap := 0.0
## Länge der Kette gegenüber der festen Länge, 1 = genau.
var stretch := 1.0
var asleep := false

## Quader, die im Weg liegen: Knoten, Lage darin und halbe Größe.
class Block:
	var node: Node3D
	var local: Transform3D
	var half: Vector3
	var at: Transform3D
	var back: Transform3D

	static func create(of: Node3D, where: Transform3D, size: Vector3) -> Block:
		var block := Block.new()
		block.node = of
		block.local = where
		block.half = size / 2.0
		return block

	## Steht er noch, wo er stand?
	func refresh() -> bool:
		var next := node.global_transform * local
		var still := next.is_equal_approx(at)
		at = next
		back = next.affine_inverse()
		return still

var _blocks: Array[Block] = []
var _now := PackedVector3Array()
var _old := PackedVector3Array()
var _shown := PackedVector3Array()
var _sides := PackedVector3Array()
var _mass := PackedFloat32Array()
var _thick := PackedFloat32Array()
var _rest := PackedFloat32Array()
## Weg entlang des Kabels vom Austritt bis zu jedem Punkt.
var _arc := PackedFloat32Array()
var _look := ShaderMaterial.new()
var _tube := MeshInstance3D.new()
var _outlet_at := Transform3D.IDENTITY
var _plug_at := Transform3D.IDENTITY
var _grip_at := Transform3D.IDENTITY
var _blend_from := Transform3D.IDENTITY
var _blend := 1.0
var _give := 0.0
var _calm := 0.0
## So lange hängt es schon überdehnt hinter einer Ecke fest, und so lange darf es darum noch frei hindurch.
var _stuck := 0.0
var _loosen := 0.0
var _look_around := randi() % 20
var _moved := true


func _init(from: Node3D, with: Dictionary) -> void:
	outlet = from
	values = with
	length = with.length


func _ready() -> void:
	top_level = true
	# Der Schlauch blendet selbst zwischen den Schritten.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	plug.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_child(plug)
	_build_tube()
	_outlet_at = outlet.global_transform
	global_transform = Transform3D(Basis.IDENTITY, _outlet_at.origin)
	_lay_out()


## Legt die Kette neu aus, in weichem Bogen vom Austritt zum Stecker.
func _lay_out() -> void:
	var count: int = values.points
	var piece: float = (length - values.plug) / (count - 2)
	_plug_at = grip.global_transform if grip else _outlet_at.translated(Vector3(0.4, -0.3, 0.3))
	_grip_at = _plug_at
	_blend = 1.0
	_now.resize(count)
	_mass.resize(count)
	_thick.resize(count)
	_rest.resize(count)
	_arc.resize(count)
	_mass.fill(1.0)
	_thick.fill(values.radius)
	_rest.fill(piece)
	_rest[count - 2] = values.plug
	_mass[0] = 0.0
	_mass[1] = 0.0
	for i in [count - 1, count - 2]:
		_thick[i] = values.plug_radius
	for i in count:
		_arc[i] = _arc[i - 1] + _rest[i - 1] if i > 0 else 0.0
	_place_outlet(_outlet_at)
	_place_plug(_plug_at)
	var from := _now[1]
	var to := _now[count - 2]
	# Reicht es bis zum Boden, liegt der Rest dort als Schlinge vor dem Austritt, sonst hängt es im Bogen. Beides genau so lang
	# wie das Kabel: Sonst schnellt es beim ersten Schritt zusammen.
	var free := length - _rest[0] - _rest[count - 2]
	var low := floor_y + _thick[2]
	var ends: Array[Vector3] = [from, to]
	var aside := Vector3.DOWN
	if from.y + to.y - low * 2.0 + Vector2(from.x - to.x, from.z - to.z).length() < free:
		ends = [from, Vector3(from.x, low, from.z), Vector3(to.x, low, to.z), to]
		aside = _outlet_at.basis.y
	var deep := 0.0
	var step := length
	while step > 0.001:
		if _length_of(_bow(ends, aside * (deep + step))) < free:
			deep += step
		step /= 2.0
	var way := _bow(ends, aside * deep)
	var k := 0
	var gone := 0.0
	for i in range(2, count - 2):
		var goal := (i - 1) * _rest[1]
		while k < way.size() - 2 and gone + way[k].distance_to(way[k + 1]) < goal:
			gone += way[k].distance_to(way[k + 1])
			k += 1
		_now[i] = way[k] + (way[k + 1] - way[k]).limit_length(goal - gone)
	_old = _now.duplicate()
	_shown = _now.duplicate()
	_set_weights()
	_look.set_shader_parameter("count", count)
	plug.global_transform = _plug_at
	plug.reset_physics_interpolation()
	_moved = true
	_show()


## Weg durch ends, dessen mittleres Stück um aside ausbaucht.
static func _bow(ends: Array[Vector3], aside: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	var middle := ends.size() / 2 - 1
	if middle > 0:
		result.append(ends[0])
	for i in 33:
		var share := i / 32.0
		result.append(ends[middle].lerp(ends[middle + 1], share) + aside * 4.0 * share * (1.0 - share))
	if middle > 0:
		result.append(ends[3])
	return result


static func _length_of(way: PackedVector3Array) -> float:
	var total := 0.0
	for i in way.size() - 1:
		total += way[i].distance_to(way[i + 1])
	return total


## Ruht unsichtbar, etwa unter der geschlossenen Haube, und kostet dann nichts. Danach liegt es frisch da, wo das Gerät jetzt steht.
func pause(on: bool) -> void:
	set_physics_process(not on)
	set_process(not on)
	if not on and not _now.is_empty():
		_outlet_at = outlet.global_transform.orthonormalized()
		global_position = _outlet_at.origin
		_lay_out()
		_look_around = 20
		wake()


func wake() -> void:
	asleep = false
	_calm = 0.0


## Spitze des Steckers.
func tip() -> Vector3:
	return _now[-1]


## Wie straff es wäre, steckte der Stecker so: 1 = gerade gezogen. Austritt und Stecker selbst sind starr.
func pull_at(goal: Transform3D) -> float:
	var tail := goal.origin + goal.basis.z.normalized() * _rest[-2]
	return _start().distance_to(tail) / (length - _rest[-2] - _rest[0])


## Ende des starren ersten Glieds in der Verschraubung.
func _start() -> Vector3:
	return outlet.global_position + outlet.global_basis.z.normalized() * _rest[0]


func _set_grip(to: Node3D) -> void:
	if grip == to:
		return
	grip = to
	wake()
	if _now.is_empty():
		return
	_blend_from = _plug_at
	_blend = 0.0
	_give = 0.0
	gap = 0.0
	_set_weights()


func _set_weights() -> void:
	var light: float = 0.0 if grip else values.plug_lightness
	_mass[-1] = light
	_mass[-2] = light


func _place_outlet(at: Transform3D) -> void:
	_now[0] = at.origin
	_now[1] = at.origin + at.basis.z * _rest[0]


func _place_plug(at: Transform3D) -> void:
	_now[-1] = at.origin
	_now[-2] = at.origin + at.basis.z * _rest[-2]


func _physics_process(delta: float) -> void:
	_look_around += 1
	if _look_around >= 20:
		_look_around = 0
		_find_blocks()
	var still := _follow(delta)
	for block in _blocks:
		if not is_instance_valid(block.node) or not block.node.is_inside_tree():
			_look_around = 20
			return
		still = block.refresh() and still
	if not still:
		wake()
	if asleep:
		if _moved:
			_shown = _now.duplicate()
			_show()
			_moved = false
		return
	_shown = _now.duplicate()
	_step(delta)
	_finish(delta)
	_show()
	_moved = true


func _process(_delta: float) -> void:
	if not asleep:
		_look.set_shader_parameter("share", Engine.get_physics_interpolation_fraction())


## Wo Austritt und Griff jetzt sind. Wahr, wenn beide ruhen.
func _follow(delta: float) -> bool:
	var still := outlet.global_transform.is_equal_approx(_outlet_at)
	if grip:
		still = still and _blend >= 1.0 and grip.global_transform.is_equal_approx(_grip_at)
		_grip_at = grip.global_transform.orthonormalized()
		_blend = minf(_blend + delta / values.snap, 1.0)
	return still


func _step(delta: float) -> void:
	const PARTS := 4
	## Ein Hauch Nachgeben hält die Lösung stabil, auch wenn beide Enden weiter auseinander sind, als das Kabel lang ist.
	const SOFT := 0.002
	var count := _now.size()
	var last := count - 1
	var h := delta / PARTS
	var fall := Vector3.DOWN * 9.81 * h * h
	var keep := exp(-float(values.damping) * h)
	var most: float = values.top_speed * h
	var bend: float = values.bend
	var from_outlet := _outlet_at
	var to_outlet := outlet.global_transform.orthonormalized()
	var from_plug := _plug_at
	var to_plug := _plug_goal()
	var near := _near_blocks()
	var hit := 0.0
	# Eigene Namen statt der Felder: In den Schleifen spart das die Hälfte der Zeit.
	var now := _now
	var old := _old
	var mass := _mass
	var rest := _rest
	var arc := _arc
	var thick := _thick
	var whole := arc[last]
	# Gehalten steht das letzte Glied, der Stecker, fest.
	var end := last - 1 if grip else last
	var ways := PackedVector3Array()
	var links := PackedFloat32Array()
	var pulls := PackedFloat32Array()
	ways.resize(count)
	links.resize(count)
	pulls.resize(count)
	for part in PARTS:
		for i in range(2, count):
			if mass[i] == 0.0:
				continue
			var way := (now[i] - old[i]) * keep
			old[i] = now[i]
			now[i] += way.limit_length(most) + fall
		var share := (part + 1.0) / PARTS
		var out := from_outlet.interpolate_with(to_outlet, share)
		old[0] = now[0]
		old[1] = now[1]
		now[0] = out.origin
		now[1] = out.origin + out.basis.z * rest[0]
		if grip:
			var held := from_plug.interpolate_with(to_plug, share)
			old[last] = now[last]
			old[last - 1] = now[last - 1]
			now[last] = held.origin
			now[last - 1] = held.origin + held.basis.z * rest[last - 1]
		# Wer weiter vom Austritt (oder vom gehaltenen Stecker) weg ist, als Kabel dazwischen liegt, rückt sofort nach.
		for i in range(2, count):
			if mass[i] == 0.0:
				continue
			now[i] = now[0] + (now[i] - now[0]).limit_length(arc[i])
			if grip:
				now[i] = now[last] + (now[i] - now[last]).limit_length(whole - arc[i])
		# Steif gegen Knicke: Der übernächste Punkt bleibt auf Abstand.
		for i in range(1, last - 1):
			var span := now[i + 2] - now[i]
			var least := (rest[i] + rest[i + 1]) * bend
			var apart := span.length()
			if apart < least and apart > 0.0001:
				var both := mass[i] + mass[i + 2]
				if both > 0.0:
					span *= (least - apart) / apart / both * 0.5
					now[i] -= span * mass[i]
					now[i + 2] += span * mass[i + 2]
		# Alle Glieder auf ihre Länge, in einem Zug gelöst (Tridiagonalsystem): Nachbar für Nachbar bliebe ein straffes Kabel
		# gut 4 % zu lang.
		for i in range(1, end):
			ways[i] = (now[i + 1] - now[i]).normalized()
		for i in range(1, end):
			var way := ways[i]
			var both := mass[i] + mass[i + 1] + SOFT
			var wrong := rest[i] - way.dot(now[i + 1] - now[i])
			if i > 1:
				var link := -mass[i] * ways[i - 1].dot(way)
				both -= link * links[i - 1]
				wrong -= link * pulls[i - 1]
			links[i] = -mass[i + 1] * way.dot(ways[i + 1]) / both if i < end - 1 else 0.0
			pulls[i] = wrong / both
		for i in range(end - 2, 0, -1):
			pulls[i] -= links[i] * pulls[i + 1]
		for i in range(1, end):
			var shift := ways[i] * clampf(pulls[i], -0.2, 0.2)
			now[i] -= shift * mass[i]
			now[i + 1] += shift * mass[i + 1]
		# Quader: Punkte und die Mitten dazwischen (ungerade Nummern).
		for pair in near:
			var block := _blocks[pair.x]
			var i := pair.y >> 1
			var middle := pair.y & 1 == 1
			var spot := (now[i] + now[i + 1]) * 0.5 if middle else now[i]
			var push := _out_of(block, spot, thick[i])
			if push == Vector3.ZERO:
				continue
			if middle:
				if mass[i] > 0.0:
					now[i] += push
				if mass[i + 1] > 0.0:
					now[i + 1] += push
			elif mass[i] > 0.0:
				now[i] += push
				var normal := push.normalized()
				var slide := now[i] - old[i]
				var into := slide.dot(normal)
				old[i] += (slide - normal * into) * 0.3 + normal * into
		for i in range(2, count):
			var low := floor_y + thick[i]
			if now[i].y < low and mass[i] > 0.0:
				var speed := (old[i].y - now[i].y) / h
				now[i].y = low
				# Reibung auf dem Beton, der Stecker prallt ein wenig ab.
				var slide := now[i] - old[i]
				old[i] += Vector3(slide.x, 0.0, slide.z) * 0.35
				old[i].y = low
				if i >= last - 1 and speed > 0.5:
					hit = maxf(hit, speed)
					old[i].y = low - speed * h * values.bounce
	_now = now
	_old = old
	_outlet_at = to_outlet
	if grip:
		_plug_at = to_plug
	else:
		var along := (_now[last - 1] - _now[last]).normalized()
		var up := _plug_at.basis.y
		if absf(up.dot(along)) > 0.98:
			up = _plug_at.basis.x
		var side := up.cross(along).normalized()
		_plug_at = Transform3D(Basis(side, along.cross(side), along), _now[last])
	if hit > 0.8:
		landed.emit(hit)


## Wohin der Stecker soll: zum Griff, aber nie weiter, als das Kabel reicht.
func _plug_goal() -> Transform3D:
	if grip == null:
		return _plug_at
	var goal := _grip_at
	if _blend < 1.0:
		goal = _blend_from.interpolate_with(_grip_at, smoothstep(0.0, 1.0, _blend))
	var start := _start()
	var tail := goal.origin + goal.basis.z * _rest[-2]
	var most := (length - _rest[-2] - _rest[0]) * 0.985
	var held := start + (tail - start).limit_length(most)
	held += (_now[-3] - held).limit_length(_give)
	gap = held.distance_to(tail)
	goal.origin += held - tail
	return goal


## Misst, ob die Kette länger ist als erlaubt (um eine Ecke gespannt), und ob sie ruht.
func _finish(delta: float) -> void:
	var total := 0.0
	var most := 0.0
	for i in _now.size():
		most = maxf(most, _now[i].distance_squared_to(_shown[i]))
		if i > 0:
			total += _now[i].distance_to(_now[i - 1])
	stretch = total / length
	# Nach einem heftigen Ruck kann es sich um eine Ecke verklemmen. Dann löst es sich von selbst.
	_loosen = maxf(_loosen - delta, 0.0)
	_stuck = _stuck + delta if stretch > 1.04 and _loosen == 0.0 else 0.0
	if _stuck > 0.2:
		_stuck = 0.0
		_loosen = 0.3
	if grip and not firm:
		var over := total - length * 1.01
		_give = clampf(_give + over * 0.5 if over > 0.0 else _give - 0.3 * delta if stretch < 1.006 else _give, 0.0, 1.0)
	var quiet: float = values.quiet * delta
	_calm = _calm + delta if most < quiet * quiet else 0.0
	if _calm > 0.4 and _loosen == 0.0 and stretch < 1.04:
		asleep = true


## Schub, der einen Punkt auf dem kürzesten Weg aus dem Quader bringt.
func _out_of(block: Block, spot: Vector3, radius: float) -> Vector3:
	var at := block.back * spot
	var deep := block.half + Vector3.ONE * radius - at.abs()
	if deep.x <= 0.0 or deep.y <= 0.0 or deep.z <= 0.0:
		return Vector3.ZERO
	var push := Vector3.ZERO
	if deep.y <= deep.x and deep.y <= deep.z:
		push.y = deep.y * signf(at.y)
	elif deep.x <= deep.z:
		push.x = deep.x * signf(at.x)
	else:
		push.z = deep.z * signf(at.z)
	return block.at.basis * push


## Welche Punkte welchem Quader in diesem Schritt nahe kommen: (Quader, Punkt * 2 + Mitte).
func _near_blocks() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if _blocks.is_empty() or _loosen > 0.0:
		return result
	var reach_around := 0.12
	var around := AABB(_now[0], Vector3.ZERO)
	for spot in _now:
		around = around.expand(spot)
	around = around.grow(reach_around)
	for b in _blocks.size():
		var block := _blocks[b]
		if not around.intersects(block.at * AABB(-block.half, block.half * 2.0)):
			continue
		var wide := AABB(-block.half, block.half * 2.0).grow(reach_around)
		for i in range(1, _now.size() - 1):
			if wide.has_point(block.back * _now[i]):
				result.append(Vector2i(b, i * 2))
				result.append(Vector2i(b, i * 2 + 1))
		if _mass[-1] > 0.0 and wide.has_point(block.back * _now[-1]):
			result.append(Vector2i(b, (_now.size() - 1) * 2))
	return result


## Sucht Quader in Reichweite: Wände, Ladung, Fahrzeuge mit ihren genaueren Maßen.
func _find_blocks() -> void:
	var around := AABB(_now[0], Vector3.ZERO)
	for spot in _now:
		around = around.expand(spot)
	around = around.grow(0.4)
	var shape := BoxShape3D.new()
	shape.size = around.size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = around.get_center()
	query.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.GOODS
	var found: Array[Block] = []
	var seen := {}
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 24):
		var body := hit.collider as CollisionObject3D
		if body is Vehicle:
			if not seen.has(body):
				seen[body] = true
				found.append_array((body as Vehicle).cable_blocks())
			continue
		if body == null:
			continue
		var owner_id := body.shape_find_owner(hit.shape)
		var box := body.shape_owner_get_shape(owner_id, 0) as BoxShape3D
		if box == null:
			continue
		var local := body.shape_owner_get_transform(owner_id)
		# Der Boden selbst ist schon floor_y.
		if (body.global_transform * local * AABB(-box.size / 2.0, box.size)).end.y > floor_y + 0.01:
			found.append(Block.create(body, local, box.size))
	var same := found.size() == _blocks.size()
	for i in found.size():
		same = same and found[i].node == _blocks[i].node and found[i].local == _blocks[i].local and found[i].half == _blocks[i].half
	if not same:
		_blocks = found
		wake()


func _show() -> void:
	var count := _now.size()
	var home := global_position
	var now := PackedVector3Array()
	var before := PackedVector3Array()
	now.resize(count)
	before.resize(count)
	_sides.resize(count)
	var side := _outlet_at.basis.x
	for i in count:
		now[i] = _now[i] - home
		before[i] = _shown[i] - home
		var along := (_now[mini(i + 1, count - 1)] - _now[maxi(i - 1, 0)]).normalized()
		# Ohne Verdrehung von Punkt zu Punkt weitergereicht.
		side = side - along * side.dot(along)
		side = side.normalized() if side.length_squared() > 0.0001 else along.cross(Vector3(along.y, along.z, along.x)).normalized()
		_sides[i] = side
	if values.twin > 0.0:
		# Die beiden Leitungen kommen unverdreht am Stecker an: Der Drall verteilt sich über das ganze Kabel.
		var axis := _plug_at.basis.z * -1.0
		var twist := _sides[count - 2].signed_angle_to(_plug_at.basis.x, axis)
		for i in range(1, count):
			var along := (_now[mini(i + 1, count - 1)] - _now[i - 1]).normalized()
			if along != Vector3.ZERO:
				_sides[i] = _sides[i].rotated(along, twist * minf(i / (count - 2.0), 1.0))
	_look.set_shader_parameter("now", now)
	_look.set_shader_parameter("before", before)
	_look.set_shader_parameter("side", _sides)
	if asleep:
		_look.set_shader_parameter("share", 1.0)
	plug.global_transform = _plug_at


func _build_tube() -> void:
	_look.shader = load("res://assets/shaders/cable.gdshader")
	_look.set_shader_parameter("radius", values.radius)
	_look.set_shader_parameter("twin", values.twin)
	var rings: int = (values.points - 2) * TILES + 1
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var which := PackedVector2Array()
	var indices := PackedInt32Array()
	for line: float in ([-1.0, 1.0] if values.twin > 0.0 else [0.0]):
		for ring in rings:
			for side in SIDES + 1:
				points.append(Vector3.ZERO)
				uvs.append(Vector2(float(ring) / TILES, float(side) / SIDES))
				which.append(Vector2(line, 0))
				if ring > 0 and side > 0:
					var here := points.size() - 1
					var back := here - SIDES - 1
					indices.append_array([back - 1, here - 1, back, back, here - 1, here])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = which
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(-Vector3.ONE * length, Vector3.ONE * length * 2.0)
	_tube.mesh = mesh
	_tube.material_override = _look
	add_child(_tube)
