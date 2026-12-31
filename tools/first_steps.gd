extends SceneTree
## Fotografiert, was ein neuer Spieler bei seinem ersten Auftrag sieht, dazu Laden, Planung und Pause:
##   godot --path . --audio-driver Dummy --screen 1 -s res://tools/first_steps.gd -- <Ordner>

var _game: Game
var _player: Player
var _folder := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# Bricht ein Schritt ab, soll das Fenster trotzdem zugehen.
	create_timer(60.0).timeout.connect(quit.bind(1))
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	seed(1)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	var hud: Hud = _game.get_node("Hud")
	var jack: Vehicle = get_nodes_in_group("vehicles")[0]
	await _wait(1.0)
	# Immer derselbe Auftrag, damit sich Bilder vergleichen lassen.
	var order: Order = _game.orders[0]
	order.lines = {&"zitronen": 3, &"aepfel": 1}
	await _wait(1.0)
	await _shot("1_start")

	_stand(jack.global_position + Vector3(-1.6, 0, 0.6), jack.global_position)
	await _wait(1.0)
	await _shot("2_am_bt")

	_player.enter(jack)
	_put(jack, Hall.EMPTY_STACK + Vector3(0, 0, 6), PI)
	await _wait(1.0)
	await _shot("3_leere_palette")

	jack.grab(Pallet.create())
	var source := _game.sources_of(&"zitronen")[0] as Pallet
	_put(jack, source.global_position + Vector3(0.6, 0, 4.0), 0.0)
	_player.rig.yaw = 0.0
	await _wait(1.0)
	await _shot("4_vor_der_ware")

	_player.leave()
	_stand(source.global_position + Vector3(0, 0, 1.5), source.global_position)
	await _wait(1.0)
	await _shot("5_kiste_nehmen")
	_player.carry([&"zitronen", &"zitronen"])
	_stand(jack.load_pallet.global_position + Vector3(1.4, 0, 0), jack.load_pallet.global_position)
	await _wait(1.0)
	await _shot("6_kiste_abstellen")
	_player.carry([])

	jack.load_pallet.add_crate(&"aepfel")
	for i in 3:
		jack.load_pallet.add_crate(&"zitronen")
	_player.enter(jack)
	_put(jack, Vector3(0, 0, 0), 0.0)
	await _wait(1.0)
	await _shot("7_zum_tor")
	var lane := Hall.outbound_lane(order.lane).get_center()
	_put(jack, Vector3(lane.x, 0, lane.y - jack.load_z), 0.0)
	await _wait(1.0)
	await _shot("8_am_tor")

	_player.rig.toggle_plan()
	await _wait(2.5)
	await _shot("9_planung")
	hud.toggle_shop()
	await _wait(1.0)
	await _shot("10_laden")
	hud.toggle_shop()
	_player.rig.toggle_plan()
	await _wait(2.5)
	hud._pause.open()
	await _wait(0.5)
	await _shot("11_pause")
	quit()


func _stand(at: Vector3, towards: Vector3) -> void:
	_player.global_position = Vector3(at.x, 0, at.z)
	var way := towards - at
	_player.rig.yaw = atan2(-way.x, -way.z)
	_player.rig.pitch = -0.45


func _put(vehicle: Vehicle, at: Vector3, yaw: float) -> void:
	vehicle.speed = 0.0
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0, at.z))
	vehicle.reset_physics_interpolation()
	_player.rig.yaw = 0.0
	_player.rig.pitch = -0.2


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(_folder.path_join(file + ".png"))
	print("%s %s" % [file, error_string(error)])
