class_name Planner
extends Node3D
## Planung von oben: Regale und Fahrzeuge platzieren, Regale abreißen.

const GRID := 0.5
const ITEMS := {
	&"regal": {"name": "Palettenregal", "price": Rack.PRICE, "size": Vector3(2.86, 5.4, 1.2)},
	&"bt": {"name": "BT", "price": 1500, "size": Vector3(0.9, 1.6, 2.6)},
	&"stapler": {"name": "Gabelstapler", "price": 4000, "size": Vector3(1.2, 2.0, 3.2)},
}

## Name aus ITEMS, &"abriss" oder leer.
var tool := &""

var _yaw := 0.0
var _ghost: MeshInstance3D
var _good := StandardMaterial3D.new()
var _bad := StandardMaterial3D.new()

@onready var _game: Game = get_parent()


func _ready() -> void:
	_ghost = MeshInstance3D.new()
	_ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	add_child(_ghost)
	for material: StandardMaterial3D in [_good, _bad]:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_good.albedo_color = Color(0.2, 0.9, 0.4, 0.45)
	_bad.albedo_color = Color(0.95, 0.2, 0.15, 0.45)


func is_active() -> bool:
	return _game.player.rig.is_plan()


func select(item: StringName) -> void:
	tool = &"" if tool == item else item
	if ITEMS.has(tool):
		if tool == &"regal":
			_ghost.mesh = Rack.model()
		else:
			var box := BoxMesh.new()
			box.size = ITEMS[tool].size
			_ghost.mesh = box


func _process(delta: float) -> void:
	if not is_active():
		tool = &""
		_ghost.visible = false
		return
	var rig := _game.player.rig
	rig.pan(Input.get_vector("move_left", "move_right", "move_forward", "move_back"), delta, _game.hall.floor_rect())
	rig.plan_yaw += Input.get_axis("rotate_right", "interact") * 1.8 * delta
	_ghost.visible = ITEMS.has(tool)
	if _ghost.visible:
		var at := snapped_position(mouse_on_floor())
		var lift := 0.0 if tool == &"regal" else (ITEMS[tool].size as Vector3).y / 2.0
		_ghost.global_transform = Transform3D(Basis(Vector3.UP, _yaw), at + Vector3.UP * lift)
		_ghost.material_override = _good if can_place(tool, at, _yaw) else _bad


func _unhandled_input(event: InputEvent) -> void:
	if not is_active() or tool == &"":
		return
	if event.is_action_pressed("fork_up"):
		_yaw = wrapf(_yaw + PI / 2, -PI, PI)
	elif event is InputEventMouseButton and event.is_pressed():
		if event.button_index == MOUSE_BUTTON_LEFT:
			if tool == &"abriss":
				demolish(mouse_on_floor())
			else:
				place(tool, snapped_position(mouse_on_floor()), _yaw)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			tool = &""


func mouse_on_floor() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var mouse := get_viewport().get_mouse_position()
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	return hit if hit != null else Vector3(1000, 0, 0)


## Rastet ein; Regale docken bündig an ein Nachbarregal an.
func snapped_position(at: Vector3) -> Vector3:
	if tool == &"regal":
		for rack: Rack in get_tree().get_nodes_in_group("racks"):
			if absf(angle_difference(rack.global_rotation.y, _yaw)) > 0.01:
				continue
			for side: float in [-1.0, 1.0]:
				var spot := rack.to_global(Vector3(side * (Rack.LENGTH + 0.08), 0, 0))
				if spot.distance_to(at) < 0.8:
					return spot
	return Vector3(snappedf(at.x, GRID), 0, snappedf(at.z, GRID))


func can_place(item: StringName, at: Vector3, yaw: float) -> bool:
	var size: Vector3 = ITEMS[item].size
	var sideways := absf(sin(yaw)) > 0.5
	var flat := Vector2(size.z, size.x) if sideways else Vector2(size.x, size.z)
	var footprint := Rect2(Vector2(at.x, at.z) - flat / 2, flat)
	if not _game.hall.floor_rect().encloses(footprint):
		return false
	if item == &"regal":
		var stack := Rect2(Hall.EMPTY_STACK.x - 0.9, Hall.EMPTY_STACK.z - 1.0, 1.8, 2.0)
		var blocked: Array[Rect2] = [Hall.INBOUND_AREA, stack, Rect2(-2.5, Hall.NORTH, 5.0, 100.0)]
		for lane in Hall.OUTBOUND_GATES.size():
			blocked.append(Hall.outbound_lane(lane))
		if blocked.any(func(area: Rect2) -> bool: return area.intersects(footprint)):
			return false
	var shape := BoxShape3D.new()
	shape.size = size - Vector3(0.0, 0.2, 0.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * (size.y / 2 + 0.1))
	query.collision_mask = Layers.SOLID | Layers.PLAYER
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func place(item: StringName, at: Vector3, yaw: float) -> bool:
	if not can_place(item, at, yaw):
		_game.message.emit("Hier ist kein Platz.")
		return false
	if not _game.pay(ITEMS[item].price):
		return false
	match item:
		&"regal":
			_game.add_rack(at, yaw)
		&"bt":
			_game.add_vehicle(PalletJack.new(), at, yaw)
		&"stapler":
			_game.add_vehicle(Forklift.new(), at, yaw)
	return true


func demolish(at: Vector3) -> bool:
	for rack: Rack in get_tree().get_nodes_in_group("racks"):
		var local := rack.to_local(at)
		if absf(local.x) > Rack.LENGTH / 2 or absf(local.z) > 0.7:
			continue
		if not rack.is_empty():
			_game.message.emit("Erst das Regal leer räumen.")
			return false
		rack.queue_free()
		_game.money += Rack.PRICE / 2
		_game.message.emit("Regal verkauft: +%d €" % (Rack.PRICE / 2))
		return true
	return false
