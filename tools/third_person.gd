extends SceneTree
## Bilder von außen: alle Spielerfarben nebeneinander, dann Tragen, Gehen, Wischen und jedes Fahrzeug von zwei Seiten.
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1920x1080 -s res://tools/third_person.gd -- <Ordner>

const SPOT := Vector3(0.5, 0, 4.0)
const SIDES := {"vorn": Vector3(1.7, 1.75, -2.5), "hinten": Vector3(-2.0, 1.9, 2.5)}

var _game: Game
var _camera := Camera3D.new()
var _folder := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = {}
	(_game.get_node("Player") as Player).capture_mouse = false
	root.add_child(_game)
	_game.add_vehicle(LongJack.new(), Vector3(2.4, 0, 6.4), 0.6)
	(_game.get_node("Hud") as CanvasLayer).hide()
	root.add_child(_camera)
	_camera.fov = 50.0
	await create_timer(4.0).timeout
	_game.player.hide()
	var row: Array[Avatar] = []
	for i in PlayerLook.LOOKS.size():
		var avatar := Avatar.new()
		avatar.position = Vector3(-3.2 + i * 0.92, 0, 7.0)
		avatar.rotation.y = PI if i % 2 else 0.0
		_game.add_child(avatar)
		avatar.equip(0, 0, 1)
		avatar.mark_player(i)
		row.append(avatar)
	for i in 20:
		for avatar in row:
			avatar.update(null, 0.0, false, 0.0, false)
		await process_frame
	await _shoot("farben", Vector3(0, 1.7, 2.6), Vector3(0, 1.0, 7.0), 65.0)
	for avatar in row:
		avatar.queue_free()
	var player := _game.player
	player.show()
	player.rig.zoom_target = 1.0
	player.global_position = SPOT
	player._avatar.mark_player(1)
	player.carry([&"gurken", &"gurken"] as Array[StringName])
	await create_timer(1.2).timeout
	await _around("tragen", player)
	Input.action_press("move_forward")
	await create_timer(0.7).timeout
	await _around("tragen_gehen", player)
	Input.action_release("move_forward")
	player.carry([] as Array[StringName])
	for vehicle: Vehicle in get_nodes_in_group("vehicles"):
		var name: String = vehicle.get_script().get_global_name()
		vehicle.global_position = SPOT + Vector3(0, vehicle.global_position.y, 0)
		player.enter(vehicle)
		player._avatar.mark_player(1)
		if vehicle is Scrubber:
			(vehicle as Scrubber).set_working(true)
		await create_timer(1.2).timeout
		await _around(name, vehicle)
		Input.action_press("move_right")
		Input.action_press("move_forward")
		await create_timer(0.8).timeout
		await _around(name + "_kurve", vehicle)
		Input.action_release("move_right")
		Input.action_release("move_forward")
		player.leave()
		vehicle.global_position.x += 8.0
		await create_timer(0.3).timeout
	quit()


func _around(name: String, who: Node3D) -> void:
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	for side: String in SIDES:
		var off := (SIDES[side] as Vector3).rotated(Vector3.UP, who.global_rotation.y)
		await _shoot(name + "_" + side, who.global_position + off, who.global_position + Vector3(0, 1.0, 0), 50.0)
	_game.process_mode = Node.PROCESS_MODE_INHERIT


func _shoot(name: String, from: Vector3, to: Vector3, fov: float) -> void:
	_camera.make_current()
	_camera.fov = fov
	_camera.look_at_from_position(from, to)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(name + ".png"))
	_game.player.rig.camera.make_current()
