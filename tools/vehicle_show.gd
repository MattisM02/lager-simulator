extends SceneTree
## Bestandsaufnahme der Geräte im Spiellicht: aus der Ich-Sicht beim Fahren, aus 1, 3 und 10 m, dazu bewegliche Teile und Maße.
## godot --path . --audio-driver Dummy -s res://tools/vehicle_show.gd -- <Ordner> [handjack palletjack twinjack bt forklift scrubber bicycle]

const AT := Vector3(-1, 0, 4.8)
## Nahaufnahmen: [Name, Kamera, Blickpunkt, Gabel oben 0 bis 1, Einschlag]
const CLOSE := {
	"handjack": [["kopf", Vector3(-0.95, 0.75, -0.95), Vector3(0, 0.4, -0.35), 0.0, 0.7], ["griff", Vector3(-0.3, 1.75, 0.1), Vector3(0, 1.45, -0.6), 0.0, 0.0],
			["rollen", Vector3(1.0, 0.35, 1.7), Vector3(0.15, 0.08, 1.0), 1.0, 0.0]],
	"palletjack": [["lenkrad", Vector3(0.45, 1.65, -0.1), Vector3(0, 1.1, -0.7), 0.0, 0.7], ["rad", Vector3(-1.05, 0.45, -0.3), Vector3(-0.2, 0.15, -0.65), 0.0, 0.7],
			["rollen", Vector3(1.0, 0.35, 1.7), Vector3(0.15, 0.08, 1.0), 1.0, 0.0]],
	"twinjack": [["lenkrad", Vector3(0.45, 1.7, -0.1), Vector3(0, 1.1, -0.7), 0.0, 0.7], ["schere", Vector3(1.9, 0.75, 1.6), Vector3(0, 0.4, 1.4), 1.0, 0.0],
			["rollen", Vector3(1.0, 0.35, 3.0), Vector3(0.15, 0.08, 2.3), 0.5, 0.0]],
	"bt": [["bedienung", Vector3(0.75, 3.0, 0.1), Vector3(0, 2.0, -0.75), 0.0, 0.7], ["einstieg", Vector3(-0.8, 1.5, -3.0), Vector3(0, 0.9, -1.4), 0.0, 0.7],
			["gabel", Vector3(1.3, 0.7, 1.7), Vector3(0, 0.15, 0.7), 1.0, 0.0]],
	"forklift": [["mast", Vector3(-1.2, 1.5, -2.0), Vector3(0, 1.1, -0.7), 0.35, 0.0], ["ketten", Vector3(0.35, 1.75, -0.05), Vector3(0, 1.3, -0.7), 0.35, 0.0],
			["fussraum", Vector3(-0.8, 1.45, 0.35), Vector3(0, 0.6, -0.25), 0.0, 0.7], ["hinterrad", Vector3(1.4, 0.5, 1.5), Vector3(0.4, 0.3, 0.75), 0.0, 0.8]],
	"scrubber": [["lenkrad", Vector3(0.5, 1.75, 0.35), Vector3(0, 1.0, -0.4), 0.0, 0.7], ["buersten", Vector3(-1.4, 0.5, -0.9), Vector3(0, 0.2, 0.0), 0.0, 0.7],
			["lippe", Vector3(0.9, 0.6, 2.1), Vector3(0, 0.15, 1.1), 0.0, 0.0]],
	"bicycle": [["lenker", Vector3(0.9, 1.5, -0.9), Vector3(0, 0.85, -0.35), 0.0, 0.7]],
}

var _folder := ""
var _game: Game
var _camera := Camera3D.new()
var _kinds := {
	"handjack": HandJack, "palletjack": PalletJack, "twinjack": TwinJack, "bt": LongJack, "forklift": Forklift, "scrubber": Scrubber, "bicycle": Bicycle,
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = {}
	var player := _game.get_node("Player") as Player
	player.capture_mouse = false
	root.add_child(_game)
	(_game.get_node("Hud") as CanvasLayer).hide()
	await create_timer(2.0).timeout
	for thing: Node3D in get_nodes_in_group("vehicles"):
		thing.queue_free()
	_game.add_child(_camera)
	_camera.fov = 50
	for kind: String in _kinds:
		if args.size() > 1 and not kind in args:
			continue
		var vehicle: Vehicle = _game.add_vehicle(_kinds[kind].new(), AT, 0.0)
		# Von außen, ohne Fahrer
		player.hide()
		vehicle.set_physics_process(false)
		_camera.current = true
		await _wait(4)
		var box := _bounds(vehicle)
		print("%s: Rumpf mit Gabel %.2f breit, %.2f hoch, %.2f lang, %d Dreiecke, %d Oberflächen" % [kind, box.size.x, box.size.y, box.size.z, _count(vehicle).x, _count(vehicle).y])
		var middle := Vector3(0, minf(box.size.y * 0.5, 1.0), minf(box.get_center().z, 0.2))
		for far: float in [1.0, 3.0, 10.0]:
			var way := Vector3(-0.62, 0.3, -0.72).normalized()
			var edge := maxf(box.size.x, 1.0) * 0.6
			await _photo("%s_%02dm" % [kind, int(far)], AT + middle + way * (far + edge), AT + middle)
		await _photo(kind + "_hinten", AT + middle + Vector3(0.7, 0.4, 0.75) * 3.4, AT + middle)
		for close: Array in CLOSE[kind]:
			vehicle.steer = close[4]
			vehicle.fork_height = close[3] * vehicle.fork_max
			for i in 40:
				vehicle._animate(0.05)
			if vehicle.fork:
				vehicle.fork.position.y = vehicle.fork_height
			await _photo("%s_%s" % [kind, close[0]], AT + close[1], AT + close[2])
		vehicle.steer = 0.0
		vehicle.fork_height = 0.0
		# Mit eigenen Augen: geradeaus in Fahrt, dann eingelenkt mit Blick auf die Hände
		vehicle.set_physics_process(true)
		player.show()
		player.enter(vehicle)
		player.rig.zoom = 0.0
		player.rig.zoom_target = 0.0
		player.rig.yaw = 0.0
		player.rig.pitch = -0.2
		player.rig.camera.current = true
		await create_timer(0.8).timeout
		Input.action_press("move_forward")
		await create_timer(0.8).timeout
		await _shoot(kind + "_ich")
		player.rig.pitch = -0.8
		Input.action_press("move_right")
		await create_timer(0.5).timeout
		await _shoot(kind + "_haende")
		Input.action_release("move_right")
		Input.action_release("move_forward")
		vehicle.speed = 0.0
		player.leave()
		await _wait(6)
		vehicle.queue_free()
		await _wait(2)
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _photo(title: String, from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	await _wait(10)
	await _shoot(title)


func _shoot(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_folder.path_join(title + ".jpg"), 0.92)


func _parts(vehicle: Vehicle) -> Array:
	return vehicle.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool:
		return part.mesh is ArrayMesh and part.is_visible_in_tree())


func _bounds(vehicle: Vehicle) -> AABB:
	var box := AABB(Vector3.ZERO, Vector3.ZERO)
	for part: MeshInstance3D in _parts(vehicle):
		box = box.merge(vehicle.global_transform.affine_inverse() * part.global_transform * part.get_aabb())
	return box


## [Dreiecke, Oberflächen]
func _count(vehicle: Vehicle) -> Vector2i:
	var result := Vector2i.ZERO
	for part: MeshInstance3D in _parts(vehicle):
		for i in part.mesh.get_surface_count():
			result += Vector2i((part.mesh as ArrayMesh).surface_get_array_index_len(i) / 3, 1)
	return result
