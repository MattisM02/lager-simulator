extends SceneTree
## Probeszene für Ladekabel, Ladegerät und Ladeklappe, ohne Halle.
## Film:   godot --path . --audio-driver Dummy --resolution 1280x720 --fixed-fps 60 --write-movie <Datei.avi> -s res://tools/cable_show.gd
## Kosten: godot --path . --audio-driver Dummy --headless -s res://tools/cable_show.gd -- kosten [Anzahl]

const PARKED := Vector3(0.05, 0, 2.05)

var _stage := Node3D.new()
var _camera := Camera3D.new()
var _charger := Charger.new()
var _jack := PalletJack.new()
var _worker := Avatar.new()
## Zielpunkt der Hand; hält sie den Stecker, folgt er ihm.
var _hand := Node3D.new()
var _free_grip: HandGrip
var _plug_grip: HandGrip
var _left := Node3D.new()
var _grips := false
var _reaches := false
var _throttle := 0.0
var _pace := 0.0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(_stage)
	_build_room()
	var args := OS.get_cmdline_user_args()
	if "kosten" in args:
		await _measure(args[-1].to_int() if args[-1].is_valid_int() else 10)
		quit()
		return
	_stage.add_child(_charger)
	_jack.position = PARKED + Vector3(0, 0, 1.6)
	_jack.worn = 0
	_stage.add_child(_jack)
	_jack.set_physics_process(false)
	_worker.outfit = Crew.outfit(1)
	_worker.position = Vector3(2.2, 0, 0.62)
	_worker.rotation.y = PI / 2
	_stage.add_child(_worker)
	_stage.add_child(_hand)
	_stage.add_child(_left)
	_free_grip = HandGrip.create(_hand, Vector3.ZERO, Vector3.FORWARD, Vector3.UP, 0.02)
	_plug_grip = HandGrip.create(_charger.cable.plug, Vector3(0, 0, 0.085), Vector3.FORWARD, Vector3.UP, 0.02)
	physics_frame.connect(_tick)
	process_frame.connect(_pose)
	await _show()
	quit()


func _tick() -> void:
	_jack.drive(_throttle, 0.0, false, 1.0 / 60.0)


func _pose() -> void:
	_worker.update(null, _pace, false, 0.0, false)
	if _reaches:
		_left.global_position = _worker.to_global(Vector3(-0.24, 0.95, -0.12))
		_worker._rig.hands = [_left, _plug_grip if _grips else _free_grip] as Array[Node3D]


func _show() -> void:
	_look(Vector3(2.7, 1.55, 2.0), Vector3(0.1, 0.65, 0.8), 52)
	await _wait(0.7)
	_throttle = 0.6
	while _jack.position.z > PARKED.z + 0.32:
		await physics_frame
	_throttle = 0.0
	while _jack.speed != 0.0:
		await physics_frame
	await _walk(Vector3(0.72, 0, 0.72))
	# Haube auf
	_hand.global_transform = Transform3D(Basis.IDENTITY, _jack.port.lid.to_global(Vector3(0.25, -0.4, -0.12)))
	_reaches = true
	await _wait(0.35)
	_jack.port.set_open(true)
	for i in 24:
		_hand.global_position = _jack.port.lid.to_global(Vector3(0.25, -0.4, -0.12))
		await physics_frame
	# Stecker holen
	await _move(_charger.cable.plug.global_transform, 0.4)
	_charger.take(_hand)
	_grips = true
	var socket := _jack.port.socket.global_transform
	await _move(socket.translated(Vector3(0.05, 0.42, -0.3)), 0.55)
	_look(Vector3(0.95, 1.25, -0.02), Vector3(0.12, 0.6, 1.0), 58)
	await _move(socket.translated(Vector3(0, 0.03, -0.12)), 0.4)
	_charger.plug_in(_jack.port)
	await _wait(0.35)
	_grips = false
	_reaches = false
	await _wait(1.2)
	await _walk(Vector3(2.0, 0, 0.45))
	_look(Vector3(3.3, 1.25, 2.6), Vector3(0.0, 0.45, 1.6), 56)
	await _wait(1.4)
	# Losfahren mit steckendem Kabel
	_throttle = -1.0
	await _wait(5.2)
	_throttle = 0.4
	while _jack.position.z > PARKED.z + 0.1:
		await physics_frame
	_throttle = 0.0
	await _wait(0.8)
	await _walk(Vector3(0.72, 0, 0.72))
	# Abstecken, den Stecker fallen lassen
	_hand.global_transform = _charger.cable.plug.global_transform
	_reaches = true
	_grips = true
	await _wait(0.3)
	_charger.take(_hand)
	await _move(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.45, 1.15, 0.75)), 0.6)
	await _wait(0.4)
	_charger.drop()
	_grips = false
	_reaches = false
	_look(Vector3(-0.75, 0.95, 0.35), Vector3(0.4, 0.3, 0.55), 62)
	await _wait(2.6)
	# Aufheben und aufhängen
	_reaches = true
	_worker.low = 0.6
	await _move(_charger.cable.plug.global_transform, 0.45)
	_grips = true
	_charger.take(_hand)
	_worker.low = 0.0
	_look(Vector3(2.7, 1.55, 2.0), Vector3(0.1, 0.65, 0.8), 52)
	await _move(_charger.holder.global_transform.translated(Vector3(0, 0.05, 0.12)), 0.7)
	_charger.hang_up()
	await _wait(0.25)
	_grips = false
	_reaches = false
	_jack.port.set_open(false)
	await _wait(2.2)
	# Quer über Gabeln und Haube
	_worker.hide()
	_jack.position = Vector3(-0.35, 0, 0.75)
	_jack.rotation.y = PI / 2
	_jack.reset_physics_interpolation()
	_look(Vector3(1.9, 1.9, 2.5), Vector3(0.25, 0.35, 0.65), 50)
	_hand.global_transform = _charger.holder.global_transform
	_charger.take(_hand)
	await _move(Transform3D(Basis(Vector3.UP, PI), Vector3(0.75, 1.2, 1.35)), 0.9)
	_charger.drop()
	await _wait(3.0)
	_throttle = 0.5
	await _wait(2.5)
	_throttle = 0.0
	await _wait(1.5)


## Kosten von wachen und schlafenden Kabeln, dazu ein Lauf mit Gerät daneben.
func _measure(count: int) -> void:
	var chargers: Array[Charger] = []
	for i in count:
		var charger := Charger.new()
		charger.position.x = i * 1.3
		_stage.add_child(charger)
		chargers.append(charger)
		var jack := PalletJack.new()
		jack.position = PARKED + Vector3(i * 1.3, 0, 0)
		_stage.add_child(jack)
		jack.set_physics_process(false)
	for i in 30:
		await physics_frame
	for name: String in ["wach", "schlafend"]:
		for charger in chargers:
			charger.cable.set_physics_process(false)
			if name == "schlafend":
				for i in 900:
					charger.cable._physics_process(1.0 / 60.0)
		var spent: Array[float] = []
		for step in 300:
			var start := Time.get_ticks_usec()
			for charger in chargers:
				if name == "wach":
					charger.cable.wake()
				charger.cable._physics_process(1.0 / 60.0)
			spent.append((Time.get_ticks_usec() - start) / 1000.0)
		spent.sort()
		print("%d Kabel %s: Mitte %.3f ms, 95 %% %.3f ms je Physikschritt" % [count, name, spent[150], spent[285]])
		if name == "schlafend":
			print("schlafen wirklich: %d" % chargers.filter(func(each: Charger) -> bool: return each.cable.asleep).size())


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await physics_frame


func _move(to: Transform3D, seconds: float) -> void:
	var from := _hand.global_transform
	var steps := roundi(seconds * 60.0)
	for i in steps:
		_hand.global_transform = from.interpolate_with(to, smoothstep(0.0, 1.0, (i + 1.0) / steps))
		await physics_frame


func _walk(to: Vector3) -> void:
	var from := _worker.position
	var turn := _worker.rotation.y
	_worker.look_at(to)
	_pace = 1.5
	var steps := roundi(from.distance_to(to) / _pace * 60.0)
	for i in steps:
		_worker.position = from.lerp(to, (i + 1.0) / steps)
		await physics_frame
	_pace = 0.0
	_worker.rotation.y = turn


func _look(from: Vector3, to: Vector3, angle: float) -> void:
	_camera.look_at_from_position(from, to)
	_camera.fov = angle
	_camera.reset_physics_interpolation()


func _build_room() -> void:
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.WORLD
	_stage.add_child(ground)
	Geo.collider(ground, Vector3(40, 0.2, 20), Vector3(0, -0.1, 0))
	Geo.collider(ground, Vector3(40, 4, 0.2), Vector3(0, 2, -0.1), "Wall")
	var geo := Geo.new()
	geo.box(Geo.material(Color(0.5, 0.51, 0.52), 0.55), Vector3(40, 0.02, 20), Vector3(0, -0.01, 0))
	geo.box(Geo.material(Color(0.78, 0.8, 0.82), 0.8), Vector3(40, 4, 0.02), Vector3(0, 2, -0.01))
	for side: float in [-0.65, 0.75]:
		geo.box(Geo.material(Color(0.95, 0.72, 0.05), 0.6), Vector3(0.06, 0.002, 2.6), Vector3(side, 0.001, 1.9))
	geo.instance(ground, "Room")
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 38, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	_stage.add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.6, 0.64, 0.68)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.8, 0.86, 0.95)
	world.environment.ambient_light_energy = 0.55
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.environment.ssao_enabled = true
	_stage.add_child(world)
	_stage.add_child(_camera)
	_camera.current = true
