extends SceneTree
## Fotografiert den Einlagerer bei der Arbeit:
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/stower_pictures.gd -- <Ordner>

var _game: Game
var _folder := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	create_timer(150.0).timeout.connect(quit.bind(1))
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var player := _game.get_node("Player") as Player
	player.capture_mouse = false
	root.add_child(_game)
	await create_timer(1.5).timeout
	_game._order_timer = INF
	# Nur Obst oben im Regal ist noch frei: Dann sieht man ihn heben.
	for store: Store in get_nodes_in_group("stores"):
		for i in store.slots.size():
			if store.slots[i] == null and store.slot_transform(i).origin.y < 1.0:
				var filler := Pallet.create(&"gurken", 12)
				_game.add_child(filler)
				filler.global_transform = store.slot_transform(i)
				store.put(filler, i)
	for i in 4:
		_game._spawn_inbound(Goods.listed().filter(func(good: StringName) -> bool: return Goods.store(good) == &"regal")[0] if i % 2 else &"aepfel", 6 + i)
	_game.add_store(&"boden", Vector3(-8, 0, 2), 0.0)
	_game.progress.owned[&"fahrer_stapler"] = 1
	var seen := {}
	while seen.size() < 5:
		await process_frame
		var he := _game.stower
		if he.truck == null:
			continue
		var step: int = he._steps[0][0] if he._steps else -1
		var name := ""
		if step == Stower.Step.SLIDE and he.cargo().is_empty() and he._pallet and he._pallet.rack == null:
			name = "a_aufnehmen"
		elif step == Stower.Step.DRIVE and he.cargo():
			name = "b_unterwegs"
		elif step == Stower.Step.LIFT and he.cargo() and he.truck.fork_height > 0.6:
			name = "c_heben"
		elif step == Stower.Step.SLIDE and he.cargo() and he._slot:
			name = "d_einfahren"
		elif step == -1 and seen.size() >= 3 and he.truck.position.distance_to(Stower.HOMES[0]) < 0.1:
			name = "e_wartet"
		if name == "" or seen.has(name):
			continue
		seen[name] = true
		if name == "b_unterwegs" or name == "a_aufnehmen":
			await create_timer(0.7).timeout
		var middle := he.truck.position
		var away := he.truck.global_basis * Vector3(2.6, 0, 1.9)
		player.global_position = middle + away
		player.rig.yaw = atan2(away.x, away.z)
		player.rig.pitch = -0.08
		await create_timer(0.25).timeout
		await _shot(name)
		player.global_position = Vector3(0, 0, 9)
	quit()


func _shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(title + ".png"))
