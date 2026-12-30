extends TestCase
## Ladebahn: Eine fertige Palette zählt, sobald sie dort ruht, egal ob abgesetzt oder hineingeschoben, gerade oder schief.
## Auf der Gabel, im Rollen und beim Vorbeischieben zählt nichts, nichts wird doppelt bezahlt, und was man nur abgestellt
## hat, bleibt stehen.

const GOOD := &"aepfel"

var _game: Game
var _player: Player
var _order: Order
var _lane: Rect2
var _said: Array[String] = []
## Jede Auszahlung, in Euro.
var _paid: Array[int] = []


## Ein neues Spiel mit einem einzigen Auftrag für WA 2. size: aus so vielen Paletten besteht er.
func _start(size := 1, crates := 2) -> void:
	starts_new = true
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_player.crew = null
	_said = []
	_game.message.connect(func(text: String) -> void: _said.append(text))
	_paid = []
	_game.paid.connect(func(amount: int, _at: Vector3, _own: bool) -> void: _paid.append(amount))
	_order = _game.orders[0]
	_order.lines = {GOOD: crates}
	_order.quirks.clear()
	_order.rare = &""
	_order.lane = 1
	if _order.job:
		_game.jobs.list.erase(_order.job)
	_order.job = null
	_game.orders.assign([_order])
	if size > 1:
		_game.jobs._open(_order, size)
	_lane = Hall.outbound_lane(1)


## d Meter vor dem Ende der Bahn, das in die Halle zeigt; negativ liegt in der Bahn.
func _end(d: float) -> Vector3:
	return Vector3(_lane.end.x + d, 0, _lane.get_center().y)


func _pallet(lines: Dictionary, at: Vector3, yaw := 0.0) -> Pallet:
	var crates: Array[StringName] = []
	for good: StringName in lines:
		for i in lines[good]:
			crates.append(good)
	var pallet := _game._add_pallet(crates, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at))
	pallet.begun = 1.0
	return pallet


## Setzt sie ab, wie es die Gabel tut.
func _drop(lines: Dictionary, at: Vector3, yaw := 0.0) -> Pallet:
	var pallet := _pallet(lines, at, yaw)
	_game._on_pallet_dropped(pallet)
	return pallet


## Schiebt, wie Gabel, Gerät und Fuß es tun. off: so weit neben der Mitte getroffen, dann dreht sie sich.
func _shove(pallet: Pallet, by: Vector3, off := 0.0) -> void:
	var left := by.length()
	var way := by.normalized()
	var side := Vector3(-way.z, 0, way.x)
	while left > 0.0:
		var step := minf(left, Shoving.pace(pallet) / 60.0)
		if not Shoving.shove(pallet, way * step, pallet.global_position - way * 0.5 + side * off):
			check(false, "Schieben blockiert, Rest %.2f m bei %s" % [left, pallet.global_position])
			return
		left -= step
		await physics_frames(1)


## Lang genug, dass eine geschobene Palette als ruhend gilt und Jobs nachgesehen hat.
func _rest() -> void:
	await physics_frames(int((Balance.LANE_REST + 2.0 * Jobs.LOOK) * 60.0) + 6)


## Lang genug, dass eine in der Bahn gepackte Palette als ruhend gilt und Jobs nachgesehen hat.
func _rest_packed() -> void:
	await physics_frames(int((Balance.LANE_PACKED_REST + 2.0 * Jobs.LOOK) * 60.0) + 6)


## Ein zweiter offener Auftrag neben dem ersten.
func _other(lines: Dictionary, lane: int) -> Order:
	var order := Order.new()
	order.number = _order.number + 1
	order.lane = lane
	order.lines = lines
	order.reward = 50
	_game.orders.append(order)
	return order


## Eine Ameise, auf deren Gabel die Palette genau über at steht; die Gabel zeigt in die Bahn.
func _carry(lines: Dictionary, at: Vector3) -> Vehicle:
	var jack := _game.add_vehicle(PalletJack.new(), at + Vector3(4, 0, 0), -PI / 2)
	jack.grab(_pallet(lines, at))
	jack.fork_height = 0.12
	jack.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(at.x + jack.load_z, 0, at.z))
	jack.reset_physics_interpolation()
	await physics_frames(3)
	return jack


## Setzt ab, wie es die Gabel am Boden tut.
func _let_down(jack: Vehicle) -> void:
	jack._drop(Transform3D(Basis(Vector3.UP, jack.load_pallet.global_rotation.y), jack.load_point()), {})


func _is_shipped(pallet: Pallet) -> bool:
	return _order not in _game.orders and (not is_instance_valid(pallet) or not pallet.is_in_group("pallets"))


func _lies(pallet: Pallet) -> bool:
	return _order in _game.orders and pallet.is_in_group("pallets") and pallet.staged == null


func test_lane_counts_what_reaches_into_it() -> void:
	# Die Palette ist 1,2 m lang: Bis 0,6 m neben der Bahn ragt sie sichtbar hinein.
	check(is_equal_approx(Balance.LANE_SLACK, Pallet.SIZE.z / 2.0), "Toleranz %.2f m passt nicht zur Palette" % Balance.LANE_SLACK)
	for way: Array in [[-1.5, 0.0, true], [0.0, 0.0, true], [0.55, 0.0, true], [0.75, 0.0, false], [-1.5, 15.0, true], [0.3, 45.0, true],
			[0.55, 90.0, true], [0.75, 90.0, false]]:
		await _start()
		var pallet := _drop(_order.lines, _end(way[0]), way[1])
		await physics_frames(5)
		check(_is_shipped(pallet) == way[2], "%+.2f m vor dem Bahnende, %d Grad: zählt %s" % [way[0], way[1], "nicht" if way[2] else "doch"])
		await clean_up()


func test_lane_between_two_none_counts() -> void:
	var one := Hall.outbound_lane(0).get_center()
	var other := Hall.outbound_lane(1).get_center()
	var between := Vector3((one.x + other.x) / 2.0, 0, (one.y + other.y) / 2.0)
	check(Game.lane_at(between, Balance.LANE_SLACK) == -1 and Game.lane_at(between, Balance.STAGED_SLACK) == -1, "Zwischen den Bahnen zählt etwas")
	check(Game.lane_at(between, 9.0) == -1, "Kommen zwei Bahnen in Frage, zählt trotzdem eine")
	check(Game.lane_at(Vector3(other.x, 0, other.y), 9.0) == 1, "In der Bahn selbst zählt sie nicht mehr")
	# Wo der BT-Fahrer am Tor absetzt, liegt in der Bahn.
	for lane in Hall.outbound_gates().size():
		for i in Crew.BAYS:
			check(Game.lane_at(Crew.bay_place(lane, i).origin) == lane, "Stellplatz %d an WA %d liegt neben der Bahn" % [i, lane + 1])


func test_lane_pushed_in_counts_once_it_rests() -> void:
	for off: float in [0.0, 0.3]:
		await _start()
		var pallet := _drop(_order.lines, _end(0.9))
		await physics_frames(30)
		check(_lies(pallet), "0,9 m daneben abgesetzt zählt schon")
		await _shove(pallet, Vector3(-1.7, 0, 0), off)
		check(_lies(pallet) and _paid.is_empty(), "Zählt schon im Schieben")
		var turned := absf(rad_to_deg(pallet.global_rotation.y))
		check((turned > 20.0) == (off > 0.0), "Versatz %.1f dreht sie um %d Grad" % [off, turned])
		await _rest()
		check(_is_shipped(pallet) and _paid.size() == 1, "Hineingeschoben (Versatz %.1f) bleibt liegen, bezahlt %s" % [off, _paid])
		await clean_up()


func test_lane_pushed_through_does_not_count() -> void:
	await _start()
	var pallet := _drop(_order.lines, _end(0.9))
	# Hinein und ohne Halt wieder heraus.
	await _shove(pallet, Vector3(-1.7, 0, 0))
	await _shove(pallet, Vector3(1.7, 0, 0))
	await _rest()
	check(_lies(pallet), "Vorbeigeschoben zählt")
	check(not pallet.is_in_group(Pallet.RESTLESS) and pallet.pushed == -1, "Sie gilt weiter als geschoben")


func test_lane_on_the_fork_does_not_count() -> void:
	await _start()
	var pallet := _drop(_order.lines, _end(0.9))
	await _shove(pallet, Vector3(-1.7, 0, 0))
	# Aufgenommen, bevor sie zur Ruhe kam.
	pallet.set_carried(true)
	await _rest()
	check(_order in _game.orders and pallet.staged == null and pallet.is_in_group("pallets"), "Auf der Gabel zählt sie")
	check(not Shoving.shove(pallet, Vector3(-0.1, 0, 0), pallet.global_position), "Auf der Gabel lässt sie sich schieben")
	# Abgesetzt entscheidet das Absetzen.
	pallet.set_carried(false)
	_game._on_pallet_dropped(pallet)
	await physics_frames(5)
	check(_is_shipped(pallet), "Danach abgesetzt zählt nicht")


func test_lane_what_does_not_fit_stays_when_pushed_in() -> void:
	# Unvollständig: Abgesetzt ginge sie mit Abzug weg, hineingeschoben bleibt sie stehen.
	await _start(1, 6)
	var pallet := _drop({GOOD: 4}, _end(0.9))
	await _shove(pallet, Vector3(-1.7, 0, 0))
	await _rest()
	check(_lies(pallet) and _paid.is_empty(), "Unvollständig hineingeschoben zählt")
	await clean_up()
	# Frisch angelieferte Ware und Angefangenes vom Personal, auch wenn es genau passt.
	for kind: String in ["frisch", "Personal"]:
		await _start()
		pallet = _pallet(_order.lines, _end(0.9))
		pallet.fresh = kind == "frisch"
		pallet.by_crew = kind == "Personal"
		await _shove(pallet, Vector3(-1.7, 0, 0))
		await _rest()
		check(_lies(pallet), "%s hineingeschoben zählt" % kind)
		await clean_up()
	# Fertig, aber am falschen Tor.
	await _start()
	_order.lane = 0
	pallet = _pallet(_order.lines, _end(0.9))
	await _shove(pallet, Vector3(-1.7, 0, 0))
	await _rest()
	check(_lies(pallet), "Am falschen Tor hineingeschoben zählt")


func test_lane_slipped_pallet_counts_again_when_pushed_back() -> void:
	await _start(2)
	var job := _order.job
	var pallet := _drop(_order.lines, _end(-1.0))
	await physics_frames(30)
	check(pallet.staged == _order and _said.has("Palette 1 von 2 steht bereit"), "Nicht bereitgestellt: %s" % [_said])
	# Die Gabel nimmt sie beim Wegfahren weit mit.
	await _shove(pallet, Vector3(1.0 + Balance.STAGED_SLACK + 0.4, 0, 0))
	await _rest()
	check(pallet.staged == null and _order in _game.orders and pallet.slipped == _order, "Weit neben der Bahn gilt sie noch")
	check(_said.has("Palette verrutscht: zurück auf die Ladebahn stellen"), "Keine Meldung: %s" % [_said])
	# Auch wenn inzwischen etwas fehlt: Für diesen Auftrag stand sie schon bereit.
	pallet.crates.pop_back()
	await _shove(pallet, Vector3(-(1.0 + Balance.STAGED_SLACK + 0.4), 0, 0), 0.3)
	check(pallet.staged == null, "Zählt schon im Schieben")
	await _rest()
	check(pallet.staged == _order and job.staged == [_order] and pallet.slipped == null, "Zurückgeschoben bleibt sie liegen")
	# Weiter in der Bahn herumgeschoben: Sie steht einmal bereit, nicht zweimal.
	await _shove(pallet, Vector3(-0.5, 0, 0))
	await _rest()
	check(job.staged == [_order] and _paid.is_empty(), "Doppelt bereitgestellt: %d, bezahlt %s" % [job.staged.size(), _paid])
	# Die zweite kommt schief dazu: Der Auftrag ist komplett, bezahlt wird einmal.
	var next := _game.orders[0]
	next.quirks.clear()
	next.rare = &""
	var second := _drop(next.lines, _end(-4.0), 45.0)
	for i in int((Balance.JOB_GRACE + 1.0) * 60.0):
		if job not in _game.jobs.list:
			break
		await physics_frames(1)
	check(job not in _game.jobs.list and _game.orders.is_empty(), "Der Auftrag bleibt offen")
	check(_paid == [_order.earned + next.earned], "%s statt %d bezahlt" % [_paid, _order.earned + next.earned])
	check(not pallet.is_in_group("pallets") and not second.is_in_group("pallets"), "Die Paletten zählen weiter als lose")


func test_lane_pallet_in_its_grace_counts_again_when_pushed_back() -> void:
	# Eine einzelne Palette, an der etwas fehlt, wartet noch kurz. In der Zeit weggeschoben und zurück.
	await _start(1, 6)
	var pallet := _drop({GOOD: 4}, _end(-1.0))
	await physics_frames(20)
	check(pallet.staged == _order and _order.job.closing > 0.0, "Wartet nicht")
	await _shove(pallet, Vector3(1.0 + Balance.STAGED_SLACK + 0.4, 0, 0))
	await _rest()
	check(pallet.staged == null and _order in _game.orders, "Weit neben der Bahn gilt sie noch")
	await _shove(pallet, Vector3(-(1.0 + Balance.STAGED_SLACK + 0.4), 0, 0))
	await _rest()
	check(pallet.staged == _order, "Zurückgeschoben bleibt sie liegen")
	await physics_frames(int((Balance.JOB_GRACE + 1.0) * 60.0))
	check(_order not in _game.orders and _paid.size() == 1, "Nicht oder doppelt abgerechnet: %s" % [_paid])


func test_lane_staged_pallet_shows_its_place() -> void:
	await _start(2)
	var pallet := _drop(_order.lines, _end(-1.0))
	await physics_frames(5)
	var tag: Label3D = pallet.get_node_or_null("Waiting")
	check(tag != null and tag.visible and tag.text == "1/2", "Schild: %s" % (tag.text if tag else "keins"))
	check(tag != null and tag.position.y > pallet.height(), "Das Schild steckt in der Ware")
	# Zurückgeholt zählt sie nicht mehr.
	pallet.set_carried(true)
	await physics_frames(30)
	check(pallet.staged == null and not tag.visible, "Auf der Gabel steht das Schild noch")
	pallet.set_carried(false)
	_game._on_pallet_dropped(pallet)
	check(tag.visible and tag.text == "1/2", "Wieder abgesetzt fehlt das Schild")
	# Ohne Auftrag kein Schild.
	check(_pallet({GOOD: 3}, _end(-4.0)).get_node_or_null("Waiting") == null, "Schild ohne Auftrag")


func test_lane_guide_says_when_it_stands_just_beside() -> void:
	await _start()
	var pallet := _pallet(_order.lines, _end(1.0))
	var step := Guide.next_step(_game)
	check(step.get("text") == "Knapp neben WA 2: auf die Bahn stellen" and step.get("note") == "daneben", "Wegweiser: %s" % step)
	check(step.at.distance_to(pallet.global_position) < 0.1, "Er zeigt nicht auf die Palette")
	# Weiter weg ist sie einfach die angefangene Palette.
	pallet.global_position = _end(Balance.LANE_NEAR + 0.6)
	check(Guide.next_step(_game).get("note") != "daneben", "Weit weg heißt es noch „daneben“")
	# Was nicht fertig ist, steht nicht „knapp daneben“.
	pallet.global_position = _end(1.0)
	pallet.crates.pop_back()
	check(Guide.next_step(_game).get("note") != "daneben", "Unfertig heißt es „daneben“")


func test_lane_guide_says_when_nobody_collects_at_shipping() -> void:
	await _start()
	var field: Rect2 = Flow.areas[Flow.VERSAND]
	_pallet(_order.lines, Vector3(field.get_center().x, 0, field.get_center().y))
	var step := Guide.next_step(_game)
	check(step.get("text") == "Hier holt niemand ab: selbst zu WA 2 bringen" and step.get("note") == "WA 2", "Wegweiser: %s" % step)
	# Mit Kommissionierer und BT-Fahrer holt jemand ab.
	Flow.dispatch = true
	_game.flow.people[Flow.VERLADEN] = 1
	check(not str(Guide.next_step(_game).get("text", "")).begins_with("Hier holt niemand ab"), "Trotz BT-Fahrer: %s" % Guide.next_step(_game))
	Flow.dispatch = false


func clean_up() -> void:
	Goods.moved = {}
	Goods.only_fruit = false
	Flow.dispatch = false
	await super()


## Am Versandstellplatz liest der Warenfluss laufend mit: Auch dort zählt, was hineingeschoben wird, gerade oder schief.
## Die Kette läuft hier nach Zeit wie in flow_test, mit einem Kommissionierer und einem BT-Fahrer.
func test_lane_shipping_field_takes_what_is_pushed_onto_it() -> void:
	Goods.moved = {}
	Goods.only_fruit = true
	for good: StringName in Goods.CATALOG:
		Goods.moved[good] = &"regal"
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	await physics_frames(5)
	_game.staff.bodies = false
	_game.progress.level = 20
	_game.progress.owned.merge({&"gang": 1, &"personal": 1, &"fahrer_bt": 1}, true)
	for pallet: Pallet in get_tree().get_nodes_in_group("pallets"):
		if GOOD in pallet.crates or (pallet.fresh and pallet.rack == null):
			pallet.remove_from_group("pallets")
			pallet.set_carried(true)
			pallet.queue_free()
	_order = _game.orders[0]
	_order.lines = {GOOD: 5}
	_order.quirks.clear()
	if _order.job:
		_game.jobs.list.erase(_order.job)
		_order.job = null
	_game.orders.assign([_order])
	_paid = []
	_game.paid.connect(func(amount: int, _at: Vector3, _own: bool) -> void: _paid.append(amount))
	_game.flow.scan()
	var field: Rect2 = Flow.areas[Flow.VERSAND]
	var pallet := _pallet(_order.lines, Vector3(field.end.x + 0.9, 0, field.get_center().y), 30.0)
	for i in 120:
		_game.flow.tick(0.25)
		_game._let_staff_work(0.25)
	check(_paid.is_empty() and _order in _game.orders and pallet.is_in_group("pallets"), "Neben dem Versandstellplatz holt sie jemand ab")
	await _shove(pallet, Vector3(-1.7, 0, 0), 0.3)
	for i in 480:
		if not _paid.is_empty():
			break
		_game.flow.tick(0.25)
		_game._let_staff_work(0.25)
	check(_paid.size() == 1 and _order not in _game.orders, "Hineingeschoben holt sie niemand ab: bezahlt %s" % [_paid])


## Anzeige und Wirkung stimmen überein: Wo am Bildrand „Verladen“ steht und der Wegweiser „Hier absetzen“ sagt, zählt
## das Absetzen, und wo nicht, zählt es nicht.
func test_lane_hint_shows_wherever_dropping_counts() -> void:
	for d: float in [-1.0, 0.3, Balance.LANE_SLACK - 0.05, Balance.LANE_SLACK + 0.1, 1.2]:
		await _start()
		var jack := await _carry(_order.lines, _end(d))
		var pallet := jack.load_pallet
		var off := pallet.global_position.x - _lane.end.x
		check(absf(off - d) < 0.02, "Palette steht %.2f statt %.2f m vor dem Bahnende" % [off, d])
		var shown := "Verladen" in _game.drop_hint(jack)
		check(shown == (d < Balance.LANE_SLACK), "%+.2f m vor dem Bahnende: Hinweis %s" % [d, _game.drop_hint(jack)])
		_player.global_position = jack.global_position + Vector3(1.7, 0, 0)
		_player.enter(jack)
		var step := Guide.next_step(_game)
		check(step.get("ready", false) == shown, "%+.2f m vor dem Bahnende: Wegweiser %s" % [d, step.text])
		_player.leave()
		_let_down(jack)
		await physics_frames(5)
		check(_is_shipped(pallet) == shown, "%+.2f m vor dem Bahnende: Hinweis %s, aber gezählt %s" % [d, shown, _is_shipped(pallet)])
		await clean_up()


## Stand „Verladen“ eben noch da und man rollt beim Absenken ein Stück weiter, zählt es trotzdem. Rollt man ganz davon,
## sagt es einem das Spiel. Ohne den Hinweis gibt es den Spielraum nicht.
func test_lane_rolling_on_after_the_hint_still_counts() -> void:
	check(Balance.LANE_ROLL > 0.0 and Balance.LANE_SLACK + Balance.LANE_ROLL < Balance.STAGED_SLACK, "Spielraum %.2f m" % Balance.LANE_ROLL)
	var from := Balance.LANE_SLACK - 0.1
	var edge := Balance.LANE_SLACK + Balance.LANE_ROLL
	# [so weit vor dem Bahnende setzt man ab, Hinweis vorher gesehen, zählt]
	for way: Array in [[edge - 0.05, true, true], [edge - 0.05, false, false], [edge + 0.15, true, false]]:
		await _start()
		var jack := await _carry(_order.lines, _end(from))
		var pallet := jack.load_pallet
		if way[1]:
			check("Verladen" in _game.drop_hint(jack), "Kein Hinweis %.2f m vor dem Bahnende" % from)
		jack.global_position.x += way[0] - from
		jack.reset_physics_interpolation()
		await physics_frames(2)
		_let_down(jack)
		await physics_frames(5)
		var what := "%.2f m vor dem Bahnende, Hinweis %s" % [way[0], "gesehen" if way[1] else "nie gesehen"]
		check(_is_shipped(pallet) == way[2], "%s: zählt %s" % [what, "nicht" if way[2] else "doch"])
		var told := _said.any(func(text: String) -> bool: return "Ladebahn" in text)
		check(told == (way[1] and not way[2]), "%s: gesagt %s" % [what, _said])
		await clean_up()


## In der Bahn fertig gepackt: Nach etwas Ruhe zählt sie von selbst, genau einmal.
func test_lane_packed_in_it_counts_once_it_rests() -> void:
	check(Balance.LANE_PACKED_REST > Balance.LANE_REST, "Gepackt ruht nicht länger als geschoben")
	await _start(1, 3)
	var pallet := _pallet({}, _end(-1.5), 20.0)
	await _rest_packed()
	check(_lies(pallet), "Leer in der Bahn zählt schon")
	check(pallet.add_crates(GOOD, 2), "Kisten passen nicht darauf")
	await _rest_packed()
	check(_lies(pallet) and _paid.is_empty(), "Halb gepackt zählt schon")
	check(pallet.add_crate(GOOD), "Die letzte Kiste passt nicht darauf")
	await physics_frames(int(Balance.LANE_PACKED_REST * 60.0) - 20)
	check(_lies(pallet) and _paid.is_empty(), "Zählt, bevor sie geruht hat")
	await physics_frames(20 + int(2.0 * Jobs.LOOK * 60.0) + 6)
	check(_is_shipped(pallet) and _paid.size() == 1, "Fertig gepackt und geruht zählt nicht: bezahlt %s" % [_paid])
	await physics_frames(90)
	check(_paid.size() == 1, "Doppelt bezahlt: %s" % [_paid])


## Solange man noch eine Einheit in der Hand hält, packt man noch.
func test_lane_packed_waits_while_a_unit_is_in_the_hand() -> void:
	await _start()
	var pallet := _pallet({}, _end(-1.5))
	await physics_frames(5)
	pallet.add_crates(GOOD, 2)
	_player.carried.append(GOOD)
	await _rest_packed()
	check(_lies(pallet) and _paid.is_empty(), "Zählt, obwohl man noch etwas in der Hand hält")
	_player.carried.clear()
	await physics_frames(int(2.0 * Jobs.LOOK * 60.0) + 6)
	check(_is_shipped(pallet) and _paid.size() == 1, "Mit leeren Händen zählt sie nicht: bezahlt %s" % [_paid])


## Nur wenn genau ein Auftrag an diesem Tor in Frage kommt.
func test_lane_packed_counts_only_when_one_order_fits() -> void:
	# Derselbe Auftrag noch einmal am selben Tor: Welcher gemeint ist, entscheidet erst das Absetzen.
	await _start()
	var twin := _other(_order.lines.duplicate(), 1)
	var pallet := _pallet({}, _end(-1.5))
	await physics_frames(5)
	pallet.add_crates(GOOD, 2)
	await _rest_packed()
	check(_lies(pallet) and twin in _game.orders and _paid.is_empty(), "Zwei Aufträge kommen in Frage, und sie zählt")
	await clean_up()
	# Derselbe Auftrag an einem anderen Tor stört nicht.
	await _start()
	twin = _other(_order.lines.duplicate(), 0)
	pallet = _pallet({}, _end(-1.5))
	await physics_frames(5)
	pallet.add_crates(GOOD, 2)
	await _rest_packed()
	check(_is_shipped(pallet) and twin in _game.orders and _paid.size() == 1, "Nur einer an diesem Tor, und sie zählt nicht: bezahlt %s" % [_paid])
	await clean_up()
	# Zu viel darauf passt zu keinem.
	await _start()
	pallet = _pallet({}, _end(-1.5))
	await physics_frames(5)
	pallet.add_crates(GOOD, 3)
	await _rest_packed()
	check(_lies(pallet) and _paid.is_empty(), "Eine Kiste zu viel, und sie zählt")


## Kann sie der Zwischenstand eines größeren offenen Auftrags sein, packt man vielleicht noch weiter.
func test_lane_packed_does_not_count_as_part_of_a_larger_order() -> void:
	await _start()
	var big := _other({GOOD: 4}, 1)
	var pallet := _pallet({}, _end(-1.5))
	await physics_frames(5)
	pallet.add_crates(GOOD, 2)
	await _rest_packed()
	check(_lies(pallet) and _paid.is_empty(), "Zwischenstand des größeren Auftrags zählt für den kleinen")
	# Stößt man sie dabei an, bleibt es dabei.
	await _shove(pallet, Vector3(-0.3, 0, 0))
	await _rest()
	check(_lies(pallet) and _paid.is_empty(), "Angestoßen zählt der Zwischenstand doch")
	pallet.add_crates(GOOD, 2)
	await _rest_packed()
	check(big not in _game.orders and _order in _game.orders and _paid.size() == 1, "Der größere Auftrag ist fertig und zählt nicht: bezahlt %s" % [_paid])
	await clean_up()
	# Der größere Auftrag darf auch an einem anderen Tor warten.
	await _start()
	big = _other({GOOD: 4, &"gurken": 1}, 0)
	pallet = _pallet({}, _end(-1.5))
	await physics_frames(5)
	pallet.add_crates(GOOD, 2)
	await _rest_packed()
	check(_lies(pallet) and _paid.is_empty(), "Zwischenstand eines größeren Auftrags an WA 1 zählt an WA 2")
	await clean_up()
	# Hineingeschoben ist kein Zwischenstand: Wer sie fertig in die Bahn schiebt, gibt sie ab.
	await _start()
	big = _other({GOOD: 4}, 1)
	pallet = _drop(_order.lines, _end(0.9))
	await _shove(pallet, Vector3(-1.7, 0, 0))
	await _rest()
	check(_is_shipped(pallet) and big in _game.orders and _paid.size() == 1, "Fertig hineingeschoben zählt nicht: bezahlt %s" % [_paid])


## Neben der Bahn und auf der Gabel zählt auch fertig gepackt nichts.
func test_lane_packed_beside_it_or_on_the_fork_does_not_count() -> void:
	await _start()
	var pallet := _pallet({}, _end(1.5))
	await physics_frames(5)
	pallet.add_crates(GOOD, 2)
	await _rest_packed()
	check(_lies(pallet) and _paid.is_empty() and not pallet.is_in_group(Pallet.RESTLESS), "1,5 m neben der Bahn gepackt zählt")
	await clean_up()
	await _start()
	var jack := await _carry({}, _end(-1.5))
	pallet = jack.load_pallet
	pallet.add_crates(GOOD, 2)
	await _rest_packed()
	check(_order in _game.orders and jack.load_pallet == pallet and pallet.staged == null and _paid.is_empty(), "Auf der Gabel gepackt zählt")
	_let_down(jack)
	await physics_frames(5)
	check(_is_shipped(pallet) and _paid.size() == 1, "Abgesetzt zählt sie nicht: bezahlt %s" % [_paid])
