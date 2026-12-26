extends SceneTree
## Macht Screenshots der Hauptszene und misst die Bildrate (braucht ein Fenster):
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/screenshot.gd -- <Ordner> <Ansicht>...
## Eine Ansicht ist name:x,y,z:neigung,drehung (Meter, Grad). Ohne Ansicht wird die
## Kamera der Szene benutzt und das Bild heißt start.png.

const WARMUP_FRAMES := 60
const MEASURED_FRAMES := 120


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Zielordner fehlt.")
		quit(1)
		return
	var main_scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	var main := main_scene.instantiate()
	for player: Player in main.find_children("*", "Player"):
		player.capture_mouse = false
	root.add_child(main)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	if args.size() == 1:
		await _capture(args[0].path_join("start.png"))
	else:
		var camera := Camera3D.new()
		camera.fov = 75.0
		root.add_child(camera)
		camera.make_current()
		for view in args.slice(1):
			var parts := view.split(":")
			var position := parts[1].split_floats(",")
			var angles := parts[2].split_floats(",")
			camera.position = Vector3(position[0], position[1], position[2])
			camera.rotation_degrees = Vector3(angles[0], angles[1], 0.0)
			await _capture(args[0].path_join(parts[0] + ".png"))
	quit()


func _capture(path: String) -> void:
	for i in WARMUP_FRAMES:
		await process_frame
	var start := Time.get_ticks_usec()
	for i in MEASURED_FRAMES:
		await process_frame
	var fps := MEASURED_FRAMES * 1e6 / (Time.get_ticks_usec() - start)
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(path)
	print("%s  %s  %.0f FPS ohne VSync" % [path, error_string(error), fps])
