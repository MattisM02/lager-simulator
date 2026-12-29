extends SceneTree
## Bruch im laufenden Spiel: Kisten werfen, einen Stapel umwerfen, Schäden und Pfützen fotografieren.
## godot --path . --audio-driver Dummy -s res://tools/breakage_show.gd -- <Ordner>

const GOODS: Array[StringName] = [&"rotwein", &"mehl", &"milch", &"gurkenglas", &"apfelsaft", &"bierkasten"]
const AT := Vector3(-4, 0, 7)

var _game: Game
var _folder := ""


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = {}
	(_game.get_node("Player") as Player).capture_mouse = false
	root.add_child(_game)
	(_game.get_node("Hud") as CanvasLayer).hide()
	await create_timer(3.0).timeout
	# Einzelne Würfe über die echte Regel: Game.land entscheidet nach Schwung.
	_game.rng.seed = 3
	for i in GOODS.size():
		var spot := AT + Vector3(-1.9 + i * 0.75, 0.05, -0.2)
		_game.land(LooseCrate.drop(_game, GOODS[i], Transform3D(Basis.IDENTITY, spot)), Vector3(1.5, -9, -1))
	await create_timer(1.5).timeout
	await _photo("wurf", AT + Vector3(0, 1.7, 2.6), AT)
	await _photo("wurf_nah", AT + Vector3(-1.4, 1.0, 1.0), AT + Vector3(-1.4, 0, -0.2))
	_report()
	# Ein ganzer Stapel kippt.
	var order := Order.random(Balance.FRUIT_FIRST + 1, _game.rng, &"", _game._packs_there(_game.stock()))
	order.lines = {&"rotwein": 20, &"mehl": 24, &"milch": 24}
	_game.orders.assign([order])
	var jack: PalletJack = get_nodes_in_group("vehicles").filter(func(vehicle: Vehicle) -> bool: return vehicle is PalletJack)[0]
	jack.global_transform = Transform3D(Basis.IDENTITY, AT + Vector3(5, 0, 0))
	jack.reset_physics_interpolation()
	jack.grab(Pallet.create())
	var pallet := jack.load_pallet
	for i in 6:
		var good := GOODS[i % 3]
		var piece := Stack.Piece.new(good, Stack.grip(good))
		piece.turned = Stack.shape(good).turned
		piece.at = Vector3(-0.2 + 0.4 * (i % 2), 0, -0.4 + 0.4 * (i / 2))
		pallet.put_piece(piece)
	await create_timer(0.5).timeout
	var there := pallet.global_position
	await _photo("stapel_vorher", there + Vector3(0.4, 1.7, 3.0), there)
	pallet.collapse(null)
	for wait: float in [0.25, 1.5, 6.0]:
		await create_timer(wait).timeout
		await _photo("stapel_%.2f" % wait, there + Vector3(0.4, 1.7, 3.0), there)
	_report()
	quit()


func _report() -> void:
	for heap: Node in get_nodes_in_group("lying"):
		if heap is Fallen:
			print("%s ×%d, beschädigt %d, zerbrochen %s" % [heap.good, heap.count, heap.hurt, heap.broken])
	print("Pfützen: %.1f Liter auf %.1f m²" % [Spills.total(), Spills.area()])


func _photo(title: String, eye: Vector3, target: Vector3) -> void:
	var camera := Camera3D.new()
	camera.fov = 62
	camera.position = eye
	_game.add_child(camera)
	camera.look_at(target)
	camera.make_current()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(title + ".png"))
	print("%s: %d Zeichenaufrufe" % [title, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	camera.queue_free()
