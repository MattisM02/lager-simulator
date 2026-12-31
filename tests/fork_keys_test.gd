extends TestCase
## Geräte mit Gabel an der Tastatur: Antippen ist eine kleine, vorhersehbare Bewegung, Halten fährt durch, nichts springt.
## Alles über echte Tasten, je Fall mit 30, 60 und 144 Rechenschritten je Sekunde.

## Freier Platz in der Halle, weit weg von Regalen und Fahrzeugen.
const FREE := Vector3(0, 0, 14)
const RATES: Array[int] = [30, 60, 144]
## Kurz angetippt (s): geht bei allen Schrittweiten genau auf.
const TAP := 1.0 / 6.0
const PRESSES: Array[float] = [0.1, 0.15, 0.2, 0.3, 0.4, 0.5, 0.65, 0.8]
## So ungenau (s) trifft eine Hand die Dauer.
const SLIPS: Array[float] = [0.04, -0.03, 0.05, -0.05, 0.02, -0.04]
## So oft drückt der gerechnete Fahrer höchstens, um in vier schiefe Paletten zu kommen.
const MOST := 16

## Bremswege (cm) aus 1 und 3 m/s ohne Ladung, bevor die Tasten feiner wurden.
const BRAKED := {
	"move_back": {&"PalletJack": Vector2(9.2, 87.5), &"TwinJack": Vector2(11.1, 104.6), &"LongJack": Vector2(13.9, 129.9), &"Forklift": Vector2(10.0, 95.3)},
	"jump": {&"PalletJack": Vector2(5.8, 57.5), &"TwinJack": Vector2(7.1, 68.9), &"LongJack": Vector2(9.0, 85.8), &"Forklift": Vector2(6.4, 62.7)}}

var _game: Game
var _player: Player
var _rate := 60
var _case := ""


func clean_up() -> void:
	super()
	Engine.time_scale = 1.0
	for key: String in ["move_forward", "move_back", "move_left", "move_right", "fork_up", "fork_down", "jump"]:
		Input.action_release(key)


func test_fork_keys_tap_moves_a_little() -> void:
	await _start()
	for truck: Vehicle in await _trucks():
		for rate in RATES:
			await _place(truck, rate)
			var angle := 0.0
			for sample: Array in await _play(truck, [[["move_forward", "move_left"], TAP], [["move_forward"], 0.5]]):
				angle = maxf(angle, rad_to_deg(sample[0]))
			check(angle > 4.0 and angle < 8.0, "%s: Antippen lenkt %.1f°" % [_case, angle])
			await _place(truck, rate)
			await _play(truck, [[["move_forward"], TAP], [[], 1.0]])
			var way := FREE.z - truck.position.z
			check(way > 0.02 and way < 0.05, "%s: Antippen fährt %.1f cm" % [_case, way * 100])
			await _place(truck, rate)
			await _play(truck, [[["fork_up"], TAP], [[], 0.3]])
			var height := truck.fork_height
			check(height > 0.02 and height < 0.03, "%s: Antippen hebt %.1f cm" % [_case, height * 100])
			await _play(truck, [[[], 0.5]])
			check(truck.fork_height == height, "%s: Die Gabel bleibt nicht stehen" % _case)
			await _play(truck, [[["fork_up"], 0.5], [[], 0.3]])
			var top := truck.fork_height
			await _play(truck, [[["fork_down"], TAP], [[], 0.3]])
			check(top - truck.fork_height > 0.015 and top - truck.fork_height < 0.03, "%s: Antippen senkt %.1f cm" % [_case, (top - truck.fork_height) * 100])


## Auch an der Deichsel: Ein kurzer Druck ist ein kleiner Schritt mit dem Gerät. Zu Fuß bleibt alles, wie es war.
func test_fork_keys_tap_steps_with_the_hand_jack() -> void:
	await _start()
	for rate in RATES:
		var jack := _game.add_vehicle(HandJack.new(), FREE, 0.0)
		await _place(jack, rate)
		_player.rig.yaw = 0.0
		await physics_frames(rate)
		var from := jack.position
		await _play(jack, [[["move_forward"], TAP], [[], 1.0]])
		var way := from.distance_to(jack.position)
		check(way > 0.02 and way < 0.07, "%s: Antippen zieht %.1f cm" % [_case, way * 100])


func test_fork_keys_hold_goes_all_the_way() -> void:
	await _start()
	for truck: Vehicle in await _trucks():
		for rate in RATES:
			await _place(truck, rate)
			var turned := await _play(truck, [[["move_left"], 0.62]])
			check(turned[-1][0] > truck.max_steer * 0.97, "%s: nach 0,62 s erst %.0f°" % [_case, rad_to_deg(turned[-1][0])])
			await _play(truck, [[["fork_up"], 0.8]])
			check(truck.fork_height > minf(truck.fork_max, 0.4) - 0.005, "%s: Gehalten hebt sie nur %.2f m" % [_case, truck.fork_height])


## Gegenlenken kehrt im ersten Bild um und ist schnell durch die Mitte.
func test_fork_keys_countersteer_at_once() -> void:
	await _start()
	for truck: Vehicle in await _trucks():
		for rate in RATES:
			await _place(truck, rate)
			var before: float = (await _play(truck, [[["move_forward"], 1.0], [["move_forward", "move_left"], 0.5]]))[-1][0]
			var after := await _play(truck, [[["move_forward", "move_right"], 0.5]])
			check(after[1][0] < before, "%s: Gegenlenken lenkt erst weiter ein" % _case)
			var most := 0.25 if truck.get_script() == LongJack else 0.2
			var through := after.find_custom(func(sample: Array) -> bool: return sample[0] <= 0.0) / float(rate)
			check(through > 0.0 and through <= most, "%s: erst nach %.2f s durch die Mitte" % [_case, through])


## Der weiche Beginn verlängert den Bremsweg nicht.
func test_fork_keys_brake_as_short_as_before() -> void:
	await _start()
	for truck: Vehicle in await _trucks():
		for key: String in BRAKED:
			var ways: Vector2 = BRAKED[key][truck.get_script().get_global_name()]
			for pace: float in [1.0, 3.0]:
				await _place(truck, 60)
				await _play(truck, [[["move_forward"], 1.5]])
				truck.speed = pace
				Input.action_press("move_forward")
				await physics_frames(1)
				Input.action_release("move_forward")
				truck.speed = pace
				var from := truck.position.z
				Input.action_press(key)
				for i in 200:
					await physics_frames(1)
					if truck.speed < 0.01:
						break
				Input.action_release(key)
				var way := (from - truck.position.z) * 100.0
				var most := ways.x if pace == 1.0 else ways.y
				check(way <= most + 0.2, "%s: %s aus %.0f m/s braucht %.1f statt %.1f cm" % [_case, key, pace, way, most])


## Weder Rad noch Gabel noch Tempo springen, und das Rad schießt beim Loslassen nicht über die Mitte.
func test_fork_keys_nothing_jumps() -> void:
	await _start()
	for truck: Vehicle in await _trucks():
		await _place(truck, 60)
		var samples := await _play(truck, [[["move_forward"], 0.7], [["move_forward", "move_left"], 0.4], [["move_forward"], 0.7],
				[[], 0.3], [["fork_up"], 0.4], [[], 0.3], [["fork_down"], 0.15], [[], 0.3]])
		var lifted := 0.0
		for i in range(2, samples.size()):
			var last: Array = samples[i - 1]
			check(absf(samples[i][0] - last[0]) < deg_to_rad(9.0), "%s: Rad springt um %.1f°" % [_case, rad_to_deg(samples[i][0] - last[0])])
			check(samples[i][0] > -0.001, "%s: Rad schießt über" % _case)
			check(absf(samples[i][1] - last[1]) < 0.08, "%s: Tempo springt um %.2f m/s" % [_case, samples[i][1] - last[1]])
			var pace: float = (samples[i][2] - last[2]) * 60.0
			check(absf(pace - lifted) < 0.35, "%s: Gabel ruckt um %.2f m/s" % [_case, pace - lifted])
			lifted = pace


## Dieselben Tasten ergeben mit jeder Schrittweite dieselbe Spur.
func test_fork_keys_same_track_at_any_rate() -> void:
	await _start()
	for truck: Vehicle in await _trucks():
		var ends: Array[Vector3] = []
		for rate in RATES:
			await _place(truck, rate)
			await _play(truck, [[["move_forward"], 1.0], [["move_forward", "move_left"], 0.5], [["move_forward"], 0.5],
					[["move_forward", "move_right"], 1.0], [["move_forward"], 1.0]])
			ends.append(truck.position)
		for end in ends:
			check(end.distance_to(ends[1]) < 0.03, "%s: %.1f cm neben der Spur" % [_case, end.distance_to(ends[1]) * 100])


## Mit reinen Tastendrücken aus 3 m in Paletten, die schräg und versetzt stehen, ohne Lenkhilfe.
func test_fork_keys_drive_into_a_pallet_jack() -> void:
	await _drives_into(PalletJack)


func test_fork_keys_drive_into_a_pallet_twin_jack() -> void:
	await _drives_into(TwinJack)


func test_fork_keys_drive_into_a_pallet_long_jack() -> void:
	await _drives_into(LongJack)


func test_fork_keys_drive_into_a_pallet_forklift() -> void:
	await _drives_into(Forklift)


func _drives_into(make: GDScript) -> void:
	await _start()
	Settings.change(&"einfahren", 0)
	var truck := _game.add_vehicle(make.new(), FREE, 0.0)
	var presses := 0
	var way := signf(truck.load_z)
	var turns := await _learn(truck)
	for pose: Vector2 in [Vector2(0.12, 0.05), Vector2(-0.15, 0.0), Vector2(0.1, -0.08), Vector2(-0.05, -0.06)]:
		await _place(truck, 60)
		var pallet := _game._add_pallet([&"aepfel"] as Array[StringName], Transform3D(Basis(Vector3.UP, pose.y),
				FREE + Vector3(pose.x, 0, truck.load_z + way * (truck.reach + 3.0))))
		await physics_frames(3)
		presses += await _drive_in(truck, pallet, turns)
		check(truck.pallet_in_reach() == pallet, "%s: nicht hineingekommen, Palette bei %s" % [_case, truck.to_local(pallet.global_position)])
		pallet.free()
		await physics_frames(2)
	check(presses <= MOST, "%s: %d Korrekturen" % [_case, presses])


## Vor dem Fach hebt Antippen auf die Ebene: genau, ohne Überschwingen, und jeder weitere Druck gibt die Gabel zurück.
func test_fork_keys_tap_to_the_level_can_be_stopped() -> void:
	await _start()
	var truck := _game.add_vehicle(Forklift.new(), FREE, 0.0) as Forklift
	_game.money = 100000
	_game.buy_upgrade(&"gang")
	await physics_frames(120)
	var rack: Rack = get_tree().get_nodes_in_group("racks")[0]
	for i in rack.slots.size():
		if rack.slots[i]:
			(rack.slots[i] as Pallet).free()
			rack.slots[i] = null
	var spot := rack.slot_transform(1).origin + rack.global_basis.z * 3.6
	truck.global_transform = Transform3D(Basis(Vector3.UP, rack.global_rotation.y), Vector3(spot.x, 0, spot.z))
	_player.enter(truck)
	truck.grab(Pallet.create(&"mehl", 5))
	await physics_frames(10)
	_case = "Stapler am Fach"
	var level := truck.next_level()
	check(level >= 0, "Keine Ebene zu sehen")
	var goal := Rack.LEVELS[level] + 0.2
	var top := 0.0
	for sample: Array in await _play(truck, [[["fork_up"], 0.1], [[], 6.0]]):
		top = maxf(top, sample[2])
	check(absf(truck.fork_height - goal) < 0.005 and top < goal + 0.001, "steht auf %.3f statt %.3f m, höchstens %.3f" % [truck.fork_height, goal, top])
	for key: String in ["fork_up", "fork_down"]:
		truck.fork_height = 0.2
		await _play(truck, [[["fork_up"], 0.1], [[], 0.4], [[key], 0.1], [[], 0.2]])
		var height := truck.fork_height
		await _play(truck, [[[], 1.0]])
		check(absf(truck.fork_height - height) < 0.001 and height < goal - 0.3, "%s bricht nicht ab: %.2f, dann %.2f m" % [key, height, truck.fork_height])
	# Im Vorbeifahren ist Antippen nur Antippen.
	truck.fork_height = 0.2
	truck.speed = 1.0
	await _play(truck, [[["fork_up"], 0.1], [["move_forward"], 0.1]])
	check(truck._fork_target < 0.0, "Fährt im Vorbeifahren zur Ebene")


## Wer niemanden am Steuer hat, fährt mit den alten Werten: Die Tasten gelten nur für den Spieler.
func test_fork_keys_are_only_for_the_driver() -> void:
	await _start()
	var truck := _game.add_vehicle(PalletJack.new(), FREE, 0.0)
	truck.drive(1.0, 1.0, false, 1.0 / 60.0)
	check(is_equal_approx(truck.speed, truck.acceleration * truck.drive_factor * truck.start_factor * 1.25 / 60.0), "Ohne Fahrer anders angefahren: %.4f" % truck.speed)


## Wie weit (rad) dreht ein Tastendruck dieser Länge beim langsamen Rangieren? Wer das Gerät kennt, hat es im Gefühl.
func _learn(truck: Vehicle) -> Array:
	var result := []
	var gas := "move_back" if truck.load_z > 0.0 else "move_forward"
	for press: float in PRESSES:
		await _place(truck, 60)
		await _roll(truck, gas, 1.0)
		var yaw := truck.rotation.y
		Input.action_press("move_left")
		await _roll(truck, gas, press)
		Input.action_release("move_left")
		await _roll(truck, gas, 0.7)
		result.append(angle_difference(yaw, truck.rotation.y))
	return result


## Rollt mit etwa 0,5 m/s, nur mit der Gastaste.
func _roll(truck: Vehicle, gas: String, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		if absf(truck.speed) < 0.5:
			Input.action_press(gas)
		else:
			Input.action_release(gas)
		await physics_frames(1)
	Input.action_release(gas)


## Fährt wie jemand mit Übung: schaut, drückt ungefähr so lange, wie es für die Richtung nötig ist, und schaut wieder.
func _drive_in(truck: Vehicle, pallet: Pallet, turns: Array) -> int:
	var way := signf(truck.load_z)
	var gas := "move_back" if way > 0.0 else "move_forward"
	var presses := 0
	for look in 30:
		if truck.pallet_in_reach() == pallet:
			break
		# Je weiter neben der Achse der Palette, desto schräger fährt man auf sie zu.
		var line := pallet.global_basis.z * signf(pallet.global_basis.z.dot(truck.global_basis.z)) * way
		var axle := truck.to_global(Vector3(0, 0, truck.axle_z))
		var foot := pallet.global_position + line * (axle - pallet.global_position).dot(line)
		var aim := (foot + line * 1.5 - axle) * Vector3(1, 0, 1)
		var needs := (truck.global_basis.z * way).signed_angle_to(aim, Vector3.UP)
		var best := -1
		var least := absf(needs)
		for i in turns.size():
			var miss := absf(absf(needs) - absf(turns[i]))
			if miss < least:
				least = miss
				best = i
		if best < 0 or absf(needs) < deg_to_rad(2.5):
			await _roll(truck, gas, 0.3)
			continue
		var key := "move_left" if needs * turns[best] > 0.0 else "move_right"
		presses += 1
		Input.action_press(key)
		await _roll(truck, gas, PRESSES[best] + SLIPS[presses % SLIPS.size()])
		Input.action_release(key)
		await _roll(truck, gas, 0.4)
	return presses


func _start() -> void:
	_rate = 60
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_game._saved = {}
	_player = _game.get_node("Player")
	_player.capture_mouse = false
	add_child(_game)
	await physics_frames(30)
	for person in _game.crew.members():
		person.position.x += 60.0


func _trucks() -> Array[Vehicle]:
	var result: Array[Vehicle] = []
	for make: GDScript in [PalletJack, TwinJack, LongJack, Forklift]:
		result.append(_game.add_vehicle(make.new(), FREE + Vector3(0, 0, 20.0 + result.size() * 4.0), 0.0))
	await physics_frames(3)
	return result


## Setzt das Gerät leer auf den freien Platz und den Spieler darauf.
func _place(truck: Vehicle, rate: int) -> void:
	if _player.vehicle and _player.vehicle != truck:
		var old := _player.vehicle
		_player.leave()
		old.global_position = FREE + Vector3(-25, 0, 0)
		old.speed = 0.0
	_rate = rate
	Engine.time_scale = 60.0 / rate
	_case = "%s, %d Bilder" % [truck.get_script().get_global_name(), rate]
	truck.global_transform = Transform3D(Basis.IDENTITY, FREE)
	truck.speed = 0.0
	truck.steer = 0.0
	truck.wish = 0.0
	truck.fork_height = 0.0
	truck.velocity = Vector3.ZERO
	truck.reset_physics_interpolation()
	if _player.vehicle != truck:
		_player.global_position = FREE + (Vector3(0, 0, -1.6) if truck.walks else Vector3(1.2, 0, 0))
		_player.enter(truck)
	await physics_frames(roundi(0.5 * rate))


## plan: [[Tasten, Sekunden], …]. Zurück kommt je Schritt [Einschlag, Tempo, Gabelhöhe].
func _play(truck: Vehicle, plan: Array) -> Array:
	var samples := []
	for part: Array in plan:
		for key: String in part[0]:
			Input.action_press(key)
		for i in roundi(float(part[1]) * _rate):
			await physics_frames(1)
			samples.append([truck.steer, truck.speed, truck.fork_height])
		for key: String in part[0]:
			Input.action_release(key)
	return samples
