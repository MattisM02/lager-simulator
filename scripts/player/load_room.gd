class_name LoadRoom
extends Node
## Platz für die Kisten in der Hand: Sie dringen in nichts ein. Vor einem Hindernis zieht man sie an den Körper oder hebt
## sie darüber; reicht das nicht, hält die Last einen auf wie der eigene Körper (HARD). Der Blick bleibt dabei immer frei:
## Passt die Last nicht mit herum, bleibt sie mit dem Oberkörper zurück, bis wieder Platz ist.

## Abstand (m), den die Last zu allem hält: enger angezogen und in der Physik.
const SKIN := 0.015
const HARD := 0.035
## So nah (m) kommt ihre Rückseite an die Körpermitte.
const HUG := 0.24
## So weit (m) hebt man sie über ein Hindernis, höchstens bis ihre Oberkante so hoch liegt.
const LIFT := 0.34
const LIFT_TOP := 1.62
## Tempo beim Anziehen und Wiederausstrecken (Anteil je Sekunde), beim Heben und Senken (m/s).
const PULL_RATE := 9.0
const EASE_RATE := 3.0
const LIFT_RATE := 1.7
const ASIDE_RATE := 0.9
## Um so viel darf sie vom Nötigen abweichen, ehe sie nachzieht.
const SLACK := 0.08
## So weit (s, m) schaut man voraus.
const AHEAD := 0.12
const NOTICE := 0.1
## Schritt beim Drehen (Grad), und so weit (m) weicht man dabei je Bild höchstens zurück.
const TURN_STEP := 5.0
const YIELD := 0.09
## So lange (s) dauert es, bis neu Gegriffenes seinen Platz einnimmt.
const GROW := 0.26
## Zwischen diesen Höhen (m) zählt bei trace, was Umrisse hat, und nur Dreiecke mit so viel Fläche (m²).
const BAND := Vector2(0.55, 2.0)
const SPECK := 0.00004
## Andere Leute, als Säule (m).
const PERSON := 0.24
## So lange (s) steckt man höchstens mit der Last fest, und so lange hält sie einen danach nicht auf.
const WEDGED := 0.3
const LETS_GO := 0.6

## 0 = ausgestreckt, 1 = ganz am Körper.
var pull := 0.0
## So viel höher als sonst (m). Negativ beim Setzen, damit man die Palette sieht.
var raise := 0.0
## So weit (m) rechts von der Mitte, ebenfalls beim Setzen.
var aside := 0.0

var _player: Player
var _shape := CollisionShape3D.new()
var _solid := BoxShape3D.new()
var _probe := BoxShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _boxes: Array[AABB] = []
var _far := AABB()
var _grown := 0.0
var _people: Array[Vector2] = []
var _came := Vector3.ZERO
var _wedged := 0.0
var _last_at := Vector3.INF
var _lets_go := 0.0


func _init(player: Player) -> void:
	_player = player
	name = "LoadRoom"
	_shape.shape = _solid
	_shape.disabled = true
	_shape.name = "LoadShape"
	_query.shape = _probe
	_query.collision_mask = Layers.SOLID | Layers.LOAD


func _ready() -> void:
	_player.add_child.call_deferred(_shape)
	_query.exclude = [_player.get_rid()]


## Neue Last: places und meshes wie gezeichnet, von der Traghöhe aus.
func refill(places: Array[Transform3D], meshes: Array[Mesh]) -> void:
	var before := _boxes.size()
	_set_boxes(places, meshes)
	if _boxes.is_empty():
		pull = 0.0
		raise = 0.0
		_grown = 0.0
	elif before == 0:
		_grown = 0.0


## Gibt allem Sichtbaren unter root Umrisse, an denen Kisten in der Hand anstoßen. Vieles hat sonst keine oder nur grobe
## Kollision: Schaltschränke, Leitern, Schutzgitter am Fahrzeug. band: nur, was in Traghöhe liegt.
static func trace(root: Node3D, band := true) -> void:
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null or node.visibility_range_begin > 0.0 or node.layers & Layers.FLOATING or node.get_viewport() != root.get_viewport():
			continue
		var bounds := node.global_transform * node.get_aabb()
		if band and (bounds.end.y < BAND.x or bounds.position.y > BAND.y) or bounds.get_longest_axis_size() < 0.05:
			continue
		var shape := _shape_of(node, band)
		if shape == null:
			continue
		var body := StaticBody3D.new()
		body.name = "LoadTrace"
		body.collision_layer = Layers.LOAD
		body.collision_mask = 0
		var holder := CollisionShape3D.new()
		holder.shape = shape
		body.add_child(holder)
		node.add_child(body)


## Der Umriss eines Netzes, null wenn nichts Festes daran ist. Ohne band hängt er nur am Netz: Gleiche Fahrzeuge teilen ihn.
static func _shape_of(node: MeshInstance3D, band: bool) -> ConcavePolygonShape3D:
	var shared := not band and node.material_override == null and node.name != &"Shafts" and range(node.get_surface_override_material_count()) \
			.all(func(i: int) -> bool: return node.get_surface_override_material(i) == null)
	if shared and node.mesh.has_meta("trace"):
		return node.mesh.get_meta("trace")
	var faces := PackedVector3Array()
	for surface in node.mesh.get_surface_count():
		var look := node.get_active_material(surface)
		# Durchscheinendes ist Licht, Farbe am Boden oder Glas mit eigenem Rahmen.
		if look is BaseMaterial3D and (look as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or node.name == &"Shafts":
			continue
		_take_faces(faces, node, surface, band)
	var shape: ConcavePolygonShape3D = null
	if not faces.is_empty():
		shape = ConcavePolygonShape3D.new()
		shape.set_faces(faces)
	if shared:
		node.mesh.set_meta("trace", shape)
	return shape


static func _take_faces(into: PackedVector3Array, node: MeshInstance3D, surface: int, band: bool) -> void:
	var arrays := node.mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
	var up := node.global_transform.basis.y.y
	for i in range(0, order.size() - 2, 3):
		var a := points[order[i]]
		var b := points[order[i + 1]]
		var c := points[order[i + 2]]
		if (b - a).cross(c - a).length_squared() < SPECK * SPECK * 4.0:
			continue
		if band:
			var low := minf(a.y, minf(b.y, c.y)) * up + node.global_position.y
			var high := maxf(a.y, maxf(b.y, c.y)) * up + node.global_position.y
			if node.global_basis.y.is_equal_approx(Vector3.UP * up) and (high < BAND.x or low > BAND.y):
				continue
		into.append_array([a, b, c])


func is_empty() -> bool:
	return _boxes.is_empty()


func _set_boxes(places: Array[Transform3D], meshes: Array[Mesh]) -> void:
	_boxes.clear()
	for i in places.size():
		_boxes.append(places[i] * meshes[i].get_aabb())
	_far = around(places, meshes)


## Hülle um die Last.
static func around(places: Array[Transform3D], meshes: Array[Mesh]) -> AABB:
	var result := AABB()
	for i in places.size():
		var box := places[i] * meshes[i].get_aabb()
		result = box if i == 0 else result.merge(box)
	return result


## Ist für dieselbe Last in dieser Lage Platz, notfalls ein Stück zurückgewichen? Dann gilt sie ab jetzt so.
func takes(places: Array[Transform3D], meshes: Array[Mesh]) -> bool:
	if _shape.disabled or _boxes.is_empty():
		_set_boxes(places, meshes)
		return true
	var old := _boxes.duplicate()
	var old_far := _far
	_look_around()
	_set_boxes(places, meshes)
	if _grown <= 0.0 or _yields(_tight(_grown, raise), _player._avatar.rotation.y):
		return true
	_boxes = old
	_far = old_far
	return false


## Wohin Teil i bei diesem Zug rückt. Zwei Kisten trägt man hintereinander, am Körper steht die zweite auf der ersten:
## erst hoch, dann heran. Das gilt für jede Drehung.
func shift(i: int, drawn := pull) -> Vector3:
	var result := Vector3(aside, 0, drawn * maxf(-HUG - _far.end.z, 0.0))
	if _boxes.size() != 2:
		return result
	var across := smoothstep(0.5, 1.0, drawn)
	var home := Vector3(-_boxes[0].get_center().x, 0, _far.end.z - _boxes[0].end.z)
	result += home * across
	if i == 1:
		var over := _boxes[0].get_center() - _boxes[1].get_center()
		result += Vector3(over.x * across, (_boxes[0].size.y + 0.004) * smoothstep(0.0, 0.5, drawn), over.z * across)
	return result


## Was die Last bei diesem Zug einnimmt, von der Traghöhe aus.
func bounds(drawn := pull) -> AABB:
	var result := AABB()
	for i in _boxes.size():
		var box := AABB(_boxes[i].position + shift(i, drawn), _boxes[i].size)
		result = box if i == 0 else result.merge(box)
	return result


## Verschiebung des Teils i samt Heben.
func offset(i: int) -> Vector3:
	return shift(i) + Vector3(0, raise, minf(maxf(-raise, 0.0) * 0.35, maxf(-HUG - bounds().end.z, 0.0)))


## Die feste Form: eng am Körper, während des Greifens erst nach vorn wachsend.
func _tight(grown: float, up: float) -> AABB:
	var box := bounds(1.0)
	var depth := box.size.z * grown + HARD
	return AABB(Vector3(box.position.x - HARD, box.position.y + up - 0.01, box.end.z - depth), Vector3(box.size.x + HARD * 2, box.size.y + 0.02, depth))


func _free(box: AABB, yaw: float, at: Vector3) -> bool:
	_probe.size = box.size
	_query.transform = _placed(box, yaw, at)
	if not _player.get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty():
		return false
	return _hit_person(box, yaw, at) == Vector2.INF


func _placed(box: AABB, yaw: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * _player.carry_height()) * Transform3D(Basis.IDENTITY, box.get_center())


## Wohin die Last vor jemandem ausweicht, oder INF.
func _hit_person(box: AABB, yaw: float, at: Vector3) -> Vector2:
	for person in _people:
		var here := (Vector3(person.x, 0, person.y) - Vector3(at.x, 0, at.z)).rotated(Vector3.UP, -yaw)
		var nearest := Vector2(clampf(here.x, box.position.x, box.end.x), clampf(here.z, box.position.z, box.end.z))
		if nearest.distance_to(Vector2(here.x, here.z)) < PERSON:
			return (Vector2(at.x, at.z) - person).normalized()
	return Vector2.INF


func _body_free(at: Vector3) -> bool:
	return not _player.test_move(Transform3D(_player.global_basis, _player.global_position + Vector3.UP * 0.02), at - _player.global_position)


## Hat der Körper ohne die Last dort Platz? Etwas schmaler gerechnet, damit Berühren nicht zählt.
func _alone_free(at: Vector3) -> bool:
	var body := CylinderShape3D.new()
	body.radius = 0.2
	body.height = 1.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = at + Vector3.UP * 0.9
	query.collision_mask = _player.collision_mask
	query.exclude = [_player.get_rid()]
	return _player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Vor dem Laufen: Last wachsen lassen, heben oder senken und die feste Form setzen. down: so tief hielte man sie gern.
func before_move(delta: float, down: float, right := 0.0) -> void:
	_shape.disabled = is_empty() or _player.vehicle != null
	if _shape.disabled:
		aside = 0.0
		return
	_came = _player.global_position
	_look_around()
	var yaw := _player._avatar.rotation.y
	var at := _player.global_position
	# Etwas ist in die Last hineingefahren oder man wurde versetzt: loslassen und neu Platz nehmen.
	while _grown > 0.0 and not _free(_tight(_grown, raise), yaw, at):
		_grown = maxf(_grown - 0.1, 0.0)
	if _grown < 1.0:
		_grow(delta, yaw)
	_heave(delta, -down)
	var before := aside
	aside = move_toward(aside, right, ASIDE_RATE * delta)
	if aside != before and not _free(_tight(_grown, raise), yaw, at):
		aside = before
	_place_shape()
	# Eingeklemmt: Er will gehen, kommt aber nicht vom Fleck, und die Last hat nicht ganz Platz. Kommt der Körper allein
	# weiter, hält sie ihn nicht länger fest, bis er frei steht.
	var wants := Vector3(_player.velocity.x, 0, _player.velocity.z)
	if wants.length() < 0.1 or _grown >= 1.0 or Vector2(at.x - _last_at.x, at.z - _last_at.z).length() > 0.05:
		_wedged = 0.0
		_last_at = at
	_wedged += delta
	_lets_go = maxf(_lets_go - delta, 0.0)
	if _wedged > WEDGED:
		_wedged = 0.0
		if _alone_free(at + wants.normalized() * 0.1):
			_lets_go = LETS_GO
	_shape.disabled = _lets_go > 0.0


func _grow(delta: float, yaw: float) -> void:
	var next := minf(_grown + delta / GROW, 1.0)
	if _yields(_tight(next, raise), yaw):
		_grown = next
		return
	# Nach vorn ist kein Platz und hinter einem auch nicht: dorthin drehen, wo die Last hinpasst.
	for i in range(1, 13):
		for side: float in [-1.0, 1.0]:
			var other := yaw + side * i * PI / 12
			if _free(_tight(1.0, raise), other, _player.global_position):
				_player._avatar.rotation.y = rotate_toward(yaw, other, 6.0 * delta)
				return


## Passt die Form hier, oder wenn man ein Stück ausweicht? Dann steht man danach dort.
func _yields(box: AABB, yaw: float) -> bool:
	var at := _player.global_position
	if _free(box, yaw, at):
		return true
	var way := _push_way(box, yaw, at)
	var back := Basis(Vector3.UP, yaw) * Vector3.BACK
	for far: float in [YIELD / 3, YIELD * 2 / 3, YIELD]:
		for to: Vector3 in [Vector3(way.x, 0, way.y), back]:
			var there: Vector3 = at + to * far
			if to != Vector3.ZERO and _free(box, yaw, there) and _body_free(there):
				_player.global_position = there
				return true
	return false


## Hebt die Last über das, was gleich im Weg wäre, wenn das reicht. Sonst sinkt sie dorthin, wo sie hingehört.
func _heave(delta: float, usual: float) -> void:
	var yaw := _player._avatar.rotation.y
	var speed := Vector3(_player.velocity.x, 0, _player.velocity.z)
	var box := bounds(1.0)
	var most := clampf(LIFT_TOP - _player.carry_height() - box.end.y, 0.0, LIFT)
	var goal := usual
	var ahead := _player.global_position + speed * AHEAD
	var up := usual
	while up <= most + 0.001:
		var wide := _tight(_grown, up)
		wide.position.z -= NOTICE
		wide.size.z += NOTICE
		if _free(wide, yaw, ahead):
			goal = up
			break
		up = usual + 0.06 if up == usual else up + 0.06
	var next := move_toward(raise, goal, LIFT_RATE * delta)
	if next == raise or _free(_tight(_grown, next), yaw, _player.global_position):
		raise = next


## Dreht die Last mit dem Oberkörper zu yaw, so weit Platz ist, und weicht dabei etwas zurück. Gibt zurück, wie weit es ging.
func turn(from: float, yaw: float) -> float:
	if _shape.disabled or _grown <= 0.0:
		return yaw
	var way := angle_difference(from, yaw)
	if absf(way) < 0.0001:
		return from
	var steps := ceili(absf(way) / deg_to_rad(TURN_STEP))
	var reached := from
	for i in steps:
		var next := from + way * (i + 1) / steps
		if not _yields(_tight(_grown, raise), next):
			break
		reached = next
	_player._avatar.rotation.y = reached
	_place_shape()
	return wrapf(reached, -PI, PI)


## Nach dem Laufen: Leuten ausweichen und die Last so weit anziehen, dass sie nirgends eindringt.
func after_move(delta: float) -> void:
	if _shape.disabled:
		return
	var yaw := _player._avatar.rotation.y
	_glide(_tight(_grown, raise), yaw)
	var at := _player.global_position
	var speed := Vector3(_player.velocity.x, 0, _player.velocity.z)
	var needed := _needed(yaw, at)
	var soon := maxf(needed, _needed(yaw, at + speed * AHEAD))
	# Kleine Unterschiede bleiben stehen, sonst wippt sie vor der Wand.
	if soon <= 0.0 or absf(soon - pull) > SLACK:
		pull = move_toward(pull, soon, (PULL_RATE if soon > pull else EASE_RATE) * delta)
	pull = maxf(needed, pull)


## An feinen Umrissen (LOAD), die die Physik der Person nicht kennt, gleitet die Last entlang wie an einer Wand.
func _glide(box: AABB, yaw: float) -> void:
	var at := _player.global_position
	if _free(box, yaw, at):
		return
	var came := Vector3(_came.x, at.y, _came.z)
	if not _free(box, yaw, came):
		_yields(box, yaw)
		return
	var step := at - came
	var way := _push_way(box, yaw, at)
	var aside := step.slide(Vector3(way.x, 0, way.y)) if way != Vector2.ZERO else Vector3.ZERO
	_player.global_position = came + aside if _free(box, yaw, came + aside) else came


## Wohin das, worin die Form hier steckt, sie hinausschiebt. ZERO, wenn unklar.
func _push_way(box: AABB, yaw: float, at: Vector3) -> Vector2:
	var way := _hit_person(box, yaw, at)
	if way != Vector2.INF:
		return way
	_probe.size = box.size
	_query.transform = _placed(box, yaw, at)
	var rest := _player.get_world_3d().direct_space_state.get_rest_info(_query)
	if rest.is_empty():
		return Vector2.ZERO
	var normal: Vector3 = rest.normal
	return Vector2(normal.x, normal.z).normalized() if Vector2(normal.x, normal.z).length() > 0.3 else Vector2.ZERO


## So weit muss die Last hier wenigstens an den Körper.
func _needed(yaw: float, at: Vector3) -> float:
	if _fits(0.0, yaw, at):
		return 0.0
	var low := 0.0
	var high := 1.0
	for i in 6:
		var middle := (low + high) / 2
		if _fits(middle, yaw, at):
			high = middle
		else:
			low = middle
	return high


func _fits(drawn: float, yaw: float, at: Vector3) -> bool:
	var box := bounds(drawn)
	box.position.y += raise
	return _free(box.grow(SKIN), yaw, at)


func _place_shape() -> void:
	var box := _tight(maxf(_grown, 0.02), raise)
	_solid.size = box.size
	_shape.transform = Transform3D(Basis(Vector3.UP, _player._avatar.rotation.y), Vector3.UP * _player.carry_height()) * Transform3D(Basis.IDENTITY, box.get_center())


func _look_around() -> void:
	_people.clear()
	for who: Node3D in get_tree().get_nodes_in_group("avatars"):
		if who != _player._avatar and who.is_visible_in_tree() and who.global_position.distance_to(_player.global_position) < 3.0:
			_people.append(Vector2(who.global_position.x, who.global_position.z))


## Wohin man eine Packung dieser Größe legt: vor sich, so weit wie Platz ist, sonst daneben, nie hinter eine Wand.
func clear_spot(size: Vector3, wish: float) -> Vector3:
	var from := _player.global_position
	var facing := Basis(Vector3.UP, _player.rig.yaw) * Vector3.FORWARD
	var box := AABB(Vector3(-size.x / 2, 0.03, -size.z / 2), Vector3(size.x, size.y, size.z)).grow(-0.01)
	for around: float in [0.0, 0.6, -0.6, 1.2, -1.2, PI]:
		for far: float in [wish, wish * 0.75, wish * 0.5]:
			var at := from + facing.rotated(Vector3.UP, around) * far
			var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.4, at + Vector3.UP * 0.4, Layers.SOLID, [_player.get_rid()])
			_probe.size = box.size
			_query.transform = Transform3D(Basis(Vector3.UP, _player.rig.yaw), at) * Transform3D(Basis.IDENTITY, box.get_center())
			var space := _player.get_world_3d().direct_space_state
			if space.intersect_ray(ray).is_empty() and space.intersect_shape(_query, 1).is_empty():
				return at
	return from
