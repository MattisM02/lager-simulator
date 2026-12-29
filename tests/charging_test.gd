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


func test_plug_needs_the_open_lid() -> void:
	var charger := _charger()
	var jack := _jack(charger)
	var port := jack.port
	check(not charger.plug_in(port), "Stecker geht durch die geschlossene Haube")
	port.set_open(true)
	await physics_frames(90)
	check(port.is_open(), "Haube geht nicht auf")
	check(charger.plug_in(port) and charger.charging(), "Stecker rastet nicht ein")
	await physics_frames(60)
	check(charger.cable.tip().distance_to(port.socket.global_position) < 0.005, "Stecker sitzt nicht in der Buchse")
	port.set_open(false)
	check(port.is_open(), "Haube schließt durch den Stecker")
	await _settle(charger.cable)
	check(charger.cable.asleep, "Eingestecktes Kabel kommt nicht zur Ruhe")
	_check_sane(charger.cable, "eingesteckt")
	charger.hang_up()
	port.set_open(false)
	await physics_frames(120)
	check(port.is_shut(), "Haube geht nicht zu")


func test_cable_stops_the_jack() -> void:
	var charger := _charger()
	var jack := _jack(charger)
	jack.port.set_open(true)
	await physics_frames(90)
	charger.plug_in(jack.port)
	jack.set_physics_process(false)
	for i in 400:
		jack.drive(-1.0, 0.0, false, 1.0 / 60.0)
		await physics_frames(1)
	var gone := jack.position.z - 2.1
	check(gone > 0.3 and gone < 2.8, "Mit Kabel fährt die Ameise %.2f m weit" % gone)
	check(charger.cable.pull_at(jack.port.socket.global_transform) > 0.95, "Das Kabel hängt noch durch, wenn die Ameise steht")
	check(is_zero_approx(jack.speed), "Am straffen Kabel fährt sie weiter")
	_check_sane(charger.cable, "straff")
	charger.hang_up()
	for i in 60:
		jack.drive(-1.0, 0.0, false, 1.0 / 60.0)
		await physics_frames(1)
	check(jack.position.z - 2.1 > gone + 0.3, "Ohne Kabel fährt sie nicht los")
