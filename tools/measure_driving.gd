extends SceneTree
## Misst, wie sich die Fahrzeuge fahren, leer und beladen, ohne Lager drumherum:
##   godot --headless --fixed-fps 60 --path . -s res://tools/measure_driving.gd
## Mit „-- lenken“: je Einschlag Tempo, Kreis und Drehung, dazu der stärkste Ruck beim Einlenken aus voller Fahrt,
## für CURVE_SLOW = 0 (früher), 0.5 und 1.
## Anfahren bis 90 % vom Höchsttempo, Bremsweg, Ausrollen, kleinster und schnellster Kreis, Weg bis zum vollen Einschlag.

const DELTA := 1.0 / 60
const LOADS := {"leer": [], "leicht": [&"toilettenpapier", 6], "schwer": [&"wasser", 40]}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.add_child(Spills.new())
	if "lenken" in OS.get_cmdline_user_args():
		await _steering()
		quit()
		return
	print("%-16s %-7s %5s %7s %7s %7s %7s %7s %7s" % ["", "", "km/h", "Anf s", "Brems m", "Roll m", "Kreis m", "voll m", "Lenk s"])
	for make: Callable in [Bicycle.new, PalletJack.new, LongJack.new, Forklift.new, Scrubber.new]:
		for load_name: String in LOADS:
			if load_name != "leer" and (make == Callable(Bicycle.new) or make == Callable(Scrubber.new)):
				continue
			await _measure(make, load_name)
	quit()


func _steering() -> void:
	print("%-16s %-6s  %s  Ruck: Drehung °/s², Bremsen m/s²" % ["", "zurück", "je Einschlag 25 / 50 / 75 / 100 %: km/h, Kreis m, Drehung °/s".rpad(76)])
	for entry: Array in [[Bicycle.new, Balance.BICYCLE], [PalletJack.new, Balance.PALLET_JACK], [LongJack.new, Balance.LONG_JACK], [Forklift.new, Balance.FORKLIFT]]:
		for slow: float in [0.0, 0.5, 1.0]:
			var vehicle: Vehicle = entry[0].call()
			root.add_child(vehicle)
			vehicle.set_physics_process(false)
			vehicle.curve = lerpf(1.0, entry[1].curve, slow)
			var line := ""
			for turn: float in [0.25, 0.5, 0.75, 1.0]:
				var before := 0.0
				for i in 600:
					await physics_frame
					before = vehicle.global_rotation.y
					vehicle.drive(1.0, turn, false, DELTA)
				var spin := absf(wrapf(vehicle.global_rotation.y - before, -PI, PI)) / DELTA
				line += "%4.1f %5.1f %3.0f   " % [vehicle.speed * 3.6, 2.0 * vehicle.speed / spin, rad_to_deg(spin)]
			vehicle.steer = 0.0
			for i in 600:
				await physics_frame
				vehicle.drive(1.0, 0.0, false, DELTA)
			var was := 0.0
			var twist := 0.0
			var drag := 0.0
			for i in 180:
				await physics_frame
				var yaw := vehicle.global_rotation.y
				var pace := vehicle.speed
				vehicle.drive(1.0, 1.0, false, DELTA)
				var now := wrapf(vehicle.global_rotation.y - yaw, -PI, PI) / DELTA
				twist = maxf(twist, absf(now - was) / DELTA)
				drag = maxf(drag, (pace - vehicle.speed) / DELTA)
				was = now
			print("%-16s %-6.1f  %s  %4.0f  %.1f" % [vehicle.title, slow, line, rad_to_deg(twist), drag])
			vehicle.queue_free()
			await process_frame


func _measure(make: Callable, load_name: String) -> void:
	var vehicle: Vehicle = make.call()
	root.add_child(vehicle)
	vehicle.set_physics_process(false)
	if LOADS[load_name]:
		var pallet := Pallet.create()
		root.add_child(pallet)
		pallet.crates.resize(LOADS[load_name][1])
		pallet.crates.fill(LOADS[load_name][0])
		vehicle.grab(pallet)
	var start := 0.0
	var top := 0.0
	for i in 600:
		await physics_frame
		vehicle.drive(1.0, 0.0, false, DELTA)
		top = maxf(top, vehicle.speed)
	vehicle.speed = 0.0
	while vehicle.speed < top * 0.9:
		await physics_frame
		vehicle.drive(1.0, 0.0, false, DELTA)
		start += DELTA
	var stop := await _roll(vehicle, top, true)
	var coast := await _roll(vehicle, top, false)
	var small := await _circle(vehicle, 0.35)
	var fast := await _circle(vehicle, 1.0)
	vehicle.steer = 0.0
	vehicle.speed = 0.0
	var turn := 0.0
	while vehicle.steer < vehicle.max_steer * 0.95 and turn < 5.0:
		await physics_frame
		vehicle.drive(0.0, 1.0, false, DELTA)
		turn += DELTA
	print("%-16s %-7s %5.1f %7.2f %7.2f %7.2f %7.2f %7.2f %7.2f" % [vehicle.title, load_name, top * 3.6, start, stop, coast, small, fast, turn])
	vehicle.queue_free()
	await process_frame


func _roll(vehicle: Vehicle, top: float, brake: bool) -> float:
	vehicle.speed = top
	vehicle.steer = 0.0
	var from := vehicle.global_position
	while vehicle.speed > 0.01:
		await physics_frame
		vehicle.drive(0.0, 0.0, brake, DELTA)
	return from.distance_to(vehicle.global_position)


## Durchmesser des Kreises mit so viel Gas und vollem Einschlag.
func _circle(vehicle: Vehicle, throttle: float) -> float:
	var least := Vector2(INF, INF)
	var most := -least
	for i in 1200:
		await physics_frame
		vehicle.drive(throttle, 1.0, false, DELTA)
		if i > 240:
			var at := Vector2(vehicle.global_position.x, vehicle.global_position.z)
			least = least.min(at)
			most = most.max(at)
	return (most - least).x
