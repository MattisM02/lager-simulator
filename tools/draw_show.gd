extends SceneTree
## Film vom Öffnen der Fundkiste, aus den Augen des Spielers und mit Ton:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 --fixed-fps 30 --write-movie <Datei>.avi -s res://tools/draw_show.gd -- <Teil> [Ordner für Bilder]

var _folder := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var id := StringName(args[0])
	_folder = args[1] if args.size() > 1 else ""
	seed(hash(id))
	# Die Aufnahme ist langsam, das Spiel soll dabei nicht die Grafik wechseln.
	Settings._values[&"grafik"] = 2
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	game.may_save = false
	(game.get_node("Player") as Player).capture_mouse = false
	root.add_child(game)
	await create_timer(1.0).timeout
	var hud: Hud = game.get_node("Hud")
	var machine: LuckyMachine
	for thing in get_nodes_in_group(Usable.GROUP):
		if thing is LuckyMachine:
			machine = thing
	var player := game.player
	player.global_position = machine.to_global(Vector3(0, 0, 1.75))
	player.rig.yaw = machine.global_rotation.y
	player.rig.pitch = -0.1
	await create_timer(1.5).timeout
	# Zwei Münzen, damit am Ende „Noch mal“ steht.
	game.wardrobe.earn(2)
	machine.use(player)
	await create_timer(1.2).timeout
	# Der Zug wird so lange vorgespult, bis er das gewünschte Teil trifft; die Karten im Band bleiben gewürfelt.
	while true:
		var from := game.rng.state
		var trial := Wardrobe.new()
		trial.coins = 1
		var got := trial.pull(game.rng)
		if got == id:
			game.rng.state = from
			break
	hud._draw.proceed()
	await _wait(Balance.DRAW_CRATE_TIME * 0.5, "1_muenze")
	await _wait(Balance.DRAW_CRATE_TIME * 0.42, "2_kiste")
	await _wait(1.4, "3_schnell")
	await _wait(Balance.DRAW_TIME - 1.6, "4_langsam")
	await _wait(1.6, "5_gewonnen")
	await _wait(2.4, "6_fertig")
	quit()


func _wait(time: float, title: String) -> void:
	await create_timer(time).timeout
	if _folder:
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(_folder)
		root.get_texture().get_image().save_jpg(_folder.path_join(title + ".jpg"), 0.9)
