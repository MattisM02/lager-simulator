extends SceneTree
## Hörprobe des Arbeitstags: steht je fünf Sekunden in jedem Raum und fährt dann nach Hause. Schreibt den fertigen Klang
## in eine Datei und dazu, was ab wann zu hören ist. Zu hören ist dabei nichts. Läuft in Echtzeit, rund zwei Minuten:
##   godot --headless --audio-driver Dummy --path . -s res://tools/day_sounds.gd -- <Datei.wav> [tag=8] [regen]

const PLACES := {
	"Parkplatz": Vector3(31.4, 0.02, 22.0), "Flur": Vector3(32.7, 1.02, 6.0), "Umkleide": Vector3(29.6, 1.02, 11.35), "Toilette": Vector3(35.5, 1.02, 1.2),
	"Küche": Vector3(37.0, 1.02, 7.5), "Kantine": Vector3(37.2, 1.02, 12.0), "Büro oben": Vector3(26.5, 3.97, 5.6), "Halle": Vector3(0, 0.02, 6.0),
}

var _recorder: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	create_timer(240.0).timeout.connect(quit.bind(1))
	var args := OS.get_cmdline_user_args()
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var player: Player = game.get_node("Player")
	player.capture_mouse = false
	root.add_child(game)
	game.weather._left = INF
	for bus in AudioServer.bus_count:
		AudioServer.set_bus_volume_db(bus, 0.0)
	AudioServer.set_bus_mute(0, false)
	await create_timer(1.5).timeout
	_recorder = (load("res://tools/channel_recorder.gd") as GDScript).new(args[0])
	root.add_child(_recorder)
	for title: String in PLACES:
		player.global_position = PLACES[title]
		player.velocity = Vector3.ZERO
		await create_timer(1.0).timeout
		_mark(title)
		await create_timer(5.0).timeout
	for arg in args:
		if arg.begins_with("tag="):
			game.day.number = int(arg.get_slice("=", 1))
	if "regen" in args:
		game.weather.pour()
		game.weather.rain = 1.0
	game.day.running = true
	game.day.minutes = Balance.DAY_END
	game.day.phase = Day.Phase.EVENING
	_mark("Heimfahrt")
	game.day._go_home()
	var view := (game.get_node("Hud") as Hud)._day
	var event := ""
	while view.drive:
		var route := view.drive._drive
		var need := route.need()
		view.drive.pedals = Vector2(1.0, clampf(need / 5.0, 0.0, 1.0) if need > 1.0 else 0.0)
		if route.offered():
			view.drive.decide()
		var now := "steht" if route.speed < 0.3 else "fährt"
		if now != event:
			event = now
			_mark("  " + now)
		await process_frame
	_mark("Ende")
	_recorder.finish()
	_recorder.set_process(false)
	quit()


func _mark(text: String) -> void:
	print("%5.1f s  %s" % [_recorder.seconds(), text])
