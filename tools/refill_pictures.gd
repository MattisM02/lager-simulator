extends SceneTree
## Fotografiert ein Regal mit Greifplatz unten und Reserve oben: voll, leer mit Reserve (gelb), leer ohne Nachschub (rot).
##   godot --path . --audio-driver Dummy -s res://tools/refill_pictures.gd -- <Ordner>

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
	await create_timer(1.5).timeout
	_game._order_timer = INF
	var goods := Goods.all().keys().filter(func(good: StringName) -> bool: return Goods.store(good) == &"regal")
	var rack := _game.add_rack(Vector3(-6, 0, 4), 0.0)
	_game._store(rack, 0, goods[0], Goods.per_pallet(goods[0]) / 2)
	_game._store(rack, 3, goods[0], Goods.per_pallet(goods[0]))
	_game._store(rack, 6, goods[0], Goods.per_pallet(goods[0]))
	_game._store(rack, 4, goods[1], Goods.per_pallet(goods[1]))
	rack.wares[1] = goods[1]
	rack.wares[2] = goods[2]
	player.global_position = rack.global_position + Vector3(0.6, 0, 6.2)
	player.rig.yaw = 0.08
	player.rig.pitch = 0.2
	await create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("regal.png"))
	quit()
