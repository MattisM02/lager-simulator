extends SceneTree
## Bilder aus den eigenen Augen auf jedem Fahrzeug, geradeaus und eingelenkt: Sitzen die Hände am Griff?
## godot --path . --audio-driver Dummy -s res://tools/first_person.gd -- <Ordner> [Bicycle Scrubber …]

var _game: Game


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = {}
	(_game.get_node("Player") as Player).capture_mouse = false
	root.add_child(_game)
	(_game.get_node("Hud") as CanvasLayer).hide()
	_game.add_vehicle(LongJack.new(), Vector3(2.4, 0, 6.4), 0.6)
	await create_timer(3.0).timeout
	for vehicle: Vehicle in get_nodes_in_group("vehicles"):
		var name: String = vehicle.get_script().get_global_name()
		if OS.get_cmdline_user_args().size() > 1 and name not in OS.get_cmdline_user_args():
			continue
		_game.player.enter(vehicle)
		_game.player.rig.zoom_target = 0.0
		for steer: float in [0.0, 1.0]:
			_game.player.rig.yaw = 0.0
			_game.player.rig.pitch = -0.75
			if steer != 0.0:
				Input.action_press("move_right")
			await create_timer(1.6).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("%s_%d.png" % [name, steer]))
			Input.action_release("move_right")
		_game.player.leave()
		await create_timer(0.4).timeout
	quit()
