class_name DayTogether
extends RefCounted
## Der gemeinsame Arbeitstag: was die Leute sich in der Besprechung wünschen, wer ausgestempelt hat, wer mit dem Tag fertig ist.
## Entschieden wird beim Host, Gäste sehen denselben Stand und bitten über ask(). Allein in der Runde wartet niemand auf jemanden.

## Karten der Besprechung und was sich wer davon wünscht: Nummer -> id.
var cards: Array = []
var wishes := {}
## Wer ausgestempelt hat und wer in der Bilanz auf den nächsten Tag wartet: Nummer -> true.
var stamped := {}
var ready := {}
## So lange (s) wird auf die anderen noch gewartet.
var left := 0.0
## Die Tagesbilanz, für alle dieselbe.
var result := {}
## Vorschläge für den Laden: id -> [Nummern]. free: Gäste kaufen ohne zu fragen.
var wants := {}
var free := false

var _net: NetSession
var _paid := {}
var _told := {}


func _init(net: NetSession) -> void:
	_net = net


func game() -> Game:
	return _net.world._game if _net.world else null


# --- Für alle ---------------------------------------------------------------------------------------


## Auf wen noch gewartet wird, als Namen.
func missing(done: Dictionary) -> String:
	return ", ".join(_net.people.keys().filter(func(peer: int) -> bool: return not done.has(peer)).map(func(peer: int) -> String: return _net.people[peer]))


## „Warten auf Ada · 40“
func waiting_text(done: Dictionary) -> String:
	return tr("Warten auf %s · %d") % [missing(done), ceili(left)]


func stamp() -> void:
	_act(&"stamp", [])


func finish() -> void:
	_act(&"ready", [])


func home(calm: float, kindness := 0, way := 1.0) -> void:
	_act(&"home", [calm, kindness, way])


## Dieselbe Karte noch einmal nimmt den Wunsch zurück.
func wish(id: StringName) -> void:
	_act(&"wish", [id])


func want(id: StringName) -> void:
	_act(&"buy", [id])


## way: Endet die Fahrt früher, zählt der gefahrene Teil.
func ride_share(calm: float, kindness := 0, way := 1.0) -> int:
	return roundi(Drive.bonus(calm, int(result.get("earned", 0)), clampi(kindness, 0, NetRules.RIDE_KIND_MOST)) * clampf(way, 0.0, 1.0) / float(_net.people.size()))


## Der nächste Tag beginnt bald, und man selbst ist noch nicht fertig: Restzeit (s), sonst −1.
func soon() -> int:
	return ceili(left) if ready and not ready.has(_net.me) and left <= NetRules.RIDE_WARN else -1


func _act(what: StringName, args: Array) -> void:
	if _net.hosts:
		act(0, what, args)
	elif _net.world:
		(_net.world as GuestWorld).ask(what, args)


# --- Beim Host --------------------------------------------------------------------------------------


## Führt aus, was jemand am gemeinsamen Tag tut, wenn es gerade geht. Wo jemand steht, hat HostWorld geprüft.
func act(peer: int, what: StringName, args: Array) -> void:
	var day := game().day
	match what:
		&"stamp":
			if day.phase == Day.Phase.MORNING:
				day._stamp()
			elif day.phase == Day.Phase.WORK and day.running and day.is_over() and not stamped.has(peer):
				_mark(stamped, peer, NetRules.STAMP_WAIT, "%s hat ausgestempelt")
		&"wish":
			if day.phase == Day.Phase.MEETING and args[0] in cards:
				if wishes.get(peer) == args[0]:
					wishes.erase(peer)
				else:
					wishes[peer] = args[0]
		&"home":
			if day.phase in [Day.Phase.EVENING, Day.Phase.HOME] and result and not _paid.has(peer):
				_paid[peer] = true
				var share := ride_share(args[0], args[1], args[2])
				if share > 0:
					game().pay_goal(share)
		&"ready":
			if day.phase in [Day.Phase.EVENING, Day.Phase.HOME] and not ready.has(peer):
				_mark(ready, peer, NetRules.DAY_WAIT, "")
		&"buy":
			_buy(peer, args[0])


func _mark(list: Dictionary, peer: int, wait: float, text: String) -> void:
	if list.is_empty():
		left = wait
	list[peer] = true
	if text and missing(list):
		_net.say(text, _net.people.get(peer, ""))
	tick(0.0)


func tick(delta: float) -> void:
	if not game():
		return
	left = maxf(left - delta, 0.0)
	# Was es nicht mehr zu kaufen gibt, etwa weil das andere von beiden gekauft ist, schlägt auch niemand mehr vor.
	for id: StringName in wants.keys():
		if not game().progress.is_open(id):
			wants.erase(id)
	var day := game().day
	if stamped and (left <= 0.0 or missing(stamped) == ""):
		stamped = {}
		day._stamp_out()
	elif ready and (left <= 0.0 or missing(ready) == ""):
		day.next_morning()


func new_day() -> void:
	stamped = {}
	ready = {}
	result = {}
	_paid = {}
	wishes = {}
	cards = []


func forget(peer: int) -> void:
	for list: Dictionary in [stamped, ready, wishes, _paid, _told]:
		list.erase(peer)
	for id: StringName in wants.keys():
		_drop_want(id, peer)


func _drop_want(id: StringName, peer: int) -> void:
	wants[id].erase(peer)
	if wants[id].is_empty():
		wants.erase(id)


func _buy(peer: int, id: StringName) -> void:
	var progress := game().progress
	if not Progress.UPGRADES.has(id) or not progress.is_unlocked(id) or progress.is_maxed(id):
		return
	var who: String = _net.people.get(peer, "")
	if free:
		if game().money < progress.price(id):
			(_net.world as HostWorld)._tell_one(peer, "Zu teuer")
		elif game().buy_upgrade(id):
			game().message.emit(tr("%s hat gekauft: %s") % [who, tr(Progress.UPGRADES[id].name)])
		return
	if wants.has(id) and peer in wants[id]:
		_drop_want(id, peer)
		return
	wants.get_or_add(id, []).append(peer)
	# Wer schnell hintereinander tippt, füllt dem Host nicht den Bildschirm.
	if _net.clock - _told.get(peer, -INF) > NetRules.WANT_EVERY:
		_told[peer] = _net.clock
		(_net.world as HostWorld).suggested(peer, tr("%s schlägt vor: %s") % [who, tr(Progress.UPGRADES[id].name)])


func shared() -> Array:
	var meeting := game().day.meeting
	return [meeting.is_open, meeting.choice, cards.duplicate(), wishes.duplicate(), stamped.keys(), ready.keys(), ceili(left), result.duplicate(true),
			wants.duplicate(true), free]


# --- Beim Gast --------------------------------------------------------------------------------------


func follow(state: Array) -> void:
	cards = state[2]
	wishes = state[3]
	stamped = _as_set(state[4])
	ready = _as_set(state[5])
	left = state[6]
	result = state[7]
	wants = state[8]
	free = state[9]
	game().day.meeting.follow(state[0], state[1])


func _as_set(list: Array) -> Dictionary:
	var made := {}
	for peer: int in list:
		made[peer] = true
	return made
