extends SceneTree
## Teile beim Fahren und aus den eigenen Augen, an jedem Fahrzeug:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 640x480 -s res://tools/ride_show.gd -- <Ordner> [Teil …]

const SHOT := Vector2i(480, 360)
const SIDES: Array[Vector3] = [Vector3(1.6, 0.6, -2.6), Vector3(2.9, 0.5, 0.3), Vector3(1.6, 0.9, 2.6), Vector3(-2.6, 0.5, 1.0)]


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	game.may_save = false
	(game.get_node("Player") as Player).capture_mouse = false
	root.add_child(game)
	await create_timer(2.0).timeout
	(game.get_node("Hud") as CanvasLayer).hide()
	var player := game.player
	game.add_vehicle(LongJack.new(), Vector3(16, 0, 4), 0.0)
	game.add_vehicle(Forklift.new(), Vector3(12, 0, 4), 0.0)
	var worn := {}
	for id in args.slice(1):
		worn[Wearables.LIST[StringName(id)].slot] = StringName(id)
	player.wear({"worn": worn, "look": {}})
	var camera := Camera3D.new()
	camera.fov = 45.0
	root.add_child(camera)
	var rows: Array[Array] = []
	var kinds := []
	for vehicle: Vehicle in [null] + get_nodes_in_group("vehicles"):
		if vehicle and vehicle.title in kinds:
			continue
		if vehicle:
			kinds.append(vehicle.title)
			player.enter(vehicle)
		var row: Array[Image] = []
		player.rig.zoom = CameraRig.THIRD
		player.rig.zoom_target = CameraRig.THIRD
		await create_timer(1.2).timeout
		var turn := vehicle.global_basis.orthonormalized() if vehicle else Basis(Vector3.UP, player._avatar.global_rotation.y)
		var middle := player._avatar.global_position + Vector3(0, 1.15, 0)
		for side in SIDES:
			camera.look_at_from_position(middle + turn * side, middle)
			camera.make_current()
			row.append(await _shoot())
		player.rig.zoom = 0.0
		player.rig.zoom_target = 0.0
		player.rig.camera.make_current()
		for tilt: float in [-0.15, -1.1]:
			player.rig.pitch = tilt
			await create_timer(0.4).timeout
			row.append(await _shoot())
		rows.append(row)
		print("FAHRT ", vehicle.title if vehicle else "zu Fuß")
		if vehicle:
			player.leave()
			await create_timer(0.8).timeout
	var sheet := Image.create(SHOT.x * 6, SHOT.y * rows.size(), false, Image.FORMAT_RGB8)
	for y in rows.size():
		for x in rows[y].size():
			sheet.blit_rect(rows[y][x], Rect2i(Vector2i.ZERO, SHOT), Vector2i(x, y) * SHOT)
	sheet.save_jpg(args[0].path_join("fahren.jpg"), 0.88)
	quit()


func _shoot() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.resize(SHOT.x, SHOT.y, Image.INTERPOLATE_BILINEAR)
	return shot
