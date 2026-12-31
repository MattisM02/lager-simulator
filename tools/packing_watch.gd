class_name PackingWatch
extends RefCounted
## Sieht dem Personal beim Packen und Verladen zu und sammelt, was nicht stimmt. Für tools/check_packing.gd, dort steht, was die Zeilen bedeuten.

## So lange (s) ohne Fortschritt wird gemeldet, so lange gilt es als Fehler.
const NOTED := 100
const FAILED := 180
## Wer nur einen weiten Weg hat, stockt nicht: Der Weg im normalen Tempo und so viele Sekunden zum Rangieren sind erlaubt.
## Warten zählt nicht dazu. Danach sind NOTED Sekunden, in denen die Ware da ist, ein Fehler.
const SHUNTS := 20.0
## So lange (s) darf nichts Gepacktes hinausgehen, obwohl etwas bereitsteht.
const WAITS := 240
## Mit mehreren BT-Fahrern: So lange (s) darf eine fertige Palette liegen, und dieser Anteil muss hinaus sein.
const LIES := 120
const SHARE := 0.85
## Ab dieser Zeit (s) wird gemeldet, dass ein BT-Fahrer trotz offener Arbeit nichts tut.
const IDLES := 20
## Wer mitten in der Arbeit stillsteht, trotz offener Arbeit müßig ist oder an derselben Sache nicht vorankommt (über alle
## Versuche hinweg, siehe _check_tasks): Ab SLOW Sekunden ist es auffällig und wird gezählt, ab STUCK ein Fehler. Durch fällt
## auch, wer am Ende des Laufs noch auffällig festhängt, und ein Lauf mit mehr als MOST Auffälligkeiten.
const SLOW := 60
const STUCK := 180
const MOST := 6
## So lange (s) darf jemand zu Fuß in der Grundfläche eines Regals stehen. Dort hat niemand etwas zu suchen.
const INSIDE := 10
## Alle so viele Sekunden der Stand.
const EVERY := 20

## Zählt jeden Skriptfehler, auch solche, nach denen das Spiel scheinbar weiterläuft.
class ScriptErrors extends Logger:
	var _mutex := Mutex.new()
	var _seen := {}

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		var text := "%s:%d %s" % [file.get_file(), line, rationale if rationale else code]
		_mutex.lock()
		_seen[text] = _seen.get(text, 0) + 1
		_mutex.unlock()

	## Je Stelle, wie oft.
	func seen() -> Dictionary:
		_mutex.lock()
		var result := _seen.duplicate()
		_mutex.unlock()
		return result


var game: Game
var _errors: ScriptErrors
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
## Je Person die Uhr dazu, siehe _check_clocks: Weg, erlaubte Zeit und wie lange die Ware danach schon da war.
var _clocks := {}
var _nets_seen := 0
var _stalls := 0
## Davon ohne vorhandene Ware, aber mit Netz, kein_weg oder mehrfachem Umkehren: kein Fehler, wird nur genannt.
var _odd_waits := 0
## Diese fielen nach der alten Zählung durch, nur zum Vergleich.
var _failed_before: Array[String] = []
var _still := {}
## Je Person die laufende Aufgabe, ihr Schritt und die Sekunden je Sache, die noch nicht geschafft ist.
var _tasks := {}
var _walled := {}
## Was auffiel, aber noch kein Fehler ist.
var _notes: Array[String] = []
## Je Person die Sekunde, bis zu der eine Auffälligkeit schon gezählt ist: Dasselbe Stehen fällt oft mehreren Prüfungen auf.
var _noted := {}
## Wer gerade auffällig ist und warum, siehe held().
var _holds := {}
## Seit wann (s) Gepacktes liegt, ohne dass etwas hinausgeht.
var _lies := 0
var _lies_failed := false
## Je fertigem Auftrag: seit wann er liegt; alle, die je fertig wurden; und was am längsten lag, mit Nummer.
var _ready := {}
var _finished := {}
var _longest := Vector2i.ZERO
var _haulers := 1
## Je BT-Fahrer: seit wann er nichts tut.
var _idle := {}
var _outside := {}
## So viele Male nacheinander war jemand frei, obwohl ein Auftrag packbar war.
var _wasted := 0
var _units_before := {}
var _pallets_before := {}
## Was der Spieler für selbst Gepacktes bekam.
var _own_earned := 0
## Was der Spieler ans Tor gebracht hat, auch vom Personal Gepacktes.
var _brought := 0


## errors: hört schon zu, bevor das Spiel lädt.
func _init(watched: Game, errors: ScriptErrors) -> void:
	game = watched
	_errors = errors


## busy: Einkäufer da, viermal „Mehr Kunden“, Geld genug: der Wareneingang ist immer voll.
func open(saat: int, pickers: int, busy := false, haulers := 1) -> void:
	_haulers = haulers
	game.weather._left = INF
	game.day.phase = Day.Phase.WORK
	game.progress.level = 7
	game.money = 100000
	if not game.buy_upgrade(&"gang"):
		_faults.append("Gang 1 nicht zu kaufen")
	if busy:
		game.progress.owned[&"einkaeufer"] = 1
		game.progress.owned[&"auftraege"] = 4
		game.money = 10000000
	game.rng.seed = saat
	game.orders.clear()
	game.jobs.list.clear()
	game._order_count = 0
	for i in 2:
		game._new_order()
	var posts: Array[StringName] = [&"fahrer_stapler"]
	for i in haulers:
		posts.append(&"fahrer_bt")
	for i in pickers:
		posts.push_front(&"personal")
	for post in posts:
		if not game.staff.hire(post):
			_faults.append("%s nicht einzustellen" % post)
	game.staged.connect(func(order: Order) -> void:
		_staged += 1
		# Wer näher am Tor ist, hat sie gebracht.
		var gate := Hall.outbound_lane(order.lane).get_center()
		var far := func(thing: Node3D) -> float: return Vector2(thing.global_position.x, thing.global_position.z).distance_to(gate)
		if game.crew.haulers().all(func(member: CrewMember) -> bool: return member.hauling == null or far.call(member.hauling.jack) > far.call(game.player)):
			_brought += 1
		_lies = _second
		_say("VERLADEN, Palette %d" % _staged))
	game.paid.connect(func(amount: int, _at: Variant, by_hand: bool) -> void:
		_earned += amount
		if by_hand:
			_own_earned += amount
		_say("GELD %+d%s" % [amount, ", vom Spieler" if by_hand else ""]))
	_units_before = _units()
	_pallets_before = _pallets()


## Einmal je Sekunde Spielzeit.
func second(number: int) -> void:
	_second = number
	var now := _units()
	var shown := _pallets()
	_check_stock(_units_before, now, _pallets_before, shown)
	_units_before = now
	_pallets_before = shown
	_tell_nets()
	_check_clocks()
	_check_people()
	_check_tasks()
	_check_racks()
	_check_leaving()
	if number % EVERY == 0:
		_check_free()
		_check_picking()
	# Die Uhr bleibt vor Feierabend stehen, sonst kommt nichts Neues mehr.
	game.day.minutes = minf(game.day.minutes, 660.0)


## Schreibt das Ergebnis und sagt, ob alles stimmt.
func close(title: String, with_player: bool) -> bool:
	for stuck in held():
		_faults.append("am Ende hängt noch %s" % stuck)
	if _notes.size() > MOST:
		_faults.append("%d Auffälligkeiten, erlaubt sind %d" % [_notes.size(), MOST])
	print("STOCKT %d Zeilen, davon %d ohne Ware mit Netz, kein_weg oder mehrfachem Umkehren" % [_stalls, _odd_waits])
	print("ALTE ZÄHLUNG: %d-mal zu lange ohne Ware%s" % [_failed_before.size(), ": " + ", ".join(_failed_before) if _failed_before else ""])
	print("AUFFÄLLIG %d-mal: %s" % [_notes.size(), ", ".join(_notes) if _notes else "nichts"])
	if _packed == 0:
		_faults.append("nichts gepackt")
	if _staged == 0:
		_faults.append("keine Palette verladen")
	if with_player and _brought == 0:
		_faults.append("der Spieler hat nichts verladen")
	for good: StringName in _lost:
		if _lost[good] != 0:
			_faults.append("Bestand %s %+d" % [good, _lost[good]])
	if _hauls:
		_faults.append("BT klemmt %d-mal" % _hauls)
	# Was eben erst fertig wurde, zählt noch nicht.
	var due := _finished.keys().filter(func(order: int) -> bool: return _finished[order] <= _second - LIES)
	var out := due.filter(func(order: int) -> bool: return order not in _ready)
	print("HINAUS %d von %d fertigen Aufträgen, am längsten lag #%d: %d s" % [out.size(), due.size(), _longest.y, _longest.x])
	if _haulers > 1:
		if _longest.x > LIES:
			_faults.append("#%d lag %d s" % [_longest.y, _longest.x])
		if out.size() < due.size() * SHARE:
			_faults.append("nur %d von %d fertigen Aufträgen hinaus" % [out.size(), due.size()])
	print("== %s: Personal packt %d Einheiten, %d Paletten verladen, %+d €, davon bringt der Spieler %d und verdient selbst %+d €, Netz griff %d-mal, beim BT %d-mal" % [title, _packed, _staged, _earned, _brought, _own_earned, _nets, _hauls])
	var errors := _errors.seen()
	for text: String in errors:
		_faults.append("%d-mal Skriptfehler %s" % [errors[text], text])
	print("BESTANDEN" if _faults.is_empty() else "NICHT BESTANDEN: " + "; ".join(_faults))
	return _faults.is_empty()


func _say(text: String) -> void:
	print("%4d s  %s" % [_second, text])


## Alle Packungen, die es gerade gibt: auf Paletten, in der Hand, am Boden.
func _units() -> Dictionary:
	var sum := {}
	# Auch die Palette, an der gerade gepackt wird: Die steht nicht in der Gruppe.
	for pallet: Pallet in game.find_children("*", "Pallet", true, false):
		if not pallet.is_queued_for_deletion():
			for good in pallet.crates:
				sum[good] = sum.get(good, 0) + 1
	for member in game.crew.members():
		for good in member.grip.goods:
			sum[good] = sum.get(good, 0) + 1
	for good in game.player.carried:
		sum[good] = sum.get(good, 0) + 1
	for thing in game.get_tree().get_nodes_in_group("lying"):
		if "good" in thing and not thing.is_queued_for_deletion():
			sum[thing.good] = sum.get(thing.good, 0) + (thing.count if "count" in thing else 1)
	return sum


## Je Palette: Inhalt, ob sie gerade hinausgeht, ob sie eine volle Lieferung ist.
func _pallets() -> Dictionary:
	var all := {}
	for pallet: Pallet in game.find_children("*", "Pallet", true, false):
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
			for member in game.crew.haulers():
				if member.hauling:
					_tell_around(member.hauling.jack)
			_hauls += 1
	while _nets < Picking.replanned.size():
		_say("NETZ %s" % Picking.replanned[_nets])
		_nets += 1


## Fortschritt ist hier Bewegung, ein neuer Schritt oder ein neuer Auftrag: Beim Packen steht er lange am selben Platz.
func _check_people() -> void:
	for entry: Dictionary in game.staff.people():
		var member: Variant = entry.get("member")
		if not is_instance_valid(member) or not member is Node3D or entry.doing == &"":
			_holds.erase([member, "HAENGT"])
			continue
		var at: Vector3 = game.stower.truck.global_position if member == game.stower and game.stower.truck else member.global_position
		var errand: Variant = member.get("errand")
		var mark := [errand._duty.get_instance_id(), errand._duty.at] if errand and errand._duty else []
		var was: Dictionary = _still.get_or_add(member, {"at": at, "since": _second, "mark": mark})
		if at.distance_to(was.at) > 0.3 or mark != was.mark:
			_still[member] = {"at": at, "since": _second, "mark": mark}
		_weigh(member, "HAENGT", "%s, %s" % [entry.name, entry.doing], _second - _still[member].since)
		if not Hall.room_rect().has_point(Vector2(at.x, at.z)) and not _outside.has(member):
			_outside[member] = true
			_say("DRAUSSEN %s bei %s" % [entry.doing, at.snappedf(0.1)])
			_faults.append("%s draußen" % entry.doing)


## Wer scheitert, beginnt mit einer neuen Aufgabe von vorn und geht dabei vielleicht ein paar Schritte. Hier zählt darum die
## Zeit an derselben Sache (Art, Schritt, Ziel), bis dieser Schritt geschafft ist. Greifen und Abstellen löscht alles davor.
func _check_tasks() -> void:
	const HANDLES := [Duty.Step.TAKE, Duty.Step.PUT, Duty.Step.GRAB, Duty.Step.DROP, Duty.Step.SET_DOWN]
	for entry: Dictionary in game.staff.people():
		var member: Variant = entry.get("member")
		var errand: Variant = member.get("errand") if is_instance_valid(member) else null
		if errand == null:
			continue
		var was: Dictionary = _tasks.get_or_add(member, {"duty": null, "at": 0, "spent": {}, "near": {}})
		var duty: Duty = errand._duty
		var last: Duty = was.duty
		if last:
			var passed: int = last.steps.size() if last.is_done() else last.at
			# Beim Scheitern springt sie ans Ende ihrer Schritte und räumt nur noch auf. Geschafft ist davon nichts.
			if last.is_over() and not last.is_done() or last == errand._duty and errand._ending != &"":
				passed = was.at
			for i in range(was.at, passed):
				if last.steps[i][0] in HANDLES:
					was.spent.clear()
					was.near.clear()
				was.spent.erase(_matter(last, i))
				was.near.erase(_matter(last, i))
		was.duty = duty
		was.at = duty.at if duty else 0
		if duty == null or duty.step().is_empty():
			_holds.erase([member, "KOMMT NICHT VORAN"])
			continue
		var matter := _matter(duty, duty.at)
		# Ein weiter Weg ist kein Hänger: Näher am Ziel als je zuvor zählt als Fortschritt.
		var body: Node3D = errand.drive.vehicle if errand.rides() and errand.drive.vehicle else member
		var far := _way_left(duty.step(), body.global_position)
		if far < was.near.get(matter, INF) - 0.3:
			was.near[matter] = far
			_holds.erase([member, "KOMMT NICHT VORAN"])
			continue
		was.spent[matter] = was.spent.get(matter, 0) + 1
		_weigh(member, "KOMMT NICHT VORAN", "%s, %s" % [entry.name, duty.kind], was.spent[matter])


## Eine Prüfung sagt, wie lange (s) etwas schon stockt. Zählt es, meldet es, und lässt ab STUCK durchfallen.
func _weigh(member: Variant, check: String, who: String, seconds: int) -> void:
	if seconds >= SLOW:
		_holds[[member, check]] = "%s (%s)" % [who, check]
	else:
		_holds.erase([member, check])
	if seconds == SLOW:
		_say("AUFFÄLLIG, %s seit %d s: %s" % [check, SLOW, who])
		_tell(member)
		if _second - SLOW >= _noted.get(member, -1):
			_notes.append("%s ab %d s (%s)" % [who, _second - SLOW, check])
		_noted[member] = _second
	elif seconds > SLOW:
		_noted[member] = _second
	if seconds == STUCK:
		_say("%s seit %d s: %s" % [check, STUCK, who])
		_tell(member)
		_faults.append("%s ab %d s (%s)" % [who, _second - STUCK, check])


## Wer gerade auffällig festhängt. Am Ende des Laufs zeigt erst mehr Zeit, ob es sich löst.
func held() -> Array[String]:
	var result: Array[String] = []
	for key: Array in _holds:
		if is_instance_valid(key[0]):
			result.append(_holds[key])
	return result


func _check_racks() -> void:
	var racks: Array[Rect2] = []
	for store: Store in game.get_tree().get_nodes_in_group("stores"):
		if store.kind() == &"regal":
			racks.append(Planner.area_of(store).grow(-0.1))
	for member in game.crew.members():
		var at := Vector2(member.global_position.x, member.global_position.z)
		if member.errand.rides() or not racks.any(func(rack: Rect2) -> bool: return rack.has_point(at)):
			_walled.erase(member)
			continue
		_walled[member] = _walled.get(member, 0) + 1
		if _walled[member] == INSIDE:
			_say("STECKT IM REGAL %s bei %s" % [member.nickname, member.global_position.snappedf(0.1)])
			_tell(member)
			_faults.append("%s steckt ab %d s im Regal" % [member.nickname, _second - INSIDE])


## Luftlinie zum Ziel des Schritts, INF ohne Ziel.
func _way_left(now: Array, from: Vector3) -> float:
	var goal: Variant = now[1] if now.size() > 1 else null
	if typeof(goal) == TYPE_OBJECT:
		goal = goal.global_position if is_instance_valid(goal) and goal is Node3D else null
	elif goal is Transform3D:
		goal = goal.origin
	return Vector2(goal.x - from.x, goal.z - from.z).length() if goal is Vector3 else INF


## Woran ein Schritt arbeitet, unabhängig davon, der wievielte Versuch es ist.
func _matter(duty: Duty, index: int) -> String:
	var now: Array = duty.steps[index]
	var goal: Variant = now[1] if now.size() > 1 else null
	if typeof(goal) == TYPE_OBJECT:
		goal = goal.get_instance_id() if is_instance_valid(goal) else 0
	elif goal is Transform3D:
		goal = goal.origin.round()
	elif goal is Vector3:
		goal = goal.round()
	return "%s %s %s" % [duty.kind, now[0], goal]


## Seit der letzten Ware: Wie weit musste er, wie lange darf das dauern, und wie lange kommt er danach nicht an Ware, die da ist?
func _check_clocks() -> void:
	var nets := Picking.replanned.slice(_nets_seen)
	_nets_seen = Picking.replanned.size()
	for member in game.crew.members():
		var picking := member.picking
		if picking == null:
			_clocks.erase(member)
			continue
		var count := picking.pallet.crates.size() if is_instance_valid(picking.pallet) else 0
		var clock: Dictionary = _clocks.get(member, {})
		if clock.is_empty() or clock.order != picking.order or clock.count != count:
			clock = {"order": picking.order, "count": count, "since": _second, "far": 0.0, "allowed": 0.0, "kinds": {}, "duty": 0,
					"there": false, "seconds": [], "late": 0, "late_before": 0, "nets": 0, "turns": 0, "lost": false, "failed": false}
			_clocks[member] = clock
		clock.nets += nets.filter(func(net: String) -> bool: return net.begins_with(member.nickname + " ")).size()
		clock.lost = clock.lost or picking.stuck == Duty.NO_WAY
		if member.duty and member.duty.get_instance_id() != clock.duty:
			clock.duty = member.duty.get_instance_id()
			clock.turns += int(member.duty.kind == &"zurueck")
			_allow_way(member, clock)
		clock.there = count >= picking.goods.size() or not picking._sources(picking.goods[count]).is_empty()
		if clock.seconds.size() <= _second - clock.since:
			clock.seconds.append(clock.there)
			clock.late_before += int(_second - clock.since > clock.allowed and clock.there)
			clock.late = _late(clock.seconds, clock.allowed)
			if clock.late_before == NOTED:
				_failed_before.append("#%d ab %d s" % [picking.order.number, clock.since])
			if clock.late >= NOTED and not clock.failed:
				clock.failed = true
				_faults.append("#%d kommt ab %d s nicht an Ware, die da ist, bei %d von %d (%s)" % [picking.order.number, _second - NOTED, count, picking.goods.size(), _of_clock(clock)])


## Sekunden seit Beginn nach Ablauf der erlaubten Zeit, in denen die Ware da war. Steht der Weg erst später fest, wird
## neu gerechnet. Bis c0777f36 zählten auch die Sekunden, bevor er feststand, siehe late_before.
static func _late(seconds: Array, allowed: float) -> int:
	return seconds.slice(ceili(allowed)).count(true)


## Jede Art Weg zählt einmal: zum Gerät, zur leeren Palette, zur Ware, zum Tor. Umwege und zweite Versuche verlängern nichts.
func _allow_way(member: CrewMember, clock: Dictionary) -> void:
	var duty := member.duty
	# „heran“ ist der Weg zur Ware, wenn dort noch kein Halteplatz frei ist. Das Stück danach zählt dann nicht noch einmal.
	var kind := &"packen" if duty.kind == &"heran" else duty.kind
	if clock.kinds.has(kind) or not kind in [&"losgehen", &"holen", &"packen", &"abgeben"]:
		return
	for step in duty.steps:
		if not step[0] in [Duty.Step.MOUNT, Duty.Step.GRAB, Duty.Step.DRIVE, Duty.Step.SET_DOWN]:
			continue
		var goal: Vector3 = step[1].origin if step[1] is Transform3D else step[1].global_position if step[1] is Node3D else step[1]
		var on_foot: bool = step[0] == Duty.Step.MOUNT
		var from := member.global_position if on_foot else member.jack.global_position
		var way := game.crew.way(from, goal) if on_foot else member.lanes.path(from, goal)
		var far := 0.0
		for i in range(1, way.size()):
			far += way[i].distance_to(way[i - 1])
		if far < 1.0:
			continue
		if clock.allowed == 0.0:
			clock.allowed = SHUNTS
		clock.kinds[kind] = true
		clock.far += far
		clock.allowed += far / (Balance.CREW_WALK if on_foot else member.jack.max_forward * member.jack.drive_factor)


func _of_clock(clock: Dictionary) -> String:
	if clock.is_empty():
		return "keine Uhr"
	return "Weg %.0f m, erlaubt %.0f s, Ware %s, danach %d s (alte Zählung %d s), Netz %d, umgekehrt %d%s" % [clock.far, clock.allowed, "da" if clock.there else "fehlt",
			clock.late, clock.late_before, clock.nets, clock.turns, ", kein_weg" if clock.lost else ""]


## Hänger ist auch, wer herumläuft und nichts auf die Palette bringt.
func _check_picking() -> void:
	for member in game.crew.members():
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
		var clock: Dictionary = _clocks.get(member, {})
		_stalls += 1
		_say("STOCKT %s seit %d s, fehlt %s; %s" % [member.nickname, idle, picking.goods.slice(count, count + 1), _of_clock(clock)])
		var odd: bool = clock and (clock.nets > 0 or clock.lost or clock.turns > 1)
		if odd and not clock.there:
			_odd_waits += 1
		if odd and clock.there and not clock.failed:
			clock.failed = true
			_faults.append("#%d stockt bei %d von %d, obwohl die Ware da ist (%s)" % [picking.order.number, count, picking.goods.size(), _of_clock(clock)])
		_tell(member)
		if idle >= FAILED and not _progress[member].failed:
			_progress[member].failed = true
			_faults.append("#%d stockt ab %d s bei %d von %d" % [picking.order.number, _second - idle, count, picking.goods.size()])


## Gepackt ist erst die halbe Arbeit: Es muss auch hinaus.
func _check_leaving() -> void:
	var ready := game.orders.filter(func(order: Order) -> bool: return order.packed and not (order.job and order in order.job.staged))
	var lying := {}
	for order: Order in ready:
		lying[order.number] = _ready.get(order.number, _second)
		_finished[order.number] = lying[order.number]
		_longest = _longer(_longest, Vector2i(_second - lying[order.number], order.number))
	_ready = lying
	_check_idle()
	if ready.is_empty():
		_lies = _second
		return
	var long := _second - _lies
	if long < NOTED or long % EVERY != 0:
		return
	_say("LIEGT seit %d s: Aufträge %s" % [long, ready.map(func(order: Order) -> int: return order.number)])
	for work in game.flow.open():
		if work.task != Flow.PACKEN:
			print("        %s %s, Palette %s, Ziel %s, vergeben an %d" % [work.task, work.good, work.pallet.global_position.snappedf(0.1) if is_instance_valid(work.pallet) else "-", work.to.snappedf(0.1), work.taker])
	for member in game.crew.haulers():
		var hauling := member.hauling
		if hauling:
			print("        %s: hat %d Arbeiten, lädt %s, hakt an '%s'" % [member.nickname, hauling._works.size(), hauling.jack.load_pallet, hauling.stuck])
			_tell(member)
	if long >= WAITS and not _lies_failed:
		_lies_failed = true
		_faults.append("Gepacktes liegt ab %d s" % _lies)


static func _longer(one: Vector2i, other: Vector2i) -> Vector2i:
	return other if other.x > one.x else one


## Ist etwas zu fahren, muss jeder BT-Fahrer etwas davon haben.
func _check_idle() -> void:
	var open := game.flow.waiting([&"annahme", &"verladen"])
	for member in game.crew.haulers():
		if open.is_empty() or member.hauling == null or member.hauling._works or member.hauling.jack and member.hauling.jack.load_pallet:
			_idle.erase(member)
			_holds.erase([member, "MUESSIG"])
			continue
		var since: int = _idle.get_or_add(member, _second)
		if _second - since == IDLES:
			_say("MUESSIG %s seit %d s, offen: %d, hakt an '%s'" % [member.nickname, IDLES, open.size(), member.hauling.stuck])
		_weigh(member, "MUESSIG", member.nickname, _second - since)


## Warum bekommt, wer frei ist, keinen der offenen Aufträge?
func _check_free() -> void:
	var free := game.staff.pickers() - game.orders.filter(func(order: Order) -> bool: return order.helper >= 0).size()
	if free <= 0 or _second == 0:
		_wasted = 0
		return
	_say("FREI %d von %d Packern" % [free, game.staff.pickers()])
	# Gerechnet wie Game._let_staff_work, sonst gilt Ware als greifbar, die das Personal nicht nehmen darf.
	var left := {}
	for pallet: Pallet in game._all_pallets() + game.staff_cargo():
		var open := game.flow.phase < 2 or (pallet.collision_layer != 0 and game.flow.is_pickable(pallet))
		if open and not pallet.is_reserve():
			var there := pallet.contents()
			for good: StringName in there:
				left[good] = left.get(good, 0) + there[good]
	var rush := game.rush_order()
	if rush:
		for good: StringName in rush.lines:
			left[good] = left.get(good, 0) - rush.lines[good]
	var own := Guide.left_work(game)
	var begun: Order = own.get("order")
	if begun and begun != rush:
		for good: StringName in begun.lines:
			left[good] = left.get(good, 0) - maxi(begun.lines[good] - int(own.have.get(good, 0)), 0)
	# Was andere gerade packen, ist vergeben.
	for order in game.orders:
		if order.helper >= 0:
			var picked := game.crew.picked(order)
			for good: StringName in order.lines:
				left[good] = left.get(good, 0) - order.lines[good] + picked.get(good, 0)
	var could := false
	for order in game.orders:
		if order.helper >= 0:
			continue
		var why := ""
		if order.packed:
			why = "schon gepackt"
		elif order == game.rush_order():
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
	_wasted = _wasted + 1 if could and game.flow.can_pack() else 0
	if _wasted == 3:
		_faults.append("Packer frei trotz packbarem Auftrag ab %d s" % (_second - 2 * EVERY))


## Was dem Gerät im Weg stehen könnte.
func _tell_around(vehicle: Vehicle) -> void:
	for thing: Node3D in game.get_tree().get_nodes_in_group("pallets") + game.get_tree().get_nodes_in_group("vehicles") + ([game.player] as Array[Node]) + game.crew.members():
		if thing != vehicle and thing.global_position.distance_to(vehicle.global_position) < 6.0:
			print("        in der Nähe: %s bei %s%s" % [thing.title if thing is Vehicle else "Spieler" if thing == game.player else thing.nickname if thing is CrewMember else "Palette %s" % thing.contents(),
					thing.global_position.snappedf(0.1), ", verladen für #%d" % thing.staged.number if thing is Pallet and thing.staged is Order else ""])


func _tell(member: Variant) -> void:
	var errand: Variant = member.get("errand")
	if errand == null or errand._duty == null:
		return
	var duty: Duty = errand._duty
	print("        bei %s, Schritt %d von %d: %s" % [member.global_position.snappedf(0.1), duty.at, duty.steps.size(), duty.steps[mini(duty.at, duty.steps.size() - 1)] if duty.steps else "-"])
	var drive: Variant = errand.drive
	if drive and drive.vehicle:
		print("        Gerät bei %s, Drehung %.2f, blockiert %.1f s, Ergebnis %s" % [drive.vehicle.global_position.snappedf(0.1), drive.vehicle.global_rotation.y, drive._blocked, drive.result])
