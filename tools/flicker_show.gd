extends SceneTree
## Bilder gegen Flackern: an jeder Tür eine kleine Fahrt vorbei, je Schritt ein Bild, dazu die Lattenbank im Flur.
## Aufruf: Godot --path . --screen 1 -s res://tools/flicker_show.gd -- <Ordner> [Anfang des Namens …]

const STEPS := 6
const STEP := 0.05


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	var player := game.get_node("Player") as Player
	player.capture_mouse = false
	root.add_child(game)
	(game.get_node("Hud") as CanvasLayer).hide()
	player.hide()
	await create_timer(3.0).timeout
	player.rig.process_mode = Node.PROCESS_MODE_DISABLED
	var camera := Camera3D.new()
	camera.fov = 70.0
	root.add_child(camera)
	camera.make_current()
	var home := game.find_child("Entrance", true, false) as Entrance
	# Name: Standort, Blickziel, Schritt je Bild
	var views := {
		"bank": [Vector3(Entrance.HALLWAY + 0.3, 1.65, Entrance.NORTH + 2.0), Vector3(Entrance.HALLWAY, 0.45, Entrance.NORTH + 0.3), Vector3.ZERO],
		"bank_seite": [Vector3(Entrance.HALLWAY + 1.7, 0.8, Entrance.NORTH + 0.9), Vector3(Entrance.HALLWAY + 0.4, 0.4, Entrance.NORTH + 0.3), Vector3.ZERO],
	}
	for i in home.doors().size():
		var door := home.doors()[i]
		var way := door.global_basis
		for side: float in [-1.0, 1.0]:
			var spot := door.global_position + way * Vector3(-0.45, 1.65, side * 2.1)
			views["tuer%d_%s" % [i, "a" if side < 0.0 else "b"]] = [spot, door.global_position + way * Vector3(0, 1.15, 0), way.x * STEP]
	for title: String in views:
		if args.size() > 1 and not Array(args.slice(1)).any(func(start: String) -> bool: return title.begins_with(start)):
			continue
		var view: Array = views[title]
		camera.look_at_from_position(view[0], view[1])
		await create_timer(0.5).timeout
		for i in STEPS if view[2] != Vector3.ZERO else 1:
			camera.position = view[0] + view[2] * i
			for wait in 3:
				await process_frame
			root.get_texture().get_image().save_png(args[0].path_join("%s_%d.png" % [title, i]))
	print("fertig")
	quit()
