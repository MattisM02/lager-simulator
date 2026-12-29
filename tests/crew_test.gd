extends TestCase
## Glaubwürdiges Personal: niemand geht durch etwas hindurch. Gemessen mit tools/crew_watch.gd, das auch
## tools/check_crew.gd über ganze Arbeitstage benutzt.

const Checker := preload("res://tools/check_crew.gd")
const BODIES := ["fahrzeug", "spieler", "kollege", "palette", "wand"]
## Freie Fläche in der Halle, auf der nichts steht.
const FREE := Vector3(0, 0, 7)

var _game: Game
var _watch: CrewWatch


func _start(people: int) -> void:
	_game = add_scene("res://scenes/main.tscn")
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


func _look(frames: int, each := Callable()) -> void:
	for i in frames:
		await get_tree().process_frame
		_watch.look(1.0 / 60.0)
		if each:
			each.call(i)


func _vehicle(title: String) -> Vehicle:
	return get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return is_ancestor_of(v) and v.title == title)[0]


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
	_game.player.collision_mask = 0
	member.position = _game.player.global_position
	await _look(6)
	check(_watch.counts.spieler > 0, "Körper im Spieler nicht bemerkt")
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
	member._held = 2
	member._good = &"aepfel"
	await _look(6)
	check(_watch.counts.kiste_neu == 2, "Kisten aus dem Nichts nicht bemerkt: %d" % _watch.counts.kiste_neu)
	member._held = 0
	await _look(6)
	check(_watch.counts.kiste_weg == 2, "Verschwundene Kisten nicht bemerkt")
	# Über den Boden geschoben, ohne Schritte.
	for i in 40:
		member.position += Vector3(0, 0, 0.03)
		await _look(1)
	check(_watch.counts.rutscht > 0, "Rutschende Füße nicht bemerkt")
	member.gait.yaw += 2.0
	await _look(1)
	member.gait.yaw += 2.0
	await _look(3)
	check(_watch.counts.drehung > 0, "Ruckartige Drehung nicht bemerkt")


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
	await _start(8)
	Checker.fill_hall(_game, 4)
	await physics_frames(5)
	for i in 8:
		_game._new_order(false)
	await _look(60 * 45)
	check(_watch.walked > 100.0, "Das Team ist nur %.0f m gelaufen" % _watch.walked)
	check(_watch.total(BODIES + ["sprung", "drehung"]) == 0, "Verstöße: %s" % [_watch.events.filter(func(event: Dictionary) -> bool: return event.art in BODIES or event.art in ["sprung", "drehung"])])
