extends SceneTree
## Probeszene für Ladekabel, Ladegerät und Ladeklappe, ohne Halle.
## Film:   godot --path . --audio-driver Dummy --resolution 1280x720 --fixed-fps 60 --write-movie <Datei.avi> -s res://tools/cable_show.gd
## Kosten: godot --path . --audio-driver Dummy --headless -s res://tools/cable_show.gd -- kosten [Anzahl]

const PARKED := Vector3(0.05, 0, 2.2)
const STAND := Vector3(0.42, 0, 0.5)

var _stage := Node3D.new()
var _camera := Camera3D.new()
var _charger := Charger.new()
var _jack := PalletJack.new()
var _worker := Avatar.new()
## Zielpunkt der Hand; hält sie den Stecker, folgt er ihm.
var _hand := Node3D.new()
var _free_grip: HandGrip
var _plug_grip: HandGrip
var _lead_grip: HandGrip
var _left := Node3D.new()
var _reaches := false
var _throttle := 0.0
var _turn := PI
var _low := 0.0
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
	_jack.position = PARKED
	_jack.worn = 0
	_stage.add_child(_jack)
	_jack.set_physics_process(false)
	_worker.outfit = Crew.outfit(1)
	_worker.position = STAND
	_worker.rotation.y = PI
	_stage.add_child(_worker)
	_stage.add_child(_hand)
	_stage.add_child(_left)
	_free_grip = HandGrip.create(_hand, Vector3.ZERO, Vector3.FORWARD, Vector3.UP, 0.02)
	_plug_grip = BatteryPlug.grip(_charger.cable.plug)
	_lead_grip = BatteryPlug.grip(_jack.port.lead.plug)
	physics_frame.connect(_tick)
	process_frame.connect(_pose)
	await _show()
	quit()


func _tick() -> void:
	_jack.drive(_throttle, 0.0, false, 1.0 / 60.0)


func _pose() -> void:
	if _pace == 0.0:
		_worker.rotation.y = lerp_angle(_worker.rotation.y, _turn, 0.12)
	_worker.low = lerpf(_worker.low, _low, 0.12)
	_worker.update(null, _pace, false, 0.0, false)
	if _reaches:
		_left.global_position = _worker.to_global(Vector3(-0.24, 0.95, -0.12))
		_worker._rig.hands = [_left, _held()] as Array[Node3D]


## Greifstelle: am Stecker, den die Hand hält, sonst frei im Raum.
func _held() -> HandGrip:
	if _charger.cable.grip == _hand:
		return _plug_grip
	return _lead_grip if _jack.port.lead.grip == _hand else _free_grip


## Ein Handgriff: Hand hinführen, ausführen.
func _step(step: StringName, seconds: float) -> void:
	var from := _hand.global_transform
	var steps := roundi(seconds * 60.0)
	for i in steps:
		var share := smoothstep(0.0, 1.0, (i + 1.0) / steps)
		_hand.global_transform = from.interpolate_with(_charger.step_at(step, _jack.port), share)
		_hand.global_position += Vector3(0, 0.1, -0.16) * sin(share * PI) if step in [&"mate", &"connect", &"hang"] else Vector3.ZERO
		await physics_frame
	while not _charger.do_step(step, _jack.port, _hand):
		await physics_frame
	if step == &"open":
		for i in 26:
			_hand.global_transform = _charger.step_at(step, _jack.port)
			await physics_frame
	else:
		await _wait(0.12)


func _show() -> void:
	var port := _jack.port
	const FAR := [Vector3(-1.75, 1.5, 0.95), Vector3(0.15, 0.8, 0.75), 60.0]
	const NEAR := [Vector3(-0.85, 0.95, 0.55), Vector3(0.15, 0.55, 1.05), 54.0]
	_look(FAR[0], FAR[1], FAR[2])
	_hand.global_position = _worker.to_global(Vector3(0.25, 0.9, -0.2))
	await _wait(0.5)
	_reaches = true
	# Abends
	await _step(&"open", 0.4)
	_look(NEAR[0], NEAR[1], NEAR[2])
	_low = 0.55
	await _step(&"pull", 0.55)
	await _move(port.seat.global_transform.translated(Vector3(-0.05, 0.03, -0.17)), 0.4)
	port.let_go()
	await _wait(0.6)
	_look(FAR[0], FAR[1], FAR[2])
	_low = 0.0
	_turn = PI / 2 - 0.4
	await _step(&"take", 0.6)
	_turn = PI
	_low = 0.55
	await _move(_charger.step_at(&"mate", port).translated(Vector3(-0.1, 0.15, -0.15)), 0.6)
	_look(NEAR[0], NEAR[1], NEAR[2])
	await _step(&"mate", 0.45)
	_reaches = false
	_low = 0.0
	await _wait(1.3)
	# Fahren geht nicht: Die Buchse meldet sich.
	port.show_why()
	_throttle = -1.0
	await _wait(1.0)
	_throttle = 0.0
	# Morgens
	_reaches = true
	_low = 0.55
	await _step(&"part", 0.6)
	_look(FAR[0], FAR[1], FAR[2])
	_low = 0.0
	_turn = PI / 2 - 0.4
	await _step(&"hang", 0.7)
	_turn = PI
	_low = 0.55
	await _step(&"lift", 0.6)
	_look(NEAR[0], NEAR[1], NEAR[2])
	await _step(&"connect", 0.5)
	await _wait(0.3)
	_look(FAR[0], FAR[1], FAR[2])
	_low = 0.0
	await _step(&"shut", 0.4)
	_reaches = false
	await _wait(0.8)
	await _walk(Vector3(1.6, 0, 0.6))
	_throttle = -1.0
	await _wait(1.6)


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
	var leads := _stage.find_children("*", "PowerCable", true, false).filter(func(each: PowerCable) -> bool: return each.values == Balance.BATTERY_LEAD)
	for lead: PowerCable in leads:
		lead.get_parent().show()
		lead.pause(false)
	await physics_frame
	var took := 0
	for step in 100:
		var start := Time.get_ticks_usec()
		for lead: PowerCable in leads:
			lead.wake()
			lead._physics_process(1.0 / 60.0)
		took += Time.get_ticks_usec() - start
	print("%d Batteriekabel wach: %.3f ms je Physikschritt" % [leads.size(), took / 100000.0])
	for lead: PowerCable in leads:
		lead.pause(true)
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
	_worker.look_at(to)
	_pace = 1.5
	var steps := roundi(from.distance_to(to) / _pace * 60.0)
	for i in steps:
		_worker.position = from.lerp(to, (i + 1.0) / steps)
		await physics_frame
	_pace = 0.0
	_turn = PI * 0.75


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
