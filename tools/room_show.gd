extends SceneTree
## Lagerraum, Vorrat, Umkleiden und WC aus Augenhöhe, dazu Bildzeit und Zeichenaufrufe ohne und mit Einrichtung:
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 -s res://tools/room_show.gd -- <Ordner> [Bild ...]

## Ort des Auges, Blickziel, Bildwinkel
const VIEWS := {
	"lagerraum": [Vector3(31.1, 1.65, 3.9), Vector3(26.0, 0.9, 0.4), 78.0],
	"lagerraum_tuer": [Vector3(25.4, 1.65, 0.2), Vector3(30.6, 0.9, 3.4), 78.0],
	"vorrat": [Vector3(35.3, 1.65, 4.6), Vector3(40.6, 0.9, 5.4), 78.0],
	"vorrat_tuer": [Vector3(40.9, 1.65, 5.2), Vector3(35.4, 0.9, 5.4), 78.0],
	"herren": [Vector3(31.0, 1.65, 12.6), Vector3(26.4, 0.9, 7.6), 80.0],
	"herren_becken": [Vector3(26.2, 1.65, 9.4), Vector3(29.4, 1.0, 4.8), 78.0],
	"herren_bank": [Vector3(27.0, 1.65, 9.6), Vector3(29.4, 0.8, 13.6), 78.0],
	"damen": [Vector3(35.4, 1.65, -0.8), Vector3(39.4, 0.9, -3.8), 80.0],
	"damen_becken": [Vector3(36.4, 1.65, -3.9), Vector3(40.0, 0.9, 0.0), 78.0],
	"wc": [Vector3(35.4, 1.65, 1.8), Vector3(40.4, 0.95, 1.6), 78.0],
	"wc_becken": [Vector3(38.9, 1.65, 1.95), Vector3(35.9, 0.95, 2.5), 80.0],
	"wc_kabine": [Vector3(37.7, 1.65, 2.3), Vector3(39.6, 1.0, 1.2), 80.0],
	"herren_ecke": [Vector3(26.6, 1.3, 12.4), Vector3(24.7, 0.2, 13.6), 70.0],
	"becken_an": [Vector3(38.35, 1.6, 2.2), Vector3(37.05, 0.9, 3.0), 55.0],
	"spuelung_an": [Vector3(38.75, 1.6, 1.35), Vector3(38.55, 0.35, 0.5), 62.0],
	"trockner_an": [Vector3(36.7, 1.55, 1.5), Vector3(35.7, 1.1, 0.4), 60.0],
	"herren_dunkel": [Vector3(30.8, 1.65, 11.6), Vector3(26.0, 1.0, 7.5), 78.0],
	"wc_dunkel": [Vector3(35.6, 1.65, 1.75), Vector3(39.4, 1.0, 1.7), 78.0],
	"flur": [Vector3(33.2, 1.65, 12.0), Vector3(33.2, 1.4, 0.0), 75.0],
	"halle": [Vector3(20.0, 1.7, -4.0), Vector3(30.0, 1.4, -4.0), 75.0],
	"oben": [Vector3(33.0, 24.0, 8.0), Vector3(33.0, 0.0, 3.9), 60.0],
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var game: Game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._saved = {}
	(game.get_node("Player") as Player).capture_mouse = false
	root.add_child(game)
	(game.get_node("Hud") as CanvasLayer).hide()
	(game.get_node("Player") as Player).hide()
	await create_timer(3.0).timeout
	(game.get_node("Player") as Player).rig.process_mode = Node.PROCESS_MODE_DISABLED
	var camera := Camera3D.new()
	root.add_child(camera)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for title: String in VIEWS:
		if args.size() > 1 and title not in args.slice(1):
			continue
		var view: Array = VIEWS[title]
		camera.fov = view[2]
		camera.position = view[0]
		camera.look_at(view[1])
		camera.make_current()
		game.set_process(title != "oben")
		game.hall.set_open(1.0 if title == "oben" else 0.0)
		await create_timer(1.6).timeout
		for thing: Usable in get_nodes_in_group(Usable.GROUP):
			var on: bool = title.ends_with("_an") and not thing is RoomThings.Stall and not thing is RoomThings.Switch or title.ends_with("_dunkel") and thing is RoomThings.Switch
			var stays := thing.lasts > 0.0 or thing is RoomThings.Switch
			if stays and thing.is_on() != on or not stays and on:
				thing._bump()
		# Abwechselnd ohne und mit RoomDetails, davon das schnellste Fünftel: So stört andere Last auf dem Rechner kaum.
		var details := game.find_children("RoomDetails", "", true, false)[0] as Node3D
		var times := {false: [[], []], true: [[], []]}
		var counts := {}
		for turn in 6:
			var shown := turn % 2 == 1
			details.visible = shown
			for i in 8:
				await process_frame
			for i in 25:
				await process_frame
				times[shown][0].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				times[shown][1].append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
			counts[shown] = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]
		var line := "%-15s" % title
		for shown: bool in [false, true]:
			for list: Array in times[shown]:
				list.sort()
			line += "  %s: GPU %5.2f CPU %5.2f ms %d Aufrufe %d Tsd. Dreiecke" % ["mit" if shown else "ohne", times[shown][0][15], times[shown][1][15], counts[shown][0], counts[shown][1]]
		print(line)
		root.get_texture().get_image().save_png(args[0].path_join(title + ".png"))
	quit()
