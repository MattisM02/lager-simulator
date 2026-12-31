extends TestCase
## Ladekabel, Ladegerät und Ladeklappe der Ameise.


func _charger() -> Charger:
	var charger := Charger.new()
	add_child(charger)
	return charger


func _jack(charger: Charger) -> PalletJack:
	Geo.collider(_ground(), Vector3(30, 0.2, 30), Vector3(0, -0.1, 0))
	var jack := PalletJack.new()
	# Bug zur Wand, knapp einen Meter Platz davor
	jack.position = charger.position + Vector3(0.1, 0, 2.1)
	add_child(jack)
	return jack


func _ground() -> StaticBody3D:
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.WORLD
	add_child(ground)
	return ground


## Wartet, bis das Kabel schläft, und gibt die Schritte zurück.
func _settle(cable: PowerCable, most := 900) -> int:
	for i in most:
		if cable.asleep:
			return i
		await physics_frames(1)
	return most


## Größter Fehler der Länge und tiefster Punkt im Boden.
func _check_sane(cable: PowerCable, moment: String) -> void:
	check(absf(cable.stretch - 1.0) < 0.02, "%s: Kabel ist %.3f mal so lang wie erlaubt" % [moment, cable.stretch])
	for spot in cable._now:
		if not spot.is_finite() or spot.y < cable.floor_y + 0.005:
			check(false, "%s: Punkt im Boden oder verloren: %s" % [moment, spot])
			return


func test_cable_hangs_and_sleeps() -> void:
	var charger := _charger()
	var steps := await _settle(charger.cable)
	check(steps < 600, "Hängendes Kabel kommt nicht zur Ruhe")
	_check_sane(charger.cable, "am Halter")
	var before := charger.cable._now.duplicate()
	await physics_frames(60)
	check(charger.cable.asleep and before == charger.cable._now, "Schlafendes Kabel bewegt sich")


func test_cable_holds_the_plug_back() -> void:
	var charger := _charger()
	var hand := Node3D.new()
	add_child(hand)
	hand.global_position = charger.holder.global_position
	charger.take(hand)
	for i in 180:
		hand.global_position += Vector3(0.0, 0.0, 0.05)
		await physics_frames(1)
		if i % 20 == 0:
			_check_sane(charger.cable, "Schritt %d" % i)
	check(charger.cable.tip().distance_to(charger.cable.outlet.global_position) < charger.cable.length + 0.02, "Stecker folgt weiter, als das Kabel reicht")
	check(charger.cable.gap > 4.0, "Der Zug am straffen Kabel wird nicht gemeldet: %.2f" % charger.cable.gap)
	charger.drop()
	await _settle(charger.cable)
	check(charger.cable.asleep and charger.cable.tip().y < 0.05, "Losgelassener Stecker liegt nicht ruhig am Boden")
	_check_sane(charger.cable, "losgelassen")


func test_cable_lies_over_a_box() -> void:
	var charger := _charger()
	var ground := _ground()
	var size := Vector3(0.8, 0.4, 0.4)
	Geo.collider(ground, size, Vector3(0, 0.2, 0.9))
	var hand := Node3D.new()
	add_child(hand)
	hand.global_position = Vector3(0.1, 0.9, 1.5)
	charger.take(hand)
	await physics_frames(60)
	charger.drop()
	var steps := await _settle(charger.cable)
	check(steps < 900, "Kabel über der Kiste kommt nicht zur Ruhe")
	_check_sane(charger.cable, "über der Kiste")
	var deepest := 0.0
	for spot in charger.cable._now:
		var deep := size / 2.0 - (spot - Vector3(0, 0.2, 0.9)).abs()
		deepest = maxf(deepest, minf(deep.x, minf(deep.y, deep.z)))
	check(deepest < 0.005, "Kabel steckt %.3f m in der Kiste" % deepest)


## Geht alle Schritte wie ein Spieler oder Mitarbeiter und gibt sie zurück.
func _steps(charger: Charger, port: ChargePort, charge: bool, hand: Node3D) -> Array[StringName]:
	var done: Array[StringName] = []
	while done.size() < 12:
		var step := charger.next_step(port, charge, hand)
		if step == &"":
			break
		hand.global_transform = charger.step_at(step, port)
		for i in 120:
			if charger.do_step(step, port, hand):
				break
			await physics_frames(1)
		done.append(step)
		await physics_frames(20)
	return done


func test_battery_plug_goes_to_the_charger_and_back() -> void:
	var charger := _charger()
	var jack := _jack(charger)
	var port := jack.port
	var hand := Node3D.new()
	add_child(hand)
	check(port.can_drive(), "Frisch ist die Ameise nicht fahrbereit")
	check(not charger.plug_in(port), "Der Ladestecker passt auf die Buchse, die noch im Gerät steckt")
	var evening := await _steps(charger, port, true, hand)
	check(evening == [&"open", &"pull", &"take", &"mate"], "Abends: %s" % [evening])
	check(charger.charging() and port.link == ChargePort.Link.CHARGE and not port.can_drive(), "Sie lädt nicht oder fährt dabei noch")
	check(not port.connect_drive() and not port.pull(hand), "Laden und fahrbereit zugleich")
	check(not port.set_open(false), "Haube schließt über dem Ladestecker")
	await _settle(charger.cable)
	await _settle(port.lead)
	check(charger.cable.asleep and port.lead.asleep, "Beim Laden kommen die Kabel nicht zur Ruhe")
	check(charger.cable.tip().distance_to(port.lead.tip()) < 0.005, "Buchse und Ladestecker sind auseinander")
	_check_sane(charger.cable, "lädt")
	_check_sane(port.lead, "Batteriekabel")
	var morning := await _steps(charger, port, false, hand)
	check(morning == [&"part", &"hang", &"lift", &"connect", &"shut"], "Morgens: %s" % [morning])
	await physics_frames(120)
	check(port.is_shut() and port.can_drive(), "Morgens nicht fahrbereit")
	check(not port.inside.visible and not port.lead.is_physics_processing(), "Unter der geschlossenen Haube rechnet das Kabel weiter")


func test_loose_battery_plug_hangs_calmly() -> void:
	var charger := _charger()
	var jack := _jack(charger)
	var hand := Node3D.new()
	add_child(hand)
	jack.port.set_open(true)
	await physics_frames(90)
	hand.global_transform = jack.port.lead.plug.global_transform
	jack.port.pull(hand)
	for i in 60:
		hand.global_position += Vector3(0, 0.002, -0.02)
		await physics_frames(1)
	var lead := jack.port.lead
	check(lead.tip().distance_to(jack.port.outlet.global_position) < lead.length + 0.02, "Die Buchse folgt weiter, als ihr Kabel reicht")
	jack.port.let_go()
	await _settle(lead)
	check(lead.asleep, "Losgelassene Buchse kommt nicht zur Ruhe")
	_check_sane(lead, "lose Buchse")
	check(not jack.port.set_open(false), "Haube geht zu, obwohl die Buchse lose ist")


func test_jack_needs_its_battery_and_a_shut_lid() -> void:
	var charger := _charger()
	var jack := _jack(charger)
	jack.set_physics_process(false)
	var hand := Node3D.new()
	add_child(hand)
	var drive := func(count: int) -> float:
		var from := jack.position
		for i in count:
			jack.drive(-1.0, 0.0, false, 1.0 / 60.0)
			await physics_frames(1)
		return jack.position.distance_to(from)
	jack.port.set_open(true)
	await physics_frames(90)
	check(await drive.call(30) < 0.001, "Mit offener Haube fährt sie")
	await _steps(charger, jack.port, true, hand)
	check(await drive.call(30) < 0.001, "Beim Laden fährt sie")
	# Geschoben hält das Kabel sie am Ende fest.
	for i in 300:
		jack.speed = -1.0
		jack.drive(0.0, 0.0, false, 1.0 / 60.0)
		await physics_frames(1)
	var gone := jack.position.z - 2.1
	check(gone > 0.3 and gone < 2.8 and charger.cable.pull_at(jack.port.mate.global_transform) > 0.95, "Geschoben kommt sie %.2f m weit" % gone)
	_check_sane(charger.cable, "straff")
	jack.speed = 0.0
	await _steps(charger, jack.port, false, hand)
	await physics_frames(120)
	check(await drive.call(60) > 0.3, "Morgens fährt sie nicht los")
