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
## Schrifthöhe des Wartegrunds (m) aus der Ferne, und ab welcher Entfernung (m) sie voll gilt.
const MARK_SIZE := 0.42
const MARK_FULL := 20.0
## Kurz und groß über dem Kopf: warum jemand steht.
const WAIT_NAMES := {&"ware": "Ware fehlt", &"geraet": "Kein Gerät", &"platz": "Kein Platz", &"weg": "Kein Weg", &"auftrag": "Frei"}
const TASK_NAMES := {&"packen": "Packen", &"nachstellen": "Nachstellen", &"einlagern": "Einlagern", &"annahme": "Annahme", &"verladen": "Verladen"}
## Wer in einer Rolle alles macht, heißt nach ihr.
const ROLE_NAMES := {&"kommissionierer": "Packen", &"stapler": "Stapler", &"bt": "BT", &"kuehle": "Kühle"}
const GEAR_NAMES := {&"hand": "Hand-Ameise", &"bt": "Ameise", &"lange_ameise": "Lange Ameise", &"langer_bt": "BT", &"stapler": "Gabelstapler"}
## Zwischen diesen Arbeiten wechselt, wen man anspricht; Packer bleiben bei ihrer Art zu packen.
const CHOICES: Array[StringName] = [&"personal", &"fahrer_stapler", &"fahrer_bt"]

## Je Person {post, task, name, transit, home, idle_for}; task &"" = Springer. Die Reihenfolge bleibt, solange niemand geht.
## home: die Rolle, in die man sie gestellt hat. Ein Springer, der woanders aushilft, kehrt dorthin zurück.
## transit: Wer die Rolle wechselt, ist noch unterwegs – der CrewMember, der zum neuen Gerät geht, oder der Stower, der
## seinen Stapler erst abstellt. Bis dahin zählt die Person in der neuen Rolle noch nicht mit.
var _people: Array[Dictionary] = []
## Geräte des Betriebs fürs Personal: Art -> Anzahl.
var gear := {}
## So viele alte Ausbauten „einlagerer“ sind schon zu Gabelstaplerfahrern geworden.
var _legacy := 0
var _old_hands := 0
## Ist _legacy schon bestimmt, aus dem Spielstand oder beim ersten Abgleich?
var _seen := false
## Lohn, der zuletzt zum Feierabend abging.
var last_wages := 0
var _stowers: Array[Stower] = []
var _watch := 0.0
## Je Person {idle, waits, doing}, siehe people().
var _states: Array[Dictionary] = []
var _named := 0
## Je Person der Körper, der sie gerade zeigt (CrewMember, Stower oder null); frisch bei jedem Hinsehen.
var _bodies: Array = []
## Fahren und packen die Leute wirklich? Falsch (nur für Proben ohne Halle): Die Kette rechnet ihre Arbeit nach Zeit.
var bodies := true:
	set(value):
		bodies = value
		if is_node_ready():
			_tell_flow()
			_arrange()
var _marks: Array[Label3D] = []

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


## Über jedem, der steht, steht warum.
func _process(_delta: float) -> void:
	var working := _game.day.is_working()
	var camera := get_viewport().get_camera_3d()
	for index in maxi(_people.size(), _marks.size()):
		if index >= _marks.size():
			_marks.append(CrewMember.make_tag(self, Vector3.ZERO))
			_marks[index].modulate = Color(1.0, 0.8, 0.3)
			# Eine Zeile über dem Namensschild, auch von oben gesehen.
			_marks[index].offset = Vector2(0, 104)
		var mark := _marks[index]
		var body: Variant = _bodies[index] if index < _bodies.size() and index < _people.size() else null
		var state: Dictionary = _states[index] if index < _states.size() and index < _people.size() else {}
		var at := Vector3.INF
		if body != null and is_instance_valid(body) and state.get("idle", false) and working:
			if body is Stower:
				at = (body as Stower).truck.global_position + Vector3(0, 2.35, 0) if (body as Stower).truck else Vector3.INF
			elif state.waits != &"auftrag":
				# Wer am Stehtisch Pause macht, hat das schon auf dem Namensschild.
				at = (body as Node3D).global_position + Vector3(0, 2.0, 0)
		mark.visible = camera != null and at.is_finite() and WAIT_NAMES.has(state.get("waits", &""))
		if mark.visible:
			mark.text = tr(WAIT_NAMES[state.waits])
			mark.global_position = at
			# Aus der Nähe klein, von oben so groß wie die Namensschilder.
			mark.pixel_size = MARK_SIZE * clampf(camera.global_position.distance_to(at) / MARK_FULL, 0.3, 1.0) / mark.font_size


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
## buy = false: nur, wenn ein Gerät frei ist. own = false: Sie hilft nur aus und kehrt als Springer von selbst zurück.
func assign(index: int, post: StringName, buy := true, own := true) -> bool:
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
	if kind != device_of(person.post) and spare(kind) <= 0:
		if not buy:
			return false
		buy_gear(kind)
	progress.owned[person.post] = count_of(person.post) - 1
	progress.owned[post] = count_of(post) + 1
	var was_picker: bool = person.post in PICKERS
	if not _in_transit(person):
		if was_picker and post not in PICKERS:
			# Legt ab und geht zu Fuß zum neuen Gerät; erst dort steigt er auf.
			person.transit = _game.crew.send_away(_picker_number(index), Stower.homes()[-1])
		elif person.post == &"fahrer_stapler":
			# Stellt erst seinen Stapler ab; von dort kommt er zu Fuß.
			var drivers := _drivers(person.post)
			person.transit = _stowers[drivers.size() - 1] if drivers.size() <= _stowers.size() else null
	person.post = post
	person.task = &""
	person.idle_for = 0.0
	if own:
		person.home = post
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


## Nächste Aufgabe innerhalb der Rolle: Springer, dann jede Aufgabe.
func next_task(index: int) -> StringName:
	var all: Array = [&""] + tasks_of(_people[index].post)
	return all[(all.find(_people[index].task) + 1) % all.size()]


## Was diese Person sofort übernehmen kann, ohne dass etwas gekauft wird: [[post, task]], task &"" = alles in der Rolle.
## Geräte kauft man in der Personalübersicht (buy_gear) oder beim Umteilen dort (move).
func choices(index: int) -> Array:
	var result := []
	if index < 0 or index >= _people.size():
		return result
	var person := _people[index]
	for choice in CHOICES:
		var post := choice
		if post in PICKERS:
			# Packen mit dem Gerät, das sie hat oder hatte, sonst mit einem, das frei ist.
			post = &""
			for candidate: StringName in [person.post, person.home, &"personal", &"kommi_hand", &"kommi_doppel"]:
				if post == &"" and candidate in PICKERS and _can_take(person, candidate):
					post = candidate
		if post == &"" or not _can_take(person, post):
			continue
		result.append([post, &""])
		if tasks_of(post).size() > 1:
			for task: StringName in tasks_of(post):
				result.append([post, task])
	return result


## Die Wahl nach der jetzigen, leer, wenn es keine andere gibt.
func next_choice(index: int) -> Array:
	var all := choices(index)
	if all.size() < 2:
		return []
	return all[(all.find([_people[index].post, _people[index].task]) + 1) % all.size()]


## Stellt die Person auf die nächste Wahl um. Wahr, wenn sich etwas geändert hat.
func choose_next(index: int) -> bool:
	var next := next_choice(index)
	if next.is_empty():
		return false
	var person := _people[index]
	if not assign(index, next[0], false):
		return false
	# Wer die Rolle wechselt, steht danach hinten.
	return set_task(_people.find(person), next[1])


func title_of(post: StringName, task: StringName) -> String:
	return tr(TASK_NAMES[task]) if task != &"" else tr(ROLE_NAMES[role_of(post)])


## Zeile für den, der die Person anspricht: wer, was jetzt, was als Nächstes. Leer, wenn es nichts zu wählen gibt.
func offer(index: int) -> String:
	var next := next_choice(index)
	if next.is_empty():
		return ""
	var person := _people[index]
	return tr("R  %s: %s  →  %s") % [person.name, title_of(person.post, person.task), title_of(next[0], next[1])]


## Wer vom Personal vor einem steht, -1 wenn niemand. Zählt jeden mit Körper, auch auf dem Stapler.
func person_in_reach(from: Vector3, looking: Vector3, straight := 0.6, reach := 3.2) -> int:
	var best := -1
	var least := reach
	for index in mini(_bodies.size(), _people.size()):
		var at := _place_of(index)
		var gap := at - from
		gap.y = 0.0
		if at.is_finite() and gap.length() < least and gap.normalized().dot(looking) > straight:
			best = index
			least = gap.length()
	return best


## Wer in der Planung unter der Maus ist, -1 wenn niemand.
func person_under(mouse: Vector2, camera: Camera3D) -> int:
	var best := -1
	var least := 44.0
	for index in mini(_bodies.size(), _people.size()):
		var at := _place_of(index)
		if at.is_finite() and not camera.is_position_behind(at) and camera.unproject_position(at + Vector3.UP).distance_to(mouse) < least:
			best = index
			least = camera.unproject_position(at + Vector3.UP).distance_to(mouse)
	return best


func _place_of(index: int) -> Vector3:
	var body: Variant = _bodies[index]
	if body == null or not is_instance_valid(body):
		return Vector3.INF
	if body is Stower:
		return (body as Stower).truck.global_position if (body as Stower).truck else Vector3.INF
	return (body as Node3D).global_position


func price_of_gear(kind: StringName) -> int:
	return Balance.STAFF_GEAR[kind]


## Kauft ein Gerät dieser Art fürs Personal.
func buy_gear(kind: StringName) -> bool:
	if not Balance.STAFF_GEAR.has(kind) or not _game.pay(price_of_gear(kind)):
		return false
	gear[kind] = int(gear.get(kind, 0)) + 1
	changed.emit()
	return true


## Kann diese Person die Rolle sofort übernehmen, ohne dass etwas gekauft wird?
func _can_take(person: Dictionary, post: StringName) -> bool:
	if post == person.post:
		return true
	return _is_open(post) and count_of(post) < int(Balance.ROLES[post].max) and (device_of(post) == device_of(person.post) or spare(device_of(post)) > 0)


## So viele Geräte dieser Art stehen frei.
func spare(kind: StringName) -> int:
	return int(gear.get(kind, 0)) - _needed(kind)


## Für die Oberfläche: je Art {kind, name, count, used, price}. Kaufen mit buy_gear(kind).
func gear_rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for kind: StringName in Balance.STAFF_GEAR:
		result.append({"kind": kind, "name": GEAR_NAMES[kind], "count": int(gear.get(kind, 0)), "used": mini(_needed(kind), int(gear.get(kind, 0))),
				"price": price_of_gear(kind)})
	return result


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
## {id, name, role, device, count, most, price, wage, idle, waits, level, tasks, move_price}
## move_price: was das Gerät kostet, das beim Umteilen in diese Rolle neu gekauft würde, sonst 0.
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
				"level": 0 if _is_open(post) else int(data.level), "tasks": tasks_of(post),
				"move_price": price_of_gear(device_of(post)) if spare(device_of(post)) <= 0 else 0})
	return result


## Je Person: {index, name, post, home, role, device, task, fixed, doing, idle, waits, gear, member}.
## task: feste Aufgabe oder &"springer". doing: was sie gerade tut, &"" = nichts.
## waits: &"" / &"ware" / &"geraet" / &"auftrag" (nichts zu tun) / &"platz" / &"weg".
## member: der CrewMember oder der Stower, der sie darstellt, sonst null.
func people() -> Array[Dictionary]:
	_sync()
	var result: Array[Dictionary] = []
	for index in _people.size():
		var person := _people[index]
		result.append({"index": index, "name": person.name, "post": person.post, "home": person.home, "role": role_of(person.post), "device": device_of(person.post),
				"task": person.task if person.task != &"" else &"springer", "fixed": person.task != &"", "doing": _states[index].doing,
				"idle": _states[index].idle, "waits": _states[index].waits, "gear": has_gear(index),
				"member": person.transit if _in_transit(person) else _body(index)})
	return result


## Offene Arbeit je Aufgabe, für „wo klemmt es“. Gerechnet wird in der Kette (Flow), hier nur weitergereicht.
func backlog(task: StringName) -> int:
	return _game.flow.backlog(task)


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
	return {"people": _people.map(func(person: Dictionary) -> Array: return [person.post, person.task, person.name, person.home]), "gear": gear.duplicate(),
			"legacy": _legacy, "named": _named}


## Ältere Spielstände kennen nur Köpfe je Rolle: Daraus entstehen die Leute, der Einlagerer wird Gabelstaplerfahrer.
func from_save(data: Dictionary) -> void:
	_people.clear()
	for entry: Array in data.get("people", []):
		if Balance.STAFF.has(entry[0]):
			_people.append({"post": entry[0], "task": entry[1] if entry[1] in tasks_of(entry[0]) else &"", "name": entry[2], "transit": null,
					"home": entry[3] if entry.size() > 3 and Balance.STAFF.has(entry[3]) else entry[0], "idle_for": 0.0})
	gear = (data.get("gear", {}) as Dictionary).duplicate()
	# Wer aus einem alten Spielstand schon einen Staplerfahrer mitbringt, bekommt für den Einlagerer keinen zweiten.
	_legacy = data.get("legacy", mini(_game.progress.count(&"einlagerer"), count_of(&"fahrer_stapler")))
	_seen = true
	_old_hands = 0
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
	# Ein Spielstand wird schon gelesen, bevor die Halle steht: Abgeglichen wird, sobald es Leute und Stapler geben kann.
	if not is_node_ready():
		return
	var progress := _game.progress
	var legacy := progress.count(&"einlagerer")
	if not _seen:
		# Ohne Spielstand der Einteilung (neues Spiel, neuer Standort): Wer schon einen Staplerfahrer mitbringt, bekommt für
		# den alten Einlagerer keinen zweiten.
		_seen = true
		_legacy = mini(legacy, count_of(&"fahrer_stapler"))
	if legacy != _legacy:
		progress.owned[&"fahrer_stapler"] = maxi(count_of(&"fahrer_stapler") + legacy - _legacy, 0)
		_old_hands = maxi(_old_hands + legacy - _legacy, 0)
	_legacy = legacy
	var moved := false
	for post: StringName in Balance.ROLES:
		var there := _people.filter(func(person: Dictionary) -> bool: return person.post == post).size()
		while there < count_of(post):
			# Die Einlagerin von früher behält ihren Namen.
			var old := post == &"fahrer_stapler" and _old_hands > 0
			_old_hands -= 1 if old else 0
			_people.append({"post": post, "task": &"", "name": Stower.NAME if old else NAMES[_named % NAMES.size()], "transit": null, "home": post, "idle_for": 0.0})
			_named += 0 if old else 1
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
			if is_instance_valid(person.transit) and person.transit is Stower and person.post in PICKERS:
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
		he.hired = bodies and k < drivers.size() and has_gear(drivers[k]) and not _in_transit(_people[drivers[k]])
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
	if post == &"fahrer_bt":
		var number := _drivers(post).find(index)
		var haulers := _game.crew.haulers() if _game.crew else [] as Array[CrewMember]
		return haulers[number] if number < haulers.size() else null
	var k := _picker_number(index)
	var members := _game.crew.members() if _game.crew else [] as Array[CrewMember]
	return members[k] if k >= 0 and k < members.size() else null


## Die Stapler des Personals fahren wirklich und räumen leere Paletten selbst ab: Das macht die Kette nicht noch einmal nach Zeit.
func _tell_flow() -> void:
	_game.flow.acts[Flow.EINLAGERN] = not bodies
	_game.flow.acts[Flow.NACHSTELLEN] = not bodies
	_game.flow.acts[Flow.HOLEN] = not bodies
	_game.flow.acts[Flow.VERLADEN] = not bodies


## Was der k-te BT-Fahrer darf, Fertiges zuerst; ohne Gerät nichts.
func hauler_tasks(k: int) -> Array:
	var drivers := _drivers(&"fahrer_bt")
	if k >= drivers.size() or not has_gear(drivers[k]):
		return []
	var task: StringName = _people[drivers[k]].task
	return [Flow.VERLADEN, Flow.HOLEN] if task == &"" else [task]


## Wer steht, und warum. Sagt der Kette (Flow) dabei, wie viele Leute mit Gerät je Aufgabe da sind.
func _look() -> void:
	if _states.size() != _people.size():
		_arrange()
	var flow := _game.flow
	_tell_flow()
	var open := _game.orders.filter(func(order: Order) -> bool: return order.helper < 0 and not order.packed and order.quirks.is_empty() and not (order.job and order.job.own))
	# Was die BT-Fahrer gerade fahren.
	var driven: Array[StringName] = []
	var stuck := {}
	for work in flow.open():
		if work.taker >= 100:
			driven.append(work.task)
		elif work.taker == Flow.NOBODY and work.is_blocked():
			stuck[work.task] = true
	var working := _game.day.is_working()
	var before := _states.duplicate(true)
	var hands := {}
	for task: StringName in Flow.TASKS:
		hands[task] = 0
	_bodies.resize(_people.size())
	var helper := -1
	for index in _people.size():
		var person := _people[index]
		var post: StringName = person.post
		var allowed: Array = tasks_of(post) if person.task == &"" else [person.task]
		var state := {"idle": true, "waits": &"auftrag", "doing": &""}
		_bodies[index] = person.transit if _in_transit(person) else _body(index)
		if _in_transit(person):
			state = {"idle": false, "waits": &"", "doing": &"wechselt"}
		elif not has_gear(index) and post not in PICKERS:
			state.waits = &"geraet"
		elif post == &"fahrer_stapler":
			var he := _bodies[index] as Stower
			if he and he.truck:
				state.doing = he.doing
				state.idle = he.doing == &""
				state.waits = he.waits if state.idle else &""
		elif post in PICKERS:
			var k := _picker_number(index)
			# Auf dem Namensschild steht, wie die Person in der Einteilung heißt.
			if _bodies[index] is CrewMember:
				(_bodies[index] as CrewMember).nickname = person.name
			if _game.orders.any(func(order: Order) -> bool: return order.helper == k):
				state = {"idle": false, "waits": &"", "doing": &"packen"}
			elif not open.is_empty():
				# Aufträge sind da, aber niemand nimmt sie: Der Versandstellplatz ist voll, oder am Greifplatz fehlt Ware.
				state.waits = &"platz" if flow.why_waiting(open[0]) == &"kein_platz" else &"ware"
		else:
			if _bodies[index] is CrewMember:
				(_bodies[index] as CrewMember).nickname = person.name
			var k := -1
			for i in driven.size():
				if driven[i] in allowed and k < 0:
					k = i
			if k >= 0:
				state = {"idle": false, "waits": &"", "doing": driven[k]}
				driven.remove_at(k)
			elif allowed.any(func(task: StringName) -> bool: return stuck.has(task)):
				state.waits = &"platz"
		if not _in_transit(person) and (has_gear(index) or post in PICKERS):
			for task: StringName in allowed:
				hands[task] = int(hands.get(task, 0)) + 1
		# Springer, die nichts zu tun haben, sehen sich nach einer Weile woanders um.
		person.idle_for = float(person.idle_for) + WATCH if working and state.idle and person.task == &"" and state.waits in [&"auftrag", &"ware"] else 0.0
		if helper < 0 and float(person.idle_for) >= Balance.STAFF_HELP_AFTER:
			helper = index
		if not working and state.idle:
			state.waits = &""
		_states[index] = state
	# Die Kette zählt selbst, wer eingestellt ist. Gesagt wird ihr nur, wo es davon abweicht: feste Aufgaben, fehlende
	# Geräte, jemand unterwegs.
	for task: StringName in Flow.TASKS:
		var hired := 0
		for post: StringName in Flow.ROLES[Flow.TASKS[task].role]:
			hired += count_of(post)
		if int(hands[task]) == hired:
			flow.people.erase(task)
		else:
			flow.people[task] = hands[task]
	if before != _states:
		changed.emit()
	if helper >= 0:
		_help(helper)


## Ein Springer ohne Arbeit geht dorthin, wo am meisten liegt und ein Gerät frei ist; ist nirgends etwas zu tun, zurück
## in seine eigene Rolle. Gekauft wird dabei nie etwas.
func _help(index: int) -> void:
	var person := _people[index]
	person.idle_for = 0.0
	var best := &""
	var most := 0
	for post: StringName in Balance.STAFF:
		if post == person.post or (role_of(post) == role_of(person.post) and post != person.home) or not _can_take(person, post):
			continue
		var load := 0
		for task: StringName in tasks_of(post):
			load += _load(task)
		if load > most or (load == most and load > 0 and post == person.home):
			best = post
			most = load
	if best == &"" and person.post != person.home and tasks_of(person.post).all(func(task: StringName) -> bool: return _load(task) == 0):
		best = person.home
	if best != &"":
		assign(index, best, false, false)


## Wie viel für einen Springer zu tun wäre. Nachstellen zählt nach leeren Greifplätzen mit Reserve: Das ist, was ein
## Staplerfahrer wirklich anfasst, auch wenn gerade kein Auftrag die Ware braucht.
func _load(task: StringName) -> int:
	if task == &"nachstellen":
		return _game.refill_needs().filter(func(need: Dictionary) -> bool: return need.state == &"leer").size()
	return backlog(task)


func _pay_wages(result: Dictionary) -> void:
	last_wages = _game.progress.wages_due(_game.money, 1.0)
	_game.money -= last_wages
	result["wages"] = last_wages
