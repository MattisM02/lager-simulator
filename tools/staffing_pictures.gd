extends SceneTree
## Fotografiert jemanden vom Personal, der wartet: Grund über dem Kopf, unten die Zeile zum Umstellen.
##   godot --path . --audio-driver Dummy -s res://tools/staffing_pictures.gd -- <Ordner>

var _game: Game


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	create_timer(120.0).timeout.connect(quit.bind(1))
	var folder: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var player := _game.get_node("Player") as Player
	player.capture_mouse = false
	root.add_child(_game)
	await create_timer(1.0).timeout
	_game._order_timer = INF
	_game.progress.level = 20
	_game.progress.owned[&"personal"] = 1
	_game.day.phase = Day.Phase.WORK
	# Ein freier Stapler steht bereit, also gibt es etwas zu wählen. Der Auftrag braucht Ware, die nirgends am Greifplatz liegt.
	_game.staff.gear[&"stapler"] = 1
	var order := Order.new()
	order.lines = {Goods.all().keys()[0]: 9999}
	_game.orders.assign([order])
	await create_timer(3.0).timeout
	var member := _game.crew.members()[0]
	player.global_position = member.global_position + Vector3(0, 0, 2.6)
	player.rig.yaw = 0.0
	player.rig.pitch = -0.08
	await create_timer(1.5).timeout
	print(_game.staff.people())
	print(_game.staff.offer(0), " | ", player.prompt())
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("personal.png"))
	quit()
