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
## Sind alle Tische voll, steht der Rest daneben, jeder für sich: in der Halle in Reihen ab hier, in der Kantine an diesen Stellen
## neben dem ersten Tisch, die Tür bleibt frei.
const BREAK_STANDS := Vector3(-34.6, 0, -15.3)
const CANTEEN_STANDS: Array[Vector3] = [Vector3(-2, 0, 0.6), Vector3(-2, 0, 1.7), Vector3(-2.95, 0, 0.6), Vector3(-2.95, 0, 1.7), Vector3(-2, 0, -3),
		Vector3(-2.95, 0, -3), Vector3(-2, 0, -2), Vector3(-2.95, 0, -2), Vector3(-2, 0, 2.8), Vector3(1.5, 0, -3)]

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
## Flur und Räume neben der Halle, abgetastet wie sie: So führt nach jedem Umbau von selbst ein Weg hindurch.
var _rooms := WalkGrid.new(Vector3(0.52, 1.2, 0.52))
## So viele Bilder lang gilt, wie geschickt jemand ist.
const KNOWS := 15
## Was im Weg ist, für alle zusammen, und wer als Nächstes einen Weg bekommt.
var _around := Surroundings.new()
var _jam_rest := 0.0
var _right_of_way: RightOfWay
var _turn := 0
## Wo Fahrzeuge durchkommen. Wird laufend neu abgetastet, solange jemand vom Personal fährt.
var _lanes := WalkGrid.new(Vector3(1.4, 1.2, 1.4), Layers.SOLID | Layers.LOOSE, 200)
var _checked := {}
## So viele Stellplätze hat eine Ladebahn fürs Personal.
const BAYS := 9
## Alle Geräte der Packer.
var _jacks: Array[Vehicle] = []
## So viele der Leute packen, die übrigen fahren BT.
var _pickers := 0
## Dateien, die gerade im Hintergrund laden, und die fertigen: Sonst ruckelt es beim Einstellen.
var _loading: Array[String] = []
var _loaded: Array[Resource] = []
## Wer die Packer verlässt und noch zu Fuß unterwegs ist: [Person, Sekunden bis er spätestens weg ist].
var _leaving: Array[Array] = []
## Hier erscheint der Nächste, der zu den Packern kommt, statt am Stehtisch.
var arrive_at := Vector3.INF

@onready var _game: Game = get_parent()
var _forks: Array[Vehicle] = []
var _forks_at := -1


func _ready() -> void:
	_right_of_way = RightOfWay.new(self, _game)
	_grid.avoid = _around
	_grid.roomy = true
	add_child(_grid)
	add_child(_rooms)
	_lanes.avoid = _around
	_lanes.margin = 0.75
	add_child(_lanes)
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


## Weiter als bis hier ist der Auftrag wirklich nicht.
func most_done(order: Order) -> float:
	var member := _member_of(order)
	return member.picking.part() if member and member.picking else 0.0


## Was für diesen Auftrag schon aus den Regalen ist: Ware -> Kisten.
func picked(order: Order) -> Dictionary:
	var member := _member_of(order)
	return member.picking.picked() if member and member.picking and _game.staff.bodies else {}


## Die fertig abgestellte Palette dieses Auftrags. Ab jetzt ist sie eine wie jede andere.
func hand_off(order: Order) -> Pallet:
	var member := _member_of(order)
	if member == null or member.picking == null or not is_instance_valid(member.picking.pallet):
		return null
	var picking := member.picking
	var pallet := picking.pallet
	if not picking.delivered:
		# Vorgespult: Was er schon hatte, steckt im fertigen Auftrag.
		member.grip.let_go()
		member.errand.stop(Duty.REPLACED)
		if picking.jack.load_pallet == pallet:
			picking.jack.load_pallet = null
		picking.pallet = null
		member.pallet = null
		pallet.queue_free()
		return null
	if not Flow.dispatch:
		return pallet
	finished += 1
	picking.pallet = null
	member.pallet = null
	pallet.add_to_group("pallets")
	pallet.set_carried(false)
	return pallet


func _member_of(order: Order) -> CrewMember:
	var member: CrewMember = _members[order.helper] if order.helper >= 0 and order.helper < _members.size() else null
	return member if member and member.order == order else null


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


## Rechenzeit des letzten Bilds in Mikrosekunden und fertige Aufträge, für tools/check_crew.gd.
var spent := 0
var finished := 0


func _process(delta: float) -> void:
	var began := Time.get_ticks_usec()
	_run(delta)
	spent = Time.get_ticks_usec() - began


func _run(delta: float) -> void:
	_collect_loaded()
	_see_off(delta)
	var wanted := _game.staff.pickers() if _game.staff else _game.progress.count(&"personal")
	var drivers := _game.progress.count(&"fahrer_bt")
	while _pickers > wanted:
		send_away(_pickers - 1, Entrance.HALL_SPOT)
	while _members.size() - _pickers > drivers:
		send_away(_members.size() - 1, Entrance.HALL_SPOT)
	if wanted + drivers == 0:
		return
	_watch_layout()
	while _members.size() < wanted + drivers:
		# Erst die Packer, dahinter die BT-Fahrer: So bleibt die Nummer eines Packers sein Platz in der Liste.
		var packs := _pickers < wanted
		var fresh := CrewMember.new()
		fresh.nickname = NAMES[_members.size() % NAMES.size()]
		fresh.outfit = outfit(_members.size())
		fresh.scale = Vector3.ONE * LOOKS[_members.size() % LOOKS.size()][4]
		# Wer mitten am Tag anfängt, kommt aus der Kantine herein.
		var comes_in := _grid.is_usable() and not _game.warm_up and _game.day.running and is_seen(_break_spot(_members.size()))
		fresh.position = canteen_spot(_members.size()) if comes_in else _break_spot(_members.size())
		fresh.rest_look = _table_of(_members.size())
		fresh.rotation.y = atan2(fresh.position.x - fresh.rest_look.x, fresh.position.z - fresh.rest_look.z)
		fresh.around = _around
		fresh.grid = _grid
		fresh.lanes = _lanes
		add_child(fresh)
		fresh.lost_goods.connect(func(goods: Array[StringName], at: Vector3) -> void:
			if Packs.CATALOG.has(goods[0]):
				Fallen.drop(_game, goods[0], goods.size(), 0, at, [], false, true)
				return
			# Obst liegt in Kisten.
			for i in goods.size():
				LooseCrate.drop(_game, goods[i], Transform3D(Basis.IDENTITY, at + Vector3(0.45, 0.2 + i * 0.3, 0))))
		fresh.duty_ended.connect(func(duty: Duty, reason: StringName) -> void:
			if fresh.picking:
				fresh.picking.note(duty, reason)
			if fresh.hauling:
				fresh.hauling.note(duty, reason)
				return
			# Kommt gleich nichts Neues, geht sie an den Stehtisch.
			if fresh.duty == null and fresh.order == null and fresh in _members:
				_send_to_break(_members.find(fresh), Balance.CREW_STAGGER))
		fresh.show_rank(_rank)
		var place := _pickers if packs else _members.size()
		_members.insert(place, fresh)
		_pickers += 1 if packs else 0
		if arrive_at.is_finite():
			# Wer von seinem Gerät steigt, kommt von dort zu Fuß.
			fresh.position = arrive_at
			arrive_at = Vector3.INF
			if _grid.is_usable():
				_send_to_break(place)
		elif comes_in and not _game.day.is_before_work():
			_send_to_break(place)
	var rank := rank_of(_game.progress.count(&"schulung"))
	if rank != _rank:
		_rank = rank
		for member in _members:
			member.show_rank(rank)
	_watch_lunch()
	var seconds := _game.progress.work_time()
	var height := smoothstep(Hall.HEIGHT - 1.6, Hall.HEIGHT + 2.5, _game.player.rig.global_position.y) * (1.0 - _game.player.rig.aerial())
	# Zwanzigstel Sekunden machen beim Ausweichen keinen Unterschied, die Rechenzeit schon.
	if Engine.get_process_frames() % 3 == 0:
		_around.refresh(_game, _members)
	else:
		_find_a_way()
	_watch_jams(delta)
	_right_of_way.watch(delta)
	_watch_lanes()
	for i in _members.size():
		var member := _members[i]
		if i >= _pickers:
			_let_haul(member, i - _pickers, delta)
			member.work(delta)
			member.errand.watch(delta)
			member.show_tag(height)
			continue
		# Vor der Ansage ruht auch, was gestern liegen blieb.
		var order := member.order
		if (Engine.get_process_frames() + i) % 3 == 0:
			order = _order_of(i) if not _game.day.is_before_work() else null
		if (Engine.get_process_frames() + i) % KNOWS == 0 or member.skill == 0.0:
			member.skill = _game.progress.skill_pace(i) * _game.staff.picker_pace(i) * _game.progress.variety.effect(&"staff") * Balance.WORK_TIME / seconds
			member.level = _game.progress.skill_level(i)
		member.boost_time = _game.progress.boost_time()
		if order != member.order and _grid.is_usable():
			_close(member)
			member.order = order
			if order == null:
				_go_home(i)
		_let_pick(i, delta)
		member.work(delta)
		member.errand.watch(delta)
		member.show_tag(height)
	_show_break(height)
	_spread_tags(delta)


func _watch_lanes() -> void:
	if _lanes.is_scanning() or _game.hall.is_building:
		return
	if not _lanes.is_usable() or _members.any(func(member: CrewMember) -> bool: return member.errand.is_busy() or member.order != null):
		_lanes.scan(Hall.room_rect())


## Sucht je Bild höchstens einen Weg: Alle auf einmal hielten das Bild an. Steht einem inzwischen etwas im Weg, geht er
## rechtzeitig anders.
func _find_a_way() -> void:
	if not _grid.is_usable():
		return
	var all := _members + _leaving.map(func(entry: Array) -> CrewMember: return entry[0])
	for i in all.size():
		_turn = (_turn + 1) % all.size()
		var member: CrewMember = all[_turn]
		if not member.needs_way() and _checked.get(member) != _around.version and member.gait.way:
			_checked[member] = _around.version
			member.gait.wants_way = not Entrance.covers(member.position) and _grid.is_cut(member.gait.way, member.position)
		if member.needs_way():
			_find_way_for(member)
			_checked[member] = _around.version
			return


## Zwischen Regal und Gerät passt nur einer durch. Stehen sich dort zwei gegenüber, fände jeder immer wieder denselben Weg
## und beide blieben stehen. Einer tritt deshalb zur Seite, bis der andere vorbei ist. Um stehende Kollegen geht es außen herum.
func _find_way_for(member: CrewMember) -> void:
	var usual := way(member.position, member.aim())
	if member.gait.blocked == 0 or usual.size() < 2 or Entrance.covers(member.position) or Entrance.covers(member.aim()):
		member.take_way(usual)
		return
	var ahead := member.position.direction_to(usual[1])
	var spots: Array[Vector3] = []
	for other in _members:
		var gap := other.position - member.position
		if other == member or gap.length() > Balance.CREW_MEETS.near or gap.normalized().dot(ahead) < 0.3:
			continue
		if other.gait.is_there():
			spots.append(other.position)
		# Findet der eine keinen Platz, versucht es nach dem nächsten Halt der andere.
		elif _yields(member, other) or member.gait.blocked > 1:
			var aside := _spot_aside(member, other)
			if aside.is_finite():
				member.step_aside(aside)
				return
	member.take_way(_grid.path_off(member.position, member.aim(), spots, Balance.CREW_MEETS.apart) if spots else usual)


## Der nächste freie Platz neben dem Weg des anderen, geradeaus zu erreichen und nicht an ihm vorbei.
func _spot_aside(member: CrewMember, other: CrewMember) -> Vector3:
	var towards := member.position.direction_to(other.position)
	for far: float in [0.6, 1.0, 1.5, 2.0, 2.5, 3.0]:
		for i in 16:
			var out := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16)
			var at := member.position + out * far
			if out.dot(towards) < 0.2 and _is_beside_way(at, other) and member.errand.fits(at) and _grid.is_straight(member.position, at):
				return at
	return Vector3.INF


func _is_beside_way(at: Vector3, other: CrewMember) -> bool:
	var from := other.position
	for point in other.gait.way:
		if Geometry3D.get_closest_point_to_segment(at, from, point).distance_to(at) < Balance.CREW_MEETS.apart:
			return false
		from = point
	return true


## Wer nichts trägt, geht dem anderen aus dem Weg, sonst der Hintere der Liste.
func _yields(member: CrewMember, other: CrewMember) -> bool:
	var carries := not member.grip.goods.is_empty()
	if carries == other.grip.goods.is_empty():
		return not carries
	return _members.find(member) > _members.find(other)


## Warten zwei aufeinander, macht genau einer Platz: wer auf dem Gerät sitzt vor dem, der zu Fuß ist, dann der Hintere der Liste.
func _watch_jams(delta: float) -> void:
	_jam_rest -= delta
	if _jam_rest > 0.0:
		return
	_jam_rest = 1.0
	var waits := _members.filter(func(member: CrewMember) -> bool: return member.errand.circles() or maxf(member.errand.stalled(), member.picking.waits if member.picking else 0.0) > Balance.CREW_JAM.after)
	waits = waits.filter(func(member: CrewMember) -> bool:
		return waits.any(func(other: CrewMember) -> bool: return other != member and other.position.distance_to(member.position) < Balance.CREW_JAM.near))
	waits = waits.filter(func(member: CrewMember) -> bool: return member.picking != null and not member.grip.goods and not member.errand.drive.is_committed() \
			and not _right_of_way.standoff.is_clearing(member))
	if waits.is_empty():
		return
	var riding := waits.filter(func(member: CrewMember) -> bool: return member.errand.rides())
	var first: CrewMember = (riding if riding else waits)[-1]
	_jam_rest = Balance.CREW_JAM.rest
	first.picking.make_room()


## Ein Stück weg von allen anderen, wo Platz ist; sonst zum eigenen Stellplatz.
func way_out(member: CrewMember) -> Vector3:
	var from := member.jack.position
	var best := member.home
	var most := 0.0
	for i in 12:
		var at := from + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12) * float(Balance.CREW_JAM.away)
		if not _lanes.is_free(at) or not _lanes.is_free(at + (at - from).normalized() * 0.8) or _is_before_a_stack(at):
			continue
		var gap := 8.0
		for other in _members:
			if other != member:
				gap = minf(gap, at.distance_to(other.position))
				if other.jack:
					gap = minf(gap, at.distance_to(other.jack.position))
		if gap > maxf(most, 3.0):
			most = gap
			best = at
	return best


## BT-Fahrer holen von der Warenannahme und bringen Fertiges zum Tor, solange gearbeitet wird.
func _let_haul(member: CrewMember, number: int, delta: float) -> void:
	if not _lanes.is_usable():
		return
	if member.hauling == null:
		member.hauling = Hauling.new(_game, member, _jack_of(member, LongJack.new()))
	if not _lunch and not member._in_meeting:
		var tasks := _game.staff.hauler_tasks(number) if _game.day.is_working() else []
		if not _game.day.takes_orders():
			# Nach dem letzten Auftrag fährt nur noch hinaus, was fertig ist.
			tasks = tasks.filter(func(task: StringName) -> bool: return task == Flow.VERLADEN)
		member.hauling.step(delta, tasks)


## Alle BT in der Halle, auch der des Spielers.
## Alles mit einer Gabel, die gerade tief und leer herausragt, dazu jeder BT. Einmal je Bild zusammengesucht.
func forks() -> Array[Vehicle]:
	if _forks_at != Engine.get_physics_frames():
		_forks_at = Engine.get_physics_frames()
		_forks.assign(long_jacks())
		var all: Array = get_tree().get_nodes_in_group("vehicles")
		all.append_array(_members.map(func(member: CrewMember) -> Vehicle: return member.jack))
		all.append_array(_game.stowers().map(func(stower: Stower) -> Vehicle: return stower.truck))
		for vehicle: Vehicle in all:
			if vehicle and vehicle.has_fork and vehicle.fork_height < 0.5 and vehicle not in _forks and vehicle.loads().is_empty():
				_forks.append(vehicle)
	return _forks


func long_jacks() -> Array[LongJack]:
	var result: Array[LongJack] = []
	for member in _members:
		if member.jack is LongJack:
			result.append(member.jack)
	for vehicle: Node in get_tree().get_nodes_in_group("vehicles"):
		if vehicle is LongJack and vehicle not in result:
			result.append(vehicle)
	return result


func lanes() -> WalkGrid:
	return _lanes


## Die BT-Fahrer, in der Reihenfolge der Einteilung.
func haulers() -> Array[CrewMember]:
	return _members.slice(_pickers)


## Wer einen Auftrag hat, bekommt dafür ein Gerät und plant sein nächstes Stück.
func _let_pick(index: int, delta: float) -> void:
	var member := _members[index]
	if member.order == null:
		return
	if member.picking == null:
		if not _lanes.is_usable():
			return
		member.picking = Picking.new(_game, member, _jack_of(member), member.order)
	member.picking.step(delta)
	member.pallet = member.picking.pallet


## Jemand gehört nicht mehr zu den Packern: Er legt ab, geht zu Fuß nach to (sein neues Gerät oder der Ausgang) und ist
## dann weg. Wer nach ihm kam, rückt eine Nummer auf.
func send_away(index: int, to: Vector3) -> CrewMember:
	var member := _members[index]
	if member.order:
		_close(member)
		member.order = null
	if member.hauling:
		member.hauling.quit()
		if not _brings_away(member):
			member.drop_duty()
	_members.remove_at(index)
	_pickers -= 1 if index < _pickers else 0
	for order in _game.orders:
		order.helper = -1 if order.helper == index else order.helper - 1 if order.helper > index else order.helper
	# Auch die Plätze am Versandstellplatz zählen nach der Nummer.
	var bays := {}
	for number: int in Flow.bays:
		if number != index:
			bays[number - 1 if number > index else number] = Flow.bays[number]
	Flow.bays = bays
	if not _brings_away(member):
		member.rest(to)
	member.remove_from_group("crew")
	_leaving.append([member, 40.0, to, Balance.HAULER_BRINGS_AWAY])
	return member


## Für den Spielstand: was das Team auf Gabeln und in den Händen hat, als stünde es am Boden. Beim Laden fangen alle neu an.
func cargo() -> Array[Array]:
	var result: Array[Array] = []
	for member: CrewMember in _members + _leaving.map(func(entry: Array) -> CrewMember: return entry[0]):
		if member.hauling and member.jack:
			for pallet in (member.jack as LongJack).loads():
				# Am liebsten zurück an den alten Platz: Dort findet sie der Nächste.
				var place := member.hauling.home_of(pallet)
				if place == Transform3D.IDENTITY or not is_bay_free(place, member):
					place = _on_the_floor(pallet)
				result.append([place, pallet.data(), pallet.fresh, pallet.begun >= 0.0, pallet.by_crew])
			continue
		var picking := member.picking
		var hands := member.grip.goods.duplicate()
		if picking and is_instance_valid(picking.pallet) and picking.pallet.collision_layer == 0:
			var goods := _with(picking.pallet, hands)
			if goods:
				hands.clear()
			else:
				goods = picking.pallet.data()
			if goods:
				result.append([_on_the_floor(picking.pallet), goods, false, true, true])
		if hands:
			result.append([Transform3D(Basis.IDENTITY, member.position * Vector3(1, 0, 1)), hands, false, false, true])
	return result


## Die Ladung samt dem, was er gerade noch in den Händen hält; leer, wenn es nicht mehr darauf passt.
func _with(pallet: Pallet, hands: Array[StringName]) -> Array:
	if hands.is_empty() or pallet.stack == null and not Goods.is_pack(hands[0]):
		return pallet.data() + hands
	var stack := pallet.stack.copy() if pallet.stack else Stack.new()
	var left := hands.size()
	while left > 0:
		var grip := mini(left, Goods.grip(hands[0]))
		if stack.place(hands[0], grip) == null:
			return []
		left -= grip
	return stack.pieces.map(func(piece: Stack.Piece) -> Array: return piece.to_data())


func _on_the_floor(pallet: Pallet) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, pallet.global_rotation.y), pallet.global_position * Vector3(1, 0, 1))


## Ein BT-Fahrer mit Ware auf der Gabel.
func _brings_away(member: CrewMember) -> bool:
	return member.hauling != null and member.jack != null and not (member.jack as LongJack).loads().is_empty()


func _see_off(delta: float) -> void:
	for i in range(_leaving.size() - 1, -1, -1):
		var member: CrewMember = _leaving[i][0]
		if _brings_away(member):
			# Erst bringt er zu Ende, was er geladen hat. Kommt er nicht durch, stellt er es ab, wo er steht.
			_leaving[i][3] -= delta
			if _leaving[i][3] > 0.0:
				member.hauling.step(delta, [])
			else:
				member.drop_duty()
				member.jack._drop(Transform3D.IDENTITY, {})
			member.work(delta)
			if not _brings_away(member):
				member.drop_duty()
				member.rest(_leaving[i][2])
			continue
		_leaving[i][1] -= delta
		member.work(delta)
		member.show_tag(0.0)
		if member.is_resting() or _leaving[i][1] <= 0.0:
			if member.jack:
				_jacks.erase(member.jack)
				member.jack.queue_free()
			member.queue_free()
			_leaving.remove_at(i)


## Fertig gepackt rollt die Palette in den Lkw. Hat sich der Auftrag erledigt, bleibt die angefangene stehen: Die Ware
## darauf gehört weiter ins Lager.
func _close(member: CrewMember) -> void:
	var picking := member.picking
	member.picking = null
	member.pallet = null
	if picking == null or not is_instance_valid(picking.pallet):
		return
	var pallet := picking.pallet
	if picking.delivered:
		finished += 1
		pallet.set_carried(true)
		_game.send_off(pallet, picking.order.lane)
		return
	member.drop_duty()
	if pallet.crates.is_empty():
		# Die leere nimmt der nächste Auftrag mit. Wartet sie noch im Stapel, braucht sie niemand.
		if picking.jack.load_pallet != pallet:
			pallet.queue_free()
		return
	pallet.add_to_group("pallets")
	if picking.jack.load_pallet != pallet:
		pallet.set_carried(false)
	else:
		member.give(Duty.new(&"wegstellen").mount(picking.jack).set_down(free_floor(picking.jack.position, 0.0, true)))


## Ohne Auftrag: das Gerät wegstellen und an den Stehtisch.
func _go_home(index: int) -> void:
	var member := _members[index]
	if member.duty == null and member.jack and _lanes.is_usable():
		member.give(Duty.new(&"parken").mount(member.jack).drive(member.home))
	elif member.duty == null:
		_send_to_break(index)


## Die Geräte der Packer. Sie gehören nicht zum Fuhrpark, der Spieler führt sie nicht.
func jacks() -> Array[Vehicle]:
	return _jacks


func _jack_of(member: CrewMember, kind: Vehicle = null) -> Vehicle:
	if member.jack == null:
		member.home = free_floor(_game.hall.empty_stacks()[0].origin, 5.5, false, BtModel.FORK_TIP if kind is LongJack else 0.0).origin
		member.jack = kind if kind else HandJack.new()
		member.jack.position = member.home
		add_child(member.jack)
		member.jack.remove_from_group("vehicles")
		_jacks.append(member.jack)
	return member.jack


## Der nächste freie Platz auf dem Boden, mindestens so weit weg, nicht auf einer Ladebahn und nicht auf einem Stellplatz.
## off_racks: auch nicht dort, wo jemand vor einem Regal halten will.
## long: So weit ragt die Gabel nach hinten, auch sie versperrt keinen Stapel.
func free_floor(from: Vector3, least := 0.0, off_racks := false, long := 0.0) -> Transform3D:
	var best := from
	var nearest := INF
	for x in range(-9, 10):
		for z in range(-9, 10):
			var at := Vector3(from.x + x * 1.5, 0, from.z + z * 1.5)
			var far := at.distance_to(from)
			if far < least or far >= nearest or not _lanes.is_free(at) or not _lanes.is_free(at + Vector3(0, 0, 1.0)):
				continue
			if _is_on_a_lane(at) or _is_before_a_stack(at) or _members.any(func(member: CrewMember) -> bool: return member.jack != null and absf(member.home.x - at.x) < 1.9 and absf(member.home.z - at.z) < 2.9):
				continue
			if _around.blocks.any(func(block: Surroundings.Block) -> bool: return block.gap(Surroundings.flat(at)) < 0.8):
				continue
			if off_racks and (_is_where_haulers_turn(at) or _members.any(func(member: CrewMember) -> bool: return member.picking != null and member.picking.waits_at.distance_to(at) < 2.9)):
				continue
			if long > 0.0 and [0.5, 1.0].any(func(part: float) -> bool: return _is_before_a_stack(at + Vector3(0, 0, long * part)) or not _lanes.is_free(at + Vector3(0, 0, long * part))):
				continue
			if off_racks and is_before_a_rack(_game, at):
				continue
			nearest = far
			best = at
	return Transform3D(Basis.IDENTITY, best)


## Vor einem Regal, wo Packer halten.
static func is_before_a_rack(game: Game, at: Vector3) -> bool:
	return game.get_tree().get_nodes_in_group("stores").any(func(store: Store) -> bool:
		var there := (store.global_transform.affine_inverse() * at).abs()
		return store.kind() == &"regal" and there.x < 3.5 and there.z < Balance.CREW_RACK_FRONT)


func _is_before_a_stack(at: Vector3) -> bool:
	return _game.hall.empty_stacks().any(func(stack: Transform3D) -> bool:
		var there := (stack.affine_inverse() * at).abs()
		return there.x < 1.6 and there.z < 9.0)


static func _is_where_haulers_turn(at: Vector3) -> bool:
	return [Areas.TURNING, Areas.STAGING, Areas.SHIPPING].any(func(area: Rect2) -> bool: return area.grow(1.0).has_point(Vector2(at.x, at.z)))


static func _is_on_a_lane(at: Vector3) -> bool:
	for i in Hall.OUTBOUND_GATES.size() + 1:
		if Hall.outbound_lane(i).grow(1.5).has_point(Vector2(at.x, at.z)):
			return true
	return Hall.INBOUND_AREA.grow(1.0).has_point(Vector2(at.x, at.z))


## Stellplatz in einer Ladebahn, drei nebeneinander, hinten am Tor beginnend. Er liegt so wie die Bahn.
static func bay_place(lane: int, index: int) -> Transform3D:
	var area := Hall.outbound_lane(lane)
	var middle := Vector3(area.get_center().x, 0, area.get_center().y)
	var lies := area.size.x > area.size.y
	var long := maxf(area.size.x, area.size.y)
	var in_front := Vector3.RIGHT if lies else Vector3.BACK
	if middle.dot(in_front) > 0.0:
		in_front = -in_front
	var aside := in_front.cross(Vector3.UP)
	return Transform3D(Basis(Vector3.UP, PI / 2 if lies else 0.0), middle + in_front * (0.75 - long / 2 + index / 3 * 1.8) + aside * (index % 3 - 1) * 0.95)


## Steht dort nichts, und will kein anderer gerade dorthin?
func is_bay_free(place: Transform3D, who: CrewMember) -> bool:
	var mine: Array[Pallet] = []
	if who and who.jack is LongJack:
		mine = (who.jack as LongJack).loads()
	for pallet: Node3D in get_tree().get_nodes_in_group("pallets"):
		if pallet not in mine and pallet.global_position.distance_to(place.origin) < 0.9:
			return false
	for member in _members:
		if member == who:
			continue
		if member.pallet and is_instance_valid(member.pallet) and member.pallet.global_position.distance_to(place.origin) < 0.9:
			return false
		var step: Array = member.duty.step() if member.duty else []
		if step and step[0] == Duty.Step.SET_DOWN and (step[1] as Transform3D).origin.distance_to(place.origin) < 0.9:
			return false
	return true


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
		if not _rooms.is_usable():
			_scan_rooms()
		_layout = now
		# Das Rolltor der Kühle geht vor jedem auf und ist für die Wege offen.
		_grid.skip.clear()
		if _game.hall.cool_room:
			_grid.skip.append(_game.hall.cool_room.door())
		_grid.scan(Hall.room_rect())


func _order_of(index: int) -> Order:
	for order in _game.orders:
		if order.helper == index:
			return order
	return null


## Was gerade im Weg steht und wer unterwegs ist, auch für Matze.
func around() -> Surroundings:
	return _around


## Auch ohne Personal: Die Besprechung sucht damit ihren Platz.
func grid() -> WalkGrid:
	_watch_layout()
	return _grid


## Am Morgen vom Eingang in den Kreis. Alle sind verschieden weit: Die einen stehen noch an der Pinnwand, andere sind schon auf dem Flur.
func gather(index: int, place: Vector3, centre: Vector3, wait: float) -> void:
	var member := _members[index]
	if member.order:
		_close(member)
		member.order = null
	var starts := Entrance.CREW_START.size()
	@warning_ignore("integer_division")
	var start := Entrance.CREW_START[index % starts] + Vector3(0.6 * (index / starts), 0, 0)
	if not is_seen(member.position) and not is_seen(start):
		member.position = start
	member.gather(place, centre, wait)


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
	if _game.day.is_working() and not _lunch and _game.staff.bodies and _lanes.is_usable():
		_wait_at_station(member, wait)
		return
	var to := canteen_spot(index) if _lunch else _break_spot(index)
	member.rest_look = _canteen_table(index) if _lunch else _table_of(index)
	member.rest(to, wait)


## Während der Arbeit wartet man bei seinem Gerät, nicht am Pausentisch. Warum, steht über dem Kopf, siehe Staffing.
func _wait_at_station(member: CrewMember, wait: float) -> void:
	if member.hauling:
		return
	_jack_of(member)
	var to := member.home
	for turn in 8:
		var at := member.home + Vector3(0, 0, 1.3).rotated(Vector3.UP, turn * PI / 4)
		if _grid.is_free(at) and at.distance_to(member.jack.position) > 0.9:
			to = at
			break
	member.rest_look = member.home
	member.rest(to, wait)


## Nach der Besprechung an die Arbeit: Wer noch keinen Auftrag hat, wartet bei seinem Gerät.
func dismiss() -> void:
	for i in _members.size():
		if _members[i].order == null:
			_send_to_break(i, i * Balance.CREW_STAGGER)


func _canteen_table(index: int) -> Vector3:
	return Entrance.CANTEEN_TABLES[index / 4 % Entrance.CANTEEN_TABLES.size()]


func canteen_spot(index: int) -> Vector3:
	var more := index - Entrance.CANTEEN_TABLES.size() * 4
	if more >= 0:
		return Entrance.CANTEEN_TABLES[0] + CANTEEN_STANDS[more % CANTEEN_STANDS.size()]
	return _canteen_table(index) + Vector3(0.95 if index % 2 else -0.95, 0, 0.3 if index % 4 < 2 else -0.3)


## Der Einlass am Wendeplatz.
func gate() -> TurnGate:
	return _right_of_way.gate


## Fußweg, auch durch die Räume neben der Halle. Beides trifft sich am Durchgang.
func way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var inside := Entrance.covers(from)
	if inside and Entrance.covers(to):
		return _rooms.path(from, to)
	if inside:
		var result := _rooms.path(from, Entrance.HALL_SPOT)
		result.append_array(_grid.path(Entrance.HALL_SPOT, to))
		return result
	if Entrance.covers(to):
		var result := _grid.path(from, Entrance.HALL_SPOT)
		result.append_array(_rooms.path(Entrance.HALL_SPOT, to))
		return result
	return _grid.path(from, to)


## Türen öffnen sich dem Personal und zählen deshalb nicht als Wand.
func _scan_rooms() -> void:
	for door in _game.entrance.doors():
		_rooms.skip.append((door._shape.get_parent() as StaticBody3D).get_rid())
	var area := Entrance.AREAS[0]
	for other in Entrance.AREAS:
		area = area.merge(other)
	_rooms.scan(area.expand(Vector2(Entrance.HALL_SPOT.x - 1.0, Entrance.HALL_SPOT.z)))


func _break_spot(index: int) -> Vector3:
	var more := index - TABLES.size() * 4
	if more >= 0:
		return BREAK_STANDS + Vector3(more / 3 * 1.1, 0, more % 3 * 1.2)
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
