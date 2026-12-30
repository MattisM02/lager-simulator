extends SceneTree
## Die ganze Mittagspause: hinsetzen, essen, aufstehen.
##   Bildfolge, braucht ein Fenster:  godot --fixed-fps 60 --path . -s res://tools/lunch_show.gd -- <Ordner> [leute=7]
##   Skriptzeit des Personals:        godot --headless --fixed-fps 60 --path . -s res://tools/lunch_show.gd -- zeit [leute=16]

const EYE := Vector3(35.4, 1.75, 51.0)
const AT := Vector3(32.7, 0.85, 49.1)
## Aus der Nähe über die Schulter, beim Essen von der Seite
const NEAR := [Vector3(34.3, 1.6, 50.75), Vector3(33.0, 0.85, 49.3)]
const SIDE := [Vector3(34.75, 1.2, 49.45), Vector3(33.0, 0.92, 49.25)]
## Sekunden zwischen zwei Bildern und Länge der Abschnitte
const STEP := 0.5
const PARTS := {"a_hinsetzen": 3.0, "b_essen": 2.5, "c_aufstehen": 2.5}

var _game: Game


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var people := 7
	for arg in args:
		if arg.begins_with("leute="):
			people = int(arg.get_slice("=", 1))
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = {}
	(_game.get_node("Player") as Player).capture_mouse = false
	root.add_child(_game)
	for i in 5:
		await process_frame
	_game.day.arrive()
	_game.progress.owned[&"personal"] = people
	_game.orders.clear()
	_game._order_timer = INF
	_game.day.running = true
	_game.day.phase = Day.Phase.WORK
	for i in 3000:
		_game.day.minutes = Balance.DAY_LUNCH.x - 1.0
		await process_frame
		if i > 60 and [_game.crew._rooms, _game.crew._grid, _game.crew._lanes].all(func(grid: WalkGrid) -> bool: return grid.is_usable()):
			break
	print("Leute: %d" % _game.crew.members().size())
	if args[0] == "zeit":
		await _measure()
	else:
		await _film(args[0])
	quit()


func _measure() -> void:
	var staff := _game.crew.members()
	_game.day.minutes = Balance.DAY_LUNCH.x - 15.0
	# Wie nach der Besprechung: Jeder hat sein Gerät schon vor der Pause.
	_game.crew.dismiss()
	await _spend("Arbeitsbeginn", 60)
	await _spend("vor der Pause", 600)
	_game.day.minutes = Balance.DAY_LUNCH.x + 1.0
	await _spend("Weg in die Kantine", 600)
	for member in staff:
		member.arrive_now()
	await _spend("hinsetzen", 240)
	print("sitzen: %d" % staff.filter(func(member: CrewMember) -> bool: return member.is_seated()).size())
	await _spend("essen", 900)
	_game.day.minutes = Balance.DAY_LUNCH.y + 1.0
	await _spend("aufstehen", 240)
	await _spend("Rückweg", 600)


func _spend(title: String, frames: int) -> void:
	var all: Array[int] = []
	for i in frames:
		await process_frame
		all.append(_game.crew.spent)
	all.sort()
	print("%-20s Mitte %.2f ms, 95 %% unter %.2f ms, höchstens %.2f ms" % [title, all[frames / 2] / 1000.0, all[int(frames * 0.95)] / 1000.0, all[-1] / 1000.0])


func _film(folder: String) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 62.0
	camera.look_at_from_position(EYE, AT)
	camera.make_current()
	(_game.get_node("Hud") as Hud).hide()
	_game.day.minutes = Balance.DAY_LUNCH.x + 1.0
	for i in 10:
		await process_frame
	# Der lange Weg durch die Halle ist hier nicht das Thema.
	var staff := _game.crew.members()
	for i in staff.size():
		staff[i].position = Entrance.CREW_WAY[1] + Vector3(0.75 * (i / 2), 0, 0.7 * (i % 2) - 0.3)
		staff[i].gait.stop()
		staff[i].wants = staff[i].destination()
	# Die vier am ersten Tisch stehen schon neben ihren Stühlen.
	for i in 4:
		staff[i].arrive_now()
	for part: String in PARTS:
		var view: Array = SIDE if part == "b_essen" else NEAR
		camera.look_at_from_position(view[0], view[1])
		if part == "c_aufstehen":
			_game.day.minutes = Balance.DAY_LUNCH.y + 1.0
		for shot in int(PARTS[part] / STEP):
			for i in int(STEP * 60):
				await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			image.save_jpg(folder.path_join("%s_%02d.jpg" % [part, shot]), 0.85)
