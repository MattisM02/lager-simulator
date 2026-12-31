extends TestCase
## Glaubwürdiges Personal: niemand geht durch etwas hindurch. Gemessen mit tools/crew_watch.gd, das auch
## tools/check_crew.gd über ganze Arbeitstage benutzt.

const Checker := preload("res://tools/check_crew.gd")
const BODIES := ["fahrzeug", "spieler", "kollege", "palette", "wand"]
## Freie Fläche in der Halle, auf der nichts steht.
const FREE := Vector3(0, 0, 7)
const TEST_SECONDS := {&"test_hauler_takes_three_shifted_1": 240.0, &"test_hauler_takes_three_shifted_2": 240.0,
		&"test_hauler_takes_three_shifted_3": 240.0, &"test_hauler_takes_three_shifted_4": 240.0}

var _game: Game
var _watch: CrewWatch


## saat: Damit beginnt alles, auch die ersten Sekunden. So lässt sich ein Fund nachstellen. Unter 0 würfelt es.
func _start(people: int, saat := -1) -> void:
	if saat >= 0:
		seed(saat)
	Game.start_seed = saat
	_game = add_scene("res://scenes/main.tscn")
	Game.start_seed = -1
	_game.weather._left = INF
	await physics_frames(10)
	_game._order_timer = 1000.0
	_game.player.crew = null
	_game.progress.owned[&"personal"] = people
	for i in 600:
		await physics_frames(1)
		if _game.crew.grid().is_usable() and _game.crew._rooms.is_usable():
			break
	Checker.add_long_jack(_game)
	_watch = CrewWatch.new(_game)


## Zwei Aufträge, die das Personal sofort bekommt: kein eigener Großauftrag, kein Sonderwunsch, und die Ware steht bereit.
## Sonst bleibt einer je nach Startlage liegen, bis nachgestellt ist.
func _keep_two_orders() -> void:
	_game.orders.resize(2)
	for i in 2:
		_game.orders[i].job = null
		_game.orders[i].quirks.clear()
		_game.orders[i].lines = {[&"zitronen", &"aepfel"][i]: 8} as Dictionary[StringName, int]


func _look(frames: int, each := Callable()) -> void:
	for i in frames:
		await get_tree().process_frame
		_watch.look(1.0 / 60.0)
		if each:
			each.call(i)


func _vehicle(title: String) -> Vehicle:
	var there := get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return is_ancestor_of(v) and v.title == title)
	# Ein neues Spiel beginnt nur mit der Hand-Ameise.
	return there[0] if there else _game.add_vehicle(Forklift.new() if title == "Gabelstapler" else PalletJack.new(), Vector3(5.5, 0, 9), 0.0)


func _put(vehicle: Vehicle, at: Vector3, yaw: float) -> void:
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	vehicle.speed = 0.0
	vehicle.reset_physics_interpolation()


## Alle ohne Auftrag, der Erste steht an dieser Stelle.
func _only_one(at: Vector3) -> CrewMember:
	_game.orders.clear()
	await physics_frames(5)
	var member := _game.crew.members()[0]
	member.position = at
	member.rest(at)
	await physics_frames(5)
	return member


## Das Prüfwerkzeug muss anschlagen, wenn etwas nicht stimmt, sonst beweist es nichts.
func test_crew_watch_notices_every_fault() -> void:
	await _start(2)
	_game.orders.clear()
	var member := await _only_one(FREE)
	await _look(30)
	check(_watch.total() == 0, "Fehlalarm im Stehen: %s" % [_watch.events])
	member.position += Vector3(1.5, 0, 0)
	await _look(3)
	check(_watch.counts.sprung == 1, "Sprung nicht bemerkt")
	# Ohne eigenen Körper käme er in alles hinein.
	member.gait.body.collision_mask = 0
	var jack := _vehicle("Ameise")
	_put(jack, member.position, 0.0)
	await _look(6)
	check(_watch.counts.fahrzeug > 0, "Körper im Fahrzeug nicht bemerkt")
	_put(jack, FREE + Vector3(6, 0, 0), 0.0)
	var mask := _game.player.collision_mask
	var stood := _game.player.global_position
	_game.player.collision_mask = 0
	member.position = _game.player.global_position
	await _look(6)
	check(_watch.counts.spieler > 0, "Körper im Spieler nicht bemerkt")
	# Ohne Boden fiele er aus der Halle, und was niemand sieht, zählt nicht.
	_game.player.collision_mask = mask
	_game.player.global_position = stood
	member.position = _game.crew.members()[1].position
	await _look(6)
	check(_watch.counts.kollege > 0, "Körper im Kollegen nicht bemerkt")
	var pallet := _game._add_pallet([&"aepfel", &"aepfel", &"aepfel", &"aepfel"], Transform3D(Basis.IDENTITY, FREE))
	await physics_frames(3)
	member.position = FREE
	await _look(6)
	check(_watch.counts.palette > 0, "Körper in Palette nicht bemerkt")
	pallet.free()
	member.position = Vector3(Hall.WEST, 0, 0)
	await _look(6)
	check(_watch.counts.wand > 0, "Körper in der Wand nicht bemerkt")
	member.position = FREE
	member.grip.goods.assign([&"aepfel", &"aepfel"])
	member.grip._pose = HoldPose.of(member.grip.goods)
	member.grip._places = HoldPose.places(member.grip.goods, member.grip._pose)
	await _look(6)
	check(_watch.counts.kiste_neu == 2, "Kisten aus dem Nichts nicht bemerkt: %d" % _watch.counts.kiste_neu)
	member.grip.goods.clear()
	await _look(6)
	check(_watch.counts.kiste_weg == 2, "Verschwundene Kisten nicht bemerkt")
	# Über den Boden geschoben, ohne Schritte.
	for i in 40:
		member.position += Vector3(0, 0, 0.03)
		await _look(1)
	check(_watch.counts.rutscht > 0, "Rutschende Füße nicht bemerkt")
	# Sonst dreht sie sich gleich wieder dorthin, wo sie arbeitet.
	_game.crew.set_process(false)
	for i in 6:
		member.rotation.y += 2.0
		await _look(1)
	await _look(2)
	check(_watch.counts.drehung > 0, "Ruckartige Drehung nicht bemerkt, %s fährt %s" % [member.duty.kind if member.duty else &"-", member.errand.rides()])


## Quer im Weg steht ein Fahrzeug, in dem der Spieler sitzt: Es geht außen herum und kommt an.
func test_crew_walks_around_an_occupied_vehicle() -> void:
	await _start(1)
	var member := await _only_one(FREE + Vector3(-5, 0, 0))
	for title: String in ["Ameise", "BT", "Gabelstapler"]:
		var vehicle := _vehicle(title)
		var home := vehicle.global_transform
		_put(vehicle, FREE, 0.0)
		_game.player.enter(vehicle)
		var to := FREE + Vector3(5.0 * -signf(member.position.x), 0, 0)
		member.rest(to)
		await _look(60 * 12)
		check(member.position.distance_to(to) < 0.4, "%s: kommt nicht vorbei, steht bei %s" % [title, member.position])
		_game.player.vehicle.driver = null
		_game.player.vehicle = null
		_put(vehicle, home.origin, home.basis.get_euler().y)
	check(_watch.total(BODIES) == 0, "Geht durch: %s" % [_watch.events])


## Fährt jemand geradewegs auf einen zu, tritt der beiseite. Kann er nicht weg, hält das Fahrzeug an ihm an.
func test_crew_steps_out_of_the_way_of_a_vehicle() -> void:
	await _start(1)
	var member := await _only_one(FREE)
	for title: String in ["Ameise", "BT", "Gabelstapler"]:
		var vehicle := _vehicle(title)
		member.position = FREE
		member.rest(FREE)
		_put(vehicle, FREE + Vector3(0, 0, 6), 0.0)
		await physics_frames(3)
		_game.player.enter(vehicle)
		Input.action_press(&"move_forward")
		await _look(60 * 3)
		Input.action_release(&"move_forward")
		check(vehicle.global_position.z < FREE.z + 3.0, "%s fährt gar nicht" % title)
		_game.player.vehicle.driver = null
		_game.player.vehicle = null
		vehicle.speed = 0.0
		_put(vehicle, FREE + Vector3(9, 0, 3), 0.0)
	check(_watch.total(BODIES) == 0, "Wird überfahren: %s" % [_watch.events])


## Stichprobe aus tools/check_crew.gd: volles Team, Paletten im Weg, geparkte Fahrzeuge in den Gassen.
func test_crew_at_work_never_walks_through_anything() -> void:
	var saat := randi() % 1000
	await _start(8, saat)
	Checker.fill_hall(_game, 4)
	await physics_frames(5)
	for i in 8:
		_game._new_order(false)
	await _look(60 * 45)
	check(_watch.walked + _watch.driven > 100.0, "Das Team ist nur %.0f m gelaufen und %.0f m gefahren" % [_watch.walked, _watch.driven])
	check(_watch.total(BODIES + ["sprung", "drehung"]) == 0, "Startwert %d, Verstöße: %s" % [saat, _watch.events.filter(func(event: Dictionary) -> bool: return event.art in BODIES or event.art in ["sprung", "drehung"])])


## Der Spieler steht sonst mitten auf der freien Fläche.
func _send_player_away() -> void:
	_game.player.global_position = FREE + Vector3(11, 0, 4)


## Führt einen Auftrag aus und sieht dabei zu; was herauskam, oder leer nach so vielen Sekunden.
func _run_duty(member: CrewMember, duty: Duty, seconds: float) -> StringName:
	member.give(duty)
	for i in int(seconds * 60.0):
		await _look(1)
		if duty.is_over():
			return duty.reason
	var step := duty.step()
	print("hängt bei Schritt %d %s, steht %s, will %s, Weg %s" % [duty.at, step, member.position, member.wants, member.gait.way])
	return &""


func _pallet(at: Vector3, count: int) -> Pallet:
	var pallet := Pallet.create(&"aepfel" if count else &"", count)
	_game.add_child(pallet)
	pallet.global_position = at
	return pallet


## Bricht sie ab, während sie gerade absetzt, ist danach nichts mehr zurückzulegen. Hier griff sie früher ins Leere.
func test_duty_stopped_while_lowering_puts_nothing_back() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var from := _pallet(FREE + Vector3(2, 0, 0), 8)
	var to := _pallet(FREE + Vector3(-2, 0, 0), 0)
	await _look(20)
	var duty := Duty.new().take(from, 2).put(to)
	member.give(duty)
	for i in 60 * 30:
		await _look(1)
		if member.grip.phase == Grip.Phase.LOWER:
			break
	check(member.grip.phase == Grip.Phase.LOWER, "Setzt nicht ab")
	member.errand.restart()
	for i in 60 * 30:
		if duty.is_over():
			break
		await _look(1)
	check(duty.is_over() and not member.grip.is_busy() and member.grip.goods.is_empty(), "Wird nicht fertig: Schritt %d, Griff %d" % [duty.at, member.grip.phase])
	check(from.crates.size() + to.crates.size() == 8, "Es sind %d statt 8 Kisten" % (from.crates.size() + to.crates.size()))


func test_duty_carries_every_crate_by_hand() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var from := _pallet(FREE + Vector3(3, 0, 0), 8)
	var to := _pallet(FREE + Vector3(3, 0, 3), 0)
	await _look(20)
	var seen := 8
	var duty := Duty.new().take(from, 4).put(to).take(from, 4).put(to)
	member.give(duty)
	for i in 60 * 40:
		await _look(1)
		var now := from.crates.size() + to.crates.size() + member.grip.goods.size()
		check(now == seen, "Es sind %d statt %d Kisten" % [now, seen])
		if duty.is_over() or now != seen:
			break
	check(duty.is_done(), "Endet mit „%s“ bei Schritt %d" % [duty.reason, duty.at])
	check(to.crates.size() == 8 and from.crates.is_empty(), "Drüben stehen %d" % to.crates.size())
	for kind: String in BODIES:
		check(_watch.total([kind]) == 0, "%s: %s" % [kind, _watch.events.filter(func(event: Dictionary) -> bool: return event.art == kind).slice(0, 3)])


## Nimmt ihm jemand die Ware weg, während er hinlangt, hört er auf. Er darf nicht mit leeren Händen ablegen wollen.
func test_duty_ends_when_the_goods_vanish_under_the_hand() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var from := _pallet(FREE + Vector3(2, 0, 0), 8)
	var to := _pallet(FREE + Vector3(-2, 0, 0), 0)
	await _look(20)
	var duty := Duty.new().take(from, 2).put(to)
	member.give(duty)
	for i in 60 * 20:
		await _look(1)
		if member.grip.phase == Grip.Phase.REACH:
			break
	check(member.grip.phase == Grip.Phase.REACH, "Langt nicht hin")
	while from.crates:
		from.remove_crate(&"aepfel")
	for i in 60 * 20:
		if duty.is_over():
			break
		await _look(1)
	check(duty.reason == Duty.NO_GOODS, "Endet mit „%s“ bei Schritt %d" % [duty.reason, duty.at])
	check(not member.grip.is_busy() and member.grip.goods.is_empty() and to.crates.is_empty(), "Hält oder legt etwas ab, das es nicht gibt")


func test_duty_dropped_midway_brings_the_goods_back() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var from := _pallet(FREE + Vector3(2, 0, 0), 8)
	var to := _pallet(FREE + Vector3(-6, 0, 0), 0)
	await _look(20)
	var duty := Duty.new().take(from, 2).put(to)
	member.give(duty)
	for i in 60 * 20:
		await _look(1)
		if duty.at == 1 and not member.grip.is_busy():
			break
	check(from.crates.size() == 6, "Nichts genommen")
	member.drop_duty()
	for i in 60 * 20:
		if duty.is_over():
			break
		await _look(1)
	check(duty.reason == Duty.REPLACED and from.crates.size() == 8, "„%s“, %d Kisten" % [duty.reason, from.crates.size()])


func test_duty_restocks_from_above_with_the_forklift() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE + Vector3(4, 0, 3))
	var truck := _vehicle("Gabelstapler")
	truck.position = FREE + Vector3(6, 0, 4)
	var rack := _game.add_rack(FREE + Vector3(0, 0, -2), 0.0)
	var reserve := _pallet(rack.slot_transform(4).origin, 28)
	rack.put(reserve, 4)
	await _look(200)
	var duty := Duty.new(&"nachstellen").mount(truck).grab(reserve).drop(rack, 1).dismount()
	check(await _run_duty(member, duty, 90.0) == Duty.DONE, "Endet mit „%s“ bei Schritt %d" % [duty.reason, duty.at])
	check(rack.slots[1] == reserve and rack.slots[4] == null, "Steht nicht unten")
	check(truck.worker == null and truck.is_physics_processing(), "Der Stapler gehört ihr noch")
	for kind: String in BODIES:
		check(_watch.total([kind]) == 0, "%s: %s" % [kind, _watch.events.filter(func(event: Dictionary) -> bool: return event.art == kind).slice(0, 3)])


func test_duty_picks_with_the_jack_beside_the_goods() -> void:
	await _pick_with("Ameise")


func test_duty_picks_with_the_hand_jack() -> void:
	await _pick_with("Hand-Ameise")


func _pick_with(title: String) -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE + Vector3(4, 0, 3))
	var jack := _vehicle(title) if title != "Hand-Ameise" else _game.add_vehicle(HandJack.new(), Vector3.ZERO, 0.0)
	jack.position = FREE + Vector3(6, 0, 4)
	var empty := _pallet(FREE + Vector3(-4, 0, 6), 0)
	var source := _pallet(FREE + Vector3(0, 0, -4), 8)
	await _look(200)
	var duty := Duty.new(&"kommissionieren").mount(jack).grab(empty).drive(FREE + Vector3(-1, 0, -2), FREE + Vector3(-5, 0, -2)) \
			.take(source, 4).put(empty).take(source, 4).put(empty).set_down(Transform3D(Basis.IDENTITY, FREE + Vector3(-8, 0, 0))).dismount()
	check(await _run_duty(member, duty, 120.0) == Duty.DONE, "Endet mit „%s“ bei Schritt %d" % [duty.reason, duty.at])
	check(empty.crates.size() == 8 and empty.global_position.distance_to(FREE + Vector3(-8, 0, 0)) < 0.1, "%d Kisten bei %s" % [empty.crates.size(), empty.global_position])
	for kind: String in BODIES:
		check(_watch.total([kind]) == 0, "%s: %s" % [kind, _watch.events.filter(func(event: Dictionary) -> bool: return event.art == kind).slice(0, 3)])


func test_duty_ends_when_the_vehicle_is_taken() -> void:
	await _start(1)
	var member := await _only_one(FREE)
	var jack := _vehicle("Ameise")
	jack.position = FREE + Vector3(4, 0, 0)
	_game.player.enter(jack)
	var duty := Duty.new().mount(jack).dismount()
	check(await _run_duty(member, duty, 5.0) == Duty.NO_GEAR, "„%s“" % duty.reason)


func test_crew_packs_an_order_crate_by_crate() -> void:
	await _start(1)
	Checker.fill_hall(_game, 4)
	await _look(5)
	var member := _game.crew.members()[0]
	member.position = _game.hall.empty_stacks()[0].origin + Vector3(0, 0, 4)
	await _look(2)
	_watch = CrewWatch.new(_game)
	_game.orders[0].lines = {&"zitronen": 8} as Dictionary[StringName, int]
	var order: Order = null
	var put: Array[float] = []
	var there := 0
	for i in 60 * 120:
		await _look(1)
		if member.picking and is_instance_valid(member.picking.pallet) and member.picking.pallet.crates.size() > there:
			there = member.picking.pallet.crates.size()
			put.append(i / 60.0)
		order = member.order if member.order else order
		if _game.crew.finished > 0:
			break
	check(_game.crew.finished > 0, "Nicht fertig")
	var gaps := range(1, put.size()).map(func(k: int) -> float: return put[k] - put[k - 1])
	gaps.sort()
	check(gaps.size() == 7 and absf(gaps[3] - Balance.CREW_CRATE) < 0.25, "Takt je Kiste: %s" % [gaps])
	check(_watch.carried == order.crates() if order else false, "%d Kisten getragen" % _watch.carried)
	for kind: String in BODIES + ["kiste_neu", "kiste_weg", "kiste_springt", "wagen_fest", "drehung"]:
		check(_watch.total([kind]) == 0, "%s: %s" % [kind, _watch.events.filter(func(event: Dictionary) -> bool: return event.art == kind).slice(0, 3)])


## Regalware packt das Personal umkartonweise, und keine Packung verschwindet dabei.
func test_crew_packs_a_shelf_order_and_loses_nothing() -> void:
	await _start(1)
	var lines: Dictionary[StringName, int] = {&"tomaten": 12, &"milch": 6}
	var rack := _game.add_rack(FREE + Vector3(0, 0, -2), 0.0)
	var i := 0
	for good: StringName in lines:
		var crates: Array[StringName] = []
		crates.resize(Goods.per_pallet(good))
		crates.fill(good)
		rack.put(_game._add_pallet(crates, rack.slot_transform(i)), i)
		i += 1
	await physics_frames(5)
	_game.crew.members()[0].position = _game.hall.empty_stacks()[0].origin + Vector3(0, 0, 4)
	_game.orders.resize(1)
	_game.orders[0].lines = lines
	var member := _game.crew.members()[0]
	var pallet: Pallet = null
	for frame in 60 * 100:
		await physics_frames(1)
		pallet = member.picking.pallet if member.picking and is_instance_valid(member.picking.pallet) else pallet
		if pallet and pallet.crates.size() == 18:
			break
	check(pallet != null and pallet.contents() == lines, "Auf der Palette: %s" % [pallet.contents() if pallet else {}])
	check(pallet != null and pallet.stack.pieces.size() == 2, "Nicht zwei Umkartons")
	for slot in 2:
		var good: StringName = lines.keys()[slot]
		check(rack.slots[slot].crates.size() == Goods.per_pallet(good) - lines[good], "%s: im Fach liegen %d" % [good, rack.slots[slot].crates.size()])


## Ein BT-Fahrer bringt Geliefertes vom Wareneingang zu „Sonstige ab“, ohne dass etwas springt.
func test_hauler_drives_from_the_inbound() -> void:
	await _start(0)
	_send_player_away()
	_game.progress.owned[&"fahrer_bt"] = 1
	_game.progress.changed.emit()
	_game.flow.phase = maxi(_game.flow.phase, 3)
	_pallet(Hall.inbound_slot(1), 12).fresh = true
	var brought: Array[Flow.Work] = []
	_game.flow.work_done.connect(func(work: Flow.Work) -> void: brought.append(work))
	await _look(120)
	_watch = CrewWatch.new(_game)
	for i in 60 * 90:
		await _look(1)
		if brought:
			break
	check(brought.size() == 1 and Flow.station_at(brought[0].pallet.global_position) == Flow.BEREIT, "Nichts bei „Sonstige ab“ angekommen")
	check(_watch.total(BODIES + ["sprung"]) == 0, "%s" % [_watch.events.filter(func(event: Dictionary) -> bool: return event.art in BODIES + ["sprung"]).slice(0, 5)])
	check(_watch.seconds.wagen_fest < 0.3, "BT %.1f s in etwas Festem: %s" % [_watch.seconds.wagen_fest, _watch.events.filter(func(event: Dictionary) -> bool: return event.art == "wagen_fest").slice(0, 4)])


## Drei Paletten nebeneinander: Er nimmt alle auf einmal mit und stellt jede auf ihren eigenen Platz.
func test_hauler_takes_three_at_once() -> void:
	await _takes_three(Vector3.ZERO)


## Zwei Zentimeter daneben: Früher fuhr er dann zwischen Palette und Wand und kam nicht mehr heraus.
func test_hauler_takes_three_that_stand_a_bit_aside() -> void:
	await _takes_three(Vector3(0.02, 0, -0.02))


## Zwanzig feste Versätze: Zentimeter entscheiden, wie er heranfährt. In vier Teilen, damit keiner zu lange läuft.
func test_hauler_takes_three_shifted_1() -> void:
	await _takes_shifted(0)


func test_hauler_takes_three_shifted_2() -> void:
	await _takes_shifted(5)


func test_hauler_takes_three_shifted_3() -> void:
	await _takes_shifted(10)


func test_hauler_takes_three_shifted_4() -> void:
	await _takes_shifted(15)


func _takes_shifted(first: int) -> void:
	var dice := RandomNumberGenerator.new()
	for number in range(first, first + 5):
		dice.seed = number
		await _takes_three(Vector3(dice.randf_range(-0.03, 0.03), 0, dice.randf_range(-0.03, 0.03)), number)
		_game.queue_free()
		await physics_frames(3)


func _takes_three(aside: Vector3, saat := -1) -> void:
	await _start(0, saat)
	_send_player_away()
	_game.progress.owned[&"fahrer_bt"] = 1
	_game.progress.changed.emit()
	_game.flow.phase = maxi(_game.flow.phase, 3)
	for i in 3:
		_pallet(Hall.inbound_slot(1 + i) + aside, 12).fresh = true
	var brought: Array[Pallet] = []
	_game.flow.work_done.connect(func(work: Flow.Work) -> void: brought.append(work.pallet))
	await _look(120)
	_watch = CrewWatch.new(_game)
	var driver := _game.crew.haulers()[0]
	var most := 0
	for i in 60 * 150:
		await _look(1)
		most = maxi(most, (driver.jack as LongJack).loads().size() if driver.jack else 0)
		if brought.size() == 3:
			break
	check(most == 3, "%s: nur %d auf einmal geladen" % [aside, most])
	check(brought.size() == 3 and brought.all(func(pallet: Pallet) -> bool: return Flow.station_at(pallet.global_position) == Flow.BEREIT), "%s: nur %d angekommen" % [aside, brought.size()])
	for i in brought.size():
		for k in i:
			check(brought[i].global_position.distance_to(brought[k].global_position) > 0.9, "Zwei Paletten ineinander")
	check(_watch.total(BODIES + ["sprung"]) == 0, "%s" % [_watch.events.filter(func(event: Dictionary) -> bool: return event.art in BODIES + ["sprung"]).slice(0, 5)])
	check(_watch.seconds.wagen_fest < 0.3, "BT %.1f s in etwas Festem: %s" % [_watch.seconds.wagen_fest, _watch.events.filter(func(event: Dictionary) -> bool: return event.art == "wagen_fest").slice(0, 4)])


## Steht er mit der langen Gabel in der Ecke, wo er nicht drehen kann, setzt er auf seiner Spur zurück.
func test_hauler_gets_out_of_a_corner() -> void:
	await _start(0)
	_send_player_away()
	_game.progress.owned[&"fahrer_bt"] = 1
	_game.progress.changed.emit()
	for i in 4:
		_pallet(Hall.inbound_slot(i), 12)
	for i in 600:
		await _look(1)
		if _game.crew.haulers() and _game.crew.haulers()[0].hauling and _game.crew.haulers()[0].jack:
			break
	var driver := _game.crew.haulers()[0]
	driver.hauling._pause = INF
	driver.give(Duty.new(&"probe").mount(driver.jack).drive(Vector3(-37.86, 0, 38.7)).drive(Vector3(-20, 0, 12)))
	var deepest := -INF
	for i in 60 * 150:
		await _look(1)
		if driver.jack:
			deepest = maxf(deepest, driver.jack.position.z)
		if deepest > 38.0 and driver.jack.position.distance_to(Vector3(-20, 0, 12)) < 1.0:
			break
	check(deepest > 38.0, "Er war nie in der Ecke: %.1f" % deepest)
	check(driver.jack.position.distance_to(Vector3(-20, 0, 12)) < 1.0, "Er steckt bei %s" % driver.jack.position)
	check(_watch.total(BODIES + ["sprung"]) == 0, "%s" % [_watch.events.slice(0, 5)])


## Ein BT-Fahrer mit einer Palette auf der Gabel, unterwegs zu seinem zugesagten Platz.
func _carrying() -> CrewMember:
	await _start(0)
	_send_player_away()
	_game.progress.owned[&"fahrer_bt"] = 1
	_game.progress.changed.emit()
	_game.flow.phase = maxi(_game.flow.phase, 3)
	_pallet(Hall.inbound_slot(1), 12).fresh = true
	await _look(120)
	var driver := _game.crew.haulers()[0]
	for i in 60 * 60:
		await _look(1)
		if driver.jack and driver.jack.load_pallet and driver.duty and driver.duty.kind == Hauling.BRINGS:
			break
	check(not _game.flow._spots_promised().is_empty(), "Kein Platz zugesagt")
	return driver


## Der Platz der Palette, die er als nächste abstellt.
func _promised(driver: CrewMember) -> Vector3:
	return driver.hauling._works.filter(func(work: Flow.Work) -> bool: return work.pallet == driver.jack.load_pallet)[0].to


## Was er schon auf der Gabel hat, behält seinen Platz: Eine neue Palette bekommt einen anderen. Stellt der Spieler etwas
## darauf, weicht er aus.
func test_hauler_keeps_his_spot_while_carrying() -> void:
	var driver := await _carrying()
	var first := driver.jack.load_pallet
	var mine := _promised(driver)
	var second := _pallet(Hall.inbound_slot(2), 12)
	second.fresh = true
	await _look(120)
	var next := _game.flow.waiting([Flow.HOLEN]).filter(func(work: Flow.Work) -> bool: return work.pallet == second)
	check(next.size() == 1 and next[0].to.distance_to(mine) > 1.2, "Derselbe Platz ist zweimal vergeben: %s" % mine)
	_pallet(mine, 12)
	for i in 60 * 60:
		await _look(1)
		if first not in (driver.jack as LongJack).loads():
			break
	check(Flow.station_at(first.global_position) == Flow.BEREIT and first.global_position.distance_to(mine) > 1.2, "Weicht nicht aus, Palette bei %s, zugesagt %s" % [first.global_position, mine])


func test_hauler_spot_is_free_again_when_he_is_gone() -> void:
	var driver := await _carrying()
	_game.progress.owned[&"fahrer_bt"] = 0
	_game.progress.changed.emit()
	await _look(60 * 5)
	check(_game.flow._spots_promised().is_empty(), "Nach der Entlassung noch vergeben: %s" % [_game.flow._spots_promised()])


func test_hauler_spot_is_free_again_when_he_changes_his_role() -> void:
	var driver := await _carrying()
	var loads: Array[Pallet] = (driver.jack as LongJack).loads()
	_game.progress.level = 20
	_game.money = 1000000
	check(_game.staff.move(&"fahrer_bt", &"personal"), "Lässt sich nicht umteilen")
	for i in 60 * 70:
		await _look(1)
		if loads.all(func(pallet: Variant) -> bool: return not is_instance_valid(pallet) or pallet.collision_layer != 0):
			break
	await _look(60)
	check(_game.flow._spots_promised().is_empty(), "Nach dem Umteilen noch vergeben: %s" % [_game.flow._spots_promised()])
	# Die Ware, die er geladen hat, geht dabei nicht verloren.
	check(loads.all(func(pallet: Variant) -> bool: return is_instance_valid(pallet) and pallet.collision_layer != 0), "Seine Paletten stehen nicht in der Halle")


## Alle Ware, die irgendwo liegt, steht, gefahren oder getragen wird, nach Sorten.
func _all_goods() -> Dictionary:
	var result := {}
	for pallet: Node in _game.find_children("*", "", true, false):
		if pallet is Pallet and not pallet.is_queued_for_deletion():
			for good: StringName in pallet.crates:
				result[good] = int(result.get(good, 0)) + 1
		elif pallet is LooseCrate or pallet is Fallen:
			result[pallet.good] = int(result.get(pallet.good, 0)) + (pallet.count if pallet is Fallen else 1)
	for member in _game.crew.members():
		for good: StringName in member.grip.goods:
			result[good] = int(result.get(good, 0)) + 1
	return result


func _load_again() -> void:
	var save: Dictionary = bytes_to_var(var_to_bytes(_game.to_save()))
	_game.free()
	_game = load("res://scenes/main.tscn").instantiate()
	_game._saved = save
	add_child(_game)
	_watch = CrewWatch.new(_game)
	await physics_frames(20)


## Ein BT-Fahrer mit so vielen Paletten auf der Gabel.
func _loaded_hauler(count: int) -> LongJack:
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if Flow.station_at(pallet.global_position) == Flow.ANNAHME:
			pallet.free()
	_game.progress.owned[&"fahrer_bt"] = 1
	_game.progress.changed.emit()
	for i in 300:
		await _look(1)
		if _game.crew.haulers() and _game.crew.haulers()[0].jack:
			break
	var jack: LongJack = _game.crew.haulers()[0].jack
	for i in count:
		var at: Vector3 = jack.global_transform * Vector3(0, 0, [0.86, 2.08, 3.3][i])
		jack.grab(_pallet(at * Vector3(1, 0, 1), 12))
	check(jack.loads().size() == count, "Trägt %d statt %d" % [jack.loads().size(), count])
	return jack


## Wer mitten in der Arbeit speichert, findet danach genau dieselbe Ware vor: nichts fehlt, nichts ist doppelt.
func test_saving_keeps_what_the_hauler_carries() -> void:
	for count: int in [1, 2, 3]:
		await _start(0)
		_send_player_away()
		await _loaded_hauler(count)
		var before := _all_goods()
		await _load_again()
		check(_all_goods() == before, "%d Paletten auf der Gabel: vorher %s, nachher %s" % [count, before, _all_goods()])
		_game.free()


func test_saving_keeps_what_the_picker_packs() -> void:
	# Einmal mit Ware in den Händen, einmal mit Ware auf der angefangenen Palette.
	for hands: bool in [true, false]:
		await _start(1)
		_send_player_away()
		var member := _game.crew.members()[0]
		_game.orders.resize(1)
		_game.orders[0].lines = {&"zitronen": 6} as Dictionary[StringName, int]
		for i in 60 * 80:
			await _look(1)
			if (not member.grip.goods.is_empty()) if hands else (member.pallet and member.grip.goods.is_empty() and member.pallet.crates.size() > 0):
				break
		var before := _all_goods()
		var carried: Array = member.grip.goods + (member.pallet.crates if member.pallet else [] as Array[StringName])
		check(not carried.is_empty(), "Er trägt noch nichts")
		await _load_again()
		check(_all_goods() == before, "Vorher %s, nachher %s" % [before, _all_goods()])
		_game.free()


## Abends ausgestempelt, während der BT noch beladen ist: Am nächsten Morgen ist alles noch da, auch nach dem Laden.
func test_goods_stay_hauler_at_the_end_of_the_day() -> void:
	await _start(0)
	_send_player_away()
	_game.orders.clear()
	_game._order_timer = INF
	var jack := await _loaded_hauler(3)
	var before := _all_goods()
	_game.day.running = true
	_game.day._stamp_out()
	await _look(60 * 2)
	check(jack.loads().size() > 0, "Die Gabel ist schon leer")
	check(_all_goods() == before, "Nach dem Ausstempeln: vorher %s, nachher %s" % [before, _all_goods()])
	_game.day._go_home(false)
	_game.day.go_on()
	await _look(60)
	check(_all_goods() == before, "Am nächsten Morgen: vorher %s, nachher %s" % [before, _all_goods()])
	await _load_again()
	check(_all_goods() == before, "Nach dem Laden: vorher %s, nachher %s" % [before, _all_goods()])


## In Spielständen von früher kann Ware fehlen, die gerade unterwegs war. Der Auftrag bleibt trotzdem zu schaffen.
func test_old_save_with_lost_goods_can_still_be_finished() -> void:
	await _start(0)
	_send_player_away()
	_game.progress.level = 20
	_game.money = 100000
	_game.orders.resize(1)
	_game.orders[0].lines = {&"mehl": 6} as Dictionary[StringName, int]
	for pallet: Node in _game.find_children("*", "", true, false):
		if pallet is Pallet and &"mehl" in pallet.crates:
			(pallet as Pallet).fill([])
	check(_game.stock().get(&"mehl", 0) == 0, "Es ist noch Mehl da")
	await _load_again()
	check(_game.may_save, "Der Stand lädt nicht sauber")
	check(_game.orders.any(func(order: Order) -> bool: return order.lines.get(&"mehl", 0) == 6), "Der Auftrag ist weg: %s" % [_game.orders.map(func(order: Order) -> Dictionary: return order.lines)])
	check(_game.refill_needs().any(func(need: Dictionary) -> bool: return need.good == &"mehl"), "Niemand sieht, dass Mehl fehlt: %s" % [_game.refill_needs()])
	check(_game.order_goods(&"mehl"), "Mehl lässt sich nicht nachbestellen")
	for i in 60 * 60:
		await _look(1)
		if _game.stock().get(&"mehl", 0) >= 6:
			break
	check(_game.stock().get(&"mehl", 0) >= 6, "Das Mehl kommt nicht: %s" % [_game.stock()])


## Entlassen, umgeteilt oder Feierabend mitten in der Arbeit: Die Ware bleibt im Lager, bei Packern wie beim Stapler.
func _loses_nothing(post: StringName, how: StringName, in_hands := false) -> void:
	await _start(1 if post == &"personal" else 0)
	_send_player_away()
	_game.progress.level = 20
	_game.money = 1000000
	if post == &"fahrer_stapler":
		_game.progress.owned[post] = 1
		_game.progress.changed.emit()
		_game._spawn_inbound(&"mehl", 7)
	_game.orders.resize(1)
	_game.orders[0].lines = {&"zitronen": 6} as Dictionary[StringName, int]
	var ready := false
	for i in 60 * 80:
		await _look(1)
		if post == &"personal":
			var member := _game.crew.members()[0]
			ready = not member.grip.goods.is_empty() if in_hands else member.pallet != null and member.grip.goods.is_empty() and member.pallet.crates.size() > 0
		else:
			var stower := _game.stowers()[0]
			ready = not stower.cargo().is_empty() and stower.truck.fork_height > (0.8 if in_hands else 0.1)
		if ready:
			break
	check(ready, "%s hat noch nichts" % post)
	var before := _all_goods()
	match how:
		&"entlassen":
			_game.progress.owned[post] = 0
			_game.progress.changed.emit()
		&"umgeteilt":
			check(_game.staff.move(post, &"personal" if post == &"fahrer_stapler" else &"fahrer_stapler"), "Lässt sich nicht umteilen")
		&"feierabend":
			_game.day.running = true
			_game.day._stamp_out()
	await _look(60 * 25)
	check(_all_goods() == before, "%s %s: vorher %s, nachher %s" % [post, how, before, _all_goods()])
	_game.free()


func test_goods_stay_picker_dismissed_with_full_hands() -> void:
	await _loses_nothing(&"personal", &"entlassen", true)


func test_goods_stay_picker_dismissed_with_a_begun_pallet() -> void:
	await _loses_nothing(&"personal", &"entlassen", false)


func test_goods_stay_picker_with_a_new_role_and_full_hands() -> void:
	await _loses_nothing(&"personal", &"umgeteilt", true)


func test_goods_stay_picker_with_a_new_role_and_a_begun_pallet() -> void:
	await _loses_nothing(&"personal", &"umgeteilt", false)


func test_goods_stay_picker_at_the_end_of_the_day() -> void:
	await _loses_nothing(&"personal", &"feierabend", true)


func test_goods_stay_stower_dismissed() -> void:
	await _loses_nothing(&"fahrer_stapler", &"entlassen", true)


func test_goods_stay_stower_with_a_new_role() -> void:
	await _loses_nothing(&"fahrer_stapler", &"umgeteilt", true)


func test_goods_stay_stower_at_the_end_of_the_day() -> void:
	await _loses_nothing(&"fahrer_stapler", &"feierabend", true)


## Verschwunden, oder der Spieler hat sie ihm vor der Nase weggenommen.
func test_hauler_spot_is_free_again_when_the_pallet_is_gone() -> void:
	for taken: bool in [false, true]:
		await _start(0)
		_send_player_away()
		_game.progress.owned[&"fahrer_bt"] = 1
		_game.progress.changed.emit()
		_game.flow.phase = maxi(_game.flow.phase, 3)
		var pallet := _pallet(Hall.inbound_slot(1), 12)
		pallet.fresh = true
		var driver: CrewMember = null
		for i in 60 * 10:
			await _look(1)
			driver = _game.crew.haulers()[0] if _game.crew.haulers() else null
			if driver and driver.hauling and driver.hauling._works:
				break
		var gone: Array[Pallet] = []
		for work in driver.hauling._works:
			gone.append(work.pallet)
		check(not gone.is_empty() and _game.flow._spots_promised().size() == gone.size(), "Kein Platz zugesagt")
		for one in gone:
			if taken:
				one.set_carried(true)
				one.position = Vector3(16, 3, 20)
			else:
				one.free()
		for i in 60 * 45:
			await _look(1)
			if not driver.hauling._works.any(func(work: Flow.Work) -> bool: return not is_instance_valid(work.pallet) or work.pallet in gone):
				break
		check(not driver.hauling._works.any(func(work: Flow.Work) -> bool: return not is_instance_valid(work.pallet) or work.pallet in gone), "Platz noch vergeben, genommen: %s" % taken)
		_game.free()


func test_hauler_spot_is_free_again_after_the_day_and_after_loading() -> void:
	var driver := await _carrying()
	var save := _game.to_save()
	_game.day.running = true
	_game.day._stamp_out()
	await _look(60 * 30)
	# Was er noch auf der Gabel hat, behält seinen Platz bis zum nächsten Morgen, sonst nichts.
	check(_game.flow._spots_promised().size() <= (driver.jack as LongJack).loads().size(), "Nach Feierabend noch vergeben: %s" % [_game.flow._spots_promised()])
	_game.free()
	_game = load("res://scenes/main.tscn").instantiate()
	_game._saved = save
	add_child(_game)
	_watch = CrewWatch.new(_game)
	await physics_frames(60)
	check(_game.may_save and _game.flow._spots_promised().is_empty(), "Nach dem Laden noch vergeben")


## Quer abgestellte Palette, und der Spieler bleibt neben der Stelle stehen, an der er dafür wenden muss.
func test_hauler_turns_beside_a_player_who_stays() -> void:
	await _start(0)
	_game.progress.owned[&"fahrer_bt"] = 1
	_game.progress.owned[&"personal"] = 1
	_game.progress.changed.emit()
	_game.flow.phase = maxi(_game.flow.phase, 3)
	_game.player.global_position = Vector3(0, 0, 7)
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if Flow.station_at(pallet.global_position) == Flow.ANNAHME:
			pallet.free()
	var order := _game.orders[0]
	order.lines = {&"aepfel": 5} as Dictionary[StringName, int]
	order.quirks.clear()
	if order.job:
		_game.jobs.list.erase(order.job)
		order.job = null
	_game.orders.assign([order])
	var load: Array[StringName] = [&"aepfel", &"aepfel", &"aepfel", &"aepfel", &"aepfel"]
	var pallet := _game._add_pallet(load, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(8.9, 0, 6)))
	pallet.begun = 1.0
	for i in 60 * 70:
		await _look(1)
		order.helper = -1
		if not is_instance_valid(pallet) or pallet.collision_layer == 0:
			break
	check(not is_instance_valid(pallet) or pallet.collision_layer == 0, "Nimmt die quer stehende Palette nicht auf: %s" % [_game.crew.haulers().map(func(one: CrewMember) -> Array: return [one.jack.position if one.jack else null, one.duty.kind if one.duty else &"", one.hauling.stuck if one.hauling else &""])])


## Am Gangende vor der Ostwand: Er soll nach Westen schauen, kommt aber von Westen und kann dort nicht wenden.
func test_picker_reaches_the_last_slot_of_the_aisle() -> void:
	await _start(1)
	_send_player_away()
	_game.money = 100000
	_game.buy_upgrade(&"gang")
	await physics_frames(120)
	var member := await _only_one(Vector3(12, 0, 4.0))
	var jack := _game.crew._jack_of(member)
	jack.position = Vector3(12, 0, 2.95)
	jack.rotation.y = -PI / 2
	await physics_frames(60)
	jack.grab(Pallet.create())
	member.give(Duty.new(&"packen").mount(jack).drive(Vector3(21.67, 0, 2.95), Vector3(20.67, 0, 2.95)))
	for i in 60 * 45:
		await _look(1)
		if member.duty == null:
			break
	check(member.duty == null and jack.position.distance_to(Vector3(21.67, 0, 2.95)) < 0.3, "Steht bei %s, %.2f" % [jack.position, jack.rotation.y])
	check(absf(angle_difference(jack.rotation.y, PI / 2)) < 0.1, "Schaut nach %.2f" % jack.rotation.y)


## Zwischen zwei Regalen Rücken an Rücken holt niemand Ware. Wer doch einmal im Regal steht, geht heraus und packt weiter.
func test_picker_inside_a_rack_walks_out_and_packs_on() -> void:
	await _start(1)
	_send_player_away()
	_game.money = 100000
	_game.buy_upgrade(&"gang")
	await physics_frames(120)
	var member := await _only_one(Vector3(16, 0, 4.0))
	var racks := get_tree().get_nodes_in_group("racks").filter(func(rack: Rack) -> bool: return rack.global_position.z > 0.0 and rack.slots[0] != null)
	check(not racks.is_empty(), "Kein Regal mit Ware")
	if racks.is_empty():
		return
	var rack: Rack = racks[-1]
	var source := rack.slots[0] as Pallet
	var behind := rack.global_position - Vector3(0, 0, 0.96)
	check(not member.errand._is_open(Vector3(source.global_position.x, 0, behind.z), source), "Der Spalt hinter dem Regal gilt als frei")
	var jack := _game.crew._jack_of(member)
	jack.position = Vector3(source.global_position.x - 1.5, 0, 2.95)
	jack.rotation.y = PI / 2
	await physics_frames(30)
	var target := Pallet.create()
	jack.grab(target)
	# Im leeren Fach daneben.
	if rack.slots[1] != null:
		(rack.slots[1] as Pallet).free()
		rack.slots[1] = null
	member.position = rack.slot_transform(1).origin * Vector3(1, 0, 1) - Vector3(0, 0, 0.3)
	member.gait.go(PackedVector3Array([member.position]))
	_watch = CrewWatch.new(_game)
	# Ohne Aufgabe bleibt er nicht darin stehen.
	for i in 60 * 10:
		await _look(1)
		if not Planner.area_of(rack).has_point(Vector2(member.position.x, member.position.z)):
			break
	check(member.position.z > rack.global_position.z + 0.5, "Steht ohne Aufgabe noch bei %s" % member.position)
	member.position = rack.slot_transform(1).origin * Vector3(1, 0, 1) - Vector3(0, 0, 0.3)
	member.gait.go(PackedVector3Array([member.position]))
	_watch = CrewWatch.new(_game)
	member.give(Duty.new(&"packen").mount(jack).take(source, 1, source.crates[-1]).put(target, null))
	var out := INF
	for i in 60 * 45:
		await _look(1)
		if out == INF and not Planner.area_of(rack).has_point(Vector2(member.position.x, member.position.z)):
			out = i / 60.0
		if member.duty == null:
			break
	check(out <= 10.0, "Kommt erst nach %.1f s heraus" % out)
	check(target.crates.size() == 1, "Packt nicht weiter, steht bei %s" % member.position)
	check(_watch.total(["sprung"]) == 0, "Springt: %s" % [_watch.events.slice(0, 3)])


## Auch aus einem vollen Regal kommt er heraus, und das Regal darf dabei verschwinden.
func test_picker_leaves_even_a_full_rack_or_a_sold_one() -> void:
	await _start(1)
	_send_player_away()
	_game.money = 100000
	_game.buy_upgrade(&"gang")
	await physics_frames(120)
	var member := await _only_one(Vector3(16, 0, 4.0))
	var racks := get_tree().get_nodes_in_group("racks").filter(func(rack: Rack) -> bool: return rack.global_position.z > 0.0)
	check(not racks.is_empty(), "Kein Regal")
	if racks.is_empty():
		return
	var rack: Rack = racks[-1]
	for index in 3:
		if rack.slots[index] == null:
			var pallet := Pallet.create()
			_game.hall.add_child(pallet)
			pallet.global_transform = rack.slot_transform(index)
			rack.put(pallet, index)
	# Einmal mitten in der Ware, einmal im Spalt dahinter.
	for deep: float in [-0.3, -1.0]:
		member.position = rack.global_position * Vector3(1, 0, 1) + Vector3(0, 0, deep)
		member.gait.stop()
		for i in 60 * 10:
			await _look(1)
			if not member.gait._outlet.is_finite() and i > 30:
				break
		check(not member.gait.is_between_racks(member.position) and get_tree().get_nodes_in_group("racks").all(func(other: Rack) -> bool: return not Planner.area_of(other).has_point(Vector2(member.position.x, member.position.z))), "Steht nach 10 s noch bei %s, von %.1f aus" % [member.position, deep])
	for index in rack.slots.size():
		if rack.slots[index] != null:
			rack.slots[index].free()
			rack.slots[index] = null
	member.position = rack.global_position * Vector3(1, 0, 1) + Vector3(0, 0, -0.3)
	member.gait.stop()
	await _look(20)
	check(member.gait._outlet.is_finite(), "Geht gar nicht heraus")
	rack.free()
	await _look(30)
	check(member.gait._motion.exclude_bodies.is_empty(), "Stößt nicht mehr an")
	check(not member.gait._outlet.is_finite(), "Will aus einem Regal, das es nicht mehr gibt")
	member.rest(Vector3(16, 0, 3.0))
	for i in 60 * 15:
		await _look(1)
		if member.is_resting():
			break
	check(member.position.distance_to(Vector3(16, member.position.y, 3.0)) < 1.0, "Kommt danach nicht an, steht bei %s" % member.position)


## Speichern, Laden und Feierabend, während jemand gerade aus dem Regal geht.
func test_picker_leaves_a_rack_while_saving_and_at_the_end_of_the_day() -> void:
	await _start(1)
	_send_player_away()
	_game.money = 100000
	_game.buy_upgrade(&"gang")
	await physics_frames(120)
	var member := await _only_one(Vector3(16, 0, 4.0))
	var rack: Rack = get_tree().get_nodes_in_group("racks").filter(func(one: Rack) -> bool: return one.global_position.z > 0.0)[-1]
	# Sitzt er noch auf seinem Gerät, nähme ihn das gleich wieder mit.
	for k in 60 * 40:
		if not member.errand.rides() and member.duty == null:
			break
		await _look(1)
	member.position = rack.global_position * Vector3(1, 0, 1) + Vector3(0, 0, -0.3)
	member.gait.stop()
	await _look(20)
	check(member.gait._outlet.is_finite(), "Geht gar nicht heraus")
	var pallets := get_tree().get_nodes_in_group("pallets").size()
	var save := _game.to_save()
	check(_game.may_save, "Speichern gesperrt")
	_game.day.running = true
	_game.day._stamp_out()
	await _look(60 * 6)
	var at := Vector2(member.position.x, member.position.z)
	check(_game.day.phase == Day.Phase.EVENING and not Planner.area_of(rack).has_point(at) and not member.gait.is_between_racks(member.position), "Steht nach Feierabend noch bei %s" % at)
	check(member.gait._motion.exclude_bodies.is_empty(), "Kollision ist noch ausgesetzt")
	check(member.errand.rides() or not member.gait._outlet.is_finite(), "Geht noch immer heraus, steht bei %s" % at)
	_game.free()
	_game = load("res://scenes/main.tscn").instantiate()
	_game._saved = save
	add_child(_game)
	_watch = CrewWatch.new(_game)
	await physics_frames(60)
	check(_game.may_save and get_tree().get_nodes_in_group("pallets").size() == pallets, "Nach dem Laden %d statt %d Paletten" % [get_tree().get_nodes_in_group("pallets").size(), pallets])
	for person in _game.crew.members():
		check(not get_tree().get_nodes_in_group("racks").any(func(one: Rack) -> bool: return Planner.area_of(one).has_point(Vector2(person.position.x, person.position.z))), "%s beginnt im Regal" % person.nickname)


## Das Auffangnetz: Kommt sein Gerät nirgends mehr an, plant er neu und holt die Ware am Ende zu Fuß.
func test_picker_who_never_arrives_walks_in_the_end() -> void:
	await _start(1)
	_send_player_away()
	Picking.replanned.clear()
	var member := _game.crew.members()[0]
	member.position = _game.hall.empty_stacks()[0].origin + Vector3(0, 0, 4)
	_game.orders.resize(1)
	_game.orders[0].lines = {&"zitronen": 2} as Dictionary[StringName, int]
	var most := 0
	for i in 60 * 150:
		await _look(1)
		var picking := member.picking
		if picking == null or not is_instance_valid(picking.pallet) or member.jack.load_pallet != picking.pallet:
			continue
		if member.duty and member.duty.step() and member.duty.step()[0] == Duty.Step.DRIVE:
			member.errand.drive.result = Duty.NO_WAY
		if picking._plans < 2:
			# Die Uhr des Netzes läuft hier schneller.
			picking._idle += 1.0
		most = maxi(most, picking.pallet.crates.size())
		if most == 1:
			break
	check(Picking.replanned.size() == 2, "Netz griff nicht: %s" % [Picking.replanned])
	check(most == 1, "%d auf der Palette, %s" % [most, Picking.replanned])
	check(_watch.total(["sprung"]) == 0, "Gesprungen")


func _hauler() -> CrewMember:
	await _start(0)
	_game.progress.owned[&"fahrer_bt"] = 1
	_game.progress.changed.emit()
	_game.flow.phase = maxi(_game.flow.phase, 3)
	for i in 1200:
		await _look(1)
		if _game.crew.haulers() and _game.crew.haulers()[0].jack:
			break
	return _game.crew.haulers()[0]


## Aus einem Lauf mit Saat 5: Beide Gassen waren zu, weil dort gepackt wurde. Der BT rangierte davor 25 s, gab auf und fing von
## vorn an. Er soll ruhig warten und danach weiterfahren.
func test_hauler_waits_calmly_for_someone_who_packs() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	picker.drop_duty()
	picker.jack.position = Vector3(-3, 0, 7)
	picker.jack.rotation.y = 0.0
	picker.position = Vector3(-3, 0, 9)
	picker.give(Duty.new(&"packen").wait(90.0))
	hauler.jack.position = Vector3(3.5, 0, 7)
	hauler.jack.rotation.y = PI / 2
	hauler.position = Vector3(3.5, 0, 8.5)
	await physics_frames(5)
	hauler.give(Duty.new(&"probe").mount(hauler.jack).drive(Vector3(-12, 0, 7)))
	var duty := hauler.duty
	var drive := hauler.errand.drive
	for i in 60 * 10:
		await _look(1)
		if hauler.errand.rides() and drive._way:
			break
	# Außen herum hat er es schon überall versucht.
	drive._tries = Balance.CREW_DRIVE.tries
	drive._way = PackedVector3Array([Vector3(-12, 0, 7)])
	for i in 60 * 32:
		await _look(1)
		# Er packt die ganze Zeit.
		picker.errand._stall = 0.0
		if duty.is_over() or hauler.errand._restarts:
			break
	check(not duty.is_over() and hauler.errand._restarts == 0, "Er gibt auf: %s bei %s" % [duty.reason, hauler.jack.position])
	check(hauler.jack.position.x > -3.0, "Er ist schon vorbei, der Test prüft nichts")
	picker.jack.position = Vector3(-3, 0, 2)
	picker.position = Vector3(-5, 0, 2)
	for i in 60 * 20:
		await _look(1)
		if duty.is_over():
			break
	check(duty.reason == Duty.DONE, "Danach fährt er nicht weiter: %s bei %s" % [duty.reason, hauler.jack.position])


## Aus einem Lauf mit Saat 7: Er bog mit Ladung in die Gasse ein, in der jemand packte, und kam dort eine Minute nicht herum.
func test_hauler_takes_the_aisle_where_nobody_packs() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	picker.drop_duty()
	picker.jack.position = Vector3(-14.3, 0, -2.0)
	picker.jack.rotation.y = -PI / 2
	picker.position = Vector3(-13.0, 0, -1.0)
	picker.give(Duty.new(&"packen").wait(90.0))
	hauler.jack.position = Vector3(-2, 0, -0.75)
	hauler.jack.rotation.y = PI / 2
	hauler.position = Vector3(-2, 0, 0.8)
	await physics_frames(5)
	hauler.jack.grab(_pallet(hauler.jack.global_transform * Vector3(0, 0, 0.86), 12))
	await _look(60 * 6)
	var duty := Duty.new(&"probe").mount(hauler.jack).drive(Vector3(-33.7, 0, -2))
	hauler.give(duty)
	var nearest := INF
	for i in 60 * 40:
		await _look(1)
		nearest = minf(nearest, hauler.jack.position.distance_to(picker.jack.position))
		if duty.is_over():
			break
	check(duty.reason == Duty.DONE and nearest > 2.0, "„%s“ bei %s, bis auf %.1f m am Packer" % [duty.reason, hauler.jack.position, nearest])


## Aus Läufen mit Saat 3 und 7: Die Form der Ladung war kleiner als die Palette, und zwei Ladungen streiften einander bis zu 9 cm tief.
func test_loads_of_the_crew_are_as_large_as_they_look() -> void:
	await _start(1)
	for truck: Vehicle in [HandJack.new(), Forklift.new(), LongJack.new()]:
		_game.add_child(truck)
		truck.position = FREE
		await physics_frames(2)
		truck.grab(_pallet(truck.to_global(Vector3(0, 0, truck.load_z)), 4))
		await physics_frames(3)
		var size := (truck._load_shape.shape as BoxShape3D).size
		check(size.x >= Pallet.SIZE.x - 0.001 and size.z >= Pallet.SIZE.z - 0.001, "%s: Form der Ladung %s" % [truck.title, size])
		_game.player.enter(truck)
		size = (truck._load_shape.shape as BoxShape3D).size
		check(size.x < Pallet.SIZE.x, "%s: Unter dem Spieler bleibt sie %s" % [truck.title, size])
		_game.player.leave()
		truck.queue_free()
		await physics_frames(3)


## Aus Läufen mit Saat 3 und 17: Die Person streifte das andere Gerät schon, und die Deichsel schwenkte unbemerkt hinterher.
func test_drawbar_does_not_follow_a_grazing_driver() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	await _look(60)
	var drive := member.errand.drive
	var person := jack.stand()
	var post := StaticBody3D.new()
	_game.add_child(post)
	post.collision_layer = Layers.VEHICLE
	# Eine Platte neben der Deichsel: Mit der Person liegt sie schon über Kreuz, mit der Deichsel noch nicht.
	Geo.collider(post, Vector3(0.6, 1.6, 1.0), Vector3(0, 0.8, 0))
	post.position = jack.to_global(person) * Vector3(1, 0, 1) + Vector3(0.36, 0, 0.5)
	await physics_frames(3)
	check(not drive._touches(0.0).is_empty(), "Die Platte berührt niemanden")
	check(not drive._deepens(0.0, jack.position + Vector3(0.12, 0, 0)).is_empty(), "Die Deichsel darf in die Platte")
	post.free()


## Aus einem Lauf mit Saat 3: Beiden fehlten noch wenige Zentimeter aus der Palette, und beide warteten eine Minute auf den anderen.
func test_the_last_centimetres_out_wait_for_nobody() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	var parked := HandJack.new()
	_game.add_child(parked)
	parked.position = FREE + Vector3(0.2, 0, 1.9)
	parked.rotation.y = PI / 2
	await physics_frames(3)
	var drive := member.errand.drive
	drive._moves = [[StaffDrive.Move.SLIDE, FREE + Vector3(0, 0, 0.05)]]
	for i in 60 * 4:
		await _look(1)
		if drive._moves.is_empty():
			break
	check(drive._moves.is_empty(), "Er wartet auf den letzten Zentimetern: %s" % jack.position)


## Aus einem Lauf mit Saat 3: Emre machte dem Stapler zu Fuß Platz und wollte dafür mitten ins Regal. Davor blieb er stehen, genau
## dort, wo der Stapler auf ihn wartete, zwölf Sekunden lang.
func test_who_makes_room_for_a_stower_stays_out_of_the_rack() -> void:
	await _start(1, 4)
	_send_player_away()
	_game.orders.clear()
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	var member := _game.crew.members()[0]
	for i in 60 * 40:
		await _look(1)
		if member.order == null and member.duty == null and not member.errand.rides() and _game.stowers()[0].truck:
			break
	var stower := _game.stowers()[0]
	stower.truck.position = Vector3(18.65, 0, 3.95)
	stower.truck.rotation.y = 0.0
	stower._steps.assign([[Stower.Step.LIFT, 2.0, 0.0]])
	# Daneben stehen sein eigenes Gerät und das von jemandem, der dort packt.
	for place: Vector3 in [Vector3(21.34, 0, 3.2), Vector3(21.81, 0, 5.5)]:
		var parked := HandJack.new()
		_game.add_child(parked)
		parked.position = place
		parked.rotation.y = -PI / 2
	await physics_frames(3)
	_game.crew._around._age = 0
	_game.crew._around.refresh(_game, _game.crew.members())
	var grid := _game.crew._grid
	var through := []
	for i in 60:
		member.position = Vector3(18.4 + i % 12 * 0.4, 0, 1.9 + i / 12 * 0.3)
		member.gait.stop()
		member._lets_pass = 0.0
		await physics_frames(1)
		if _game.crew._right_of_way.standoff._steps_aside(member, stower.truck):
			var at := member.gait.way[-1]
			if range(4, 10).any(func(part: int) -> bool: return not grid.is_free(member.position.lerp(at, part / 10.0))):
				through.append([member.position, at])
	check(through.is_empty(), "Er will durch etwas hindurch: %s" % [through.slice(0, 3)])


## Er stellte sich längs zum ersten Stück der Spur. Machte sie danach einen Knick, ragte er quer hinein, und der BT musste halten.
func test_who_makes_room_stands_along_the_lane_beside_him() -> void:
	var lane := PackedVector3Array([Vector3(-10, 0, 0.8), Vector3(-12.5, 0, 2.0), Vector3(-23.5, 0, 2.0)])
	var yaw := RightOfWay._along_it(-PI / 2, lane, Vector3(-19, 0, 2.5))
	check(absf(sin(yaw - PI / 2)) < 0.01, "Er steht schräg zur Spur: %.2f" % yaw)


## Aus einem Lauf mit Saat 7: Die Prüfform endete 30 cm vor der leeren Gabelspitze, und die fuhr beim Drehen durch ein Gerät.
func test_the_empty_fork_counts_up_to_its_tip() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	var post := StaticBody3D.new()
	_game.add_child(post)
	post.collision_layer = Layers.VEHICLE
	Geo.collider(post, Vector3(0.1, 0.6, 0.1), Vector3(0, 0.3, 0))
	post.position = jack.to_global(Vector3(0, 0, jack.fork_tip - 0.08)) * Vector3(1, 0, 1)
	await physics_frames(3)
	check(post.get_rid() in member.errand.drive._touches(jack.rotation.y), "Die Gabelspitze steckt darin, und er merkt es nicht")
	post.free()


## Aus einem Lauf mit Saat 17: Der BT kam auf dem Wendeplatz nicht herum, weil am Rand jemand auf seinen Platz am Versand wartete.
func test_picker_keeps_off_while_a_hauler_turns() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	picker.drop_duty()
	picker.jack.position = Vector3(-3, 0, 1)
	picker.jack.rotation.y = -PI / 2
	picker.position = Vector3(-1.2, 0, 1)
	hauler.jack.position = Vector3(6.5, 0, 0)
	hauler.jack.rotation.y = PI / 2
	hauler.position = Vector3(5, 0, 1.4)
	hauler.give(Duty.new(&"probe").mount(hauler.jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if hauler.errand.rides():
			break
	await _look(30)
	var duty := Duty.new(&"probe").mount(picker.jack).drive(Vector3(9.6, 0, 2.77))
	picker.give(duty)
	var nearest := INF
	for i in 60 * 8:
		# Er versucht es und kommt noch nicht herum.
		hauler.errand.drive._tugs = 1
		await _look(1)
		nearest = minf(nearest, hauler.jack.position.distance_to(picker.jack.position))
	check(nearest > 4.2 and nearest < 7.0, "Bis auf %.1f m an den drehenden BT" % nearest)
	hauler.errand.drive._tugs = 0
	for i in 60 * 25:
		await _look(1)
		if duty.is_over():
			break
	check(duty.reason == Duty.DONE, "Danach kommt er nicht an: %s bei %s" % [duty.reason, picker.jack.position])


## Aus einem Lauf mit Saat 19, Lage und Winkel von dort: Beim Drehen lief jemand an der Deichsel durch die leere Gabel des Staplers,
## der daneben stand und gleich weiterfahren wollte.
func test_nobody_swings_over_the_fork_of_a_manned_forklift() -> void:
	await _start(1, 4)
	_send_player_away()
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	for i in 60 * 30:
		await _look(1)
		if _game.stowers() and _game.stowers()[0].truck:
			break
	var truck := _game.stowers()[0].truck
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	jack.rotation.y = -1.57
	member.position = FREE + Vector3(1.6, 0, 0.9)
	truck.position = FREE + Vector3(2.73, 0, -0.08)
	truck.rotation.y = 0.96
	truck.set_fork(0.15)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		_game.stowers()[0]._steps.clear()
		_game.stowers()[0]._pause = 1.0
		await _look(1)
		if member.errand.rides():
			break
	var drive := member.errand.drive
	await physics_frames(3)
	var over := []
	for i in 12:
		var yaw := -1.4 + i * 0.1
		var at := jack.position + Basis(Vector3.UP, yaw) * (jack as HandJack).stand()
		var spot := truck.to_local(at)
		if absf(spot.x) < 0.3 and spot.z < -1.0 and spot.z > truck.fork_tip:
			over.append(drive._touches(yaw).is_empty())
	check(not over.is_empty() and not over.has(true), "Über der Gabel gilt die Stelle als frei: %s" % [over])


## Aus einem Lauf mit Saat 5: Der BT kam neben ihr nicht herum, und sie blieb stehen, um ihn vorzulassen. Beide warteten 15 Sekunden.
func test_nobody_holds_beside_a_hauler_who_cannot_turn() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	picker.drop_duty()
	picker.jack.position = Vector3(9.0, 0, -2.32)
	picker.jack.rotation.y = 2.75
	picker.position = Vector3(8.3, 0, -0.7)
	hauler.jack.position = Vector3(6.6, 0, -2.16)
	hauler.jack.rotation.y = -0.64
	hauler.position = Vector3(5.4, 0, -2.2)
	hauler.give(Duty.new(&"probe").mount(hauler.jack).wait(90.0))
	picker.give(Duty.new(&"probe").mount(picker.jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if hauler.errand.rides() and picker.errand.rides():
			break
	var drive := picker.errand.drive
	drive._moves = [[StaffDrive.Move.DRIVE, Vector3(16.7, 0, 2.9)]]
	drive._way = PackedVector3Array([Vector3(8.4, 0, -0.5), Vector3(16.7, 0, 2.9)])
	var lane := [PackedVector3Array([Vector3(6.6, 0, 0.2), Vector3(12.0, 0, 0.2)]), 2.0, hauler.jack, hauler.errand.drive]
	_game.crew._right_of_way._let_drive(picker, [lane])
	check(drive._holds > 0.0, "Sonst lässt sie ihn vor")
	drive._holds = 0.0
	hauler.errand.drive._wedged_at = Engine.get_physics_frames()
	_game.crew._right_of_way._let_drive(picker, [lane])
	check(drive._holds <= 0.0, "Sie bleibt neben ihm stehen")


## Führte der Weg nicht ganz hin, vergaß er beim nächsten Ausweichen, wohin er wollte.
func test_stepping_aside_keeps_the_goal() -> void:
	await _start(1)
	var member := _game.crew.members()[0]
	member.wants = FREE + Vector3(4, 0, 0)
	member.position = FREE
	member.take_way(PackedVector3Array([FREE, FREE + Vector3(1, 0, 0)]))
	member.step_aside(FREE + Vector3(0, 0, 1))
	check(member.wants.distance_to(FREE + Vector3(4, 0, 0)) < 0.01, "Er will jetzt nach %s" % member.wants)


## Aus einem Lauf mit Saat 7, Lage und Winkel von dort: Der BT drehte vor dem Versand hin und her, daneben wollte jemand aus der
## Spur. Jeder rückte nach, wo der andere gerade Platz ließ, und am Ende stand der BT 4 s lang 8 cm tief in den Beinen.
func test_turning_hauler_and_who_comes_out_do_not_creep_into_each_other() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	picker.drop_duty()
	picker.jack.position = Vector3(9.6, 0, 3.536)
	picker.jack.rotation.y = 0.0
	picker.position = Vector3(10.4, 0, 2.6)
	picker.give(Duty.new(&"probe").mount(picker.jack).wait(90.0))
	hauler.jack.position = Vector3(9.562, 0, 0.708)
	hauler.jack.rotation.y = -2.4161
	hauler.position = Vector3(8.6, 0, 0.0)
	hauler.give(Duty.new(&"probe").mount(hauler.jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if picker.errand.rides() and hauler.errand.rides():
			break
	await _look(60)
	var body: CollisionShape3D = (picker.jack as HandJack)._walker
	var deepest := 0.0
	picker.errand.drive._moves = [[StaffDrive.Move.SLIDE, Vector3(9.6, 0, 2.77)]]
	hauler.errand.drive._moves = [[StaffDrive.Move.LIFT, 0.08, -PI]]
	for i in 60 * 12:
		await _look(1)
		var spot := hauler.jack.to_local(body.global_position)
		var off := Vector2(maxf(absf(spot.x) - BtModel.HALF, 0.0), maxf(maxf(spot.z - BtModel.BACK, BtModel.FRONT - spot.z), 0.0)).length()
		deepest = maxf(deepest, 0.18 - off)
	check(deepest < 0.045, "Er steht %.1f cm in den Beinen" % (deepest * 100.0))


## Aus einem Lauf mit Saat 19, Lage und Winkel von dort: Einer rückte an der Deichsel noch nach, während sein Kollege auf ihn
## zurollte. Jeder prüfte nur sich, am Ende standen beide eine Sekunde lang 8 cm ineinander.
func test_two_at_the_drawbar_do_not_step_into_each_other() -> void:
	await _start(2)
	_send_player_away()
	_game.orders.clear()
	var jacks: Array[HandJack] = []
	var drives: Array[StaffDrive] = []
	var places: Array[Vector3] = [FREE + Vector3(-1.96, 0, -0.74), FREE + Vector3(1.61, 0, 0.84)]
	for i in 2:
		var member := _game.crew.members()[i]
		member.drop_duty()
		var jack := HandJack.new()
		_game.add_child(jack)
		jack.position = places[i]
		jack.rotation.y = [-1.46, 1.05][i]
		member.position = jack.to_global(Vector3(0.9, 0, -1.6))
		member.give(Duty.new(&"probe").mount(jack).wait(90.0))
		jacks.append(jack)
		drives.append(member.errand.drive)
	for i in 60 * 10:
		await _look(1)
		if drives.all(func(drive: StaffDrive) -> bool: return drive.vehicle != null) and jacks.all(func(jack: HandJack) -> bool: return jack._led):
			break
	await _look(60)
	var deepest := 0.0
	# Mehrmals leicht verschoben: Es hängt an wenigen Zentimetern, wer zuerst rückt.
	for shift: float in [0.0, 0.1, 0.2, 0.3]:
		for i in 2:
			jacks[i].position = places[i] - Vector3(0.77, 0, 0.64) * shift * i
			jacks[i].rotation.y = [-1.46, 1.05][i]
			jacks[i].steer = 0.0
		jacks[0]._spot = Vector3(0.84, 0, -1.27)
		jacks[1]._spot = jacks[1].stand()
		drives[1]._moves = [[StaffDrive.Move.DRIVE, FREE + Vector3(1.23, 0, 0.4)]]
		drives[1]._way.clear()
		for i in 60 * 4:
			await _look(1)
			var gap := jacks[0].to_global(jacks[0]._spot) - jacks[1].to_global(jacks[1]._spot)
			deepest = maxf(deepest, 0.36 - Vector2(gap.x, gap.z).length())
	check(deepest < 0.05, "Sie stehen %.1f cm ineinander" % (deepest * 100.0))


## Aus Läufen mit Saat 23 und 3, Lagen und Winkel von dort: Eine Person trat über die leere Gabel eines anderen. Danach fuhr er
## rückwärts oder drehte, und sein Rumpf ging 19 cm tief in sie hinein.
func test_nobody_runs_into_who_stands_over_the_fork() -> void:
	await _start(2)
	_send_player_away()
	_game.orders.clear()
	var jacks: Array[HandJack] = []
	for i in 2:
		var member := _game.crew.members()[i]
		member.drop_duty()
		var jack := HandJack.new()
		_game.add_child(jack)
		jack.position = FREE + Vector3(i * 5.0, 0, 0)
		member.position = jack.to_global(Vector3(0.9, 0, -1.6))
		member.give(Duty.new(&"probe").mount(jack).wait(90.0))
		jacks.append(jack)
	for i in 60 * 10:
		await _look(1)
		if _game.crew.members().all(func(member: CrewMember) -> bool: return member.errand.rides()) and jacks.all(func(jack: HandJack) -> bool: return jack._led):
			break
	await _look(60)
	var drive := _game.crew.members()[0].errand.drive
	# Je Fall: Lage und Winkel des einen, des anderen, wo dessen Person steht, dann Schritt und Drehung je Probe.
	for case: Array in [
		[Vector3(-27.01, 0, -9.58), -3.13, Vector3(-28.77, 0, -10.1), -1.57, Vector3(-0.16, 0, -1.8), Vector3(0, 0, -0.02), 0.0],
		[Vector3(6.4, 0, 2.29), 0.08, Vector3(4.77, 0, 2.77), -1.64, Vector3(-0.16, 0, -1.62), Vector3.ZERO, 0.03]]:
		jacks[0].position = FREE
		jacks[0].rotation.y = case[1]
		jacks[1].position = FREE + case[2] - case[0]
		jacks[1].rotation.y = case[3]
		jacks[1]._spot = case[4]
		await physics_frames(3)
		jacks[1]._walker.position = jacks[1]._middle(case[4])
		var person := jacks[1].to_global(case[4])
		var deepest := 0.0
		for i in 25:
			var at: Vector3 = jacks[0].position + case[5]
			var yaw: float = jacks[0].rotation.y + case[6]
			if not drive._deepens(yaw, at).is_empty():
				break
			jacks[0].position = at
			jacks[0].rotation.y = yaw
			var spot := (jacks[0].to_local(person) - Vector3(0, 0, 0.075)).abs()
			deepest = maxf(deepest, minf(0.3 + 0.22 - spot.x, 0.135 + 0.22 - spot.z))
		check(deepest < 0.05, "Der Rumpf steckt %.0f cm in der Person" % (deepest * 100.0))


## Aus Läufen mit Saat 19 und 17, Winkel und Abstand von dort: Zum Halteplatz vor dem Regal fehlten 12 cm, aber die Person vor dem Gerät
## stand schon am Regal. Man setzte zurück und versuchte dasselbe wieder, sechsmal.
func test_a_stop_is_near_enough_when_the_rack_is_in_the_way() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	jack.rotation.y = 2.75
	member.position = jack.to_global(Vector3(0.9, 0, -1.6))
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides() and jack._led:
			break
	await _look(60)
	jack.position = FREE
	jack.rotation.y = 2.75
	jack._spot = jack.stand()
	await physics_frames(2)
	var rack := StaticBody3D.new()
	_game.add_child(rack)
	rack.collision_layer = Layers.WORLD
	Geo.collider(rack, Vector3(6, 2, 0.6), Vector3(0, 1, 0))
	rack.position = Vector3(FREE.x, 0, jack.to_global(jack.stand()).z + 0.22 + 0.3 + 0.03)
	await physics_frames(3)
	var drive := member.errand.drive
	drive._moves = [[StaffDrive.Move.DRIVE, FREE + Vector3(-0.02, 0, 0.12)], [StaffDrive.Move.LIFT, 0.12, -PI / 2.0]]
	drive._way.clear()
	var seconds := 0.0
	for i in 60 * 40:
		await _look(1)
		seconds = i / 60.0
		if drive._moves.is_empty() or drive.result != &"":
			break
	check(drive._moves.is_empty() and seconds < 8.0, "Nach %.0f s noch nicht fertig: %s, %s bei %s" % [seconds, drive.result, drive._moves, jack.position])


## Zwei wollen gleichzeitig auf den Wendeplatz: Der BT ist dran, der andere wartet draußen und kommt danach.
func test_only_one_gets_onto_the_turning_place() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	picker.drop_duty()
	picker.jack.position = Vector3(1.0, 0, 1.5)
	picker.jack.rotation.y = -PI / 2
	picker.position = Vector3(2.8, 0, 1.5)
	hauler.jack.position = Vector3(1.0, 0, -5.5)
	hauler.jack.rotation.y = -PI / 2
	hauler.position = Vector3(1.0, 0, -4.0)
	hauler.give(Duty.new(&"probe").mount(hauler.jack).wait(90.0))
	picker.give(Duty.new(&"probe").mount(picker.jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if hauler.errand.rides() and picker.errand.rides():
			break
	var gate := _game.crew.gate()
	var first := Duty.new(&"probe").mount(hauler.jack).drive(Vector3(8, 0, 0.5)).wait(3.0).drive(Vector3(-2, 0, 0.0))
	var second := Duty.new(&"probe").mount(picker.jack).drive(Vector3(8, 0, 0.5)).wait(1.0)
	hauler.give(first)
	picker.give(second)
	var both := 0
	var was_first := false
	for i in 60 * 90:
		await _look(1)
		was_first = was_first or gate.owner() == hauler.jack
		both += int(TurnGate._is_in(hauler.jack.position) and TurnGate._is_in(picker.jack.position))
		if first.is_over() and second.is_over():
			break
	check(was_first, "Der BT war nie dran")
	check(both == 0, "Beide sind %.1f s lang zugleich dort" % (both / 60.0))
	check(first.reason == Duty.DONE and second.reason == Duty.DONE, "Nicht beide kommen an: %s, %s" % [first.reason, second.reason])


## Wer dran ist und absteigt, geht oder entlassen wird, sperrt niemanden aus, und wer zu lange bleibt, auch nicht.
func test_an_orphaned_turn_locks_nobody_out() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	hauler.jack.position = Vector3(8, 0, 0.5)
	hauler.position = Vector3(8, 0, 2.5)
	hauler.give(Duty.new(&"probe").mount(hauler.jack).drive(Vector3(8, 0, -1.0)).wait(90.0))
	var gate := _game.crew.gate()
	for i in 60 * 12:
		await _look(1)
		if gate.owner() == hauler.jack:
			break
	check(gate.owner() == hauler.jack, "Er ist nie dran")
	hauler.drop_duty()
	hauler.errand.drive._moves.clear()
	hauler.jack.position = Vector3(-10, 0, 0.5)
	gate.watch(0.2)
	check(gate.owner() != hauler.jack, "Wer weg ist, bleibt dran")
	# Ein Gerät, das es nicht mehr gibt.
	var gone := HandJack.new()
	gate._owner = gone
	gone.free()
	gate.watch(0.2)
	check(gate.owner() == null, "Ein verschwundenes Gerät hält den Platz")
	# Zu lange: Es kommt der Nächste, und er selbst eine Weile nicht.
	hauler.jack.position = Vector3(8, 0, 0.5)
	for i in 5:
		gate._users()
	gate._owner = hauler.jack
	gate._since = Balance.CREW_GATE.most + 1.0
	gate.watch(0.2)
	check(gate.owner() != hauler.jack, "Er behält den Platz über die Höchstzeit")
	check(picker != null and not gate.keeps_waiting(null), "Niemand wartet auf nichts")


## Aus einem Lauf mit Saat 17: Neben der eigenen Palette lag das letzte Feld der Karte halb in ihr. Dort wollte sie zuerst hin und
## stand mit der Ware in der Hand 20 Sekunden davor.
func test_the_last_steps_lead_straight_to_the_spot() -> void:
	await _start(1)
	var member := await _only_one(FREE)
	member.take_way(PackedVector3Array([FREE, FREE + Vector3(2, 0, 0), FREE + Vector3(2, 0, 2), FREE + Vector3(2.3, 0, 1.95)]))
	check(member.gait.way[-1].distance_to(FREE + Vector3(2.3, 0, 1.95)) < 0.01, "Endet bei %s" % member.gait.way[-1])
	check(not Array(member.gait.way).any(func(at: Vector3) -> bool: return at.distance_to(FREE + Vector3(2, 0, 2)) < 0.01), "Geht erst zum Feld: %s" % member.gait.way)


## Aus einem Lauf mit Saat 19: Jemand stellte seine angefangene Palette in die Gasse vor dem Regal. Dahinter kam der Stapler nie wieder
## heraus.
func test_nobody_leaves_a_pallet_in_front_of_a_rack() -> void:
	await _start(1)
	for store: Store in _game.get_tree().get_nodes_in_group("stores"):
		if store.kind() != &"regal":
			continue
		var at := store.to_global(Vector3(0, 0, 2.5))
		var member := _game.crew.members()[0]
		member.drop_duty()
		var jack := HandJack.new()
		_game.add_child(jack)
		var picking := Picking.new(_game, member, jack, _game.orders[0])
		member.picking = picking
		picking.jack.position = at * Vector3(1, 0, 1)
		var pallet := _pallet(at * Vector3(1, 0, 1), 6)
		picking.jack.load_pallet = pallet
		picking.pallet = pallet
		_game.crew._close(member)
		var steps: Array = member.duty.steps if member.duty else []
		check(not steps.is_empty(), "Er stellt sie nicht weg")
		for step: Array in steps:
			for what in step:
				if what is Transform3D:
					check(not Crew.is_before_a_rack(_game, what.origin), "Er stellt sie bei %s vor das Regal" % what.origin)
		return
	check(false, "Kein Regal")


## Aus einem Lauf mit Saat 102, Lage und Winkel von dort: Um Leuten auszuweichen, war der BT bis dicht vor die Palette am Lagerplatz
## zurückgefahren. Dort kam er mit der langen Gabel nicht herum und stand 14 Sekunden, bis er aufgab.
func test_hauler_turns_nearer_when_there_is_no_room_behind() -> void:
	var member := await _hauler()
	_send_player_away()
	for x: float in [6.4, 8.0, 9.6]:
		_pallet(Vector3(x, 0, -7.5), 12)
	member.drop_duty()
	member.jack.position = Vector3(8.0, 0, -4.54)
	member.jack.rotation.y = 2.76
	member.position = Vector3(9.2, 0, -4.0)
	member.give(Duty.new(&"probe").mount(member.jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	member.errand.drive._moves = [[StaffDrive.Move.LIFT, 0.0, 0.0], [StaffDrive.Move.SLIDE, Vector3(8.0, 0, -0.5)]]
	member.errand.drive.result = &""
	var seconds := 0.0
	for i in 60 * 40:
		await _look(1)
		seconds = i / 60.0
		if member.jack.position.distance_to(Vector3(8.0, 0, -0.5)) < 0.05:
			break
	check(seconds < 25.0, "Nach %.0f s steht er bei %s, gedreht %.1f" % [seconds, member.jack.position, member.jack.rotation.y])


## Aus einem Lauf mit Saat 3: Der BT hatte abgesetzt, ließ auf den letzten 30 cm jemanden vorbei und wollte danach zurück in die
## Lücke. Dort kam er nicht mehr herum und drehte 20 Sekunden lang hin und her.
func test_who_only_wanted_out_does_not_come_back() -> void:
	var member := await _hauler()
	var drive := member.errand.drive
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	var here := member.jack.position
	drive._moves = [[StaffDrive.Move.SLIDE, here + Vector3(0, 0, 0.3)]]
	drive.pull_over(here + Vector3(2, 0, 0), 1.0)
	check(drive._moves.all(func(move: Array) -> bool: return move.size() > 2 and move[-1] == &"vorfahrt"), "Er will zurück: %s" % [drive._moves])
	drive._moves = [[StaffDrive.Move.SLIDE, here + Vector3(0, 0, 1.6)]]
	drive.pull_over(here + Vector3(2, 0, 0), 1.0)
	check(drive._moves.any(func(move: Array) -> bool: return move[0] == StaffDrive.Move.SLIDE), "Er lässt die Gabel unter der Palette")


## Voller Versandplatz, und jemand steht in der freien Spur: Der BT-Fahrer fährt um ihn herum, statt ewig vor ihm zu rangieren.
func test_hauler_drives_around_someone_in_his_lane() -> void:
	var member := await _hauler()
	for at: Vector3 in [Vector3(4.8, 0, 5), Vector3(6.4, 0, 3), Vector3(8, 0, 3), Vector3(9.6, 0, 3)]:
		_pallet(at, 12)
	var jack := member.jack
	jack.position = Vector3(4.4, 0, 7.7)
	jack.rotation.y = PI / 2
	_game.player.global_position = Vector3(0, 0, 7)
	await physics_frames(5)
	jack.grab(_pallet(Vector3(7.7, 0, 7.7), 12))
	member.position = jack.position + Vector3(0, 0, 1.5)
	_watch = CrewWatch.new(_game)
	member.give(Duty.new(&"probe").mount(jack).set_down(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-38.45, 0, 3.05))))
	var duty := member.duty
	for i in 60 * 45:
		if duty.is_over():
			break
		await _look(1)
	check(duty.is_over() and duty.reason == Duty.DONE, "Hängt bei %s: %s" % [jack.position, duty.reason])
	check(_watch.total(["sprung", "spieler"]) == 0, "%s" % [_watch.events.slice(0, 5)])


## Einer arbeitet auf dem Wendeplatz, der andere kommt beladen dazu und muss auf dieselbe Spur. Er wartet davor, statt sich ihm
## gegenüberzustellen, bis keiner mehr vor und zurück kommt.
func test_hauler_waits_until_the_turning_place_is_free() -> void:
	var both := await _two_haulers()
	var busy := both[0]
	var laden := both[1]
	busy.jack.position = Vector3(8, 0, 0)
	busy.jack.rotation.y = 0.0
	busy.position = Vector3(8.8, 0, -0.6)
	laden.jack.position = Vector3(-14, 0, 2)
	laden.jack.rotation.y = -PI / 2
	laden.position = Vector3(-14, 0, 3.5)
	await physics_frames(5)
	laden.jack.grab(_pallet(laden.jack.global_transform * Vector3(0, 0, 2.08), 12))
	busy.give(Duty.new(&"probe").mount(busy.jack).wait(20.0).drive(Vector3(-12, 0, 0.5)))
	var bring := Duty.new(&"probe").mount(laden.jack).drive(Vector3(8, 0, -2.9), Vector3(8, 0, -1.9))
	laden.give(bring)
	var close := INF
	for i in 60 * 80:
		await _look(1)
		if busy.duty and busy.duty.at <= 1:
			close = minf(close, laden.jack.position.distance_to(busy.jack.position))
		if bring.is_over():
			break
	check(close > 5.0, "Fährt bis auf %.1f m heran, während der andere dort arbeitet" % close)
	check(bring.reason == Duty.DONE, "Kommt nicht an: %s bei %s" % [bring.reason, laden.jack.position])


func _two_haulers() -> Array[CrewMember]:
	await _start(0)
	_send_player_away()
	_game.progress.owned[&"fahrer_bt"] = 2
	_game.progress.changed.emit()
	for i in 1200:
		await _look(1)
		if _game.crew.haulers().size() == 2 and _game.crew.haulers().all(func(one: CrewMember) -> bool: return one.jack != null and one.hauling != null):
			break
	for one in _game.crew.haulers():
		one.drop_duty()
		one.hauling._pause = INF
	return _game.crew.haulers()


## Zwei BT am Wendeplatz: Der eine steht mit leerer Gabel da, der andere will mit Ware vorbei. Früher sah er die Gabel nicht,
## stellte sich darüber, und keiner kam mehr weiter.
func test_two_haulers_keep_off_each_others_forks() -> void:
	var both := await _two_haulers()
	var empty := both[0]
	var laden := both[1]
	empty.jack.position = Vector3(9.6, 0, -1)
	empty.jack.rotation.y = 0.0
	empty.position = Vector3(10.4, 0, -1.6)
	laden.jack.position = Vector3(3, 0, 1.2)
	laden.jack.rotation.y = -PI / 2
	laden.position = Vector3(3, 0, 2.7)
	await physics_frames(5)
	laden.jack.grab(_pallet(laden.jack.global_transform * Vector3(0, 0, 3.3), 12))
	var bring := Duty.new(&"probe").mount(laden.jack).drive(Vector3(15.5, 0, 1.2))
	laden.give(bring)
	var over := 0
	for i in 60 * 60:
		await _look(1)
		var hull := laden.jack.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, (BtModel.FRONT + BtModel.BACK) / 2.0))
		over += laden.errand.drive._forks_at(hull, Vector3(BtModel.HALF * 2.0, 1.0, BtModel.BACK - BtModel.FRONT)).size()
		if bring.is_over():
			break
	check(over == 0, "Steht %d Bilder lang auf der Gabel des anderen" % over)
	check(bring.reason == Duty.DONE, "Kommt nicht vorbei: %s bei %s" % [bring.reason, laden.jack.position])


## Auf dem Hauptweg kommen sich BT und Hand-Ameise entgegen: Beide halten sich rechts und kommen ohne Rangieren vorbei.
func test_hauler_and_picker_pass_each_other_head_on() -> void:
	await _head_on(Vector3.ZERO)


## Wenige Zentimeter anders gestellt darf es nicht wieder stocken.
func test_hauler_and_picker_pass_each_other_head_on_shifted_1() -> void:
	await _head_on(Vector3(0.1, 0, 0.1))


func test_hauler_and_picker_pass_each_other_head_on_shifted_2() -> void:
	await _head_on(Vector3(-0.03, 0, 0.03))


func test_hauler_and_picker_pass_each_other_head_on_shifted_3() -> void:
	await _head_on(Vector3(0.3, 0, -0.2))


func test_hauler_and_picker_pass_each_other_head_on_shifted_4() -> void:
	await _head_on(Vector3(-0.4, 0, 0.25))


func _head_on(shift: Vector3) -> void:
	await _start(2, 4)
	_send_player_away()
	_game.progress.owned[&"fahrer_bt"] = 1
	_game.progress.changed.emit()
	for i in 1200:
		await _look(1)
		if _game.crew.haulers() and _game.crew.haulers()[0].jack and _game.crew.members()[0].jack and _game.crew.members()[1].jack:
			break
	var hauler := _game.crew.haulers()[0]
	var picker := _game.crew.members()[0]
	# Dazwischen packt noch jemand am Rand und macht die Gasse schmal.
	var other := _game.crew.members()[1]
	other.drop_duty()
	other.picking._pause = INF
	other.jack.position = Vector3(-15, 0, -2.2)
	other.jack.rotation.y = -1.86
	other.position = Vector3(-13.2, 0, -2)
	picker.jack.position = Vector3(-21, 0, -4) + shift
	picker.jack.rotation.y = -1.8
	picker.position = Vector3(-19.2, 0, -3.6)
	hauler.jack.position = Vector3(-2, 0, -0.4)
	hauler.jack.rotation.y = PI / 2
	hauler.position = Vector3(-1, 0, -1.9)
	await physics_frames(5)
	hauler.jack.grab(_pallet(Vector3(1.3, 0, -0.4), 12))
	var there := Duty.new(&"probe").mount(hauler.jack).drive(Vector3(-33, 0, -3))
	var back := Duty.new(&"probe").mount(picker.jack).drive(Vector3(2, 0, -1))
	hauler.drop_duty()
	picker.drop_duty()
	hauler.give(there)
	picker.give(back)
	await _look(5)
	check(hauler.errand.drive.goes_before(picker.errand.drive) and not picker.errand.drive.goes_before(hauler.errand.drive), "Nicht genau einer hat Vorfahrt")
	var seconds := 0
	var track := ""
	for i in 60 * 60:
		await _look(1)
		if there.is_over() and back.is_over():
			break
		seconds = i / 60
		if i % 180 == 0:
			track += " | %d s %s / %s %.1f" % [seconds, hauler.jack.position.snappedf(0.1), picker.jack.position.snappedf(0.1), picker.jack.rotation.y]
	check(there.reason == Duty.DONE and back.reason == Duty.DONE and seconds < 30, "Nach %d s: BT %s bei %s, Packer %s bei %s%s" % [seconds, there.reason, hauler.jack.position, back.reason, picker.jack.position, track])


## Er macht einem BT Platz und richtet sich in der Lücke aus. Ist der vorbei, fährt er sofort weiter.
func test_picker_drives_on_as_soon_as_the_hauler_is_past() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	hauler.drop_duty()
	hauler.hauling._pause = INF
	hauler.jack.position = Vector3(-30, 0, 9)
	hauler.position = Vector3(-30, 0, 10.5)
	picker.jack.position = FREE
	picker.jack.rotation.y = PI / 2
	picker.position = FREE + Vector3(-1.8, 0, 0)
	picker.give(Duty.new(&"probe").mount(picker.jack).drive(FREE + Vector3(-12, 0, 0)))
	for i in 60 * 10:
		await _look(1)
		if picker.errand.drive.is_driving() and picker.errand.rides():
			break
	var drive := picker.errand.drive
	drive.pull_over(picker.jack.position + Vector3(0, 0, 1.7), 0.0)
	check(drive.cleared().is_finite(), "Er macht nicht Platz")
	await _look(60)
	check(not drive.cleared().is_finite() and drive.heads(Vector3.LEFT), "Er räumt noch immer eine Spur, in der niemand fährt")


## Aus einem Lauf mit Saat 13: Der Packer hielt neben der Spur, um dem BT Vorfahrt zu lassen, seine Palette ragte aber hinein.
## Der BT hielt deshalb auch, und beide warteten aufeinander, bis einer aufgab.
func test_picker_does_not_wait_for_a_hauler_who_waits_for_him() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	hauler.drop_duty()
	hauler.hauling._pause = INF
	hauler.jack.position = FREE + Vector3(3.5, 0, 0)
	hauler.jack.rotation.y = PI / 2
	hauler.position = FREE + Vector3(4.5, 0, -1.8)
	picker.jack.position = FREE + Vector3(0, 0, -1.5)
	picker.jack.rotation.y = 0.0
	picker.position = FREE + Vector3(1.0, 0, -2.5)
	await physics_frames(5)
	picker.jack.grab(_pallet(picker.jack.global_transform * Vector3(0, 0, picker.jack.load_z), 6))
	hauler.give(Duty.new(&"probe").mount(hauler.jack).wait(60.0))
	picker.give(Duty.new(&"probe").mount(picker.jack).wait(60.0))
	for i in 60 * 10:
		await _look(1)
		if hauler.errand.rides() and picker.errand.rides():
			break
	var slides := hauler.errand.drive
	slides._begin()
	slides._moves = [[StaffDrive.Move.SLIDE, FREE + Vector3(-3, 0, 0)]] as Array[Array]
	var crosses := picker.errand.drive
	crosses.drive(FREE + Vector3(0, 0, 4))
	var passes := INF
	for i in 60 * 40:
		await _look(1)
		if is_inf(passes) and slides.result != &"":
			passes = i / 60.0
		if crosses.result != &"" and slides.result != &"":
			break
	check(slides.result == Duty.DONE and passes < 9.0, "Der BT endet nach %.0f s mit %s" % [passes, slides.result])
	check(crosses.result == Duty.DONE, "Der Packer endet mit %s" % crosses.result)


## Aus einem Lauf mit Saat 17: Der Packer schob sich an den Halteplatz, der Stapler wollte genau dort hinein. Beide warteten
## aufeinander, bis der Packer nach 10 s aufgab, und das mehrmals nacheinander.
func test_picker_and_stower_do_not_wait_for_each_other() -> void:
	await _start(1, 4)
	_send_player_away()
	_game.orders.clear()
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	var member := _game.crew.members()[0]
	for i in 60 * 40:
		await _look(1)
		if member.order == null and member.duty == null and not member.errand.rides() and _game.stowers()[0].truck:
			break
	var stower := _game.stowers()[0]
	var jack := _game.crew._jack_of(member)
	jack.position = FREE
	jack.rotation.y = PI / 2
	member.position = FREE + Vector3(-1.0, 0, 1.0)
	await physics_frames(5)
	jack.grab(_pallet(jack.global_transform * Vector3(0, 0, jack.load_z), 6))
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	var drive := member.errand.drive
	stower.truck.position = FREE + Vector3(1.6, 0, -1.1)
	stower.truck.rotation.y = PI
	stower._steps.assign([[Stower.Step.SLIDE, FREE + Vector3(1.6, 0, 3)], [Stower.Step.LIFT, 0.15, PI]])
	stower._blocked = 0.0
	drive._begin()
	drive._moves = [[StaffDrive.Move.SLIDE, FREE + Vector3(4, 0, 0)]] as Array[Array]
	var passes := INF
	for i in 60 * 45:
		await _look(1)
		if stower.truck.position.z > FREE.z + 2.5 and is_inf(passes):
			passes = i / 60.0
		if drive.result != &"":
			break
	check(passes < 9.0, "Der Stapler ist erst nach %.0f s durch" % passes)
	check(drive.result == Duty.DONE, "Der Packer endet mit %s bei %s" % [drive.result, jack.position])


## Aus einem Lauf mit Saat 17: Der Stapler hob nicht, weil jemand zu nah stand. Der wartete vor der Ware darauf, dass der
## Stapler wegfährt. Nach 8 s brach er die ganze Arbeit ab.
func test_walker_and_stower_do_not_wait_for_each_other() -> void:
	await _start(1, 4)
	_send_player_away()
	_game.orders.clear()
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	var member := _game.crew.members()[0]
	for i in 60 * 40:
		await _look(1)
		if member.order == null and member.duty == null and not member.errand.rides() and _game.stowers()[0].truck:
			break
	var goods := _pallet(FREE, 6)
	for side: Vector3 in [Vector3(1.3, 0, 0), Vector3(-1.3, 0, 0), Vector3(0, 0, -1.3)]:
		_pallet(FREE + side, 30)
	var stower := _game.stowers()[0]
	# Das Heck versperrt die Ware, die Gabel zeigt ins Freie.
	stower.truck.position = FREE + Vector3(0, 0, 1.9)
	# Er muss erst drehen, dafür braucht er rundum Abstand.
	stower.truck.rotation.y = PI - 0.6
	var away := FREE + Vector3(0, 0, 8)
	stower._steps.assign([[Stower.Step.LIFT, 2.0, PI], [Stower.Step.LIFT, 0.15, PI], [Stower.Step.SLIDE, away]])
	member.position = FREE + Vector3(1.6, 0, 2.8)
	member.gait.stop()
	await _look(2)
	_game.crew._around._age = 0
	_game.crew._around.refresh(_game, _game.crew.members())
	var takes := Duty.new(&"probe").take(goods, 1, goods.crates[0])
	member.give(takes)
	var lifts := INF
	for i in 60 * 40:
		await _look(1)
		if stower.truck.fork_height > 0.5 and is_inf(lifts):
			lifts = i / 60.0
		if takes.is_over():
			break
	check(lifts < 7.0, "Der Stapler hebt erst nach %.0f s" % lifts)
	check(takes.reason == Duty.DONE, "Nimmt nichts: %s" % takes.reason)


## Aus einem Lauf mit Saat 13: Der Packer musste unterwegs ausweichen und kam anders herum an den Halteplatz als geplant. Dort
## drehte er 18 s lang hin und her, stieß jedes Mal ans Regal und gab auf.
func test_picker_turns_beside_the_rack_when_he_arrives_the_wrong_way_round() -> void:
	await _start(1)
	_send_player_away()
	_game.orders.clear()
	var member := _game.crew.members()[0]
	for i in 60 * 40:
		await _look(1)
		if member.order == null and member.duty == null and not member.errand.rides():
			break
	var jack := _game.crew._jack_of(member)
	jack.position = Vector3(20.36, 0, -4.5)
	jack.rotation.y = 2.41
	member.position = Vector3(21.5, 0, -6.0)
	await physics_frames(5)
	jack.grab(_pallet(jack.global_transform * Vector3(0, 0, jack.load_z), 6))
	member.give(Duty.new(&"probe").mount(jack).wait(60.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	jack.position = Vector3(20.36, 0, -2.98)
	jack.rotation.y = 2.41
	var drive := member.errand.drive
	drive._begin()
	drive._moves = [[StaffDrive.Move.LIFT, 0.12, -PI / 2]] as Array[Array]
	var seconds := 0.0
	for i in 60 * 40:
		await _look(1)
		seconds = i / 60.0
		if drive.result != &"":
			break
	check(drive.result == Duty.DONE, "Er endet nach %.0f s mit %s" % [seconds, drive.result])
	check(jack.position.distance_to(Vector3(20.36, 0, -2.98)) < 0.1 and absf(angle_difference(jack.rotation.y, -PI / 2)) < 0.05, "Er steht bei %s, %.1f" % [jack.position, jack.rotation.y])


## Aus einem Lauf mit Saat 3: Am Ende der Regalgasse kam er schräg an, weil im Gang ein Stapler stand. Er drehte 20 s hin und
## her, gab auf, kam wieder und gab wieder auf. Der Auftrag lag so lange, wie der Stapler dort arbeitete.
func test_picker_finds_room_to_turn_when_a_truck_fills_the_aisle() -> void:
	await _start(1)
	_send_player_away()
	_game.orders.clear()
	var member := _game.crew.members()[0]
	for i in 60 * 40:
		await _look(1)
		if member.order == null and member.duty == null and not member.errand.rides():
			break
	var jack := _game.crew._jack_of(member)
	jack.position = Vector3(21.26, 0, 5.5)
	jack.rotation.y = 0.57
	member.position = Vector3(20.0, 0, 5.5)
	await physics_frames(5)
	jack.grab(_pallet(jack.global_transform * Vector3(0, 0, jack.load_z), 6))
	member.give(Duty.new(&"probe").mount(jack).wait(60.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	var truck := Forklift.new()
	_game.add_child(truck)
	truck.position = Vector3(18.6, 0, 3.2)
	jack.position = Vector3(21.26, 0, 2.98)
	jack.rotation.y = 0.57
	await physics_frames(5)
	var drive := member.errand.drive
	drive._begin()
	drive._moves = [[StaffDrive.Move.LIFT, 0.12, -PI / 2]] as Array[Array]
	var seconds := 0.0
	for i in 60 * 40:
		await _look(1)
		seconds = i / 60.0
		if drive.result != &"":
			break
	check(drive.result == Duty.DONE, "Er endet nach %.0f s mit %s bei %s, %.1f" % [seconds, drive.result, jack.position, jack.rotation.y])
	check(jack.position.distance_to(Vector3(21.26, 0, 2.98)) < 1.5, "Er steht bei %s" % jack.position)


## Aus einem Lauf mit Saat 13: Zwei standen in der Nähe voneinander und ließen einen BT vorbei. Nach 6 s galt das als Stau, der
## eine musste seine Arbeit abbrechen und weit wegfahren. Zur ersten Kiste kam er so 45 s später.
func test_who_waits_a_moment_for_a_hauler_keeps_his_work() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var duties: Array[Duty] = []
	for i in 2:
		var member := both[i]
		member.drop_duty()
		member.picking._pause = INF
		member.jack.position = FREE + Vector3(4.0 * i, 0, 0)
		member.jack.rotation.y = 0.0
		member.position = member.jack.position + Vector3(1.0, 0, -1.0)
		await _look(2)
		duties.append(Duty.new(&"probe").mount(member.jack).drive(member.jack.position + Vector3(0, 0, -6)))
		member.give(duties[i])
	for i in 60 * 15:
		await _look(1)
		if both.all(func(member: CrewMember) -> bool: return member.errand.rides()):
			break
	for i in 60 * 14:
		for member in both:
			member.errand.drive.hold(0.1)
		await _look(1)
	for i in 2:
		check(both[i].duty == duties[i], "%s bricht nach dem Warten ab: %s" % [both[i].nickname, duties[i].reason])


## Ein beladener BT fährt nach Westen durch die Obstgasse bei z = 2,5 und hat dabei Gegenverkehr. So lange (s) steht er, wie nah es
## wurde, und wie weit neben seiner Spur der andere war, als er bis auf 4 m heran war.
func _drives_against(other: Node3D, begins: Callable) -> Array[float]:
	var hauler := _game.crew.haulers()[0]
	hauler.drop_duty()
	hauler.hauling._pause = INF
	hauler.jack.position = Vector3(-1, 0, 2.5)
	hauler.jack.rotation.y = PI / 2
	hauler.position = Vector3(0, 0, 1)
	await physics_frames(5)
	hauler.jack.grab(_pallet(hauler.jack.global_transform * Vector3(0, 0, BtModel.LOADS[-1]), 12))
	var there := Duty.new(&"probe").mount(hauler.jack).drive(Vector3(-25, 0, 2.5))
	var stood := other.global_position
	begins.call()
	for i in 60 * 10:
		await _look(1)
		if other is HandJack and _game.crew.members()[0].errand.drive._way:
			_game.crew.members()[0].errand.drive._way = PackedVector3Array([Vector3(-3, 0, 2.5)])
		if other.global_position.distance_to(stood) > 0.4:
			break
	hauler.give(there)
	for i in 60 * 10:
		await _look(1)
		if hauler.jack.speed > 0.1:
			break
	# Beide wollen geradeaus durch dieselbe Spur.
	hauler.errand.drive._way = PackedVector3Array([Vector3(-25, 0, 2.5)])
	var stands := 0
	var close := INF
	var beside := INF
	for i in 60 * 40:
		await _look(1)
		if there.is_over():
			break
		# Am Ziel bremst er ohnehin.
		stands += int(absf(hauler.jack.speed) < 0.2 and hauler.jack.position.x > -23.0)
		close = minf(close, hauler.jack.position.distance_to(other.global_position))
		if is_inf(beside) and hauler.jack.position.distance_to(other.global_position) < 4.0:
			beside = absf(other.global_position.z - 2.5)
	check(there.reason == Duty.DONE, "Der BT kommt nicht an: %s bei %s" % [there.reason, hauler.jack.position])
	return [stands / 60.0, close, beside] as Array[float]


func _with_hauler() -> CrewMember:
	await _start(1, 4)
	_send_player_away()
	_game.progress.owned[&"fahrer_bt"] = 1
	_game.progress.changed.emit()
	for i in 1200:
		await _look(1)
		if _game.crew.haulers() and _game.crew.haulers()[0].jack and _game.crew.haulers()[0].hauling and _game.crew.members()[0].jack:
			break
	var picker := _game.crew.members()[0]
	picker.drop_duty()
	picker.picking._pause = INF
	return picker


## Vorfahrt: Wer zu Fuß entgegenkommt, macht Platz, bevor der BT halten muss.
func test_walker_makes_way_for_a_hauler() -> void:
	var walker := await _with_hauler()
	if walker.errand.rides():
		walker.give(Duty.new(&"probe").dismount())
		await _look(120)
	walker.jack.position = Vector3(-30, 0, 6)
	walker.position = Vector3(-12, 0, 2.5)
	var back := Duty.new(&"probe").go(Vector3(-3, 0, 2.5))
	var met := await _drives_against(walker, func() -> void: walker.give(back))
	check(met[0] < 0.5, "Der BT steht %.1f s" % met[0])
	check(met[2] > 0.9, "Steht noch %.1f m neben der Spur, als der BT kommt" % met[2])
	check(met[1] > 0.7, "Nur %.2f m Abstand" % met[1])
	for i in 60 * 20:
		await _look(1)
		if back.is_over():
			break
	check(back.reason == Duty.DONE, "Zu Fuß kommt er nicht an: %s bei %s" % [back.reason, walker.position])


## Auch wer eine Palette zieht, fährt für den BT beiseite.
func test_loaded_hand_jack_makes_way_for_a_hauler() -> void:
	var picker := await _with_hauler()
	picker.jack.position = Vector3(-14, 0, 2.5)
	picker.jack.rotation.y = -PI / 2
	picker.position = Vector3(-12.2, 0, 2.5)
	await physics_frames(5)
	if picker.jack.load_pallet == null:
		picker.jack.grab(_pallet(picker.jack.global_transform * Vector3(0, 0, picker.jack.load_z), 12))
	var back := Duty.new(&"probe").mount(picker.jack).drive(Vector3(-3, 0, 2.5))
	var met := await _drives_against(picker.jack, func() -> void: picker.give(back))
	check(met[0] < 0.5, "Der BT steht %.1f s" % met[0])
	for i in 60 * 30:
		await _look(1)
		if back.is_over():
			break
	check(back.reason == Duty.DONE, "Die Hand-Ameise kommt nicht an: %s bei %s" % [back.reason, picker.jack.position])


func test_stower_makes_way_for_a_hauler() -> void:
	var picker := await _with_hauler()
	picker.jack.position = Vector3(-30, 0, 6)
	picker.position = Vector3(-30, 0, 8)
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	for i in 600:
		await _look(1)
		if _game.stowers()[0].truck:
			break
	var stower := _game.stowers()[0]
	stower.truck.position = Vector3(-14, 0, 2.5)
	stower.truck.rotation.y = -PI / 2
	var met := await _drives_against(stower.truck, func() -> void:
		stower._way = PackedVector3Array([Vector3(-3, 0, 2.5)])
		stower._steps.assign([[Stower.Step.DRIVE, Vector3(-3, 0, 2.5)]]))
	check(met[0] < 0.5, "Der BT steht %.1f s" % met[0])


## Aus einem Lauf mit Saat 7: Der BT kommt rückwärts aus „Bereitgestellt“, gegenüber hat gerade jemand am Versand abgesetzt und
## will heraus. Keiner kam weiter. Der Packer gab auf, holte die fertige Palette wieder und stand damit über zwei Minuten.
func test_hauler_and_picker_leave_their_places_face_to_face() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	hauler.drop_duty()
	hauler.hauling._pause = INF
	hauler.jack.position = Vector3(8, 0, 0.7)
	hauler.jack.rotation.y = PI
	hauler.position = Vector3(8.8, 0, 1.4)
	picker.jack.position = Vector3(8, 0, 2.8)
	picker.jack.rotation.y = 0.0
	picker.position = Vector3(9, 0, 1.6)
	await physics_frames(5)
	picker.jack.grab(_pallet(picker.jack.global_transform * Vector3(0, 0, picker.jack.load_z), 6))
	var pallet := picker.jack.load_pallet
	hauler.jack.position = Vector3(8, 0, -2.9)
	hauler.give(Duty.new(&"probe").mount(hauler.jack).wait(60.0))
	var sets := Duty.new(&"probe").mount(picker.jack).set_down(Transform3D(Basis.IDENTITY, Vector3(8, 0, 5))).drive(Vector3(13, 0, 9))
	picker.give(sets)
	var drive := hauler.errand.drive
	for i in 60 * 20:
		await _look(1)
		if picker.jack.load_pallet == null and hauler.errand.rides() and picker.jack.position.z < 3.8:
			break
	drive._begin()
	drive._moves = [[StaffDrive.Move.SLIDE, Vector3(8, 0, 0.7)]] as Array[Array]
	drive._slid_from = Vector3(8, 0, -2.9)
	hauler.jack.position = Vector3(8, 0, 0.3)
	var seconds := 0.0
	for i in 60 * 40:
		await _look(1)
		seconds = i / 60.0
		if sets.is_over() and drive.result != &"":
			break
	check(sets.reason == Duty.DONE, "Abgesetzt, gilt aber als %s" % sets.reason)
	check(is_instance_valid(pallet) and pallet.global_position.distance_to(Vector3(8, 0, 5)) < 0.3, "Die Palette steht nicht mehr am Versand")
	check(drive.result == Duty.DONE, "Der BT endet mit %s bei %s" % [drive.result, hauler.jack.position])
	check(seconds < 25.0, "Es dauert %.0f s" % seconds)


## Er stand schon genau richtig vor dem Versand, hielt das Feld unter sich aber für besetzt. Darum fuhr er auf die Wandseite,
## drehte dort 38 s vergeblich und gab auf.
func test_picker_sets_down_from_where_he_already_stands() -> void:
	await _start(1)
	_send_player_away()
	_game.orders.clear()
	var member := _game.crew.members()[0]
	member.drop_duty()
	var jack := _game.crew._jack_of(member)
	var place := Transform3D(Basis.IDENTITY, Vector3(8, 0, 5))
	jack.position = Vector3(8, 0, 2.77)
	jack.rotation.y = 0.0
	member.position = Vector3(9, 0, 1.6)
	await physics_frames(5)
	jack.grab(_pallet(jack.global_transform * Vector3(0, 0, jack.load_z), 6))
	member.give(Duty.new(&"probe").mount(jack).wait(60.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	var drive := member.errand.drive
	drive.grid._grid.set_point_solid(drive.grid._cell(jack.position), true)
	check(drive._ends(place, jack.load_z)[0].at.z < 5.0, "Er will von der Wandseite absetzen")


## Aus zwei Läufen mit Saat 3 und 7: Der Packer kam von Süden an den Versand und drehte dort eine Minute gegen die Torwand.
func test_picker_does_not_turn_between_the_shipping_place_and_the_wall() -> void:
	await _start(1)
	_send_player_away()
	var member := _game.crew.members()[0]
	member.picking = null
	_game.orders.clear()
	for i in 60 * 10:
		await _look(1)
		if member.order == null and member.duty == null:
			break
	member.drop_duty()
	var jack := _game.crew._jack_of(member)
	jack.position = Vector3(14, 0, 7.2)
	jack.rotation.y = PI / 2
	member.position = Vector3(15.6, 0, 7.2)
	await physics_frames(5)
	jack.grab(_pallet(jack.global_transform * Vector3(0, 0, jack.load_z), 6))
	var pallet := jack.load_pallet
	var sets := Duty.new(&"probe").mount(jack).set_down(Transform3D(Basis.IDENTITY, Vector3(8, 0, 5)))
	member.give(sets)
	var seconds := 0.0
	for i in 60 * 50:
		await _look(1)
		seconds = i / 60.0
		if sets.is_over():
			break
	check(sets.reason == Duty.DONE and pallet.global_position.distance_to(Vector3(8, 0, 5)) < 0.3, "Nach %.0f s: %s, die Palette steht bei %s" % [seconds, sets.reason, pallet.global_position])
	check(seconds < 40.0, "Absetzen dauert %.0f s" % seconds)


## Aus einem Lauf mit Saat 3: Der eine wartete vor dem Wendeplatz und stand dabei genau in dem Stellplatz, in den der andere von
## dort einfahren wollte. So standen beide eine Minute.
func test_queueing_for_the_turning_place_does_not_block_who_is_in_it() -> void:
	var both := await _two_haulers()
	var inside := both[0]
	var queues := both[1]
	inside.jack.position = Vector3(8, 0, -2.2)
	inside.jack.rotation.y = PI
	inside.position = Vector3(9.2, 0, -1.2)
	queues.jack.position = Vector3(8.72, 0, -4.9)
	queues.jack.rotation.y = PI
	queues.position = Vector3(10.0, 0, -4.4)
	await physics_frames(5)
	for member in both:
		member.give(Duty.new(&"probe").mount(member.jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if inside.errand.rides() and queues.errand.rides():
			break
	inside.errand.drive._begin()
	inside.errand.drive._moves = [[StaffDrive.Move.SLIDE, Vector3(8, 0, -4.2)]] as Array[Array]
	queues.errand.drive._begin()
	queues.errand.drive._moves = [[StaffDrive.Move.DRIVE, Vector3(8, 0, -0.75)]] as Array[Array]
	var seconds := 0.0
	for i in 60 * 30:
		await _look(1)
		seconds = i / 60.0
		if inside.errand.drive.result != &"":
			break
	check(inside.errand.drive.result == Duty.DONE, "Nach %.0f s: %s bei %s" % [seconds, inside.errand.drive.result, inside.jack.position])


## Derselbe Lauf: Auf dem Wendeplatz stieß er beim Drehen auf der einen Seite an eine Palette, auf der anderen an den BT, der
## davor wartete. Er drehte 20 s hin und her, ohne dass der andere wegfuhr.
func test_who_waits_for_the_turning_place_leaves_room_to_turn() -> void:
	var both := await _two_haulers()
	var inside := both[0]
	var queues := both[1]
	inside.jack.position = Vector3(9.6, 0, 0.7)
	inside.jack.rotation.y = 1.2
	inside.position = Vector3(11.0, 0, 1.6)
	queues.jack.position = Vector3(8.89, 0, -3.55)
	queues.jack.rotation.y = 0.75
	queues.position = Vector3(10.4, 0, -4.0)
	_pallet(Vector3(9.6, 0, 5), 6)
	_pallet(Vector3(8, 0, 5), 6)
	await physics_frames(5)
	for member in both:
		member.give(Duty.new(&"probe").mount(member.jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if inside.errand.rides() and queues.errand.rides():
			break
	inside.errand.drive._begin()
	inside.errand.drive._moves = [[StaffDrive.Move.LIFT, 0.08, -PI]] as Array[Array]
	queues.errand.drive._begin()
	queues.errand.drive._moves = [[StaffDrive.Move.DRIVE, Vector3(8, 0, -0.75)]] as Array[Array]
	var seconds := 0.0
	for i in 60 * 40:
		await _look(1)
		seconds = i / 60.0
		if inside.errand.drive.result != &"":
			break
	check(inside.errand.drive.result == Duty.DONE and seconds < 15.0, "Nach %.0f s: %s bei %.1f" % [seconds, inside.errand.drive.result, inside.jack.rotation.y])


## Derselbe Lauf: Er wollte Platz machen, die freie Stelle lag aber am Rand des Wendeplatzes. Da stellte er sich fürs Ausweichen
## wieder an und blieb stehen.
func test_making_room_does_not_queue_for_the_turning_place() -> void:
	var both := await _two_haulers()
	var inside := both[0]
	var yields := both[1]
	inside.jack.position = Vector3(8, 0, -0.2)
	inside.jack.rotation.y = PI
	inside.position = Vector3(9.2, 0, 0.8)
	yields.jack.position = Vector3(8.72, 0, -4.2)
	yields.jack.rotation.y = PI
	yields.position = Vector3(10.0, 0, -3.8)
	await physics_frames(5)
	for member in both:
		member.give(Duty.new(&"probe").mount(member.jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if inside.errand.rides() and yields.errand.rides():
			break
	var drive := yields.errand.drive
	drive._begin()
	drive._moves = [[StaffDrive.Move.DRIVE, Vector3(8, 0, -0.75)]] as Array[Array]
	drive.pull_over(Vector3(12.41, 0, -2.67), yields.jack.rotation.y)
	for i in 60 * 8:
		await _look(1)
		if yields.jack.position.distance_to(Vector3(8.72, 0, -4.2)) > 2.0:
			break
	check(yields.jack.position.distance_to(Vector3(8.72, 0, -4.2)) > 2.0, "Er bleibt stehen bei %s" % yields.jack.position)


## Nach 15 s Stillstand ließen sich Kollegen früher gegenseitig durch, mitten durch das andere Gerät. Das gibt es nicht mehr.
func test_nobody_drives_through_a_mate_however_long_it_takes() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	for i in 2:
		both[i].drop_duty()
		both[i].picking._pause = INF
		both[i].jack.position = FREE + Vector3(1.15 * i, 0, 0)
		both[i].jack.rotation.y = 0.0
		both[i].position = both[i].jack.position + Vector3(0, 0, -1.6)
	for side: Vector3 in [Vector3(-1.2, 0, 0.6), Vector3(-1.2, 0, -0.8), Vector3(0, 0, 2.6)]:
		_pallet(FREE + side, 30)
	await physics_frames(5)
	for member in both:
		member.give(Duty.new(&"probe").mount(member.jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if both.all(func(member: CrewMember) -> bool: return member.errand.rides()):
			break
	var drive := both[0].errand.drive
	drive._begin()
	drive._moves = [[StaffDrive.Move.DRIVE, FREE + Vector3(6, 0, 0)]] as Array[Array]
	drive._tries = -100
	var before: int = _watch.counts.wagen_fest
	for i in 60 * 25:
		await _look(1)
		both[1].errand.drive.hold(1.0)
	check(_watch.counts.wagen_fest == before, "Er fährt durch den Kollegen: %s" % [_watch.events.slice(-2)])


## Die Prüfform der Ladung blieb so flach wie beim Aufnehmen: Wer eine leere Palette vollpackte, dessen Ware war für alle Luft.
func test_everyone_sees_what_a_mate_has_on_the_fork() -> void:
	await _start(1, 4)
	_send_player_away()
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	for i in 60 * 30:
		await _look(1)
		if _game.stowers() and _game.stowers()[0].truck:
			break
	var stower := _game.stowers()[0]
	# Die Ameisen des Personals und die, auf denen auch der Spieler packt.
	for vehicle: Vehicle in [HandJack.new(), PalletJack.new(), LongJack.new()]:
		_game.add_child(vehicle)
		vehicle.position = FREE
		var pallet := _pallet(FREE + Vector3(6, 0, 0), 0)
		await physics_frames(3)
		vehicle.grab(pallet)
		for crates: int in [0, 24, -24]:
			if crates > 0:
				pallet.add_crates(&"aepfel", crates)
			for i in -crates:
				pallet.take_crate()
			await physics_frames(5)
			var at := pallet.global_position * Vector3(1, 0, 1)
			check(stower._is_taken(at, Vector3(0.3, 1.0, 0.3), Layers.VEHICLE), "%s: Der Stapler sieht die Ladung nach %d Kisten nicht" % [vehicle.title, crates])
			var form := (vehicle._load_shape.shape as BoxShape3D).size.y
			check(absf(form - pallet.height()) < 0.1, "%s: Prüfform %.2f m, Ladung %.2f m" % [vehicle.title, form, pallet.height()])
		vehicle.free()


## Hand-Ameisen prüften beim Drehen und Fahren keine Stützen und Wände, und wer sie zog, durfte 9 cm hinein. Weder er noch die Ladung
## darf in die Stütze, wenn er sich dorthin dreht. Danach geht es weiter: Er kommt an.
func test_hand_jack_keeps_off_the_posts() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	for i in 2:
		both[i].drop_duty()
		both[i].picking._pause = INF
	var post := Hall.columns()[0]
	for each in Hall.columns():
		if each.distance_to(Vector2(-16, -9)) < post.distance_to(Vector2(-16, -9)):
			post = each
	for pallet: Node3D in _game.get_tree().get_nodes_in_group("pallets"):
		if Vector2(pallet.global_position.x, pallet.global_position.z).distance_to(post) < 6.0:
			pallet.queue_free()
	var member := both[0]
	var jack := member.jack
	jack.position = Vector3(post.x + 0.06, 0, post.y + 2.05)
	jack.rotation.y = PI / 2
	member.position = jack.position + Vector3(-1.8, 0, 0)
	await physics_frames(5)
	member.give(Duty.new(&"probe").mount(jack).wait(200.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	check(member.errand.rides(), "Er steigt nicht auf")
	var drive := member.errand.drive
	var deepest := {"Wer zieht": 0.0, "Ladung": 0.0}
	for loaded: bool in [false, true]:
		if loaded:
			var pallet := _pallet(FREE, 24)
			await physics_frames(2)
			jack.grab(pallet)
			# So dicht, dass die Ladung beim Drehen hineinschwenken würde.
			jack.position = Vector3(post.x + 0.06, 0, post.y + 1.4)
			jack.rotation.y = PI / 2
			await physics_frames(5)
		for yaw: float in [PI] if loaded else [0.0]:
			drive._begin()
			drive._moves = [[StaffDrive.Move.LIFT, 0.0 if not loaded else 0.12, yaw]] as Array[Array]
			for i in 60 * 12:
				await _look(1)
				for form in jack._shapes:
					if form.disabled or not form.shape is BoxShape3D:
						continue
					var tight := BoxShape3D.new()
					tight.size = ((form.shape as BoxShape3D).size - Vector3.ONE * 0.1).maxf(0.02)
					var query := PhysicsShapeQueryParameters3D.new()
					query.shape = tight
					query.transform = form.global_transform
					query.collision_mask = Layers.WORLD
					if jack.get_world_3d().direct_space_state.intersect_shape(query, 1):
						deepest["Ladung" if form == jack._load_shape else "Wer zieht"] += 1.0 / 60.0
				if drive._moves.is_empty():
					break
	for part: String in deepest:
		check(deepest[part] == 0.0, "%s steckt %.1f s in der Stütze" % [part, deepest[part]])
	drive._begin()
	drive._moves = [[StaffDrive.Move.DRIVE, Vector3(post.x + 1.0, 0, post.y + 7.0)]] as Array[Array]
	for i in 60 * 25:
		await _look(1)
		if drive._moves.is_empty():
			break
	check(jack.position.distance_to(Vector3(post.x + 1.0, 0, post.y + 7.0)) < 1.0, "Er kommt nicht weg: %s %s" % [jack.position, drive.result])


## Der Blick voraus ist grob und bremst nur sanft: Fahrer rollten damit bis zu einem Meter in andere Geräte. Hier sieht er gar
## nichts, und trotzdem hält ihn der eigene Umriss auf: vor dem Rumpf, vor einer leeren Gabel und auch, wenn er es schon streift.
func test_nobody_rolls_into_what_he_did_not_see() -> void:
	await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	hauler.drop_duty()
	hauler.hauling._pause = INF
	var parked := HandJack.new()
	_game.add_child(parked)
	parked.position = Vector3(-1, 0, 11)
	# Was, wie das Gerät steht, wo der BT anfängt, wie nah er höchstens kommen darf.
	for case: Array in [["Rumpf", 0.0, 6.0, 1.8], ["Gabel", PI / 2, 6.0, 2.85], ["gestreift", 0.0, 0.8, 1.68]]:
		hauler.drop_duty()
		if hauler.errand.rides():
			hauler.errand._get_off_now()
		hauler.jack.position = Vector3(6, 0, 11)
		hauler.jack.rotation.y = PI / 2
		hauler.position = Vector3(7, 0, 12)
		parked.rotation.y = case[1]
		await physics_frames(5)
		hauler.give(Duty.new(&"probe").mount(hauler.jack).drive(Vector3(-12, 0, 11)))
		var drive := hauler.errand.drive
		for i in 60 * 10:
			await _look(1)
			if hauler.jack.speed > 0.1:
				break
		hauler.jack.position = Vector3(case[2], 0, 11)
		hauler.jack.rotation.y = PI / 2
		drive._way = PackedVector3Array([Vector3(-12, 0, 11)])
		var near := INF
		for i in 60 * 5:
			drive._looks = 1000
			drive._seen = null
			await _look(1)
			near = minf(near, hauler.jack.position.distance_to(parked.position))
			if drive._retreat:
				break
		check(near < 4.0, "%s: Er kommt gar nicht hin: %.1f m" % [case[0], near])
		check(near > case[3], "%s: Er rollt hinein, bis auf %.2f m" % [case[0], near])
	parked.queue_free()


## Der BT streifte beim Drehen erst die Person vor einer Ameise. Damit galt die ganze Ameise als berührt, und er schwenkte die
## Gabel mitten durch sie hindurch.
func test_hauler_never_swings_his_fork_through_a_hand_jack() -> void:
	await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	hauler.drop_duty()
	hauler.hauling._pause = INF
	var jack := hauler.jack
	jack.position = FREE
	jack.rotation.y = -1.1
	hauler.position = FREE + Vector3(1.4, 0, 1.2)
	var parked := HandJack.new()
	_game.add_child(parked)
	parked.position = FREE + Vector3(-1.7, 0, 2.48)
	parked.rotation.y = 0.98
	await physics_frames(5)
	jack.grab(_pallet(jack.global_transform * Vector3(0, 0, BtModel.LOADS[0]), 12))
	hauler.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if hauler.errand.rides():
			break
	# Dort geht sonst, wer sie zieht. An dem streift der BT schon.
	var part := CollisionShape3D.new()
	part.shape = BoxShape3D.new()
	(part.shape as BoxShape3D).size = Vector3(0.36, 1.0, 0.36)
	parked.add_child(part)
	part.position = Vector3(0, 0.86, -1.6)
	await physics_frames(2)
	var drive := hauler.errand.drive
	drive._begin()
	drive._moves = [[StaffDrive.Move.LIFT, 0.08, 0.0]] as Array[Array]
	drive._tries = -100
	var through := 0
	for i in 60 * 4:
		await _look(1)
		var query := PhysicsShapeQueryParameters3D.new()
		var tight := BoxShape3D.new()
		tight.size = Vector3(BtModel.HALF * 2.0 - 0.3, 0.4, BtModel.FORK_TIP - 0.3)
		query.shape = tight
		query.transform = jack.global_transform.translated_local(Vector3(0, 0.4, BtModel.FORK_TIP / 2.0))
		query.collision_mask = Layers.VEHICLE
		query.exclude = [jack.get_rid()]
		for hit in jack.get_world_3d().direct_space_state.intersect_shape(query):
			through += int(hit.collider == parked and parked.shape_owner_get_owner(parked.shape_find_owner(hit.shape)) != part)
		if drive._moves.size() != 1 or drive._retreat:
			break
	parked.queue_free()
	check(through == 0, "Er schwenkt die Gabel %.1f s durch die Ameise" % (through / 60.0))


## Holte jemand vom Personal eine Palette von oben, blieb ihre Form dort in der Luft, wenn er sie senkte.
func test_load_shape_follows_the_fork_of_the_staff() -> void:
	await _start(1)
	_send_player_away()
	var truck := Forklift.new()
	_game.add_child(truck)
	truck.position = FREE
	await physics_frames(3)
	truck.set_fork(2.0)
	truck.grab(_pallet(truck.to_global(Vector3(0, 2.0, truck.load_z)), 12))
	var stower := Stower.new(_game)
	stower.truck = truck
	stower._set_fork(0.1)
	check(absf(truck._load_shape.position.y - truck._load_shape.shape.size.y / 2.0 - 0.1) < 0.1, "Stapler: Die Form steht bei %.2f m" % truck._load_shape.position.y)
	stower.free()


## Fand er länger keinen Weg, zählten für die Deichsel und wen sie führt nur noch Wände, und die Deichsel sah er nie.
func test_hand_jack_never_swings_the_drawbar_through_a_mate() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	jack.rotation.y = 0.0
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	check(member.errand.rides(), "Er kommt nicht an die Ameise")
	# Ein Pfosten auf dem Bogen, einmal so weit draußen wie er selbst, einmal bei der Deichsel.
	for far: float in [1.75, 1.05]:
		var mate := Vehicle.new()
		var form := CollisionShape3D.new()
		form.shape = BoxShape3D.new()
		(form.shape as BoxShape3D).size = Vector3(0.12, 1.2, 0.12)
		form.position.y = 0.6
		mate.collision_layer = Layers.VEHICLE
		mate.set_physics_process(false)
		mate.add_child(form)
		_game.add_child(mate)
		jack.position = FREE
		jack.rotation.y = 0.0
		mate.position = FREE + Vector3(-far, 0, -far) * 0.7071
		await physics_frames(3)
		var drive := member.errand.drive
		drive._begin()
		drive._moves = [[StaffDrive.Move.LIFT, 0.08, PI / 2]] as Array[Array]
		drive._tugs = 9
		var through := 0
		for i in 60 * 3:
			await _look(1)
			through += int(jack._shapes.any(func(part: CollisionShape3D) -> bool:
				if part.disabled or not part.shape is BoxShape3D:
					return false
				var local: Vector3 = (part.global_transform.orthonormalized().affine_inverse() * mate.global_position).abs()
				var half: Vector3 = (part.shape as BoxShape3D).size / 2.0
				return local.x < half.x and local.z < half.z))
			if drive._moves.is_empty() or drive._retreat:
				break
		check(through == 0, "Bei %.2f m schwenkt er %.1f s hindurch" % [far, through / 60.0])
		mate.free()


## Aus einem Lauf mit Saat 17: Er kam auf keiner Seite herum und drehte bis zum Feierabend hin und her. Weil jedes Stück
## gelang, zählte niemand mit.
func test_stower_does_not_swing_to_and_fro_forever() -> void:
	await _start(1, 4)
	_send_player_away()
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	for i in 60 * 30:
		await _look(1)
		if _game.stowers() and _game.stowers()[0].truck:
			break
	var stower := _game.stowers()[0]
	var truck := stower.truck
	truck.position = FREE
	truck.rotation.y = 0.0
	# Links und rechts steht etwas, das Ziel liegt hinter ihm.
	for side: float in [-1.0, 1.0]:
		var parked := HandJack.new()
		_game.add_child(parked)
		parked.position = FREE + Vector3(side * 1.9, 0, 0.3)
	await physics_frames(3)
	stower._pause = 0.0
	stower._blocked = 0.0
	stower._steps = [[Stower.Step.DRIVE, FREE + Vector3(0, 0, 5)]] as Array[Array]
	stower._way = PackedVector3Array([FREE + Vector3(0, 0, 5)])
	var seconds := 0.0
	for i in 60 * 60:
		await _look(1)
		seconds = i / 60.0
		if truck.position.distance_to(FREE) > 1.0:
			break
	check(truck.position.distance_to(FREE) > 1.0, "Nach %.0f s steht er noch bei %s, gedreht %.1f" % [seconds, truck.position, truck.rotation.y])


## Blieb er mit eingeschlagener Deichsel stehen, schwenkte sie zur Mitte zurück, auch durch die Ladung eines Staplers.
func test_drawbar_swings_back_into_nobody() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	await _look(60)
	# So lange eingeschlagen, bis die Person auch dort steht.
	for i in 60:
		jack.steer = -0.55
		await _look(1)
	var truck := Forklift.new()
	_game.add_child(truck)
	truck.position = FREE + Vector3(3.0, 0, 3.0)
	truck.rotation.y = 0.6
	truck.grab(_pallet(truck.to_global(Vector3(0, 0, truck.load_z)), 12))
	await physics_frames(3)
	# Seine Ladung berührt die Person an der Deichsel eben so, auf der Seite der Mitte.
	var load_at: Vector3 = truck.to_local(truck._load_shape.global_position)
	var person: Vector3 = jack._walker.global_position
	truck.global_position = (person + Vector3(signf(jack.global_position.x - person.x) * 0.6, 0, 0) - truck.global_basis * load_at) * Vector3(1, 0, 1)
	await physics_frames(2)
	var stood := jack._walker.global_position
	await _look(60 * 2)
	var gone := (jack._walker.global_position - stood).length()
	check(gone < 0.15, "Die Person schwenkt %.2f m in die Ladung, Einschlag %.2f" % [gone, jack.steer])


## Aus einem Lauf mit Saat 5: Wer die Deichsel einschlägt, rückt erst mit der Zeit nach. Geprüft wurde, wo er noch war.
func test_hand_jack_looks_where_its_driver_will_stand() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	await _look(60)
	var drive := member.errand.drive
	jack.steer = 0.9
	var truck := Forklift.new()
	_game.add_child(truck)
	truck.global_position = jack.to_global(jack.stand()) * Vector3(1, 0, 1) + Vector3(0, 0, -1.4)
	await physics_frames(2)
	check(jack.seat.distance_to(jack.stand()) > 0.2, "Er steht schon dort")
	check(not drive._touches(jack.rotation.y, [], jack.position + Vector3(0, 0, -0.3)).is_empty(), "Er sieht den Stapler nicht, vor den er gleich tritt")


## Streifte schon das Gerät einen Stapler, galt der auch für die Person an der Deichsel als bekannt, und sie trat hinein.
func test_a_grazing_jack_does_not_let_its_driver_through() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	await _look(60)
	# Ein langer Klotz schräg neben ihm: hinten am Gerät, vorn knapp neben der Person.
	var block := Vehicle.new()
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	(form.shape as BoxShape3D).size = Vector3(0.4, 1.4, 4.0)
	form.position.y = 0.7
	block.collision_layer = Layers.VEHICLE
	block.set_physics_process(false)
	block.add_child(form)
	_game.add_child(block)
	block.position = FREE + Vector3(0.51, 0, 0.0)
	await physics_frames(2)
	var drive := member.errand.drive
	check(not drive._touches(jack.rotation.y, [], jack.position, 0.08).is_empty(), "Das Gerät streift nicht")
	var turned := 0.0
	while turned < 0.6 and drive._deepens(jack.rotation.y - turned, jack.position).is_empty():
		turned += 0.02
	var person := jack.global_position + Basis(Vector3.UP, -turned) * (jack.stand())
	check(person.x - FREE.x < 0.2, "Nach %.2f gedreht tritt sie %.2f m hinein" % [turned, person.x - FREE.x - 0.13])
	block.free()


## Aus einem Lauf mit Saat 7: Neben der schmalen Deichsel stand schon jemand. Beim Zurücksetzen lief die Person in ihn hinein.
## Und wer lenkt, schwenkt die Deichsel nicht in etwas, das daneben steht.
func test_what_stands_beside_the_drawbar_stops_the_driver() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	await _look(60)
	var block := StaticBody3D.new()
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	(form.shape as BoxShape3D).size = Vector3(0.3, 1.4, 0.3)
	form.position.y = 0.7
	block.collision_layer = Layers.VEHICLE
	block.add_child(form)
	_game.add_child(block)
	block.position = FREE + Vector3(0.25, 0, -0.9)
	await physics_frames(2)
	var drive := member.errand.drive
	var far := 0.0
	while far < 1.2 and drive._deepens(0.0, jack.position + Vector3(0, 0, far)).is_empty():
		far += 0.05
	check(far < 0.8, "Er zieht die Person %.2f m weit durch den anderen" % far)
	block.position = FREE + Vector3(0.4, 0, -1.0)
	await physics_frames(2)
	jack.steer = -0.5 if HandJackModel.handle(-0.5, 0.5).x > 0.0 else 0.5
	check(drive._steers_into(0.0), "Er lenkt die Deichsel in den anderen")
	jack.steer = 0.0
	block.free()


## Aus einem Lauf mit Saat 3: Beim Drehen schwenkte die Person über die Gabel eines BT, und der setzte durch sie hindurch zurück.
func test_hauler_does_not_back_into_who_stands_over_his_fork() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	hauler.jack.position = Vector3(4, 0, 7)
	hauler.jack.rotation.y = PI / 2
	hauler.position = Vector3(4, 0, 8.5)
	picker.jack.position = Vector3(-6, 0, 7)
	picker.position = Vector3(-6, 0, 5)
	await physics_frames(5)
	hauler.give(Duty.new(&"probe").mount(hauler.jack).wait(90.0))
	picker.give(Duty.new(&"probe").mount(picker.jack).wait(90.0))
	for i in 60 * 15:
		await _look(1)
		if hauler.errand.rides() and picker.errand.rides():
			break
	await _look(60)
	# Er steht so, dass die Person über der Gabel stünde, kurz hinter dem Rumpf.
	var jack := picker.jack as HandJack
	jack.rotation.y = 0.0
	jack.position = hauler.jack.position + hauler.jack.basis.z * (BtModel.BACK + 0.7) - jack.stand()
	await physics_frames(3)
	check(hauler.jack.get_rid() in picker.errand.drive._touches(0.0), "Sie tritt über die Gabel")
	var drive := hauler.errand.drive
	var far := 0.0
	while far < 1.5 and drive._deepens(hauler.jack.rotation.y, hauler.jack.position + hauler.jack.basis.z * far).is_empty():
		far += 0.05
	check(far < 0.75, "Er setzt %.2f m zurück, durch die Person hindurch" % far)


## Leere Gabeln standen nicht auf der Karte. Der BT plante hindurch, merkte es erst daneben und rangierte dort 15 s.
func test_way_leads_around_an_empty_fork() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE + Vector3(-6, 0, 0))
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE + Vector3(-6, 0, 0)
	jack.rotation.y = -PI / 2
	member.position = FREE + Vector3(-4.2, 0, 0.4)
	var parked := HandJack.new()
	_game.add_child(parked)
	parked.position = FREE + Vector3(0, 0, 2.9)
	parked.rotation.y = PI
	await _look(60 * 6)
	member.give(Duty.new(&"probe").mount(jack).wait(60.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	var drive := member.errand.drive
	var tip := parked.to_global(Vector3(0, 0, parked.fork_tip))
	drive._mind_others()
	var weighs := func(at: Vector3) -> float: return drive.grid._grid.get_point_weight_scale(drive.grid._cell(at))
	check(weighs.call(tip) >= Balance.CREW_BLOCK_DETOUR, "Der Weg über die Gabelspitze %s kostet nichts" % tip)
	check(weighs.call(FREE + Vector3(0, 0, -1)) < Balance.CREW_BLOCK_DETOUR, "Auf der Karte ist zu viel gesperrt")


## Aus einem Lauf mit Saat 3: Er wollte in der Gasse drehen, daneben stand eine abgestellte Ameise und jemand packte. Er
## wartete ohne Ende, versperrte allen den Weg und hatte dabei auf der anderen Seite Platz.
## Aus einem Lauf mit Saat 101: Er wollte andersherum drehen, dort stand inzwischen jemand mit der Hand-Ameise. Die kurze Seite war
## längst wieder frei, trotzdem blieb er minutenlang stehen und versperrte die Gasse vor dem Regal.
func test_stower_turns_back_when_the_other_way_round_gets_blocked() -> void:
	await _start(1, 4)
	_send_player_away()
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	for i in 60 * 30:
		await _look(1)
		if _game.stowers() and _game.stowers()[0].truck:
			break
	var stower := _game.stowers()[0]
	var truck := stower.truck
	truck.position = FREE
	truck.rotation.y = -0.44
	var post := StaticBody3D.new()
	_game.add_child(post)
	post.collision_layer = Layers.VEHICLE
	Geo.collider(post, Vector3(0.4, 1.6, 0.4), Vector3(0, 0.8, 0))
	post.position = truck.to_global(Vector3(-0.74, 0, 1.0)) * Vector3(1, 0, 1)
	await physics_frames(3)
	stower._pause = 0.0
	stower._blocked = 0.0
	stower._steps = [[Stower.Step.DRIVE, FREE + Vector3(-3, 0, -3)]] as Array[Array]
	stower._way = PackedVector3Array([FREE + Vector3(-3, 0, -3)])
	stower._spin = -1.0
	var seconds := 0.0
	for i in 60 * 20:
		await _look(1)
		seconds = i / 60.0
		if truck.position.distance_to(FREE) > 1.0:
			break
	check(seconds < 6.0, "Nach %.0f s steht er bei %s, gedreht %.1f" % [seconds, truck.position, truck.rotation.y])


func test_stower_turns_the_free_way_round_past_a_picker() -> void:
	await _start(1, 4)
	_send_player_away()
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	for i in 60 * 30:
		await _look(1)
		if _game.stowers() and _game.stowers()[0].truck:
			break
	var stower := _game.stowers()[0]
	var truck := stower.truck
	var parked := HandJack.new()
	_game.add_child(parked)
	parked.position = FREE + Vector3(-0.24, 0, -1.94)
	parked.rotation.y = PI
	var member := await _only_one(FREE + Vector3(-1.0, 0, -2.3))
	truck.position = FREE
	truck.rotation.y = -0.38
	await physics_frames(3)
	stower._pause = 0.0
	stower._steps = [[Stower.Step.LIFT, 0.0, 1.05]] as Array[Array]
	var steps: Array = stower._steps
	var seconds := 0.0
	for i in 60 * 40:
		member.position = FREE + Vector3(-1.0, 0, -2.3)
		await _look(1)
		seconds = i / 60.0
		if stower._steps != steps or stower._steps.is_empty():
			break
	check(seconds < 15.0 and absf(angle_difference(truck.rotation.y, 1.05)) < 0.1, "Nach %.0f s steht er bei %.2f" % [seconds, truck.rotation.y])


## Setzt er zurück, wechselt er an der Deichsel die Seite. Dabei trat er in die Ladung nebenan.
func test_driver_of_a_hand_jack_does_not_step_into_a_mate() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	await _look(60)
	var goal := jack.stand()
	jack._spot = goal + Vector3(0.7, 0, 0)
	var truck := Forklift.new()
	_game.add_child(truck)
	truck.position = jack.to_global(goal) * Vector3(1, 0, 1) + Vector3(-0.4, 0, 0)
	await _look(60)
	check(jack._spot.distance_to(goal) > 0.2 and not jack._walker.disabled, "Er tritt bis auf %.2f m in den Stapler, durchlässig %s" % [jack._spot.distance_to(goal), jack._walker.disabled])


## Wer an der Deichsel noch die Seite wechselt, wird beim Zurücksetzen nicht durch jemanden hindurchgezogen.
func test_hand_jack_minds_where_its_driver_still_is() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	await _look(60)
	var drive := member.errand.drive
	jack.seat = jack.stand() + Vector3(1.0, 0, 0)
	var truck := Forklift.new()
	_game.add_child(truck)
	truck.position = jack.to_global(jack.seat) * Vector3(1, 0, 1) + Vector3(0, 0, 1.25)
	await physics_frames(3)
	jack.seat = jack.stand() + Vector3(1.0, 0, 0)
	var back := jack.basis.z * 0.25
	check(truck.get_rid() not in drive._touches(jack.rotation.y), "Er steht schon im Stapler, der Test prüft nichts")
	check(truck.get_rid() in drive._touches(jack.rotation.y, [], jack.position + back), "Er zöge die Person in den Stapler")


## Aus einem Lauf mit Saat 7: Zum Drehen kommt die Person an die Deichsel heran. Dort stand etwas, und er wartete darauf für immer.
func test_driver_who_cannot_step_up_to_the_drawbar_backs_off() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE + Vector3(0, 0, 3)
	member.position = FREE + Vector3(0.9, 0, 1.4)
	member.give(Duty.new(&"probe").mount(jack).drive(FREE).drive(FREE + Vector3(6, 0, 0)))
	var duty := member.duty
	for i in 60 * 20:
		await _look(1)
		if jack.position.distance_to(FREE) < 0.3:
			break
	var seconds := 0.0
	for i in 60 * 40:
		if jack.position.distance_to(FREE) < 0.3:
			# Dort steht etwas: Er kommt nicht an die Deichsel heran.
			jack._spot = jack.stand() + Vector3(0.5, 0, 0)
			jack.seat = jack._spot
		await _look(1)
		seconds = i / 60.0
		if duty.is_over():
			break
	check(duty.reason == Duty.DONE and seconds < 24.0, "Nach %.0f s: %s bei %s" % [seconds, duty.reason, jack.position])


## Aus einem Lauf mit Saat 5: Ein Stapler hob gerade seine Ladung an. Die Prüfform endete darunter, und jemand ging hindurch.
func test_a_raised_load_stands_in_the_way() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := HandJack.new()
	_game.add_child(jack)
	jack.position = FREE
	member.position = FREE + Vector3(0.9, 0, -1.6)
	member.give(Duty.new(&"probe").mount(jack).wait(90.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	await _look(60)
	var truck := Forklift.new()
	_game.add_child(truck)
	truck.position = FREE + Vector3(4.0, 0, 0)
	truck.rotation.y = PI / 2
	truck.grab(_pallet(truck.to_global(Vector3(0, 0, truck.load_z)), 12))
	truck.set_fork(1.3)
	var load_at := truck._load_shape.global_position - truck.global_position
	truck.position = (jack._walker.global_position + Vector3(0.7, 0, 0) - load_at) * Vector3(1, 0, 1)
	await physics_frames(3)
	var drive := member.errand.drive
	check(truck.get_rid() in drive._touches(0.0, [], jack.position + Vector3(0.4, 0, 0)), "Die angehobene Ladung ist für ihn nicht da")


## Er drehte Gabel und Ladung durch alles, was neben ihm stand. Jetzt dreht er andersherum und kommt trotzdem an.
func test_stower_never_swings_his_load_through_something() -> void:
	await _start(1, 4)
	_send_player_away()
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	for i in 60 * 30:
		await _look(1)
		if _game.stowers() and _game.stowers()[0].truck:
			break
	var stower := _game.stowers()[0]
	var truck := stower.truck
	truck.position = FREE
	truck.rotation.y = 0.0
	var parked := HandJack.new()
	_game.add_child(parked)
	# Dort schwenkt die Gabel vorbei, wenn er den kurzen Weg nimmt.
	parked.position = FREE + Vector3(-1.9, 0, 0)
	truck.grab(_pallet(FREE + Vector3(0, 0, -1.5), 12))
	await physics_frames(5)
	stower._steps.assign([[Stower.Step.LIFT, Stower.TRAVEL_HEIGHT, PI - 0.4]])
	var near := INF
	for i in 60 * 15:
		if stower._steps.is_empty():
			break
		await _look(1)
		near = minf(near, truck.load_pallet.global_position.distance_to(parked.global_position))
	parked.queue_free()
	check(near > 0.8, "Er schwenkt die Ladung durch das Gerät, bis auf %.2f m" % near)
	check(absf(angle_difference(truck.rotation.y, PI - 0.4)) < 0.05, "Er kommt nicht herum: %.2f" % truck.rotation.y)


## Früher fuhr der Stapler nach 12 s mitten durch das Fahrzeug, das ihm im Weg stand. Jetzt setzt er zurück. Kommt er rückwärts
## nicht heraus, wartet er, bis Platz ist.
func test_stower_never_drives_through_a_parked_vehicle() -> void:
	await _start(1, 4)
	_send_player_away()
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	for i in 60 * 30:
		await _look(1)
		if _game.stowers() and _game.stowers()[0].truck:
			break
	var stower := _game.stowers()[0]
	var truck := stower.truck
	var parked := HandJack.new()
	_game.add_child(parked)
	for way: float in [-1.0, 1.0]:
		truck.position = FREE
		truck.rotation.y = 0.0
		stower._blocked = 0.0
		parked.position = FREE + Vector3(0, 0, 2.2 * way)
		parked.rotation.y = PI / 2
		stower._steps.assign([[Stower.Step.SLIDE, FREE + Vector3(0, 0, 5.0 * way)]])
		await physics_frames(3)
		var near := INF
		for i in 60 * 20:
			if stower._steps.is_empty():
				stower._pause = 5.0
			await _look(1)
			near = minf(near, truck.position.distance_to(parked.position))
		check(near > 1.2, "Er fährt durch das Fahrzeug, bis auf %.1f m" % near)
		if way > 0.0:
			parked.position.x += 6.0
			for i in 60 * 6:
				await _look(1)
			check(truck.position.z > FREE.z + 3.0, "Er wartet noch, obwohl Platz ist: %s" % truck.position)
	parked.queue_free()


## Zwei BT: beladen vor leer, bei Gleichstand die niedrigere Nummer. Beide kommen an.
func test_two_haulers_know_who_goes_first() -> void:
	var both := await _two_haulers()
	for i in 2:
		both[i].jack.position = Vector3(-2 - 18 * i, 0, 2.5)
		both[i].jack.rotation.y = PI / 2 * (1 - 2 * i)
		both[i].position = both[i].jack.position + Vector3(1 - 2 * i, 0, -1.5)
	await physics_frames(5)
	var first := both[0].errand.drive
	var second := both[1].errand.drive
	var duties: Array[Duty] = [Duty.new(&"probe").mount(both[0].jack).drive(Vector3(-25, 0, 2.5)), Duty.new(&"probe").mount(both[1].jack).drive(Vector3(1, 0, 2.5))]
	for i in 2:
		both[i].give(duties[i])
	await _look(120)
	check(first.goes_before(second) and not second.goes_before(first), "Leer hat die niedrigere Nummer nicht Vorfahrt")
	both[1].jack.grab(_pallet(both[1].jack.global_transform * Vector3(0, 0, BtModel.LOADS[-1]), 12))
	check(second.goes_before(first) and not first.goes_before(second), "Beladen hat nicht Vorfahrt vor leer")
	for i in 60 * 40:
		await _look(1)
		if duties.all(func(one: Duty) -> bool: return one.is_over()):
			break
	check(duties.all(func(one: Duty) -> bool: return one.reason == Duty.DONE), "Nicht beide kommen an: %s bei %s" % [duties.map(func(one: Duty) -> StringName: return one.reason), both.map(func(one: CrewMember) -> Vector3: return one.jack.position)])


## Voller Wareneingang: Er holt vorn zuerst, dreht erst draußen, und der Lkw lädt nichts in die Reihe, in der er fährt.
func test_hauler_empties_a_full_inbound() -> void:
	var member := await _hauler()
	_send_player_away()
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if Flow.station_at(pallet.global_position) == Flow.ANNAHME:
			pallet.free()
	for slot in Report.INBOUND_SLOTS:
		_game._spawn_inbound(&"aepfel", slot)
	Hauling.replanned.clear()
	member.jack.position = Vector3(-24, 0, 30)
	var turned := 0
	var free_rows := 0
	for i in 60 * 90:
		await _look(1)
		if member.duty and member.duty.kind == Hauling.BRINGS:
			break
		var at := member.jack.position
		if Hall.INBOUND_AREA.grow(2.5).has_point(Vector2(at.x, at.z)):
			turned += int(absf(sin(member.jack.rotation.y)) < 0.95)
			free_rows += range(Report.INBOUND_SLOTS).filter(func(slot: int) -> bool:
				return absf(Hall.inbound_slot(slot).z - at.z) < 0.5 and not _game._is_row_busy(slot)).size()
	var loaded := (member.jack as LongJack).loads().size()
	check(loaded == 3 and Hauling.replanned.is_empty(), "Geladen: %d, Netz %s" % [loaded, Hauling.replanned])
	check(turned == 0 and free_rows == 0, "Dreht %d Bilder zwischen den Paletten, Lkw dürfte %d-mal davor abladen" % [turned, free_rows])



## Das Auffangnetz: Kommt er mit der Palette nicht ans Ziel, setzt er neu an, bringt sie zurück und nimmt eine andere.
func test_hauler_who_never_arrives_takes_another_pallet() -> void:
	var member := await _hauler()
	_send_player_away()
	Hauling.replanned.clear()
	var stuck: Pallet
	var home := Vector3.ZERO
	for i in 2:
		_pallet(Hall.inbound_slot(1 + i * 2), 12).fresh = true
	var second: Pallet
	for i in 60 * 170:
		await _look(1)
		var hauling := member.hauling
		if hauling == null or hauling._works.is_empty():
			continue
		if stuck == null:
			stuck = hauling._works[0].pallet
			home = stuck.global_position
		if hauling._works[0].pallet != stuck:
			second = hauling._works[0].pallet
			break
		if hauling.jack.load_pallet and not hauling._returns:
			if member.duty and member.duty.step() and member.duty.step()[0] == Duty.Step.SET_DOWN:
				member.errand.drive.result = Duty.NO_WAY
			# Die Uhr des Netzes läuft hier schneller.
			hauling._idle += 0.2
	check(Hauling.replanned.size() == 2, "Netz griff: %s" % [Hauling.replanned])
	check(second != null, "Nimmt keine andere")
	check(stuck != null and stuck.global_position.distance_to(home) < 0.4, "Steht bei %s statt %s" % [stuck.global_position if stuck else null, home])
	check(_watch.total(["sprung"]) == 0, "Gesprungen")


## Kommt er nicht an sein Gerät heran, packt er zu Fuß weiter.
## Der Packer arbeitet zu Fuß an einem Fach, vor dem der Stapler gerade die Gabel senken will, und kommt zwischen ihm,
## dem Regal und der Palette auf seinem eigenen Gerät nicht heraus: Keiner von beiden darf dort stehen bleiben.
func test_picker_on_foot_and_stower_never_block_each_other() -> void:
	await _start(1)
	_send_player_away()
	var member := _game.crew.members()[0]
	_game.orders.resize(1)
	# Eine Ware aus einem Regal, in der Mitte einer Reihe.
	var good := &""
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.rack is Rack and _game.flow.is_pickable(pallet) and pallet.crates.size() >= 8 and absf(pallet.rack.to_local(pallet.global_position).x) < 1.0:
			good = pallet.crates[0]
	check(good != &"", "Keine Ware im Regal")
	_game.orders[0].lines = {good: 4} as Dictionary[StringName, int]
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.progress.changed.emit()
	for i in 60 * 90:
		await _look(1)
		if member.picking and is_instance_valid(member.picking.pallet) and member.jack.load_pallet == member.picking.pallet and _game.stowers()[0].truck:
			break
	var picking := member.picking
	var source := picking._source(good)
	var out := source.rack.global_basis.z.normalized()
	if (source.global_position - source.rack.global_position).dot(out) < 0.0:
		out = -out
	var side := out.cross(Vector3.UP)
	var floor_at := source.global_position * Vector3(1, 0, 1)
	member.drop_duty()
	if member.errand.rides():
		member.errand._get_off_now()
	picking._plans = 2
	member.jack.position = floor_at + side * 3.2 + out * 1.9
	member.jack.rotation.y = atan2(-side.x, -side.z)
	member.position = floor_at + side * 0.9 + out * 1.0
	var stower := _game.stowers()[0]
	stower.truck.position = floor_at + out * 2.95
	stower.truck.rotation.y = atan2(out.x, out.z)
	stower._set_fork(2.3)
	stower._steps.assign([[Stower.Step.LIFT, 0.15, stower.truck.rotation.y]])
	var stood := stower.truck.position
	var blocks := 0
	for i in 60 * 90:
		await _look(1)
		blocks += int(stower.truck.position.distance_to(stood) < 0.3)
		if picking.pallet.crates.size() == 4:
			break
	check(blocks < 60 * 40, "Der Stapler steht %.0f s fest" % (blocks / 60.0))
	check(picking.pallet.crates.size() == 4, "Der Packer kommt nicht weiter: %d von 4, %s bei %s" % [picking.pallet.crates.size(), picking.stuck, member.position])


## Ein BT kommt ihm entgegen, beide rangieren hin und her: Das ist auch ein Stau, obwohl sich beide bewegen.
func test_crew_notices_someone_who_only_shuffles_back_and_forth() -> void:
	await _start(1)
	_send_player_away()
	var member := _game.crew.members()[0]
	for i in 60 * 60:
		await _look(1)
		if member.duty and member.duty.step() and member.duty.step()[0] == Duty.Step.DRIVE:
			break
	check(member.duty != null and member.duty.step()[0] == Duty.Step.DRIVE, "Fährt nicht")
	_game.crew.set_physics_process(false)
	_game.crew.set_process(false)
	member.set_physics_process(false)
	member.set_process(false)
	var at := member.position
	var long := int(60 * (Balance.CREW_CIRCLES.after + 1.0))
	for i in long:
		member.position = at + Vector3(sin(i / 60.0 * TAU / 4.0) * 1.2, 0, 0)
		member.errand.watch(1.0 / 60.0)
	check(member.errand.circles() and member.errand.stalled() < 6.0, "Rangieren fällt nicht auf")
	for i in long:
		member.position = at + Vector3(i / 60.0, 0, 0)
		member.errand.watch(1.0 / 60.0)
	check(not member.errand.circles(), "Wer vorankommt, steht nicht im Stau")


## Zwei Packer, der eine will Zitronen, der andere steht nur herum: [der eine, der andere].
func _two_pickers() -> Array[CrewMember]:
	var both: Array[CrewMember] = []
	await _start(2)
	_send_player_away()
	_keep_two_orders()
	_game.orders[0].lines = {&"zitronen": 2} as Dictionary[StringName, int]
	_game.orders[1].lines = {&"aepfel": 2} as Dictionary[StringName, int]
	Picking.replanned.clear()
	var picker: CrewMember = null
	var other: CrewMember = null
	for i in 60 * 60:
		await _look(1)
		for member in _game.crew.members():
			if member.picking and member.picking.order == _game.orders[0]:
				picker = member
			elif member.picking and member.picking.order == _game.orders[1]:
				other = member
				other.picking._pause = INF
		if picker and other and picker.picking.pallet and not picker.picking.goods.is_empty():
			break
	check(picker != null and other != null, "Es packen nicht beide")
	if picker and other:
		both.assign([picker, other])
	return both


## Der andere hält jeden Platz an dieser Palette.
func _hold_all(picker: CrewMember, other: CrewMember, source: Pallet) -> Array[Vector3]:
	var held: Array[Vector3] = []
	other.drop_duty()
	other.jack.position = source.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 5)
	for i in 40:
		var stop := picker.picking._stop_beside(source)
		if stop.is_empty():
			break
		held.append_array(stop.stands)
		other.picking.claim.assign(held)
	check(picker.picking._stop_beside(source).is_empty(), "Nicht jeder Halteplatz besetzt")
	return held


## Vor der angebrochenen Palette ist alles besetzt, daneben steht dieselbe Ware frei: Er nimmt sie von dort.
func test_picker_takes_the_same_goods_from_where_there_is_room() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var picking := both[0].picking
	var sources := picking._sources(&"zitronen")
	check(sources.size() > 1, "Es gibt nur eine Palette Zitronen")
	_hold_all(both[0], both[1], sources[0])
	var duty := picking._pick(0)
	check(duty != null and picking._from != sources[0] and picking._from in sources, "Wartet, statt zur nächsten zu gehen: %s" % picking.stuck)


## Zwei Paletten stehen Stirn an Stirn, dazwischen bleiben 62 cm. Dort passt niemand hinein: Man nimmt die offene Seite, statt
## vor dem Spalt hin und her zu laufen.
func test_nobody_picks_a_gap_too_narrow_to_enter() -> void:
	await _start(1)
	_send_player_away()
	var gap := FREE + Vector3(1.2, 0, 0.3)
	var member := await _only_one(FREE)
	var source := _pallet(gap + Vector3(0, 0, Pallet.SIZE.z / 2 + 0.36), 8)
	_pallet(gap - Vector3(0, 0, Pallet.SIZE.z / 2 + 0.26), 8)
	await _look(20)
	var spot := member.errand.stand_beside(source)
	check(spot.is_finite() and spot.distance_to(gap) > 0.6, "Will in den Spalt: %s" % spot)
	var duty := Duty.new().take(source, 2)
	member.give(duty)
	for i in 60 * 20:
		await _look(1)
		if duty.is_over() or not member.grip.goods.is_empty():
			break
	check(not member.grip.goods.is_empty(), "Kommt nicht an die Ware: %s bei %s" % [duty.reason, member.position])


## Im schmalen Gang zwischen Regal und zwei abgestellten Hand-Ameisen kommen sich zwei zu Fuß entgegen. Einer geht außen
## herum. Früher standen beide über 20 s voreinander.
func test_two_on_foot_pass_between_rack_and_jacks() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	for who in both:
		who.drop_duty()
		who.picking._pause = INF
	await _look(60)
	for who in both:
		who.give(Duty.new(&"probe").dismount())
	await _look(120)
	check(not both.any(func(who: CrewMember) -> bool: return who.errand.rides()), "Sitzt noch auf dem Gerät")
	both[0].jack.position = Vector3(15.9, 0, 1)
	both[1].jack.position = Vector3(19.4, 0, 2.95)
	both[1].jack.rotation.y = -PI / 2
	await physics_frames(3)
	if both[1].jack.load_pallet == null:
		both[1].jack.grab(_pallet(both[1].jack.global_transform * Vector3(0, 0, both[1].jack.load_z), 6))
	var goals: Array[Vector3] = [Vector3(19.95, 0, 1.96), Vector3(18.62, 0, 2.18)]
	both[0].position = Vector3(18.96, 0, 1.9)
	both[1].position = Vector3(19.51, 0, 1.85)
	await physics_frames(5)
	for i in 2:
		both[i].wants = goals[i]
		both[i].gait.docks = true
	var arrived: Array[float] = [INF, INF]
	for frame in 60 * 20:
		await _look(1)
		for i in 2:
			if is_inf(arrived[i]) and both[i].position.distance_to(goals[i]) < 0.3:
				arrived[i] = frame / 60.0
				# Dann hat er dort nichts mehr zu tun und geht aus dem Gang.
				both[i].wants = Vector3(16.5, 0, 6)
		if arrived.max() < INF:
			break
	check(arrived.max() < 12.0, "Stehen voreinander, angekommen nach %s s: %s und %s" % [arrived, both[0].position, both[1].position])


## Er steht dicht hinter seiner Hand-Ameise und will an die Deichsel: Der Weg führt um sie herum, nicht mitten hindurch.
func test_the_way_to_the_drawbar_leads_around_the_jack() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var jack := both[0].jack
	both[0].drop_duty()
	both[0].picking._pause = INF
	await _look(60)
	jack.position = Vector3(17, 0, 2.95)
	jack.rotation.y = PI / 2
	await _look(5)
	if jack.load_pallet == null:
		jack.grab(_pallet(jack.global_transform * Vector3(0, 0, jack.load_z), 6))
	await _look(5)
	_game.crew._around.refresh(_game, _game.crew.members())
	var at := Vector3(18.65, 0, 2.79)
	var hull := both[0].around.blocks.filter(func(block: Surroundings.Block) -> bool: return block.thing == jack)
	check(hull.size() > 0, "Die Hand-Ameise steht nicht im Weg")
	var goal := Vector2(15.18, 2.95)
	var inside := 0
	for point: Vector3 in _game.crew.way(at, Vector3(goal.x, 0, goal.y)):
		for i in 20:
			var spot := Surroundings.flat(at.lerp(point, i / 20.0))
			# Ganz am Anfang und an der Deichsel darf er dicht heran.
			inside += int(spot.distance_to(goal) > 0.8 and hull.any(func(block: Surroundings.Block) -> bool: return block.gap(spot) < 0.0))
		at = point
	check(inside == 0, "Der Weg führt an %d Stellen durch die Hand-Ameise" % inside)


## Neben dem Aufstieg ist etwas abgestellt. Ab 28 cm Platz steigt man dort auf, in einen engeren Spalt kommt niemand hinein.
func test_nobody_mounts_from_a_gap_too_narrow_to_enter() -> void:
	await _start(1)
	_send_player_away()
	var member := await _only_one(FREE)
	var jack := _vehicle("Ameise")
	jack.position = FREE + Vector3(4, 0, 0)
	jack.rotation.y = 0.0
	await _look(5)
	_game.crew._around.refresh(_game, _game.crew.members())
	var usual := member.errand._beside(jack)
	for wide: float in [0.34, 0.26]:
		var near := _pallet(Vector3(usual.x - Pallet.SIZE.x / 2 - wide, 0, usual.z), 12)
		await _look(2)
		_game.crew._around._age = 0
		_game.crew._around.refresh(_game, _game.crew.members())
		var spot := member.errand._beside(jack)
		check((spot.distance_to(usual) < 0.05) == (wide > 0.3), "Bei %.2f m Platz will er nach %s, der Aufstieg ist bei %s" % [wide, spot, usual])
		near.free()


## Auf die andere Regalseite geht es außen herum. Er hält dort so, wie er ankommt, statt vor dem Regal zu wenden.
func test_picker_stops_the_way_he_arrives() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var picking := both[0].picking
	var tried := 0
	for source: Pallet in _game.get_tree().get_nodes_in_group("pallets").filter(func(one: Pallet) -> bool: return one.rack != null and Picking.is_within_reach(one)):
		var here := source.global_position * Vector3(1, 0, 1)
		for side: float in [-1.0, 1.0]:
			both[0].jack.position = here + Vector3(0, 0, 2.95 * side)
			var stop := picking._stop_beside(source)
			if stop.is_empty() or signf(stop.at.z - here.z) == side:
				continue
			tried += 1
			var way := both[0].lanes.path(both[0].jack.position, stop.at)
			var last := way.size() - 1
			while last > 1 and way[last].distance_to(way[last - 1]) < 0.5:
				last -= 1
			var comes := (way[last] - way[last - 1]).normalized()
			check(comes.dot(stop.look - stop.at) > 0.0, "Müsste vor dem Regal bei %s wenden: kommt aus %s, hält nach %s bei %s" % [here, comes, stop.look - stop.at, stop.at])
	check(tried > 0, "Nie ging es auf die andere Seite")


## Mehr Leute als Stühle: Früher standen sie in der Pause ineinander und kamen nicht mehr voneinander los.
func test_big_crew_has_a_spot_each() -> void:
	await _start(8)
	for places: Array in [[_game.crew._break_spot, _game.crew.grid(), 8], [_game.crew.canteen_spot, _game.crew._rooms, 16]]:
		var taken: Array[Vector3] = []
		for i in 26:
			var at: Vector3 = places[0].call(i)
			check(i < places[2] or places[1].is_free(at), "Platz %d ist verstellt: %s" % [i, at])
			for other in taken:
				check(at.distance_to(other) > 0.55, "Platz %d liegt auf einem anderen: %s" % [i, at])
			taken.append(at)


## Der Weg steht erst nach 40 s fest: Erlaubt sind dann 60 s ab Beginn, danach noch 100 mit Ware.
func test_packing_watch_counts_from_the_start() -> void:
	var there := []
	there.resize(159)
	there.fill(true)
	check(PackingWatch._late(there, 60.0) == PackingWatch.NOTED - 1, "Knapp darunter: %d" % PackingWatch._late(there, 60.0))
	there.append(true)
	check(PackingWatch._late(there, 60.0) == PackingWatch.NOTED, "Knapp darüber: %d" % PackingWatch._late(there, 60.0))
	there[120] = false
	check(PackingWatch._late(there, 60.0) == PackingWatch.NOTED - 1, "Ohne Ware zählt nicht: %d" % PackingWatch._late(there, 60.0))


## Das Prüfwerkzeug selbst: Eine weite freie Anfahrt ist kein Stocken, wer an Ware nicht herankommt, die da ist, schon.
func test_packing_watch_knows_a_long_way_from_a_jam() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var picking := both[0].picking
	var source := picking._sources(&"zitronen")[0]
	both[0].jack.position = Vector3(20, 0, 5)
	both[0].duty = Duty.new(&"packen", picking.order).mount(both[0].jack).drive(source.global_position + Vector3(0, 0, 4))
	for blocked: bool in [false, true]:
		var watch := PackingWatch.new(_game, PackingWatch.ScriptErrors.new())
		var allowed := 0.0
		for second in 200:
			watch._second = second
			watch._check_clocks()
			allowed = watch._clocks[both[0]].allowed
			if not blocked and second > allowed + PackingWatch.NOTED - 5:
				picking.pallet.crates.append(&"zitronen")
				watch._check_clocks()
				break
		picking.pallet.crates.clear()
		var faults := watch._faults.filter(func(fault: String) -> bool: return fault.begins_with("#%d " % picking.order.number))
		check(allowed > 30.0, "Der Weg zählt nicht: erlaubt nur %.0f s" % allowed)
		check(faults.size() == int(blocked), "%s: %s" % ["Blockiert fällt nicht durch" if blocked else "Freie Anfahrt fällt durch", faults])


## „heran“ ist der Weg zur Ware: Er zählt einmal, das kurze Stück danach und Umwege verlängern nichts.
func test_packing_watch_counts_the_way_to_wait_near_the_goods_once() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var member := both[0]
	var picking := member.picking
	var goal: Vector3 = picking._sources(&"zitronen")[0].global_position + Vector3(0, 0, 4)
	for late: bool in [false, true]:
		var watch := PackingWatch.new(_game, PackingWatch.ScriptErrors.new())
		member.jack.position = Vector3(-26, 0, 5)
		var way := 0.0
		var path := member.lanes.path(member.jack.position, goal)
		for i in range(1, path.size()):
			way += path[i].distance_to(path[i - 1])
		var allowed := PackingWatch.SHUNTS + way / (member.jack.max_forward * member.jack.drive_factor)
		for second in ceili(allowed) + PackingWatch.NOTED - int(not late):
			watch._second = second
			member.duty = Duty.new(&"heran" if second < 30 else &"packen", picking.order).drive(goal)
			if second == 30:
				member.jack.position = goal + Vector3(5, 0, 0)
			elif second == 60:
				member.jack.position = Vector3(-26, 0, 5)
			watch._check_clocks()
		var faults := watch._faults.filter(func(fault: String) -> bool: return fault.begins_with("#%d " % picking.order.number))
		check(is_equal_approx(watch._clocks[member].allowed, allowed), "Erlaubt %.1f statt %.1f s" % [watch._clocks[member].allowed, allowed])
		check(faults.size() == int(late), "%s: %s" % ["Knapp darüber fällt nicht durch" if late else "Knapp darunter fällt durch", faults])


## Wer erst quer durch die Halle kommt, hält niemandem den Platz frei, der schon da ist. Er sucht sich nachher einen anderen.
func test_picker_far_away_holds_no_stop() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var picking := both[0].picking
	var other := both[1]
	var source := picking._sources(&"zitronen")[0]
	var held := _hold_all(both[0], other, source)
	# So, dass keine andere Palette mit dieser Ware näher ist.
	both[0].jack.position = source.global_position * Vector3(1, 0, 1) + Vector3(0, 0, -6)
	other.jack.position = source.global_position * Vector3(1, 0, 1) + Vector3(38, 0, 0)
	check(not picking._stop_beside(source).is_empty(), "Der Platz gilt als besetzt, obwohl der andere 38 m weg ist")
	picking._pick(0)
	check(picking.claim.size() > 0 and other.picking.claim.is_empty(), "Beide halten denselben Platz")
	other.picking.claim.assign(held)
	other.jack.position = held[0]
	check(other.picking._is_claimed(picking.claim), "Auch wer schon da ist, verliert den Platz")


func test_picker_waits_for_a_taken_stop_and_drives_on_once_it_is_free() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var picker := both[0]
	var other := both[1]
	var picking := picker.picking
	var source := picking._source(&"zitronen")
	for more in picking._sources(&"zitronen"):
		if more != source:
			more.fill([])
	var held := _hold_all(picker, other, source)
	# Hier geht es um das Warten, nicht um den Weg dorthin.
	picking._comes_close = true
	picker.drop_duty()
	for i in 60 * 20:
		other.picking.claim.assign(held)
		await _look(1)
		if picking.stuck == Duty.NO_SPACE and picker.duty == null:
			break
	check(picking.stuck == Duty.NO_SPACE and picker.duty == null, "Wartet nicht auf den Platz: %s" % picking.stuck)
	# Eine Weile Wartezeit, im Zeitraffer: Zu Fuß geht er deshalb noch nicht.
	for i in Balance.CREW_QUEUES - 5.0:
		picking._watch(1.0)
	check(Picking.replanned.is_empty() and picking._plans == 0, "Geht zu Fuß los: %s" % [Picking.replanned])
	held.clear()
	other.picking.claim.clear()
	var rode := false
	for i in 60 * 90:
		await _look(1)
		rode = rode or picker.duty != null and picker.duty.kind == &"packen" and picker.errand.rides()
		if is_instance_valid(picking.pallet) and picking.pallet.crates.size() == 2:
			break
	check(rode and picking.pallet.crates.size() == 2 and Picking.replanned.is_empty(), "Fährt nicht weiter: %s" % [Picking.replanned])


## Kein Halteplatz frei, und er steht noch weit weg am Stapel: Er wartet bei der Ware, nicht dort, wo der Nächste hinwill.
func test_picker_waits_for_a_stop_near_the_goods() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var picker := both[0]
	var other := both[1]
	var picking := picker.picking
	var source := picking._source(&"zitronen")
	for more in picking._sources(&"zitronen"):
		if more != source:
			more.fill([])
	var held := _hold_all(picker, other, source)
	picker.drop_duty()
	var stood := 0.0
	var near := false
	for i in 60 * 60:
		other.picking.claim.assign(held)
		await _look(1)
		if not is_instance_valid(picking.pallet) or picker.jack.load_pallet != picking.pallet:
			continue
		near = picker.jack.position.distance_to(source.global_position) < Balance.CREW_WALKS_FAR
		if near:
			break
		stood += float(picker.duty == null) / 60.0
	check(near, "Er steht noch bei %s, die Ware liegt bei %s" % [picker.jack.position, source.global_position])
	check(stood < 5.0, "Er steht %.0f s mit der Leerpalette weit weg von der Ware" % stood)
	var next := _game.crew.free_floor(source.global_position, 3.0, true).origin
	check(next.distance_to(picking.waits_at) > 2.8, "Der Nächste stellt sich dazu: %s und %s" % [next, picking.waits_at])
	for place: Vector3 in [next, picking.waits_at]:
		check(not Crew._is_where_haulers_turn(place), "Er wartet, wo die BT wenden: %s" % place)


## Vor der Ware steht noch das Gerät eines Kollegen: Er wartet die paar Sekunden, statt wegzufahren und neu zu planen.
func test_picker_waits_a_moment_until_there_is_room_before_the_goods() -> void:
	await _start(1)
	_send_player_away()
	var member := _game.crew.members()[0]
	_game.orders.clear()
	for i in 60 * 10:
		await _look(1)
		if member.order == null and member.duty == null:
			break
	member.drop_duty()
	var goods := _pallet(FREE, 6)
	var around: Array[Pallet] = []
	for side: Vector3 in [Vector3(1.3, 0, 0), Vector3(-1.3, 0, 0), Vector3(0, 0, 1.3), Vector3(0, 0, -1.3)]:
		around.append(_pallet(FREE + side, 30))
	member.position = FREE + Vector3(0, 0, 3.5)
	await _look(2)
	_game.crew._around._age = 0
	_game.crew._around.refresh(_game, _game.crew.members())
	var takes := Duty.new(&"probe").take(goods, 1, goods.crates[0])
	member.give(takes)
	check(not member.errand.stand_beside(goods).is_finite(), "Es ist doch Platz davor")
	await _look(60 * 4)
	check(not takes.is_over() and member.errand._ending == &"", "Er gibt sofort auf: %s" % takes.reason)
	around[2].free()
	_game.crew._around._age = 0
	for i in 60 * 12:
		await _look(1)
		if takes.is_over():
			break
	check(takes.reason == Duty.DONE, "Nimmt nichts: %s" % takes.reason)


## Wer Platz macht, stellt sich nicht vor einen Leerstapel, und wer dort ansteht, muss gar nicht weg.
func test_nobody_makes_room_in_front_of_the_empty_pallets() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var member := both[0]
	for place: Vector3 in [Vector3(-32.1, 0, -13.1), Vector3(-28, 0, -12), Vector3(-26.5, 0, -10.1), Vector3(-26, 0, -4)]:
		member.jack.position = place
		await _look(2)
		var out := _game.crew.way_out(member)
		check(not _game.crew._is_before_a_stack(out), "Von %s weicht er vor den Stapel aus: %s" % [place, out])
	member.drop_duty()
	member.picking.pallet = null
	member.picking._pause = INF
	member.picking.stuck = Duty.NO_SPACE
	for i in 5:
		member.picking.step(1.0)
	check(member.picking.waits == 0.0, "Anstehen gilt als Stau")


## Zwei brauchen gleichzeitig eine Leerpalette: Jeder nimmt seinen Stapel, keiner wartet auf den anderen.
func test_two_pickers_fetch_empty_pallets_at_once() -> void:
	await _start(2)
	_send_player_away()
	_keep_two_orders()
	var both: Array[CrewMember] = []
	for i in 60 * 30:
		await _look(1)
		both.assign(_game.crew.members().filter(func(member: CrewMember) -> bool: return member.picking != null and member.errand.rides()))
		if both.size() == 2:
			break
	check(both.size() == 2, "Es sitzen nicht beide auf")
	if both.size() < 2:
		return
	var waited := 0.0
	var needs := [0.0, 0.0]
	for i in 60 * 40:
		await _look(1)
		for k in 2:
			var picking := both[k].picking
			if picking == null or is_instance_valid(picking.pallet) and both[k].jack.load_pallet == picking.pallet:
				continue
			needs[k] = i / 60.0
			waited += float(both[k].duty == null and picking.stuck == Duty.NO_SPACE) / 60.0
	check(waited < 1.5, "Einer wartet %.0f s auf den anderen" % waited)
	check(maxf(needs[0], needs[1]) < 30.0, "Es dauert %s s" % [needs])


## Aus einem Lauf mit Saat 3: Der Halteplatz liegt am Regalende auf der anderen Seite. Um die Ecke kommt er verkehrt herum an,
## und am Regal schwenkt die Last hinein. Er drehte dort 21 s und gab auf.
func test_picker_turns_before_the_stop_when_he_comes_around_the_rack() -> void:
	await _start(1)
	_send_player_away()
	_game.orders.clear()
	var member := _game.crew.members()[0]
	for i in 60 * 10:
		await _look(1)
		if member.order == null and member.duty == null:
			break
	member.drop_duty()
	var jack := _game.crew._jack_of(member)
	jack.position = Vector3(20.8, 0, 2.95)
	jack.rotation.y = PI / 2
	member.position = Vector3(19.2, 0, 3.4)
	await physics_frames(5)
	jack.grab(_pallet(jack.global_transform * Vector3(0, 0, jack.load_z), 6))
	var to := Vector3(17.87, 0, -2.95)
	var drives := Duty.new(&"probe").mount(jack).drive(to, to - Vector3.RIGHT)
	member.give(drives)
	var seconds := 0.0
	for i in 60 * 45:
		await _look(1)
		seconds = i / 60.0
		if drives.is_over():
			break
	check(drives.reason == Duty.DONE, "Nach %.0f s: %s bei %s" % [seconds, drives.reason, jack.position])
	check(seconds < 28.0, "Es dauert %.0f s" % seconds)


## Aus einem Lauf mit Saat 13: Der BT schob sich rückwärts aus „Bereitgestellt“, und ein Packer stellte sich mit seiner Palette
## genau dahinter. Beide BT standen fast eine halbe Minute.
func test_picker_keeps_the_exit_free_while_a_hauler_backs_out() -> void:
	var picker := await _with_hauler()
	var hauler := _game.crew.haulers()[0]
	hauler.drop_duty()
	hauler.hauling._pause = INF
	hauler.jack.position = Vector3(4.8, 0, -4.18)
	hauler.jack.rotation.y = PI
	hauler.position = Vector3(5.6, 0, -2.5)
	picker.jack.position = Vector3(1.5, 0, 2.8)
	picker.jack.rotation.y = -PI / 2
	picker.position = Vector3(2.5, 0, 3.8)
	await physics_frames(5)
	picker.jack.grab(_pallet(picker.jack.global_transform * Vector3(0, 0, picker.jack.load_z), 6))
	hauler.give(Duty.new(&"probe").mount(hauler.jack).wait(90.0))
	var comes := Duty.new(&"probe").mount(picker.jack).drive(Vector3(4.8, 0, 2.8))
	picker.give(comes)
	for i in 60 * 20:
		await _look(1)
		if hauler.errand.rides() and picker.errand.rides() and picker.errand.drive.is_driving():
			break
	picker.jack.position = Vector3(1.5, 0, 2.8)
	var drive := hauler.errand.drive
	drive._begin()
	drive._moves = [[StaffDrive.Move.SLIDE, Vector3(4.8, 0, 0.7)]] as Array[Array]
	drive._slid_from = Vector3(4.8, 0, -4.18)
	hauler.jack.position = Vector3(4.8, 0, -4.18)
	var out := INF
	var ended := &""
	for i in 60 * 40:
		await _look(1)
		if is_inf(out) and drive.result != &"":
			out = i / 60.0
			ended = drive.result
			# Danach fährt er weiter, wie immer.
			hauler.give(Duty.new(&"probe").mount(hauler.jack).drive(Vector3(14, 0, 0.7)))
		if is_finite(out) and comes.is_over():
			break
	check(ended == Duty.DONE and out < 8.0, "Der BT ist nach %.0f s heraus (%s)" % [out, ended])
	check(comes.reason == Duty.DONE, "Der Packer endet mit %s" % comes.reason)


## Aus einem Lauf mit Saat 13: Unterwegs musste er oft ausweichen, am Halteplatz hatte er deshalb keinen Versuch zum Drehen
## mehr übrig und gab dort nach einer Sekunde auf.
func test_dodging_on_the_way_does_not_use_up_the_turns_at_the_stop() -> void:
	await _start(1)
	_send_player_away()
	_game.orders.clear()
	var member := _game.crew.members()[0]
	member.drop_duty()
	var jack := _game.crew._jack_of(member)
	jack.position = FREE
	jack.rotation.y = 0.0
	member.position = FREE + Vector3(1.0, 0, -1.0)
	await physics_frames(5)
	jack.grab(_pallet(jack.global_transform * Vector3(0, 0, jack.load_z), 6))
	member.give(Duty.new(&"probe").mount(jack).wait(60.0))
	for i in 60 * 10:
		await _look(1)
		if member.errand.rides():
			break
	# Auf der kurzen Seite steht etwas, andersherum ist frei.
	_pallet(FREE + Vector3(0, 0, jack.load_z * 1.6).rotated(Vector3.UP, PI / 3), 6)
	await physics_frames(5)
	var drive := member.errand.drive
	drive._begin()
	drive._moves = [[StaffDrive.Move.LIFT, jack.fork_height, PI * 0.9]] as Array[Array]
	drive._tries = Balance.CREW_DRIVE.tries
	for i in 60 * 20:
		await _look(1)
		if drive.result != &"":
			break
	check(drive.result == Duty.DONE, "Er endet mit %s bei %.1f" % [drive.result, jack.rotation.y])


## Einer holt sich vom anderen Ende der Halle aus eine Leerpalette. Wer am Stapel steht, ist längst weg, bis er kommt.
func test_who_is_far_away_does_not_keep_the_stack() -> void:
	var both := await _two_pickers()
	if both.is_empty():
		return
	var far := both[0]
	var near := both[1]
	var at := _game.hall.empty_stacks()[0].origin
	for member in both:
		member.drop_duty()
		member.jack.load_pallet = null
	far.picking.pallet = _pallet(at, 0)
	far.duty = Duty.new(&"holen", far.picking.order).mount(far.jack).grab(far.picking.pallet)
	near.jack.position = at + Vector3(5, 0, 0)
	far.jack.position = at + Vector3(40, 0, 0)
	check(near.picking._is_my_turn(at), "Der am Stapel wartet auf den am anderen Ende der Halle")
	far.jack.position = at + Vector3(8, 0, 0)
	check(not near.picking._is_my_turn(at), "Beide fahren zugleich an denselben Stapel")
	far.jack.position = at + Vector3(2, 0, 0)
	near.jack.position = at + Vector3(40, 0, 0)
	check(near.picking._is_my_turn(at), "Der Weitweg wartet am Versand, statt loszufahren")
	far.duty = null


## Der nächste Auftrag kommt, während er sein Gerät heimfährt: Er fährt nicht erst noch nach Hause.
func test_picker_on_his_way_home_takes_the_next_order_at_once() -> void:
	await _start(1)
	_send_player_away()
	var member := _game.crew.members()[0]
	_game.orders.clear()
	for i in 60 * 10:
		await _look(1)
		if member.order == null and member.duty == null:
			break
	var jack := _game.crew._jack_of(member)
	jack.position = Vector3(8, 0, 9)
	member.position = Vector3(9, 0, 9)
	member.give(Duty.new(&"parken").mount(jack).drive(member.home))
	for i in 60 * 15:
		await _look(1)
		if member.errand.rides() and jack.position.distance_to(Vector3(8, 0, 9)) > 2.0:
			break
	check(member.errand.rides(), "Er sitzt nicht auf")
	member.order = Order.new()
	member.order.lines = {&"zitronen": 2} as Dictionary[StringName, int]
	_game.orders.append(member.order)
	for i in 60 * 3:
		await _look(1)
	check(member.duty == null or member.duty.kind != &"parken", "Er fährt trotz Auftrag erst heim")
	check(member.errand.rides(), "Er ist dafür abgestiegen")


func test_picker_who_cannot_reach_his_jack_packs_on_foot() -> void:
	await _start(1)
	_send_player_away()
	var member := _game.crew.members()[0]
	member.position = _game.hall.empty_stacks()[0].origin + Vector3(0, 0, 4)
	_game.orders.resize(1)
	_game.orders[0].lines = {&"zitronen": 2} as Dictionary[StringName, int]
	var most := 0
	for i in 60 * 150:
		await _look(1)
		var picking := member.picking
		if picking == null or not is_instance_valid(picking.pallet) or member.jack.load_pallet != picking.pallet:
			continue
		if member.duty and member.duty.step() and member.duty.step()[0] == Duty.Step.MOUNT and not member.errand.rides():
			member.errand._fail(Duty.NO_WAY)
		if member.errand.rides():
			member.errand._get_off_now()
		if picking._plans < 2:
			picking._idle += 3.0
		most = maxi(most, picking.pallet.crates.size())
		if most == 1:
			break
	check(most == 1, "Packt nicht weiter: %s" % [Picking.replanned])
