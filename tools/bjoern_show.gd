extends SceneTree
## Björn in der Halle: Gesicht von vorn und schräg, ganze Figur von vorn, schräg und von hinten.
##   godot --path . --audio-driver Dummy --screen 1 --resolution 640x960 -s res://tools/bjoern_show.gd -- <Bild.jpg>

## Kamera vom Kopf oder der Körpermitte aus: Ort (Figur schaut nach +z), Ziel, Bildwinkel
const VIEWS := [[Vector3(0.0, 1.68, 1.5), Vector3(0, 1.62, 0), 17.0], [Vector3(-1.0, 1.7, 1.1), Vector3(0, 1.62, 0), 17.0],
		[Vector3(-0.35, 1.45, 1.75), Vector3(0, 1.25, 0), 30.0], [Vector3(0.0, 1.4, 3.6), Vector3(0, 0.92, 0), 33.0], [Vector3(-2.3, 1.4, 2.8), Vector3(0, 0.92, 0), 33.0], [Vector3(1.6, 1.5, -3.2), Vector3(0, 0.92, 0), 33.0]]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Settings._values[&"grafik"] = 2
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	game.may_save = false
	(game.get_node("Player") as Player).capture_mouse = false
	root.add_child(game)
	await create_timer(1.0).timeout
	(game.get_node("Hud") as Hud).hide()
	game.player.hide()
	var figure := Avatar.new()
	figure.outfit = Bjoern.LOOK
	figure.scale = Vector3.ONE * Bjoern.SIZE
	root.add_child(figure)
	figure.global_position = Vector3(14.5, 0, 28.0)
	# Platz seines Stands, Front nach Norden
	var camera := Camera3D.new()
	camera.near = 0.05
	root.add_child(camera)
	camera.make_current()
	var sheet := Image.create(400 * VIEWS.size(), 600, false, Image.FORMAT_RGB8)
	for n in VIEWS.size():
		camera.fov = VIEWS[n][2]
		# Die Figur schaut nach -z.
		var turned := func(at: Vector3) -> Vector3: return figure.global_position + figure.global_basis.orthonormalized() * Vector3(-at.x, at.y, -at.z)
		camera.look_at_from_position(turned.call(VIEWS[n][0]), turned.call(VIEWS[n][1]))
		for i in 40 if n == 0 else 12:
			# Er sieht den Betrachter an, solange der vor ihm steht.
			figure._rig.face._target = WorkerFace.Target.WATCHER
			figure._rig.face._aim_wait = 1.0
			figure._rig.face._blink_in = 1.0
			figure.update(null, 0.0, false, 0.0, false)
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(400, 600)
		sheet.blit_rect(shot, Rect2i(0, 0, 400, 600), Vector2i(n * 400, 0))
	sheet.save_jpg(OS.get_cmdline_user_args()[0], 0.94)
	quit()
