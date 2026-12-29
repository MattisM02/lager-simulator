extends "res://tools/play_first_order.gd"
## Spielt ganze Arbeitstage durch: vom Auto zur Tür, umziehen, stempeln, Aufträge packen, ausstempeln, heimfahren.
## Folgt wie play_first_order.gd nur den Anzeigen und drückt echte Tasten. Misst, wie lange Morgen und Tag dauern.
##   godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 -s res://tools/play_day.gd -- <Ordner> [pad] [skip] [kurz] [bilder] [saat=3] [tage=5] [kauf]
## skip: Wege am Morgen und Abend überspringen. kurz: Die Uhr springt nach zwei Minuten Arbeit auf kurz vor Feierabend.
## tage: so viele Tage. kauf: kauft bei der Arbeit, was der Laden empfiehlt. Nach jedem Tag steht da, womit die Schicht verging.
## bilder: Sie springt schon nach fünf Sekunden, für schnelle Bilder von Morgen und Abend.

## Kommt man so lange nicht vom Fleck, steht im Protokoll, was im Weg ist.
const STILL := 60 * 20
const DAY_SIGNS := [&"tuer", &"spind", &"uhr", &"auto", &"personal"]


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	_pad = "pad" in args
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	_hud = _game.get_node("Hud")
	for arg in args:
		if arg.begins_with("saat="):
			_game.rng.seed = int(arg.get_slice("=", 1))
			_game.progress.variety.start(int(arg.get_slice("=", 1)))
	var day := _game.day
	day.arrive()
	var marks := {}
	day.stepped.connect(func(what: StringName) -> void:
		marks[what] = _frame / 60.0
		print("%5.1f s  *** %s um %s" % [_frame / 60.0, what, Day.clock_text(day.minutes)]))
	for i in 60:
		await physics_frame
	var results := []
	day.ended.connect(func(result: Dictionary) -> void: results.append(result))
	var days := 2
	for arg in args:
		if arg.begins_with("tage="):
			days = int(arg.get_slice("=", 1))
	_listen()
	for number in days:
		var from := _frame
		while results.size() == number and _frame - from < 60 * 60 * 20:
			_frame += 1
			_watch_still()
			_watch_goal()
			_tally("kauf" in args)
			if ("kurz" in args or "bilder" in args) and day.is_working() and _frame / 60.0 - marks.get(&"stempeln", INF) > (5.0 if "bilder" in args else 120.0):
				day.minutes = maxf(day.minutes, Balance.DAY_END - 2.0)
			if _hud._meeting.is_open or _wait_order > 0 or _is_ordering():
				_choose()
			elif _hud._day.drive:
				# Wie ein Mensch: Gas, und bremsen, wenn es vorn enger wird.
				_move(&"back" if _hud._day.drive._drive.need() > 1.0 else &"forward")
			elif "skip" in args and not day.is_working():
				_button(JOY_BUTTON_A, true) if _pad else _key(KEY_ENTER, true)
			else:
				if day.is_working() and _frame % 60 == 1:
					_button(JOY_BUTTON_A, false) if _pad else _key(KEY_ENTER, false)
				_play()
			# Bilder nur von den Wegen und dem Anfang der Schicht.
			_most = 300 if not day.is_working() or day.is_over() or _frame / 60.0 - marks[&"stempeln"] < 4.0 else 0
			await _note()
			await physics_frame
		_release()
		if results.size() == number:
			print("TAG %d NICHT GESCHAFFT, steht bei %s, Schritt %s" % [number + 1, _player.global_position, _hud._waypoint.step()])
			quit(1)
			return
		print("Tag %d: Morgen %.1f s, Schicht %.1f s, Abend %.1f s, Bilanz %s" % [number + 1, marks[&"stempeln"] - from / 60.0,
				marks.get(&"ausstempeln", 0.0) - marks[&"stempeln"], marks[&"heimfahrt"] - marks.get(&"ausstempeln", 0.0), results[-1]])
		_sum_up()
		_most = 300
		for i in 80:
			await physics_frame
		await _note(true)
		_tap("A" if _pad else "E", 3)
		for i in 4:
			await physics_frame
		_release()
		_press = 0
		for i in 90:
			await physics_frame
		await _note(true)
	quit()


var _wait_order := 0


## Fehlt Ware, bestellt es wie ein Mensch: Tab, Kachel anklicken, Tab.
func _is_ordering() -> bool:
	return _hud._waypoint.step().get("note", "") == "bestellen" and _game.day.is_working() and _wait_order <= 0


func _choose() -> void:
	_move(&"")
	if _hud._meeting.is_open:
		if _frame % 60 == 0:
			_tap("A" if _pad else "E", 3)
		return
	if _wait_order <= 0:
		_wait_order = 60 * 25
		_good = _hud._waypoint.step().good
		print("%5.1f s  bestellt %s" % [_frame / 60.0, _good])
	_wait_order -= 1
	match 60 * 25 - _wait_order:
		10, 200:
			_game.player.rig.toggle_plan()
		100:
			# Wie ein Mensch am Mausrad: Die Kachel kann außerhalb der Leiste liegen.
			_hud._plan._roll.ensure_control_visible(_hud._plan._goods[_good])
		120, 124:
			var tile: Control = _hud._plan._goods[_good]
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = 60 * 25 - _wait_order == 120
			click.position = tile.get_global_rect().get_center()
			click.global_position = click.position
			root.push_input(click, true)
	if _wait_order > 60 * 25 - 260:
		return
	_wait_order = 0


var _good := &""
var _spot := Vector3.INF
var _still := 0


func _watch_still() -> void:
	var at := _player.global_position
	_still = _still + 1 if at.distance_to(_spot) < 1.5 else 0
	if _still == 0:
		_spot = at
	if _still != STILL or not _game.day.is_working():
		return
	var step := _hud._waypoint.step()
	print("!!! %.0f s auf der Stelle: %s auf %s, Ziel %s, Schritt %s, Hinweis '%s', Hand %s" % [_frame / 60.0, at, _player.vehicle, step.get("at"), step, _hud._prompt_text.text, _player.carried])
	print("    Tasten %s, Taste vor %s, Weg %s, Drehung %.2f, Menü %s, Planung %s, Steuerung %s, seitlich %d %s" % [_held, Input.is_action_pressed("move_forward"), _path,
			_player.rig.yaw, _player.in_menu, _player.rig.is_plan(), _player.has_control(), _aside, _side])
	for order in _game.orders:
		print("    Auftrag %d WA %d %s Helfer %d Besonderes %s" % [order.number, order.lane + 1, order.lines, order.helper, order.quirks.map(func(quirk: Quirk) -> StringName: return quirk.id)])
	for vehicle: Vehicle in get_nodes_in_group("vehicles"):
		print("    %s bei %s, %.0f°, Paletten %s" % [vehicle.title, vehicle.global_position, vehicle.global_rotation_degrees.y, vehicle.loads().map(func(pallet: Pallet) -> Dictionary: return pallet.contents())])
	for pallet: Pallet in get_nodes_in_group("pallets"):
		if pallet.global_position.distance_to(at) < 4.0:
			print("    Palette %s bei %s" % [pallet.contents(), pallet.global_position])


const LOST := 60 * 60
var _goal_since := 0
## Wo er zuletzt war und wohin er sah.
var _trail := PackedStringArray()
var _goal_was := Vector3.INF


## Eine Minute am selben Ziel, ohne anzukommen: Der Bot hat sich verfahren. Damit die Schicht nicht daran hängt, steht er
## dann dort. Zählt als Abkürzung und steht mit Ort im Verlauf, damit man nachsehen kann, ob ein Mensch hinkäme.
func _watch_goal() -> void:
	var step := _hud._waypoint.step()
	var to: Vector3 = step.get("at", Vector3.INF)
	if not _game.day.is_working() or not to.is_finite() or to.distance_to(_goal_was) > 1.0:
		_goal_was = to
		_goal_since = _frame
	if _frame % 300 == 0:
		var at := _player.global_position
		_trail.append("(%.1f %.1f)%.1f" % [at.x, at.z, _player.vehicle.global_rotation.y if _player.vehicle else _player.rig.yaw])
		_trail = _trail.slice(-12)
	if _frame - _goal_since < LOST:
		return
	_goal_since = _frame
	var vehicle := _player.vehicle
	print("%5.1f s  VERFAHREN bei %s, Ziel %s: %s" % [_frame / 60.0, _player.global_position.snappedf(0.1), to.snappedf(0.1), step.text])
	# Was steht da herum? Daran sieht man, ob auch ein Mensch hängen bliebe.
	var around := {"Fahrzeug": get_nodes_in_group("vehicles"), "Palette": get_nodes_in_group("pallets"), "Kollege": _game.crew.members()}
	for kind: String in around:
		for other: Node3D in around[kind]:
			var off := other.global_position - _player.global_position
			if other != vehicle and absf(off.y) < 1.0 and off.length() < 4.0 and not (vehicle and other == vehicle.load_pallet):
				print("     daneben: %s bei %s" % [kind, other.global_position.snappedf(0.1)])
	print("     Spur alle 5 s: %s" % " ".join(_trail))
	if vehicle:
		# Käme man hier von Hand heraus? So weit geht es vor, zurück und beim Drehen, bis etwas im Weg ist.
		var pose := vehicle.global_transform
		var room := PackedStringArray()
		for way: Vector3 in [-pose.basis.z, pose.basis.z]:
			var far := 0.0
			while far < 3.0 and not vehicle.test_move(pose.translated(way * far), way * 0.1):
				far += 0.1
			room.append("%.1f m" % far)
		for turn: float in [0.1, -0.1]:
			var hit := KinematicCollision3D.new()
			var turned := Transform3D(pose.basis.rotated(Vector3.UP, turn), pose.origin)
			room.append("Drehen stößt an %s" % hit.get_collider() if vehicle.test_move(turned, Vector3.ZERO, hit) else "Drehen frei")
		print("     Platz vor, zurück, links, rechts: %s" % ", ".join(room))
		print("     Drehung %.2f, Tempo %.2f, ausgerichtet %s, am Tor %s, Lenkversuche %d" % [vehicle.global_rotation.y, vehicle.speed, _lined_up, _at_gate, _tight])
	_happens("Verfahren", "abgekürzt, %s" % step.text)
	if vehicle and vehicle.has_fork and vehicle.load_pallet == null and step.sign == &"palette":
		var there := get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.global_position.distance_to(to) < 0.8)
		vehicle.grab(there[0] if there else Pallet.create())
		return
	var ways := _game.crew._grid
	# Jedes Mal eine andere Seite: Vielleicht lag es daran. Ein Fahrzeug steht längs im Gang, mit Platz ringsum.
	var side := randi() % 12
	for far: float in [1.6, 2.2, 3.0, 4.0, 5.0]:
		for i in 12:
			var at := Vector3(to.x, 0, to.z) + Vector3(far, 0, 0).rotated(Vector3.UP, TAU * (i + side) / 12.0)
			var room := [Vector3.ZERO] if vehicle == null else [Vector3.ZERO, Vector3(1.4, 0, 0), Vector3(-1.4, 0, 0), Vector3(0, 0, 1.1), Vector3(0, 0, -1.1)]
			if room.all(func(off: Vector3) -> bool: return ways.is_free(at + off)):
				if vehicle:
					vehicle.global_position = at
					vehicle.global_rotation.y = PI / 2
					vehicle.reset_physics_interpolation()
				else:
					_player.global_position = at
				_path = PackedVector3Array()
				return


## Bei den Handgriffen des Tages zählt jeder Hinweis, sie liegen nie neben Paletten.
func _means(step: Dictionary) -> bool:
	# Hände voll, aber es liegt etwas zu viel: erst abstellen.
	return step.sign in DAY_SIGNS or step.get("wrong", false) and not _player.carried.is_empty() or not (step.get("note", "") == "umstapeln" and _is_ride(_hud._prompt_text.text)) and super(step)


func _next_point(to: Vector3) -> Vector3:
	var ways := _game.crew._grid
	if not ways.is_usable():
		ways.scan(Hall.room_rect())
	var at := _player.global_position
	# Auf Parkplatz und Treppe gibt es kein Raster, dort führt der Wegweiser.
	if Entrance.PIT.grow(0.3).has_point(Vector2(at.x, at.z)):
		return to
	if _player.vehicle or not Entrance.covers(at) and at.x < Hall.EAST and at.distance_to(Entrance.HALL_SPOT) > 1.5 and to.y < 0.5:
		return super(to if to.x < Hall.EAST else Entrance.HALL_SPOT)
	return to


## So viele Bilder (gezählt über _frame, auch während einer Taste) sucht der Bot mit den Gabeln nach der Palette; ein Mensch braucht dafür höchstens so lange.
const PATIENT := 40 * 60
const LIFTING := 12 * 60
var _fumbles := 0
var _had_load := false
var _since_fumble := 0
var _drove := 0


## In engen Reihen rangiert der Bot schlechter als jeder Mensch: Dann steht die Palette nach der Zeit von selbst im Regal.
func _store_by_hand() -> void:
	var vehicle := _player.vehicle
	var pallet := vehicle.load_pallet if vehicle.load_pallet else Guide._to_store(_player)
	for rack: Store in get_nodes_in_group("stores"):
		var index := rack.slots.find(null)
		if vehicle.load_pallet and index >= 0 and rack.takes(pallet) and (vehicle is Forklift or index < Store.PER_LEVEL):
			vehicle._drop(rack.slot_transform(index), {"rack": rack, "index": index})
			_happens("Eingelagert", "abgekürzt")
			return
		if vehicle.load_pallet == null and pallet and index >= 0 and rack.takes(pallet):
			pallet.global_transform = rack.slot_transform(index)
			pallet.reset_physics_interpolation()
			rack.put(pallet, index)
			pallet.fresh = false
			_player.stored_in_row += 1
			_game.progress.stats[&"stored"] = _game.progress.stat(&"stored") + 1
			_happens("Eingelagert", "abgekürzt, %d frei" % _game.free_inbound_slots().size())
			return


	var free := get_nodes_in_group("stores").map(func(rack: Store) -> String: return "%s %d" % [rack.kind(), rack.slots.count(null)])
	print("%5.1f s  NICHT abgekürzt: %s, Fächer frei %s" % [_frame / 60.0, pallet.contents() if pallet else {}, free])


## Umstapeln und ausstempeln geht nur zu Fuß.
func _drive(step: Dictionary) -> void:
	var storing: bool = step.get("text", "") == "Palette aufnehmen" or step.sign == &"fach"
	# Die Gabel ins obere Fach heben kann der Testspieler nicht: Nach kurzer Zeit hat er die Palette einfach darauf.
	var lowering: bool = step.sign == &"palette" and step.good != &"" and step.at.y > Guide.HAND_HEIGHT
	if lowering and _fumbles > LIFTING:
		_since_fumble = _frame
		_fumbles = 0
		_player.vehicle.grab(_game.sources_of(step.good)[0])
		_happens("Heruntergeholt", "abgekürzt")
		return
	# Mit der Ware noch im Fach: erst gerade heraus, dann drehen.
	if step.sign == &"abstellen" and step.good != &"" and _player.vehicle.load_pallet and _player.vehicle.load_point().y > 0.5 and not _player.vehicle.slot_in_reach().is_empty():
		_move(&"back")
		return
	if step.get("key", "") == "put_down" and _player.vehicle.load_pallet:
		if absf(_player.vehicle.speed) > 0.05:
			_move(&"brake")
		else:
			_tap("F", 60)
		return
	# Aufnehmen und Abstellen zählen getrennt: Die Zeit misst ein Festhängen, nicht die ganze Fuhre.
	var loaded := _player.vehicle.load_pallet != null
	if not (storing or lowering) or loaded != _had_load or _frame - _drove > 600:
		_since_fumble = _frame
	_drove = _frame
	_fumbles = _frame - _since_fumble
	_had_load = loaded
	if _fumbles > PATIENT:
		_since_fumble = _frame
		_fumbles = 0
		_store_by_hand()
	if step.get("note", "") != "umstapeln" and step.sign != &"uhr":
		super(step)
	elif absf(_player.vehicle.speed) > 0.2:
		_move(&"brake")
	else:
		_tap("E", 3)


static func _is_ride(text: String) -> bool:
	return (text.ends_with(" fahren") or text.ends_with(" führen")) and not text.ends_with("Hause fahren")


## Zwischenziele an Türen und Treppen: einfach darauf zugehen. Leuchtet eine Taste, drücken.
func _walk(step: Dictionary) -> void:
	if step.sign not in DAY_SIGNS:
		super(step)
		return
	# Neben dem eigenen Fahrzeug steht dessen Hinweis, wieder aufsteigen will man nicht.
	# Unterwegs leuchtet manches andere: Nur am Ziel ist die Taste gemeint.
	if _strong() and _frame % 20 == 0 and _player.global_position.distance_to(step.at) < 3.0 and not _is_ride(_hud._prompt_text.text) and " nehmen" not in _hud._prompt_text.text:
		_move(&"")
		_tap(_hud._prompt_key.text, 3)
		return
	var next := _next_point(step.at)
	_look_to(Vector3(next.x, _player.rig.camera.global_position.y - 0.1, next.z))
	var way := next - _player.global_position
	var off := wrapf(atan2(-way.x, -way.z) - _player.rig.yaw, -PI, PI)
	_stuck = _stuck + 1 if _player.global_position.distance_to(_last) < 0.01 else maxi(_stuck - 1, 0)
	_last = _player.global_position
	if _stuck > 40:
		_aside = 60 + randi() % 90
		_stuck = 0
		_side = &"left" if _side == &"right" else &"right"
	_aside -= 1
	_move(&"forward" if absf(off) < 0.6 and Vector2(way.x, way.z).length() > 0.25 else &"", _side if _aside > 0 else &"")


## Womit die Schicht verging: Schritt -> Sekunden, und was es zum ersten Mal gab.
var _spent := {}
var _first := {}
var _today: Array[String] = []


func _listen() -> void:
	var progress := _game.progress
	_game.message.connect(func(text: String) -> void: _happens("Meldung", text))
	progress.leveled.connect(func(level: int) -> void: _happens("Stufe", str(level)))
	progress.goal_reached.connect(func(goal: Dictionary) -> void: _happens("Ziel", str(goal.get("text", goal.get("id", "")))))
	progress.milestone_reached.connect(func(id: StringName, tier: int) -> void: _happens("Meilenstein", "%s %d" % [id, tier]))
	_game.furnished.connect(func(fitting: Dictionary) -> void: _happens("Einrichtung", fitting.name))


func _happens(what: String, text: String) -> void:
	var key := what + ": " + text
	_today.append("%s %s%s" % [Day.clock_text(_game.day.minutes), key, "" if _first.has(key) else "  (neu)"])
	_first[key] = true


func _tally(buys: bool) -> void:
	if not _game.day.is_working():
		return
	var step: Dictionary = _hud._waypoint.step()
	var what := "ohne Auftrag" if _game.orders.is_empty() else "warten" if step.is_empty() or not step.get("at", Vector3.INF).is_finite() else String(step.sign) if step.get("sign", &"") else String(step.text).get_slice("×", 0).lstrip("0123456789 ")
	_spent[what] = _spent.get(what, 0) + 1
	for order in _game.orders:
		for quirk in order.quirks:
			if not _first.has(quirk.id):
				_first[quirk.id] = true
				_happens("Besonderer Auftrag", quirk.id)
	if _frame % 60 == 0 and _game.day.incidents.today != &"" and _game.day.incidents.step >= 0 and not _first.has("%d %s" % [_game.day.number, _game.day.incidents.today]):
		_first["%d %s" % [_game.day.number, _game.day.incidents.today]] = true
		_happens("Vorfall", _game.day.incidents.today)
	if buys and _frame % 300 == 0:
		var wish := _game.progress.cheapest()
		if wish != &"" and _game.progress.price(wish) <= _game.money and _game.buy_upgrade(wish):
			_happens("Ausbau", wish)


func _sum_up() -> void:
	var names := _spent.keys()
	names.sort_custom(func(one: String, other: String) -> bool: return _spent[one] > _spent[other])
	print("  Schicht: " + ", ".join(names.slice(0, 12).map(func(name: String) -> String: return "%s %d s" % [name, _spent[name] / 60])))
	for line in _today:
		print("  - " + line)
	print("  Ansage %s / %s, Personal %d, Stufe %d, Geld %d" % [_game.day.focus, _game.progress.variety.today, _game.progress.count(&"personal"), _game.progress.level, _game.money])
	_spent.clear()
	_today.clear()
