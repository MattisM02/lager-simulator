extends SceneTree
## Spielt den ersten Auftrag eines neuen Lagers ganz durch und richtet sich dabei nur nach den Anzeigen: Es läuft und fährt dorthin,
## wohin der Wegweiser zeigt, und drückt die Taste, die im Bild steht. Kommt es nicht an, stimmt ein Hinweis nicht.
## Alles geht über Eingabeereignisse, nur der Mausblick der Tastatur ruft Player.look auf, damit die Maus frei bleibt.
##   godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 -s res://tools/play_first_order.gd -- <Ordner> [pad] [en] [ohne] [fest]
## „ohne“ schaltet die Bedienhilfen ab, „fest“ nimmt immer denselben Auftrag, damit sich Zeiten vergleichen lassen.
## Hinten anhängen: auftraege=5 spielt mehrere nacheinander und nennt je Auftrag Dauer und Verdienst, saat=3 wählt die Aufträge,
## besonders lässt alle Besonderheiten aus variety.gd vorkommen und nennt, was davon gelang,
## typ=ruhig|normal|geuebt schaut vor jedem Schritt und fährt wie dieser Spielertyp (siehe TYPES), tag=zwilling
## beginnt mit diesem Tag aus variety.gd. Zu Doppelfuhre und Abholfenster nennt er die Zeiten, auch wenn sie misslingen.
## vorgepackt stellt die zweite Palette einer Doppelfuhre fertig neben das Tor.
## sanft fährt langsamer und lässt ausrollen, wie mit zerbrechlicher Ladung.
## Mit --headless ohne Bilder, nur das Protokoll. Endet mit 0, wenn der Auftrag verladen ist.

const TRIES := [[&"forward", &""], [&"forward", &"left"], [&"forward", &"right"], [&"back", &""], [&"back", &"left"], [&"back", &"right"]]
## So viele Bilder je Auftrag höchstens.
const LIMIT := 60 * 60 * 6
## Angenommen: Sekunden zum Umschauen vor jedem neuen Schritt und Höchsttempo in m/s. So kommen die Zeiten je
## Auftrag in die Nähe von CurveModel.PLAYERS.
const TYPES := {"ruhig": [4.0, 1.8], "normal": [1.8, 2.4], "geuebt": [0.3, 3.0]}
## So lange wartet er am Tor auf den Abholer.
const PATIENCE := 30.0
const PAD_KEYS := {"X": JOY_BUTTON_X, "RB": JOY_BUTTON_RIGHT_SHOULDER, "LB": JOY_BUTTON_LEFT_SHOULDER, "A": JOY_BUTTON_A}
const WAYS := {&"forward": KEY_W, &"back": KEY_S, &"left": KEY_A, &"right": KEY_D, &"brake": KEY_SPACE}

var _game: Game
var _seed := 0
var _player: Player
var _hud: Hud
var _folder := ""
var _pad := false
var _gentle := false
var _type: Array = [0.0, 3.0]
var _think := 0
var _asked := ""
var _ready_made := false
## Nummer -> {twin, opens}: was zu Doppelfuhre und Abholfenster versprochen war, samt Zeitpunkt in Sekunden.
var _promised := {}
var _loaded := {}
var _parked: Pallet
var _held := {}
var _axes := {}
var _frame := 0
var _seen := ""
var _shots := 0
## Zurücksetzen auf die Gabelseite: erst Anlauf nehmen, dann rückwärts.
var _lined_up := false
var _at_gate := false
var _goal := Vector3.INF
var _path := PackedVector3Array()
var _stuck := 0
var _last := Vector3.ZERO
var _press := 0
var _aside := 0
var _try := -1
var _idle := 0
var _side := &"right"
## Wann man zuletzt festhing und wie oft kurz hintereinander.
var _wedged := -1000
var _tight := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var wanted := 1
	for arg in args:
		if arg.begins_with("auftraege="):
			wanted = int(arg.get_slice("=", 1))
		elif arg.begins_with("saat="):
			_seed = int(arg.get_slice("=", 1))
		elif arg.begins_with("typ="):
			_type = TYPES[arg.get_slice("=", 1)]
	_folder = args[0]
	_pad = "pad" in args
	_gentle = "sanft" in args
	_ready_made = "vorgepackt" in args
	if "ohne" in args:
		Settings.change(&"zielhilfe", 0)
		Settings.change(&"einfahren", 0)
	if "en" in args:
		Settings.change(&"sprache", 1)
	DirAccess.make_dir_recursive_absolute(_folder)
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	root.add_child(_game)
	if _seed:
		_game.rng.seed = _seed
		_game.orders.clear()
		_game._order_count = 0
		for i in 2:
			_game._new_order()
	if "besonders" in args:
		# Wie nach vielen Aufträgen: Alle Besonderheiten kommen vor. Der Startwert hält den Lauf wiederholbar.
		_game.progress.stats[&"own"] = 100
		_game.progress.variety.start(_seed)
		for arg in args:
			if arg.begins_with("tag="):
				_game.progress.variety.begin_day(90, StringName(arg.get_slice("=", 1)))
		_game.quirk_watch.settled.connect(func(order: Order, pallet: Pallet, met: Array[StringName]) -> void:
			print("BESONDERS #%d %s, gelungen %s, Ladung gedrückt mit %.2f m/s², angestoßen: %s" % [order.number,
					order.quirks.map(func(quirk: Quirk) -> String: return "%s %d" % [quirk.id, quirk.grade + 1]), met, pallet.strain, pallet.jolted]))
	_hud = _game.get_node("Hud")
	if "fest" in args:
		_game.orders.resize(1)
		_game.orders[0].lines = {&"aepfel": 2, &"zitronen": 2}
		_game.orders[0].lane = 1
	# Ohne Personal kennt noch niemand die Wege zu Fuß.
	_game.crew._grid.scan(_game.hall.floor_rect())
	for i in 60:
		await physics_frame
	print("Auftrag: %s" % [_game.orders.map(func(order: Order) -> String: return "#%d WA %d %s" % [order.number, order.lane + 1, order.lines])])
	var begun := 0
	var earned: int = _game.progress.stat(&"earned")
	for number in range(1, wanted + 1):
		while _frame < begun + LIMIT and _game.progress.stat(&"shipped") < number:
			_frame += 1
			_watch_times()
			if _frame % 60 == 0:
				_order_goods()
			_play()
			await _note()
			await physics_frame
		print("AUFTRAG %d: %.0f s, verdient %d" % [number, (_frame - begun) / 60.0, _game.progress.stat(&"earned") - earned])
		begun = _frame
		earned = _game.progress.stat(&"earned")
	_release()
	for i in 90:
		await physics_frame
	await _note(true)
	var done := _game.progress.stat(&"shipped") >= wanted
	print("%s nach %d s, Konto %s" % ["VERLADEN" if done else "NICHT GESCHAFFT", _frame / 60, Ui.euro(_game.money)])
	if not done:
		var where: Node3D = _player.vehicle if _player.vehicle else _player
		print("steht bei %s, Drehung %.2f, Ziel %s, Weg %s, Anlauf fertig: %s" % [where.global_position, where.global_rotation.y, _goal, _path, _lined_up])
		_tell_around()
	quit(0 if done else 1)


## Woran die Figur anstößt, damit man sieht, ob das Spiel sie einsperrt oder nur der Bot nicht weiterweiß.
func _tell_around() -> void:
	print("  Blick %.2f, Versuche %s" % [_player.rig.yaw, [_stuck, _aside, _tight, _idle, _held]])
	print("  Bedenkzeit %d, Taste %s, Hinweis %s %s" % [_think, _hud._waypoint._key.text if _hud._waypoint._key.visible else "-", _hud._prompt_text.text if _hud._prompt.visible else "-", _strong()])
	var mover: PhysicsBody3D = _player.vehicle if _player.vehicle else _player
	# Knapp über dem Boden, sonst stößt jede Richtung an ihn.
	var from := mover.global_transform.translated(Vector3.UP * 0.05)
	for i in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8)
		var hit := KinematicCollision3D.new()
		if mover.test_move(from, way, hit):
			var body := hit.get_collider() as Node3D
			print("  Richtung %s: nach %.2f m %s" % [way.snappedf(0.1), hit.get_travel().length(), "%s (%s) %s" % [body.name, body.get_class(), body.global_position] if body else "?"])
		else:
			print("  Richtung %s: frei" % way.snappedf(0.1))


## Was gerade angezeigt wird, in einer Zeile; neue Zeilen kommen ins Protokoll und ins Bild.
func _note(always := false) -> void:
	var way := _hud._waypoint
	var step := way.step()
	var line := "auf %s | Weg: %s" % [_player.vehicle.title if _player.vehicle else "Füßen", "-" if step.is_empty() else "[%s%s%s] %s%s (%s)" % [
			step.sign, step.good, " " + way._key.text if way._key.visible else "", way._text.text, " grün" if step.get("ready", false) else "", step.text]]
	if _hud._prompt.visible:
		line += " | Hinweis: %s%s%s%s" % ["[%s] " % _hud._prompt_key.text if _hud._prompt_key.visible else "",
				"<%s> " % _hud._prompt_arrow.id if _hud._prompt_arrow.visible else "", _hud._prompt_text.text, "" if _strong() else " (grau)"]
	if line == _seen and not always:
		return
	_seen = line
	print("%5.1f s  %s" % [_frame / 60.0, line])
	if DisplayServer.get_name() == "headless" or _shots > 60:
		return
	await RenderingServer.frame_post_draw
	_shots += 1
	root.get_texture().get_image().save_png(_folder.path_join("%02d.png" % _shots))


## Schreibt mit, wie viel Zeit zwischen zwei Paletten lag und wie weit man den Abholer verfehlt hat.
func _watch_times() -> void:
	var now := _frame / 60.0
	for order in _game.orders:
		if _promised.has(order.number):
			continue
		if order.quirk(&"paar"):
			_promised[order.number] = {"twin": order.quirk(&"paar").twin}
		elif order.quirk(&"fenster"):
			_promised[order.number] = {"opens": now + order.quirk(&"fenster").wait}
	for number: int in _promised:
		if _loaded.has(number) or _game.orders.any(func(order: Order) -> bool: return order.number == number):
			continue
		_loaded[number] = now
		var promise: Dictionary = _promised[number]
		if promise.has("opens"):
			print("ZEIT fenster %.1f" % (now - promise.opens))
		elif _loaded.has(promise.twin):
			print("ZEIT paar %.1f" % (now - _loaded[promise.twin]))
		elif _ready_made:
			_park(promise.twin)


## Die zweite Palette steht schon fertig zwischen den Toren.
func _park(number: int) -> void:
	for order in _game.orders:
		if order.number == number:
			_parked = Pallet.new()
			_game.add_child(_parked)
			_parked.global_position = Vector3(15.0, 0.0, -8.0)
			for good: StringName in order.lines:
				for i in order.lines[good]:
					_parked.add_crate(good)


## Wie der Einkäufer im Spiel, nur von Hand: was die offenen Aufträge brauchen und eine halbe Palette dazu.
func _order_goods() -> void:
	if _game.progress.count(&"einkaeufer"):
		return
	var there := _game.stock()
	for good: StringName in Goods.CATALOG:
		var wanted := Game.DELIVERY_CRATES / 2
		for order in _game.orders:
			wanted += order.lines.get(good, 0)
		if there.get(good, 0) + _game.crates_coming(good) < wanted and _game.money >= _game.delivery_price(good) and _game._free_inbound_slot() >= 0:
			_game.order_goods(good)


func _strong() -> bool:
	return _hud._prompt.visible and _hud._prompt_key.visible and _hud._prompt_key.strong


func _play() -> void:
	if _press > 0:
		_press -= 1
		if _press == 0:
			_release()
		return
	var step := _hud._waypoint.step()
	if step.is_empty() or not (step.at as Vector3).is_finite():
		_move(&"")
		return
	var asked := "%s %s" % [step.sign, step.good]
	if asked != _asked:
		_asked = asked
		_think = roundi(_type[0] * 60.0)
	if _think > 0:
		_think -= 1
		_move(&"brake" if _player.vehicle and absf(_player.vehicle.speed) > 0.05 else &"")
		return
	if is_instance_valid(_parked):
		if _player.vehicle and _player.vehicle.load_pallet == _parked:
			_parked = null
		elif _player.vehicle:
			step = {"at": _parked.global_position, "sign": &"palette", "good": &""}
	if step.at != _goal:
		_goal = step.at
		_path = PackedVector3Array()
		_lined_up = false
		_at_gate = false
	if _player.vehicle:
		_drive(step)
	else:
		_walk(step)


func _walk(step: Dictionary) -> void:
	var to: Vector3 = step.at - _player.global_position
	to.y = 0.0
	# Greifen, sobald man davor steht, hinsieht und eine Taste leuchtet.
	if to.length() < 2.7:
		# Zeigt das Bild etwas anderes als gesucht, hebt und senkt er den Blick: Die Kisten liegen über dem BT.
		_look_to(step.at + Vector3.UP * (0.4 if _means(step) else 0.4 + 0.2 * (_frame / 30 % 6)))
		if _strong() and _means(step) and _frame % 20 == 0:
			_move(&"")
			_tap(_hud._prompt_key.text, 3)
			return
	# Nah dran, aber im Blick liegt etwas anderes: ein paar Schritte zur Seite, wie man es selbst täte.
	if to.length() < 1.3:
		_idle += 1
		var swing := _idle % 160 > 80
		_move(&"back" if swing else &"", (&"left" if _idle % 320 > 160 else &"right") if swing else &"")
		return
	_idle = 0
	var next := _next_point(step.at)
	if to.length() >= 2.7:
		_look_to(next + Vector3.UP * 1.2)
	var way := next - _player.global_position
	var off := wrapf(atan2(-way.x, -way.z) - _player.rig.yaw, -PI, PI)
	# Steht etwas im Weg, das der Wegeplan nicht kennt (das eigene Fahrzeug): seitlich vorbei.
	_stuck = _stuck + 1 if _player.global_position.distance_to(_last) < 0.01 else maxi(_stuck - 1, 0)
	_last = _player.global_position
	# Hilft das nicht, einen Schritt zurück: Zwischen Fahrzeug und Pfosten kommt man nur so wieder heraus.
	if _stuck > 40:
		_stuck = 0
		_tight = _tight + 1 if _frame - _wedged < 300 + 40 * _tight else 0
		# Jedes Mal weiter, sonst pendelt er ewig vor demselben Hindernis hin und her.
		_aside = 60 + 30 * mini(_tight, 8)
		_wedged = _frame
		_side = &"left" if _side == &"right" else &"right"
	_aside -= 1
	if _aside > 0 and _tight >= 2:
		_move(&"back", _side)
		return
	_move(&"forward" if absf(off) < 0.5 else &"", _side if _aside > 0 else &"")


## Gilt der Hinweis unten dem Ding, zu dem der Wegweiser schickt? Wer daneben steht, sieht den der Nachbarpalette.
func _means(step: Dictionary) -> bool:
	var text := _hud._prompt_text.text
	var wanted := "E  %s abstellen   ·   %s%s" if step.sign == &"abstellen" else "E  %s zurücknehmen   ·   %s%s" if step.get("wrong", false) else "E  %s nehmen   ·   %s%s" if step.good != &"" else "E  %s fahren"
	# Derselbe Satz, den das Spiel schreibt, in der eingestellten Sprache; ohne Taste und ohne das, was dahinter steht.
	var words := tr(wanted).trim_prefix("E  ").get_slice("   ·   ", 0)
	if step.good != &"":
		return words % Goods.title(step.good) in text
	return Array(words.split("%s", false)).all(func(part: String) -> bool: return part in text)


## Kommt der Abholer gleich? Dann lohnt es, am Tor stehen zu bleiben.
func _is_early() -> bool:
	var order: Order = Guide.own_work(_game).get("order")
	var window := order.quirk(&"fenster") if order else null
	return window != null and window.wait > 0.0 and window.wait < PATIENCE


func _drive(step: Dictionary) -> void:
	var vehicle := _player.vehicle
	# Der Wegweiser sagt: absteigen.
	if _hud._waypoint._key.visible:
		if absf(vehicle.speed) > 0.2:
			_move(&"brake")
		else:
			_tap(_hud._waypoint._key.text, 3)
		return
	# Fertig gepackt und unterwegs zum Tor: An der Palettenausgabe nichts mehr auf- oder absetzen.
	if _strong() and (step.sign != &"verladen" or step.get("ready", false)):
		if absf(vehicle.speed) > 0.05 or step.sign == &"verladen" and _is_early():
			_move(&"brake")
		else:
			_tap(_hud._prompt_key.text, 45)
		return
	var fork: bool = step.sign in [&"palette", &"verladen"]
	if not fork:
		_steer_to(_next_point(step.at), false)
		return
	# Mit der Gabel voran: südlich davon Anlauf nehmen, dann gerade zurück.
	var start: Vector3 = step.at + Vector3(0, 0, 9.0)
	if not _lined_up:
		var near := vehicle.global_position.distance_to(start)
		var straight := absf(wrapf(vehicle.global_rotation.y - PI, -PI, PI))
		_lined_up = near < 2.5 and straight < 0.6 or vehicle.global_position.z > start.z - 2.0 and absf(vehicle.global_position.x - start.x) < 1.2 and straight < 0.5
		if not _lined_up:
			var gate: Vector3 = step.at + Vector3(0, 0, 4.0)
			# Schief angekommen: noch eine Runde.
			if _at_gate and near < 1.8 and straight > 1.0:
				_at_gate = false
			_at_gate = _at_gate or vehicle.global_position.distance_to(gate) < 2.0
			_steer_to(_next_point(start if _at_gate else gate), false)
			return
	var at := vehicle.global_position
	_steer_to(Vector3(step.at.x, 0, maxf(at.z - 3.0, step.at.z - 2.0)), true)


## Zu Fuß auch um die abgestellten Fahrzeuge herum: Der Wegeplan kennt sie nicht, und zwischen Ware und BT ist
## es manchmal zu eng zum Durchgehen.
func _path_around(from: Vector3, to: Vector3) -> PackedVector3Array:
	var plan: WalkGrid = _game.crew._grid
	var blocked: Array[Vector2i] = []
	for vehicle: Vehicle in get_nodes_in_group("vehicles"):
		var middle := plan._cell(vehicle.global_position)
		for x in range(-4, 5):
			for y in range(-4, 5):
				var cell := middle + Vector2i(x, y)
				var local := vehicle.to_local(plan._place(cell)).abs()
				if local.x < 0.75 and local.z < 1.5 and plan._grid.is_in_boundsv(cell) and not plan._grid.is_point_solid(cell):
					plan._grid.set_point_solid(cell, true)
					blocked.append(cell)
	var result := plan.path(from, to)
	for cell in blocked:
		plan._grid.set_point_solid(cell, false)
	return result if not result.is_empty() else plan.path(from, to)


## Der nächste Punkt auf dem Weg um Regale und Säulen.
func _next_point(to: Vector3) -> Vector3:
	var from := _player.vehicle.global_position if _player.vehicle else _player.global_position
	if _path.is_empty() or _frame % 60 == 0 or _path[-1].distance_to(Vector3(to.x, _path[-1].y, to.z)) > 1.5:
		_path = _game.crew._grid.path(from, to) if _player.vehicle else _path_around(from, to)
	var near := 1.6 if _player.vehicle else 0.5
	while _path.size() > 1 and Vector2(_path[0].x - from.x, _path[0].z - from.z).length() < near:
		_path.remove_at(0)
	return _path[0] if not _path.is_empty() else to


func _steer_to(point: Vector3, back: bool) -> void:
	var vehicle := _player.vehicle
	_stuck = _stuck + 1 if vehicle.global_position.distance_to(_last) < 0.004 else 0
	_last = vehicle.global_position
	var way := point - vehicle.global_position
	var nose := vehicle.global_basis.z if back else -vehicle.global_basis.z
	var off := wrapf(atan2(way.x, way.z) - atan2(nose.x, nose.z), -PI, PI)
	# Festgefahren oder das Ziel liegt hinter einem: ein Stück in die andere Richtung.
	# Angestoßen: der Reihe nach probieren, was man am Steuer auch probierte.
	if _stuck > 40:
		_aside = 110
		_stuck = 0
		_try += 1
	_aside -= 1
	if _aside > 0:
		var ways: Array = TRIES[_try % TRIES.size()]
		_move(ways[0], ways[1])
		return
	var other := not back and absf(off) > 2.0
	var turn := &"left" if off > 0.0 else &"right"
	if back != other:
		turn = &"right" if off > 0.0 else &"left"
	var fast: bool = absf(vehicle.speed) > ((0.9 if back or absf(off) > 0.3 else 1.8) if _gentle else 1.3 if back or absf(off) > 0.5 else _type[1])
	_move(&"" if fast else &"back" if back != other else &"forward", turn if absf(off) > 0.06 else &"")
	_look_to(vehicle.global_position + vehicle.global_basis.z * (5.0 if back else -5.0) + Vector3.UP * 0.8)


func _look_to(at: Vector3) -> void:
	var way := at - _player.rig.camera.global_position
	var yaw := wrapf(atan2(-way.x, -way.z) - _player.rig.yaw, -PI, PI)
	var pitch := atan2(way.y, Vector2(way.x, way.z).length()) - _player.rig.pitch
	if _pad:
		_axis(JOY_AXIS_RIGHT_X, _stick(-yaw))
		_axis(JOY_AXIS_RIGHT_Y, _stick(-pitch))
	else:
		_player.look(Vector2(-yaw, -pitch) * 0.12 / Player.MOUSE_SENSITIVITY)


func _stick(off: float) -> float:
	return 0.0 if absf(off) < 0.03 else signf(off) * clampf(0.3 + absf(off), 0.0, 1.0)


func _move(way: StringName, turn := &"") -> void:
	# Mit zerbrechlicher Ladung rollt man aus, statt zu bremsen.
	if _gentle and way == &"brake" and absf(_player.vehicle.speed) > 0.5:
		way = &""
	if _pad:
		var drives := _player.vehicle != null
		_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0 if drives and way == &"forward" else 0.0)
		_axis(JOY_AXIS_TRIGGER_LEFT, 1.0 if drives and way == &"back" else 0.0)
		_axis(JOY_AXIS_LEFT_Y, -1.0 if not drives and way == &"forward" else 0.0)
		_axis(JOY_AXIS_LEFT_X, -1.0 if turn == &"left" else 1.0 if turn == &"right" else 0.0)
		_button(JOY_BUTTON_A, way == &"brake")
		return
	for id: StringName in WAYS:
		_key(WAYS[id], id == way or id == turn)


## Drückt, was auf der Tastenkappe steht.
func _tap(cap: String, frames: int) -> void:
	_release()
	_press = frames
	if _pad:
		_button(PAD_KEYS[cap], true)
	else:
		_key(OS.find_keycode_from_string(cap), true)
	print("%5.1f s      drückt %s" % [_frame / 60.0, cap])


func _release() -> void:
	for key: Key in _held.keys().filter(func(id: Variant) -> bool: return not id is String):
		_key(key, false)
	for id: String in _held.keys().filter(func(id: Variant) -> bool: return id is String):
		_button(int(id), false)
	for axis: JoyAxis in _axes.keys():
		_axis(axis, 0.0)


func _key(key: Key, pressed: bool) -> void:
	if _held.get(key, false) == pressed:
		return
	_held[key] = pressed
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _button(button: int, pressed: bool) -> void:
	if _held.get(str(button), false) == pressed:
		return
	_held[str(button)] = pressed
	var event := InputEventJoypadButton.new()
	event.button_index = button as JoyButton
	event.pressed = pressed
	Input.parse_input_event(event)


func _axis(axis: JoyAxis, value: float) -> void:
	if is_equal_approx(_axes.get(axis, 0.0), value):
		return
	_axes[axis] = value
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
