extends SceneTree
## Lässt ganze Arbeitstage mit vollem Team laufen, während jemand mit Ameise, BT und Stapler absichtlich im Weg steht,
## und zählt mit CrewWatch jeden Verstoß.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tools/check_crew.gd -- [saat=1] [schicht=150] [leute=8] [ohnebot] [liste=20] [nur=fahrzeug] [json=<Datei>]
## schicht: Sekunden Arbeit, davor Hinweg und Ansage, dahinter Mittag, Rest der Schicht und Feierabend.

var _game: Game
var _watch: CrewWatch
var _bot: Bot
var _script_time := 0
var _frames := 0
## Alle so viele Bilder, was jeder gerade tut; 0 = nie.
var _tells := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var values := {"saat": "1", "schicht": "150", "leute": "8", "liste": "20", "nur": "", "json": "", "stand": "0"}
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if "=" in arg:
			values[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	seed(int(values.saat))
	# Auch das Spiel selbst fängt damit an, sonst ist jeder Lauf anders.
	Game.start_seed = int(values.saat)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	_game.player.capture_mouse = false
	_game.rng.seed = int(values.saat)
	await _wait(0.5)
	fill_hall(_game, int(values.saat))
	add_long_jack(_game)
	_game.progress.owned[&"personal"] = int(values.leute)
	await _wait(2.0)
	WorkerRig.steps_afar = true
	_watch = CrewWatch.new(_game)
	_bot = Bot.new(_game, int(values.saat))
	process_frame.connect(_look)
	_tells = int(values.stand) * 60
	var began := Time.get_ticks_msec()
	_game.day.arrive()
	await _wait(1.0)
	_game.day._stamp()
	_game.day._put(Entrance.CLOCK, 0.0)
	await _wait(12.0)
	_game.day.meeting.open()
	await _wait(6.0)
	_game.day.meeting.choose_focus(&"tempo")
	_game.day.open_shift(&"normal", &"tempo")
	_bot.on = "ohnebot" not in args
	var hud: Hud = _game.get_node("Hud")
	if hud.get("_greeting"):
		hud.get("_greeting").hide()
	hud._meeting.is_open = false
	hud._meeting.hide()
	hud._update_menu()
	await _wait(float(values.schicht))
	_game.day.minutes = Balance.DAY_LUNCH.x + 1
	await _wait(20.0)
	_game.day.minutes = Balance.DAY_LUNCH.y + 1
	await _wait(float(values.schicht) * 0.4)
	_bot.on = false
	_bot.release()
	_game.day._stamp_out()
	await _wait(20.0)
	process_frame.disconnect(_look)
	print("== Saat %s, %.0f s Rechenzeit, Personal %.3f ms je Bild" % [values.saat, (Time.get_ticks_msec() - began) / 1000.0, _script_time / 1000.0 / maxi(_frames, 1)])
	print(_watch.report())
	print("Bot: %d-mal eingeparkt, %.0f m gefahren, Aufträge des Personals: %d" % [_bot.parked, _bot.driven, _game.crew.finished])
	var shown := 0
	for event in _watch.events:
		if (values.nur == "" or values.nur == event.art) and shown < int(values.liste):
			shown += 1
			print("  %7.2f  %-13s %-10s %-26s %s" % [event.t, event.art, event.wer, event.mit, event.ort])
	if values.json:
		FileAccess.open(values.json, FileAccess.WRITE).store_string(JSON.stringify({"counts": _watch.counts, "seconds": _watch.seconds, "person_seconds": _watch.members_time}))
	quit()


func _wait(time: float) -> void:
	for i in roundi(time * 60.0):
		await physics_frame


func _tell() -> void:
	print("-- %.0f s, %d Aufträge, %d fertig, Wegnetz %s" % [_watch.time, _game.orders.size(), _game.crew.finished, _game.crew._lanes.is_usable()])
	for member in _game.crew.members():
		var pick := member.picking
		print("  %-9s %s %-10s %-11s %d/%d %s %s" % [member.nickname, member.position.snappedf(0.1), member.duty.kind if member.duty else &"-", Duty.Step.keys()[member.duty.step()[0]] if member.duty and member.duty.step() else "-",
				pick.pallet.crates.size() if pick and is_instance_valid(pick.pallet) else -1, pick.goods.size() if pick else 0, pick.stuck if pick else &"", member.errand.drive._moves.slice(0, 1)])


func _look() -> void:
	_frames += 1
	if _tells and _frames % _tells == 0:
		_tell()
	_script_time += _game.crew.spent
	_watch.look(_game.get_process_delta_time())
	_bot.keep_going(_game.get_process_delta_time())
	if _bot.on and _frames % 120 == 0:
		if _game.orders.filter(func(order: Order) -> bool: return order.helper < 0).size() < 2 and _game.orders.size() < 12:
			_game._new_order(false)
		restock(_game)


## Viele Paletten: das Lager voll, der Wareneingang halb, dazu einige, die in den Gassen stehen geblieben sind.
static func fill_hall(game: Game, number: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	restock(game)
	for i in 5:
		place(game, &"aepfel" if i % 3 else &"zitronen", 28 if i % 2 else 8, Hall.inbound_slot(i * 2 + number % 2))
	var area: Rect2 = Hall.room_rect().grow(-3.0)
	var space := game.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	(query.shape as BoxShape3D).size = Vector3(1.6, 1.0, 1.6)
	query.collision_mask = Layers.SOLID
	for i in 60:
		if get_loose(game) >= 12:
			break
		var at := Vector3(rng.randf_range(area.position.x, area.end.x), 0, rng.randf_range(area.position.y, area.end.y))
		query.transform.origin = at + Vector3.UP * 0.7
		if space.intersect_shape(query, 1).is_empty():
			place(game, &"aepfel", 28, at, rng.randf_range(0, PI))


## Der BT gehört nicht zur ersten Ausstattung.
static func add_long_jack(game: Game) -> void:
	var jack := LongJack.new()
	jack.position = Vector3(-6, 0, 9.5)
	game.add_child(jack)


static func get_loose(game: Game) -> int:
	return game.get_tree().get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.rack == null and pallet.collision_layer != 0).size()


static func place(game: Game, good: StringName, count: int, at: Vector3, yaw := 0.0) -> Pallet:
	var crates := []
	crates.resize(count)
	crates.fill(good)
	return game._add_pallet(crates, Transform3D(Basis(Vector3.UP, yaw), at))


## Es fehlt nie an Ware: Jede Sorte steht auch in den Regalen, ganz unten.
static func restock(game: Game) -> void:
	for order in game.orders:
		for good: StringName in order.lines:
			if game.pick_sources(good).reduce(func(sum: int, pallet: Pallet) -> int: return sum + pallet.contents().get(good, 0), 0) >= 60:
				continue
			for rack: Store in game.get_tree().get_nodes_in_group("stores"):
				# Nur unten wird gepackt. Leere räumt hier niemand weg, das macht sonst der Stapler.
				for column in Store.PER_LEVEL:
					if rack.slots[column] and rack.slots[column].crates.is_empty() and not rack.slots[column].is_queued_for_deletion():
						var empty: Pallet = rack.slots[column]
						rack.slots[column] = null
						empty.queue_free()
				var index := rack.slots.slice(0, Store.PER_LEVEL).find(null)
				if index >= 0 and rack.kind() == Goods.store(good):
					var crates := []
					crates.resize(Goods.per_pallet(good))
					crates.fill(good)
					var pallet: Pallet = game._add_pallet(crates, rack.slot_transform(index))
					rack.put(pallet, index)
					pallet.fresh = false
					break


## Fährt mit echten Tasten: jemandem in den Weg, bleibt dort eine Weile stehen, sucht sich den nächsten. Nach einer
## Weile steigt er um oder geht zu Fuß dazwischen.
class Bot:
	const PARK := 7.0
	const RIDE := 14.0
	const CHANGE := 45.0
	const KEYS := [&"move_forward", &"move_back", &"move_left", &"move_right"]
	var on := false
	var parked := 0
	var driven := 0.0
	var _game: Game
	var _rng := RandomNumberGenerator.new()
	var _goal := Vector3.INF
	var _left := 0.0
	var _parks := 0.0
	var _back := 0.0
	var _change := 0.0
	var _next := 0


	func _init(game: Game, number: int) -> void:
		_game = game
		_rng.seed = number * 77


	func release() -> void:
		for key: StringName in KEYS:
			Input.action_release(key)


	func keep_going(delta: float) -> void:
		if not on:
			return
		_change -= delta
		if _change <= 0.0:
			_mount()
		var body: Node3D = _game.player.vehicle if _game.player.vehicle else _game.player
		if _parks > 0.0:
			_parks -= delta
			release()
			return
		_left -= delta
		var members := _game.crew.members().filter(func(member: CrewMember) -> bool: return not Entrance.covers(member.global_position))
		if _left <= 0.0 and members:
			# Mal davor, mal genau darauf zu.
			var who: CrewMember = members[_rng.randi_range(0, members.size() - 1)]
			_goal = who.global_position + Vector3.FORWARD.rotated(Vector3.UP, who.heading()) * _rng.randf_range(0.0, 3.0)
			_left = RIDE
		if not _goal.is_finite():
			return
		var way := body.to_local(_goal) if _game.player.vehicle else (_goal - body.global_position).rotated(Vector3.UP, -_game.player.rig.yaw)
		way.y = 0.0
		if way.length() < (1.2 if _game.player.vehicle else 0.3):
			parked += 1
			_parks = PARK if _game.player.vehicle else 1.5
			_left = 0.0
			return
		var speed: float = _game.player.vehicle.speed if _game.player.vehicle else _game.player.velocity.length()
		driven += absf(speed) * delta
		if _back > 0.0:
			_back -= delta
		elif absf(speed) < 0.1 and _left < RIDE - 2.0:
			_back = 1.6
			_left -= 2.0
		var turn := atan2(-way.x, -way.z)
		if _back > 0.0:
			_press(-1.0, signf(turn) * -1.0)
		else:
			_press(0.9 if absf(turn) < 0.9 else 0.45, clampf(turn * 2.0, -1.0, 1.0))


	func _press(ahead: float, left: float) -> void:
		release()
		Input.action_press(&"move_forward" if ahead > 0.0 else &"move_back", absf(ahead))
		if absf(left) > 0.05:
			Input.action_press(&"move_left" if left > 0.0 else &"move_right", absf(left))


	func _mount() -> void:
		_change = CHANGE
		_left = 0.0
		_parks = 0.0
		var player := _game.player
		if player.vehicle:
			player.vehicle.speed = 0.0
			player.leave()
			if player.vehicle:
				return
		var rides: Array = [&"Ameise", &"BT", &"Gabelstapler", &""]
		var wanted: StringName = rides[_next % rides.size()]
		_next += 1
		for vehicle: Vehicle in _game.get_tree().get_nodes_in_group("vehicles"):
			if vehicle.title == wanted and vehicle.driver == null and vehicle.pilot == null:
				player.enter(vehicle)
				return
