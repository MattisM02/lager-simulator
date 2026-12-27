extends SceneTree
## Fotografiert jeden Standort für Umzug und Startbild (braucht ein Fenster):
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 -s res://tools/postcards.gd -- assets/sites


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# Bricht ein Schritt ab, soll das Fenster trotzdem zugehen.
	create_timer(50.0).timeout.connect(quit.bind(1))
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	for site in Site.LIST.size():
		var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		game._saved = {"progress": {"site": site}}
		Site.current = site
		(game.get_node("Player") as Player).capture_mouse = false
		root.add_child(game)
		(game.get_node("Hud") as CanvasLayer).hide()
		var eye := Camera3D.new()
		game.add_child(eye)
		eye.fov = 50
		await create_timer(3.5).timeout
		eye.make_current()
		eye.look_at_from_position(Vector3(-24, 3.4, -47), Vector3(-1, 3.4, -20))
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%d.jpg" % [folder, site], 0.88)
		game.queue_free()
		await process_frame
		await process_frame
	quit()
