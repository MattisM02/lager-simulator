class_name PlansTogether
extends RefCounted
## Was Gäste außerhalb des Ladens vorschlagen: Bauen, Versetzen und Abreißen als Umriss in der Planung, dazu Ware, Halle, Anruf und Ansage.
## Der Host nimmt an oder lehnt ab. Hat er den Einkauf freigegeben (DayTogether.free), geschieht es sofort.

const BUILD := &"bauen"
const MOVE := &"versetzen"
const DEMOLISH := &"abriss"
const GOOD := &"ware"
const HALL := &"halle"
const CALL := &"anruf"
const RADIO := &"funk"

## Nummer -> [wer, was, Ding aus Planner.ITEMS, wohin, Drehung, woher]
var plans := {}
## „ware aepfel“, „halle “ … -> [wer, …]
var asks := {}

var _net: NetSession
var _next := 1
## Nummer oder Schlüssel -> Zeit des letzten Vorschlags
var _since := {}
var _told := {}


func _init(net: NetSession) -> void:
	_net = net


static func key(what: StringName, id: StringName = &"") -> String:
	return "%s %s" % [what, id]


## Wer das gerade vorschlägt. Allein immer niemand.
static func who(what: StringName, id: StringName = &"") -> Array:
	return NetSession.current.plans.asks.get(key(what, id), []) if NetSession.current else []


## Getan: Der Vorschlag ist erledigt. Ohne Runde geschieht nichts.
static func done(what: StringName, id: StringName = &"") -> void:
	if NetSession.current and NetSession.current.hosts:
		NetSession.current.plans._drop(key(what, id))


## Der Umriss unter dieser Stelle, 0 = keiner.
func at(place: Vector3) -> int:
	for nr: int in plans:
		var plan: Array = plans[nr]
		var size: Vector3 = Planner.ITEMS[plan[2]].size
		var spot: Vector3 = plan[3]
		var off := (place - spot).rotated(Vector3.UP, -plan[4])
		if absf(off.x) < size.x / 2 and absf(off.z) < size.z / 2:
			return nr
	return 0


# --- Beim Gast --------------------------------------------------------------------------------------


func suggest(what: StringName, item: StringName, to: Vector3, yaw: float, from := Vector3.ZERO) -> void:
	_ask(&"plan", [what, item, to, yaw, from])


func ask(what: StringName, id: StringName = &"") -> void:
	_ask(&"suggest", [what, id])


## Nimmt einen eigenen Umriss zurück, ohne Nummer den letzten.
func take_back(nr := 0) -> bool:
	var own := plans.keys().filter(func(each: int) -> bool: return plans[each][0] == _net.me and nr in [0, each])
	if own:
		_ask(&"unplan", [own.max()])
	return not own.is_empty()


func _ask(what: StringName, args: Array) -> void:
	if _net.world is GuestWorld:
		(_net.world as GuestWorld).ask(what, args)


func follow(state: Array) -> void:
	plans = state[0]
	asks = state[1]


# --- Beim Host --------------------------------------------------------------------------------------


func shared() -> Array:
	return [plans.duplicate(true), asks.duplicate(true)]


func tick() -> void:
	for id: Variant in _since.keys():
		if _net.clock - _since[id] > NetRules.PLAN_LIFE:
			_drop(id)


func forget(peer: int) -> void:
	_told.erase(peer)
	for nr: int in plans.keys():
		if plans[nr][0] == peer:
			_drop(nr)
	for id: String in asks.keys():
		asks[id].erase(peer)
		if asks[id].is_empty():
			_drop(id)


func on_plan(peer: int, args: Array) -> void:
	var what: StringName = args[0]
	var item: StringName = args[1]
	var to := args[2] as Vector3
	if what not in [BUILD, MOVE, DEMOLISH] or not Planner.ITEMS.has(item) or absf(to.x) > 500.0 or absf(to.z) > 500.0:
		return
	var plan := [peer, what, item, Vector3(to.x, 0, to.z), wrapf(args[3], -PI, PI), args[4]]
	var trouble := _trouble(plan)
	if trouble:
		_world()._tell_one(peer, trouble)
		return
	if _net.together.free:
		_carry_out(plan)
		return
	for nr: int in plans:
		if plans[nr].slice(0, 3) == plan.slice(0, 3) and (plans[nr][3] as Vector3).distance_to(plan[3]) < 0.1:
			# Noch einmal dasselbe nimmt es zurück.
			_drop(nr)
			return
	var own := plans.keys().filter(func(nr: int) -> bool: return plans[nr][0] == peer)
	if own.size() >= NetRules.PLANS_MOST:
		_drop(own.min())
	plans[_next] = plan
	_since[_next] = _net.clock
	_next += 1
	_tell(peer, title(plan))


func on_unplan(peer: int, nr: int) -> void:
	if plans.has(nr) and plans[nr][0] == peer:
		_drop(nr)


func on_suggest(peer: int, what: StringName, id: StringName) -> void:
	var text := ""
	match what:
		GOOD:
			if id in Goods.listed():
				text = Goods.title(id)
		HALL:
			text = tr("Halle ausbauen") if id == &"" and _game().hall.south < Hall.MAX_SOUTH else ""
		CALL:
			text = tr("Kunden anrufen") if id == &"" and _game().can_call() else ""
		RADIO:
			text = tr(Briefing.FOCUS[id].name) if Briefing.FOCUS.has(id) and _game().day.can_radio() and id != _game().day.focus else ""
	if text == "":
		return
	if _net.together.free:
		match what:
			GOOD: _game().order_goods(id)
			HALL: _game().extend_hall()
			CALL: _game().call_customer()
			RADIO: _game().day.change_focus(id)
		return
	var name := key(what, id)
	if peer in asks.get(name, []):
		asks[name].erase(peer)
		if asks[name].is_empty():
			_drop(name)
		return
	asks.get_or_add(name, []).append(peer)
	_since[name] = _net.clock
	_tell(peer, text)


## Der Host ist einverstanden. Geht es nicht mehr, steht da, warum, und der Umriss bleibt.
func accept(nr: int) -> bool:
	if not plans.has(nr) or not _carry_out(plans[nr]):
		return false
	_drop(nr)
	return true


func decline(nr: int) -> void:
	if plans.has(nr):
		_world()._tell_one(plans[nr][0], tr("Abgelehnt: %s") % title(plans[nr]))
		_drop(nr)


## „Regal“, „Regal versetzen“, „Regal abreißen“
func title(plan: Array) -> String:
	var item := tr(Planner.ITEMS[plan[2]].name)
	return item if plan[1] == BUILD else (tr("%s versetzen") if plan[1] == MOVE else tr("%s abreißen")) % item


func _trouble(plan: Array) -> String:
	var planner := _planner()
	var rack := planner.rack_at(plan[5] if plan[1] == MOVE else plan[3]) if plan[1] != BUILD else null
	match plan[1]:
		BUILD:
			return planner.problem(plan[2], plan[3], plan[4]) if not _net.together.free or _game().money >= Planner.ITEMS[plan[2]].price else "Zu teuer"
		MOVE:
			return planner.problem(plan[2], plan[3], plan[4], rack) if rack and rack.kind() == plan[2] else "Hier steht nichts"
	if rack == null or rack.kind() != plan[2]:
		return "Hier steht nichts"
	return "" if rack.is_empty() else tr("Erst %s leer räumen") % tr(Planner.STORES[rack.kind()].the)


func _carry_out(plan: Array) -> bool:
	var planner := _planner()
	match plan[1]:
		BUILD:
			return planner.place(plan[2], plan[3], plan[4])
		MOVE:
			var rack := planner.rack_at(plan[5])
			return rack != null and planner.move_rack(rack, plan[3], plan[4])
	return planner.demolish(plan[3])


func _drop(id: Variant) -> void:
	if id is int:
		plans.erase(id)
	else:
		asks.erase(id)
	_since.erase(id)


func _tell(peer: int, text: String) -> void:
	if _net.clock - _told.get(peer, -INF) > NetRules.WANT_EVERY:
		_told[peer] = _net.clock
		_world().suggested(peer, tr("%s schlägt vor: %s") % [_net.people.get(peer, ""), text])


func _world() -> HostWorld:
	return _net.world as HostWorld


func _game() -> Game:
	return _world()._game


func _planner() -> Planner:
	return _game().get_node("Planner")
