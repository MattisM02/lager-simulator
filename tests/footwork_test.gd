extends TestCase
## Laufen, Rutschen und Springen zu Fuß, über echte Tasten. Eine leere Fläche hoch über der Halle gibt genug Platz.

const HIGH := Vector3(0, 60, 0)
const RUN := Balance.WALK_SPEED * Balance.SPRINT

var _game: Game
var _player: Player


func clean_up() -> void:
	await super()
	Engine.physics_ticks_per_second = 60
	Settings.change(&"ducken", 0)


func test_slides_at_once_when_running_and_ducking() -> void:
	await _start()
	for pad: bool in [false, true]:
		await _stand()
		_run(true)
		await physics_frames(3)
		_duck(true, pad)
		await physics_frames(2)
		check(_player.crouching.state == Crouching.SLIDES, "Pad %s: rutscht nicht sofort" % pad)
		await physics_frames(8)
		check(_pace() > RUN, "Pad %s: nur %.1f m/s" % [pad, _pace()])
		check(_player.crouching.flat == 1.0, "liegt nach %.2f noch nicht" % _player.crouching.flat)
		_let_go()
	# Alles im selben Augenblick, ganz ohne Anlauf.
	await _stand()
	_run(true)
	_duck(true)
	await physics_frames(3)
	check(_player.crouching.state == Crouching.SLIDES, "ohne Anlauf kein Rutschen")
	_let_go()


func test_ducking_just_before_the_run_still_slides() -> void:
	await _start()
	await _stand()
	_duck(true)
	await physics_frames(8)
	check(_player.crouching.state == Crouching.DUCKS, "duckt nicht")
	_run(true)
	await physics_frames(3)
	check(_player.crouching.state == Crouching.SLIDES, "Taste kurz vorher zählt nicht")
	_let_go()
	# Wer schon länger hockt, bleibt unten.
	await _stand()
	_duck(true)
	await physics_frames(40)
	_run(true)
	await physics_frames(20)
	check(_player.crouching.state == Crouching.DUCKS and _pace() < Balance.WALK_SPEED * Balance.CROUCH_PACE + 0.1, "rutscht aus der Hocke los")
	_let_go()


func test_ducking_without_running_only_ducks() -> void:
	await _start()
	await _stand()
	_key(KEY_W, true)
	await physics_frames(20)
	_duck(true)
	for i in 20:
		await physics_frames(1)
		check(_player.crouching.state != Crouching.SLIDES, "rutscht im Gehen")
	_let_go()
	await _stand()
	_player.breath = 0.0
	_run(true)
	await physics_frames(10)
	_duck(true)
	await physics_frames(3)
	check(_player.crouching.state == Crouching.DUCKS, "rutscht außer Puste")
	_let_go()


func test_ducking_in_the_air_slides_on_landing() -> void:
	await _start()
	for toggles: int in [0, 1]:
		Settings.change(&"ducken", toggles)
		await _stand()
		_run(true)
		await physics_frames(20)
		await _jump()
		await physics_frames(10)
		_duck(true)
		check(not _player.is_on_floor(), "nicht in der Luft")
		await _until_floor()
		await physics_frames(2)
		check(_player.crouching.state == Crouching.SLIDES, "Umschalten %d: landet ohne zu rutschen" % toggles)
		_let_go()
		await _stand()


func test_jump_out_of_a_slide_keeps_the_momentum() -> void:
	await _start()
	for wait: int in [1, 8, 25, 40]:
		await _stand()
		_run(true)
		await physics_frames(15)
		_duck(true)
		await physics_frames(wait)
		check(_player.crouching.state == Crouching.SLIDES, "rutscht nach %d nicht" % wait)
		var before := _pace()
		await _jump()
		check(_player.velocity.y > 2.0 and _player.crouching.state == Crouching.STANDS, "springt nach %d nicht" % wait)
		check(_pace() > before - 0.2, "nach %d: %.1f statt %.1f m/s" % [wait, _pace(), before])
		await physics_frames(15)
		check(_pace() > before - 0.2, "in der Luft von %.1f auf %.1f m/s" % [before, _pace()])
		_let_go()
		await _until_floor()


## Sechs Mal rutschen und springen: flüssig, aber im Schnitt nicht schneller als Rennen und nie schneller als die Fahrzeuge.
func test_chain_stays_fluent_and_below_the_vehicles() -> void:
	await _start()
	await _stand()
	_run(true)
	await physics_frames(30)
	var from := _player.global_position
	var fastest := 0.0
	var slowest := INF
	var frames := 0
	for i in 6:
		_duck(true)
		for k in 12:
			await physics_frames(1)
			frames += 1
			fastest = maxf(fastest, _pace())
			slowest = minf(slowest, _pace())
		check(_player.crouching.state == Crouching.SLIDES, "Runde %d: rutscht nicht" % i)
		_key(KEY_SPACE, true)
		await physics_frames(2)
		_key(KEY_SPACE, false)
		frames += 2
		check(not _player.is_on_floor(), "Runde %d: springt nicht" % i)
		while not _player.is_on_floor():
			await physics_frames(1)
			frames += 1
			slowest = minf(slowest, _pace())
	var mean := _player.global_position.distance_to(from) / (frames / 60.0)
	print("Kette: im Schnitt %.2f, höchstens %.2f, mindestens %.2f m/s" % [mean, fastest, slowest])
	check(mean < Balance.BICYCLE.forward, "im Schnitt %.2f m/s" % mean)
	check(fastest <= RUN * Balance.SLIDE_PUSH + 0.05 and fastest <= Balance.SLIDE_MOST, "bis %.2f m/s" % fastest)
	check(slowest > RUN * 0.8, "stockt bei %.2f m/s" % slowest)
	_let_go()


## Mit allen Ausbauten rennt man schon schneller als jedes Fahrzeug: Rutschen legt darauf nichts mehr.
func test_slide_adds_nothing_to_a_faster_run() -> void:
	await _start()
	_player.walk_factor = 1.0 + 8 * Balance.WALK_STEP
	_player.sprint_factor = Balance.SPRINT + 2 * Balance.SPRINT_STEP
	await _stand()
	_run(true)
	await physics_frames(30)
	_duck(true)
	var fastest := 0.0
	for i in 30:
		await physics_frames(1)
		fastest = maxf(fastest, _pace())
	check(fastest <= _player.run_pace() + 0.05, "%.1f statt %.1f m/s" % [fastest, _player.run_pace()])
	_let_go()


func test_jump_counts_shortly_after_an_edge_and_before_landing() -> void:
	await _start()
	for late: int in [4, 14]:
		await _stand(HIGH + Vector3(0, 0, -98))
		_run(true)
		while _player.is_on_floor():
			await physics_frames(1)
		await physics_frames(late)
		await _jump()
		check((_player.velocity.y > 2.0) == (late == 4), "%d Schritte nach der Kante: %.1f m/s" % [late, _player.velocity.y])
		_let_go()
	await _stand()
	await _jump()
	while _player.velocity.y > 0.0 or _player.global_position.y - HIGH.y > 0.35:
		await physics_frames(1)
	await _jump()
	check(_player.velocity.y < 0.0, "zu spät gedrückt")
	await physics_frames(10)
	check(_player.velocity.y > 1.0, "kurz vor dem Landen gedrückt zählt nicht")


func test_starts_stops_and_steers_directly() -> void:
	await _start()
	await _stand()
	_run(true)
	await physics_frames(8)
	check(_pace() > RUN * 0.95, "nach acht Schritten erst %.1f m/s" % _pace())
	_let_go()
	await physics_frames(8)
	check(_pace() < 0.1, "steht nach acht Schritten nicht: %.1f m/s" % _pace())
	await _stand()
	_run(true)
	await physics_frames(20)
	_duck(true)
	await physics_frames(5)
	_key(KEY_D, true)
	await physics_frames(25)
	var turned := rad_to_deg(atan2(_player.velocity.x, -_player.velocity.z))
	check(_player.crouching.state == Crouching.SLIDES and turned > 15.0 and turned < 40.0, "lenkt im Rutschen um %.0f Grad" % turned)
	_key(KEY_D, false)
	_let_go()


## Unter etwas Niedrigem springt man nicht und steht nicht auf.
func test_stays_low_below_a_low_beam() -> void:
	await _start()
	await _stand()
	_block(HIGH + Vector3(0, 1.8, -5), Vector3(4, 1, 4))
	_run(true)
	await physics_frames(20)
	_duck(true)
	await physics_frames(2)
	while _player.global_position.z > -4.0 and _player.crouching.state != Crouching.STANDS:
		await physics_frames(1)
	check(_player.crouching.state == Crouching.SLIDES, "rutscht nicht darunter")
	await _jump()
	check(_player.is_on_floor(), "springt gegen den Balken")
	_duck(false)
	await physics_frames(5)
	check(_player.crouching.state != Crouching.STANDS, "steht im Balken auf")
	_let_go()


## Mit Ware bleibt alles wie zuvor: kein Rutschen, träger, ein Sprung nur vom Boden.
func test_goods_in_hand_keep_the_old_rules() -> void:
	await _start()
	await _stand()
	_player.carry([&"aepfel"])
	_run(true)
	await physics_frames(5)
	check(_pace() < Balance.LADEN_ACCELERATION.x * 6.0 / 60.0 + 0.1, "läuft mit Kiste zu schnell an")
	await physics_frames(20)
	_duck(true)
	await physics_frames(3)
	check(_player.crouching.state == Crouching.DUCKS, "rutscht mit Kiste")
	_let_go()
	_player.carry([])


## Höchstes Tempo, nur 30 Schritte je Sekunde: nie durch dünne Wände, Paletten oder Personen, auch nicht im Sprung.
func test_never_through_anything_at_full_speed() -> void:
	await _start()
	Engine.physics_ticks_per_second = 30
	_player.walk_factor = 1.0 + 8 * Balance.WALK_STEP
	_player.sprint_factor = Balance.SPRINT + 2 * Balance.SPRINT_STEP
	_player.slide_factor = 1.0 + 2 * Balance.SLIDE_STEP
	for kind: String in ["Wand", "Person", "Palette"]:
		for jumps: bool in [false, true]:
			for slant: float in [0.0, 0.5]:
				await _stand()
				var thing: Node3D
				if kind == "Palette":
					thing = Pallet.create(&"aepfel", 24)
					_game.add_child(thing)
					thing.global_position = HIGH + Vector3(0, 0, -6)
				else:
					thing = _block(HIGH + Vector3(0, 1.5, -6), Vector3(30, 3, 0.05) if kind == "Wand" else Vector3(0.4, 3, 0.3))
					if kind == "Person":
						(thing as StaticBody3D).collision_layer = Layers.STAFF
				_player.rig.yaw = slant if kind == "Wand" else 0.0
				_run(true)
				await physics_frames(4)
				_duck(true)
				await physics_frames(6 if jumps else 1)
				if jumps:
					_key(KEY_SPACE, true)
				for i in 40:
					await physics_frames(1)
					var off := _player.global_position - thing.global_position
					check(off.z > 0.0 or absf(off.x) > 0.3, "%s, Sprung %s, schräg %s: hindurch bei %s" % [kind, jumps, slant, off])
				_key(KEY_SPACE, false)
				_let_go()
				thing.free()


## Dasselbe in der echten Halle: von freien Stellen in alle Richtungen, vorbei an Regalen, Toren und Paletten.
func test_never_through_the_real_hall() -> void:
	await _start()
	Engine.physics_ticks_per_second = 30
	_player.walk_factor = 1.0 + 8 * Balance.WALK_STEP
	_player.sprint_factor = Balance.SPRINT + 2 * Balance.SPRINT_STEP
	var space := _player.get_world_3d().direct_space_state
	var body := PhysicsShapeQueryParameters3D.new()
	var thin := CapsuleShape3D.new()
	thin.radius = 0.15
	thin.height = 0.8
	body.shape = thin
	body.collision_mask = Layers.SOLID | Layers.STAFF
	body.exclude = [_player.get_rid()]
	var tried := 0
	for x: float in [-12.0, 0.0, 12.0]:
		for z: float in [-14.0, -6.0, 4.0]:
			body.transform.origin = Vector3(x, 0.7, z)
			if space.intersect_shape(body, 1):
				continue
			for turn in 4:
				tried += 1
				await _stand(Vector3(x, 0.02, z))
				_player.rig.yaw = turn * PI / 2.0 + 0.2
				_run(true)
				await physics_frames(3)
				_duck(true)
				var last := _player.global_position
				for i in 45:
					if i % 12 == 8:
						_key(KEY_SPACE, true)
					elif i % 12 == 10:
						_key(KEY_SPACE, false)
					await physics_frames(1)
					var now := _player.global_position
					body.transform.origin = now + Vector3.UP * 0.6
					var inside := space.intersect_shape(body, 1)
					check(inside.is_empty(), "steckt bei %s in %s" % [now, inside[0].collider if inside else null])
					var ray := PhysicsRayQueryParameters3D.create(last + Vector3.UP * 0.6, now + Vector3.UP * 0.6, Layers.SOLID, [_player.get_rid()])
					check(last.distance_to(now) < 0.01 or space.intersect_ray(ray).is_empty(), "hindurch von %s nach %s" % [last, now])
					last = now
				_key(KEY_SPACE, false)
				_let_go()
	check(tried >= 12, "nur %d Läufe" % tried)


## Rutschen und Springen auf Treppen und Rampe, hinauf und hinunter: Man bleibt auf den Stufen, fällt nirgends hindurch
## und kommt danach aus eigener Kraft bis ans andere Ende.
func test_slides_on_stairs_and_ramp() -> void:
	await _start()
	_player.walk_factor = 1.0 + 8 * Balance.WALK_STEP
	_player.sprint_factor = Balance.SPRINT + 2 * Balance.SPRINT_STEP
	var flight := Entrance.FLIGHT.get_center().y
	var ramp := Entrance.RAMP.get_center().y
	var pit := Entrance.PARKING_Y
	# Name: unten, oben
	var ways := {
		"Bürotreppe": [Vector3(Office.STAIR_MIDDLE, 0, Office.STAIR_FOOT - 1.0), Vector3(Office.STAIR_MIDDLE, Office.FLOOR, Office.STAIR_TOP + 0.4)],
		"Eingangstreppe": [Vector3(Entrance.FLIGHT.position.x - 2.0, pit, flight), Vector3(Entrance.FLIGHT.end.x + 0.6, Entrance.FLOOR, flight)],
		"Rampe": [Vector3(Entrance.RAMP.end.x + 2.0, pit, ramp), Vector3(Entrance.RAMP.position.x - 1.0, Hall.ground_at(Vector3(Entrance.RAMP.position.x - 1.0, 0, ramp)), ramp)]
	}
	for title: String in ways:
		for up: bool in [true, false]:
			for jumps: bool in [false, true]:
				var from: Vector3 = ways[title][0 if up else 1]
				var to: Vector3 = ways[title][1 if up else 0]
				var way := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
				var name_here := "%s %s%s" % [title, "hinauf" if up else "hinunter", ", Sprünge" if jumps else ""]
				await _stand(from + Vector3.UP * 0.05)
				_player.rig.yaw = atan2(-way.x, -way.z)
				_run(true)
				var slid := false
				var far := from.distance_to(to)
				for i in 400:
					# Immer wieder ducken und loslassen, bis man am Ende auf dem Boden steht.
					if i % 40 == 4:
						_duck(true)
					elif i % 40 == 30:
						_duck(false)
					if jumps and i % 40 == 14:
						_key(KEY_SPACE, true)
					elif jumps and i % 40 == 17:
						_key(KEY_SPACE, false)
					await physics_frames(1)
					slid = slid or _player.crouching.state == Crouching.SLIDES
					var now := _player.global_position
					check(now.y > minf(from.y, to.y) - 0.15, "%s: unter dem Boden bei %s" % [name_here, now])
					if (now - from).dot(way) >= (to - from).dot(way) - 0.6 and _player.is_on_floor():
						far = 0.0
						break
					far = (to - now).dot(way)
				_key(KEY_SPACE, false)
				_let_go()
				check(slid, "%s: nie gerutscht" % name_here)
				check(far == 0.0, "%s: bleibt %.1f m vor dem Ende bei %s" % [name_here, far, _player.global_position])
				# Mit Sprung landet man auch auf einem Auto am Fuß der Treppe.
				check(jumps and not up or absf(_player.global_position.y - to.y) < 0.3, "%s: endet auf falscher Höhe %s" % [name_here, _player.global_position])


## Treppab gerannt bleibt man auf den Stufen, auch mit allen Ausbauten und bei wenig Bildern. Springen geht weiter.
func test_running_downstairs_keeps_to_the_steps() -> void:
	await _start()
	_player.walk_factor = 1.0 + 8 * Balance.WALK_STEP
	_player.sprint_factor = Balance.SPRINT + 2 * Balance.SPRINT_STEP
	var tops := {
		"Bürotreppe": [Vector3(Office.STAIR_MIDDLE, Office.FLOOR + 0.05, Office.STAIR_TOP + 0.4), 0.0, 0.0],
		"Eingangstreppe": [Vector3(Entrance.FLIGHT.end.x + 0.6, Entrance.FLOOR + 0.05, Entrance.FLIGHT.get_center().y), PI / 2, Entrance.PARKING_Y]
	}
	for ticks: int in [60, 30]:
		Engine.physics_ticks_per_second = ticks
		for title: String in tops:
			await _stand(tops[title][0])
			_player.rig.yaw = tops[title][1]
			_run(true)
			var air := 0
			for i in ticks * 2:
				await physics_frames(1)
				air += int(not _player.is_on_floor())
			_let_go()
			check(air <= 1, "%s, %d Bilder/s: %d Schritte in der Luft" % [title, ticks, air])
			check(absf(_player.global_position.y - tops[title][2]) < 0.3, "%s, %d Bilder/s: endet bei %s" % [title, ticks, _player.global_position])
	await _stand(tops["Bürotreppe"][0])
	_run(true)
	await physics_frames(12)
	_key(KEY_SPACE, true)
	await physics_frames(5)
	_key(KEY_SPACE, false)
	check(not _player.is_on_floor(), "Von der Treppe lässt sich nicht springen")
	_let_go()


## Gegen geschlossene Tore gerutscht und gesprungen: an der Laderampe, in der Südwand und an der Kühle, deren Tor erst aufgeht.
func test_slides_never_through_closed_gates() -> void:
	await _start()
	Engine.physics_ticks_per_second = 30
	_player.walk_factor = 1.0 + 8 * Balance.WALK_STEP
	_player.sprint_factor = Balance.SPRINT + 2 * Balance.SPRINT_STEP
	var gates: Array[Vector3] = []
	for z: float in Hall.INBOUND_GATES + Hall.outbound_gates():
		gates.append(Vector3(Hall.WEST, 0, Hall.gate_z(z)))
	check(gates.size() >= 4, "nur %d Tore" % gates.size())
	for gate in gates:
		for jumps: bool in [false, true]:
			await _stand(gate + Vector3(6.0, 0.02, 0))
			_player.rig.yaw = PI / 2
			_run(true)
			await physics_frames(4)
			_duck(true)
			for i in 45:
				if jumps and i % 12 == 5:
					_key(KEY_SPACE, true)
				elif i % 12 == 8:
					_key(KEY_SPACE, false)
				await physics_frames(1)
				var now := _player.global_position
				# Steht ein Lkw offen davor, darf man hinein, aber nie in den Hof hinunter.
				check(now.y > -0.3, "Tor bei z %.1f, Sprung %s: hinaus bei %s" % [gate.z, jumps, now])
			_key(KEY_SPACE, false)
			_let_go()
	for area in Hall.ZONE_ORDER:
		_game.hall.open_zone(area)
	await physics_frames(20)
	var cool := _game.hall.cool_room
	check(cool != null, "keine Kühle")
	# Ort des Tors, Blickrichtung dorthin
	var ways: Array[Array] = [[CoolRoom.DOOR, 0.0]]
	for x in Hall.SOUTH_GATES:
		ways.append([Vector3(x, 0, Hall.MAX_SOUTH), PI])
	for way in ways:
		var gate: Vector3 = way[0]
		var ahead := Basis(Vector3.UP, way[1]) * Vector3.FORWARD
		for far: float in [3.0, 6.0]:
			for jumps: bool in [false, true]:
				for i in 90:
					await physics_frames(1)
					if cool.opened == 0.0:
						break
				await _stand(gate - ahead * far + Vector3.UP * 0.02)
				# Beim Hinstellen geht das Tor der Kühle schon auf: noch einmal ganz zu.
				cool._move(0.0)
				_player.rig.yaw = way[1]
				_run(true)
				await physics_frames(2)
				_duck(true)
				for i in 40:
					if jumps and i % 12 == 3:
						_key(KEY_SPACE, true)
					elif i % 12 == 6:
						_key(KEY_SPACE, false)
					await physics_frames(1)
					var shut: bool = gate != CoolRoom.DOOR or not cool._stop.disabled
					var past := (_player.global_position - gate).dot(ahead)
					check(not shut or past < 0.0, "Tor bei %s aus %.0f m, Sprung %s: %.2f m dahinter" % [gate, far, jumps, past])
				_key(KEY_SPACE, false)
				_let_go()
				await _stand(Vector3(0, 0.02, 0))


## Der Schatten unter den Füßen bleibt auf der Fläche: im Sprung, im Sprung aus dem Rutschen, über einer Kante, auf Rampe und Kiste.
func test_the_shadow_stays_on_the_ground() -> void:
	await _start()
	_player.rig.zoom_target = 0.25
	var shade: MeshInstance3D = _player.find_children("FootShade", "MeshInstance3D", true, false)[0]
	var look: ShaderMaterial = shade.material_override
	for slides: bool in [false, true]:
		await _stand()
		_run(true)
		await physics_frames(15)
		if slides:
			_duck(true)
			await physics_frames(8)
			_on_ground(shade, HIGH.y, "Rutschen")
		_key(KEY_SPACE, true)
		var highest := 0.0
		var last := 0.0
		for i in 60:
			await physics_frames(1)
			await get_tree().process_frame
			_on_ground(shade, HIGH.y, "Sprung, Rutschen %s" % slides)
			var height: float = look.get_shader_parameter("height")
			check(absf(height - last) < 0.2, "Schatten springt von %.2f auf %.2f" % [last, height])
			last = height
			highest = maxf(highest, height)
		check(highest > 0.7, "Schatten kennt die Höhe nicht: %.2f" % highest)
		_key(KEY_SPACE, false)
		_let_go()
	# Über eine 1 m hohe Kante hinaus.
	var step := _block(HIGH + Vector3(0, 0.5, 0), Vector3(4, 1, 4))
	await _stand(HIGH + Vector3(0, 1.02, 1))
	_run(true)
	for i in 60:
		await physics_frames(1)
		await get_tree().process_frame
		var z := _player.global_position.z
		if absf(z + 2.0) > 0.25:
			_on_ground(shade, HIGH.y + (1.0 if z > -2.0 else 0.0), "Kante bei %.2f" % z)
	_let_go()
	step.free()
	# Auf einer Rampe liegt er schräg an.
	var ramp := _block(HIGH, Vector3(6, 0.4, 12))
	ramp.rotation.x = 0.25
	await _stand(HIGH + Vector3(0, 0.5, 0))
	await physics_frames(30)
	await get_tree().process_frame
	var up := shade.get_global_transform_interpolated().basis.y.normalized()
	check(up.angle_to(ramp.global_basis.y) < 0.02, "liegt nicht an der Rampe an: %s" % up)
	var above := (shade.get_global_transform_interpolated().origin - ramp.global_position).dot(ramp.global_basis.y) - 0.2
	check(above > 0.0 and above < 0.02, "%.3f m über der Rampe" % above)


## Auf Palette und Bürotreppe, und beim Personal, das herumläuft.
func test_the_shadow_fits_pallet_stairs_and_staff() -> void:
	await _start()
	var shade: MeshInstance3D = _player.find_children("FootShade", "MeshInstance3D", true, false)[0]
	var pallet := Pallet.create(&"aepfel", 24)
	_game.add_child(pallet)
	pallet.global_position = HIGH
	await _stand(HIGH + Vector3(0, pallet.height() + 0.05, 0))
	await physics_frames(20)
	await get_tree().process_frame
	check(_player.is_on_floor() and _player.global_position.y > HIGH.y + 1.0, "steht nicht auf der Palette")
	_on_ground(shade, _player.global_position.y, "Palette")
	pallet.free()
	_player.global_position = Office.FOOT + Vector3(0, 0.05, 0)
	_player.rig.yaw = PI
	_key(KEY_W, true)
	var climbed := false
	for i in 200:
		await physics_frames(1)
		await get_tree().process_frame
		if _player.global_position.y < 0.5 or _player.global_position.y > Office.FLOOR - 0.3:
			continue
		climbed = true
		_player._avatar._rig._process(0.0)
		var spot := shade.get_global_transform_interpolated()
		var off := (_player.get_global_transform_interpolated().origin - spot.origin).dot(spot.basis.y.normalized())
		check(shade.visible and absf(off) < 0.06, "Treppe: %.3f m unter den Füßen" % off)
		check(spot.basis.y.angle_to(Vector3.UP) > 0.3, "liegt auf der Treppe waagerecht")
	check(climbed, "kommt die Treppe nicht hoch: %s" % _player.global_position)
	_key(KEY_W, false)
	_player.crew = null
	_game.progress.owned[&"personal"] = 4
	_game.progress.changed.emit()
	await physics_frames(200)
	var seen := 0
	for i in 40:
		await physics_frames(5)
		for member: CrewMember in _game.crew._members:
			var rig := member._avatar._rig
			if not member.visible or not rig.on_floor:
				continue
			seen += 1
			rig._process(0.0)
			var feet := rig.get_skeleton().get_global_transform_interpolated().origin
			var off := rig._shade_plane.global_position.y - feet.y
			check(rig._shade_plane.visible and absf(off) < 0.03, "Personal bei %s: Schatten %.3f m daneben, sichtbar %s" % [feet, off, rig._shade_plane.visible])
	check(seen > 20, "kaum Personal gesehen: %d" % seen)


func _on_ground(shade: MeshInstance3D, ground: float, what: String) -> void:
	# process_frame kommt vor _process: So steht er, wie ihn dieses Bild zeigt.
	_player._avatar._rig._process(0.0)
	var off := shade.get_global_transform_interpolated().origin.y - ground
	check(shade.visible and off > 0.0 and off < 0.02, "%s: Schatten %.3f m über dem Boden, sichtbar %s" % [what, off, shade.visible])


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	_player = _game.get_node("Player")
	await physics_frames(10)
	_game._order_timer = 1000.0
	_block(HIGH + Vector3(0, -0.5, 0), Vector3(200, 1, 200))


func _stand(at := HIGH) -> void:
	_let_go()
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.breath = 1.0
	_player.rig.yaw = 0.0
	_player.reset_physics_interpolation()
	_player.crouching.reset()
	await physics_frames(3)
	_player.crouching._fresh = Balance.SLIDE_FRESH


func _pace() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _until_floor() -> void:
	while not _player.is_on_floor():
		await physics_frames(1)


func _jump() -> void:
	_key(KEY_SPACE, true)
	await physics_frames(2)
	_key(KEY_SPACE, false)


func _run(on: bool) -> void:
	_key(KEY_SHIFT, on)
	_key(KEY_W, on)


func _duck(on: bool, pad := false) -> void:
	if pad:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_RIGHT_STICK
		event.pressed = on
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		_key(KEY_C, on)


func _let_go() -> void:
	_run(false)
	_duck(false)
	_duck(false, true)


func _block(at: Vector3, size: Vector3) -> StaticBody3D:
	var result := StaticBody3D.new()
	result.collision_layer = Layers.WORLD
	_game.add_child(result)
	Geo.collider(result, size, Vector3.ZERO)
	result.global_position = at
	return result


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
