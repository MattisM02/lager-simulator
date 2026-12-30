extends "res://tools/play_day.gd"
## Spielt Stunden am Stück im echten Spiel: packt und verlädt selbst, bestellt nach, baut aus, stellt Personal ein,
## zieht um. Gekauft wird wie in tools/curve_model.gd, damit sich Rechnung und Spiel vergleichen lassen.
##   godot --headless --fixed-fps 60 --path . -s res://tools/play_long.gd -- <Ordner> stunden=4 typ=normal saat=1
## Echt gespielt: Gehen, Fahren, Packen, Verladen, Personal, Lieferungen, Geld. Nachgestellt: Einlagern (dauert so
## lange wie in PLAYERS angenommen, dann steht die Palette im Fach) und die Pausen zum Planen. Kundenanrufe bleiben aus.

const Model := preload("res://tools/curve_model.gd")
## Kommt er so viele Bilder nicht vom Fleck, zählt das als Hänger, und er geht zurück in den Hauptgang.
const STUCK := 60 * 30
const MAIN_WAY := Vector3(0, 0, 7)
## Nach so vielen Bildern an einem Auftrag räumt er seine Palette leer und fängt neu an.
const GIVE_UP := 60 * 300

var _means_of: Dictionary
## So viel länger als der Bot braucht ein Mensch, siehe gold=.
var _slower := 0.0
## Der goldene Auftrag ist vorbei, mehr will gold= nicht wissen.
var _gold_over := false
var _loading := {}
var _debug := 0.0
var _money_was := 0
var _out := ""
var _way := PackedStringArray()
var _count_shots := 0
var _shoot := []
var _pending := Callable()


func _shot(what: String, at: Vector3, to: Vector3) -> void:
	print("  WEG ", " ".join(_way))
	var vehicle := _player.vehicle
	if vehicle:
		print("  FAHRZEUG %s Drehung %.0f Tempo %.2f Last %s ausgerichtet %s am Tor %s eng %d Versuch %d Schwung %d Weg %s" % [vehicle.title, vehicle.global_rotation_degrees.y, vehicle.speed, vehicle.load_pallet != null, _lined_up, _at_gate, _tight, _try, _swing, _path])
	# Käme ein Mensch hier weg? In jede Richtung eine Sekunde, jedes Mal von derselben Stelle.
	var mover: Node3D = vehicle if vehicle else _player
	var home := mover.global_transform
	var turned := _player.rig.yaw
	for i in 8 if vehicle == null else 6:
		if vehicle:
			_move([&"forward", &"back"][i % 2], [&"", &"left", &"right"][i / 2])
		else:
			_player.rig.yaw = TAU * i / 8
			_move(&"forward")
		for k in 60:
			await physics_frame
		print("  BEFREIEN %d: %.2f m" % [i, mover.global_position.distance_to(home.origin)])
		_release()
		mover.global_transform = home
		mover.reset_physics_interpolation()
		if vehicle:
			vehicle.speed = 0.0
	_player.rig.yaw = turned
	if DisplayServer.get_name() == "headless":
		return
	_count_shots += 1
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 16
	camera.near = 0.05
	var mid := at.lerp(to, 0.5) if to.is_finite() and at.distance_to(to) < 14 else at
	camera.global_position = Vector3(mid.x, 4.2, mid.z)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	var before := root.get_camera_3d()
	camera.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(_out + "/%s_%.3f.png" % [what, _clock / 216000.0])
	RenderingServer.render_loop_enabled = false
	if before:
		before.make_current()
	camera.queue_free()
var _days_done := 0
var _off_since := 0
var _kind := &"normal"
var _clock := 0
var _seen_news := {}
var _extras := 0
var _pause := 0
var _fresh_start := false
## Sekunden mal Leute: da, beschäftigt, und ohne Auftrag, obwohl noch einer offen ist (dann fehlt Ware). Besondere und eilige Aufträge zählen nicht: Die lässt es dem Spieler.
var _crew_there := 0
var _crew_busy := 0
var _crew_waits := 0
var _begun := 0
var _sold_out := 0
var _hung := 0
var _lowered := 0
var _to_store := 1
var _owes := 0
var _stored := 0
var _stowed := 0
## "ab=1.6": beginnt mit dem Ausbau, den die Rechnung nach so vielen Stunden hat, und genug Geld. Er zieht dann nicht um.
var _from := 0.0
## "gerechnet": Packen und Einlagern dauern so lange wie in tools/curve_model.gd, statt dass er es wirklich tut.
## Halle, Personal, Lkw, Ware und Arbeitstage sind trotzdem die echten.
var _by_sum := false
var _hung_at := ""
## Der Auftrag, an dem er gerade packt.
var _doing: Order
var _moved_at := 0
var _held_before := 0
var _stood := Vector3.INF
var _shipped := 0
var _spans: Array[float] = []
var _earned := 0
var _mark := {}
var _rates: Array[float] = []


func _run() -> void:
	await process_frame
	var hours := 1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("stunden="):
			hours = float(arg.get_slice("=", 1))
		elif arg.begins_with("saat="):
			_seed = int(arg.get_slice("=", 1))
		elif arg == "gerechnet":
			_by_sum = true
		elif arg.begins_with("ab="):
			_from = float(arg.get_slice("=", 1))
		elif arg.begins_with("typ="):
			_kind = StringName(arg.get_slice("=", 1))
	_type = TYPES[_kind]
	_means_of = Model.PLAYERS[_kind]
	var start := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("laden="):
			_loading = str_to_var(FileAccess.get_file_as_string(arg.get_slice("=", 1)))
			_clock = _loading.clock
			_days_done = _loading.day - 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("debug="):
			_debug = float(arg.get_slice("=", 1))
	_out = OS.get_cmdline_user_args()[0]
	if DisplayServer.get_name() != "headless":
		RenderingServer.render_loop_enabled = false
	if _from > 0.0:
		var model := Model.new(_kind, _seed)
		model.run(_from)
		start = model.progress.to_save()
	await _open(start)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("klemme="):
			var here := arg.get_slice("=", 1).split_floats(",")
			for carry: bool in [false, true]:
				for i in 8:
					_player.carry([&"reis"] if carry else [])
					_player.global_position = Vector3(here[0], 0.01, here[1])
					_player.rig.yaw = TAU * i / 8
					for k in 20:
						await physics_frame
					var from := _player.global_position
					_move(&"forward")
					for k in 120:
						await physics_frame
					_release()
					print("KLEMME Ware %s Richtung %d: von %s nach %s" % [carry, i * 45, from, _player.global_position])
		if arg.begins_with("foto="):
			var spot := arg.get_slice("=", 1).split_floats(",")
			_way.append("Foto")
			await _shot("foto_%d_%d" % [spot[0], spot[1]], Vector3(spot[0], 0, spot[1]), Vector3.INF)
	if _from > 0.0:
		_game.money = 120000
	_game.golden.came.connect(func(job: Job) -> void:
		print("GOLD %.2f h Stufe %d, Tempo %.0f s: %d Paletten in %.0f s, Lohn %d" % [_clock / 216000.0, _game.progress.level, _game.progress.pallet_time,
				job.size, job.goal, _game.golden.pay_of(job)]))
	_game.golden.ended.connect(func(job: Job, coins: int) -> void:
		_gold_over = true
		print("GOLD %.2f h Ende: %d Münzen, übrig %.0f von %.0f s" % [_clock / 216000.0, coins, job.left, job.goal]))
	var pace := _game.progress.pallet_time
	var paced := 0
	# "gold=3": Nach so vielen gemerkten Paletten kommt ein goldener Auftrag, und solange er läuft, bummelt der Bot nicht.
	var until_gold := -1
	var gold_done := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("gold="):
			until_gold = int(arg.get_slice("=", 1))
	# Der Bot packt schneller als ein Mensch: Um so viel mehr läuft die Uhr, während er arbeitet. Verhältnis aus curve_model.
	_slower = float(_means_of.order) / float(Model.PLAYERS[&"bot"].order) - 1.0 if until_gold >= 0 else 0.0
	var gold_rest := 0
	while _clock < hours * 3600.0 * 60.0 and not (until_gold < 0 and _gold_over):
		_clock += 1
		if _game.progress.pallet_time != pace:
			pace = _game.progress.pallet_time
			print("TEMPO %.0f s je Palette gemerkt, %.0f s seit der letzten" % [pace, (_clock - paced) / 60.0])
			paced = _clock
			until_gold -= 1
			if until_gold == 0:
				_game.golden.call_in()
		var gold := _game.golden.job()
		if _pause == 0 and _slower > 0.0:
			_game._clock += _slower / 60.0
			if gold:
				_game.golden.tick(_slower / 60.0)
		elif gold:
			gold_rest += 1
		if gold and gold.staged.size() != gold_done:
			gold_done = gold.staged.size()
			print("GOLD %.0f s: %d von %d steht, von Hand %d, übrig %.0f s, davon Pause bisher %.0f s" % [_clock / 60.0, gold_done, gold.size,
					gold.staged.filter(func(order: Order) -> bool: return order.by_hand).size(), gold.left, gold_rest / 60.0])
			if gold_done > 0:
				var last: Order = gold.staged[-1]
				print("GOLD   %s, Aufwand %d, %d Packungen, gepackt in %.0f s" % [last.kind(), last.effort(), last.lines.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0), last.seconds])
		if _clock % 21600 == 0:
			var file := FileAccess.open(_out + "/stand_%.1f.txt" % (_clock / 216000.0), FileAccess.WRITE)
			file.store_string(var_to_str({"clock": _clock, "day": _game.day.number, "game": _game.to_save()}))
			file.close()
			print("STAND %.1f" % (_clock / 216000.0))
		if _debug and _clock % 6 == 0 and _player.vehicle and _clock > int(_debug * 216000.0) and _clock < int(_debug * 216000.0) + 900:
			var v := _player.vehicle
			print("D %.4f %s %s y %.0f v %.2f lined %s gate %s halt %s swing %d aside %d" % [_clock / 216000.0, _hud._waypoint.step().get("text"), v.global_position.snappedf(0.01), v.global_rotation_degrees.y, v.speed, _lined_up, _at_gate, _held.keys().filter(func(k: Variant) -> bool: return _held[k]), _swing, _aside])
		if _game.money > _money_was + 60:
			print("GELD %.3f h +%d, selbst verladen %d, alle %d, offene Aufträge mit mehreren Paletten %s" % [_clock / 216000.0, _game.money - _money_was, _game.progress.stat(&"own"), _game.progress.stat(&"shipped"),
					_game.jobs.list.map(func(job: Job) -> String: return "#%d %d/%d" % [job.number, job.staged.size(), job.size])])
		_money_was = _game.money
		if _clock % 60 == 0:
			var it: Node3D = _player.vehicle if _player.vehicle else _player
			_way.append("%.1f/%.1f/%.0f" % [it.global_position.x, it.global_position.z, it.global_rotation_degrees.y])
			_way = _way.slice(-60)
			if _debug and _clock % 300 == 0:
				var now := _hud._waypoint.step()
				print("SPUR %.4f %s nach %s | %s | verschoben %d" % [_clock / 216000.0, now.get("text"), now.get("at"), _way[-1], get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.rack == null).size()])
		if _clock % 60 == 0 and _game.day.is_working() and not _game.day.is_over():
			var there := _game.progress.count(&"personal")
			var busy := _game.orders.filter(func(order: Order) -> bool: return order.helper >= 0).size()
			_crew_there += there
			_crew_busy += busy
			var open := _game.orders.filter(func(order: Order) -> bool: return order.helper < 0 and order.quirks.is_empty() and order.rush <= 0.0).size()
			_crew_waits += mini(there - busy, open)
		_frame += 1
		if _shoot:
			var shoot := _shoot
			_shoot = []
			await _shot(shoot[0], shoot[1], shoot[2])
			_pending.call()
		if not _between_shifts():
			if _by_sum and not _game.day.is_over():
				_reckon()
			else:
				_turn()
		if _clock % 60 == 0 and _game.day.is_working():
			_order_goods()
			_shop()
			if _from == 0.0 and Model.wants_to_move(_game.progress) and _player.carried.is_empty():
				await _move_on()
		await physics_frame
	_release()
	print("FERTIG nach %.2f h: %d Hänger, %d s ohne Ware, %d Paletten heruntergeholt" % [_clock / 216000.0, _hung, _sold_out / 60, _lowered])
	quit()


## Ein neues Lager, mit dem Fortschritt vom letzten.
func _open(progress: Dictionary) -> void:
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	if progress:
		_game._saved = {"progress": progress, "day": {"number": _days_done + 1}}
	if _loading:
		_game._saved = _loading.game
	root.add_child(_game)
	_hud = _game.get_node("Hud")
	_game.rng.seed = _seed + _game.progress.site * 100
	if progress.is_empty() and _loading.is_empty():
		_game.progress.variety.start(_seed)
	var now := _game.progress
	now.goal_reached.connect(func(goal: Dictionary) -> void:
		if not goal.has("task") and not goal.has("fresh"):
			_new("ziel " + goal.text))
	now.leveled.connect(func(level: int) -> void: _new("stufe %d" % level))
	now.variety.appeared.connect(func(id: StringName) -> void: _new("besonders %s" % id))
	now.variety.grade_reached.connect(func(id: StringName, grade: int) -> void: _new("besonders %s Stufe %d" % [id, grade + 1]))
	now.variety.day_began.connect(func(id: StringName) -> void:
		if id != &"normal":
			_new("tag %s" % id))
	_extras = 0
	_begun = _clock
	_shipped = now.stat(&"own")
	_game.crew._grid.scan(Hall.room_rect())
	_mark = {"earned": now.stat(&"earned"), "own": now.stat(&"own"), "all": now.stat(&"shipped")}
	_game.day.rides = false
	_game.day.arrive()
	for i in 60:
		await physics_frame


## Zwischen Feierabend und Ansage: Er überspringt die Wege und zählt dafür die Zeit, die sein Spielertyp braucht.
## Falsch, solange gearbeitet wird; ausstempeln geht er wie jeder über die Wegweiser.
func _between_shifts() -> bool:
	var day := _game.day
	if day.is_working():
		if _off_since > 0:
			_key(KEY_ENTER, false)
			_release()
			var around := roundi(float(_means_of.around) * 60.0) - (_clock - _off_since)
			_clock += maxi(around, 0)
			_off_since = 0
			_days_done = day.number
			_begun = _clock
			_moved_at = _clock
			_goal = Vector3.INF
			print("  Rekorde %s, Stempel %s" % [_game.progress.variety.records, _game.progress.variety.stamps])
			print("TAG %d um %.3f h: %s" % [day.number, _clock / 216000.0, _game.progress.variety.today])
		return false
	if _off_since == 0:
		_off_since = _clock
		_tell()
		_release()
	if _hud._meeting.is_open:
		_key(KEY_ENTER, false)
		# Mal dies, mal das, wie jemand, der alles einmal sehen will.
		if _clock % 60 == 30:
			_hud._meeting._pick(day.number)
		if _clock % 60 == 0:
			_tap("E", 3)
	elif day.phase == Day.Phase.HOME:
		_key(KEY_ENTER, false)
		if _clock % 60 == 0:
			_tap("E", 3)
	else:
		_key(KEY_ENTER, true)
	if _clock - _off_since > GIVE_UP:
		print("TAG HÄNGT %.3f h in Abschnitt %d" % [_clock / 216000.0, day.phase])
		quit(1)
	return true


func _new(id: String) -> void:
	if not _seen_news.has(id):
		_seen_news[id] = true
		print("NEU %.3f %s" % [_clock / 216000.0, id])


## Ein Bild Arbeit: packen und fahren, zwischen zwei Aufträgen einlagern und planen.
func _turn() -> void:
	var own := _game.progress.stat(&"own")
	if own > _shipped:
		var span := (_clock - _begun) / 60.0
		_spans.append(span)
		if _doing:
			print("EIGEN %.3f h %s, Aufwand %d, %d Packungen, %.0f s, Kunde %s, Besonderes %d, Grundlohn %d" % [_clock / 216000.0, _doing.kind(), _doing.effort(),
					_doing.lines.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0), span, _doing.rare, _doing.quirks.size(), _doing.reward])
			_doing = null
		_shipped = own
		_fresh_start = true
		# Meist eine Palette je Auftrag; läuft der Wareneingang voll, räumt er ihn erst leer.
		_to_store = clampi(get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.brings_bonus()).size() - 4, 1, 8)
		var storing := _storing_time() * _to_store if _fresh() else 0.0
		var idle := float(_means_of.idle)
		# Unter der goldenen Uhr räumt niemand den Wareneingang leer. Umsehen und Laden bleibt; eingelagert wird erst, wenn Ware fehlt (unten).
		if _game.golden.job():
			_to_store = 0
			storing = 0.0
		_pause = roundi((storing + (span + storing) * idle / (1.0 - idle)) * 60.0)
		_release()
	if _pause > 0 and not _game.day.is_over():
		_pause -= 1
		_moved_at = _clock
		if _player.vehicle and absf(_player.vehicle.speed) > 0.05:
			_move(&"brake")
		else:
			_release()
		if _pause == 0:
			for i in _to_store:
				_store_one()
			_to_store = 1
			if _fresh_start:
				_begun = _clock
				_fresh_start = false
			_goal = Vector3.INF
		return
	var step := _hud._waypoint.step()
	if step.is_empty() or not (step.at as Vector3).is_finite():
		_sold_out += 1
		# Es fehlt Ware: Solange der Wareneingang voll steht, kommt keine. Also einlagern statt warten.
		if _fresh():
			_pause = roundi(_storing_time() * 60.0)
	elif step.sign == &"stapler" and _player.carried.is_empty() and _player.vehicle == null:
		# Liegt nur noch oben etwas: mit dem Stapler herunterholen, so lange wie Einlagern.
		_lowered += 1
		_pause = roundi(_storing_time() * 60.0)
		_lower(step.good)
		return
	_play()
	var mover: PhysicsBody3D = _player.vehicle if _player.vehicle else _player
	# Wer Kisten umsetzt, hängt nicht, auch wenn er dabei auf der Stelle steht.
	var held := _player.carried.size()
	if step.is_empty() or not (step.at as Vector3).is_finite() or mover.global_position.distance_to(_stood) > 2.0 or held != _held_before:
		_held_before = held
		_stood = mover.global_position
		_moved_at = _clock
	var own_work := Guide.own_work(_game)
	if own_work.get("order"):
		_doing = own_work.order
	if _clock - _begun > GIVE_UP * (2 if _doing and _doing.is_stacked() else 1) * (_doing.job.size if _doing and _doing.job else 1) and _player.vehicle == null and step.get("sign", &"") not in DAY_SIGNS:
		_hung += 1
		print("AUFGEGEBEN %.3f h, Schritt %s" % [_clock / 216000.0, step.get("text", "-")])
		var doing := Guide.own_work(_game)
		print("  Steht %s, Ziel %s, Hand %s, Palette %s, Auftrag %s" % [_player.global_position, step.get("at"), _player.carried, doing.get("have"), doing.order.lines if doing.get("order") else {}])
		_tell_around()
		_player.carry([])
		for jack: Vehicle in get_nodes_in_group("vehicles"):
			if jack.load_pallet:
				jack.load_pallet.crates.clear()
				jack.load_pallet._refresh()
		_release()
		mover.global_position = MAIN_WAY
		mover.reset_physics_interpolation()
		_begun = _clock
	if _clock - _moved_at > STUCK:
		_hung += 1
		# Ein Mensch steht nicht eine halbe Minute vor einem Pfosten: Die goldene Uhr bekommt diese Zeit zurück.
		var gold := _game.golden.job()
		if gold and gold.begun:
			gold.left += STUCK / 60.0 * (1.0 + _slower)
			print("GOLD zurück %.0f s, weil er hing" % [STUCK / 60.0 * (1.0 + _slower)])
		print("HÄNGT %.3f h bei %s, Schritt %s %s, in der Hand %s" % [_clock / 216000.0, mover.global_position, step.text, step.at, _player.carried])
		_tell_around()
		_moved_at = _clock
		_shoot = ["haengt", mover.global_position, step.at]
		_pending = _recover.bind(step, mover)
		return


func _recover(step: Dictionary, mover: PhysicsBody3D) -> void:
	_release()
	# Schon wieder am selben Schritt: absteigen, und was er belädt, kommt mit auf den Fahrweg.
	if _hung_at == step.text:
		if _player.vehicle:
			_player.leave()
			mover = _player
		for jack: Vehicle in get_nodes_in_group("vehicles"):
			if jack.load_pallet and jack.load_pallet.global_position.distance_to(step.at) < 0.5:
				jack.global_position = MAIN_WAY + Vector3(0, 0, 4)
				jack.reset_physics_interpolation()
	_hung_at = step.text
	if step.text == "Angefangene Palette aufnehmen" and _player.vehicle and _player.vehicle.load_pallet == null:
		# Rückwärts unter eine Palette rangieren kann der Testspieler schlecht, ein Mensch schon: Dann hat er sie einfach darauf.
		for pallet: Pallet in get_nodes_in_group("pallets"):
			if pallet.global_position.distance_to(step.at) < 0.5 and pallet.rack == null:
				_player.vehicle.grab(pallet)
				break
	mover.global_position = MAIN_WAY
	mover.reset_physics_interpolation()
	_moved_at = _clock
	_goal = Vector3.INF


func _storing_time() -> float:
	return float(_means_of.store) / lerpf(1.0, _game.progress.drive_factor(&"stapler") * _game.progress.fork_factor(&"stapler"), 0.5)


func _fresh() -> Pallet:
	for pallet: Pallet in get_nodes_in_group("pallets"):
		if pallet.brings_bonus():
			return pallet
	return null


## Die Palette steht nach der angenommenen Zeit im Fach; bezahlt wird wie im Spiel.
func _reckon() -> void:
	_moved_at = _clock
	_begun = _clock
	if _pause > 0:
		_pause -= 1
		return
	var now := _game.progress
	var lazy := 1.0 - float(_means_of.idle)
	var waiting := get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.brings_bonus()).size()
	var there := _game.stock()
	var ready := _game.orders.filter(func(order: Order) -> bool:
		return order.helper < 0 and order.lines.keys().all(func(good: StringName) -> bool: return there.get(good, 0) >= order.lines[good]))
	# Eine Palette je Auftrag, bis zu drei, wenn der Wareneingang volläuft, und einlagern statt warten.
	if waiting > 0 and (_owes > 0 or ready.is_empty()):
		_owes -= 1
		_store_one()
		_pause = roundi(_storing_time() / lazy * 60.0)
	elif ready:
		_owes = clampi(waiting - 4, 1, 3)
		var span := Model.packing_time(_kind, now, _game.progress.count(&"gang"))
		_pack(ready[0], span)
		_shipped = now.stat(&"own")
		_spans.append(span)
		_pause = roundi(span / lazy * 60.0)
	else:
		_sold_out += 1


func _pack(order: Order, span: float) -> void:
	for good: StringName in order.lines:
		var missing: int = order.lines[good]
		for pallet in _game.sources_of(good):
			while missing > 0 and good in pallet.crates:
				pallet.crates.remove_at(pallet.crates.rfind(good))
				missing -= 1
			pallet._refresh()
			if pallet.crates.is_empty():
				pallet.remove_from_group("pallets")
				pallet.set_carried(true)
				pallet.queue_free()
			if missing == 0:
				break
	order.seconds = span
	order.haste = Balance.HASTE[1].factor if randf() < float(_means_of.haste) else 1.0
	order.clean = Balance.CLEAN_FACTOR if randf() < float(_means_of.clean) else 1.0
	var variety := _game.progress.variety
	var met := 0
	for quirk: Quirk in order.quirks:
		if randf() < float(_means_of.quirk) * pow(Model.HARDER, quirk.grade):
			variety.succeed(quirk.id, quirk.grade)
			order.bond *= Variety.QUIRKS[quirk.id].pay[quirk.grade]
			met += 1
	if order.rare != &"" and met == order.quirks.size():
		order.bond *= Balance.RARE_PAY[order.rare_tier]
		variety.win_rare(order.rare, order.rare_tier)
	_game.progress.drive("Ameise", 45.0)
	if order.job:
		_game._count_streak(order)
		_game.jobs.stage_by_staff(order, true)
	else:
		_game._settle_order(order, MAIN_WAY, true)


func _store_one() -> void:
	var waiting := get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.brings_bonus())
	for pallet: Pallet in waiting:
		for store: Store in get_nodes_in_group("stores"):
			var slot := store.slots.find(null)
			if slot < 0 or not store.takes(pallet):
				continue
			pallet.global_transform = store.slot_transform(slot)
			pallet.reset_physics_interpolation()
			store.put(pallet, slot)
			pallet.carrier = "Gabelstapler"
			pallet.missed = 0.0 if randf() < float(_means_of.precise) else 1.0
			_game._reward_storing(pallet)
			_stored += 1
			return
	if waiting.is_empty():
		return
	# Alles voll: ein Lagerplatz mehr für die Ware, die wartet.
	var kind := Goods.store((waiting[0] as Pallet).crates[0])
	var spots := Repack.free_spots(_game, _game.get_node("Planner") as Planner, 1, kind)
	var price: int = Planner.ITEMS[kind].price
	if spots and _game.money >= price * 2:
		_game.money -= price
		_game.add_store(kind, spots[0], 0.0)
		_game.crew.find_new_ways()


## Bestellt nach derselben Regel wie der Einkäufer im Spiel, auch solange es den noch nicht gibt.
func _order_goods() -> void:
	if _game.progress.count(&"einkaeufer") == 0:
		_game._restock(_game.stock())


## Tauscht die oberste Palette dieser Ware mit der leersten am Boden desselben Regals.
func _lower(good: StringName) -> void:
	var high := _game.sources_of(good)
	if high.is_empty():
		return
	for store: Store in get_nodes_in_group("stores"):
		var from := store.slots.find(high[0])
		if from < 0:
			continue
		var to := -1
		for i in store.slots.size():
			if store.slot_transform(i).origin.y < 0.5 and (to < 0 or _amount(store.slots[i]) < _amount(store.slots[to])):
				to = i
		if to < 0 or to == from:
			return
		var other: Pallet = store.slots[to]
		store.slots[from] = null
		store.slots[to] = null
		for move: Array in [[high[0], to], [other, from]]:
			if move[0]:
				(move[0] as Pallet).global_transform = store.slot_transform(move[1])
				(move[0] as Pallet).reset_physics_interpolation()
				store.put(move[0], move[1])
		return


func _amount(pallet: Pallet) -> int:
	return pallet.crates.size() if pallet else -1


func _shop() -> void:
	var progress := _game.progress
	if _extras < Model.EXTRAS.size() and progress.level >= Model.EXTRAS[_extras].level and _game.money >= Model.EXTRAS[_extras].price * (2.0 if _extras else 1.1):
		var id: StringName = Model.EXTRAS[_extras].id
		_game.money -= int(Model.EXTRAS[_extras].price)
		_game.add_vehicle(PalletJack.new() if id == &"ameise" else TwinJack.new() if id == &"lange_ameise" else LongJack.new(), Vector3(7.5, 0, 7), 0.0)
		_new("anschaffung %s" % id)
		_extras += 1
	var rate := 0.0
	for one in _rates:
		rate += one / _rates.size()
	_rates.append(progress.stat(&"earned") - _earned)
	_earned = progress.stat(&"earned")
	if _rates.size() > 600:
		_rates.pop_front()
	if _extras == 0:
		# Erst Gang 1, dann die Ameise zum Mitfahren, dann alles andere.
		if progress.count(&"gang") == 0 and progress.stat(&"shipped") > 0 and _game.money >= progress.price(&"gang") and _game.buy_upgrade(&"gang"):
			_new("bereich gang")
		return
	var zone := Model.next_zone(progress, _game.money, _means_of.save, rate * 60.0)
	if zone and _game.buy_upgrade(zone):
		_new("bereich %s %d" % [zone, progress.count(zone)])
		return
	var saving := Model.saves_up(progress, _game.money, _means_of.save, rate * 60.0)
	var wish := Model.wish(progress, _game.money * (Model.SMALL_CHANGE if saving else 1.0), _means_of.save, _seen_news, rate)
	if wish and _game.money >= progress.price(wish) * float(_means_of.save) and _game.buy_upgrade(wish):
		_new("ausbau %s" % wish)


func _move_on() -> void:
	var had := _game.progress.stars
	_game.progress.move()
	print("UMZUG %.3f h nach Standort %d, Sterne %d → %d" % [_clock / 216000.0, _game.progress.site, had, _game.progress.stars])
	_new("standort %d" % _game.progress.site)
	var kept: Dictionary = _game.progress.to_save()
	_release()
	_game.queue_free()
	await process_frame
	await process_frame
	await _open(kept)


## Einmal je Schicht, also immer über dieselben zehn Minuten.
func _tell() -> void:
	var now := _game.progress
	var sum := 0.0
	for span in _spans:
		sum += span
	print("  Personal zu %d %% beschäftigt, %d %% ohne Ware" % [100 * _crew_busy / maxi(_crew_there, 1), 100 * _crew_waits / maxi(_crew_there, 1)])
	_crew_there = 0
	_crew_busy = 0
	_crew_waits = 0
	var there := _game.stock()
	var lacking := {}
	for order in _game.orders:
		for good: StringName in order.lines:
			if order.helper < 0 and there.get(good, 0) < order.lines[good]:
				lacking[good] = "%d von %d" % [there.get(good, 0), order.lines[good]]
	var stowed := now.stat(&"stowed")
	print("  Eingelagert %d, vom Einlagerer %d, offen %d, unterwegs %s, es fehlt %s" % [_stored, stowed - _stowed, _game.orders.size(), _game._reserved.values(), lacking])
	_stored = 0
	_stowed = stowed
	print("  Wareneingang %d frei, neu %d, %d s ohne Ware" % [_game.free_inbound_slots().size(), get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.brings_bonus()).size(), _sold_out / 60])
	print("STAND %.2f h  Konto %d  Stufe %d  Sterne %d  je Minute %d  eigene %d (%.0f s)  Personal %d Leute %d Aufträge  Reihen %d  Ware %s" % [
			_clock / 216000.0, _game.money, now.level, now.stars, (now.stat(&"earned") - int(_mark.earned)) / 10, now.stat(&"own") - int(_mark.own), sum / maxi(_spans.size(), 1),
			now.count(&"personal"), now.stat(&"shipped") - int(_mark.all) - now.stat(&"own") + int(_mark.own), get_nodes_in_group("stores").size(), _game.stock().values()])
	_mark = {"earned": now.stat(&"earned"), "own": now.stat(&"own"), "all": now.stat(&"shipped")}
	_spans.clear()
