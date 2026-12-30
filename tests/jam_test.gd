extends TestCase
## „Weg versperrt“: Kommt ein BT-Fahrer nicht durch, rät die Anzeige nicht zu einem weiteren, sondern zeigt die Stelle.

const LONG := {&"test_a_blocked_way_is_shown_instead_of_hiring": 60.0, &"test_short_or_far_is_no_jam": 60.0}

var _game: Game
var _flow: Flow
var _member: CrewMember


## Ein BT-Fahrer auf seinem Gerät, und eine fertige Palette wartet auf die Abgabe.
func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_game.weather._left = INF
	await physics_frames(5)
	_flow = _game.flow
	_game.day.phase = Day.Phase.WORK
	_game.progress.level = 20
	_game.progress.owned.merge({&"gang": 1, &"fahrer_bt": 1, &"personal": 1}, true)
	_game.progress.changed.emit()
	_flow.phase = maxi(_flow.phase, 3)
	for i in 1200:
		await physics_frames(1)
		if _game.crew.haulers() and _game.crew.haulers()[0].hauling and _game.crew.haulers()[0].hauling.jack:
			break
	_member = _game.crew.haulers()[0]
	# Ab hier läuft nur die Uhr der Kette, alles andere steht still.
	_game.set_physics_process(false)
	_game.set_process(false)
	_game.crew.set_physics_process(false)
	var pallet := Pallet.create(&"aepfel", 5)
	_game.add_child(pallet)
	pallet.global_position = Flow.slot(Flow.VERSAND, 0)
	var order: Order = _game.orders[0]
	_game.orders.assign([order])
	order.job = null
	order.lines = {&"aepfel": 5}
	_flow.pack(order, pallet)


## Er hängt mit dieser Meldung an seiner Arbeit.
func _hangs(reason: StringName, seconds: float) -> void:
	for i in ceili(seconds / 0.25):
		var work := Flow.Work.new()
		work.task = Flow.HOLEN
		_member.hauling._works.assign([work])
		_member.hauling.stuck = reason
		_flow.tick(0.25, false)


func _station() -> Dictionary:
	return _flow.stations().filter(func(entry: Dictionary) -> bool: return entry.id == Flow.VERSAND)[0]


func test_a_blocked_way_is_shown_instead_of_hiring() -> void:
	await _start()
	var mark: JamMark = _game.find_children("*", "JamMark", true, false)[0]
	_hangs(&"", 40.0)
	mark.refresh()
	check(_flow.bottleneck() == Flow.VERSAND and _station().remedy == &"rolle:bt" and not mark.visible, "Ohne Klemmen: %s" % _station())
	_hangs(Duty.NO_WAY, Balance.FLOW_JAM - 2.0)
	check(_station().remedy == &"rolle:bt", "Zu früh versperrt: %s" % _station())
	_hangs(Duty.NO_WAY, 4.0)
	mark.refresh()
	var spot := _member.hauling.jack.global_position
	check(_station().why == &"versperrt" and _station().remedy == &"" and _station().at.is_equal_approx(spot), "Versperrt nicht gemeldet: %s" % _station())
	check(mark.visible and mark.global_position.is_equal_approx(spot), "Markierung in der Halle fehlt")
	# Der Knopf in der Kette zeigt dasselbe Zeichen und verdrängt danach nichts.
	var chain := FlowChain.new()
	add_child(chain)
	chain.refresh(FlowChain.look(_game))
	var link: FlowChain.Link = chain.links().filter(func(one: FlowChain.Link) -> bool: return one.stops)[0]
	check(link._sign.id == &"versperrt" and link.tooltip_text == "Weg versperrt", "Knopf: %s, %s" % [link._sign.id, link.tooltip_text])
	# Der Knopf daneben schwenkt zur Stelle, statt zum Einstellen zu raten.
	var advice := _advice()
	check(advice.action == &"show" and advice.button == "Zeigen" and advice.at.is_equal_approx(spot), "Rat: %s" % advice)
	_hangs(&"", 1.0)
	check(_advice().text != "Weg versperrt", "Rat bleibt stehen: %s" % _advice())
	mark.refresh()
	chain.refresh(FlowChain.look(_game))
	check(_station().remedy == &"rolle:bt" and not mark.visible and link._sign.id == &"palette", "Bleibt nach dem Klemmen stehen: %s" % _station())


func _advice() -> Dictionary:
	return Report.advice(_game, _game.stock(), Report.shelf(_game), Report.inbound(_game))


## Wer Fahrten hat, macht keine Pause, auch wenn er gerade festhängt.
func test_a_driver_with_work_is_not_on_break() -> void:
	await _start()
	_hangs(Duty.NO_WAY, 0.25)
	_member._spurred = true
	_member.show_tag(1.0)
	check(_member.tag.visible and _member.tag.text == _member.nickname, "Schild: %s" % _member.tag.text)
	_member.hauling._works.clear()
	_member._spurred = true
	_member.show_tag(1.0)
	check(_member.tag.text == tr("%s: Pause") % _member.nickname, "Schild ohne Fahrt: %s" % _member.tag.text)


func test_no_space_counts_too() -> void:
	await _start()
	_hangs(&"", 30.0)
	_hangs(Duty.NO_SPACE, Balance.FLOW_JAM + 2.0)
	check(_station().why == &"versperrt", "Kein Platz: %s" % _station())


func test_short_or_far_is_no_jam() -> void:
	await _start()
	_hangs(&"", 30.0)
	# Wer nach einem Fehlversuch weit fährt, steckt nicht fest.
	for i in 6:
		_member.hauling.jack.global_position.x += Balance.FLOW_JAM_NEAR + 1.0
		_hangs(Duty.NO_WAY, 10.0)
	check(not _flow.jam().is_finite() and _station().remedy == &"rolle:bt", "Weit gefahren gilt als Klemmen")
	# Ohne Arbeit zählt eine alte Meldung nicht.
	_member.hauling._works.clear()
	_member.hauling.stuck = Duty.NO_WAY
	for i in 200:
		_flow.tick(0.25, false)
	check(not _flow.jam().is_finite(), "Müßig gilt als Klemmen")


func test_words_in_english() -> void:
	TranslationServer.set_locale("en")
	check(tr("Weg versperrt") == "Path blocked", tr("Weg versperrt"))
	TranslationServer.set_locale("de")
