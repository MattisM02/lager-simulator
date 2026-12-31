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


## Was die Einstellung in die Rolle kostet, wenn dort schon so viele arbeiten: aus der Preisliste, damit die Proben nicht
## an einzelnen Zahlen hängen.
func _hire_price(post: StringName, heads := 0) -> int:
	var fresh := Progress.new()
	fresh.owned[post] = heads
	return fresh.price(post)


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
	check(posts[3].move_price == 0, "Ohne Leute kostet das Umteilen etwas")
	check(_staff.gear_rows().size() == Balance.STAFF_GEAR.size() and _staff.gear_rows()[0].has_all(["kind", "name", "count", "used", "price"]), "Geräteliste fehlt")
	var money := _game.money
	var price: int = posts[1].price
	check(_staff.hire(&"personal") and _game.money == money - price, "Einstellen kostet nicht den Preis")
	check(_staff.count_of(&"personal") == 1 and _staff.pickers() == 1 and _staff.gear.get(&"bt", 0) == 1, "Der Neue fehlt oder hat kein Gerät")
	var people := _staff.people()
	check(people.size() == 1 and people[0].post == &"personal" and people[0].task == &"" and not people[0].fixed and people[0].gear, "Person falsch: %s" % [people])
	check(_staff.wages() == _game.progress.wage(&"personal"), "Lohn stimmt nicht")
	check(_staff.dismiss(&"personal") and _staff.people().is_empty() and not _staff.dismiss(&"personal"), "Entlassen geht nicht")
	check(_staff.gear.get(&"bt", 0) == 1, "Das Gerät geht mit")


func test_the_old_stower_becomes_a_forklift_driver() -> void:
	await _start()
	var old := _game.progress.to_save()
	old.owned[&"einlagerer"] = 1
	_game.progress.from_save(old)
	check(_game.progress.count(&"einlagerer") == 0, "Den alten Ausbau gibt es noch")
	await physics_frames(5)
	check(_staff.count_of(&"fahrer_stapler") == 1 and _game.stower.truck != null, "Der Einlagerer ist weg")
	var he := _person(&"fahrer_stapler")
	check(he.role == &"stapler" and he.member == _game.stower and he.gear, "Er steht nicht in der Einteilung: %s" % [he])
	check(_game.stower.tasks == [&"nachstellen", &"einlagern"], "Ohne feste Aufgabe macht er nicht beides: %s" % [_game.stower.tasks])
	check(_staff.set_task(he.index, &"einlagern") and _game.stower.tasks == [&"einlagern"], "Feste Aufgabe greift nicht")
	check(_person(&"fahrer_stapler").fixed and _person(&"fahrer_stapler").task == &"einlagern", "Feste Aufgabe steht nicht da")
	check(not _staff.set_task(he.index, &"packen"), "Ein Staplerfahrer packt")
	check(_staff.next_task(he.index) == &"" and _staff.set_task(he.index, &"") and _game.stower.tasks.size() == 2, "Zurück zu allem geht nicht")
	# Wer den Fahrer schon hat, bekommt für den alten Ausbau keinen zweiten.
	old.owned[&"fahrer_stapler"] = 1
	_game.progress.from_save(old)
	check(_staff.count_of(&"fahrer_stapler") == 1, "Aus einem Einlagerer werden zwei Fahrer")
	# Der Spielstand behält Leute, Aufgaben und Geräte.
	_staff.set_task(he.index, &"nachstellen")
	var saved := _staff.to_save()
	_staff.from_save(saved)
	await physics_frames(3)
	check(_staff.count_of(&"fahrer_stapler") == 1 and _person(&"fahrer_stapler").task == &"nachstellen" and _game.stower.tasks == [&"nachstellen"], "Spielstand verliert die Einteilung")
	# Ein alter Spielstand kennt die Einteilung nicht.
	_staff.from_save({})
	await physics_frames(3)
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
	# Der Aufpreis zur teureren Rolle steht vorher fest: was die Einstellung kostet, weniger was für ihn schon bezahlt ist.
	var paid: int = _staff.people()[1].worth
	var due := _staff.move_price(&"personal", &"fahrer_stapler")
	check(paid == _hire_price(&"personal", 1) and due == _game.progress.price(&"fahrer_stapler") - paid and _staff.posts(&"personal")[3].move_price == due and _staff.posts()[3].move_prices == {&"personal": due}, "Aufpreis %d, bezahlt %d" % [due, paid])
	check(_staff.move(&"personal", &"fahrer_stapler"), "Umteilen geht nicht")
	check(_staff.count_of(&"personal") == 1 and _staff.count_of(&"fahrer_stapler") == 1, "Köpfe stimmen nicht")
	check(_game.money == money - due and _staff.gear[&"stapler"] == 1, "Aufpreis mit Gerät stimmt nicht: %d" % (money - _game.money))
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


## Alle Stapler erschienen auf demselben Fleck und standen ineinander.
func test_new_trucks_never_appear_in_each_other() -> void:
	await _start()
	_game.progress.owned[&"fahrer_stapler"] = 4
	var near := INF
	for i in 60 * 5:
		await physics_frames(1)
		var trucks := _game.stowers().filter(func(he: Stower) -> bool: return he.truck != null).map(func(he: Stower) -> Vector3: return he.truck.position)
		for one in trucks.size():
			for other in one:
				near = minf(near, trucks[one].distance_to(trucks[other]))
	check(near > 2.0, "Zwei stehen %.1f m voneinander" % near)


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
	# Wer vor einem steht, den spricht man an.
	var from := _game.crew.members()[0].global_position + Vector3(0, 0, 1.5)
	check(_staff.person_in_reach(from, Vector3(0, 0, -1)) == 0 and _staff.person_in_reach(from, Vector3(0, 0, 1)) == -1, "Ansprechen trifft nicht")
	# Der Wechsel zum Stapler kostet: Die Zeile nennt den Aufpreis, R bucht nichts ab und führt zur Personalseite.
	var asked := []
	_staff.page_wanted.connect(func(role: StringName) -> void: asked.append(role))
	var hud: Hud = _game.get_node("Hud")
	var money := _game.money
	var due := _staff.price_to(0, &"fahrer_stapler")
	check(due == _hire_price(&"fahrer_stapler") - _hire_price(&"personal") and due > 0 and _staff.choices(0) == [[&"personal", &""]], "Aufpreis %d, Wahl %s" % [due, _staff.choices(0)])
	check(_staff.offer(0).contains("Ayla") and _staff.offer(0).contains("Stapler") and _staff.offer(0).contains(Ui.euro(due)), "Zeile: %s" % _staff.offer(0))
	check(not _staff.choose_next(0) and _game.money == money and _staff.count_of(&"personal") == 1, "R teilt um oder bucht ab")
	check(asked == [&"stapler"] and hud._shop.is_open, "R führt nicht zur Personalseite: %s" % [asked])
	# Dort steht der Aufpreis an der Zeile, sobald man sie heraushebt.
	var page: StaffPage = hud._shop._staff
	page.take(0)
	check(page._rows.has(&"fahrer_stapler") and page._rows[&"fahrer_stapler"].plus.text.contains(Ui.euro(due)), "Die Personalseite zeigt den Aufpreis nicht")
	page.take(0)
	hud._shop.close()
	await physics_frames(3)
	# Dort bezahlt, gilt nur noch die neue Rolle. Zurück und wieder hin kostet nichts mehr.
	check(_staff.move(&"personal", &"fahrer_stapler") and _game.money == money - due, "Umteilen auf der Personalseite geht nicht")
	var he := _person(&"fahrer_stapler")
	check(he.get("name") == "Ayla" and he.worth == _hire_price(&"fahrer_stapler") and not he.fixed, "Falsch umgestellt: %s" % [he])
	check(_staff.choices(he.index) == [[&"personal", &""], [&"fahrer_stapler", &""], [&"fahrer_stapler", &"nachstellen"], [&"fahrer_stapler", &"einlagern"]], "Wahl: %s" % [_staff.choices(he.index)])
	check(_staff.price_to(he.index, &"personal") == 0 and not _staff.offer(he.index).contains("€"), "Zurück kostet: %s" % _staff.offer(he.index))
	money = _game.money
	check(_staff.choose_next(he.index) and _person(&"fahrer_stapler").task == &"nachstellen" and _game.money == money, "Feste Aufgabe fehlt")
	var saved := _staff.to_save()
	_staff.from_save(saved)
	check(_person(&"fahrer_stapler").task == &"nachstellen" and _person(&"fahrer_stapler").worth == _hire_price(&"fahrer_stapler"), "Spielstand verliert die Wahl")


func test_nobody_switches_on_their_own() -> void:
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
	# Ein Stapler steht frei, und für den Packer ist so viel bezahlt, dass ihn der Wechsel nichts kosten würde.
	_staff.gear[&"stapler"] = 1
	_staff._people[0].worth = 100000
	check(_staff.price_to(0, &"fahrer_stapler") == 0 and _staff.choices(0).has([&"fahrer_stapler", &""]), "Der Wechsel wäre nicht frei")
	var money := _game.money
	await physics_frames(60 * 25)
	check(_staff.count_of(&"fahrer_stapler") == 0 and _staff.count_of(&"personal") == 1 and _game.money == money, "Er wechselt von selbst")
	var he := _person(&"personal")
	check(he.task == &"" and not he.has("home") and he.idle, "Er hat mehr als seine Rolle, oder er wartet nicht: %s" % [he])


## Ein Stand aus der Zeit der Springer: Wer gerade woanders aushalf, bleibt fest in dieser Rolle, sein Platz dort gilt als
## bezahlt, und niemand zahlt nach.
func test_old_saves_keep_everyone_in_their_role() -> void:
	await _start()
	_game.progress.owned[&"personal"] = 1
	_game.progress.owned[&"fahrer_stapler"] = 2
	_staff.from_save({"people": [["personal", "", "Ayla", "personal"], ["fahrer_stapler", "", "Jonas", "personal"], ["fahrer_stapler", "einlagern", "Mira", "fahrer_stapler"]],
			"gear": {"bt": 2, "stapler": 2}, "legacy": 0, "named": 3})
	var money := _game.money
	var people := _staff.people()
	check(people.size() == 3 and people[1].post == &"fahrer_stapler" and people[1].get("name") == "Jonas" and people[2].task == &"einlagern", "Leute: %s" % [people])
	check(people[0].worth == _hire_price(&"personal") and people[1].worth == _hire_price(&"fahrer_stapler") and people[2].worth == _hire_price(&"fahrer_stapler", 1), "Bezahlt gilt nicht: %s" % [people.map(func(one: Dictionary) -> int: return one.worth)])
	await physics_frames(60 * 12)
	check(_staff.count_of(&"fahrer_stapler") == 2 and _staff.count_of(&"personal") == 1 and _game.money == money, "Jemand wechselt von selbst oder zahlt nach")
	# Der zuerst Gekommene geht packen und kommt zurück: Sein Platz ist bezahlt, auch wenn ein zweiter Fahrer da ist.
	check(_staff.assign(1, &"personal") and _game.money == money, "Vom Stapler zum Packen kostet")
	var jonas: int = _staff.people().filter(func(one: Dictionary) -> bool: return one.get("name") == "Jonas")[0].index
	check(_staff.price_to(jonas, &"fahrer_stapler") == 0 and _staff.assign(jonas, &"fahrer_stapler") and _game.money == money, "Zurück auf den eigenen Platz kostet")


## Erst billig einstellen und später umteilen kostet zusammen genau so viel wie gleich die richtige Kraft: nie weniger,
## nie mehr. In eine billigere Rolle kostet höchstens das Gerät, wenn es fehlt.
func test_hiring_and_switching_costs_what_hiring_costs() -> void:
	await _start()
	_game.progress.owned[&"gang"] = 1
	_game.progress.owned[&"kuehle"] = 1
	var roles: Array = Balance.ROLES.keys()
	for from: StringName in roles:
		for to: StringName in roles:
			for heads in 2:
				if from == to:
					continue
				for role: StringName in roles:
					_game.progress.owned.erase(role)
				_staff.gear.clear()
				_staff.from_save({})
				# So viele arbeiten schon in der Zielrolle, direkt eingestellt.
				_game.money = 10000000
				for i in heads:
					check(_staff.hire(to), "%s lässt sich nicht einstellen" % to)
				var direct := _game.progress.price(to)
				var money := _game.money
				check(_staff.hire(from), "%s lässt sich nicht einstellen" % from)
				var hired := money - _game.money
				var index: int = _staff.people().filter(func(one: Dictionary) -> bool: return one.post == from)[-1].index
				var shown := _staff.price_to(index, to)
				check(_staff.assign(index, to), "%s zu %s geht nicht" % [from, to])
				var spent := money - _game.money
				check(spent - hired == shown, "%s zu %s: gezeigt %d, gebucht %d" % [from, to, shown, spent - hired])
				if direct > hired:
					check(spent == direct, "%s über %s kostet %d statt %d" % [to, from, spent, direct])
				else:
					check(shown <= Balance.STAFF_GEAR[Staffing.device_of(to)] and shown < direct, "%s zu %s kostet %d" % [from, to, shown])


