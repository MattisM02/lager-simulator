extends SceneTree
## Alle Geräte mit ihren Ausbau-Teilen, siehe Tuning: Stufe 1 bis 3 von vorn und hinten, Stufe 3 mit eingeschlagenem Kopf und Gabel oben.
## godot --path . --audio-driver Dummy -s res://tools/tuning_show.gd -- <Ordner> [Gerät ...]   Gerät z. B. handjack, bicycle

const AT := Vector3(-1, 0, 4.8)
var _kinds := {
	"handjack": HandJack, "palletjack": PalletJack, "twinjack": TwinJack, "bt": LongJack, "forklift": Forklift, "bicycle": Bicycle, "scrubber": Scrubber,
}

var _folder := ""
var _camera := Camera3D.new()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	(game.get_node("Player") as Player).capture_mouse = false
	root.add_child(game)
	(game.get_node("Hud") as CanvasLayer).hide()
	await create_timer(2.0).timeout
	for thing: Node3D in get_nodes_in_group("vehicles"):
		thing.hide()
	(game.get_node("Player") as Player).hide()
	game.add_child(_camera)
	_camera.fov = 40
	_camera.current = true
	for kind: String in _kinds:
		if args.size() > 1 and not kind in args:
			continue
		var vehicle: Vehicle = _kinds[kind].new()
		vehicle.position = AT
		game.add_child(vehicle)
		vehicle.set_physics_process(false)
		vehicle.set_process(false)
		var far := 3.3 if kind in ["handjack", "palletjack", "bicycle"] else 5.0
		for step in range(1, 4):
			Tuning.fit(vehicle, step, step)
			await _photo("%s_%d_a" % [kind, step], Vector3(-0.62, 0.42, -0.66) * far)
			await _photo("%s_%d_b" % [kind, step], Vector3(0.6, 0.42, 0.68) * far)
		vehicle.steer = 0.9
		vehicle.fork_height = vehicle.fork_max
		for i in 60:
			vehicle._animate(0.05)
		if vehicle.fork:
			vehicle.fork.position.y = vehicle.fork_height
		await _photo("%s_4_a" % kind, Vector3(-0.62, 0.42, -0.66) * far)
		await _photo("%s_4_b" % kind, Vector3(0.6, 0.42, 0.68) * far)
		vehicle.queue_free()
	quit()


func _photo(title: String, from: Vector3) -> void:
	_camera.look_at_from_position(AT + from + Vector3(0, 0.45, 0), AT + Vector3(0, 0.55, 0))
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_folder.path_join(title + ".jpg"), 0.9)
