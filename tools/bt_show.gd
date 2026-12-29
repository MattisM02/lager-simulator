extends SceneTree
## Der große BT (BtModel) von allen Seiten, mit sitzendem Fahrer, neben Ameise und Person.
## godot --path . --audio-driver Dummy -s res://tools/bt_show.gd -- <Ordner> [mittel]   mittel = mittlere statt leichte Abnutzung

## Freie Fläche in der Halle, der BT steht längs zur x-Achse.
const AT := Vector3(-1, 0, 4.8)

var _game: Game
var _folder := ""
var _stage := Node3D.new()


## Trägt nur das Modell und die Griffe für die Figur.
class Stand:
	extends Vehicle
	func _build() -> void:
		title = "BT"
		var parts := BtModel.build(body, fork)
		fork.position.y = 0.08
		seat = Vector3(BtModel.HIP.x, BtModel.HIP.y - 0.58, BtModel.HIP.z)
		hip = Vector3(0, 0.58, 0) + seat
		for i in 2:
			hands.append(_grip(body, BtModel.HANDS[i]))
			feet.append(_grip(body, BtModel.FEET[i]))
			for node: Node3D in [hands[i], feet[i]]:
				node.rotation.y = BtModel.SEAT_TURN
		(parts.lens as StandardMaterial3D).emission_energy_multiplier = 2.0
		shades = [Rect2(-0.8, -1.85, 1.6, 2.3), Rect2(-0.4, 0.1, 0.34, 3.8), Rect2(0.06, 0.1, 0.34, 3.8)]


func _init() -> void:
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
	await create_timer(2.0).timeout
	for thing: Node3D in get_nodes_in_group("vehicles"):
		thing.hide()
	(_game.get_node("Player") as Player).hide()
	_stage.position = AT
	_stage.rotation.y = PI / 2
	_game.add_child(_stage)
	var bt := Stand.new()
	bt.worn = 1 if "mittel" in args else 0
	_stage.add_child(bt)
	bt.set_physics_process(false)
	bt.set_process(false)
	var screen := VehicleScreen.create(BtModel.SCREEN_SIZE)
	screen.transform = BtModel.SCREEN
	bt.body.add_child(screen)
	screen.show_page({"head": "LADUNG", "big": "2/3", "bar": 0.66, "parts": 3, "rows": []})
	var driver := Avatar.new()
	driver.outfit = Crew.outfit(1)
	driver.position = bt.seat
	driver.rotation.y = BtModel.SEAT_TURN
	bt.body.add_child(driver)
	driver.update(bt, 0.0, false, 0.0, false)
	var person := Avatar.new()
	person.outfit = Crew.outfit(3)
	person.position = Vector3(1.15, 0, -1.0)
	person.rotation.y = 0.0
	_stage.add_child(person)
	person.update(null, 0.0, false, 0.0, false)
	var jack := PalletJack.new()
	jack.position = Vector3(2.0, 0, -0.1)
	_stage.add_child(jack)
	jack.set_physics_process(false)
	await create_timer(2.0).timeout
	await _photo("vergleich", Vector3(3.1, 1.9, -6.2), Vector3(0.9, 1.3, -0.3), 46)
	person.hide()
	jack.hide()
	await _photo("vorlage", Vector3(3.9, 1.9, -4.6), Vector3(0, 1.25, 0.35), 50)
	await _photo("stirn", Vector3(0, 1.6, -5.0), Vector3(0, 1.4, 0), 46)
	await _photo("seite_fahrer", Vector3(4.6, 1.6, 0.9), Vector3(0, 1.3, 0.9), 62)
	await _photo("seite_ruecken", Vector3(-4.6, 1.6, 0.9), Vector3(0, 1.3, 0.9), 62)
	await _photo("gabel", Vector3(-2.3, 2.4, 4.6), Vector3(0, 1.1, 0.3), 54)
	await _photo("oben", Vector3(1.5, 3.7, -2.2), Vector3(0, 1.9, -0.5), 48)
	await _photo("gesicht", BtModel.EYE + Vector3(1.95, -0.1, -0.2), BtModel.EYE + Vector3(-0.05, -0.45, 0.05), 46)
	driver.hide()
	await _photo("sitz", BtModel.SEAT + Vector3(1.2, 1.0, -0.65), BtModel.SEAT + Vector3(0.08, 0.1, 0.1), 60)
	await _photo("blick_gabel", BtModel.EYE, Vector3(0, 0.5, 3.2), 75)
	await _photo("blick_vorn", BtModel.EYE, Vector3(0, 0.6, -4.5), 75)
	await _photo("haube", Vector3(1.0, 2.7, 0.75), Vector3(0, 1.95, -0.2), 50)
	await _photo("nische", Vector3(0.9, 1.5, -3.5), Vector3(0, 1.1, -1.4), 48)
	print("Dreiecke BT: %d, Zeichenteile: %d" % _size(bt.body, bt.fork))
	print("Dreiecke Ameise: %d, Zeichenteile: %d" % _size(jack.body, jack.fork))
	quit()


func _size(body: Node3D, fork: Node3D) -> Array:
	var faces := 0
	var surfaces := 0
	for node: Node3D in [body, fork]:
		for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			if part.mesh is ArrayMesh and part.visibility_range_begin == 0.0 and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and not part.find_parent("Avatar*"):
				surfaces += part.mesh.get_surface_count()
				for i in part.mesh.get_surface_count():
					faces += (part.mesh as ArrayMesh).surface_get_array_index_len(i) / 3
	return [faces, surfaces]


func _photo(title: String, eye: Vector3, target: Vector3, angle: float) -> void:
	var camera := Camera3D.new()
	camera.fov = angle
	_stage.add_child(camera)
	camera.position = eye
	camera.look_at(_stage.to_global(target))
	camera.make_current()
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(_folder.path_join(title + ".png"))
	camera.queue_free()
