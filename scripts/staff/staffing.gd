class_name Staffing
extends Node
## Einteilung des Personals: wer welche Rolle hat (Balance.ROLES), welche Aufgabe, welches Gerät, und warum jemand wartet.
## Die Köpfe je Rolle zählt progress (count), gekauft wird wie ein Ausbau. Hier steht, wer davon wer ist.
## Umteilen geht jederzeit: move() und assign() wechseln die Rolle, set_task() legt innerhalb der Rolle fest, was jemand tut.
## Ohne feste Aufgabe ist man Springer und hilft, wo es klemmt, in der Reihenfolge von Balance.STAFF[rolle].tasks.
## Geräte gehören dem Betrieb: Wer eingestellt wird, bringt seines mit; fehlt beim Umteilen eines, wird es gekauft.

## Zahlen oder Einteilung haben sich geändert.
signal changed

const NAMES: Array[String] = ["Ayla", "Jonas", "Mira", "Emre", "Lotte", "Piotr", "Nele", "Sami", "Isabella", "Tarek", "Greta", "Milan",
		"Hanna", "Deniz", "Ronja", "Oskar", "Yara", "Bruno", "Elif", "Karl", "Smilla", "Anton", "Leyla", "Fiete", "Noor", "Henri"]
## Rollen, die packen: Sie teilen sich die Leute des Crew-Knotens, in dieser Reihenfolge.
const PICKERS: Array[StringName] = [&"personal", &"kommi_hand", &"kommi_doppel", &"kuehl_profi"]
## So oft je Sekunde wird nachgesehen, wer wartet.
const WATCH := 0.5

## Je Person {post, task, name, transit, from}; task &"" = Springer. Die Reihenfolge bleibt, solange niemand geht.
## transit: Wer die Rolle wechselt, ist noch unterwegs – der CrewMember, der zum neuen Gerät geht, oder der Stower, der
## seinen Stapler erst abstellt. Bis dahin zählt die Person in der neuen Rolle noch nicht mit.
var _people: Array[Dictionary] = []
## Geräte des Betriebs fürs Personal: Art -> Anzahl.
var gear := {}
## So viele alte Ausbauten „einlagerer“ sind schon zu Gabelstaplerfahrern geworden.
var _legacy := 0
## Lohn, der zuletzt zum Feierabend abging.
var last_wages := 0
var _stowers: Array[Stower] = []
var _watch := 0.0
## Je Person {idle, waits, doing}, siehe people().
var _states: Array[Dictionary] = []
var _named := 0

@onready var _game: Game = get_parent()


func _ready() -> void:
	name = "Staff"
	_game.day.ended.connect(_pay_wages)


func _physics_process(delta: float) -> void:
	_sync()
	_watch -= delta
	if _watch <= 0.0:
		_watch = WATCH
		_look()


# --- Zählen und einstellen --------------------------------------------------------------------------


static func role_of(post: StringName) -> StringName:
	return Balance.STAFF[post].role


static func device_of(post: StringName) -> StringName:
	return Balance.STAFF[post].device


static func tasks_of(post: StringName) -> Array:
	return Balance.STAFF[post].tasks


func count_of(post: StringName) -> int:
	return _game.progress.count(post)


## Alle, die gerade packen, über alle Rollen. Wer noch zu seinem neuen Platz unterwegs ist, zählt nicht.
func pickers() -> int:
	_sync()
	return _people.filter(func(person: Dictionary) -> bool: return person.post in PICKERS and not _in_transit(person)).size()


## Tempo des k-ten Packers gegenüber dem Kommissionierer mit Ameise; ohne Gerät geht es zu Fuß.
func picker_pace(k: int) -> float:
	var index := _picker(k)
	if index < 0:
		return 1.0
	return Balance.ROLES[_people[index].post].pace if has_gear(index) else Balance.STAFF_ON_FOOT


func hire(post: StringName) -> bool:
	if not Balance.ROLES.has(post) or not _game.buy_upgrade(post):
		return false
	_sync()
	return true


## Entlässt den zuletzt Eingestellten dieser Rolle. Sein Gerät bleibt im Betrieb.
func dismiss(post: StringName) -> bool:
	if count_of(post) <= 0:
		return false
	_game.progress.owned[post] = count_of(post) - 1
	_sync()
	return true


## Einer wechselt die Rolle: der Letzte, der in from ist.
func move(from: StringName, to: StringName) -> bool:
	for index in range(_people.size() - 1, -1, -1):
		if _people[index].post == from:
			return assign(index, to)
	return false


## Diese Person wechselt die Rolle. Sie beendet ihren Handgriff und geht zum neuen Gerät. Ist keines frei, wird es gekauft;
## reicht das Geld nicht, wartet sie ohne Gerät (waits = &"geraet"), bis buy_gear() eines bringt.
func assign(index: int, post: StringName) -> bool:
	_sync()
	if index < 0 or index >= _people.size() or not Balance.ROLES.has(post):
		return false
	var person := _people[index]
	if person.post == post:
		return true
	var progress := _game.progress
	if not _is_open(post) or count_of(post) >= int(Balance.ROLES[post].max):
		return false
	var kind := device_of(post)
	if _needed(kind) + 1 > int(gear.get(kind, 0)):
		buy_gear(kind)
	progress.owned[person.post] = count_of(person.post) - 1
	progress.owned[post] = count_of(post) + 1
	var was_picker: bool = person.post in PICKERS
	if was_picker != (post in PICKERS) and not _in_transit(person):
		if was_picker:
			# Legt ab und geht zu Fuß zum Stapler; erst dort steigt er auf.
			person.transit = _game.crew.send_away(_picker_number(index), Stower.HOMES[-1])
		else:
			# Stellt erst seinen Stapler ab; von dort kommt er zu Fuß.
			var drivers := _drivers(person.post)
			person.transit = _stowers[drivers.size() - 1] if drivers.size() <= _stowers.size() else null
	person.post = post
	person.task = &""
	# Wer wechselt, reiht sich hinten ein: So bleibt die Reihenfolge der Packer die ihrer Körper.
	_people.remove_at(index)
	_people.append(person)
	_states.remove_at(index)
	_states.append({"idle": false, "waits": &"", "doing": &"wechselt"})
	_arrange()
	changed.emit()
	return true


## Legt fest, was jemand innerhalb seiner Rolle tut; &"" macht ihn wieder zum Springer.
func set_task(index: int, task: StringName) -> bool:
	_sync()
	if index < 0 or index >= _people.size() or (task != &"" and task not in tasks_of(_people[index].post)):
		return false
	_people[index].task = task
	_arrange()
	changed.emit()
	return true


## Nächste Wahl für jemanden, den man anspricht: Springer, dann jede Aufgabe seiner Rolle.
func next_task(index: int) -> StringName:
	var choices: Array = [&""] + tasks_of(_people[index].post)
	return choices[(choices.find(_people[index].task) + 1) % choices.size()]


func price_of_gear(kind: StringName) -> int:
	return Balance.STAFF_GEAR[kind]


## Kauft ein Gerät dieser Art fürs Personal.
func buy_gear(kind: StringName) -> bool:
	if not Balance.STAFF_GEAR.has(kind) or not _game.pay(price_of_gear(kind)):
		return false
	gear[kind] = int(gear.get(kind, 0)) + 1
	changed.emit()
	return true


## Hat diese Person ein Gerät? Wer länger dabei ist, kommt zuerst dran.
func has_gear(index: int) -> bool:
	var kind := device_of(_people[index].post)
	var before := 0
	for i in index:
		if device_of(_people[i].post) == kind:
			before += 1
	return before < int(gear.get(kind, 0))


func wages() -> int:
	return _game.progress.wages()


# --- Für die Oberfläche -----------------------------------------------------------------------------


## Je Rolle eine Zeile, in der Reihenfolge von Balance.ROLES:
## {id, name, role, device, count, most, price, wage, idle, waits, level, tasks}
func posts() -> Array[Dictionary]:
	_sync()
	var result: Array[Dictionary] = []
	var progress := _game.progress
	for post: StringName in Balance.ROLES:
		var idle := 0
		var waits := &""
		for index in _people.size():
			if _people[index].post == post and _states[index].idle:
				idle += 1
				if waits == &"":
					waits = _states[index].waits
		var data: Dictionary = Balance.ROLES[post]
		result.append({"id": post, "name": data.name, "role": role_of(post), "device": device_of(post), "count": count_of(post),
				"most": data.max, "price": progress.price(post), "wage": progress.wage(post), "idle": idle, "waits": waits,
				"level": 0 if _is_open(post) else int(data.level), "tasks": tasks_of(post)})
	return result


## Je Person: {index, name, post, role, device, task, fixed, doing, idle, waits, gear, member}.
## task: feste Aufgabe oder &"springer". doing: was sie gerade tut, &"" = nichts.
## waits: &"" / &"ware" / &"geraet" / &"auftrag" (nichts zu tun) / &"platz" / &"weg".
## member: der CrewMember oder der Stower, der sie darstellt, sonst null.
func people() -> Array[Dictionary]:
	_sync()
	var result: Array[Dictionary] = []
	for index in _people.size():
		var person := _people[index]
		result.append({"index": index, "name": person.name, "post": person.post, "role": role_of(person.post), "device": device_of(person.post),
				"task": person.task if person.task != &"" else &"springer", "fixed": person.task != &"", "doing": _states[index].doing,
				"idle": _states[index].idle, "waits": _states[index].waits, "gear": has_gear(index),
				"member": person.transit if _in_transit(person) else _body(index)})
	return result


## Offene Arbeit je Aufgabe, für „wo klemmt es“: Aufträge ohne Packer, leere Greifplätze mit Reserve, Paletten im Wareneingang.
func backlog(task: StringName) -> int:
	match task:
		&"packen":
			return _game.orders.filter(func(order: Order) -> bool: return order.helper < 0).size()
		&"nachstellen":
			return _game.refill_needs().filter(func(need: Dictionary) -> bool: return need.state == &"leer").size()
		&"einlagern", &"annahme":
			return get_tree().get_nodes_in_group("pallets").filter(func(pallet: Pallet) -> bool: return pallet.brings_bonus() and not pallet.crates.is_empty()).size()
	return 0


## Wer zu einem CrewMember oder Stower gehört, -1 wenn niemand.
func index_of(body: Node) -> int:
	for index in _people.size():
		if _body(index) == body:
			return index
	return -1


func stowers() -> Array[Stower]:
	return _stowers


# --- Spielstand -------------------------------------------------------------------------------------


func to_save() -> Dictionary:
	return {"people": _people.map(func(person: Dictionary) -> Array: return [person.post, person.task, person.name]), "gear": gear.duplicate(),
			"legacy": _legacy, "named": _named}


## Ältere Spielstände kennen nur Köpfe je Rolle: Daraus entstehen die Leute, der Einlagerer wird Gabelstaplerfahrer.
func from_save(data: Dictionary) -> void:
	_people.clear()
	for entry: Array in data.get("people", []):
		if Balance.STAFF.has(entry[0]):
			_people.append({"post": entry[0], "task": entry[1] if entry[1] in tasks_of(entry[0]) else &"", "name": entry[2], "transit": null})
	gear = (data.get("gear", {}) as Dictionary).duplicate()
	_legacy = data.get("legacy", 0)
	_named = data.get("named", _people.size())
	_sync()


# --- Innen ------------------------------------------------------------------------------------------


func _is_open(post: StringName) -> bool:
	var progress := _game.progress
	var data: Dictionary = Balance.ROLES[post]
	if progress.level < int(data.level):
		return false
	for id: StringName in data.get("needs", {}):
		if progress.count(id) < int(data.needs[id]):
			return false
	return true


## So viele Leute brauchen ein Gerät dieser Art.
func _needed(kind: StringName) -> int:
	return _people.filter(func(person: Dictionary) -> bool: return device_of(person.post) == kind).size()


## Gleicht die Leute mit den Köpfen je Rolle ab: Wer neu ist, bekommt Namen und Gerät, wer geht, geht zuletzt Gekommene zuerst.
func _sync() -> void:
	var progress := _game.progress
	var legacy := progress.count(&"einlagerer")
	if legacy > _legacy:
		progress.owned[&"fahrer_stapler"] = count_of(&"fahrer_stapler") + legacy - _legacy
	_legacy = legacy
	var moved := false
	for post: StringName in Balance.ROLES:
		var there := _people.filter(func(person: Dictionary) -> bool: return person.post == post).size()
		while there < count_of(post):
			_people.append({"post": post, "task": &"", "name": NAMES[_named % NAMES.size()], "transit": null})
			_named += 1
			there += 1
			gear[device_of(post)] = maxi(int(gear.get(device_of(post), 0)), _needed(device_of(post)))
			moved = true
		for index in range(_people.size() - 1, -1, -1):
			if there <= count_of(post):
				break
			if _people[index].post == post:
				_people.remove_at(index)
				there -= 1
				moved = true
	for person in _people:
		if person.transit != null and not _in_transit(person):
			if is_instance_valid(person.transit) and person.transit is Stower:
				_game.crew.arrive_at = (person.transit as Stower).left_at
			person.transit = null
			moved = true
	if moved or _states.size() != _people.size():
		_arrange()
		changed.emit()


## Noch unterwegs zum neuen Platz?
func _in_transit(person: Dictionary) -> bool:
	var body: Variant = person.get("transit")
	if body == null or not is_instance_valid(body) or (body as Node).is_queued_for_deletion():
		return false
	return (body as Stower).truck != null and not (body as Stower).hired if body is Stower else true


## Verteilt Fahrer auf ihre Stapler und sagt jedem, was er darf.
func _arrange() -> void:
	_states.resize(_people.size())
	for index in _people.size():
		if _states[index] == null or _states[index].is_empty():
			_states[index] = {"idle": false, "waits": &"", "doing": &""}
	var drivers := _drivers(&"fahrer_stapler")
	while _stowers.size() < drivers.size():
		var he: Stower = _game.stower if _stowers.is_empty() else Stower.new(_game, _stowers.size())
		if he.get_parent() == null:
			_game.add_child(he)
		_stowers.append(he)
	for k in _stowers.size():
		var he := _stowers[k]
		he.hired = k < drivers.size() and has_gear(drivers[k]) and not _in_transit(_people[drivers[k]])
		if k < drivers.size():
			var person := _people[drivers[k]]
			he.nickname = person.name
			he.tasks.assign(tasks_of(person.post) if person.task == &"" else [person.task])


func _drivers(post: StringName) -> Array[int]:
	var result: Array[int] = []
	for index in _people.size():
		if _people[index].post == post:
			result.append(index)
	return result


## Der k-te Packer in der Reihenfolge der Leute, -1 wenn es ihn nicht gibt. So zählt auch der Crew-Knoten.
func _picker(k: int) -> int:
	for index in _people.size():
		if _people[index].post in PICKERS and not _in_transit(_people[index]):
			if k == 0:
				return index
			k -= 1
	return -1


func _picker_number(index: int) -> int:
	var k := 0
	while _picker(k) >= 0:
		if _picker(k) == index:
			return k
		k += 1
	return -1


func _body(index: int) -> Node:
	var post: StringName = _people[index].post
	if post == &"fahrer_stapler":
		var k := _drivers(post).find(index)
		return _stowers[k] if k < _stowers.size() else null
	var k := _picker_number(index)
	var members := _game.crew.members() if _game.crew else [] as Array[CrewMember]
	return members[k] if k >= 0 and k < members.size() else null


## Wer steht, und warum.
func _look() -> void:
	if _states.size() != _people.size():
		_arrange()
	var open := _game.orders.filter(func(order: Order) -> bool: return order.helper < 0 and order.quirks.is_empty() and not (order.job and order.job.own))
	var working := _game.day.is_working()
	var before := _states.duplicate(true)
	for index in _people.size():
		var post: StringName = _people[index].post
		var state := {"idle": true, "waits": &"auftrag", "doing": &""}
		if _in_transit(_people[index]):
			state = {"idle": false, "waits": &"", "doing": &"wechselt"}
		elif not has_gear(index) and post not in PICKERS:
			state.waits = &"geraet"
		elif post == &"fahrer_stapler":
			var he := _body(index) as Stower
			if he and he.truck:
				state.doing = he.doing
				state.idle = he.doing == &""
				state.waits = he.waits if state.idle else &""
		elif post in PICKERS:
			var k := _picker_number(index)
			if _game.orders.any(func(order: Order) -> bool: return order.helper == k):
				state = {"idle": false, "waits": &"", "doing": &"packen"}
			elif not has_gear(index):
				state.waits = &"geraet"
			elif not open.is_empty():
				# Aufträge sind da, aber niemand nimmt sie: Am Greifplatz fehlt Ware.
				state.waits = &"ware"
		# Fürs Verladen und die Annahme mit dem BT gibt es noch keinen Ablauf: Bis dahin stehen diese Fahrer bereit.
		if not working and state.idle:
			state.waits = &""
		_states[index] = state
	if before != _states:
		changed.emit()


func _pay_wages(result: Dictionary) -> void:
	last_wages = _game.progress.wages_due(_game.money, 1.0)
	_game.money -= last_wages
	result["wages"] = last_wages
