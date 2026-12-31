extends SceneTree
## Spielt den ersten Auftrag eines neuen Lagers ganz durch und richtet sich dabei nur nach den Anzeigen: Es läuft und fährt dorthin,
## wohin der Wegweiser zeigt, und drückt die Taste, die im Bild steht. Kommt es nicht an, stimmt ein Hinweis nicht.
## Alles geht über Eingabeereignisse, nur der Mausblick der Tastatur ruft Player.look auf, damit die Maus frei bleibt.
##   godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 -s res://tools/play_first_order.gd -- <Ordner> [pad] [ohne] [fest] [regal] [en]
## ruf=1 bis 3 gibt den Ausbau „Ameise auf Ruf“ in dieser Stufe mit; wer zu Fuß weit von der Ameise weg ist, ruft ihn dann.
## „ohne“ schaltet die Bedienhilfen ab, „fest“ nimmt immer denselben Auftrag, damit sich Zeiten vergleichen lassen.
## Hinten anhängen: auftraege=5 spielt mehrere nacheinander und nennt je Auftrag Dauer und Verdienst, saat=3 wählt die Aufträge,
## besonders lässt alle Besonderheiten aus variety.gd vorkommen und nennt, was davon gelang,
## typ=ruhig|normal|geuebt schaut vor jedem Schritt und fährt wie dieser Spielertyp (siehe TYPES), tag=zwilling
## beginnt mit diesem Tag aus variety.gd. Zu Doppelfuhre und Abholfenster nennt er die Zeiten, auch wenn sie misslingen.
## vorgepackt stellt die zweite Palette einer Doppelfuhre fertig neben das Tor.
## sanft fährt langsamer und lässt ausrollen, wie mit zerbrechlicher Ladung.
## regal beginnt mit Regalware, obst spielt nur Obst, vierer nimmt dabei vier Kisten je Griff, ruf=2 ruft die Ameise.
## Mit --headless ohne Bilder, nur das Protokoll. Endet mit 0, wenn der Auftrag verladen ist.

const TRIES := [[&"forward", &""], [&"forward", &"left"], [&"forward", &"right"], [&"back", &""], [&"back", &"left"], [&"back", &"right"]]
## So viele Bilder je Auftrag höchstens.
const LIMIT := 60 * 60 * 6
## Angenommen: Sekunden zum Umschauen vor jedem neuen Schritt und Höchsttempo in m/s. So kommen die Zeiten je
## Auftrag in die Nähe von CurveModel.PLAYERS.
const TYPES := {"ruhig": [4.0, 1.8], "normal": [1.8, 2.4], "geuebt": [0.3, 3.0]}
## So lange wartet er am Tor auf den Abholer.
const PATIENCE := 30.0
const PAD_KEYS := {"X": JOY_BUTTON_X, "RB": JOY_BUTTON_RIGHT_SHOULDER, "LB": JOY_BUTTON_LEFT_SHOULDER, "A": JOY_BUTTON_A, "Q": JOY_BUTTON_DPAD_LEFT, "↑": JOY_BUTTON_DPAD_UP}
const WAYS := {&"forward": KEY_W, &"back": KEY_S, &"left": KEY_A, &"right": KEY_D, &"brake": KEY_SPACE}

var _game: Game
var _seed := 0
var _call := 0
var _player: Player
var _hud: Hud
var _folder := ""
var _pad := false
var _gentle := false
var _type: Array = [0.0, 3.0]
var _think := 0
var _asked := ""
var _asked_before := ""
## Das Maß, in dem gerade rangiert wird: +z zeigt dorthin, wo das Fahrzeug Anlauf nimmt.
var _bay := Hall.DOCKS
var _bay_for := []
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
var _most := 60
## Zurücksetzen auf die Gabelseite: erst Anlauf nehmen, dann rückwärts.
var _lined_up := false
var _at_gate := false
var _goal := Vector3.INF
var _path := PackedVector3Array()
var _stuck := 0
var _rest := Vector3.INF
var _rested := 0
var _since := 0
var _bound := Vector3.INF
var _last := Vector3.ZERO
var _press := 0
## Siehe _once().
var _known := {}
var _aside := 0
## So viele Bilder wendet er noch, der laufende Zug und seine Richtung.
var _swing := 0
var _leg := 0
var _leg_back := false
var _corner := Vector3.INF
const GROWN_COLUMNS: Array[float] = [-21.76, -18.88, -16.0, -13.12, -10.24, -7.36, 10.24, 13.12, 16.0, 18.88, 21.76]
var _turning := 0.0
var _end := 1.0
var _slow := 0
var _cornered := 0
var _escape := 0
var _bend := -0.9
var _try := -1
var _idle := 0
var _side := &"right"
## Wann man zuletzt festhing und wie oft kurz hintereinander.
var _wedged_at := -1000
var _tight := 0
## So lange läuft er schon zu seinem Platz an der Palette. Steht der BT dicht am Regal, kommt er dort nie an.
var _approach := 0
var _tries := 0
var _wait := 0
var _from_side := 1.0
var _blocked := 0
## So oft festgehangen, seit es zuletzt weiterging.
var _jammed := 0
var _wedged := 0
var _gets_on := 0
var _walked := 0.0
var _was := Vector3.INF
var _called := -600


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
		elif arg.begins_with("ruf="):
			_call = int(arg.get_slice("=", 1))
	_folder = args[0]
	_pad = "pad" in args
	_gentle = "sanft" in args
	_ready_made = "vorgepackt" in args
	Goods.only_fruit = "obst" in args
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
	for arg in args:
		if arg.begins_with("stufe="):
			_grow(int(arg.get_slice("=", 1)))
	if _call:
		_game.progress.owned[&"ruf"] = _call
	if "vierer" in args:
		_game.progress.owned[&"vierergriff"] = 1
		_game.progress.changed.emit()
	if "fest" in args:
		_game.orders.resize(1)
		_game.orders[0].lines = {&"aepfel": 2, &"zitronen": 2}
		_game.orders[0].lane = 1
	if "einstapel" in args:
		_game.hall.keep_aside(false)
	# Ohne Personal kennt noch niemand die Wege zu Fuß.
	_game.crew._grid.scan(Hall.room_rect())
	if "regal" in args:
		# Gleich mit Regalware anfangen, statt erst das Obst zu verladen. Die gibt es ab Gang 1, ohne ihn sucht er endlos.
		_game.progress.owned[&"gang"] = 1
		_game.open_bought()
		_game.fit_out_aisle()
		_game.orders.clear()
		_game._order_count = Balance.FRUIT_FIRST
		while _game.orders.is_empty() or not _game.orders[0].is_stacked():
			_game.orders.clear()
			_game._new_order()
	for i in 60:
		await physics_frame
	print("Auftrag: %s" % [_game.orders.map(func(order: Order) -> String: return "#%d WA %d %s" % [order.number, order.lane + 1, order.lines])])
	var begun := 0
	var shipped: int = _game.progress.stat(&"shipped")
	var earned: int = _game.progress.stat(&"earned")
	for number in range(1, wanted + 1):
		if "regal" in args or "obst" in args:
			_only("regal" in args)
		while _frame < begun + LIMIT and _game.progress.stat(&"shipped") < shipped + number:
			_frame += 1
			_watch_times()
			if not _player.vehicle and _was.is_finite() and _was.distance_to(_player.global_position) < 0.5:
				_walked += _was.distance_to(_player.global_position)
			_was = _player.global_position
			if _frame % 60 == 0:
				_order_goods()
			_play()
			await _note()
			await physics_frame
		print("AUFTRAG %d: %.0f s, %.0f m zu Fuß, verdient %d" % [number, (_frame - begun) / 60.0, _walked, _game.progress.stat(&"earned") - earned])
		begun = _frame
		_walked = 0.0
		earned = _game.progress.stat(&"earned")
	_release()
	for i in 90:
		await physics_frame
	await _note(true)
	var done := _game.progress.stat(&"shipped") >= wanted
	print("%s nach %d s, Konto %s" % ["VERLADEN" if done else "NICHT GESCHAFFT", _frame / 60, Ui.euro(_game.money)])
	if not done:
		var where: Node3D = _player.vehicle if _player.vehicle else _player
		for way: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
			var hit := KinematicCollision3D.new()
			if _player.test_move(_player.global_transform, way * 0.3, hit):
				print("  %s versperrt: %s bei %s, Berührung %s, Richtung %s, Tiefe %.4f, %s" % [way, hit.get_collider(), (hit.get_collider() as Node3D).global_position, hit.get_position(), hit.get_normal(), hit.get_depth(), hit.get_travel()])
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _player._shape.shape
		query.transform = _player._shape.global_transform
		query.collision_mask = _player.collision_mask
		for hit: Dictionary in _player.get_world_3d().direct_space_state.intersect_shape(query, 8):
			print("  steckt in %s bei %s, Form %s" % [hit.collider, hit.collider.global_position, hit.shape])
		print("  Tasten %s, Versuche %d, blockiert %d, warten %d, trägt %s, Griff %s" % [_held, _tries, _blocked, _wait, _player.carried.size(), _player.has_control()])
		for each: Node3D in get_nodes_in_group("vehicles"):
			print("  %s bei %s, Drehung %.2f" % [each.name, each.global_position, each.global_rotation.y])
		print("steht bei %s, Drehung %.2f, Ziel %s, Weg %s, Anlauf fertig: %s" % [where.global_position, where.global_rotation.y, _goal, _path, _lined_up])
		_tell_around()
	quit(0 if done else 1)


## Ersetzt offene Aufträge der anderen Art, damit sich Obst und Regalware vergleichen lassen.
func _only(shelves: bool) -> void:
	for i in _game.orders.size():
		while _game.orders[i].is_stacked() != shelves:
			_game.orders[i] = Order.random(_game.orders[i].number + Balance.FRUIT_FIRST, _game.rng, &"", _game._packs_there(_game.stock()))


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
	if DisplayServer.get_name() == "headless" or _shots >= _most:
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
	if step.get("key", "") == "Tab" and not _game.is_on_the_way(step.good):
		# Bestellt wird sonst mit einem Klick in der Planung.
		print("%5.1f s      bestellt %s" % [_frame / 60.0, step.good])
		_game.order_goods(step.good)
	if step.get("key", "") == "put_down" and _player.carried:
		print("%5.1f s      stellt ab" % (_frame / 60.0))
		_tap("LB" if _pad else "F", 20)
		return
	if step.get("note", "") == "umstapeln" and "wieder nehmen" in _player.prompt():
		print("%5.1f s      stapelt um" % [_frame / 60.0])
		_tap("Q", 3)
		return
	if step.is_empty() or not (step.at as Vector3).is_finite():
		_move(&"")
		return
	var asked := "%s %s" % [step.sign, step.good]
	# Nehmen und Ablegen wechseln sich ab: Im Takt schaut man nicht vor jedem Griff neu.
	if asked != _asked and asked != _asked_before:
		_think = roundi(_type[0] * 60.0)
	if asked != _asked:
		_asked_before = _asked
		_asked = asked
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


## Stufe 3 fährt von selbst mit, davor muss man rufen.
func _wants_jack() -> bool:
	var summon := _game.summon
	return _call in [1, 2] and summon.jack != null and summon.jack.load_pallet != null and summon.state == Summon.STANDS and _frame > _called + 300 \
			and summon.jack.load_point().distance_to(_player.global_position) > 5.0


## Ein gewachsenes Lager ohne Personal, wie man es auf dieser Stufe hat: größere Halle, Regalreihen, voller Tragegurt.
func _grow(level: int) -> void:
	for group: String in ["stores", "pallets", "vehicles", "lying"]:
		for node in get_nodes_in_group(group):
			node.free()
	Goods.level = level
	var goods := Goods.listed().filter(Goods.is_pack)
	var fruit := Goods.listed().filter(func(good: StringName) -> bool: return not Goods.is_pack(good))
	var floors := []
	for x: float in GROWN_COLUMNS:
		var row := []
		for i in Store.PER_LEVEL:
			var crates: Array[StringName] = []
			var good: StringName = fruit[(floors.size() + i) % fruit.size()]
			crates.resize(Goods.per_pallet(good))
			crates.fill(good)
			row.append(crates)
		floors.append([Transform3D(Basis.IDENTITY, Vector3(x, 0, -5)), row])
	var racks := []
	for z: float in [1.0, 8.0, 15.0]:
		for x: float in GROWN_COLUMNS:
			var slots := []
			for i in 9:
				var crates: Array[StringName] = []
				var good: StringName = goods[(racks.size() * 3 + i) % goods.size()]
				crates.resize(Goods.per_pallet(good))
				crates.fill(good)
				slots.append(crates)
			racks.append([Transform3D(Basis.IDENTITY, Vector3(x, 0, z)), slots])
	_game.orders.clear()
	_game.from_save({
		"version": Game.SAVE_VERSION, "pack": Repack.NOW, "time": Time.get_unix_time_from_system(), "money": 100000, "south": 22.0,
		"order_count": 20, "orders": [], "pallets": [], "racks": racks, "floors": floors, "trucks": [], "carried": [] as Array[StringName],
		"vehicles": [["BT", Transform3D(Basis.IDENTITY, Vector3(4, 0, -4)), null, false, []]],
		"progress": {"pack": Repack.NOW, "level": level, "owned": {&"tragen": 3}, "goal": Progress.GOALS.size(), "learned": {&"folge": 0.0},
				"stats": {&"shipped": 40, &"crates": 600, &"earned": 40000, &"own": 40, &"stored": 40, &"bought": 40}},
	})
	_player = _game.player
	for i in 2:
		_game._new_order()


func _walk(step: Dictionary) -> void:
	if _wants_jack():
		_called = _frame
		_tap("↑" if _pad else "C", 3)
		return
	if step.sign == &"abstellen" and not step.has("wrong") and _player.carried and Goods.is_pack(_player.carried.back()):
		_stack(step)
		return
	_tries = 0
	var to: Vector3 = step.at - _player.global_position
	to.y = 0.0
	# Greifen, sobald man davor steht, hinsieht und eine Taste leuchtet.
	if to.length() < 2.7:
		# Zeigt das Bild etwas anderes als gesucht, hebt und senkt er den Blick: Die Kisten liegen über der Ameise.
		_look_to(step.at + Vector3.UP * (0.4 if _means(step) else 0.4 + 0.2 * (_frame / 30 % 6)))
		if _strong() and _means(step) and _frame % 20 == 0:
			_move(&"")
			_tap(_hud._prompt_key.text, 3)
			return
	# Nah dran, aber im Blick liegt etwas anderes: ein paar Schritte zur Seite, wie man es selbst täte.
	if to.length() < 1.3:
		_corner = Vector3.INF
		_idle += 1
		var swing := _idle % 160 > 80
		_move(&"back" if swing else &"", (&"left" if _idle % 320 > 160 else &"right") if swing else &"")
		return
	_idle = 0
	_gets_on -= 1
	if _gets_on > 0 and (tr("%s fahren") % "Ameise" in _player.prompt() or tr("E  %s führen") % Words.inside("Hand-Ameise") in _player.prompt()):
		_gets_on = 0
		_tap("X" if _pad else "E", 3)
		return
	# Zweieinhalb Sekunden kaum vom Fleck: aus der Ecke zurück, mal links, mal rechts herum, und neu planen.
	if _escape > 0:
		_escape -= 1
		if _escape == 0:
			_path = PackedVector3Array()
		_look_to(_player.global_position - to.normalized().rotated(Vector3.UP, _bend) * 3.0 + Vector3.UP * 1.2)
		_move(&"forward")
		return
	if _corner.distance_to(_player.global_position) > 0.4:
		_corner = _player.global_position
		_cornered = _frame
	elif _frame - _cornered > 150:
		_corner = Vector3.INF
		_escape = 50
		_bend = -0.9 if _bend > 0.0 else 0.9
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
		# Nach ein paar Versuchen von vorn: In einer Nische führt Zurückweichen nur tiefer hinein.
		_tight = _tight + 1 if _frame - _wedged_at < 300 + 40 * _tight and _tight < 5 else 0
		# Jedes Mal weiter, sonst pendelt er ewig vor demselben Hindernis hin und her.
		_aside = 60 + 30 * mini(_tight, 8)
		_wedged_at = _frame
		_side = &"left" if _side == &"right" else &"right"
		_jammed += 1
		if _jammed % 4 == 0:
			# Zwischen Regal und Fahrzeug eingeklemmt: aufsteigen und damit weiter.
			_gets_on = 60
	_aside -= 1
	if _aside > 0 and _tight >= 2:
		_move(&"back", _side)
		return
	_move(&"forward" if absf(off) < 0.5 else &"", _side if _aside > 0 else &"")


## Regalware setzen: Der Plan sagt, wohin der nächste Griff gehört. Hinsehen, warten, bis die Vorschau dort gut steht,
## drücken. Verdeckt etwas den Platz, geht es auf eine andere Seite der Palette.
func _stack(step: Dictionary) -> void:
	var pallet: Pallet = null
	for vehicle: Vehicle in get_nodes_in_group("vehicles"):
		if vehicle.load_pallet and vehicle.load_pallet.global_position.distance_to(step.at) < 0.5:
			pallet = vehicle.load_pallet
	if pallet == null:
		return
	var good: StringName = _player.carried.back()
	var goal := _next_place(pallet, good)
	if goal == null:
		print("KEIN PLATZ für %s" % good)
		_move(&"")
		return
	# Erst da, wo man steht, dann von der anderen Seite.
	var here := (pallet.global_transform.affine_inverse() * _player.global_position).x
	if _tries == 0 and _wait == 0:
		_from_side = signf(here)
	var side := _from_side * (1.0 if _tries % 2 == 0 else -1.0)
	var stand := pallet.global_transform * Vector3(side * 1.2, 0, [0.0, 0.5, -0.5][_tries / 2 % 3])
	var away := stand - _player.global_position
	away.y = 0.0
	_approach = _approach + 1 if away.length() > 0.35 and _wait <= 0 else 0
	if _approach > 300:
		# Dann von hier aus, wenn es reicht, sonst von der nächsten Seite.
		_approach = 0
		if _player.global_position.distance_to(pallet.global_position) < 2.2:
			_wait = 1
		else:
			_tries += 1
	if away.length() > 0.35 and _wait <= 0:
		_look_to(_next_point(stand) + Vector3.UP * 1.2)
		var next := _next_point(stand) - _player.global_position
		var off := wrapf(atan2(-next.x, -next.z) - _player.rig.yaw, -PI, PI)
		_stuck = _stuck + 1 if _player.global_position.distance_to(_last) < 0.01 else maxi(_stuck - 1, 0)
		_last = _player.global_position
		if _stuck > 40:
			_stuck = 0
			_aside = 60
			_side = &"left" if _side == &"right" else &"right"
			_blocked += 1
			# Zweimal vergeblich: dann von der anderen Seite.
			_tries += int(_blocked % 2 == 0)
		_aside -= 1
		# Zwischen Fahrzeug und Palette kommt er vorwärts nicht hinaus: jedes dritte Mal erst zurück.
		var ahead := &"back" if _aside > 0 and _blocked % 3 == 0 else &"forward"
		_move(ahead if absf(off) < 0.5 else &"", _side if _aside > 0 else &"")
		return
	_wait += 1
	_move(&"")
	var aim := _gaze_at(pallet, goal)
	if aim.is_finite():
		_look_to(aim, _player.eye())
		# Erst urteilen, wenn der Blick ruht: Mit dem Stick dauert das länger als mit der Maus.
		_slow += 1
		if _turning > 0.04 and _slow < 180:
			_wait -= 1
	else:
		_wait += 10
	var ghost := _player.stacker
	if ghost.pallet == pallet and _wait > 6 and (ghost.piece.at.distance_to(goal.at) < 0.06 or _tries > 6) and (ghost.verdict.state == Stack.GOOD or (_state_of(pallet, goal) != Stack.GOOD or _tries > 12) and ghost.can_put()) and _strong():
		_wait = 0
		_slow = 0
		_tries = 0
		_tap(_hud._prompt_key.text, 3)
	elif _wait > 30:
		if ghost.piece:
			print("%5.1f s      sieht %s bei %s statt %s, Blick %s von %s: %s" % [_frame / 60.0, good, ghost.piece.at, goal.at, aim, pallet.to_local(_player.eye()), ghost.verdict])
		_wait = 0
		_slow = 0
		_tries += 1


## Wohin der nächste Griff gehört: in die tiefste Lücke, die ihn gut trägt und nach der auch der Rest noch passt.
func _next_place(pallet: Pallet, good: StringName) -> Stack.Piece:
	var stack := pallet.stack.copy() if pallet.stack else Stack.new()
	var order := Order.best_for(_game.orders, pallet, _player.carried)
	var lines: Dictionary = order.lines if order and order.is_stacked() else {}
	var count := mini(_player.carried.count(good), Stack.grip(good))
	return _once(&"platz", [pallet, stack.mark(), good, count, lines.hash()], func() -> Stack.Piece:
		var begun := stack.open_grip(good, count)
		return begun if begun else stack.place(good, count, 0, lines))


## Rechnet nur neu, wenn sich am Schlüssel etwas geändert hat. Sonst misst man bei den Bildzeiten den Bot statt des Spiels.
func _once(what: StringName, key: Array, answer: Callable) -> Variant:
	if not _known.has(what) or _known[what][0] != key:
		_known[what] = [key, answer.call()]
	return _known[what][1]


## Der Plan kennt manchmal nur noch einen wackligen Platz. Dann wartet man dort nicht auf Grün.
func _state_of(pallet: Pallet, goal: Stack.Piece) -> int:
	return (pallet.stack if pallet.stack else Stack.new()).check(goal).state


## Sucht mit dem Blick, bis die Vorschau dort läge, wie man es mit der Maus täte. INF, wenn der Platz verdeckt ist.
func _gaze_at(pallet: Pallet, goal: Stack.Piece) -> Vector3:
	var mark := pallet.stack.mark() if pallet.stack else 0
	return _once(&"blick", [pallet, mark, goal.at, _player.eye().snapped(Vector3.ONE * 0.01)], _search_gaze.bind(pallet, goal))


func _search_gaze(pallet: Pallet, goal: Stack.Piece) -> Vector3:
	var stack := pallet.stack if pallet.stack else Stack.new()
	var middle := pallet.global_transform * (goal.at + Vector3.UP * Pallet.SIZE.y)
	for up: float in [0.0, 0.15, 0.3, 0.45, 0.6, 0.8, 1.0, -0.2, -0.4]:
		for aside: float in [0.0, -0.15, 0.15, -0.3, 0.3]:
			var at := middle + Vector3(0, up, 0) + pallet.global_basis.z * aside
			var spot := Stacker.looked_at(pallet, _player.eye(), (at - _player.eye()).normalized())
			var there := Stacker._snapped(stack, goal, spot)
			if Vector2(there.x - goal.at.x, there.z - goal.at.z).length() < 0.03:
				return at
	return Vector3.INF


## Gilt der Hinweis unten dem Ding, zu dem der Wegweiser schickt? Wer daneben steht, sieht den der Nachbarpalette.
func _means(step: Dictionary) -> bool:
	var text := _hud._prompt_text.text
	# Beim Stapler nennt der Schritt die Ware, für die er gebraucht wird, der Hinweis aber das Fahrzeug.
	if step.sign == &"stapler":
		return tr("%s fahren") % tr("Gabelstapler") in text
	# An der Hand-Ameise geht man nur, dort heißt es „führen“.
	if step.sign == &"bt" and tr("E  %s führen").trim_prefix("E  ") % Words.inside("Hand-Ameise") in text:
		return true
	var wanted := "E  %s abstellen   ·   %s%s" if step.sign == &"abstellen" else "E  %s zurücknehmen   ·   %s%s" if step.get("wrong", false) else "E  %s nehmen   ·   %s%s" if step.good != &"" else "E  %s fahren"
	# An der eigenen Ware heißt es „zurücklegen“ statt „abstellen“.
	if step.sign == &"abstellen" and step.good != &"" and tr("E  %s zurücklegen").trim_prefix("E  ") % Goods.title(step.good) in text:
		return true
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
	# Eben eingelagert: Dieselbe Palette nimmt man nicht gleich wieder mit, wenn man eine leere will.
	if _strong() and vehicle.load_pallet == null and step.text == "Leere Palette aufnehmen" and tr("Leere Palette").to_lower() not in _hud._prompt_text.text.to_lower():
		_steer_to(_next_point(step.at), false)
		return
	# Eine leere Palette, die in einer Ausgabe stand, wollte man eben mitnehmen und nicht wieder hinstellen.
	# Ebenso eine angefangene, solange noch Ware zu holen ist, auch wenn er gerade vor einem Tor steht.
	var starting: bool = step.good != &"" and vehicle.load_pallet != null and (vehicle.load_pallet.crates.is_empty() or step.sign == &"")
	# Unterwegs an einer fremden Palette vorbei: Die nimmt niemand mit, nur die gesuchte.
	var foreign: bool = step.sign == &"palette" and vehicle.fork_task().do == &"pick" and vehicle.fork_task().pallet.global_position.distance_to(step.at) > 0.8
	# [W] heißt nur weiterfahren, das tut er ohnehin.
	var ahead: bool = _hud._prompt_key.text in ["W", "Gas"]
	if _strong() and not foreign and not starting and not ahead and (step.sign != &"verladen" or step.get("ready", false)):
		if absf(vehicle.speed) > 0.05 or step.sign == &"verladen" and _is_early():
			_move(&"brake")
		else:
			print("TASTE %s: %s | Schritt %s | Last %s Tor %s" % [_hud._prompt_key.text, _hud._prompt_text.text, step, vehicle.load_point().snappedf(0.01), Game.lane_at(vehicle.load_point())])
			_tap(_hud._prompt_key.text, 45)
		return
	var fork: bool = step.sign in [&"palette", &"verladen"]
	if not fork:
		_steer_to(_next_point(step.at), false)
		return
	# Mit der Gabel voran: vor den Toren (Osten) Anlauf nehmen, dann gerade zurück. Gerechnet im Maß der Tore, siehe Hall.DOCKS.
	# Eine Palette am Boden hat ihre eigene Richtung: Schräg steckt die Gabel nicht, sie schiebt sie nur weg.
	var place := [step.sign, step.at.snapped(Vector3.ONE * 0.1), vehicle.load_pallet == null]
	if place != _bay_for:
		_bay_for = place
		_bay = _bay_of(step)
	var goal: Vector3 = _bay.affine_inverse() * step.at
	var at: Vector3 = _bay.affine_inverse() * vehicle.global_position
	var run: float = _once(&"anlauf", [step.at.snapped(Vector3.ONE * 0.1), _frame / 300], _run_up.bind(goal))
	var start := goal + Vector3(0, 0, run)
	if not _lined_up:
		var near := at.distance_to(start)
		var straight := absf(wrapf(vehicle.global_rotation.y - _bay.basis.get_euler().y - PI, -PI, PI))
		_lined_up = near < 2.5 and straight < 0.6 or at.z - goal.z > 2.0 and absf(at.x - start.x) < 1.2 and straight < 0.3
		if not _lined_up:
			# Auf der Achse vor dem Tor angekommen: in Zügen vor und zurück drehen, bis die Gabel gerade darauf zeigt.
			var side := absf(at.x - goal.x)
			var away := at.z - goal.z
			var room := side < 1.2 and away > minf(3.0, run - 0.8) and away < run + 1.5
			_at_gate = room or _at_gate and side < 2.0 and away > 1.8 and away < run + 3.0
			if _at_gate:
				_turn_in_place(_bay.basis.get_euler().y + PI)
			else:
				_steer_to(_next_point(_bay * (goal + Vector3(0, 0, minf(run, 5.5)))), false)
			return
	_steer_to(_bay * Vector3(goal.x, 0, maxf(at.z - 3.0, goal.z - 2.0)), true)


## Wenden in Zügen: vor mit eingeschlagenem Lenkrad, zurück mit dem Gegeneinschlag. Stößt er an, wechselt er früher.
func _turn_in_place(to: float) -> void:
	var vehicle := _player.vehicle
	var off := wrapf(to - vehicle.global_rotation.y, -PI, PI)
	_stuck = _stuck + 1 if vehicle.global_position.distance_to(_last) < 0.004 else 0
	_last = vehicle.global_position
	if vehicle.walks:
		_go_to(vehicle.global_rotation.y + signf(off) * 1.4)
		return
	_leg += 1
	if _leg > 80 or _leg > 25 and _stuck > 12:
		_leg = 0
		_stuck = 0
		_leg_back = not _leg_back
	_move(&"back" if _leg_back else &"forward", &"left" if (off > 0.0) != _leg_back else &"right")


## Von wo die Gabel hinein muss: die Längsachse der Palette, von der Seite mit mehr Anlauf, bei Gleichstand der näheren.
func _bay_of(step: Dictionary) -> Transform3D:
	if step.sign != &"palette":
		return Hall.DOCKS
	var yaw := INF
	for pallet: Pallet in get_nodes_in_group("pallets"):
		if pallet.rack == null and pallet.global_position.distance_to(step.at) < 0.6:
			yaw = pallet.global_rotation.y
	for stack in _game.hall.empty_stacks():
		if stack.origin.distance_to(step.at) < 0.6:
			yaw = stack.basis.get_euler().y
	if yaw == INF:
		return Hall.DOCKS
	var best := Hall.DOCKS
	var most := -INF
	for turned: float in [0.0, PI]:
		_bay = Transform3D(Basis(Vector3.UP, yaw + turned), Vector3.ZERO)
		var goal: Vector3 = _bay.affine_inverse() * step.at
		var worth := minf(_run_up(goal), 6.0) - (_bay * (goal + Vector3(0, 0, 4))).distance_to(_player.global_position) * 0.1
		if worth > most:
			most = worth
			best = _bay
	return best


## So viel Anlauf ist davor Platz: 9 m auf freier Fläche, in einer Gasse bis kurz vor das nächste Regal.
## at im Maß der Tore.
func _run_up(at: Vector3) -> float:
	var free := 9.0
	for side: float in [-0.6, 0.0, 0.6]:
		var ray := PhysicsRayQueryParameters3D.create(_bay * Vector3(at.x + side, 0.5, at.z + 1.0), _bay * Vector3(at.x + side, 0.5, at.z + 11.0), Layers.SOLID)
		ray.exclude = [_player.vehicle.get_rid(), _player.vehicle.load_pallet.get_rid()] if _player.vehicle.load_pallet else [_player.vehicle.get_rid()]
		var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
		# Kollegen gehen aus dem Weg, wenn man kommt: Sie nehmen keinen Anlauf weg.
		while hit and hit.collider is CharacterBody3D:
			ray.exclude += [hit.rid]
			hit = _player.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit:
			free = minf(free, (_bay.affine_inverse() * (hit.position as Vector3)).z - at.z - 1.6)
	return maxf(free, 3.0)


## Zu Fuß auch um die abgestellten Fahrzeuge herum: Der Wegeplan kennt sie nicht, und zwischen Ware und Ameise ist
## es manchmal zu eng zum Durchgehen.
func _path_around(from: Vector3, to: Vector3) -> PackedVector3Array:
	var plan: WalkGrid = _game.crew._grid
	var blocked: Array[Vector2i] = []
	var wide := 0.5 if _player.vehicle else 0.0
	var things: Array = get_nodes_in_group("vehicles")
	# Auch um abgestellte Paletten fährt er herum; zu Fuß geht er bis an sie heran.
	if _player.vehicle:
		things += get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.rack == null and pallet.global_position.y < 0.5 and pallet != _player.vehicle.load_pallet)
	# In den Spalt hinter Doppelregalen geht niemand zum Greifen, solange es davor einen breiten Gang gibt.
	things += get_nodes_in_group("stores").filter(func(store: Store) -> bool: return store is Rack or _player.vehicle != null)
	for thing: Node3D in things:
		if thing == _player.vehicle:
			continue
		var half := Vector2(0.75, 1.5) if thing is Vehicle else Vector2(Store.LENGTH / 2, (thing as Store).depth() / 2 + (0.5 if thing is Rack else 0.0) - (wide if thing is Rack else 0.0)) if thing is Store else Vector2(0.7, 0.7)
		var middle := plan._cell(thing.global_position)
		for x in range(-6, 7):
			for y in range(-6, 7):
				var cell := middle + Vector2i(x, y)
				var local := thing.to_local(plan._place(cell)).abs()
				if local.x < half.x + wide and local.z < half.y + wide and plan._grid.is_in_boundsv(cell) and not plan._grid.is_point_solid(cell):
					plan._grid.set_point_solid(cell, true)
					blocked.append(cell)
	var result := plan.path(from, to)
	for cell in blocked:
		plan._grid.set_point_solid(cell, false)
	return result if not result.is_empty() else plan.path(from, to)


## Der nächste Punkt auf dem Weg um Regale und Säulen.
func _next_point(to: Vector3) -> Vector3:
	var from := _player.vehicle.global_position if _player.vehicle else _player.global_position
	# Zu Fuß lange am selben Ziel: Dann bleibt er bei seinem Weg, sonst kreist er um eine Reihe, die von beiden Seiten gleich weit ist.
	_since = _since + 1 if not _player.vehicle and to.distance_to(_bound) < 0.1 else 0
	_bound = to
	if _path.is_empty() or _frame % (300 if _since > 900 else 60) == 0 or _path[-1].distance_to(Vector3(to.x, _path[-1].y, to.z)) > 1.5:
		_path = _path_around(from, to)
	var near := 1.1 if _player.vehicle else 0.5
	while _path.size() > 1 and Vector2(_path[0].x - from.x, _path[0].z - from.z).length() < near:
		_path.remove_at(0)
	return _path[0] if not _path.is_empty() else to


var _other := false


func _steer_to(point: Vector3, back: bool) -> void:
	var vehicle := _player.vehicle
	_stuck = _stuck + 1 if vehicle.global_position.distance_to(_last) < 0.004 else 0
	_last = vehicle.global_position
	# Zittert er nur auf der Stelle, zählt das nach drei Sekunden auch als fest.
	if _rest.distance_to(_last) > 0.25:
		_rest = _last
		_rested = _frame
	elif _frame - _rested > 180:
		_rested = _frame
		_stuck = maxi(_stuck, 41)
	var way := point - vehicle.global_position
	var nose := vehicle.global_basis.z if back else -vehicle.global_basis.z
	var off := wrapf(atan2(way.x, way.z) - atan2(nose.x, nose.z), -PI, PI)
	# Festgefahren oder das Ziel liegt hinter einem: ein Stück in die andere Richtung.
	# Angestoßen: der Reihe nach probieren, was man am Steuer auch probierte.
	if _stuck > 40:
		# Kurz hintereinander wieder fest: jedes Mal weiter weg, sonst pendelt er vor demselben Hindernis.
		_tight = mini(_tight + 1, 12) if _frame - _wedged_at < 500 else 0
		_wedged_at = _frame
		_aside = 110 + 40 * maxi(_tight - 6, 0)
		_stuck = 0
		_try += 1
		_swing = 900 if absf(off) > 0.9 and _swing <= 0 and _tight < 6 else 0
	if vehicle.walks:
		_swing = 0
	# In einer Gasse hilft Geradeausfahren nicht, wenn das Ziel hinter einem liegt: wenden in mehreren Zügen.
	if _swing > 0:
		_swing -= 1
		_leg += 1
		if _leg > 75 or _leg > 15 and _stuck > 10:
			_leg = 0
			_stuck = 0
			_leg_back = not _leg_back
		_move(&"back" if _leg_back else &"forward", &"right" if (off > 0.0) == _leg_back else &"left")
		if absf(off) < 0.5:
			_swing = 0
			_aside = 0
		return
	_aside -= 1
	if _aside > 0:
		var ways: Array = TRIES[_try % TRIES.size()]
		_move(ways[0], ways[1])
		return
	if vehicle.walks:
		# Zu Fuß an der Deichsel: dorthin gehen, wohin es soll. Zeigt das Gerät falsch, erst seitlich herum.
		_go_to(vehicle.global_rotation.y + signf(off) * 1.4 if absf(off) > 1.0 else atan2(-way.x, -way.z))
		return
	# Einmal entschieden, bleibt er dabei: Sonst wechselt er an der Grenze ständig die Richtung.
	# Mit Last fährt er früher rückwärts: Zum Wenden ist im Obstgang wenig Platz.
	var other := not back and absf(off) > ((1.2 if _other else 1.6) if vehicle.load_pallet else 1.6 if _other else 2.2)
	_other = other
	var turn := &"left" if off > 0.0 else &"right"
	if back != other:
		turn = &"right" if off > 0.0 else &"left"
	var fast: bool = absf(vehicle.speed) > ((0.9 if back or absf(off) > 0.3 else 1.8) if _gentle else 1.3 if back or absf(off) > 0.5 else _type[1])
	_move(&"" if fast else &"back" if back != other else &"forward", turn if absf(off) > 0.06 else &"")
	_look_to(vehicle.global_position + vehicle.global_basis.z * (5.0 if back else -5.0) + Vector3.UP * 0.8)


func _go_to(yaw: float) -> void:
	var eye := _player.rig.camera.global_position
	_look_to(eye + Vector3(-sin(yaw), -0.2, -cos(yaw)) * 5.0, eye)
	_move(&"forward" if absf(wrapf(yaw - _player.rig.yaw, -PI, PI)) < 0.5 else &"")


func _look_to(at: Vector3, from := _player.rig.camera.global_position) -> void:
	var way := at - from
	var yaw := wrapf(atan2(-way.x, -way.z) - _player.rig.yaw, -PI, PI)
	var pitch := atan2(way.y, Vector2(way.x, way.z).length()) - _player.rig.pitch
	_turning = maxf(absf(yaw), absf(pitch))
	if _pad:
		_axis(JOY_AXIS_RIGHT_X, _stick(-yaw))
		_axis(JOY_AXIS_RIGHT_Y, _stick(-pitch))
	else:
		_player.look(Vector2(-yaw, -pitch) * 0.12 / Player.MOUSE_SENSITIVITY)


func _stick(off: float) -> float:
	return 0.0 if absf(off) < 0.03 else signf(off) * clampf(0.35 + absf(off) * 1.2, 0.0, 1.0)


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
