class_name Tidy
extends Node3D
## Aufräumen: Kaputtes kommt in den Sack an der Hüfte statt in die Hände und landet mit einem Griff im Behälter. Zeichen
## über dem, was herumliegt, sagen auf einen Blick, was heil und gebraucht und was kaputt ist, und nichts bleibt
## unerreichbar hinter Regalen liegen.
##
## Gilt für alles in der Gruppe „lying“ (siehe LooseCrate). Freiwillig ist dort broken (kaputt). Behälter sind Node3D in der Gruppe „bins“.

signal emptied(count: int)

const BROKEN := Color(0.95, 0.62, 0.48, 0.85)
const WANTED := Color(0.35, 1.0, 0.5)
## Größe des vollen Sacks und wo er hängt, im Raum der Figur.
const SACK := Vector3(0.3, 0.42, 0.24)
const HIP := Vector3(-0.36, 0.62, 0.12)

## Was an Kaputtem im Sack ist.
var scraps: Array[StringName] = []
var _player: Player
var _signs: Array[GlyphSprite] = []
var _sack := MeshInstance3D.new()
var _wait := 0.0
var _turn := 0
## Ding -> [Ort, bis wann]: Dort war es erreichbar, solange muss niemand nachsehen.
var _fine := {}
var _clock := 0.0


func _init(player: Player) -> void:
	name = "Tidy"
	_player = player
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 7
	ball.material = Geo.material(Color(0.1, 0.2, 0.42), 0.45)
	_sack.mesh = ball
	_sack.position = HIP
	_sack.hide()
	add_child(_sack)


static func is_broken(thing: Object) -> bool:
	return thing != null and thing.get(&"broken") == true


func is_full() -> bool:
	return scraps.size() >= Assist.SACK


## Nimmt ein Teil vom Boden: Es fliegt sichtbar in den Sack, gezählt ist es sofort.
func toss_in(thing: Node3D) -> void:
	var from: Transform3D = thing.frame()
	var shape: MeshInstance3D = thing.find_children("*", "MeshInstance3D", true, false).pop_front()
	var copy: MeshInstance3D = null
	if shape:
		copy = MeshInstance3D.new()
		copy.mesh = shape.mesh
		copy.material_override = shape.material_override
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		from = shape.global_transform
	fill(scraps + [thing.take()])
	if copy == null:
		return
	copy.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_player.get_parent().add_child(copy)
	copy.global_transform = from
	var tween := copy.create_tween()
	tween.tween_method(func(way: float) -> void:
		copy.global_position = from.origin.lerp(_sack.global_position, way) + Vector3.UP * sin(way * PI) * 0.25
		copy.global_basis = from.basis.scaled(Vector3.ONE * lerpf(1.0, 0.25, way)), 0.0, 1.0, Assist.TOSS)
	tween.tween_callback(copy.queue_free)


## Der Behälter, in den man von hier aus trifft, wenn man etwas zum Wegwerfen hat.
func bin_in_reach() -> Node3D:
	if scraps.is_empty() or _player.vehicle:
		return null
	var bin := nearest_bin()
	if bin == null:
		return null
	var way := bin.global_position - _player.global_position
	way.y = 0.0
	var facing := Basis(Vector3.UP, _player.rig.yaw) * Vector3.FORWARD
	var most := Assist.BIN_REACH if Assist.aims() else Player.NEAR
	return bin if way.length() < most and (way.length() < 1.0 or way.normalized().dot(facing) > 0.6) else null


func nearest_bin() -> Node3D:
	var best: Node3D = null
	for bin: Node3D in get_tree().get_nodes_in_group("bins"):
		if best == null or _far(bin) < _far(best):
			best = bin
	return best


## Alles auf einmal hinein.
func empty_into(bin: Node3D) -> void:
	var from := _sack.global_transform
	var count := scraps.size()
	var clinks := scraps.any(func(good: StringName) -> bool: return PackNoises.material(good) in [&"glas", &"kasten"])
	fill([])
	Pad.rumble(0.5, 0.12)
	Noises.play(_player.get_parent(), &"bin_glass" if clinks else &"bin_throw", bin.global_position)
	var thrown := MeshInstance3D.new()
	thrown.mesh = _sack.mesh
	thrown.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_player.get_parent().add_child(thrown)
	thrown.global_transform = from
	var goal := bin.global_position + Vector3.UP * 0.9
	var tween := thrown.create_tween()
	tween.tween_method(func(way: float) -> void:
		thrown.global_position = from.origin.lerp(goal, way) + Vector3.UP * sin(way * PI) * 0.7, 0.0, 1.0, 0.38)
	tween.tween_callback(thrown.queue_free)
	emptied.emit(count)


## Liegt in der Nähe noch etwas Kaputtes, das in den Sack passt?
func more_scrap_near() -> bool:
	return not is_full() and get_tree().get_nodes_in_group("lying").any(func(thing: Node3D) -> bool:
			return is_broken(thing) and _far(thing) < Assist.SIGN_RANGE)


func _far(node: Node3D) -> float:
	return node.global_position.distance_to(_player.global_position)


func fill(goods: Array) -> void:
	scraps.assign(goods)
	_show_sack()


func _show_sack() -> void:
	_sack.visible = not scraps.is_empty()
	_sack.scale = SACK * lerpf(0.55, 1.0, minf(float(scraps.size()) / Assist.SACK, 1.0))


func _physics_process(delta: float) -> void:
	if NetSession.is_guest():
		return
	_clock += delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = Assist.STUCK_LOOK
	var lying := get_tree().get_nodes_in_group("lying")
	if lying.is_empty():
		_fine.clear()
		return
	# Je Runde ein Ding: Das kostet auch bei einem Haufen nichts.
	_turn = (_turn + 1) % lying.size()
	_bring_out(lying[_turn])


func _process(_delta: float) -> void:
	var shown := 0
	# Je Ware einmal gefragt, nicht je Kiste.
	var tones := {}
	if Assist.aims() and not _player.in_menu and not _player.rig.is_plan():
		var near := get_tree().get_nodes_in_group("lying").filter(func(thing: Node3D) -> bool: return _far(thing) < Assist.SIGN_RANGE)
		# Eine einzelne Kiste sieht man auch so.
		if near.size() > 1 or near.any(is_broken):
			near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _far(a) < _far(b))
			for thing: Node3D in near:
				var broken := is_broken(thing)
				if shown == Assist.SIGNS or shown > 0 and _far(thing) > Assist.SIGN_NEAR:
					break
				if not broken:
					if not tones.has(thing.good):
						tones[thing.good] = _player.good_hint.call(thing.good).tone
					if tones[thing.good] <= 0:
						continue
				_sign(shown, thing.grip_point(), broken)
				shown += 1
	for i in range(shown, _signs.size()):
		_signs[i].hide()


func _sign(index: int, at: Vector3, broken: bool) -> void:
	if index == _signs.size():
		var fresh := GlyphSprite.new(0.1)
		fresh.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		fresh.no_depth_test = true
		fresh.layers = Layers.FLOATING
		fresh.top_level = true
		fresh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(fresh)
		_signs.append(fresh)
	var it := _signs[index]
	it.id = &"tonne" if broken else &"hand"
	it.modulate = BROKEN if broken else WANTED
	it.global_position = at + Vector3.UP * 0.3
	it.show()


## Was niemand erreicht, rutscht ein Stück heraus bis dahin, wo man es greifen kann.
func _bring_out(thing: Node3D) -> void:
	if thing is RigidBody3D and (thing.freeze or thing.linear_velocity.length() > 0.1):
		return
	var at: Vector3 = thing.grip_point()
	var known: Array = _fine.get(thing.get_instance_id(), [Vector3.INF, 0.0])
	if at.distance_to(known[0]) < 0.1 and _clock < known[1]:
		return
	# Was einem vor den Füßen liegt, rutscht nicht weg.
	var near := get_tree().get_nodes_in_group("player").any(func(who: Player) -> bool:
			return who.global_position.distance_to(Vector3(at.x, who.global_position.y, at.z)) < 0.9)
	if near or can_be_reached(at):
		_fine[thing.get_instance_id()] = [at, _clock + Assist.STUCK_AGAIN]
		return
	var lift := at - thing.global_position
	for ring in range(1, 13):
		for i in 16:
			var there := Vector3(at.x, 0.2, at.z) + Vector3(ring * 0.25, 0, 0).rotated(Vector3.UP, i * TAU / 16.0)
			if _is_free(there, Goods.CRATE_SIZE * 1.1) and not _wall_between(at, there) and can_be_reached(there):
				var tween := thing.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
				if thing is RigidBody3D:
					thing.freeze = true
				tween.tween_property(thing, "global_position", Vector3(there.x, maxf(there.y - lift.y, 0.0), there.z), 0.45).set_trans(Tween.TRANS_SINE)
				if thing is RigidBody3D:
					tween.tween_callback(func() -> void: thing.freeze = false)
				return


func _wall_between(from: Vector3, to: Vector3) -> bool:
	var high := Vector3(0, 0.2, 0)
	var query := PhysicsRayQueryParameters3D.create(from * Vector3(1, 0, 1) + high, to * Vector3(1, 0, 1) + high, Layers.WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Kann jemand irgendwo ringsum stehen, es von dort sehen und dort auch hinkommen?
func can_be_reached(at: Vector3) -> bool:
	for far: float in [0.45, 0.8, 1.2]:
		for i in 12:
			var stand := Vector3(at.x, 0, at.z) + Vector3(far, 0, 0).rotated(Vector3.UP, i * TAU / 12.0)
			if not _can_stand(stand):
				continue
			var query := PhysicsRayQueryParameters3D.create(stand + Vector3.UP * Player.EYE_HEIGHT, at, Layers.SOLID, [_player.get_rid()])
			if get_world_3d().direct_space_state.intersect_ray(query).is_empty() and _leads_away(stand):
				return true
	return false


func _can_stand(at: Vector3) -> bool:
	return _is_free(at + Vector3.UP * 0.85, Vector3(0.55, 1.4, 0.55))


## Eine Lücke mitten zwischen Regalen zählt nicht: Von stand aus muss man ein paar Meter weit gehen können.
func _leads_away(stand: Vector3) -> bool:
	const STEP := 0.4
	const AWAY := 2.4
	var seen := {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	while not open.is_empty():
		# Das Neueste zuerst: Im Freien ist man nach sechs Schritten draußen.
		var cell: Vector2i = open.pop_back()
		if Vector2(cell).length() * STEP >= AWAY:
			return true
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := cell + way
			if not seen.has(next):
				seen[next] = true
				if _can_stand(stand + Vector3(next.x, 0, next.y) * STEP):
					open.append(next)
	return false


func _is_free(middle: Vector3, size: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	query.shape = box
	query.transform.origin = middle
	query.collision_mask = Layers.SOLID
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
