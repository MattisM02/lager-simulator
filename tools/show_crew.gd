extends SceneTree
## Bilderfolgen vom Personal, je Szene ein Kontaktblatt: Ausweichen, Gehen, Greifen, Tragen, Ablegen.
##   godot --path . --audio-driver Dummy --screen 1 --resolution 960x540 --fixed-fps 60 -s res://tools/show_crew.gd -- <Ordner> [szene=ausweichen]

const FREE := Vector3(0, 0, 7)
const COLUMNS := 4

var _game: Game
var _camera := Camera3D.new()
var _folder := ""
var _shots: Array[Image] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = {}
	(_game.get_node("Player") as Player).capture_mouse = false
	root.add_child(_game)
	(_game.get_node("Hud") as CanvasLayer).hide()
	root.add_child(_camera)
	_camera.fov = 60.0
	_game.progress.owned[&"personal"] = 4
	await _frames(240)
	_game._order_timer = INF
	_game.orders.clear()
	var wanted := ""
	for arg in args:
		if arg.begins_with("szene="):
			wanted = arg.get_slice("=", 1)
	for scene: String in ["ausweichen", "angefahren", "begegnen", "packen"]:
		if wanted == "" or wanted == scene:
			await call("_" + scene)
	quit()


## Der Spieler sitzt auf der Ameise quer im Weg.
func _ausweichen() -> void:
	var member := _put_member(0, FREE + Vector3(-4.5, 0, 0))
	var jack := _vehicle("Ameise")
	_place(jack, FREE + Vector3(0, 0, 0.3), 0.0)
	_game.player.enter(jack)
	await _frames(30)
	member.rest(FREE + Vector3(4.5, 0, 0))
	await _film("ausweichen", FREE + Vector3(0.5, 3.2, -5.5), FREE + Vector3(0, 0.6, 0), 16, 28)
	_get_off()


## Der Stapler fährt geradewegs auf ihn zu.
func _angefahren() -> void:
	var member := _put_member(0, FREE)
	var lift := _vehicle("Gabelstapler")
	_place(lift, FREE + Vector3(0, 0, 5.5), 0.0)
	_game.player.enter(lift)
	await _frames(20)
	Input.action_press(&"move_forward")
	await _film("angefahren", FREE + Vector3(-5.0, 2.6, -2.5), FREE + Vector3(0, 0.8, 1.2), 12, 12)
	Input.action_release(&"move_forward")
	_get_off()
	_place(lift, FREE + Vector3(8, 0, 4), 0.0)


func _begegnen() -> void:
	var one := _put_member(0, FREE + Vector3(-4, 0, 0))
	var two := _put_member(1, FREE + Vector3(4, 0, 0))
	await _frames(20)
	one.rest(two.position)
	two.rest(one.position)
	await _film("begegnen", FREE + Vector3(0, 2.4, -5.0), FREE + Vector3(0, 0.8, 0), 12, 26)


## Ein Gang am Regal, aus der Nähe verfolgt.
func _packen() -> void:
	_game._new_order(false)
	await _frames(5)
	var member := _game.crew.members()[0]
	_shots.clear()
	for i in 48:
		await _frames(30)
		var side := Vector3(1.9, 1.75, -1.6).rotated(Vector3.UP, member.rotation.y)
		_camera.look_at_from_position(member.global_position + side, member.global_position + Vector3.UP * 0.95 + side * -0.2)
		await _shoot()
	_save("packen")


func _put_member(index: int, at: Vector3) -> CrewMember:
	var member := _game.crew.members()[index]
	member.position = at
	member.rest(at)
	return member


func _vehicle(title: String) -> Vehicle:
	return get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return v.title == title)[0]


func _place(vehicle: Vehicle, at: Vector3, yaw: float) -> void:
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	vehicle.speed = 0.0
	vehicle.reset_physics_interpolation()


func _get_off() -> void:
	_game.player.vehicle.speed = 0.0
	_game.player.leave()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


## count Bilder im Abstand von every Bildern, die Kamera steht.
func _film(name: String, from: Vector3, to: Vector3, count: int, every: int) -> void:
	_shots.clear()
	_camera.look_at_from_position(from, to)
	for i in count:
		await _shoot()
		await _frames(every)
	_save(name)


func _shoot() -> void:
	_camera.make_current()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.resize(480, 270, Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGB8)
	_shots.append(image)


func _save(name: String) -> void:
	var rows := ceili(_shots.size() / float(COLUMNS))
	var sheet := Image.create(480 * COLUMNS, 270 * rows, false, Image.FORMAT_RGB8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 480, 270), Vector2i(i % COLUMNS * 480, i / COLUMNS * 270))
	sheet.save_jpg(_folder.path_join(name + ".jpg"), 0.88)
	print("Blatt ", _folder.path_join(name + ".jpg"))
