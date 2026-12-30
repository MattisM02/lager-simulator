extends SceneTree
## Prüft, ob das Personal wirklich Ware auf die Paletten bringt: neues Spiel, Gang 1, Packer, Stapler- und BT-Fahrer, kein Spieler.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tools/check_packing.gd -- [saat=3] [sekunden=930] [packer=2]
## Endet mit „BESTANDEN“ und Code 0 oder „NICHT BESTANDEN“, den Gründen und Code 1. Fasst keinen Spielstand an.
## STOCKT: nichts auf die Palette gebracht. NETZ: Das Auffangnetz des Packers griff. FREI: Ein Packer hat keinen Auftrag, mit Grund.
## LIEGT: Gepacktes geht nicht hinaus, mit dem, was der BT-Fahrer tut.
## BESTAND: Ware verschwand oder entstand. HAENGT: steht mitten in der Arbeit still. DRAUSSEN: außerhalb der Halle.
## Niemand bestellt nach und der Eilauftrag bleibt dem Spieler: Fehlt Ware, darf ein Packer frei sein.

## So lange (s) ohne Fortschritt wird gemeldet, so lange gilt es als Fehler.
const NOTED := 100
const FAILED := 180
## So lange (s) darf nichts Gepacktes hinausgehen, obwohl etwas bereitsteht.
const WAITS := 240
## So lange (s) darf jemand mitten in der Arbeit am selben Fleck stehen.
const STANDS := 60
## Alle so viele Sekunden der Stand.
const EVERY := 20

var _game: Game
var _second := 0
var _faults: Array[String] = []
var _staged := 0
var _earned := 0
var _packed := 0
var _nets := 0
var _hauls := 0
var _lost := {}
## Je Person: Auftrag, gepackte Einheiten, seit wann.
var _progress := {}
var _still := {}
## Seit wann (s) Gepacktes liegt, ohne dass etwas hinausgeht.
var _lies := 0
var _lies_failed := false
var _outside := {}
## So viele Male nacheinander war jemand frei, obwohl ein Auftrag packbar war.
var _wasted := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var values := {"saat": "3", "sekunden": "930", "packer": "2"}
	for arg in OS.get_cmdline_user_args():
		if not arg.get_slice("=", 0) in values or not arg.get_slice("=", 1).is_valid_int():
			print("Unbekannt: %s" % arg)
			quit(2)
			return
		values[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	seed(int(values.saat))
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	_game.player.capture_mouse = false
	await _wait(0.5)
	_open(int(values.saat), int(values.packer))
	var units := _units()
	var pallets := _pallets()
	for i in int(values.sekunden):
		_second = i
		var now := _units()
		var shown := _pallets()
		_check_stock(units, now, pallets, shown)
		units = now
		pallets = shown
		_tell_nets()
		_check_people()
		_check_leaving()
		if i % EVERY == 0:
			_check_free()
			_check_picking()
		# Die Uhr bleibt vor Feierabend stehen, sonst kommt nichts Neues mehr.
		_game.day.minutes = minf(_game.day.minutes, 660.0)
		await _wait(1.0)
	if _packed == 0:
		_faults.append("nichts gepackt")
	if _staged == 0:
		_faults.append("keine Palette verladen")
	for good: StringName in _lost:
		if _lost[good] != 0:
			_faults.append("Bestand %s %+d" % [good, _lost[good]])
	print("== Saat %s, %s s, %s Packer: %d Einheiten gepackt, %d Paletten verladen, %+d €, Netz griff %d-mal, beim BT %d-mal" % [values.saat, values.sekunden, values.packer, _packed, _staged, _earned, _nets, _hauls])
	print("BESTANDEN" if _faults.is_empty() else "NICHT BESTANDEN: " + "; ".join(_faults))
	quit(0 if _faults.is_empty() else 1)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _open(saat: int, pickers: int) -> void:
	_game.weather._left = INF
	_game.day.phase = Day.Phase.WORK
	_game.progress.level = 7
	_game.money = 100000
	if not _game.buy_upgrade(&"gang"):
		_faults.append("Gang 1 nicht zu kaufen")
	_game.rng.seed = saat
	_game.orders.clear()
	_game.jobs.list.clear()
	_game._order_count = 0
	for i in 2:
		_game._new_order()
	var posts: Array[StringName] = [&"fahrer_stapler", &"fahrer_bt"]
	for i in pickers:
		posts.push_front(&"personal")
	for post in posts:
		if not _game.staff.hire(post):
			_faults.append("%s nicht einzustellen" % post)
	_game.staged.connect(func(_order: Order) -> void:
		_staged += 1
		_lies = _second
		_say("VERLADEN, Palette %d" % _staged))
	_game.paid.connect(func(amount: int, _at: Variant, _by_hand: Variant) -> void:
		_earned += amount
		_say("GELD %+d" % amount))


func _say(text: String) -> void:
	print("%4d s  %s" % [_second, text])


## Alle Packungen, die es gerade gibt: auf Paletten, in der Hand, am Boden.
func _units() -> Dictionary:
	var sum := {}
	# Auch die Palette, an der gerade gepackt wird: Die steht nicht in der Gruppe.
	for pallet: Pallet in _game.find_children("*", "Pallet", true, false):
		if not pallet.is_queued_for_deletion():
			for good in pallet.crates:
				sum[good] = sum.get(good, 0) + 1
	for member in _game.crew.members():
		for good in member.grip.goods:
			sum[good] = sum.get(good, 0) + 1
	for thing in get_nodes_in_group("lying"):
		if "good" in thing and not thing.is_queued_for_deletion():
			sum[thing.good] = sum.get(thing.good, 0) + (thing.count if "count" in thing else 1)
	return sum


## Je Palette: Inhalt, ob sie gerade hinausgeht, ob sie eine volle Lieferung ist.
func _pallets() -> Dictionary:
	var all := {}
	for pallet: Pallet in _game.find_children("*", "Pallet", true, false):
		if pallet.is_queued_for_deletion():
			continue
		var crates := pallet.crates
		var full := not crates.is_empty() and crates.count(crates[0]) == crates.size() and crates.size() == Goods.per_pallet(crates[0])
		var leaves := pallet.get_parent() is Truck or pallet.global_position.x < -36.0 and not pallet.is_in_group("pallets")
		all[pallet.get_instance_id()] = {"crates": crates.duplicate(), "leaves": leaves, "full": full}
	return all


## Bilanz ohne Paletten, die hinausgingen oder neu geliefert wurden.
func _check_stock(before: Dictionary, now: Dictionary, had: Dictionary, has: Dictionary) -> void:
	var change := {}
	for good: StringName in now.merged(before):
		change[good] = now.get(good, 0) - before.get(good, 0)
	for id: int in had:
		if not has.has(id) and had[id].leaves:
			for good: StringName in had[id].crates:
				change[good] = change.get(good, 0) + 1
	for id: int in has:
		if not had.has(id) and has[id].full:
			for good: StringName in has[id].crates:
				change[good] = change.get(good, 0) - 1
	for good: StringName in change:
		if change[good] != 0:
			_lost[good] = _lost.get(good, 0) + change[good]
			_say("BESTAND %s %+d, zusammen %+d" % [good, change[good], _lost[good]])


func _tell_nets() -> void:
	# Ältere Stände haben noch kein Netz für den BT-Fahrer.
	var hauls: Variant = (load("res://scripts/staff/hauling.gd") as Script).get("replanned")
	if hauls is Array:
		while _hauls < hauls.size():
			_say("NETZ BT %s" % hauls[_hauls])
			_hauls += 1
	while _nets < Picking.replanned.size():
		_say("NETZ %s" % Picking.replanned[_nets])
		_nets += 1


## Fortschritt ist hier Bewegung, ein neuer Schritt oder ein neuer Auftrag: Beim Packen steht er lange am selben Platz.
func _check_people() -> void:
	for entry: Dictionary in _game.staff.people():
		var member: Variant = entry.get("member")
		if not is_instance_valid(member) or not member is Node3D or entry.doing == &"":
			continue
		var at: Vector3 = _game.stower.truck.global_position if member == _game.stower and _game.stower.truck else member.global_position
		var errand: Variant = member.get("errand")
		var mark := [errand._duty.get_instance_id(), errand._duty.at] if errand and errand._duty else []
		var was: Dictionary = _still.get_or_add(member, {"at": at, "since": _second, "mark": mark})
		if at.distance_to(was.at) > 0.3 or mark != was.mark:
			_still[member] = {"at": at, "since": _second, "mark": mark}
		elif _second - was.since == STANDS:
			_say("HAENGT %s seit %d s bei %s" % [entry.doing, STANDS, at.snappedf(0.1)])
			_tell(member)
			_faults.append("%s hängt ab %d s" % [entry.doing, was.since])
		if not Hall.room_rect().has_point(Vector2(at.x, at.z)) and not _outside.has(member):
			_outside[member] = true
			_say("DRAUSSEN %s bei %s" % [entry.doing, at.snappedf(0.1)])
			_faults.append("%s draußen" % entry.doing)


## Hänger ist auch, wer herumläuft und nichts auf die Palette bringt.
func _check_picking() -> void:
	for member in _game.crew.members():
		var picking := member.picking
		if picking == null:
			_progress.erase(member)
			continue
		var count := picking.pallet.crates.size() if is_instance_valid(picking.pallet) else 0
		var was: Dictionary = _progress.get_or_add(member, {"order": picking.order, "count": 0, "since": _second, "failed": false})
		if was.order != picking.order or was.count != count:
			_packed += maxi(count - (was.count if was.order == picking.order else 0), 0)
			_progress[member] = {"order": picking.order, "count": count, "since": _second, "failed": false}
		_say("STAND %s #%d: %d von %d gepackt %s" % [member.nickname, picking.order.number, count, picking.goods.size(), picking.stuck])
		var idle: int = _second - _progress[member].since
		if idle < NOTED:
			continue
		_say("STOCKT %s seit %d s, fehlt %s" % [member.nickname, idle, picking.goods.slice(count, count + 1)])
		_tell(member)
		if idle >= FAILED and not _progress[member].failed:
			_progress[member].failed = true
			_faults.append("#%d stockt ab %d s bei %d von %d" % [picking.order.number, _second - idle, count, picking.goods.size()])


## Gepackt ist erst die halbe Arbeit: Es muss auch hinaus.
func _check_leaving() -> void:
	var ready := _game.orders.filter(func(order: Order) -> bool: return order.packed and not (order.job and order in order.job.staged))
	if ready.is_empty():
		_lies = _second
		return
	var long := _second - _lies
	if long < NOTED or long % EVERY != 0:
		return
	_say("LIEGT seit %d s: Aufträge %s" % [long, ready.map(func(order: Order) -> int: return order.number)])
	for work in _game.flow.open():
		if work.task != Flow.PACKEN:
			print("        %s %s, Palette %s, Ziel %s, vergeben an %d" % [work.task, work.good, work.pallet.global_position.snappedf(0.1) if is_instance_valid(work.pallet) else "-", work.to.snappedf(0.1), work.taker])
	for member in _game.crew.haulers():
		var hauling := member.hauling
		if hauling:
			print("        %s: hat %d Arbeiten, lädt %s, hakt an '%s'" % [member.nickname, hauling._works.size(), hauling.jack.load_pallet, hauling.stuck])
			_tell(member)
	if long >= WAITS and not _lies_failed:
		_lies_failed = true
		_faults.append("Gepacktes liegt ab %d s" % _lies)


## Warum bekommt, wer frei ist, keinen der offenen Aufträge?
func _check_free() -> void:
	var free := _game.staff.pickers() - _game.orders.filter(func(order: Order) -> bool: return order.helper >= 0).size()
	if free <= 0 or _second == 0:
		_wasted = 0
		return
	_say("FREI %d von %d Packern" % [free, _game.staff.pickers()])
	# Gerechnet wie Game._let_staff_work, sonst gilt Ware als greifbar, die das Personal nicht nehmen darf.
	var left := {}
	for pallet: Pallet in _game._all_pallets() + _game.staff_cargo():
		var open := _game.flow.phase < 2 or (pallet.collision_layer != 0 and _game.flow.is_pickable(pallet))
		if open and not pallet.is_reserve():
			var there := pallet.contents()
			for good: StringName in there:
				left[good] = left.get(good, 0) + there[good]
	var rush := _game.rush_order()
	if rush:
		for good: StringName in rush.lines:
			left[good] = left.get(good, 0) - rush.lines[good]
	var own := Guide.left_work(_game)
	var begun: Order = own.get("order")
	if begun and begun != rush:
		for good: StringName in begun.lines:
			left[good] = left.get(good, 0) - maxi(begun.lines[good] - int(own.have.get(good, 0)), 0)
	# Was andere gerade packen, ist vergeben.
	for order in _game.orders:
		if order.helper >= 0:
			var picked := _game.crew.picked(order)
			for good: StringName in order.lines:
				left[good] = left.get(good, 0) - order.lines[good] + picked.get(good, 0)
	var could := false
	for order in _game.orders:
		if order.helper >= 0:
			continue
		var why := ""
		if order.packed:
			why = "schon gepackt"
		elif order == _game.rush_order():
			why = "eilig, gehört dem Spieler"
		elif order == begun:
			why = "gilt als vom Spieler angefangen (Palette bei %s, %s)" % [own.pallet.global_position.snappedf(0.1), own.pallet.get_parent().name]
		elif order.job and order.job.own or not order.quirks.is_empty():
			why = "gehört dem Spieler"
		else:
			for good: StringName in order.lines:
				if left.get(good, 0) < order.lines[good]:
					why += "fehlt %s (%d von %d) " % [good, maxi(left.get(good, 0), 0), order.lines[good]]
		could = could or why == ""
		print("        #%d: %s" % [order.number, why if why else "PACKBAR %s" % order.lines])
	_wasted = _wasted + 1 if could and _game.flow.can_pack() else 0
	if _wasted == 3:
		_faults.append("Packer frei trotz packbarem Auftrag ab %d s" % (_second - 2 * EVERY))


func _tell(member: Variant) -> void:
	var errand: Variant = member.get("errand")
	if errand == null or errand._duty == null:
		return
	var duty: Duty = errand._duty
	print("        bei %s, Schritt %d von %d: %s" % [member.global_position.snappedf(0.1), duty.at, duty.steps.size(), duty.steps[mini(duty.at, duty.steps.size() - 1)] if duty.steps else "-"])
	var drive: Variant = errand.drive
	if drive and drive.vehicle:
		print("        Gerät bei %s, Drehung %.2f, blockiert %.1f s, Ergebnis %s" % [drive.vehicle.global_position.snappedf(0.1), drive.vehicle.global_rotation.y, drive._blocked, drive.result])
