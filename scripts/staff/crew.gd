class_name Crew
extends Node3D
## Das Personal: teilt Aufträge zu und zeigt jede Arbeitskraft bei ihrer Arbeit.

## Luft um den Namen auf seiner Karte, in Buchstabenhöhen.
const CARD_PAD := Vector2(0.9, 0.62)
const NAMES: Array[String] = ["Ayla", "Jonas", "Mira", "Emre", "Lotte", "Piotr", "Nele", "Sami"]
## [Weste, Stoff, Helm, Hautton der Hände, Größe, Körper, Kopf, Besonderheiten], in der Reihenfolge
## der Namen. Besonderheiten siehe Avatar.outfit; was fehlt, ist unauffällig.
const LOOKS := [
	[Color(0.72, 0.95, 0.08), Color(0.09, 0.11, 0.17), Color(0.95, 0.95, 0.92), Color(1.0, 1.0, 1.0), 1.0, "f101", "sf004",
		{"worn": 0.35, "hat": &"ohne", "bulk": -0.004, "soil": 0.35, "gear": [&"ausweis", &"scanner"], "stance": Vector3(-0.02, 0.0, 0.0),
		"habit": &"vorn", "mood": {"smile": 0.6, "brows": 0.2}}],
	[Color(1.0, 0.33, 0.05), Color(0.2, 0.21, 0.23), Color(0.98, 0.75, 0.05), Color(1.0, 1.0, 1.0), 1.05, "m107", "m105",
		{"worn": 0.9, "age": 0.35, "bulk": 0.012, "soil": 0.9, "girth": 0.045, "beard": 0.8, "gloves": Color(0.75, 0.32, 0.05), "gear": [&"gehoerschutz"], "stance": Vector3(-0.05, 0.02, 0.02),
		"habit": &"huefte_rechts", "mood": {"smile": -0.25, "brows": -0.4, "squint": 0.5}}],
	[Color(1.0, 0.33, 0.05), Color(0.05, 0.2, 0.5), Color(0.1, 0.3, 0.75), Color(1.0, 1.0, 1.0), 1.02, "f101", "f101",
		{"worn": 0.5, "hair": Color(0.42, 0.14, 0.05, 0.85), "freckles": 0.9, "plaid": Color(0.3, 0.03, 0.03), "soil": 0.5, "gloves": Color(0.15, 0.4, 0.2), "gear": [&"brille", &"ausweis"], "stance": Vector3(0.0, -0.03, 0.0),
		"habit": &"huefte_links", "mood": {"smile": 0.35, "brows": 0.1}}],
	[Color(0.72, 0.95, 0.08), Color(0.16, 0.26, 0.13), Color(0.95, 0.95, 0.92), Color(1.0, 1.0, 1.0), 0.97, "m108", "m108",
		{"worn": 0.7, "hat": &"kappe", "hat_color": Color(0.05, 0.075, 0.12), "age": 0.3, "bulk": 0.016, "soil": 0.7, "beard": 1.0, "gear": [&"scanner"], "stance": Vector3(0.05, 0.02, 0.06),
		"habit": &"verschraenkt", "mood": {"smile": 0.1, "brows": -0.3, "squint": 0.3}}],
	[Color(0.72, 0.95, 0.08), Color(0.3, 0.06, 0.07), Color(0.98, 0.75, 0.05), Color(1.0, 1.0, 1.0), 0.95, "f101", "sf003",
		{"worn": 0.8, "hair": Color(0.5, 0.5, 0.5, 0.9), "age": 1.0, "girth": 0.03, "bulk": 0.008, "soil": 0.6, "gloves": Color(0.5, 0.5, 0.52), "gear": [&"gehoerschutz"], "stance": Vector3(0.03, 0.0, 0.03),
		"habit": &"", "mood": {"smile": 0.2, "brows": 0.5}}],
	[Color(1.0, 0.33, 0.05), Color(0.09, 0.11, 0.17), Color(0.75, 0.06, 0.05), Color(1.0, 0.95, 0.92), 0.98, "m107", "m101",
		{"worn": 1.0, "hair": Color(0.55, 0.55, 0.54, 0.8), "age": 0.8, "bulk": 0.012, "plaid": Color(0.06, 0.12, 0.28), "soil": 1.0, "girth": 0.055, "beard": 1.9, "gloves": Color(0.7, 0.62, 0.2), "gear": [&"brille"], "stance": Vector3(-0.04, -0.03, 0.05),
		"habit": &"huefte", "mood": {"smile": 0.45, "brows": 0.3, "squint": 0.6}}],
	[Color(1.0, 0.33, 0.05), Color(0.25, 0.2, 0.13), Color(0.1, 0.5, 0.2), Color(1.0, 1.0, 1.0), 1.04, "f101", "f170",
		{"worn": 0.3, "hat": &"ohne", "hair": Color(0.07, 0.035, 0.02, 0.92), "bulk": -0.003, "soil": 0.4, "girth": 0.02, "gloves": Color(0.2, 0.3, 0.6), "gear": [&"scanner", &"ausweis"], "stance": Vector3(-0.02, 0.03, 0.0),
		"habit": &"verschraenkt", "mood": {"smile": 0.7, "brows": 0.0}}],
	[Color(0.72, 0.95, 0.08), Color(0.05, 0.2, 0.5), Color(0.1, 0.3, 0.75), Color(1.0, 1.0, 1.0), 1.06, "m108", "m102",
		{"worn": 0.6, "hat": &"muetze", "hat_color": Color(0.16, 0.17, 0.19), "bulk": -0.002, "soil": 0.75, "girth": 0.015, "gloves": Color(0.35, 0.36, 0.38), "gear": [&"ausweis"], "stance": Vector3(0.07, 0.0, 0.08),
		"habit": &"ruecken", "mood": {"smile": 0.3, "brows": 0.2, "squint": 0.2}}],
]
## Stehtische der Pausenecke an der Westwand neben den Warenausgängen, je vier Leute.
const TABLES: Array[Vector3] = [Vector3(-37.0, 0, -13.9), Vector3(-37.0, 0, -11.6)]

## So viele Stufen Schulung bringen einen Rang, den man an Weste und Helm sieht.
const RANK_STEP := 3
## So nah muss man stehen, um jemanden anzuspornen.
const TALK := 2.8
const RANK_NEWS: Array[String] = ["", "einen Winkel", "zwei Winkel", "drei Winkel", "goldene Winkel"]

var _members: Array[CrewMember] = []
var _lunch := false
var _rank := 0
var _grid := WalkGrid.new()
var _layout := []
var _break_tag: Label3D
## Schild -> die dunkle Karte dahinter.
var _cards := {}
## Schild -> genaue Verschiebung; tag.offset folgt in Schritten, die man sieht.
var _offsets := {}
## Wege, die gerade geplant werden: {order, index, stops, trips, at} oder leer.
var _plan := {}
## Dateien, die gerade im Hintergrund laden, und die fertigen: Sonst ruckelt es beim Einstellen.
var _loading: Array[String] = []
var _loaded: Array[Resource] = []
## Wer die Packer verlässt und noch zu Fuß unterwegs ist: [Person, Sekunden bis er spätestens weg ist].
var _leaving: Array[Array] = []
## Hier erscheint der Nächste, der zu den Packern kommt, statt am Stehtisch.
var arrive_at := Vector3.INF

@onready var _game: Game = get_parent()


func _ready() -> void:
	add_child(_grid)
	_break_tag = CrewMember.make_tag(self, (TABLES[0] + TABLES[1]) / 2 + Vector3(0, 2.6, 0))
	_break_tag.hide()
	for i in LOOKS.size():
		for file in Avatar.files(outfit(i)):
			if file not in _loading and ResourceLoader.load_threaded_request(file) == OK:
				_loading.append(file)


func _collect_loaded() -> void:
	for i in range(_loading.size() - 1, -1, -1):
		if ResourceLoader.load_threaded_get_status(_loading[i]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_loaded.append(ResourceLoader.load_threaded_get(_loading[i]))
			_loading.remove_at(i)


func members() -> Array[CrewMember]:
	return _members


## Wie schnell diese Kraft gerade arbeitet.
func pace(index: int) -> float:
	return (_members[index].pace() if index < _members.size() else 1.0) * _game.progress.skill_pace(index)


## Auftrag fertig: Das bringt Erfahrung, angespornt doppelt so viel.
func learn(index: int) -> void:
	var spurred := index < _members.size() and _members[index].boost > 0.0
	if _game.progress.train(index, roundi((2 if spurred else 1) * _game.progress.variety.effect(&"learn"))) and index < _members.size():
		_game.show_promotion(_members[index], _game.progress.skill_level(index))


## Wen man vom Platz des Spielers aus ansprechen kann, sonst null.
func in_reach(from: Vector3, looking: Vector3, straight := 0.6) -> CrewMember:
	var best: CrewMember = null
	var least := TALK
	for member in _members:
		var gap := member.global_position - from
		gap.y = 0.0
		if member.can_be_cheered() and gap.length() < least and gap.normalized().dot(looking) > straight:
			best = member
			least = gap.length()
	return best


## Wer in der Planung unter der Maus ist.
func under(mouse: Vector2, camera: Camera3D) -> CrewMember:
	var best: CrewMember = null
	var least := 44.0
	for member in _members:
		member.pointed = false
		var gap := camera.unproject_position(member.global_position + Vector3.UP).distance_to(mouse)
		if member.can_be_cheered() and gap < least:
			best = member
			least = gap
	if best:
		best.pointed = true
	return best


func cheer(member: CrewMember) -> void:
	member.cheer()
	_game.show_cheer(member)


func _process(delta: float) -> void:
	_collect_loaded()
	_see_off(delta)
	var wanted := _game.staff.pickers() if _game.staff else _game.progress.count(&"personal")
	while _members.size() > wanted:
		send_away(_members.size() - 1, Entrance.HALL_SPOT)
	if wanted == 0:
		return
	_watch_layout()
	while _members.size() < wanted:
		var fresh := CrewMember.new()
		fresh.nickname = NAMES[_members.size() % NAMES.size()]
		fresh.outfit = outfit(_members.size())
		fresh.scale = Vector3.ONE * LOOKS[_members.size() % LOOKS.size()][4]
		# Wer mitten am Tag anfängt, kommt aus der Kantine herein.
		var comes_in := _grid.is_usable() and not _game.warm_up and _game.day.running and is_seen(_break_spot(_members.size()))
		fresh.position = canteen_spot(_members.size()) if comes_in else _break_spot(_members.size())
		fresh.rest_look = _table_of(_members.size())
		add_child(fresh)
		fresh.show_rank(_rank)
		_members.append(fresh)
		if arrive_at.is_finite():
			# Wer von seinem Gerät steigt, kommt von dort zu Fuß.
			fresh.position = arrive_at
			arrive_at = Vector3.INF
			if _grid.is_usable():
				_send_to_break(_members.size() - 1)
		elif comes_in and not _game.day.is_before_work():
			_send_to_break(_members.size() - 1)
	var rank := rank_of(_game.progress.count(&"schulung"))
	if rank != _rank:
		_rank = rank
		for member in _members:
			member.show_rank(rank)
	_watch_lunch()
	var seconds := _game.progress.work_time()
	var height := smoothstep(Hall.HEIGHT - 1.6, Hall.HEIGHT + 2.5, _game.player.rig.global_position.y) * (1.0 - _game.player.rig.aerial())
	var stacked := false
	for i in _members.size():
		var member := _members[i]
		# Vor der Ansage ruht auch, was gestern liegen blieb.
		var order := _order_of(i) if not _game.day.is_before_work() else null
		var needs := seconds / _game.progress.skill_pace(i)
		member.level = _game.progress.skill_level(i)
		member.boost_time = _game.progress.boost_time()
		if order != member.order and _grid.is_usable():
			if order == null:
				_close(member)
				_send_to_break(i)
			elif _is_planned(order, i):
				_close(member)
				_open(member, order, i)
				member.start(order, _plan.stops, _plan.trips, needs)
				_plan.clear()
		member.hands_off = stacked
		var before := member.pallet.crates.size() if member.pallet else 0
		member.work(delta, needs)
		stacked = stacked or member.pallet and member.pallet.crates.size() > before
		member.show_tag(height)
	_make_room(delta)
	_show_break(height)
	_spread_tags(delta)


## Plant die Wege für einen Auftrag, je Bild höchstens einen: Alle auf einmal hielten das Bild an.
## Wahr, sobald alle feststehen. Wer noch wartet, kommt danach an die Reihe.
func _is_planned(order: Order, index: int) -> bool:
	var member := _members[index]
	# Ein Plan verfällt, wenn sein Auftrag inzwischen weg oder bei jemand anderem ist.
	if _plan and _order_of(_plan.index) != _plan.order:
		_plan.clear()
	if _plan.is_empty():
		_plan = {"order": order, "index": index, "stops": _stops(order, index), "trips": [], "at": member.position}
		return false
	if _plan.index != index:
		return false
	# Wer in der Pause noch zum Tisch schlendert, startet von dort, wo er jetzt ist.
	if _plan.trips.size() == _plan.stops.size() and _plan.at.distance_to(member.position) > 0.05:
		_plan.trips.remove_at(0)
		_plan.at = member.position
		_plan.trips.push_front(way(_plan.at, _plan.stops[0][0]))
		return true
	if _plan.trips.size() < _plan.stops.size():
		var from: Vector3 = _plan.trips[-1][-1] if _plan.trips else _plan.at
		_plan.trips.append(way(from, _plan.stops[_plan.trips.size()][0]))
	return _plan.trips.size() == _plan.stops.size() and _plan.at.distance_to(member.position) <= 0.05


## Wer unterwegs ist, weicht den anderen und der Spielfigur aus.
func _make_room(delta: float) -> void:
	var places := _members.map(func(member: CrewMember) -> Vector3: return member.position)
	var thrown := []
	for thing: Node3D in get_tree().get_nodes_in_group("lying"):
		if thing is LooseCrate and thing.flying:
			thrown.append(to_local(thing.global_position))
			thrown.append(to_local(thing.global_position + thing.linear_velocity * Balance.DODGE_AHEAD))
	for i in _members.size():
		var member := _members[i]
		if member.is_resting() or Entrance.covers(member.position):
			continue
		var others := []
		for k in _members.size():
			if k != i:
				others.append([places[k], _members[k].heading(), i < k])
		if _game.player.vehicle == null:
			others.append([to_local(_game.player.global_position), _game.player.rig.yaw, true])
		for he in _game.stowers():
			if he.truck:
				others.append([to_local(he.truck.global_position), he.truck.rotation.y, true])
		for crate in thrown:
			others.append([crate, member.heading(), false])
		member.dodge(others, _grid, delta)


static func _goods_of(order: Order) -> Array[StringName]:
	var result: Array[StringName] = []
	for good: StringName in order.lines:
		for i in order.lines[good]:
			result.append(good)
	return result


## Jemand gehört nicht mehr zu den Packern: Er legt ab, geht zu Fuß nach to (sein neues Gerät oder der Ausgang) und ist
## dann weg. Wer nach ihm kam, rückt eine Nummer auf.
func send_away(index: int, to: Vector3) -> CrewMember:
	var member := _members[index]
	if member.order:
		_close(member)
	_members.remove_at(index)
	for order in _game.orders:
		order.helper = -1 if order.helper == index else order.helper - 1 if order.helper > index else order.helper
	# Auch die Plätze am Versandstellplatz zählen nach der Nummer.
	var bays := {}
	for number: int in Flow.bays:
		if number != index:
			bays[number - 1 if number > index else number] = Flow.bays[number]
	Flow.bays = bays
	member.rest(way(member.position, to) if _grid.is_usable() else PackedVector3Array([member.position, to]))
	member.remove_from_group("crew")
	_leaving.append([member, 40.0])
	return member


func _see_off(delta: float) -> void:
	for i in range(_leaving.size() - 1, -1, -1):
		var member: CrewMember = _leaving[i][0]
		_leaving[i][1] -= delta
		member.work(delta, 1.0)
		member.show_tag(0.0)
		if member.is_resting() or _leaving[i][1] <= 0.0:
			member.queue_free()
			_leaving.remove_at(i)


## Stellt die leere Palette für einen Auftrag an die Rampe.
func _open(member: CrewMember, order: Order, index: int) -> void:
	member.goods.assign(_goods_of(order))
	member.pallet = Pallet.create()
	member.pallet.position = bay(order.lane, index)
	add_child(member.pallet)
	# Sie gehört dem Personal: nicht greifbar, nicht im Bestand.
	member.pallet.remove_from_group("pallets")
	member.pallet.set_carried(true)


## Fertig gepackt rollt sie in den Lkw. Hat sich der Auftrag erledigt, verschwindet sie.
func _close(member: CrewMember) -> void:
	var pallet := member.pallet
	if pallet and (member.order.work < 1.0 or Flow.dispatch):
		# Am Versandstellplatz steht längst die echte Palette, siehe Flow.pack().
		pallet.queue_free()
	elif pallet:
		member.pack(member.goods.size())
		_game.send_off(pallet, member.order.lane)
	member.pallet = null


static func rank_of(training: int) -> int:
	return mini(training / RANK_STEP, RANK_NEWS.size() - 1)


## Meldung, wenn die gerade gekaufte Schulung einen neuen Rang bringt.
static func news(training: int) -> String:
	if training == 0 or training % RANK_STEP != 0:
		return ""
	return Words.of("Dein Personal ist besser geschult und trägt jetzt %s.") % Words.of(RANK_NEWS[rank_of(training)])


static func outfit(index: int) -> Dictionary:
	var look: Array = LOOKS[index % LOOKS.size()]
	return {"vest": look[0], "cloth": look[1], "helmet": look[2], "skin": Vector3(look[3].r, look[3].g, look[3].b),
		"body": look[5], "head": look[6]}.merged(look[7])


## Packplatz an der Rampe, hinten am Tor beginnend. Vorn bleibt Platz für eigene Paletten.
static func bay(lane: int, index: int) -> Vector3:
	if Flow.dispatch:
		return Flow.bay_place(index).origin
	var area := Hall.outbound_lane(lane)
	return Vector3(area.position.x + 0.75 + index / 3 * 1.8, 0, area.get_center().y + (index % 3 - 1) * 0.95)


## Ein Regal steht woanders: Die Wege stimmen nicht mehr.
func find_new_ways() -> void:
	_layout.clear()


## Neue Wege, sobald sich Halle oder Regale ändern.
func _watch_layout() -> void:
	var now := [_game.hall.open_zones.size(), get_tree().get_node_count_in_group("stores")]
	if now != _layout and not _game.hall.is_building:
		_layout = now
		_grid.scan(Hall.room_rect())


func _order_of(index: int) -> Order:
	for order in _game.orders:
		if order.helper == index:
			return order
	return null


## Von jeder Sorte ein Griff zur Laderampe, in der Reihenfolge des Wegs durch die Reihen. Man sieht nur
## einen Teil der Wege, sonst müssten alle rennen.
func _stops(order: Order, index: int) -> Array:
	const TRIPS := 3
	var goods := _goods_of(order)
	var place := bay(order.lane, index)
	# Nebeneinander statt ineinander, wenn mehrere dasselbe Ziel haben.
	var aside := Vector3((index % 4 - 1.5) * 0.6, 0, 0)
	var ramp := place + Vector3(0, 0, 1.0)
	var result := []
	var trips := mini(order.lines.size(), TRIPS)
	var there := 0
	for trip in trips:
		var good: StringName = order.lines.keys()[trip]
		var before := there
		there += order.lines[good]
		var sources := _game.pick_sources(good)
		if sources.is_empty():
			continue
		var pallet := sources[0].global_position
		pallet.y = 0.0
		result.append([_beside(sources[0], aside), pallet, mini(mini(order.lines[good], CrewMember.HANDFUL), Goods.grip(good)), good, before])
		result.append([ramp, place, 0, &"", goods.size() if trip == trips - 1 else there])
	if result.is_empty():
		result.append([ramp, place, 0, &"", goods.size()])
	return result


## Freier Platz vor einer Palette.
func _beside(pallet: Pallet, aside: Vector3) -> Vector3:
	var turn := pallet.global_rotation.y
	for spot: Vector3 in [Vector3(0, 0, 1.2) + aside * 0.7, Vector3(0, 0, -1.2) + aside * 0.7, Vector3(1.0, 0, 0), Vector3(-1.0, 0, 0)]:
		var at := pallet.global_position + spot.rotated(Vector3.UP, turn)
		if _grid.is_free(at):
			return Vector3(at.x, 0, at.z)
	return Vector3(pallet.global_position.x, 0, pallet.global_position.z)


## Auch ohne Personal: Die Besprechung sucht damit ihren Platz.
func grid() -> WalkGrid:
	_watch_layout()
	return _grid


## Am Morgen vom Eingang in den Kreis. Alle sind verschieden weit: Die einen stehen noch an der Pinnwand, andere sind schon auf dem Flur.
func gather(index: int, place: Vector3, centre: Vector3, wait: float) -> void:
	var member := _members[index]
	if member.order:
		_close(member)
	var start := Entrance.CREW_START[index % Entrance.CREW_START.size()]
	if not is_seen(member.position) and not is_seen(start):
		member.position = start
	member.gather(way(member.position, place), centre, wait)


## Könnte jemand sehen, was hier geschieht? Vom Parkplatz aus sieht man nicht hinein, bei verdunkeltem Bild auch nicht.
func is_seen(at: Vector3) -> bool:
	if _game.curtained:
		return false
	for who: Node3D in get_tree().get_nodes_in_group("player"):
		if Entrance._zone(who.global_position) != &"draussen" or who.global_position.distance_to(at) < Balance.CREW_SEEN:
			return true
	return false


## Wer noch zur Besprechung unterwegs ist: ungesehen gleich da, sonst zügig zu Fuß.
func call_together() -> void:
	for member in _members:
		if not is_seen(member.position) and not is_seen(member.destination()):
			member.arrive_now()
		else:
			member.hurry()


## Mittags und nach Feierabend geht in die Kantine, wer frei hat; danach zurück an den Stehtisch.
func _watch_lunch() -> void:
	var lunch := _game.day.is_lunch() or _game.day.phase == Day.Phase.EVENING
	if _game.day.is_before_work():
		_lunch = false
		return
	if lunch == _lunch or not _grid.is_usable():
		return
	_lunch = lunch
	for i in _members.size():
		if _members[i].order == null:
			_send_to_break(i, i * Balance.CREW_STAGGER)


func _send_to_break(index: int, wait := 0.0) -> void:
	var member := _members[index]
	var to := canteen_spot(index) if _lunch else _break_spot(index)
	member.rest_look = _canteen_table(index) if _lunch else _table_of(index)
	member.rest(way(member.position, to), wait)


## Nach der Besprechung an die Arbeit: Wer noch keinen Auftrag hat, geht an den Stehtisch.
func dismiss() -> void:
	for i in _members.size():
		if _members[i].order == null:
			_send_to_break(i, i * Balance.CREW_STAGGER)


func _canteen_table(index: int) -> Vector3:
	return Entrance.CANTEEN_TABLES[index / 4 % Entrance.CANTEEN_TABLES.size()]


func canteen_spot(index: int) -> Vector3:
	return _canteen_table(index) + Vector3(0.95 if index % 2 else -0.95, 0, 0.3 if index % 4 < 2 else -0.3)


## Fußweg, auch durch den Eingang: Dort führt ein fester Weg zur Tür, in der Halle das Raster.
func way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	if Entrance.covers(from):
		result.append_array(Entrance.way_out(from))
		from = Entrance.HALL_SPOT
	if Entrance.covers(to):
		var back := Entrance.way_out(to)
		back.reverse()
		result.append_array(_grid.path(from, Entrance.HALL_SPOT) if not result else PackedVector3Array())
		result.append_array(back)
	else:
		result.append_array(_grid.path(from, to))
	return result


func _break_spot(index: int) -> Vector3:
	return _table_of(index) + Vector3(0, 0, 0.9).rotated(Vector3.UP, (index % 4 + 0.5) * PI / 2)


static func _table_of(index: int) -> Vector3:
	return TABLES[index / 4 % TABLES.size()]


## Ein gemeinsames Schild für alle in der Pause, statt acht übereinander.
func _show_break(amount: float) -> void:
	var resting := _members.filter(func(member: CrewMember) -> bool: return member.is_resting()).size()
	_break_tag.visible = amount > 0.01 and resting > 0
	_break_tag.transparency = 1.0 - amount
	_break_tag.text = tr("Pause: %d") % resting


static func tag_font(tag: Label3D) -> Font:
	return tag.font if tag.font else ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() else ThemeDB.fallback_font


## Größe des Texts in Metern. get_aabb() taugt nicht: Es enthält bei mitdrehenden Schildern die Verschiebung.
static func tag_size(tag: Label3D) -> Vector2:
	return tag_font(tag).get_multiline_string_size(tag.text, HORIZONTAL_ALIGNMENT_CENTER, -1, tag.font_size) * tag.pixel_size


## Bildpunkte je Meter an dieser Stelle.
static func scale_at(at: Vector3, camera: Camera3D) -> float:
	var depth := -(camera.global_transform.affine_inverse() * at).z
	return camera.get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(camera.fov) / 2.0) * depth)


## Wo ein Schild ohne Verschiebung im Bild steht.
static func tag_rect(tag: Label3D, camera: Camera3D) -> Rect2:
	var size := tag_size(tag) * scale_at(tag.global_position, camera)
	return Rect2(camera.unproject_position(tag.global_position) - size / 2, size)


## Rückt so weit nach oben, bis nichts mehr im Weg ist.
static func _free_place(from: Rect2, taken: Array[Rect2]) -> Rect2:
	var rect := from
	for round in taken.size():
		var before := rect.position.y
		for other in taken:
			if rect.intersects(other):
				rect.position.y = other.position.y - rect.size.y - 1.0
		if rect.position.y == before:
			break
	return rect


## Schilder, die sich im Bild überdecken, rücken nach oben, bis alle lesbar sind.
func _spread_tags(delta: float) -> void:
	var camera := _game.player.rig.camera
	var tags: Array[Label3D] = [_break_tag]
	for member in _members:
		tags.append(member.tag)
	var shown := []
	var panels := _game.marks.panels
	for tag in tags:
		# Wer selbst unter einer Anzeige steht, braucht dort kein Schild, das halb durchscheint.
		if tag.visible and _is_covered(tag, camera, panels):
			tag.hide()
		if tag.visible and not camera.is_position_behind(tag.global_position):
			var scale_px := scale_at(tag.global_position, camera)
			# Auch von ganz oben noch lesbar: nie kleiner als ein Fünfundvierzigstel der Bildhöhe.
			var pixel := maxf(0.42, camera.get_viewport().get_visible_rect().size.y / 45.0 / scale_px) / tag.font_size
			# Jede Änderung baut den Text neu: Unter einem halben Prozent sieht man keinen Unterschied.
			if absf(pixel / tag.pixel_size - 1.0) > 0.005:
				tag.pixel_size = pixel
			shown.append({"tag": tag, "at": camera.unproject_position(tag.global_position), "size": tag_size(tag) * scale_px,
					"scale": scale_px})
	# Wessen Schild schon oben hängt, bleibt oben: Sonst tauschten zwei, die gleichauf gehen, ständig.
	for item: Dictionary in shown:
		item.rank = item.at.y - (_offsets.get(item.tag, Vector2.ZERO) as Vector2).y * item.tag.pixel_size * item.scale
	shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank > b.rank)
	var placed: Array[Rect2] = []
	var fixed: Array[Rect2] = []
	var spots := PackedVector3Array(shown.map(func(item: Dictionary) -> Vector3: return item.tag.global_position))
	for rack: Store in get_tree().get_nodes_in_group("stores") if shown else []:
		if not rack.tag.visible:
			continue
		var there := rack.tag.global_position
		# Weiter weg stehende Regale können keinem Schild im Weg sein.
		for spot in spots:
			if spot.distance_squared_to(there) < 144.0:
				if not camera.is_position_behind(there):
					fixed.append(rack.tag_rect(camera))
				break
	for item: Dictionary in shown:
		var size: Vector2 = item.size
		var tag: Label3D = item.tag
		var letter: float = tag.font_size * tag.pixel_size
		var room: Vector2 = CARD_PAD * letter * item.scale
		var home := Rect2(item.at - (size + room) / 2, size + room).grow_individual(2, 1, 2, 1)
		var aside := PlanMarks.beside(home, camera.get_viewport().get_visible_rect(), panels)
		home.position.x += aside
		var rect := _free_place(home, placed + fixed)
		# Zwischen vielen Regalen fände man das Schild weit oben nicht wieder: dann lieber darüber.
		if home.position.y - rect.position.y > size.y * 7.0:
			rect = _free_place(home, placed)
		if _hits(rect, panels):
			rect = _free_place(home, placed)
		if _hits(rect, panels):
			tag.hide()
			continue
		placed.append(rect)
		var wanted: float = (home.position.y - rect.position.y) / item.scale / item.tag.pixel_size
		var soft := 1.0 - exp(-12.0 * delta)
		var offset: Vector2 = (_offsets.get(tag, Vector2.ZERO) as Vector2).lerp(Vector2(aside / item.scale / tag.pixel_size, wanted), soft)
		_offsets[tag] = offset
		# Auch hier: erst ab einem halben Bildpunkt neu bauen.
		if offset.distance_to(tag.offset) * tag.pixel_size * item.scale > 0.5:
			tag.offset = offset
		_fit_card(tag, size / item.scale + CARD_PAD * letter)


static func _hits(rect: Rect2, panels: Array[Rect2]) -> bool:
	return panels.any(func(panel: Rect2) -> bool: return panel.intersects(rect))


func _is_covered(tag: Label3D, camera: Camera3D, panels: Array[Rect2]) -> bool:
	var feet := tag.global_position - Vector3(0, tag.position.y, 0)
	if camera.is_position_behind(feet):
		return false
	var at := camera.unproject_position(feet)
	return panels.any(func(panel: Rect2) -> bool: return panel.has_point(at))


func _fit_card(tag: Label3D, size: Vector2) -> void:
	if not tag in _cards:
		tag.outline_size = 10
		_cards[tag] = PlanMarks.card_behind(tag)
	var look: ShaderMaterial = _cards[tag]
	var member := tag.get_parent() as CrewMember
	var busy := member and member.order
	look.set_shader_parameter("size", size)
	look.set_shader_parameter("radius", size.y * 0.2)
	look.set_shader_parameter("drop", -tag.offset.y * tag.pixel_size)
	look.set_shader_parameter("side", tag.offset.x * tag.pixel_size)
	look.set_shader_parameter("amount", 1.0 - tag.transparency)
	look.set_shader_parameter("tint", Ui.ACCENT if member and (member.boost > 0.0 or member.pointed) else Color(0.35, 0.38, 0.42))
	look.set_shader_parameter("share", member.order.work if busy else -1.0)
	look.set_shader_parameter("done", Ui.ACCENT if member and member.boost > 0.0 else Ui.MONEY)
