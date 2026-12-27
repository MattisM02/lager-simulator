extends TestCase
## Schauer über dem Hof.

var _game: Game
var _weather: Weather


func test_a_shower_comes_soaks_and_dries() -> void:
	await _start()
	var sun: Light3D = _game.get_node("EveningSun")
	var bright := sun.light_energy
	check(_weather.rain == 0.0 and not _weather._parts[0].visible, "das Spiel beginnt im Regen")
	_weather.turn(true, 500.0)
	_pass(60.0)
	check(_weather.rain == 1.0 and _weather.wet == 1.0, "Regen %.2f, Nässe %.2f" % [_weather.rain, _weather.wet])
	check(_weather._parts[0].visible, "kein Regen zu sehen")
	check(sun.light_energy < bright * 0.2, "die Sonne scheint im Regen")
	check(Geo.asphalt().get_shader_parameter("wet") == 1.0, "Asphalt bleibt trocken")
	_weather.turn(false, 500.0)
	_pass(20.0)
	check(_weather.rain == 0.0 and _weather.wet > 0.5, "Hof trocknet schlagartig")
	check(is_equal_approx(sun.light_energy, bright), "die Sonne kommt nicht wieder")
	_pass(110.0)
	check(_weather.wet == 0.0, "Hof trocknet nicht")


func test_showers_come_and_go_by_themselves() -> void:
	await _start()
	var turns := 0
	var last := false
	var longest := 0.0
	var since := 0.0
	for i in 3600:
		_weather._process(1.0)
		since += 1.0
		if _weather.is_raining() != last:
			last = not last
			turns += 1
			longest = maxf(longest, since)
			since = 0.0
	check(turns >= 8, "nur %d Wechsel in einer Stunde" % turns)
	check(longest <= Weather.DRY.y + 1.0, "%d s ohne Wechsel" % longest)


func test_rain_drums_on_the_roof_and_hisses_outside() -> void:
	await _start()
	_weather.turn(true, 500.0)
	_pass(20.0)
	check(_weather._roof.playing and not _weather._open.playing, "drinnen klingt es nicht nach Dach")
	_game.player.global_position = Vector3(0, 0, Hall.NORTH - 12.0)
	await physics_frames(5)
	await get_tree().process_frame
	_pass(2.0)
	check(_weather._open.playing and not _weather._roof.playing, "draußen klingt es nach Dach")


func test_next_game_starts_dry() -> void:
	await _start()
	_weather.turn(true, 500.0)
	_pass(60.0)
	_game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	check(Geo.asphalt().get_shader_parameter("wet") == 0.0, "Asphalt bleibt nach dem Spiel nass")


func _start() -> void:
	_game = add_scene("res://scenes/main.tscn")
	await get_tree().process_frame
	_weather = _game.get_children().filter(func(node: Node) -> bool: return node is Weather)[0]


func _pass(seconds: float) -> void:
	for i in int(seconds * 10.0):
		_weather._process(0.1)
