extends TestCase
## Einteilung des Personals: Rollen, Aufgaben, Geräte, Umteilen ohne Teleportieren, Wartegründe, Lohn.

const MINUTE := 60 * 60

var _game: Game
var _staff: Staffing


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	_game.orders.clear()
	_game._order_timer = INF
	_game._rush_timer = INF
	_game._demand_timer = INF
	_game.progress.level = 20
	_game.money = 100000
	_game.player.global_position = Vector3(0, 0, 9)
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if pallet.rack == null:
			pallet.free()
	_staff = _game.staff
	await physics_frames(3)


func _until(done: Callable, frames := MINUTE * 2) -> bool:
	for i in frames / 10:
		if done.call():
			return true
		await physics_frames(10)
	return done.call()


func _person(post: StringName) -> Dictionary:
	var found := _staff.people().filter(func(one: Dictionary) -> bool: return one.post == post)
	return found[0] if found else {}


func test_posts_list_every_role() -> void:
	await _start()
	var posts := _staff.posts()
	check(posts.map(func(post: Dictionary) -> StringName: return post.id) == Balance.ROLES.keys(), "Rollen fehlen: %s" % [posts.map(func(post: Dictionary) -> StringName: return post.id)])
	for post in posts:
		check(post.has_all(["id", "name", "role", "device", "count", "most", "price", "wage", "idle", "waits", "level", "tasks", "move_price"]), "Feld fehlt bei %s" % post.id)
		check(post.count == 0 and post.wage > 0, "Falscher Anfang bei %s: %s" % [post.id, post])
	check(posts[1].role == &"kommissionierer" and posts[1].device == &"bt" and posts[3].device == &"stapler" and posts[1].level == 0, "Rolle oder Gerät falsch")
	check(posts[3].move_price == Balance.STAFF_GEAR[&"stapler"], "Umteilen nennt den Preis des Geräts nicht")
	check(_staff.gear_rows().size() == Balance.STAFF_GEAR.size() and _staff.gear_rows()[0].has_all(["kind", "name", "count", "used", "price"]), "Geräteliste fehlt")
	var money := _game.money
	var price: int = posts[1].price
	check(_staff.hire(&"personal") and _game.money == money - price, "Einstellen kostet nicht den Preis")
	check(_staff.count_of(&"personal") == 1 and _staff.pickers() == 1 and _staff.gear.get(&"bt", 0) == 1, "Der Neue fehlt oder hat kein Gerät")
	var people := _staff.people()
	check(people.size() == 1 and people[0].post == &"personal" and people[0].task == &"springer" and not people[0].fixed and people[0].gear, "Person falsch: %s" % [people])
	check(_staff.wages() == _game.progress.wage(&"personal"), "Lohn stimmt nicht")
	check(_staff.dismiss(&"personal") and _staff.people().is_empty() and not _staff.dismiss(&"personal"), "Entlassen geht nicht")
	check(_staff.gear.get(&"bt", 0) == 1, "Das Gerät geht mit")


func test_the_old_stower_becomes_a_forklift_driver() -> void:
	await _start()
	_game.progress.owned[&"einlagerer"] = 1
	await physics_frames(5)
	check(_staff.count_of(&"fahrer_stapler") == 1 and _game.stower.truck != null, "Der Einlagerer ist weg")
	var he := _person(&"fahrer_stapler")
	check(he.role == &"stapler" and he.member == _game.stower and he.gear, "Er steht nicht in der Einteilung: %s" % [he])
	check(_game.stower.tasks == [&"nachstellen", &"einlagern"], "Als Springer macht er nicht beides: %s" % [_game.stower.tasks])
	check(_staff.set_task(he.index, &"einlagern") and _game.stower.tasks == [&"einlagern"], "Feste Aufgabe greift nicht")
	check(_person(&"fahrer_stapler").fixed and _person(&"fahrer_stapler").task == &"einlagern", "Feste Aufgabe steht nicht da")
	check(not _staff.set_task(he.index, &"packen"), "Ein Staplerfahrer packt")
	check(_staff.next_task(he.index) == &"" and _staff.set_task(he.index, &"") and _game.stower.tasks.size() == 2, "Zurück zum Springer geht nicht")
	# Der Spielstand behält Leute, Aufgaben und Geräte und macht aus dem alten Ausbau nicht noch einen Fahrer.
	_staff.set_task(he.index, &"nachstellen")
	var saved := _staff.to_save()
	_staff.from_save(saved)
	await physics_frames(3)
	check(_staff.count_of(&"fahrer_stapler") == 1 and _person(&"fahrer_stapler").task == &"nachstellen" and _game.stower.tasks == [&"nachstellen"], "Spielstand verliert die Einteilung")
	# Ein alter Spielstand kennt die Einteilung nicht.
	_game.progress.owned.erase(&"fahrer_stapler")
	_staff.from_save({})
	check(_staff.count_of(&"fahrer_stapler") == 1 and _staff.gear.get(&"stapler", 0) == 1, "Alter Spielstand verliert den Einlagerer")


func test_who_waits_says_why() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 1
	_game.progress.owned[&"fahrer_stapler"] = 1
	_game.day.phase = Day.Phase.WORK
	await physics_frames(120)
	check(_person(&"personal").idle and _person(&"personal").waits == &"auftrag", "Ohne Auftrag: %s" % [_person(&"personal")])
	check(_person(&"fahrer_stapler").idle and _person(&"fahrer_stapler").waits == &"auftrag", "Fahrer ohne Arbeit: %s" % [_person(&"fahrer_stapler")])
	var order := Order.new()
	order.lines = {&"aepfel": 9999}
	_game.orders.append(order)
	await physics_frames(120)
	check(_person(&"personal").waits == &"ware" and _staff.posts()[1].idle == 1 and _staff.posts()[1].waits == &"ware", "Ohne Ware: %s" % [_person(&"personal")])
	check(_staff.backlog(&"packen") == 1, "Offene Arbeit zählt nicht")
	_game.orders.clear()
	# Ohne Gerät steht der Fahrer, bis eines gekauft ist.
	_staff.gear[&"stapler"] = 0
	_staff._arrange()
	await physics_frames(120)
	check(_person(&"fahrer_stapler").waits == &"geraet" and not _person(&"fahrer_stapler").gear, "Ohne Gerät: %s" % [_person(&"fahrer_stapler")])
	var money := _game.money
	check(_staff.buy_gear(&"stapler") and _game.money == money - Balance.STAFF_GEAR[&"stapler"] and _person(&"fahrer_stapler").gear, "Gerät kaufen geht nicht")


func test_moving_someone_walks_to_the_new_job() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 2
	check(await _until(func() -> bool: return _game.crew.members().size() == 2, 600), "Zwei Packer kommen nicht")
	var money := _game.money
	check(_staff.move(&"personal", &"fahrer_stapler"), "Umteilen geht nicht")
	check(_staff.count_of(&"personal") == 1 and _staff.count_of(&"fahrer_stapler") == 1, "Köpfe stimmen nicht")
	check(_game.money == money - Balance.STAFF_GEAR[&"stapler"], "Das fehlende Gerät wird nicht gekauft")
	check(_staff.pickers() == 1 and _game.crew.members().size() == 1, "Er packt noch mit")
	var he := _person(&"fahrer_stapler")
	check(he.doing == &"wechselt" and he.member is CrewMember and _game.stower.truck == null, "Er sitzt sofort auf dem Stapler: %s" % [he])
	var walker: CrewMember = he.member
	var from := walker.global_position
	await physics_frames(90)
	check(is_instance_valid(walker) and walker.global_position.distance_to(from) > 0.3 and walker.global_position.distance_to(from) < 5.0, "Er geht nicht zu Fuß")
	check(await _until(func() -> bool: return _game.stower.truck != null), "Er kommt nie am Stapler an")
	await physics_frames(40)
	check(_person(&"fahrer_stapler").member == _game.stower and _person(&"fahrer_stapler").doing != &"wechselt", "Einteilung hängt")
	# Und zurück: Er stellt den Stapler ab und kommt von dort zu Fuß. Das Gerät ist schon da und kostet nichts mehr.
	money = _game.money
	check(_staff.move(&"fahrer_stapler", &"personal") and _game.money == money, "Zurück kostet")
	check(_staff.pickers() == 1, "Er packt schon, obwohl er noch fährt")
	check(await _until(func() -> bool: return _game.stower.truck == null and _game.crew.members().size() == 2), "Er kommt nicht zurück")


func test_two_drivers_share_the_work() -> void:
	await _start()
	_game.progress.owned[&"fahrer_stapler"] = 2
	await physics_frames(5)
	check(_game.stowers().size() == 2 and _game.stowers().all(func(he: Stower) -> bool: return he.truck != null), "Zwei Fahrer, zwei Stapler")
	var pallets := [_game._spawn_inbound(&"aepfel", 0), _game._spawn_inbound(&"gurken", 6)]
	var both := false
	for i in MINUTE * 2 / 10:
		await physics_frames(10)
		both = both or _game.stowers().all(func(he: Stower) -> bool: return he.doing == &"einlagern")
		check(_game.stowers()[0]._pallet == null or _game.stowers()[0]._pallet != _game.stowers()[1]._pallet, "Beide wollen dieselbe Palette")
		if pallets.all(func(one: Pallet) -> bool: return one.rack != null):
			break
	check(pallets.all(func(one: Pallet) -> bool: return one.rack != null), "Nicht eingelagert")
	check(both, "Nur einer arbeitet")


func test_wages_are_paid_at_the_end_of_the_day() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 2
	await physics_frames(3)
	var due := _game.progress.wages_due(_game.money, 1.0)
	var money := _game.money
	var result := {}
	_staff._pay_wages(result)
	check(_game.day.ended.is_connected(_staff._pay_wages), "Der Feierabend rechnet nicht ab")
	check(due > 0 and _game.money == money - due and result.get("wages") == due and _staff.last_wages == due, "Lohn geht nicht ab: %d" % due)


func test_talking_to_someone_changes_the_job() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 1
	check(await _until(func() -> bool: return _game.crew.members().size() == 1, 600), "Der Packer kommt nicht")
	await physics_frames(40)
	check(_staff.offer(0) == "" and not _staff.choose_next(0), "Ohne freies Gerät gibt es nichts zu wählen: %s" % [_staff.choices(0)])
	_staff.gear[&"stapler"] = 1
	check(_staff.choices(0) == [[&"personal", &""], [&"fahrer_stapler", &""], [&"fahrer_stapler", &"nachstellen"], [&"fahrer_stapler", &"einlagern"]], "Wahl: %s" % [_staff.choices(0)])
	check(_staff.offer(0).contains("Ayla") and _staff.offer(0).contains("Stapler"), "Zeile: %s" % _staff.offer(0))
	check(_staff.posts()[3].move_price == 0, "Das freie Gerät kostet beim Umteilen")
	# Wer vor einem steht, den spricht man an.
	var from := _game.crew.members()[0].global_position + Vector3(0, 0, 1.5)
	check(_staff.person_in_reach(from, Vector3(0, 0, -1)) == 0 and _staff.person_in_reach(from, Vector3(0, 0, 1)) == -1, "Ansprechen trifft nicht")
	var money := _game.money
	check(_staff.choose_next(0) and _game.money == money, "Umstellen kostet oder geht nicht")
	var he := _person(&"fahrer_stapler")
	check(he.get("name") == "Ayla" and he.home == &"fahrer_stapler" and not he.fixed, "Falsch umgestellt: %s" % [he])
	check(_staff.choose_next(he.index) and _person(&"fahrer_stapler").task == &"nachstellen", "Feste Aufgabe fehlt")
	var saved := _staff.to_save()
	_staff.from_save(saved)
	check(_person(&"fahrer_stapler").task == &"nachstellen" and _person(&"fahrer_stapler").home == &"fahrer_stapler", "Spielstand verliert die Wahl")


func test_a_free_hand_helps_where_work_piles_up() -> void:
	await _start()
	_game.day.phase = Day.Phase.WORK
	_game.progress.owned[&"personal"] = 1
	check(await _until(func() -> bool: return _game.crew.members().size() == 1, 600), "Der Packer kommt nicht")
	# Ein leerer Greifplatz mit Reserve darüber: Arbeit für einen Stapler.
	var rack: Rack = get_tree().get_nodes_in_group("racks")[0]
	var below := rack.slots[0]
	var reserve := rack.slots[Store.PER_LEVEL]
	check(below != null and reserve != null and not reserve.crates.is_empty(), "Am Anfang steht keine Reserve über dem Greifplatz")
	below.crates.clear()
	below._refresh()
	_game._needs_at = -1
	# Ohne freien Stapler bleibt der Packer, was er ist: Gekauft wird beim Aushelfen nichts.
	var money := _game.money
	await physics_frames(int(Balance.STAFF_HELP_AFTER * 60.0) + 90)
	check(_staff.count_of(&"fahrer_stapler") == 0 and _game.money == money, "Er wechselt ohne Gerät")
	_staff.gear[&"stapler"] = 1
	check(await _until(func() -> bool: return _staff.count_of(&"fahrer_stapler") == 1, 1200), "Er hilft nicht aus")
	check(_game.money == money and _person(&"fahrer_stapler").home == &"personal", "Aushelfen kostet, oder er bleibt für immer")
	check(await _until(func() -> bool: return rack.slots[0] == reserve), "Er stellt nicht nach")
	check(await _until(func() -> bool: return _staff.count_of(&"personal") == 1 and _staff.count_of(&"fahrer_stapler") == 0, 3000), "Er kehrt nicht zurück")
